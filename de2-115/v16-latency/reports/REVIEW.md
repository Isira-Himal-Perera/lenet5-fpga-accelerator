# V16 validation and measured comparison

## Measurement boundaries

Both versions were simulated with Questa Altera Starter FPGA Edition
2025.2 at a 20 ns period. Times below are cycle counts divided by 50 MHz.
The testbench instantiates PicoRV32, the scheduler, the full CNN and
the SDRAM controller. The external RAM is a behavioral model.

| Metric | V15 | V16 | Change |
|---|---:|---:|---:|
| Core cycles | 3,442 | 2,470 | 972 fewer |
| Core latency | 68.84 µs | 49.40 µs | −28.24% |
| Reciprocal core rate | 14,526.4/s | 20,242.9/s | +39.35% |
| Mean request cycles | 9,495.32 | 4,701.51 | −50.49% |
| Mean request latency | 189.9064 µs | 94.0302 µs | −50.49% |
| Reciprocal mean request time | 5,265.8/s | 10,634.9/s | +101.96% |
| Sampled MNIST classification in RTL | 99/100 | 99/100 | identical |
| Full MNIST integer model | 9,903/10,000 | 9,903/10,000 | same model |

The matched single-image benchmark warms up the SDRAM for 11,500 clocks.
It times a six-byte header, 1,024 pixel bytes, all processing and storage,
and the entire 64-byte response with the receiver ready. It alternates slot
parity. Both versions use the same ideal SDRAM model in this benchmark.
Every hundredth image of the MNIST test set is included, starting at zero.
The 16 additional stress vectors cover zeros, full scale, alternating columns
and seeded random images. These stress vectors are excluded from the mean.
Both designs matched every signed score on all 116 inputs.

A preliminary V16 RTL run without concurrent upload and before changing SDRAM
read capture took 5,690.84 clocks on the same workload. Together the upload
pipeline and the later read capture removed another 989.33 clocks on average.
This is a joint measurement. It cannot isolate the individual effects.

The record-level elapsed counter begins after upload and ends at prediction.
The first-frame cache moves input writes into upload, so this counter alone
overstates the end-to-end speedup. Neither measurement includes USB-Blaster,
JTAG polling, host processing or physical SDRAM validation. Reciprocal rates
are arithmetic conversions, not measured sustained board throughput.

## Numerical checks

The exported V15 and V16 parameter files match byte for byte. Unpacking all
five V16 weight ROM layouts reconstructs the integer model weights exactly.
The original 100-record test uses ten examples repeatedly and checks bank
crossing, maximum slots and replay. Its scores are matched against the V15
CSVs. The independent reference for intermediate activations uses the
unchanged integer model, checked against the saved input, six tensors and
logits for image zero. The separate inspection transfer checks every pooled
byte via the host-facing debug port.

The complete 10,000-image accuracy measurement runs the Python integer model.
The samples used for RTL score verification do not establish a full-set RTL
accuracy measurement. The firmware scheduling test uses mock peripherals
for 100,000 slots and the host framing test uses mock JTAG calls.

## Integrated batch measurements

The final integrated run adds 7.5 ns to SDRAM data returns in simulation.
All 100 frames passed direct comparisons for Conv1, Pool1, Conv2, Pool2,
FC1, FC2, the ten logits and the predicted class. The memory diagnostic
also detected the injected failure. See [test output](../TESTS.txt).

| Elapsed through prediction | V15 | V16 |
|---|---:|---:|
| Fresh inspection, clocks | 6,319 | 2,513 |
| Bank crossing, 33 images, clocks | 122,157 | 87,267 |
| Bank crossing, images/s | 13,507.2 | 18,907.5 |
| High slots, images/s | 13,509.8 | 18,910.3 |
| Replay, images/s | 13,509.4 | 18,461.5 |

V15 rows use the archived V15 simulations. Fresh 33-image bank-crossing
throughput increased 39.98%. Replay still retrieves the first image from
SDRAM. The matched byte-interface comparison above uses ideal RAM for both
versions and is the preferred single-request measurement.

## Quartus fit and timing

The final V16 build is the direct board revision, targeting Cyclone IV E
EP4CE115F29C7 in Quartus Prime Lite 25.1std.0 Build 1129. It completed with
zero errors and 140 warnings. The V15 comparison is the supplied 23.1
Platform Designer build. Tool and integration differences can affect
placement, inference of memories, timing and resource counts. The separate
V16 Platform Designer build passed before the SDRAM retiming. Its earlier
programming file was set aside. Rebuild it to validate the final revision.

| Fitted quantity | V15 | V16 | Device capacity |
|---|---:|---:|---:|
| Logic elements | 80,652 | 83,406 | 114,480 |
| Total registers | 62,698 | 65,457 | — |
| Dedicated logic registers | 62,698 | 65,375 | 114,480 |
| Embedded 9-bit multiplier equivalents | 454 | 526 | 532 |
| Memory bits | 1,323,743 | 500,469 | 3,981,312 |
| M9K blocks | 188 | 78 | 432 |
| Slow 85 °C internal Fmax | 57.99 MHz | 56.73 MHz | — |
| Worst internal setup | +2.755 ns | +2.372 ns | — |
| Worst internal hold | +0.101 ns | +0.129 ns | — |

Use the [fitter](board.fit.summary) rather than the synthesis estimate.
Only six multiplier elements remain. The additional arithmetic reduces
the cycle count at the operating clock but decreases the reported internal
Fmax by 1.26 MHz. The limiting setup path runs from the inspection address
ROM through the pooled-feature selection logic to map_byte_q[4]. It
remains active during debug reads and is timed normally. The smallest hold
margin is at the fast 0 °C corner. All 39 TNS entries in the [STA summary](board.sta.summary)
are zero. [Worst paths per corner](paths.txt) come from margins.tcl.

## SDRAM timing scope

An initial direct fit with the original rising-edge capture missed input
setup by 1.243 ns even under a zero-delay probe. The final design samples
on the falling edge and registers the transfer back to the rising edge.
The fitter packed 32 input and 50 output registers into I/O buffers.

| Paths | Assumed external delay, ns | Worst setup, ns | Worst hold, ns |
|---|---:|---:|---:|
| Read DQ | 0 to 7.5 | +5.835 | +2.700 |
| Write data, enables, address and commands | −1.5 to 2.5 | +3.963 | +8.037 |

These are post-fit margins under a provisional design envelope. The Cyclone IV
device datasheet covers the FPGA. Board-specific memory access, setup and
hold times and trace skew still need confirmation. Verify the inverted
forwarded clock, round-trip read delays, data bus release, signal integrity
and drive strength before hardware use. Only reserved JTAG TDI, TMS and
TDO remain unconstrained. No SDRAM I/O paths were false-pathed.

Quartus warnings include missing explicit drive strength and slew assignments,
3.3 V interface requirements, unused PicoRV32 signals, fixed SDRAM control
pins and ROM inference diagnostics. During fitting Quartus also read the
default board.sdc after io16.sdc and redefined the same clocks. The final
standalone timing analysis loaded io16.sdc, which sources board.sdc, with
zero warnings. The optional Platform Designer and memcheck revisions need
their own timing checks before programming. No hardware was programmed.
