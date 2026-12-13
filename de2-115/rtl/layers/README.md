# Layer Modules (`rtl/layers/`)

Synthesizable SystemVerilog modules implementing the computational stages of LeNet-5.

## Modules
- `conv1/` — 5×5 convolution engine (1 → 6 channels)
- `pool1/` — 2×2 spatial downsampling (28×28 → 14×14)
- `conv2/` — 5×5 multi-channel convolution engine (6 → 16 channels)
- `pool2/` — 2×2 spatial downsampling (10×10 → 5×5)
- `fc/` — Matrix-vector multiplication datapath and controllers for FC1 (400→120), FC2 (120→84), and FC3 (84→10)