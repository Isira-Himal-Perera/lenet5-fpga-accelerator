# Top-Level Integration (`rtl/top/`)

Top-level accelerator datapath, global finite-state machine (FSM) / layer scheduler, and external board/host interfaces.

## Responsibilities
- Interconnects layer modules and intermediate feature-map buffers
- Controls layer-by-layer execution, weight loading, and inference handshaking (`start`, `busy`, `done`, `pred_digit`)
- Wraps the core accelerator for FPGA I/O (e.g., Avalon-MM / AXI bridge, UART, or on-board switches/7-segment display test wrapper)