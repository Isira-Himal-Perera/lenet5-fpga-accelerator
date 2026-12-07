# Documentation (`docs/`)

Design specifications, architecture diagrams, and hardware implementation notes for the Cyclone V LeNet-5 accelerator.

## Contents
- **Architecture & Datapath:** Block diagrams, memory hierarchy (M10K BRAM allocation), and PE scheduling
- **Fixed-Point Precision:** Quantization bit-widths (`Qm.n` / `INT8`), accumulator widths, and rounding/saturation rules
- **Resource & Timing Reports:** Quartus Prime Fitter utilization (ALMs, DSP blocks, M10K bits) and `Fmax` summaries