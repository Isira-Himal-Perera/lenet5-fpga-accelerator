# V17.5 · Streaming LeNet on DE2-115

Simulation passed on Linux. The Quartus project generator targets Cyclone IV E EP4CE115F29C7. Platform Designer generation and Quartus fitting passed. External memory timing and board operation remain unverified. V17.5 is the latest fitted revision.

## Ubuntu 24.04

From the repository root, use a complete checkout with V16 and V17.3 present. Install dependencies once.

```bash
sudo apt update
sudo apt install -y build-essential python3-venv tcl
python3 -m venv ~/lenet175
source ~/lenet175/bin/activate
python3 -m pip install numpy verilator==5.54.0
bash de2-115/v17.5/test.sh
```

Expect seven passes of 40 predictions and 400 scores, the ring and mailbox messages and PASS mock transport. The runner prepares the design, compiles two simulations and checks the host packet format. To build with Quartus Lite 23.1 and Cyclone IV support, start at the repository root.

```bash
cd de2-115/v17.5
export PATH="$HOME/intelFPGA_lite/23.1std/quartus/bin:$HOME/intelFPGA_lite/23.1std/quartus/sopc_builder/bin:$PATH"
python3 prepare.py && bash project/platform.sh
cd project
quartus platform.qpf
qsys-edit lenet_v175.qsys
```

The last two commands open the Quartus project (.qpf) and the generated Platform Designer system (.qsys). Close one before opening the other or use separate terminals. Inspect Tools > Netlist Viewers > RTL Viewer for supervisor and bridge. Review platform_output for fitter resources, setup, hold, unconstrained ports and ignored assignments. Check that the processor and image memory survived synthesis.

## Windows 11

For simulation install Ubuntu through Windows Subsystem for Linux from administrator PowerShell with `wsl --install -d Ubuntu-24.04`. Restart if prompted. Inside Ubuntu, use a checkout in your Linux home and follow the Ubuntu simulation commands. For native compilation install Python 3 with the py launcher and Quartus Lite with Cyclone IV support. From the Windows checkout root in PowerShell run

```powershell
powershell -NoProfile -ExecutionPolicy RemoteSigned -File .\de2-115\v17.5\build.ps1 -QuartusRoot 'C:\intelFPGA_lite\23.1std\quartus'
```

Adjust the installation directory. Open project/platform.qpf under v17.5 in Quartus. Windows commands have not been independently tested.

## Queue and memory map

The frame queue occupies the full address space of the existing synchronous dynamic random-access memory (SDRAM) controller. No external static random-access memory (SRAM) is required. Keep the two 1,024-byte working buffers inside the FPGA. One is used for classification while the other can be filled. The larger queue absorbs input bursts. It does not add another LeNet engine or remove the cable bottleneck.

| Bank | Frame indices | Byte addresses inclusive |
|---|---|---|
| 0 | 0–32,767 | 0x00000000–0x01FFFFFF |
| 1 | 32,768–65,535 | 0x02000000–0x03FFFFFF |
| 2 | 65,536–98,303 | 0x04000000–0x05FFFFFF |
| 3 | 98,304–131,071 | 0x06000000–0x07FFFFFF |

Each frame is 32 by 32 grayscale bytes. The 25-bit word address concatenates the low 17 bits of a frame ticket with an 8-bit word offset. The 32-bit unsigned difference between received and retired counters distinguishes full from empty even at ticket wrap. The final acknowledged write publishes a frame. The scheduler releases a slot after moving its result to the output register. Results stream to the host as 64-byte records. There is no persistent archive, reserved result region or replay mode. Do not share this memory with another application.

## Verification scope

The SystemVerilog hardware and testbench sources (.sv) exercise six starts including all bank transitions, final slot wrap and 32-bit rollover. Each run sends 40 frames and checks all write and read addresses, ordered results, prefetch and concurrent upload. The full threshold is tested by temporarily setting counters in simulation. The seventh run uses the direct board wrapper and sends all 40 frames before collecting results. Ten examples repeat four times per run. Host packet tests use a mock cable. These checks do not exercise 131,072 inferences, electrical timing or the Quartus-generated interconnect.

## Host and board

From this directory, prepare a file of repeated test images without accessing a board using

```bash
python3 board_test.py --prepare-only --count 131072 --window 131072
```

This writes 134,217,728 bytes to project/frames.bin on the computer. The project folder and sw are generated locally. The window sets the maximum number of submitted frames whose records have not been collected. The default is 40. A larger window delays the first readout, and the single output register can stall inference. Use a small window for interactive operation. A full window is a capacity experiment.

Before programming, verify the board revision, memory part, pin assignments, clock phase and external read/write timing. The inherited constraints omit external delays by default. For measured timing bounds use the V17.1 guide before recompiling. This design overwrites SDRAM. Program project/platform_output/platform.sof (volatile FPGA configuration image) via Quartus Programmer only after validation. Use one L175 target and tap KEY0 before each run. Install NumPy and put quartus_stp on PATH. On Windows use py -3 in place of python3.

```bash
python3 board_test.py --count 40 --window 40
# After a successful short test, reset again before a larger run
python3 board_test.py --count 10000 --window 256
```

The test checks ordered predictions, all scores and core cycles against known examples. Long transfers may take considerable time. Raw records overwrite project/results.bin each run. Treat 32-bit timing counters as modular values that wrap every 85.9 seconds at 50 MHz.

## Quartus compilation results

Compiled on 22 December 2026 using Quartus Prime Lite 23.1std.1.

| Resource | Result |
|---|---:|
| Device | EP4CE115F29C7 |
| Logic elements | 60,396 (53%) |
| Registers | 46,535 |
| Memory bits | 1,313,519 (33%) |
| M9K blocks | 187 (43%) |
| 9-bit multiplier equivalents | 454 (85%) |
| PicoRV32 logic cells | 1,188 |
| Clock frequency | 50 MHz |
| Worst internal setup slack | +1.832 ns |
| Worst internal hold slack | +0.132 ns |
| Addressable image slots | 131,072 |

Quartus fitting passed. External SDRAM timing remains
incompletely constrained. Physical operation and full-capacity
testing are pending.

[Compilation summaries](reports/)
