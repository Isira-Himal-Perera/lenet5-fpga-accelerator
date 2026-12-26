# V17.9 • Memory capture candidate for DE2-115

This additive revision leaves V17.7 intact. It requires V16 and V17.3 for source generation. V17.9.1 bundles the V17.8 standalone testbench and diagnostic under memtest. The standalone test uses V17.9 dram.sv and the V16 clock module. No sibling V17.8 directory is required. The classifier is unchanged. The version-specific README is the change log. Keep V17.7 as the live-only fallback. Do not use V17.7 stored or replay scores as verified results.

## V17.9.1 build results

On 26 December 2026, Quartus Prime Lite 23.1std.1 on Ubuntu completed the EP4CE115F29C7 build with 0 errors and 163 warnings. The fit used 60,853 logic elements, 46,845 registers, 1,329,887 memory bits and 454 of 532 embedded 9-bit multiplier elements. Worst internal clk50 setup and hold slack were +2.286 ns and +0.132 ns at 50 MHz. All five standalone memory simulation cases passed.

External SDRAM and SRAM bounds were absent, so timing.py blocked sign-off. Review the incomplete I/O assignments and inferred rp[3:0] latch warning before board acceptance. Physical stored and replay tests remain pending.

## Evidence and hypothesis

The physical V17.7 report on Windows with Quartus Lite 20.1.1 shows three single live passes and ten live frames passing all 100 scores. Three stored and three replay runs failed despite digit 7, correct ticket and 3,442 clocks. Variable scores on the same replay suggest corruption in a path shared by stored and replay. Both memories participate, so those results alone do not identify the failing chip.

V17.7 sampled the returning synchronous dynamic random-access memory (SDRAM) data bus on a rising internal edge, nominally only 10 ns after the forwarded launch edge. That budget includes clock routing, both board paths, memory access and input setup. The old ideal testbench changed data instantly. With a synthetic 13 ns return delay and the old dram.sv in the new harness, the first sample reload comparison failed at byte 296 (bank 2, beat 2, lane 0). This is a simulated example, not a measurement on the board. The old control run also returned digit 7 with wrong scores.

V17.9 registers all 32 input bits on the falling internal edge and transfers them to positive-edge logic half a cycle later. This targets a nominal 20 ns launch-to-sample interval. It trades setup margin for hold margin. An input register placement hint is present, but verify placement in the compiled fit. The forwarded clock remains inverted. Do not change the clock phase independently of the capture schedule.

## Controller review

* Power-up wait is approximately 220 microseconds at 50 MHz. Precharge all, two refreshes and mode register 0x222 follow. This requests sequential four-word reads, column latency two and single-word writes. Check support on the fitted devices.
* Relative to first READ at cycle 0, the first activation is at -2 and partner activation at +1. Partner READ stays at +5. On the forwarded clock the first words launch at +2 and +7. On internal falling edges the four captures are +3 through +6 and +8 through +11, relative to the forwarded READ. Each register value enters the assembler on the following rising edge. BEAT1 now issues the second READ. BEAT3 and SECOND3 acknowledge only after the fourth capture.
* Auto-precharge remains selected by address bit 10. Writes drive only the write command interval. The controller waits through RELEASE_BUS. Refresh is requested at age 330 when idle, with six clocks between refresh commands during initialization. Validate refresh deferral, row active time, write recovery, precharge and bus release against actual parts over temperature. No physical margin is assumed.
* READ latches rd on acknowledgement. UNPACK writes a 128-bit row and advances rp by 16 bytes. The final row starts at 1008. loaded is set on its write edge, and the scheduler checks target and ready before launch. Prefetch pins target until completion. The diagnostic uses the same synchronous image read port while idle, before any inference. It borrows the high debug address bit in this generated core only.
* Static random-access memory (SRAM) output timing is unchanged. A full record uses 32 halfwords. Write enable is registered low for two clocks, data advances at counter 4 and reads sample at counter 3. Confirm enable and data timing physically. Bypass below separates this path from classification.
* The same PicoRV32 scheduler, arithmetic and unchanged verify.py are used. transfer.tcl accepts EP4CE115 or 020F70DD and still requires exactly one L177. The generated system is lenet_v179. Never send diagnostic commands to an old L177 bitstream.

## Ubuntu • from repository root

    cd de2-115/v17.9
    python3 -m venv ~/lenet179
    source ~/lenet179/bin/activate
    python3 -m pip install numpy pillow verilator==5.54.0
    bash test.sh
    RETURN_NS=1 bash test.sh
    bash memory.sh
    Q="$HOME/intelFPGA_lite/23.1std/quartus"
    export PATH="$Q/bin:$Q/sopc_builder/bin:$PATH"
    python3 prepare.py && bash project/platform.sh
    python3 timing.py

Install build-essential, tcl and python3-venv if needed. Run simulations before compiling because test.sh regenerates project files. Simulation uses a mock link and simplified memories. For the old-controller comparison, in a disposable V17.9 copy replace only dram.sv with V17.7's and run bash test.sh with its default 13 ns delay. A reload failure is expected. Never program that control build.

