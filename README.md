# LeNet-5 FPGA Accelerator (Intel Cyclone V)

Hardware accelerator for the LeNet-5 convolutional neural network implemented in SystemVerilog for an Intel Cyclone V FPGA to classify **32×32 grayscale digit images (`0`–`9`)**, featuring fixed-point quantization, cycle-accurate verification testbenches, and a Python golden reference model.

## Repository Layout
- `docs/` — Architecture diagrams, fixed-point specifications, and synthesis/timing reports
- `sw/` — PyTorch/NumPy training, quantization scripts, weight `.hex`/`.mem` exporters, and golden vectors
- `rtl/` — Synthesizable SystemVerilog RTL (`common/`, `layers/`, `top/`)
- `sim/` — Layer-level and full-network SystemVerilog testbenches and simulation scripts
- `fpga/` — Intel Quartus Prime project files, timing constraints (`.sdc`), and pin assignments

## Network Overview (LeNet-5)
| Layer | Operation | Input Shape | Output Shape |
| :--- | :--- | :--- | :--- |
| **Conv1** | 5×5 Conv (6 filters, stride 1) + Activation | 32×32×1 | 28×28×6 |
| **Pool1** | 2×2 Subsampling / Pooling (stride 2) | 28×28×6 | 14×14×6 |
| **Conv2** | 5×5 Conv (16 filters, stride 1) + Activation | 14×14×6 | 10×10×16 |
| **Pool2** | 2×2 Subsampling / Pooling (stride 2) | 10×10×16 | 5×5×16 |
| **FC1** | Fully Connected (400 → 120) + Activation | 400 | 120 |
| **FC2** | Fully Connected (120 → 84) + Activation | 120 | 84 |
| **FC3** | Fully Connected (84 → 10) + Argmax | 84 | 10 |