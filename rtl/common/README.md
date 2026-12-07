# Common RTL Primitives (`rtl/common/`)

Reusable, parameterized SystemVerilog building blocks shared across neural network layers.

## Modules
- **Compute:** Fixed-point multiply-accumulate (`mac`), processing element (`pe`), and adder trees
- **Memory & Buffering:** Sliding-window line buffers, window shift registers, synchronous FIFOs, and dual-port M10K RAM/ROM wrappers
- **Nonlinear & Reduction:** ReLU / quantized activation units, 2×2 max/average pooling units, requantization/scaling shifters, and argmax comparator