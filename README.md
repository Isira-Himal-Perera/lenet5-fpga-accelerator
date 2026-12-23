# LeNet-5 FPGA Accelerator

## V17.7 — Bank-interleaved LeNet-5 accelerator

[Architecture, simulation and build instructions](de2-115/v17.7/)

- PicoRV32 supervised inference
- Four-bank SDRAM interleaving
- Direct image loading and simultaneous storage
- 128-bit internal image buffers
- External SRAM result storage
- Dataset replay
- Simulated direct first-image latency of 69.62 microseconds
- Physical board and external memory timing validation pending


## V17.5 · Expanded external image queue

[Ubuntu and Windows instructions](de2-115/v17.5/)

The circular buffer now addresses 131,072 grayscale frames across 128 MiB of external memory. One LeNet engine continues to classify one frame at a time. Quartus fitting passed. Physical board validation remains pending.

## V17.4 · Previous streaming accelerator

[Simulation, Quartus and board instructions for Ubuntu and Windows](de2-115/v17.4/)

PicoRV32 schedules a four-slot queue with next-frame prefetch. Two Linux simulations passed, each checking 40 predictions and 400 scores. Quartus fitted 60,354 logic elements, 187 M9K blocks and 454 nine-bit multiplier equivalents. Worst internal 50 MHz setup and hold margins were +1.955 ns and +0.135 ns. External timing and physical testing remain open.

## V17.3 · Continuous stream simulation

[Ubuntu and Windows instructions](de2-115/v17.3/) · [Separate memory diagnostic](de2-115/v17/)

PicoRV32 schedules frames from a four-slot circular queue. Uploads can overlap inference and results return individually. The simulation checked 40 predictions and 400 scores using ten repeated examples. V16 remains the fitted accelerator. External memory timing and board tests remain open.

## V16 · Earlier fitted accelerator for DE2-115

[Build and run](de2-115/v16/) · [Simulation evidence](de2-115/v16/TESTS.txt) · [Board validation](de2-115/v16/VALIDATION.md)

PicoRV32 schedules one LeNet engine. While it classifies one digit, hardware reads the next frame from external synchronous dynamic random-access memory (SDRAM) in four-word bursts. Two alternating 1,024-byte buffers share two M9K on-chip memory blocks. The host can split a line of separated digits into frames. Four timestamps per result help identify where time is spent.

Quartus Prime Lite 23.1std.1 fitted the Platform Designer build for Cyclone IV E EP4CE115F29C7 on 22 December 2026 with 0 errors and 149 warnings.

| Fitted resource or internal timing | V15 | V16 |
|---|---:|---:|
| Logic elements | 80,652 | 60,194 |
| Registers | 62,698 | 46,595 |
| Memory bits | 1,323,743 | 1,340,127 |
| M9K blocks | 188 | 190 |
| 9-bit multiplier equivalents | 454 | 454 |
| Worst setup slack at 50 MHz | +2.755 ns | +1.737 ns |
| Worst hold slack at 50 MHz | +0.101 ns | +0.126 ns |

V16 uses 25.4% fewer logic elements. The internal clock meets the reported constraints. **External SDRAM timing remains open.** Quartus reported 34 unconstrained input ports and 51 unconstrained output ports across the design. Board operation and throughput remain unverified.

Simulation checked 100 records from ten repeated examples, 1,000 scores and 1,576 feature bytes. The 33-frame high-slot run reached 13,638.2 images per second through the last prediction, excluding upload, final result write and readback. The 100,000-slot test used mock peripherals.

From the repository root after installing the [dependencies](de2-115/v16/) and setting the Quartus path

```bash
cd de2-115/v16/de2
bash test.sh
bash platform.sh
cat platform_output/platform.{fit,sta}.summary
```

## V17 · Memory diagnostic in development

[Run the four-word burst test](de2-115/v17/). V16 remains the accelerator build. Earlier revisions follow below.

## V15.1 · Maintenance
The V15 folder keeps the prior arithmetic, isolates new test output in sim_output, sizes memory commands explicitly and optionally loads local board timing bounds. The archived reports describe the original V15 fit.

