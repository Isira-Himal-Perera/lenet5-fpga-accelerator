# Software & Quantization (`sw/`)

Python scripts for model training, post-training quantization (PTQ) / quantization-aware training (QAT), hardware memory initialization file export, and bit-exact golden reference generation.

## Planned Structure
- `train.py` — Train LeNet-5 on MNIST and evaluate floating-point baseline accuracy
- `quantize.py` — Quantize weights, biases, and activations to fixed-point and verify quantized accuracy
- `export_mem.py` — Export quantized parameters and test images into `.hex` / `.mem` / `.mif` files for RTL ROM/RAM initialization
- `golden_model.py` — Bit-exact integer/fixed-point reference model generating per-layer expected outputs for RTL testbenches