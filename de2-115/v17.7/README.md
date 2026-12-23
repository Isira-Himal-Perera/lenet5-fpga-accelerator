# V17.7 · Streaming LeNet on DE2-115

Simulation passed on Linux. The Quartus project generator targets Cyclone IV E EP4CE115F29C7. Platform Designer generation and Quartus fitting completed successfully. External memory timing and physical board validation remain pending.

## Ubuntu 24.04

From the repository root, use a complete checkout with V16, V17.3 and V17.5 present. Install dependencies once.

```bash
sudo apt update
sudo apt install -y build-essential python3-venv tcl
python3 -m venv ~/lenet177
source ~/lenet177/bin/activate
python3 -m pip install numpy pillow verilator==5.54.0
bash de2-115/v17.7/test.sh
bash de2-115/v17.7/compare.sh
```

Expect 203 predictions, 1,630 scores and PASS mock transport. The second script measures the V17.5 baseline. To build with Quartus Lite 23.1 and Cyclone IV support, start at the repository root.

```bash
cd de2-115/v17.7
export PATH="$HOME/intelFPGA_lite/23.1std/quartus/bin:$HOME/intelFPGA_lite/23.1std/quartus/sopc_builder/bin:$PATH"
python3 prepare.py && bash project/platform.sh
cd project
quartus platform.qpf
qsys-edit lenet_v177.qsys
```

The last two commands open the Quartus project (.qpf) and the generated Platform Designer system (.qsys). Close one before opening the other or use separate terminals. Inspect Tools > Netlist Viewers > RTL Viewer for supervisor and bridge. Review platform_output for fitter resources, setup, hold, unconstrained ports and ignored assignments. Check that the processor and image memory survived synthesis.

## Windows 11

For simulation install Ubuntu through Windows Subsystem for Linux from administrator PowerShell with `wsl --install -d Ubuntu-24.04`. Restart if prompted. Inside Ubuntu, use a checkout in your Linux home and follow the Ubuntu simulation commands. For native compilation install Python 3 with the py launcher and Quartus Lite with Cyclone IV support. From the Windows checkout root in PowerShell run

```powershell
powershell -NoProfile -ExecutionPolicy RemoteSigned -File .\de2-115\v17.7\build.ps1 -QuartusRoot 'C:\intelFPGA_lite\23.1std\quartus'
```

Adjust the installation directory. Open project/platform.qpf under v17.7 in Quartus. Windows commands have not been independently tested.

## Inference pipeline

```mermaid
flowchart TD
  Host[Computer] --> Receiver
  Receiver -->|All uploads| SDRAM[Four interleaved banks]
  Receiver -->|Live copy| Buffers[Two image buffers]
  SDRAM -->|Stored and replay| Buffers
  CPU[PicoRV32 scheduler] -->|Launch| Core
  Buffers --> Core[32 x 32 pixels]
  Core --> A[5 x 5 convolution and pooling]
  A -->|14 x 14 x 6| B[5 x 5 convolution and pooling]
  B -->|5 x 5 x 16| D[Dense 400 to 120 to 84 to 10]
  D --> Winner[Highest score]
  Winner -->|Stored| SRAM[Result memory]
  Winner -->|Live| Computer
  SRAM --> Computer
```

Use --live to duplicate each accepted group of 16 bytes into a free buffer while writing the same pixels to external memory. The final write acknowledgement publishes the frame. The next frame may arrive during inference. Two outstanding frames apply backpressure. Keep the live host window at two to avoid blocking result reads. After live mode use --replay with the same count to check the stored copy.

Controller trace in cycles after launch (see project/capture): reset 1, convolution 1 at 2, convolution 2 at 1041, dense 1 at 2897, dense 2 at 2951, dense 3 at 3348, reductions at 3439 and 3440, decision at 3441 and done at 3442. These are controller states. Convolution 2 and dense 1 consume earlier outputs as they become available.

## Operation

V17.7 uses all four existing synchronous dynamic random-access memory (SDRAM) banks for input. The 131,072 frames of 1,024 bytes each span all four banks. For word address W the bank is W[3:2], row W[24:12], column {W[11:4],W[1:0]}. Every 16 bytes rotate banks. Reload data when changing versions. The controller always reads two adjacent aligned bursts per pair starting on bank 0 or 2. It activates the partner three clocks after the first activation and issues reads five clocks apart. Writes remain single words. Verify actual device timings and controller margins before deployment. Burst reads still use the original 32-bit bus. Each 16-byte burst now writes one 128-bit row in one cycle instead of 16 byte writes. A registered lane index selects a pixel from that row. The two working buffers still take turns. Check embedded block consumption and the new selector path after fitting.

