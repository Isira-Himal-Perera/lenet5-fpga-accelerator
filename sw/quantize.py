from pathlib import Path
import torch
import torch.nn as nn
import torch.nn.functional as F
from torch.utils.data import DataLoader
from torchvision import datasets, transforms

from train import LeNet5


def symmetric_int8_scale(tensor: torch.Tensor) -> float:
    max_val = tensor.abs().max().item()
    if max_val == 0.0:
        return 1.0
    return max_val / 127.0


def quantize_to_int8(tensor: torch.Tensor, scale: float) -> torch.Tensor:
    q = torch.round(tensor / scale).clamp(-128, 127)
    return q.to(torch.int8)


class QuantizedLeNet5:
    """Simulated INT8 post-training quantized LeNet-5 for accuracy & golden verification."""

    def __init__(self, fp_model: LeNet5, calib_loader: DataLoader, device: torch.device) -> None:
        self.device = device
        fp_model.eval()

        # Collect activation max values on calibration batch(es)
        act_max = {
            "input": 0.0,
            "conv1": 0.0,
            "pool1": 0.0,
            "conv2": 0.0,
            "pool2": 0.0,
            "fc1": 0.0,
            "fc2": 0.0,
        }

        hooks = []

        def hook_fn(name):
            def _hook(_module, _inp, out):
                val = out.detach().abs().max().item()
                if val > act_max[name]:
                    act_max[name] = val
            return _hook

        hooks.append(fp_model.conv1.register_forward_hook(hook_fn("conv1")))
        hooks.append(fp_model.pool1.register_forward_hook(hook_fn("pool1")))
        hooks.append(fp_model.conv2.register_forward_hook(hook_fn("conv2")))
        hooks.append(fp_model.pool2.register_forward_hook(hook_fn("pool2")))
        hooks.append(fp_model.fc1.register_forward_hook(hook_fn("fc1")))
        hooks.append(fp_model.fc2.register_forward_hook(hook_fn("fc2")))

        with torch.no_grad():
            for idx, (images, _) in enumerate(calib_loader):
                images = images.to(device)
                act_max["input"] = max(act_max["input"], images.abs().max().item())
                fp_model(images)
                if idx >= 7:  # 8 * 128 = 1024 calibration images
                    break

        for h in hooks:
            h.remove()

        # Scales for activations (uint8 [0, 255] after ReLU/MaxPool, input in [0, 1] -> scale ~ 1/255)
        self.s_in = max(act_max["input"], 1e-6) / 255.0
        self.s_conv1 = max(act_max["conv1"], 1e-6) / 255.0
        self.s_pool1 = max(act_max["pool1"], 1e-6) / 255.0
        self.s_conv2 = max(act_max["conv2"], 1e-6) / 255.0
        self.s_pool2 = max(act_max["pool2"], 1e-6) / 255.0
        self.s_fc1 = max(act_max["fc1"], 1e-6) / 255.0
        self.s_fc2 = max(act_max["fc2"], 1e-6) / 255.0

        # Quantize weights (int8 [-128, 127]) and biases (int32 using act_scale * weight_scale)
        self.w_conv1_s = symmetric_int8_scale(fp_model.conv1.weight.data)
        self.w_conv1 = quantize_to_int8(fp_model.conv1.weight.data, self.w_conv1_s).to(device)
        self.b_conv1 = torch.round(
            fp_model.conv1.bias.data / (self.s_in * self.w_conv1_s)
        ).to(torch.int32).to(device)

        self.w_conv2_s = symmetric_int8_scale(fp_model.conv2.weight.data)
        self.w_conv2 = quantize_to_int8(fp_model.conv2.weight.data, self.w_conv2_s).to(device)
        self.b_conv2 = torch.round(
            fp_model.conv2.bias.data / (self.s_pool1 * self.w_conv2_s)
        ).to(torch.int32).to(device)

        self.w_fc1_s = symmetric_int8_scale(fp_model.fc1.weight.data)
        self.w_fc1 = quantize_to_int8(fp_model.fc1.weight.data, self.w_fc1_s).to(device)
        self.b_fc1 = torch.round(
            fp_model.fc1.bias.data / (self.s_pool2 * self.w_fc1_s)
        ).to(torch.int32).to(device)

        self.w_fc2_s = symmetric_int8_scale(fp_model.fc2.weight.data)
        self.w_fc2 = quantize_to_int8(fp_model.fc2.weight.data, self.w_fc2_s).to(device)
        self.b_fc2 = torch.round(
            fp_model.fc2.bias.data / (self.s_fc1 * self.w_fc2_s)
        ).to(torch.int32).to(device)

        self.w_fc3_s = symmetric_int8_scale(fp_model.fc3.weight.data)
        self.w_fc3 = quantize_to_int8(fp_model.fc3.weight.data, self.w_fc3_s).to(device)
        self.b_fc3 = torch.round(
            fp_model.fc3.bias.data / (self.s_fc2 * self.w_fc3_s)
        ).to(torch.int32).to(device)

    @staticmethod
    def _requant_u8(acc: torch.Tensor, in_scale: float, w_scale: float, out_scale: float) -> torch.Tensor:
        # ReLU + requantize accumulator -> uint8 [0, 255]
        pos = torch.clamp(acc, min=0.0)
        multiplier = (in_scale * w_scale) / out_scale
        q = torch.round(pos * multiplier).clamp(0, 255)
        return q.to(torch.uint8)

    @torch.no_grad()
    def predict(self, images: torch.Tensor) -> torch.Tensor:
        images = images.to(self.device)
        x = torch.round(images / self.s_in).clamp(0, 255).to(torch.float32)

        # Conv1 (exact integer sums in float32 for GPU kernel compatibility) + ReLU + Pool1
        acc1 = F.conv2d(x, self.w_conv1.to(torch.float32), bias=self.b_conv1.to(torch.float32))
        q1 = self._requant_u8(acc1, self.s_in, self.w_conv1_s, self.s_conv1).to(torch.float32)
        p1 = F.max_pool2d(q1, kernel_size=2, stride=2)

        # Conv2 + ReLU + Pool2
        acc2 = F.conv2d(p1, self.w_conv2.to(torch.float32), bias=self.b_conv2.to(torch.float32))
        q2 = self._requant_u8(acc2, self.s_pool1, self.w_conv2_s, self.s_conv2).to(torch.float32)
        p2 = F.max_pool2d(q2, kernel_size=2, stride=2)

        # Flatten + FC1 + ReLU
        flat = torch.flatten(p2, start_dim=1)
        acc_fc1 = F.linear(flat, self.w_fc1.to(torch.float32), bias=self.b_fc1.to(torch.float32))
        q_fc1 = self._requant_u8(acc_fc1, self.s_pool2, self.w_fc1_s, self.s_fc1).to(torch.float32)

        # FC2 + ReLU
        acc_fc2 = F.linear(q_fc1, self.w_fc2.to(torch.float32), bias=self.b_fc2.to(torch.float32))
        q_fc2 = self._requant_u8(acc_fc2, self.s_fc1, self.w_fc2_s, self.s_fc2).to(torch.float32)

        # FC3 logits
        logits = F.linear(q_fc2, self.w_fc3.to(torch.float32), bias=self.b_fc3.to(torch.float32))
        return logits.argmax(dim=1)


