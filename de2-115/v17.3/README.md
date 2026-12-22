# V17.3 · Continuous digit stream

Simulation prototype for the DE2-115. Run from a full checkout including V16. The test uses the actual PicoRV32 processor, LeNet core and memory controller with an ideal synchronous dynamic random-access memory (SDRAM) model. The host and cable are simulated at the byte interface. This version has no board programming image or compatible V16 host protocol.

## Ubuntu 24.04

From the repository root, install dependencies once and run the test.

```bash
sudo apt update
sudo apt install -y build-essential python3 python3-numpy verilator
verilator --version
bash de2-115/v17.3/test.sh
```

Use Verilator 5 with timing support. Tested with 5.054. If your distribution version fails, install the tested version in an isolated environment and run again from the root.

```bash
sudo apt install -y python3-venv
python3 -m venv ~/lenet-sim
source ~/lenet-sim/bin/activate
python3 -m pip install numpy verilator==5.54.0
LENET_PY_VERILATOR=1 bash de2-115/v17.3/test.sh
```

## Windows 11

Use Windows Subsystem for Linux (WSL). If Ubuntu is absent, open PowerShell as administrator and run the following. Restart if prompted, launch Ubuntu and create your Linux user.

```powershell
wsl --install -d Ubuntu-24.04
```

In the Ubuntu terminal, after V17.3 has been pushed, run the following. If already cloned, use your existing checkout and pull the latest main branch instead.

```bash
sudo apt update
sudo apt install -y git build-essential python3 python3-numpy verilator
git clone https://github.com/Isira-Himal-Perera/lenet5-fpga-accelerator.git
cd lenet5-fpga-accelerator
bash de2-115/v17.3/test.sh
```

Use the Ubuntu fallback above if needed. Windows execution uses Linux tools and has not been independently tested. Quartus is unnecessary for this simulation.

## What to observe

The runner builds the SystemVerilog hardware and testbench (.sv) and the PicoRV32 Verilog source (.v) using Verilator. It prints a line per result and saves the raw stream in de2-115/v17.3/out/capture. The build transcript is in out/build.log. Both are generated locally.

Expected checks

- PASS ring full, overlap, ordered drain and restart
- PASS 40 predictions and 400 scores

Ten reference images repeat four times. The receiver stalls until the queue fills. Later the sender pauses for 50,000 clocks so the queue drains before restarting. Checks cover stable output while stalled, 2,560 aligned read bursts, processor traps, writes during inference, sequence numbers, busy counts and every score against the Python integer model. These samples cannot measure recognition accuracy on unseen digits.

## How the stream works

1. A sender holds rx and rv until accept. Each frame contains exactly 1,024 grayscale bytes in row order, 32 by 32, without a header. Reset discards partial frames. Restart on a frame boundary.
2. The hardware packs four bytes per write. The low two bits of the received counter select a 1,024-byte slot at byte offsets 0, 1024, 2048 or 3072. A frame becomes visible after its last acknowledged write. At four outstanding frames, input pauses. The source must respect backpressure.
3. PicoRV32 polls for work, requests a fetch, waits for the buffer and core, launches inference and waits for completion and output space before retiring the oldest frame. The firmware in scheduler.sv is already assembled. After changing the Python generator firmware.py, run python3 firmware.py from this folder and rerun the test.
4. Reads take priority during a fetch. The next upload can proceed during inference. There is one classifier. Unlike V16, this prototype serializes frame fetch and classification. The purpose is continuous delivery with bounded storage. A speedup has not been demonstrated.
5. A receiver consumes a byte when tv and tr are both high. Drain results concurrently with uploads to prevent deadlock. Each 64-byte little-endian record contains a 32-bit digit at offset 0, ten signed 32-bit scores at 4, inference clocks at 44, publication tick at 48, zero-based ticket at 52, received count at 56 and cumulative busy clocks at 60.

The monitor estimates frames per second as published count times 50 million divided by ticks since reset. It includes simulation startup and deliberate stalls through publication, excluding final transmission. Busy fraction is cumulative busy clocks divided by ticks. Counters wrap at 32 bits. Extend counters in a future host for runs longer than 85.9 seconds at 50 MHz. This is simulated telemetry. Physical throughput, external timing, cable integration and Quartus fitting remain open.