The separate 2 MiB static random-access memory (SRAM) stores results while the processor schedules the next inference. The host collects stored results after batch completion. Live mode bypasses this storage and can stall on slow host reads. Commands are bounded to one memory span. Retain V17.5 for continuous ring operation across that boundary.

| Mode | Maximum frames per command | Output per frame |
|---|---:|---|
| Stored compact | 131072 | 16 bytes |
| Stored wide | 32768 | 64 bytes |
| Live | 131072 | 64 bytes |

Three little-endian header bytes precede the pixels. Bits 17..0 hold count, 20..18 are zero, 21 selects wide, 22 live, 23 replay. Live excludes both flags. Replay omits all pixel bytes and requires the last completed dataset count since reset. A rejected header locks the interface until reset. Compact unsigned words are digit, duration, elapsed ticks and zero-based ticket. Wide inserts ten signed scores after digit and appends received and busy cycles. Counters wrap after 2^32 cycles. Stored elapsed time starts at execution and ends at processor retirement before final archive completion. Live elapsed time includes upload.

## Reproduce and interpret

At 50 MHz with ideal memory models, V17.5 measured 5151 cycles, V17.6 measured 4197 and V17.7 stored measured 4005 from the final input write acknowledgement to the first done signal. Live skips the read. Add 3442 inference cycles to the displayed DIRECT launch delay. Refresh and processor polling affect the exact latency. Host transfer time is excluded. Tests repeat ten samples, check all digits and wide scores, and exercise replay, live mode and invalid count. The simulations use direct module connections and a mock cable. They do not validate placement, electrical timing, maximum depth or accuracy across a new dataset.

## Board procedure after timing review

Check the SRAM pin list against the exact board schematic and Terasic DE2-115 manual table 4-27. Verify voltages, data bus turnaround, write pulse, address and data setup/hold and read access times for both memories. External timing constraints are incomplete. A successful internal fit alone is insufficient. Validate both memories before relying on predictions. Tests overwrite external memory. In Quartus Programmer select the correct board and load project/platform_output/platform.sof (the volatile SRAM Object File configuring the FPGA). Press KEY0 once before the first upload. Keep power on and do not reset between upload and replay.

From this version directory with Quartus tools on PATH run the following after validation. In Windows PowerShell use py -3 instead of python3 with NumPy installed.

```bash
python3 board_test.py --count 40 --wide
python3 board_test.py --count 40 --replay --wide
python3 board_test.py --count 40 --replay
python3 board_test.py --count 40 --live
```

The host repeats ten reference images and checks results. Replay recreates the local reference file but transmits only the header and result requests. Start small. A failed transfer may require reset and re-upload.

For your own image, supply a 32 by 32 bright digit on black. Prepare offline with python3 board_test.py --image digit.png --live --prepare-only. Remove --prepare-only only after hardware validation. Use --replay --wide with the same image to compare all ten scores after rereading memory.

## Quartus compilation results

Compiled using Quartus Prime Lite 23.1std.1.

Target device: Cyclone IV E EP4CE115F29C7.

| Resource | Usage | Utilization |
|---|---:|---:|
| Logic elements | 60,984 / 114,480 | 53% |
| Registers | 46,797 / 114,480 | 41% |
| Memory bits | 1,313,519 / 3,981,312 | 33% |
| M9K blocks | 189 / 432 | 44% |
| Embedded 9-bit multipliers | 454 / 532 | 85% |
| Pins | 135 / 529 | 26% |
| PLLs | 0 / 4 | 0% |

### Timing

- Clock frequency: 50 MHz
- Worst internal setup slack: +1.138 ns
- Worst internal hold slack: +0.129 ns
- Constrained internal timing passed.
- External memory timing remains incomplete.

### Simulated performance

- Neural inference: 3,442 cycles
- Neural inference latency: 68.84 microseconds
- Direct post-upload latency: 69.62 microseconds
- Stored first-image latency: 80.10 microseconds

These measurements exclude computer communication time
and require physical board validation.

[Compilation reports](reports/)