## V15 · PicoRV32 batch processing on DE2-115

[Source and setup](de2-115/v15-batch/) · [Fitter summary](de2-115/v15-batch/reports/platform.fit.summary) · [Timing review](de2-115/v15-batch/reports/REVIEW.md) · [Memory test and evaluation](de2-115/v15-batch/VALIDATION.md)

The processor schedules reads, launches and result writes. One LeNet engine classifies the current image while the transfer hardware fills the other buffer. Up to 100,000 slots are addressable. The full schedule was tested with mock peripherals. Integrated simulation checked 100 records using ten distinct examples.

The Platform Designer build fitted with 80,652 logic elements and 454 embedded 9-bit multiplier equivalents. Internal 50 MHz timing passed. External memory timing and physical operation remain unverified.

From the repository root on Ubuntu with the dependencies in the setup guide installed:

```bash
cd de2-115/v15-batch/de2
bash test.sh
bash check.sh
bash platform.sh
```

## V13 · Previous implementation


A RISC-V controlled System-on-Chip for handwritten digit
recognition using a hardware-accelerated LeNet-5 neural network.

## Target Hardware

| Parameter | Specification |
|---|---|
| Development board | Terasic DE2-115 |
| FPGA | Cyclone IV E |
| Device | EP4CE115F29C7 |
| Processor | PicoRV32 RISC-V |
| Clock | 50 MHz |
| Toolchain | Quartus Prime Lite 23.1 |
| Communication | JTAG |
| Input | 32 × 32 grayscale image |
| Output | Predicted digit and ten class scores |

## Documentation

- [Complete Study Guide v3.0](docs/LeNet-Study-Guide-v3.0.pdf)
- [V13 Source Code](de2-115/v13-riscv/)
- [V13 Quartus Reports](de2-115/reports/v13-riscv/)
- [V12 Implementation](de2-115/v12-jtag/)

## System Architecture

```mermaid
flowchart TD
    PC[Host Application] <--> J[JTAG Mailbox]
    J <--> B[Communication Bridge]
    CPU[PicoRV32 RISC-V] <--> C[Control Registers]
    ROM[Firmware ROM] --> CPU
    RAM[Register File] <--> CPU
    C <--> B
    B --> I[Image Memory]
    I --> CNN[LeNet-5 Accelerator]
    CNN --> B
    CNN --> D[Seven Segment Displays]
```

## Platform Designer Components

| Component | Responsibility |
|---|---|
| timing | Clock and reset management |
| serial | JTAG communication |
| bridge | Image buffering and packet handling |
| cnn | Neural network computation |
| display | Prediction and execution time |
| supervisor | RISC-V firmware-based control |

## Neural Network Architecture

```mermaid
flowchart TD
    A[32x32 Input] --> B[Convolution 1]
    B --> C[Max Pooling 1]
    C --> D[Convolution 2]
    D --> E[Max Pooling 2]
    E --> F[Fully Connected 120]
    F --> G[Fully Connected 84]
    G --> H[Fully Connected 10]
    H --> I[Argmax]
    I --> J[Predicted Digit]
```

## RISC-V Processor

The PicoRV32 processor executes embedded firmware to
coordinate accelerator execution.

- Monitor image availability
- Check accelerator readiness
- Authorize inference
- Monitor completion
- Acknowledge completed transactions

### Memory Map

| Address | Function |
|---|---|
| 0x000–0x023 | Firmware instruction ROM |
| 0x100 | Accelerator control and status |

### Processor Resource Utilization

| Resource | Processor | Complete Supervisor |
|---|---:|---:|
| Logic cells | 1,064 | 1,099 |
| Registers | 429 | 430 |
| Memory bits | 1,024 | 1,024 |
| M9K blocks | 1 | 1 |
| Dedicated multipliers | 0 | 0 |

## Performance and Resource Comparison

