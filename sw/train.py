from pathlib import Path
import torch
import torch.nn as nn
import torch.nn.functional as F
from torch.utils.data import DataLoader
from torchvision import datasets, transforms


class LeNet5(nn.Module):
    """Hardware-friendly LeNet-5 expecting 32x32 single-channel inputs."""

    def __init__(self, num_classes: int = 10) -> None:
        super().__init__()
        self.conv1 = nn.Conv2d(1, 6, kernel_size=5, stride=1, padding=0)     # 32x32 -> 28x28x6
        self.pool1 = nn.MaxPool2d(kernel_size=2, stride=2)                   # 28x28x6 -> 14x14x6
        self.conv2 = nn.Conv2d(6, 16, kernel_size=5, stride=1, padding=0)    # 14x14x6 -> 10x10x16
        self.pool2 = nn.MaxPool2d(kernel_size=2, stride=2)                   # 10x10x16 -> 5x5x16
        self.fc1 = nn.Linear(16 * 5 * 5, 120)                                # 400 -> 120
        self.fc2 = nn.Linear(120, 84)                                        # 120 -> 84
        self.fc3 = nn.Linear(84, num_classes)                                # 84 -> 10

    def forward(self, x: torch.Tensor) -> torch.Tensor:
        x = F.relu(self.conv1(x))
        x = self.pool1(x)
        x = F.relu(self.conv2(x))
        x = self.pool2(x)
        x = torch.flatten(x, start_dim=1)
        x = F.relu(self.fc1(x))
        x = F.relu(self.fc2(x))
        logits = self.fc3(x)
        return logits


def get_dataloaders(data_dir: Path, batch_size: int = 128) -> tuple[DataLoader, DataLoader]:
    # 28x28 MNIST + Pad(2) => 32x32 input matching classic LeNet-5 spatial dimensions
    transform = transforms.Compose([
        transforms.ToTensor(),
        transforms.Pad(padding=2, fill=0),
    ])

    train_dataset = datasets.MNIST(root=data_dir, train=True, download=True, transform=transform)
    test_dataset = datasets.MNIST(root=data_dir, train=False, download=True, transform=transform)

    pin_memory = torch.cuda.is_available()
    train_loader = DataLoader(train_dataset, batch_size=batch_size, shuffle=True, pin_memory=pin_memory)
    test_loader = DataLoader(test_dataset, batch_size=batch_size, shuffle=False, pin_memory=pin_memory)
    return train_loader, test_loader


@torch.no_grad()
def evaluate(model: nn.Module, loader: DataLoader, device: torch.device) -> tuple[float, float]:
    model.eval()
    criterion = nn.CrossEntropyLoss()
    total_loss = 0.0
    correct = 0
    total = 0

    for images, labels in loader:
        images, labels = images.to(device), labels.to(device)
        logits = model(images)
        loss = criterion(logits, labels)
        total_loss += loss.item() * labels.size(0)
        preds = logits.argmax(dim=1)
        correct += (preds == labels).sum().item()
        total += labels.size(0)

    return total_loss / total, 100.0 * correct / total


def main() -> None:
    torch.manual_seed(42)
    device = torch.device("cuda" if torch.cuda.is_available() else "cpu")
    print(f"Using device: {device}")

    sw_dir = Path(__file__).resolve().parent
    data_dir = sw_dir / "data"
    ckpt_dir = sw_dir / "checkpoints"
    ckpt_dir.mkdir(parents=True, exist_ok=True)
    ckpt_path = ckpt_dir / "lenet5_fp32.pt"

    train_loader, test_loader = get_dataloaders(data_dir, batch_size=128)
    model = LeNet5(num_classes=10).to(device)

    optimizer = torch.optim.Adam(model.parameters(), lr=1e-3, weight_decay=1e-4)
    scheduler = torch.optim.lr_scheduler.CosineAnnealingLR(optimizer, T_max=10)
    criterion = nn.CrossEntropyLoss()

    best_acc = 0.0
    epochs = 10

    for epoch in range(1, epochs + 1):
        model.train()
        running_loss = 0.0
        for images, labels in train_loader:
            images, labels = images.to(device), labels.to(device)
            optimizer.zero_grad()
            logits = model(images)
            loss = criterion(logits, labels)
            loss.backward()
            optimizer.step()
            running_loss += loss.item() * labels.size(0)

        scheduler.step()
        train_loss = running_loss / len(train_loader.dataset)
        test_loss, test_acc = evaluate(model, test_loader, device)

        if test_acc > best_acc:
            best_acc = test_acc
            torch.save(model.state_dict(), ckpt_path)

        print(
            f"Epoch {epoch:02d}/{epochs:02d} | "
            f"Train Loss: {train_loss:.4f} | "
            f"Test Loss: {test_loss:.4f} | "
            f"Test Acc: {test_acc:.2f}%"
        )

    print(f"Best Test Accuracy: {best_acc:.2f}% (saved to {ckpt_path})")


if __name__ == "__main__":
    main()