## Windows PowerShell • from repository root

    Set-Location de2-115/v17.9
    py -3 -m pip install numpy pillow
    $q = 'C:\intelFPGA_lite\20.1\quartus'
    $env:Path = "$q\bin64;$q\bin;$q\sopc_builder\bin;$env:Path"
    powershell -NoProfile -ExecutionPolicy RemoteSigned -File .\build.ps1 -QuartusRoot $q
    py -3 timing.py

Adjust the installed directory. Use Ubuntu under Windows Subsystem for Linux for simulation. The Windows build remains unverified for this revision. If compilation succeeds, the generated programming image is project/platform_output/platform.sof. Open project/platform.qpf in Quartus and project/lenet_v179.qsys in Platform Designer. A new fit is required. The archive contains no compiled programming file.

## Timing review before board testing

internal.sdc is a Synopsys Design Constraints file for internal analysis only. timing.py generates external constraints into project/board.sdc when bounds.json exists. Without validated bounds the audit deliberately blocks. Copy bounds.example.json to bounds.json and supply derived [min,max] in nanoseconds plus provenance. Rebuild after changing any bound. Never enter zeros just to bypass this check.

Obtain the board revision, both SDRAM markings and SRAM marking with speed suffix, device data sheets, board clock and data flight-time ranges, and the actual post-fit reports. Check Terasic's DE2-115 manual tables 4-27 and 4-28 against your revision. https://www.terasic.com.tw/attachment/archive/502/DE2_115_User_manual.pdf

Reference SDRAM input delays to dram50 at the forwarded pin. Include clock flight plus earliest output change or latest valid data plus return flight. For outputs use maximum data flight plus setup minus minimum clock flight, and minimum data flight minus hold minus maximum clock flight. Bound command and data groups conservatively or split them. Account for uncertainty once. The asynchronous SRAM group delays are only a screening model relative to clk50. Check address and enable to valid data, pulse widths, data hold and bidirectional turnaround separately using pin arrival times. The summary script cannot certify these.

In Tools > Timing Analyzer update the fitted netlist, read constraints and run Report Clocks, Report Unconstrained Paths and Report Timing. Check minimum and maximum paths from every DRAM_DQ to dq_sample, falling-to-rising transfers to rd, outputs to memory and both SRAM directions at all corners. Check negative slack, ignored constraints and input register placement. Do not claim closure from the 50 MHz internal summary.

## Physical test • overwrites both memories

After electrical and timing review, use Tools > Programmer, USB-Blaster, JTAG, select the new platform.sof and Program/Configure. Press KEY0 once. Use the version directory. On Ubuntu substitute python3 for py -3.

    jtagconfig
    py -3 board_test.py --count 1 --live
    py -3 diagnose.py --reads 5
    py -3 diagnose.py --patterns --reads 3
    py -3 acceptance.py

No reset between an upload and replay. A rejected header requires reset and a fresh upload. The scripts save input, direct buffer, reloads and result records under project/diag-* and report mismatches, first byte, expected and observed values, bank, burst, beat, lane and changes between reads. Each diagnostic uses slot zero. Patterns span all four banks and all beats, not all storage addresses. Use V17.8 separately for broader address testing. It replaces the classifier and uses the earlier controller.

Service headers are little endian. 01 00 04 uploads one frame and returns the 1,024 direct buffer bytes. 01 00 84 reloads the saved single frame and returns the same byte range without rewriting. 01 00 A8 runs a single replay and returns a wide result directly without SRAM. Normal 01 00 A0 archives and drains the wide replay. These tests check different paths.

| Observation | Next investigation |
|---|---|
| Direct bytes fail | Check host packing, diagnostic read port and cable. |
| Direct passes but reload fails | Check SDRAM write, retention, capture and row reconstruction. |
| Bytes pass but bypass fails | Check launch, bank ownership and scores at done. |
| Repeated bypass passes but archives fail | Inspect SRAM bus and drain. Repeat because each command reloads independently. |
| All pass | Run acceptance.py and repeat after cold starts. Retain timing evidence. |

Signal Tap: use a separate fit and 50 MHz acquisition clock. Trigger first on READ cmd=5, probe ba, a, state, delay_count, dq_sample, rd, ack, burst, rp, target and loaded. Expect 64 row writes before first stored launch. In a separate capture trigger on done and compare scores before spill with the host record. Probe SRAM_ADDR, SRAM_DQ, SRAM_WE_N and SRAM_OE_N during saving and DRAIN. Use external instrumentation for pin-level phase and margin. Signal Tap alone cannot resolve analog timing.

acceptance.py runs 1, 10 and 40 frames in live and stored wide modes, three trials each with three replay checks after each upload. Every ticket, all scores, digit and 3,442-cycle duration must match. Keep raw logs, the exact revision, and fit and timing reports. Do not publish a hardware-verified tag until physical checks pass.

## Local simulation record

Verilator 5.54.0, synthetic data delays 1 ns and 13 ns. Both runs passed 203 standard predictions and 1,630 standard scores plus a separate 10-score bypass record. First stored load-to-launch was 587 cycles and inference 3,442. Direct and reload checks covered the first sample plus 37 patterns. The standalone reduced-depth simulation detected the missing acknowledgement and each injected memory fault. See evidence/ for summaries. These simulations do not model individual device output hold times, printed circuit board skew, bidirectional contention or post-fit delays.
