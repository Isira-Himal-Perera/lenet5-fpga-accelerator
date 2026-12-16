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
| V6 | FC1 channel and offset counters | 58.62 | 39% | +2.941 | 10335 |
| V7 | Wider dense layers | 58.19 | 41% | +2.815 | 9803 |
| V8.1 | Parallel convolution and shared scaling | 55.84 | 40% | +2.091 | 6843 |
| V9 | Window overlap and wider dense layers | 57.15 | 42% | +2.502 | 4737 |
| V10 | Onboard HEX0 prediction | 54.56 | 42% | +1.670 | 4737 |
| V11 | Stream Pool2 into FC1 and display cycles | 57.54 | 45% | +2.620 | 3966 |

V6 through V11 use UART counter values in this table. Subtract one cycle for core time. V8 failed synthesis. Use V11 for the first board test. V9 uses 472 multiplier elements compared with 428 for V8.1. See [V9 reports](results/v9) and [V10 reports](results/v10), [V11 reports](results/v11) and [V11 simulation](verification.txt).

## V6 Resource Utilization

| Resource | Used | Available |
|---|---:|---:|
| Logic Elements | 45130 | 114480 |
| Registers | 33680 | 114480 |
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

## V6 timing at 50 MHz

| Model | Setup slack (ns) | Hold slack (ns) |
|---|---:|---:|
| Slow 85 °C | +2.941 | +0.357 |
| Slow 0 °C | +4.268 | +0.353 |
| Fast 0 °C | +11.411 | +0.146 |

The core took 10,334 simulated cycles. The UART bridge counted 10,335 including completion sampling. At 50 MHz that gives 206.7 µs, excluding host transfers. Physical validation remains pending.

[Fit summary](results/v6/board.fit.summary) · [Timing summary](results/v6/board.sta.summary) · [Simulation](results/v6/verification.txt)

V11 uses 51,228 logic elements, 39,926 registers and 472 multiplier elements. Core latency fell from 4,736 to 3,965 cycles at 50 MHz. The minimum hold slack was +0.144 ns.