| Resource | V12 Platform | V13 RISC-V |
|---|---:|---:|
| Logic elements | 58,038 | 59,285 |
| Logic utilization | 51% | 52% |
| Registers | 45,405 | 45,835 |
| Memory bits | 1,329,887 | 1,330,911 |
| M9K blocks | 187 | 188 |
| Embedded multiplier elements | 454 | 454 |
| Maximum reported frequency | 55.36 MHz | 56.09 MHz |
| Setup slack | 1.935 ns | 2.170 ns |
| Hold slack | 0.094 ns | 0.134 ns |

## Inference Performance

| Metric | Result |
|---|---:|
| Operating frequency | 50 MHz |
| Core clock cycles | 3,441 |
| Core inference latency | 68.82 microseconds |
| Simulated processor launch overhead | 15–19 clocks |

Core latency excludes host communication and image preprocessing.

## Ubuntu Build Instructions

```bash
cd de2-115/v13-riscv/de2

export PATH="$HOME/intelFPGA_lite/23.1std/quartus/bin:$HOME/intelFPGA_lite/23.1std/quartus/sopc_builder/bin:$PATH"

bash test.sh
bash build.sh
quartus board.qpf
```

## Windows PowerShell Build Instructions

```powershell
Set-Location de2-115/v13-riscv/de2

$q = "C:\intelFPGA_lite\23.1std\quartus"

$env:Path = "$q\bin64;$q\bin;$q\sopc_builder\bin;$env:Path"

qsys-script '--search-path=./ip/**/*,$' --script=generate.tcl
quartus_sh --flow compile board
quartus board.qpf
```

Adjust installation paths where necessary.
Windows commands have not been independently tested.

## Hardware Visualization

Open Platform Designer:

```bash
qsys-edit lenet_v12.qsys
```

The original system filename is retained for compatibility.

| Visualization | Quartus Menu |
|---|---|
| Architecture | Tools → Netlist Viewers → RTL Viewer |
| State machines | Tools → Netlist Viewers → State Machine Viewer |
| Physical logic | Tools → Netlist Viewers → Technology Map Viewer |
| FPGA placement | Tools → Chip Planner |
| Pin assignments | Assignments → Pin Planner |
| Resource utilization | Processing → Compilation Report |

## Verification Status

- [x] SystemVerilog implementation
- [x] Platform Designer integration
- [x] RISC-V processor integration
- [x] Two consecutive simulation requests
- [x] Quartus synthesis and fitting
- [x] Timing requirements met on constrained paths
- [ ] Physical FPGA validation
- [ ] End-to-end hardware benchmarking
- [ ] Review remaining synthesis warnings and JTAG constraints

Full V13 compilation completed with zero errors and
136 warnings.

## Third-Party Components

