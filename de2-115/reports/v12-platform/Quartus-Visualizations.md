# LeNet-5 V12 in Quartus

[Download the Platform Designer reports](V12-Platform-Reports.zip). Extract to a separate directory to read the fit and timing summaries, full synthesis, fitter and timing reports, build log, QSF and SDC. Home paths were anonymized. The archive contains static results. Interactive views require a local project database. No board is needed.

## Choose a project

- **Git checkout** — start at the repository root for the regular JTAG RTL project. Install Python 3 and NumPy for ROM packing. This project supports the netlist, resource, placement and timing views.
- **Platform Designer** — for the five-block diagram and the build reported below, use the separately distributed LeNet5-V12-Platform.zip. Extract once and open a terminal in LeNet5-V12-Platform/de2 with ip, rom and generate.tcl present. Keep sw alongside de2. The Git RTL project has a different hierarchy and may give different results.

Install Quartus Prime Lite 23.1 with Cyclone IV device support. Adjust the installation path below. If you already compiled the project successfully, open board.qpf directly and skip regeneration and compilation.

## Ubuntu · Bash

Set the tools path first.

```bash
Q="$HOME/intelFPGA_lite/23.1std/quartus"
export PATH="$Q/bin:$Q/sopc_builder/bin:$PATH"
```

For the Git checkout only, run from the repository root.

```bash
cd de2-115/v12-jtag/de2 &&
bash build.sh && quartus board.qpf
```

For Platform Designer only, run from the extracted de2 folder. Generation replaces lenet_v12.qsys, so save any manual edits first. Close Platform Designer after viewing to continue.

```bash
qsys-script --search-path='./ip/**/*,$' --script=generate.tcl &&
qsys-edit lenet_v12.qsys &&
quartus_sh --flow compile board &&
quartus board.qpf
```

## Windows · PowerShell

Set the tools path first. These Windows steps have not been run on the recorded Ubuntu build host.

```powershell
$Q = 'C:\intelFPGA_lite\23.1std\quartus'
$env:Path = "$Q\bin64;$Q\bin;$Q\sopc_builder\bin;$env:Path"
```

For the Git checkout only, run from the repository root.

```powershell
Set-Location .\de2-115\v12-jtag\de2 -ErrorAction Stop
py -3 pack.py
if ($LASTEXITCODE) { throw 'ROM packing failed' }
quartus_sh --flow compile board
if ($LASTEXITCODE) { throw 'Compilation failed' }
quartus board.qpf
```

For Platform Designer only, run from the extracted de2 folder. Back up any edited Qsys file first. Close Platform Designer to continue.

```powershell
qsys-script '--search-path=./ip/**/*,$' --script=generate.tcl
if ($LASTEXITCODE) { throw 'System generation failed' }
qsys-edit lenet_v12.qsys
quartus_sh --flow compile board
if ($LASTEXITCODE) { throw 'Compilation failed' }
quartus board.qpf
```

## What to show during the evaluation

1. **System connections** — Tools → Platform Designer → open lenet_v12.qsys. In System Contents follow serial → bridge → cnn → display and trace the clock and reset from timing. If custom blocks are missing, check the recursive ip search path. RAMs inside cnn appear in the views below.
2. **Registers and data flow** — Tools → Netlist Viewers → RTL Viewer. Expand board → system0 → cnn → accelerator in the Platform project. Follow the image memory into first and second, then fc1_engine through fc3_engine and ranking. For RTL alone, Processing → Start → Start Analysis & Elaboration is sufficient.
3. **Memory and arithmetic** — Processing → Compilation Report → Fitter → Resource Section. Open RAM Summary and Resource Utilization by Entity. Search for image_rtl_0 and fc1_engine. Compare the M9Ks and DSP Elements columns. Avoid summing parents with children.
4. **Physical implementation** — Tools → Netlist Viewers → Technology Map Viewer (Post-Fitting). Search for a memory node and use Locate Node → Locate in Chip Planner where available. Alternatively open Tools → Chip Planner and use the RAM Summary location column. The recorded image buffer occupies M9K_X64_Y52_N0. Placement can change after a rebuild.
5. **Pins and timing** — Assignments → Pin Planner shows CLOCK_50 at Y2 and KEY0 at M23. In Compilation Report → TimeQuest Timing Analyzer (or Timing Analyzer), inspect the slow 85°C setup, fast 0°C hold and Unconstrained Paths Summary.

## Recorded Platform Designer build · 20 December 2026

Quartus Lite 23.1std.1, EP4CE115F29C7, 50 MHz. Full compilation took 9 minutes with 0 errors and 65 warnings. The fitter used 58,038 of 114,480 logic elements (51%), 45,405 registers, 37 pins and no PLLs.

| Function | M9K blocks | 9-bit multiplier elements |
|---|---:|---:|
| Image buffer and map ROM | 1 + 4 | 0 |
| First convolution stage | 1 | 48 |
| Second convolution stage | 100 | 132 |
| FC1 | 54 | 180 |
| FC2 | 18 | 84 |
| FC3 | 3 | 10 |
| Ranking | 6 | 0 |
| **Total** | **187 / 432 (43%)** | **454 / 532 (85%)** |

Conv2 uses 25 inferred ROMs of 1,024 × 32 bits, each occupying four blocks. FC1 reads 480 bits per address across 800 words. Width and depth affect packing, so 1,329,887 used memory bits (33%) occupy 43% of physical blocks. An 18×18 multiplier counts as two 9-bit elements.

The slow 85°C clk50 Fmax report gives 55.36 MHz. Worst setup slack was +1.935 ns and worst hold slack was +0.094 ns. All reported TNS values were zero. The reserved JTAG inputs TDI and TMS (40 paths) and output TDO (one path) remain unconstrained for setup and hold. No clocks were unconstrained. The HEX pin warnings concern drive strength and, for some pins, slew rate. Hardware operation remains unverified.

[Quartus Standard Design Optimization guide](https://www.intel.com/programmable/technical-pdfs/683230.pdf)
