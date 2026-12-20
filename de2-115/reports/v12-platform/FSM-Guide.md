# V12 control and data flow

[Open the HTML file on GitHub](V12-FSM-Lab.html) and choose **Download raw file**, then open the downloaded file in a browser. The lab works offline without Quartus or a board. It replays two Verilator traces of MNIST sample 0, digit 7. It drives the bridge directly, so the time axis excludes USB, JTAG and host delays.

From the repository root on Ubuntu, run

```bash
xdg-open de2-115/reports/v12-platform/V12-FSM-Lab.html
```

On Windows PowerShell, run

```powershell
Start-Process .\de2-115\reports\v12-platform\V12-FSM-Lab.html
```

## Five-minute demonstration

1. In **Clock replay**, select IM and Launch. Edge numbers are absolute. Δ0 marks acceptance of start. Use +1 to see FRAME_RESET. Each row shows signals immediately before a rising edge.
2. Jump to **FC1 first read** at Δ752. Select Core. It is still in C1. Conv2 has consumed 77 Pool1 positions, and one Pool2 position is available. FC1 can accept its first weight row. Click a state or use Next change to skip long waits.
3. Select FC1 and inspect ISSUE. It accepts 800 weight rows over 2,926 clocks. The other 2,126 clocks wait for Pool2. Of those 800 reads, 160 occur in C1. The controller spends only 54 clocks in F1 because much of FC1 has already run.
4. Jump to **Decide**, **Done**, then **Reply**. The core is busy for 3,441 clocks or 68.82 µs at 50 MHz. The bridge samples done one edge later, so the 47-byte LN packet contains 3,442. HEX7–4 should show 3441 and HEX0 should show 7.
5. Switch to IZ and jump to Reply. Step through five stalled edges. The byte and index hold until tx_ready rises. IZ expands zero runs with idle input clocks in this testbench. The standard JTAG host sends raw IM frames.
6. Select **Map read**. Follow MAP_WAIT → MAP_CAPTURE → MAPS as the registered debug port returns each byte. In **Data flow**, inspect six 14 × 14 and sixteen 5 × 5 pooled maps, then the signed scores. All 1,576 returned bytes and ten scores matched the integer reference for this sample in both traces. Each map uses its own intensity scale.
7. In **Quartus flow**, select each build stage to connect the simulation to the fitted design.

## What Quartus extracted

| Controller | States | Role |
|---|---:|---|
| Bridge | 12 | Receive frames, launch inference, return scores or maps |
| Core | 10 | Sequence layers and capture the largest score |
| FC1 | 8 | Stream 400 inputs into two interleaved groups of 60 |
| FC2 | 8 | Process three groups of 28 outputs |
| FC3 | 8 | Produce ten signed logits and bypass FLUSH |

The core follows this normal path. Reset returns it to IDLE. Conditions on outgoing arrows indicate when a waiting state advances.

```mermaid
stateDiagram-v2
    [*] --> IDLE
    IDLE --> FRAME_RESET : start
    FRAME_RESET --> C1
    C1 --> C2 : c1done
    C2 --> F1 : c2done
    F1 --> F2 : f1done
    F2 --> F3 : f2done
    F3 --> PAIR_REDUCE : f3done
    PAIR_REDUCE --> FINAL_REDUCE
    FINAL_REDUCE --> DECIDE
    DECIDE --> IDLE : latch digit and pulse done
```

| Core state | Busy clocks |
|---|---:|
| FRAME_RESET | 1 |
| C1 | 1,039 |
| C2 | 1,856 |
| F1 | 54 |
| F2 | 397 |
| F3 | 91 |
| PAIR_REDUCE, FINAL_REDUCE, DECIDE | 3 |
| **Total** | **3,441** |

## Inspect the design in Quartus Prime Lite 23.1

Use the [Ubuntu and Windows build guide](Quartus-Visualizations.md). The recorded hierarchy belongs to the separately distributed Platform Designer project. If it is already compiled, open board.qpf in its de2 folder. From that folder on Ubuntu use the following commands.

```bash
Q="$HOME/intelFPGA_lite/23.1std/quartus"
export PATH="$Q/bin:$Q/sopc_builder/bin:$PATH"
quartus board.qpf
```

From the same project folder in PowerShell, adjust the installation path if needed.

```powershell
$Q = 'C:\intelFPGA_lite\23.1std\quartus'
$env:Path = "$Q\bin64;$Q\bin;$Q\sopc_builder\bin;$env:Path"
quartus board.qpf
```

- **Tools → Platform Designer**. Open lenet_v12.qsys. Trace clock and reset from timing, then follow serial, bridge, cnn and display.
- **Tools → Netlist Viewers → State Machine Viewer**. After Analysis & Synthesis, inspect the core, bridge and dense instances. Compare with sections 11–15 of board.map.rpt in the [report archive](V12-Platform-Reports.zip). Expand the lab's transition rules for the reported bit patterns. RTL enum numbers and synthesized encodings can differ.
- **Tools → Netlist Viewers → RTL Viewer**. Expand board → system0 → cnn → accelerator. Inspect available, feed and issue. Convolution uses counters and valid signals alongside the extracted FSMs.
- **Tools → Netlist Viewers → Technology Map Viewer (Post-Fitting)** and **Tools → Chip Planner**. Locate image_rtl_0 and the dense weight ROMs. Compare physical M9Ks with Fitter → Resource Section → RAM Summary and Resource Utilization by Entity.
- **Processing → Compilation Report → Timing Analyzer**. Check setup, hold and unconstrained paths. Worst margins were +1.935 ns and +0.094 ns. Reserved JTAG TDI, TMS and TDO remain unconstrained. Board testing is still needed.

## Proposed extensions

| Priority | Feature | Acceptance test |
|---|---|---|
| 1 | Per-layer hardware counters | Count accepted reads and wait clocks separately. Compare FC1 against 800 and 2,126. |
| 2 | Triggered FSM history | Record state changes and timestamps on chip, then read over JTAG after done. Compare transitions with the replay. |
| 3 | Built-in self-test | Run a stored frame without a PC and compare all ten scores. A deliberately altered expected score must flag failure. |

Other options include a calibrated rejection threshold for ambiguous digits, VGA output for image and prediction, reloadable weights, controlled fault injection in simulation and segmentation of multi-digit inputs. These are proposals for future revisions.
