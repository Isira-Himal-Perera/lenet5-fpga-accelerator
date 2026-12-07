# SystemVerilog Testbenches (`sim/tb/`)

Self-checking SystemVerilog testbenches for unit-level, layer-level, and end-to-end network verification.

## Verification Strategy
- **Unit Testbenches:** Verify MAC arithmetic, saturation/rounding, line-buffer window alignment, and pooling edge cases
- **Layer Testbenches:** Compare RTL layer outputs cycle-by-cycle against bit-exact golden tensors exported from `sw/`
- **Top-Level Testbench:** Run full MNIST test frames through the complete LeNet-5 pipeline and verify predicted class indices