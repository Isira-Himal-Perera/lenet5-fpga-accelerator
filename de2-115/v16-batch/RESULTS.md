# V16 results and outstanding checks

This is a simulation and software evaluation. There is no V16 Quartus timing, fitted resource, board power or measured cable throughput claim.

## Regressions

- Compiled scheduler.c with Zig 0.14.1 for RV32I. The ROM contains 22 instructions. The scheduling simulation counted 100,000 fetches, launches and saves with mocked completion signals.
- Verilator 5.054 ran the integrated test with the CPU, DMA, CNN and a functional burst memory model. It verified 100 ordered predictions, 1,000 signed logits and 1,576 pooled bytes from ten reference examples. The 33-image cases include bank-crossing input reads, reversed non-slot-aligned sources, highest logical slot and replay.
- The independent diagnostic passed a simulated two-pattern sweep and detected a corrupted final word in bank 3. Tcl framing with mocked JTAG, descriptor encoding, overlap and alignment rejection, ROM packing and synthetic delay calculations also passed.
- Direct board lint completed with warnings including inherited index widths, optional unconnected CPU ports and mixed timescales. Platform Designer generation and fitting require Quartus. Read VALIDATION.md before attempting them.

## Latency

At an assumed 50 MHz, 3,442 core cycles equal 68.84 microseconds. The simulated 33-image high-slot case averaged 13,761.6 images/s through its final prediction. The V15 repository reported 13,509.8 on its high-slot case. V16 also exercises a different scatter layout. Treat the roughly 1.9% difference as indicative only. Neither number includes upload, final spill or host readout.

| Interval | Begin | End | Cycles | Microseconds |
|---|---:|---:|---:|---:|
| Conv1 and Pool1 | 2 | 1040 | 1038 | 20.76 |
| Conv2 and Pool2 | 182 | 2896 | 2714 | 54.28 |
| FC1 | 752 | 2950 | 2198 | 43.96 |
| FC2 | 2950 | 3347 | 397 | 7.94 |
| FC3 | 3347 | 3438 | 91 | 1.82 |
| Decision and completion | 3438 | 3442 | 4 | 0.08 |

The first two cycles are launch and reset. Convolutions and FC1 overlap. These intervals include stalls. See [example profile](results/profile.html), [pooled channels](results/inspection.html), [raw records](results/profile.csv) and [test summary](results/simulation.txt).

## Accuracy

On the Keras MNIST test split the original V15 and V16 default integer models both predicted 9,903 of 10,000 correctly (99.03%). Independent sliding-window summation and batched matrix multiplication produced identical confusion matrices. The optional one-epoch QAT checkpoint predicted 9,897 correctly (98.97%). Its 100-record regression and an additional 100 distinct MNIST images matched the updated integer reference. The original weights remain the default. The baseline and first-epoch confusion matrices are baseline.csv and experiments/qat-epoch1.csv.

The second epoch reached 9,898 correct (98.98%) and passed the 100-record regression with its own exported model. Its checkpoint and matrix are in experiments/qat-epoch2.npz and experiments/qat-epoch2.csv. Neither experimental checkpoint demonstrated a test accuracy improvement. Treat these as exploratory comparisons. Use a separate validation split for subsequent model selection.

The default V16 integrated RTL simulation completed 100 batches of 100 distinct MNIST images. All 10,000 predicted classes and 100,000 logits matched the integer reference exactly. The simulated network classified 9,903 correctly. The testbench bypasses JTAG and uses the functional SDRAM model.
