# Board qualification for V16

## What you can verify without hardware

From the V16 de2 folder run `bash test.sh` and `bash check.sh`. The first uses the real PicoRV32, compiled ROM, DMA and CNN. The RAM model samples commands on the inverted edge, checks BL4 mode, alignment, refresh spacing and interrupted bursts. It models neither electrical timing nor all JEDEC constraints. Tcl transport tests use a mock probe. The scheduler-only test uses mock peripherals. The separate memory diagnostic simulation covers 2,048 words in each bank, followed by a deliberate corruption in the fourth beat at word 0x18007ff. The failing burst begins at 0x18007fc.

## Timing inputs for the actual board

V16 has no verified Quartus fit, SDRAM timing or board results. Do not reuse a V15 SOF or timing summary. Confirm the fitted SDRAM part number, speed grade, PCB revision, 32-bit wiring and supply standards. The BL4 controller assumes sequential burst mode with CAS latency 2, four write beats, auto-precharge, 50 MHz, and an inverted forwarded clock. Verify tRCD, tRP, tRAS, tRC, tWR, refresh interval and clock-to-output against the actual data sheet at all corners. Recheck address and data setup/hold, bus turnaround and read capture. Look for unconstrained paths and failing slack in both the diagnostic and classifier fits.

Use a JSON object containing these fields, all times in ns. Include worst-case trace variations across all applicable pins.

| Key | Required value |
|---|---|
| part, revision | Exact nonempty identifiers |
| clock | [min, max] flight time to DRAM clock |
| read | [min, max] DQ return flight time |
| write | [min, max] flight time for write data, address and commands |
| tac | [earliest data transition, latest valid data] from the SDRAM edge, using the part's output hold and access specifications |
| setup, hold | Worst-case input requirements at the SDRAM |

Run `python3 timing.py /path/to/board.json` from de2. It creates local board-delays.tcl. Source clock flight is included once in the read budget. The write budget is relative to the forwarded clock at the FPGA pin. Review the generated numbers and the reference edges in TimeQuest. Separate groups or per-pin bounds may be needed. The generator does not establish timing closure. board.sdc requires the bounds, and platform.sh checks the file before build. Review every SDC diagnostic even if Quartus produces an SOF.

## Bench sequence

1. Back up any data required from SDRAM. **Programming memcheck immediately overwrites all 128 MiB.** Compile with `quartus_sh --flow compile memcheck` and check timing before programming check_output/memcheck.sof. Tap KEY0 to restart. HEX0 should progress from dash to P. F is failure and a persistent dash is inconclusive. Repeat over several resets.
2. Build with `bash platform.sh`. Inspect Platform Designer connections and the fitted timing report. The alternate direct project uses `quartus_sh --flow compile board`. Review pin assignments including JP7 and the forwarded clock. A pass of the separate diagnostic cannot qualify another fit.
3. Program platform_output/platform.sof and reset with KEY0. Check the USB-Blaster using jtagconfig. Run `python3 batch.py --inspect`, then `python3 batch.py --count 33 --base 99967` and repeat that last command with `--replay`. Copy board-results.csv and HTML to separate files after each run. Compare all logits and timestamps. Check unordered addresses with the example in README.md.
4. For full accuracy use `python3 batch.py --mnist /path/to/idx` with the uncompressed original test files. Verify every logit with `python3 evaluate.py /path/to/mnist.npz --board board-results.csv` using identical MNIST ordering. Log board revision, SDRAM marking, bitstream, slack, warnings, mismatch counts, core and elapsed cycles, and host time. Host timing includes STP startup, transfer and readout but excludes preparation and reporting.
5. After reset, power loss, reconfiguration, bad descriptors or transfer failure, reload the original data. A malformed header or source address puts the control FSM in a fail-closed state requiring reset. A JTAG timeout alone cannot diagnose the cause. Replay trusts the caller to identify already loaded data.
