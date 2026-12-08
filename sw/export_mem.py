from pathlib import Path
import numpy as np
import torch
import torch.nn.functional as F
from torch.utils.data import DataLoader
from torchvision import datasets, transforms

from quantize import QuantizedLeNet5
from train import LeNet5


def to_hex_lines(arr: np.ndarray, bits: int) -> list[str]:
    """Convert signed or unsigned integer array into two's-complement hex lines."""
    mask = (1 << bits) - 1
    flat = arr.reshape(-1).astype(np.int64) & mask
    width = (bits + 3) // 4
    return [f"{val:0{width}X}" for val in flat]


def write_hex(path: Path, arr: np.ndarray, bits: int) -> None:
    lines = to_hex_lines(arr, bits)
    path.write_text("\n".join(lines) + "\n", encoding="utf-8")


@torch.no_grad()
def trace_single_image(q_model: QuantizedLeNet5, img_32x32: torch.Tensor) -> dict[str, np.ndarray]:
    """Run one 1x32x32 image and capture quantized intermediate & output tensors."""
    device = q_model.device
    images = img_32x32.unsqueeze(0).to(device)
    x_u8 = torch.round(images / q_model.s_in).clamp(0, 255).to(torch.uint8)
    x_f = x_u8.to(torch.float32)

    acc1 = F.conv2d(x_f, q_model.w_conv1.to(torch.float32), bias=q_model.b_conv1.to(torch.float32))
    q1 = q_model._requant_u8(acc1, q_model.s_in, q_model.w_conv1_s, q_model.s_conv1)
    p1 = F.max_pool2d(q1.to(torch.float32), kernel_size=2, stride=2).to(torch.uint8)

    acc2 = F.conv2d(p1.to(torch.float32), q_model.w_conv2.to(torch.float32), bias=q_model.b_conv2.to(torch.float32))
    q2 = q_model._requant_u8(acc2, q_model.s_pool1, q_model.w_conv2_s, q_model.s_conv2)
    p2 = F.max_pool2d(q2.to(torch.float32), kernel_size=2, stride=2).to(torch.uint8)

    flat = torch.flatten(p2, start_dim=1).to(torch.float32)
    acc_fc1 = F.linear(flat, q_model.w_fc1.to(torch.float32), bias=q_model.b_fc1.to(torch.float32))
    q_fc1 = q_model._requant_u8(acc_fc1, q_model.s_pool2, q_model.w_fc1_s, q_model.s_fc1)

    acc_fc2 = F.linear(q_fc1.to(torch.float32), q_model.w_fc2.to(torch.float32), bias=q_model.b_fc2.to(torch.float32))
    q_fc2 = q_model._requant_u8(acc_fc2, q_model.s_fc1, q_model.w_fc2_s, q_model.s_fc2)

    logits_i32 = F.linear(q_fc2.to(torch.float32), q_model.w_fc3.to(torch.float32), bias=q_model.b_fc3.to(torch.float32)).to(torch.int32)

    return {
        "input_u8": x_u8.squeeze(0).cpu().numpy(),
        "conv1_u8": q1.squeeze(0).cpu().numpy(),
        "pool1_u8": p1.squeeze(0).cpu().numpy(),
        "conv2_u8": q2.squeeze(0).cpu().numpy(),
        "pool2_u8": p2.squeeze(0).cpu().numpy(),
        "fc1_u8": q_fc1.squeeze(0).cpu().numpy(),
        "fc2_u8": q_fc2.squeeze(0).cpu().numpy(),
        "logits_i32": logits_i32.squeeze(0).cpu().numpy(),
    }


def main() -> None:
    device = torch.device("cuda" if torch.cuda.is_available() else "cpu")
    sw_dir = Path(__file__).resolve().parent
    data_dir = sw_dir / "data"
    ckpt_path = sw_dir / "checkpoints" / "lenet5_fp32.pt"
    export_dir = sw_dir / "export"
    export_dir.mkdir(parents=True, exist_ok=True)

    transform = transforms.Compose([
        transforms.ToTensor(),
        transforms.Pad(padding=2, fill=0),
    ])

    train_dataset = datasets.MNIST(root=data_dir, train=True, download=False, transform=transform)
    test_dataset = datasets.MNIST(root=data_dir, train=False, download=False, transform=transform)

    train_loader = DataLoader(train_dataset, batch_size=128, shuffle=False)

    fp_model = LeNet5(num_classes=10).to(device)
    fp_model.load_state_dict(torch.load(ckpt_path, map_location=device))

    q_model = QuantizedLeNet5(fp_model, train_loader, device)

    # Export weights (8-bit signed) and biases (32-bit signed)
    write_hex(export_dir / "conv1_weights.hex", q_model.w_conv1.cpu().numpy(), 8)
    write_hex(export_dir / "conv1_bias.hex", q_model.b_conv1.cpu().numpy(), 32)
    write_hex(export_dir / "conv2_weights.hex", q_model.w_conv2.cpu().numpy(), 8)
    write_hex(export_dir / "conv2_bias.hex", q_model.b_conv2.cpu().numpy(), 32)
    write_hex(export_dir / "fc1_weights.hex", q_model.w_fc1.cpu().numpy(), 8)
    write_hex(export_dir / "fc1_bias.hex", q_model.b_fc1.cpu().numpy(), 32)
    write_hex(export_dir / "fc2_weights.hex", q_model.w_fc2.cpu().numpy(), 8)
    write_hex(export_dir / "fc2_bias.hex", q_model.b_fc2.cpu().numpy(), 32)
    write_hex(export_dir / "fc3_weights.hex", q_model.w_fc3.cpu().numpy(), 8)
    write_hex(export_dir / "fc3_bias.hex", q_model.b_fc3.cpu().numpy(), 32)

    # Export first 10 test images + golden reference for image 0
    sample_lines = []
    for idx in range(10):
        img, label = test_dataset[idx]
        write_hex(export_dir / f"input_img_{idx}.hex", torch.round(img / q_model.s_in).clamp(0, 255).to(torch.uint8).numpy(), 8)
        trace = trace_single_image(q_model, img)
        pred = int(np.argmax(trace["logits_i32"]))
        sample_lines.append(f"img_{idx}: true_label={label}, q_pred={pred}, logits={trace['logits_i32'].tolist()}")

        if idx == 0:
            golden_path = export_dir / "golden_img_0.txt"
            with golden_path.open("w", encoding="utf-8") as f:
                for k, arr in trace.items():
                    f.write(f"=== {k} (shape={arr.shape}) ===\n")
                    f.write(" ".join(str(v) for v in arr.reshape(-1).tolist()) + "\n\n")

    (export_dir / "samples.txt").write_text("\n".join(sample_lines) + "\n", encoding="utf-8")
    print(f"Exported weights, biases, sample images, and golden tensors to: {export_dir}")


if __name__ == "__main__":
    main()