def main() -> None:
    device = torch.device("cuda" if torch.cuda.is_available() else "cpu")
    sw_dir = Path(__file__).resolve().parent
    data_dir = sw_dir / "data"
    ckpt_path = sw_dir / "checkpoints" / "lenet5_fp32.pt"

    transform = transforms.Compose([
        transforms.ToTensor(),
        transforms.Pad(padding=2, fill=0),
    ])

    train_dataset = datasets.MNIST(root=data_dir, train=True, download=False, transform=transform)
    test_dataset = datasets.MNIST(root=data_dir, train=False, download=False, transform=transform)

    train_loader = DataLoader(train_dataset, batch_size=128, shuffle=False)
    test_loader = DataLoader(test_dataset, batch_size=128, shuffle=False)

    fp_model = LeNet5(num_classes=10).to(device)
    fp_model.load_state_dict(torch.load(ckpt_path, map_location=device))

    q_model = QuantizedLeNet5(fp_model, train_loader, device)

    correct = 0
    total = 0
    for images, labels in test_loader:
        labels = labels.to(device)
        preds = q_model.predict(images)
        correct += (preds == labels).sum().item()
        total += labels.size(0)

    print(f"INT8 PTQ Test Accuracy: {100.0 * correct / total:.2f}%")


if __name__ == "__main__":
    main()