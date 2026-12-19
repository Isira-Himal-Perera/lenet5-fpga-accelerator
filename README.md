# LeNet-5 on the Terasic DE2-115

Classify a handwritten digit, inspect all ten class scores and view the feature maps after both pooling layers. Start with the Python app on a laptop. The same images can then be checked against the SystemVerilog accelerator.

**Branch** `main` · **Revisions** V12 JTAG and V11 UART · **FPGA** Cyclone IV E EP4CE115F29C7N

## Which version should I run?

> [!IMPORTANT]
> **V12 JTAG uses one USB-Blaster data cable.** It programs the FPGA, sends images and returns predictions, scores and optional feature maps. No DB9 adapter or serial port is required. The board needs its own power supply.
>
> **V11 UART uses two data connections.** USB-Blaster programs the FPGA. A separate RS-232 connection carries images and results. Keep each version’s `board.sof` with its matching app.

| Goal | Choose | Core time at 50 MHz |
|---|---|---:|
| Use USB-Blaster for both programming and image transfer | [V12 JTAG](#v12-quick-start-with-the-precompiled-design) · precompiled ZIP or source | 3,441 clocks · 68.82 µs |
| Use a precompiled design with a separate RS-232 connection | [V11 UART](#v11-uart-board-quick-start) | 3,965 clocks · 79.30 µs |
| Try the app without a board | Software testing mode in either version | Depends on CPU |

V12 reduces core latency by 13.2%. This excludes cable transfer and Quartus startup. **Physical JTAG validation is pending.** Use the matching app and programming file for each version.

## V12 quick start with the precompiled design

[Download the V12 JTAG board ZIP](https://raw.githubusercontent.com/Isira-Himal-Perera/lenet5-fpga-accelerator/main/de2-115/deployment/v12-jtag/LeNet5-V12-JTAG-Board-Test.zip) · [SHA-256](de2-115/deployment/v12-jtag/SHA256SUMS) · [Ubuntu instructions](de2-115/deployment/v12-jtag/README.md)

Extract the entire ZIP and open **START-HERE.txt**. Keep `de2` and `sw` together. The ZIP includes the programming file, app, test images and comparison script. Quartus STP and USB-Blaster drivers are required. Skip the source build below when using the ZIP.

Follow **START-HERE.txt** to install dependencies and program the board. Tap KEY0 after programming. In the extracted `de2` folder with the Python environment active, run `python3 jtag_host.py` and check for ten PASS lines. Then run `python3 app.py` and select **FPGA JTAG**.

| Version | Source directory | Board check | Sample 0 on HEX7–HEX4 / HEX0 |
|---|---|---|---|
| V12 JTAG | [v12-jtag/de2](de2-115/v12-jtag/de2) | `python3 jtag_host.py` | `3441` / `7` |
| V11 UART | [de2-115/de2](de2-115/de2) | `python3 verify_board.py PORT --visual` with your serial port | `3965` / `7` |

Both versions drive the displays directly from the FPGA. **Software testing** leaves the board unchanged. For V12, skip the UART instructions below.

## V12 single-cable setup on Ubuntu from source

From the repository root, with Python 3, Tk, venv, Verilator 5, make, g++ and Quartus Prime Lite with Cyclone IV support installed, run the following. Adjust the Quartus path as needed.

```bash
cd de2-115/v12-jtag/de2
export PATH="$HOME/intelFPGA_lite/23.1std/quartus/bin:$PATH"
python3 -m venv .venv
source .venv/bin/activate
python3 -m pip install -r requirements.txt
bash verify_v12.sh
```

Review the reports before programming. Connect the powered DE2-115 in RUN mode via USB-Blaster. Run `jtagconfig`. Only if cable 1 shows the EP4CE115 at position 1, run

```bash
quartus_pgm -c 1 -m JTAG -o "p;output_files/board.sof@1"
```

Tap KEY0. Run `python3 jtag_host.py` to compare ten images with Python. Sample 0 should show 7 on HEX0 and 3441 on HEX7–HEX4. Then run `python3 app.py`, choose **FPGA JTAG** and load a sample. Send one image at a time. No serial port is needed.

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

## V11 and earlier UART versions

The setup, Windows instructions and board tests below apply to the UART project.

**UART download · [V11 for the DE2-115](https://raw.githubusercontent.com/Isira-Himal-Perera/lenet5-fpga-accelerator/main/de2-115/deployment/v11/LeNet5-V11-Board-Test.zip)** · [SHA-256](de2-115/deployment/v11/SHA256SUMS)

For a board test, download just the ZIP above and follow [the quick start](#v11-uart-board-quick-start). For a laptop-only demo, use the same ZIP and select **Software testing**. For RTL development, use [the source on main](#v11-uart-working-from-source).

| Version | When to use it | Core cycles | Core time at 50 MHz |
|---|---|---:|---:|
| **V11** | First choice for UART. Passed simulation and 50 MHz timing. Physical validation pending. | 3,965 | 79.30 µs |
| **V10** | First fallback. HEX0 shows the digit. Enter only the digit for the visual test. | 4,736 | 94.72 µs |
| **V9** | UART and GUI without HEX0. | 4,736 | 94.72 µs |
| **V8.1** | Older fallback. | 6,842 | 136.84 µs |
| V8 | Skip. Quartus rejected the original dense layer syntax. V8.1 fixes it. | — | — |
| V7 | Performance comparison only. Passed 50 MHz timing. | 9,802 | 196.04 µs |
| **V6** | Older baseline for comparison. | 10,334 | 206.68 µs |
| V1–V5 | Historical experiments. Skip for deployment. | — | — |

Core times use simulated cycles and exclude serial transfers. Extract each version into a separate folder. For a fallback test, load that version’s SOF and run its own host scripts. All five UART packages use the filename `board.sof`.

**First fallback · [V10 for the DE2-115](https://raw.githubusercontent.com/Isira-Himal-Perera/lenet5-fpga-accelerator/main/de2-115/deployment/v10/LeNet5-V10-Board-Test.zip)** · [SHA-256](de2-115/deployment/v10/SHA256SUMS)

**Older fallback · [V9 for the DE2-115](https://raw.githubusercontent.com/Isira-Himal-Perera/lenet5-fpga-accelerator/main/de2-115/deployment/v9/LeNet5-V9-Board-Test.zip)** · [SHA-256](de2-115/deployment/v9/SHA256SUMS)

**Older fallback · [V8.1 for the DE2-115](https://raw.githubusercontent.com/Isira-Himal-Perera/lenet5-fpga-accelerator/main/de2-115/deployment/v8.1/LeNet5-V8.1-Board-Test.zip)** · [SHA-256](de2-115/deployment/v8.1/SHA256SUMS)

Older fallback · **[Download LeNet5-V6-Board-Test.zip](https://raw.githubusercontent.com/Isira-Himal-Perera/lenet5-fpga-accelerator/main/de2-115/deployment/v6/LeNet5-V6-Board-Test.zip)** · [SHA-256 checksum](de2-115/deployment/v6/SHA256SUMS)

## V11 UART Board quick start

**Before powering on for V11**, confirm JP6 is at 3.3 V (pins 7–8) and JP7 at 2.5 V (pins 5–6). Stop if either differs. See the [Terasic manual](https://www.terasic.com.tw/attachment/archive/502/DE2_115_User_manual.pdf).

Press KEY0 for dashes. In **FPGA UART**, HEX7–4 show core cycles and HEX0 shows the digit. With `--visual`, type both readings separated by a space. Sample 0 should give `3965 7`, sample 1 `3965 2`. The UART count includes one extra clock. Omit `--visual` for automated testing. Software testing leaves the displays unchanged. Use the included instructions for older versions.

> [!IMPORTANT]
> **The following two connections apply only to UART builds.** For V12, use the [single-cable JTAG instructions](#v12-quick-start-with-the-precompiled-design).
>
> 1. **USB-Blaster (JTAG)** — Load `board.sof` with Quartus Programmer.
> 2. **USB-to-RS-232 adapter** — Connect to the board’s DB9 port to send images and receive predictions, scores and feature maps. Use the adapter’s serial port in `verify_board.py` and the GUI. A TTL-only USB adapter is incompatible with the DB9 port.

Use the selected UART ZIP to test the DE2-115 without compiling RTL or cloning the repository. **Physical validation is pending.** The package contains the programming file, desktop app, reference images and automated board test.

1. Extract the entire ZIP. Keep `de2` and `sw` together. Open `START-HERE.txt` and follow only the instructions for your operating system.
2. Run the host setup from the extracted folder. In **Software testing**, sample 0 should predict **7**. Close the app before running the serial test.
3. Use Quartus Programmer and USB-Blaster to load `de2/output_files/board.sof`. Connect a separate USB-to-RS-232 adapter to the DB9 port. Follow the [board test](#v11-uart-board-test) from the extracted `de2` directory.
4. Save the ten PASS lines or the first error, along with the OS and serial port. Expected digits in sample order are `7 2 1 0 4 1 4 9 5 9`. Reopen the app and select **FPGA UART** after the test.

Expect **3,966** UART cycles for V11 and **4,737** for V10 and V9. For V8.1 expect **6,843** cycles in the UART response. V6 reports **10,335**. The bridge counts one extra cycle when sampling completion. Include the version and port when sharing results.


Reprogram the FPGA after a power cycle. The ZIP contains a volatile configuration.

## V11 UART Working from source

[Ubuntu](#v11-uart-ubuntu) · [Windows](#v11-uart-windows) · [First prediction](#v11-uart-first-prediction) · [RTL simulation](#v11-uart-rtl-simulation) · [Quartus](#v11-uart-quartus) · [Board test](#v11-uart-board-test) · [Results](#v11-uart-results)

> [!IMPORTANT]
> **V11 meets 50 MHz across all three timing corners.** The lowest reported Fmax is 57.54 MHz. Physical validation is pending. Quartus used default drive strengths on UART_TXD and the display pins and default slew rates on HEX0.

| Goal | Tools | Board needed? |
|---|---|---|
| Draw a digit or load a sample | Python 3, Tk, NumPy, Pillow, pyserial | No |
| Verify the RTL and serial protocol | Verilator 5, Bash, Make, C++ compiler | No |
| Measure fitted resources and timing | Quartus Prime Lite 23.1 with Cyclone IV E support | No |
| Compare physical FPGA results with Python | DE2-115, USB-Blaster and RS-232 connection | Yes |

**Working directory:** [`de2-115/de2`](de2-115/de2). Clone the whole branch. The project reads [shared RTL](de2-115/rtl) and [exported weights and samples](de2-115/sw/export) through relative paths. The top-level `fpga/` directory belongs to the original Cyclone V project.

## V11 UART Ubuntu

These commands target Ubuntu 24.04. For a fresh checkout, open a terminal and run the following.

```bash
sudo apt update
sudo apt install -y git python3-venv python3-tk verilator build-essential
mkdir -p ~/Documents/DSD
cd ~/Documents/DSD
git clone --branch main --single-branch https://github.com/Isira-Himal-Perera/lenet5-fpga-accelerator.git
cd lenet5-fpga-accelerator/de2-115/de2
python3 -m venv .venv
source .venv/bin/activate
python -m pip install -r requirements.txt
python model.py
python app.py
```

Returning to an existing checkout? From the repository root run `git branch --show-current` and confirm `main`. Then run `cd de2-115/de2` and `source .venv/bin/activate`. Create the environment once if needed. Close the app before using the same terminal for the next step.

## V11 UART Windows

Use native Windows for the GUI, Quartus and physical serial port. Install [Git for Windows](https://git-scm.com/download/win) and [Python 3](https://www.python.org/downloads/windows/) with Tcl/Tk and the Python launcher. Python 3.12 is a suitable starting point.

Open **PowerShell**. These commands use the virtual environment's Python directly, so no execution policy change is required.

```powershell
Set-Location $HOME
git clone -c core.autocrlf=false --branch main --single-branch https://github.com/Isira-Himal-Perera/lenet5-fpga-accelerator.git
Set-Location .\lenet5-fpga-accelerator\de2-115\de2
py -3 -m venv .venv
.\.venv\Scripts\python.exe -m pip install -r requirements.txt
.\.venv\Scripts\python.exe model.py
.\.venv\Scripts\python.exe app.py
```

For an existing checkout, skip cloning and open PowerShell in `de2-115\de2`. If `py` is unavailable, use `python -m venv .venv` with your installed Python 3.

## V11 UART First prediction

1. Select **Software testing** and sample **0**.
2. Click **Load MNIST sample**, then **Run inference**.
3. Confirm digit **7** and a class-7 score of **36,722**. The bars show signed integer scores. The highest score wins.
4. Inspect the six 14 × 14 Pool1 maps and sixteen 5 × 5 Pool2 maps. Then draw a digit or upload an image. For dark ink on white paper, enable **Invert uploaded image** before uploading.

The model check should print zero maximum score differences for all ten samples and zero activation mismatches. The GUI's CPU time measures Python execution. FPGA cycles come from RTL simulation or the board.

## V11 UART RTL simulation

### Ubuntu terminal

From `de2-115/de2` with the Python environment active, run the following.

```bash
verilator --version
set -o pipefail
(bash test.sh && python3 stress.py) 2>&1 | tee simulation.log
grep -E '^PASS|^UART core|%Error' simulation.log
```

### Windows with WSL

The bundled simulation scripts use Bash and Linux build tools. If needed, run `wsl --install -d Ubuntu-24.04` in an administrator PowerShell, restart if prompted and finish Ubuntu setup. Open the Ubuntu terminal. Use a **separate Linux checkout** to keep generated C++ files and Python environments independent.

```bash
sudo apt update
sudo apt install -y git python3-venv verilator build-essential
cd ~
git clone --branch main --single-branch https://github.com/Isira-Himal-Perera/lenet5-fpga-accelerator.git
cd lenet5-fpga-accelerator/de2-115/de2
python3 -m venv .venv
source .venv/bin/activate
python -m pip install -r requirements.txt
verilator --version
bash test.sh && python3 stress.py
```

Run `git rev-parse HEAD` in both checkouts and compare hashes before comparing results. Local edits do not sync automatically. Return to native PowerShell for the Windows Quartus steps.

### Expected V11 results

| Test | Pass criteria |
|---|---|
| `tb_hex.sv` | Digits 0–9, invalid codes, hold and reset |
| `tb_argmax.sv` | 1,012 signed comparisons, including ties and extremes |
| `tb_core.sv` | Ten images, all scores and pooled values match, 3,965 cycles per image |
| `tb_board.sv` | UART header, digit, ten logits and 1,576 feature-map bytes match, 3,966 reported cycles |
| `stress.py` | All ten scores and both pooled maps match for 6 synthetic patterns and 44 seeded random inputs |

The bridge samples the registered completion signal one clock later. See the [recorded test output](de2-115/verification.txt). The ten examples check implementation consistency and do not establish full MNIST accuracy.

## V11 UART Quartus

Install Cyclone IV E device support. Select **EP4CE115F29C7** in Quartus, top-level entity **board**, project [board.qpf](de2-115/de2/board.qpf). The input clock is 50 MHz (20 ns). Generate ROM files before compilation.

### Ubuntu

Make the Quartus tools available in the active terminal. Adjust the example installation path if necessary.

```bash
export PATH="$HOME/intelFPGA_lite/23.1std/quartus/bin:$PATH"
quartus_sh --version
bash verify_v11.sh
```

The V11 script runs the standard simulations and 50 additional stress inputs, regenerates ROMs and builds the project. Check the exit status and `~/Downloads/lenet5_V11_reports.zip`. A failure can also produce a ZIP. For compilation only, use `bash build.sh`.

### Windows PowerShell

From the Windows checkout's `de2-115\de2` folder, adjust the path to match your installation.

```powershell
$env:Path = "C:\intelFPGA_lite\23.1std\quartus\bin64;$env:Path"
quartus_sh --version
.\.venv\Scripts\python.exe pack.py
if ($LASTEXITCODE -ne 0) { throw "ROM generation failed" }
quartus_sh --flow compile board 2>&1 | Tee-Object -FilePath build.log
if ($LASTEXITCODE -ne 0) { throw "Check build.log" }
Get-Content output_files\board.fit.summary
Get-Content output_files\board.sta.summary
Select-String -Path output_files\board.sta.rpt -Pattern 'MHz\s*;'
Select-String -Path build.log -Pattern 'Critical Warning|Error \('
```

**GUI alternative on either OS:** Run `pack.py` with the appropriate environment Python, open `de2-115/de2/board.qpf` in Quartus, then choose **Processing → Start Compilation**.

Check the Fitter resource totals, setup and hold slack at every corner, recovery, removal, pulse width, unconstrained paths and I/O warnings. A generated `output_files/board.sof` alone does not establish timing closure.

## V11 UART Board test

Use a build verified for its actual clock. The following procedure is for hardware validation after reviewing the timing and pin reports.

1. Confirm JP6 is at 3.3 V and JP7 is at 2.5 V with power off. Connect board power and the USB-Blaster programming cable. Set the programming switch to RUN. In **Tools → Programmer**, select USB-Blaster and JTAG, add the matching `.sof`, tick **Program/Configure**, then click **Start**.
2. Connect a USB-to-RS-232 adapter to the board's DB9 UART. Use the appropriate crossover for two DTE ports. A TTL-only adapter is unsuitable for DB9 RS-232 levels. The USB-Blaster handles programming and the serial adapter carries images and results.
3. Press and release **KEY0**. Close other serial monitors. Identify the port and substitute its name below.

**Ubuntu**

```bash
python -m serial.tools.list_ports
python verify_board.py /dev/ttyUSB0 --visual
python app.py
```

**Windows PowerShell**

```powershell
.\.venv\Scripts\python.exe -m serial.tools.list_ports
.\.venv\Scripts\python.exe verify_board.py COM3 --visual
.\.venv\Scripts\python.exe app.py
```

Expect ten PASS lines from the board check. In the app choose **FPGA UART**, enter the same port and repeat the sample-0 test. The link uses 115200 baud, 8N1. Record compute cycles, round-trip time and map transfer time separately.

## V11 UART Results

V11 starts FC1 as soon as pooled positions become available. Two alternating sums per lane process 120 neurons across 60 lanes. Keep the V11 FC1 ROM and RTL together. Core time fell 16.28% from V10 with the same multiplier count. At 50 MHz the theoretical compute rate is 12,610 images/s. At 115200 baud, image upload and score return alone take about 93 ms. Physical measurements are pending.

| V11 metric | Recorded result |
|---|---:|
| Worst reported Fmax | 57.54 MHz |
| Worst setup slack at 50 MHz | +2.620 ns |
| Worst hold slack | +0.144 ns |
| Logic elements | 51,228 / 114,480 |
| Memory bits | 1,329,683 / 3,981,312 |
| 9-bit multiplier elements | 472 / 532 |

[Optimization history](de2-115/PERFORMANCE.md) · [V11 summaries](de2-115/results/v11) · [UART protocol and source files](de2-115/de2/README.md)

## V11 UART Troubleshooting

| Symptom | Check |
|---|---|
| Missing weights or ROM files | Confirm the branch and working directory. Keep the sibling `sw/export` directory and rerun `pack.py`. |
| Tkinter import fails | Install `python3-tk` on Ubuntu or enable Tcl/Tk in the Windows Python installer. |
| Verilator rejects `--timing` | Check for Verilator 5 or later. Run the Linux scripts inside Ubuntu or WSL. |
| Quartus cannot find the device | Install Cyclone IV E support for the same Quartus version. |
| Linux serial permission denied | Check the port group with `ls -l /dev/ttyUSB0`. If it is `dialout`, run `sudo usermod -aG dialout "$USER"` and sign out and back in. |
| UART timeout | Check the selected port, crossover wiring and programmed image. Release other applications using the port and press KEY0. |

## Original Cyclone V project

<details>
<summary>Original repository layout and network dimensions</summary>

### Repository Layout
- `docs/` — Architecture diagrams, fixed-point specifications, and synthesis/timing reports
- `sw/` — PyTorch/NumPy training, quantization scripts, weight `.hex`/`.mem` exporters, and golden vectors
- `rtl/` — Synthesizable SystemVerilog RTL (`common/`, `layers/`, `top/`)
- `sim/` — Layer-level and full-network SystemVerilog testbenches and simulation scripts
- `fpga/` — Intel Quartus Prime project files, timing constraints (`.sdc`), and pin assignments

### Network Overview (LeNet-5)
| Layer | Operation | Input Shape | Output Shape |
| :--- | :--- | :--- | :--- |
| **Conv1** | 5×5 Conv (6 filters, stride 1) + Activation | 32×32×1 | 28×28×6 |
| **Pool1** | 2×2 Subsampling / Pooling (stride 2) | 28×28×6 | 14×14×6 |
| **Conv2** | 5×5 Conv (16 filters, stride 1) + Activation | 14×14×6 | 10×10×16 |
| **Pool2** | 2×2 Subsampling / Pooling (stride 2) | 10×10×16 | 5×5×16 |
| **FC1** | Fully Connected (400 → 120) + Activation | 400 | 120 |
| **FC2** | Fully Connected (120 → 84) + Activation | 120 | 84 |
| **FC3** | Fully Connected (84 → 10) + Argmax | 84 | 10 |

</details>
