# LeNet-5 FPGA Accelerator Performance

## Target Hardware

- Board: Terasic DE2-115
- FPGA: Intel Cyclone IV E EP4CE115F29C7N
- Target clock: 50 MHz
- Development environment: Quartus Prime Lite 23.1
- Functional simulation: Verilator

## Optimization Progress

| Version | Optimization | Fmax (MHz) | Logic Usage | Setup Slack (ns) | Cycles |
|---|---|---:|---:|---:|---:|
| V1 | Initial implementation | 14.00 | 80% | -51.447 | 10287 |
| V2 | Pipelined convolution | 19.30 | 40% | -31.812 | 10307 |
| V3 | Pipelined Argmax | 36.12 | 40% | -7.683 | 10309 |
| V4 | Feature map address ROM | 42.10 | 39% | -3.752 | 10309 |
| V5 | Pipelined fully connected layers | 49.09 | 40% | -0.369 | 10335 |

## V5 Resource Utilization

| Resource | Used | Available |
|---|---:|---:|
| Logic Elements | 45573 | 114480 |
| Registers | 33679 | 114480 |
| Memory Bits | 1329536 | 3981312 |
| 9-bit Multiplier Elements | 433 | 532 |

## Verification

- Python reference model passed.
- All ten bundled MNIST test images passed.
- All classification scores matched.
- Intermediate feature maps matched.
- 1012 Argmax test cases passed.
- UART communication simulation passed.
- Quartus compilation and fitting completed successfully.

## Current Status

V5 achieves a reported worst-case Fmax of 49.09 MHz.
Timing closure at 50 MHz remains pending.
Physical FPGA validation remains pending.

## Next Optimization

Replace division and modulo operations in FC1 address
generation with dedicated channel and offset counters.
