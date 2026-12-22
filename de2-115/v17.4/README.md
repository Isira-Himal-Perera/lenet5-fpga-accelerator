# V17.4 · Streaming LeNet on DE2-115

Simulation passed on Linux. The Quartus project generator targets Cyclone IV E EP4CE115F29C7. Platform Designer generation, fitting, external memory timing and board operation still require verification. Keep V16 as the fitted baseline.

## Ubuntu 24.04

From the repository root, use a complete checkout with V16 and V17.3 present. Install dependencies once.

```bash
sudo apt update
sudo apt install -y build-essential python3-venv tcl
python3 -m venv ~/lenet174
source ~/lenet174/bin/activate
python3 -m pip install numpy verilator==5.54.0
bash de2-115/v17.4/test.sh
```

Expect two passes of 40 predictions and 400 scores, the ring and mailbox messages and PASS mock transport. The runner prepares the design, compiles two simulations and checks the host packet format. To build with Quartus Lite 23.1 and Cyclone IV support, start at the repository root.

```bash
cd de2-115/v17.4
export PATH="$HOME/intelFPGA_lite/23.1std/quartus/bin:$HOME/intelFPGA_lite/23.1std/quartus/sopc_builder/bin:$PATH"
python3 prepare.py && bash project/platform.sh
cd project
quartus platform.qpf
qsys-edit lenet_v174.qsys
```

The last two commands open the Quartus project (.qpf) and the generated Platform Designer system (.qsys). Close one before opening the other or use separate terminals. Inspect Tools > Netlist Viewers > RTL Viewer for supervisor and bridge. Review platform_output for fitter resources, setup, hold, unconstrained ports and ignored assignments. Check that the processor and image memory survived synthesis.

## Windows 11

For simulation install Ubuntu through Windows Subsystem for Linux from administrator PowerShell with `wsl --install -d Ubuntu-24.04`. Restart if prompted. Inside Ubuntu, use a checkout in your Linux home and follow the Ubuntu simulation commands. For native compilation install Python 3 with the py launcher and Quartus Lite with Cyclone IV support. From the Windows checkout root in PowerShell run

```powershell
powershell -NoProfile -ExecutionPolicy RemoteSigned -File .\de2-115\v17.4\build.ps1 -QuartusRoot 'C:\intelFPGA_lite\23.1std\quartus'
```

Adjust the installation directory. Open project/platform.qpf under v17.4 in Quartus. Windows commands have not been independently tested.

## Data flow and verification

The Python generator stages the V16 board pin settings, memory controller, trained parameters, timing, serial and display modules, and the V17.3 scheduler under project and sw. These generated directories are ignored. Edit sources outside them. The settings file (.qsf) selects the generated system. Tool Command Language scripts (.tcl) define components, their source files and connections. The timing constraints (.sdc) define the internal and forwarded clocks. External input and output delay bounds are still missing by default.

```mermaid
flowchart TD
    Host <-->|L174 mailbox| Serial
    Serial <-->|bytes| Bridge
    Supervisor[PicoRV32 scheduler] <-->|control| Bridge
    Bridge <-->|four frame slots| SDRAM
    Bridge --> A[Even image buffer]
    Bridge --> B[Odd image buffer]
    A --> CNN[LeNet inside bridge]
    B --> CNN
    CNN -->|scores| Bridge
    CNN -->|status| Display
```

The bridge latches the next committed slot during inference and fills the opposite image bank. The latched slot stays fixed across retirement. The processor still launches and retires frames in order. Output stalls delay retirement. A full queue stops new input. Reads and writes share one memory controller. See the V17.3 README for the unchanged 64-byte result layout.

The SystemVerilog (.sv) tests use ideal external memory. The first test checks buffer isolation, actual read and write overlap with inference, a full queue, a pause and ordered restart. At 50 MHz it reached 7,815.3 frames/s versus V17.3 at 7,570.1 under the same stalls. Each inference took 3,442 cycles. The second uses direct board wiring with simulated source/probe registers, checks sequence wrap and final HEX0, and reached 9,597.0 frames/s with different pacing. Both repeat the same ten images four times. These rates exclude real cable delays. The third test mocks the cable to check transport framing. None exercises the generated Quartus interconnect.

## Later board smoke test

Verify board revision, JP7, pin assignments, memory part, board delays and timing paths before deployment. If measured bounds are available, use the V17.1 timing guide and place local-delays.tcl in project before recompiling. The simulation runner does not qualify external timing. The smoke test overwrites external memory. Use a dedicated board session.

After validation program the generated platform_output/platform.sof (volatile configuration image) from project using Quartus Programmer. Tap KEY0 before each run. With Quartus tools on PATH and NumPy installed, run `python3 board_test.py` from v17.4 on Ubuntu or `py -3 board_test.py` there in Windows PowerShell. The host sends 40 known frames with two outstanding at most to avoid blocking the mailbox. It expects one L174 target. Reset after any interrupted transfer. HEX0 shows the prediction and HEX4 through HEX7 show the display timer. The 32-bit tick counter wraps after about 85.9 seconds at 50 MHz, so the verifier may reject a slow cable run. Do not use the V16 uploader.