[PicoRV32](https://github.com/YosysHQ/picorv32)
by Claire Xenia Wolf. Original license retained in source.

---

## Previous Implementation and Host Application

<!-- V13-END -->

# LeNet-5 V12 on the Terasic DE2-115

Draw or upload one handwritten digit. The Cyclone IV E FPGA classifies it, shows the digit on **HEX0** and the core clock count on **HEX7–HEX4**, then returns ten class scores and optional feature maps to the Python app.

**One USB-Blaster cable carries programming, images and results.** Supply power separately. V12 uses JTAG throughout. Leave the DB9 port disconnected.

| What you want to do | Start here |
|---|---|
| Trace one inference clock by clock | [FSM walkthrough](de2-115/reports/v12-platform/FSM-Guide.md) · [Offline HTML lab](de2-115/reports/v12-platform/V12-FSM-Lab.html) |
| Explore RAM, DSPs, RTL and timing | [Quartus guide for Ubuntu and Windows](de2-115/reports/v12-platform/Quartus-Visualizations.md) · [Full Platform Designer reports](de2-115/reports/v12-platform/V12-Platform-Reports.zip) |
| Run the demo without Git or a compiler | [Precompiled V12 ZIP](#v12-quick-start-with-the-precompiled-design) |
| Use a fresh or existing Git checkout | [Get V12 with Git](#get-v12-with-git) |
| Try sample images on a laptop | [Software test](#software-test) |
| Program the board and compare predictions | [Hardware test](#hardware-test) |
| Change the RTL or host app | [Development workflow](#development-workflow) |
| Use the older two-cable UART design | [V11 guide and historical downloads](de2-115/V11-UART.md) |

**Build status** · Simulation and Quartus compilation passed. Physical JTAG testing is pending. The simulated core takes **3,441 cycles at 50 MHz (68.82 µs)**. The app also shows the total JTAG session time, including Quartus startup and transfers.

## V12 quick start with the precompiled design

[Download the V12 JTAG board ZIP](https://raw.githubusercontent.com/Isira-Himal-Perera/lenet5-fpga-accelerator/main/de2-115/deployment/v12-jtag/LeNet5-V12-JTAG-Board-Test.zip) · [SHA-256](de2-115/deployment/v12-jtag/SHA256SUMS) · [Ubuntu instructions](de2-115/deployment/v12-jtag/README.md)

Extract the whole ZIP, keeping `de2` and `sw` together. Open a terminal in the folder containing `START-HERE.txt`, run `cd de2`, then continue with [Python setup](#python-setup). The ZIP includes the compiled `output_files/board.sof`. You can skip cloning and compilation.

## Get V12 with Git

On Ubuntu, install the basic tools once.

```bash
sudo apt update
sudo apt install -y git unzip python3 python3-venv python3-tk
```

**New checkout** · Open a terminal in the parent directory where you want to keep the project.

```bash
git clone --branch main https://github.com/Isira-Himal-Perera/lenet5-fpga-accelerator.git
cd lenet5-fpga-accelerator
```

**Existing checkout** · Open a terminal at the repository root. Save any local changes first. If the pull reports divergent history, review it before proceeding.

```bash
git status
git switch main && git pull --ff-only origin main
git log -1 --oneline
```

Choose **one** of these routes from the repository root. The V12 source folder is `de2-115/v12-jtag/de2`. The shorter path `de2-115/de2` opens the legacy UART project.

### A. Use the compiled Git package

Use this for a board demo. Verify the ZIP from your checkout and unpack it outside the working tree. Keep the same terminal open.

```bash
cd de2-115/deployment/v12-jtag &&
sha256sum -c SHA256SUMS &&
demo=$(mktemp -d "$HOME/lenet-v12-demo-XXXXXX") &&
unzip -q LeNet5-V12-JTAG-Board-Test.zip -d "$demo" &&
cd "$demo/de2" &&
pwd
```

Expect `LeNet5-V12-JTAG-Board-Test.zip: OK`. Save the printed directory for next time. A later `git pull` updates the repository ZIP. Repeat extraction to use the new demo.

### B. Work directly from source

Use this for editing, simulation or a fresh FPGA build.

```bash
cd de2-115/v12-jtag/de2
```

The Python model works immediately after setup. For a board test with your changes, [build the design](#development-workflow) first. A fresh source checkout has no generated SOF in this directory.

## Python setup

Run these commands inside the selected V12 `de2` directory. In later sessions, return to the same directory and run only the activation command.

**Ubuntu**

```bash
python3 -m venv .venv
source .venv/bin/activate
python3 -m pip install -r requirements.txt
```

**Windows PowerShell** · With Git for Windows and Python 3 including Tk installed, run the same clone command above, then `cd de2-115\v12-jtag\de2`. Alternatively, open PowerShell in the extracted ZIP's `de2` folder for a board demo.

```powershell
py -3 -m venv .venv
.\.venv\Scripts\python.exe -m pip install -r requirements.txt
.\.venv\Scripts\python.exe model.py
.\.venv\Scripts\python.exe app.py
```

Use that same Python executable for `jtag_host.py`. For hardware, make sure `jtagconfig`, `quartus_pgm` and `quartus_stp` are available in the native Windows terminal. Windows commands are provided for convenience and have not been validated on hardware.

## Software test

```bash
python3 model.py
python3 app.py
```

Look for zero score differences on all ten images and zero activation mismatches. Choose **Software testing**, select sample **0**, click **Load MNIST sample**, then **Run inference**. Expect **7**. This checks the CPU model only. Close the GUI before the hardware check.

## Hardware test

Install Quartus Prime Lite with Cyclone IV support, Quartus STP and the USB-Blaster driver. The recorded build used 23.1std.1. Connect one powered DE2-115 in RUN mode through its USB-Blaster port. Close other JTAG clients.

```bash
export PATH="$HOME/intelFPGA_lite/23.1std/quartus/bin:$PATH"
command -v quartus_stp
ls -lh output_files/board.sof
jtagconfig
```

Adjust the Quartus path for your installation. Use the following command only when cable **1** shows the EP4CE115 at chain position **1**. Otherwise select the actual device in Quartus Programmer and load the V12 SOF.

```bash
quartus_pgm -c 1 -m JTAG -o "p;output_files/board.sof@1"
```

After successful programming, tap **KEY0** once. Run the automated comparison before opening the GUI.

```bash
python3 jtag_host.py && python3 app.py
```

Expect ten PASS lines. The host compares all ten scores, both sets of pooled maps and the bridge count for every image. The board holds the **last** result. To see **3441** and **7** again, rerun sample 0 in **FPGA JTAG** mode.

## Development workflow

Start from the repository root on `main` with a clean working tree. Pick an unused branch name. Use the source directory even if you previously ran the ZIP.

```bash
git switch -c feature/v12-experiment
cd de2-115/v12-jtag/de2
python3 -m venv .venv
source .venv/bin/activate
python3 -m pip install -r requirements.txt
sudo apt install -y verilator build-essential
verilator --version
```

Use Verilator 5. Choose a check based on your change.

| Check | Command in the source `de2` folder | Expected result |
|---|---|---|
| RTL simulation without hardware | `bash test.sh && python3 stress.py` | Display, argmax, ten images, simulated mailbox and 50 stress inputs |
| Complete verification with Quartus | `bash verify_v12.sh` | Simulations, compilation, timing and pin checks |
| Compilation only | `bash build.sh` | Regenerated ROMs and a new `output_files/board.sof` |

For Quartus commands, set the PATH shown under [Hardware test](#hardware-test). Check the script exit status and review `build.log`, `output_files/board.fit.summary` and `output_files/board.sta.summary`. The full script can write `~/Downloads/lenet5_V12_JTAG_reports.zip` even on failure. Reprogram after RTL changes. Editing Python alone does not change the bitstream.

| To change | File in the V12 source tree |
|---|---|
| Drawing, uploads and score display | [app.py](de2-115/v12-jtag/de2/app.py) |
| CPU model and ROM layout | [model.py](de2-115/v12-jtag/de2/model.py) and [pack.py](de2-115/v12-jtag/de2/pack.py) |
| JTAG transactions | [jtag_host.py](de2-115/v12-jtag/de2/jtag_host.py), [transfer.tcl](de2-115/v12-jtag/de2/transfer.tcl) and [jtag_link.sv](de2-115/v12-jtag/de2/rtl/jtag_link.sv) |
| Packet decoding and data return | [lenet_io_bridge.sv](de2-115/v12-jtag/de2/rtl/lenet_io_bridge.sv) |
| Scheduling and classification | [core.sv](de2-115/v12-jtag/de2/rtl/core.sv) and [dense.sv](de2-115/v12-jtag/de2/rtl/dense.sv) |
| Display, clock and pin mapping | [board.sv](de2-115/v12-jtag/de2/rtl/board.sv), [board.sdc](de2-115/v12-jtag/de2/board.sdc) and [board.qsf](de2-115/v12-jtag/de2/board.qsf) |

After testing, review generated changes. For example, for a GUI-only change, run these commands from the source `de2` folder. Substitute the files you actually edited. Push to your own branch and open a pull request against `main`.

```bash
git status --short
git diff -- app.py
git add -- app.py
git diff --cached --check &&
git commit -m "Update V12 image preview" &&
git push -u origin HEAD
```

## V12 troubleshooting

| Symptom | What to check |
|---|---|
| GUI asks for a COM port or shows FPGA UART | Open the V12 app in `v12-jtag/de2` or the V12 ZIP. |
| No SOF file | Use route A or compile the source in route B. |
| No board in `jtagconfig` | Check power, USB-Blaster port, cable, driver and USB permissions. |
| Missing LN12 or a timeout | Close other JTAG clients. Program the V12 SOF, tap KEY0, then retry the test. |
| 3,442 reported instead of 3,441 | The bridge samples completion one clock after the core. |
| Laptop prediction works but HEX0 stays unchanged | Check the selected mode. Software testing runs entirely on the laptop. |

## V12 | Upload an image and read the result

After programming the board, open a terminal in the V12 `de2` folder, activate your Python environment and run `python3 app.py`.

1. Select **FPGA JTAG** for the board. **Software testing** runs the reference model on your laptop and leaves the board display unchanged.
2. For a quick check, select sample **0**, click **Load MNIST sample**, then **Run inference**. Expect digit **7**. The sample number is an index, not the digit label.
3. To try your own image, use one clearly written digit against a plain background. For dark ink on white paper, tick **Invert uploaded image** **before** clicking **Upload**. Choose a PNG, JPG, JPEG, BMP or WebP file. If you changed the checkbox after loading, upload the file again.
4. Check **FPGA INPUT / 32 × 32**. Look for a bright, centered digit on black. If the digit looks tiny, crop away shadows and background noise. You can also click **Clear** and draw in **INPUT / DRAW**, or use **Load HEX** for exactly 1,024 whitespace-separated hexadecimal bytes in row order.
5. Tick **Retrieve pooled feature maps** if you want the intermediate results. Click **Run inference** to send the image. Wait for completion before sending another. **Upload** only loads the preview.

| Where to look | What to expect |
|---|---|
| **PREDICTED DIGIT** and board **HEX0** | The winning class, 0–9. Compare both after a successful FPGA run. |
| Score chart | Ten signed integer scores. The largest wins. These values are not percentages. |
| **HEX7–HEX4** | Expected display **3441** for V12. The bridge reports 3,442 ticks because it samples completion one clock later. |
| Timing panel | 3,441 × 20 ns = **68.82 µs** of core computation. JTAG elapsed time includes Quartus STP startup, transfers and any requested maps. |
| Feature maps | Top row shows six 14 × 14 Pool1 channels. Bottom row shows sixteen 5 × 5 Pool2 channels. Brighter pixels mean larger activations. |

If the display stays unchanged, confirm **FPGA JTAG** is selected and check the status line. Close competing JTAG tools, run `jtagconfig`, reload the V12 programming file and tap KEY0 before retrying sample 0.

## V12 system architecture

```mermaid
flowchart TD
  A["Python GUI · app.py"] -->|Software testing| B["CPU reference · model.py"]
  A -->|FPGA JTAG| C["jtag_host.py + transfer.tcl"]
  C <-->|USB-Blaster| D["JTAG mailbox · jtag_link.sv"]
  subgraph FPGA ["Cyclone IV E · DE2-115"]
    D <--> E["Packet bridge · lenet_io_bridge.sv"]
    E --> F["Image RAM · 32 × 32 bytes"]
    F --> G["Conv1 + max pool · 6 × 14 × 14"]
    G --> H["Conv2 + max pool · 16 × 5 × 5"]
    H --> I["FC1 · 400 to 120"]
    I --> J["FC2 · 120 to 84"]
    J --> K["FC3 · 84 to 10 signed scores"]
    K --> L["Argmax · winning digit"]
    L --> M["HEX0 · digit"]
    L -->|done| N["Latch cycle count · HEX7 to HEX4"]
    L -->|digit| E
    K -->|scores| E
    G -.->|optional maps| E
    H -.->|optional maps| E
  end
  C -->|results| A
```

**Input and memory.** The app converts uploads to grayscale, crops the nonzero pixels, fits the digit within 20 × 20 and centers it on a black 32 × 32 canvas. Prepared HEX and MNIST samples bypass resizing. The host sends an `IM` header and 1,024 pixel bytes in 35 JTAG writes of up to 30 payload bytes each. The bridge writes consecutive RAM addresses 0–1023, then starts the core.

**Parallel computation.** The [core controller](de2-115/v12-jtag/de2/rtl/core.sv) overlaps stages within a single image. Line buffers reuse nearby pixels for 5 × 5 convolutions. Conv2 starts as Pool1 data becomes available. FC1 reads ready Pool2 values and stalls if the next value is missing. The [dense engines](de2-115/v12-jtag/de2/rtl/dense.sv) use 60, 28 and 10 parallel lanes respectively. FC3 broadcasts one feature to ten accumulators per step. After 84 features, it adds the biases and preserves the signed scores for comparison.

**Return path.** The bridge returns 47 bytes containing the header, digit, cycle count and ten scores. The optional `F` request reads back 1,576 pooled bytes. The design has one input buffer and handles one image at a time.

## V12 FPGA resource utilization

Quartus Prime Lite 23.1std.1 fitted the following resources on the EP4CE115F29C7.

| Resource | Used / available | Usage | Main role |
|---|---:|---:|---|
| Logic elements | 57,950 / 114,480 | 51% | Arithmetic, selection, control and storage |
| Combinational functions | 43,708 / 114,480 | 38% | Adders, comparisons and address generation |
| Dedicated logic registers | 45,405 / 114,480 | 40% | Pipeline stages, counters and partial sums |
| Memory bits | 1,329,887 / 3,981,312 | 33% | Image buffer, weights and lookup tables |
| M9K blocks | 187 / 432 | 43% | Physical on-chip memory blocks |
| 9-bit multiplier elements | 454 / 532 | 85% | Convolution, dense products and scaling |
| User pins | 37 / 529 | 7% | Clock, reset and 35 segment signals |
| PLLs | 0 / 4 | 0% | The design uses the board’s 50 MHz clock directly |

Registers and combinational functions can share logic elements, so their percentages do not add to the logic total. Memory blocks can be partially filled because of word width and depth requirements.

### Where the resources go

Selected rows from the Quartus **Fitter Resource Utilization by Entity** report. Each row includes its children. Smaller control and display blocks are omitted.

| Hardware block | Logic cells | Registers | M9Ks | 9-bit multiplier elements |
|---|---:|---:|---:|---:|
| Conv1 and Pool1 | 21,804 | 17,368 | 1 | 48 |
| Conv2 and Pool2 | 15,470 | 12,825 | 100 | 132 |
| FC1 | 11,626 | 8,176 | 54 | 180 |
| FC2 | 4,194 | 3,139 | 18 | 84 |
| FC3 | 998 | 986 | 3 | 10 |
| Argmax | 345 | 239 | 6 | 0 |
| JTAG link | 2,374 | 2,048 | 0 | 0 |
| Packet bridge | 574 | 430 | 0 | 0 |

Conv1 uses the most logic cells. Conv2 uses 100 of the 187 occupied M9K blocks. FC1 uses the most multiplier elements, with 180 of 454. Only 78 multiplier elements remain, so expanding parallel arithmetic is likely to hit the multiplier limit before the logic limit.

### V12 verification

[Quartus fitter](de2-115/results/v12-jtag/board.fit.summary) · [Timing](de2-115/results/v12-jtag/board.sta.summary) · [Simulation](de2-115/results/v12-jtag/verification.txt)

Quartus Lite 23.1std.1 compiled with 0 errors and 65 warnings. The design uses 51% of logic elements, 33% of memory bits and 85% of nine-bit multiplier elements. Worst core setup and hold slack were +2.331 ns and +0.121 ns. All 30 reported checks had positive slack. Reserved JTAG ports TDI, TMS and TDO lack external delay constraints. The fitter flagged missing drive strength and slew rate settings on display pins.

## Other implementations

- [V11 UART and earlier versions](de2-115/V11-UART.md) use a separate serial data connection.
- [Original Cyclone V project](CYCLONE-V.md) documents the original board target and directory layout.
