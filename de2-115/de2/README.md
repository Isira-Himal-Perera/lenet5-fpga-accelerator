> V5. See ../README.md and ../verification.txt. Earlier performance and architecture notes below are historical.

# LeNet-5 on the Terasic DE2-115

This local integration starts from Isira-Himal-Perera/lenet5-fpga-accelerator at fc870105bcfaa01c6d80a8a967aa8641e8a8c8a2. Open de2/board.qpf for the group project. The target is EP4CE115F29C7, the Quartus device selection for the board marked EP4CE115F29C7N.

## 1. Start on Ubuntu

Extract the supplied ZIP under ~/Documents/DSD. It contains the full project and exported weights. From a terminal:

```bash
cd ~/Documents/DSD/lenet5-de2-115/de2
sudo apt update
sudo apt install python3-venv python3-tk verilator build-essential
python3 -m venv .venv
source .venv/bin/activate
python -m pip install -r requirements.txt
python app.py
```

Select **Software testing**, select sample **0**, click **Load MNIST sample**, then **Run inference**. Expect digit **7** and class-7 score **36722**. The NumPy model evaluates the current image each time. Draw with the left mouse button, upload a grayscale or colour image, or select another of the ten bundled MNIST test samples. For dark ink on white paper, enable **Invert uploaded image** before selecting the file. The preview shows the actual 32 × 32 input. Custom inputs are cropped to their ink bounds, fitted inside 20 × 20 and centered on black. Exported test images retain their exact bytes. The folder selector sets the sample directory. The compiled model always uses the weights belonging to this project.

The chart shows signed integer logits for classes 0–9. The winning bar is green. Map tiles run left to right in channel order, with six 14 × 14 Pool1 maps above sixteen 5 × 5 Pool2 maps. Each tile uses its raw uint8 intensity, so dark tiles can be valid.

## 2. Verify before compilation

```bash
./test.sh
```

Run in the activated environment. Verilator 5 with timing support and a C++ compiler are required. Set VERILATOR to the executable path if necessary. The script checks golden outputs, builds packed ROMs and regenerates reference vectors. The core bench runs ten consecutive images without resetting the board. It compares all logits, argmax and all 1,576 pooled activations per image. The board bench independently drives RX and samples TX at 115200 baud. It checks framing, digit, scores and the complete map readback for image 0. A watchdog catches stalled inference. The script produces temporary obj_dir/ and vectors/ directories.

## 3. Compile and inspect timing

Use the Quartus Prime Lite/Standard installation with Cyclone IV E device support on your Ubuntu machine. Open a shell where quartus_sh and quartus_pgm are on PATH. From de2/:

```bash
command -v quartus_sh
./build.sh
```

Alternatively run python pack.py, open board.qpf in Quartus and select **Processing → Start Compilation**. Launch from de2/ so relative paths to ROMs resolve. Check the compilation log for every memory initialization file. Check **Fitter → Resource Section** for logic elements, embedded multiplier usage, M9K blocks and memory bits. Check **TimeQuest → Report Timing** for worst setup and hold slack across timing corners, including recovery/removal, and review unconstrained paths. board.sdc defines the 20 ns board clock and asynchronous serial/reset boundaries. Negative slack requires implementation changes before relying on the 50 MHz performance figure. Record the slowest corner, fitter seed, resource totals and exact Quartus version with each result. This distribution includes source and simulation results. Generate the SOF from your verified build.

## 4. Program and connect the board

1. Connect power and the USB-Blaster programming cable. Place the programming switch in RUN for normal JTAG FPGA configuration. Check the device chain with jtagconfig.
2. In **Tools → Programmer**, select USB-Blaster, choose JTAG, add output_files/board.sof, tick **Program/Configure**, and click **Start**. If the device is first in the chain, the equivalent commands are below.
3. Connect a USB-to-RS-232 serial adapter to the board's DB9 connector through a cable that crosses TX and RX and joins signal ground. The board drives DB9 pin 3 (TX), receives on pin 2 (RX), and uses pin 5 for ground. A PC-style DTE adapter with the same pinout needs a null-modem cable. The USB-Blaster handles JTAG programming. The DB9 connector requires RS-232 electrical levels.
4. Press and release KEY0. Locate the adapter device. Use its by-id path if multiple adapters are connected.
5. Close other serial monitors. Run the physical-board check, then launch the app, choose **FPGA UART**, enter the port, load sample 0 and run. Hardware mode transmits the image and displays values returned by RTL; the software reference is used for comparison only in the separate verification utility.

```bash
jtagconfig
quartus_pgm -m JTAG -o 'p;output_files/board.sof@1'
ls -l /dev/serial/by-id/
python verify_board.py /dev/ttyUSB0
python app.py
```

On a serial permission error, check the device owner/group with ls -l. If the group is dialout, run sudo usermod -aG dialout "$USER", log out and back in, then reactivate the environment. If a transaction times out, release the serial port, check the cable and baud rate, press KEY0, and retry. After a power cycle, reload the SOF.

| Signal | FPGA pin | Function |
|---|---|---|
| CLOCK_50 | Y2 | 50 MHz oscillator |
| KEY0 | M23 | Active-low reset, synchronized release |
| UART_RXD | G12 | Board serial input |
| UART_TXD | G9 | Board serial output |

Board reference: [Terasic DE2-115 manual, RS-232 section and pin tables](https://www.terasic.com.tw/attachment/archive/502/DE2_115_User_manual.pdf).

## 5. Architecture and repository audit

| Repository component | Integration decision |
|---|---|
| Cyclone V QSF/QPF | Upstream selected 5CSEMA5F31C6 and pool_2x2 as the top. de2/ contains a separate Cyclone IV board project, controller and SDC. |
| rtl/common/line_buffer_5x5.sv and pool_2x2.sv | Reused for convolution windows and per-channel streaming max pooling. A frame reset clears their row/column counters before each image. |
| rtl/layers/conv1.sv and conv2.sv | Reused the 25-product dot engines. The wrapper holds windows during processing. Two Conv2 engines process eight filters each from the same window with separate weight/bias ROMs. |
| pool1.sv, pool2.sv, feature_map_buffer.sv | Pool1 has internal arrays with no external data path. The streaming pool banks provide the handoff and debug reads for both stages. Pool2, the general buffer and standalone MAC remain available in the source tree. |
| fc1.sv and fc2.sv | Upstream layer inputs are whole vectors, with multi-index reads from scalar weight arrays. dense.sv packs one coefficient per output lane into each synchronous ROM word and registers products. FC1, FC2 and FC3 use 24, 12 and 10 lanes. |
| FC3, argmax and top | Implemented 84 → 10 signed scores, signed argmax, image write port, per-frame control, pooled-map addressing and the board wrapper. Ties select the lowest digit. |
| Training, quantization and exports | The repository includes weights, biases, ten images, ten score vectors and one full golden trace. It omits the trained checkpoint and original effective scale values. The checked-in Q0.32 values are reconstructed within golden rounding intervals and selected to match all ten score vectors. Equivalence for every possible image to the original floating-point calibration is unproven. Future exports write a scale manifest from calibration. |
| Existing tests and earlier I/O kit | Upstream tests cover individual primitives. The new benches cover the complete core and physical UART signals. The earlier draw/upload UI and serial bridge are integrated. Golden replay is replaced with executable software inference; optional map readback is added. |

Data flows from 32 × 32 input to Conv1 (6 × 28 × 28), Pool1 (6 × 14 × 14), Conv2 (16 × 10 × 10), Pool2 (16 × 5 × 5), FC1 (120), FC2 (84) and FC3 (10). Conv2 starts when all Pool1 channels for the next spatial position are available. FC1 reads Pool2 in channel-major order. Weights are signed int8, activations unsigned uint8, and transmitted logits signed int32. The scales in sw/export/requant.json feed the Python reference and the generated SystemVerilog include. Repack and rebuild after any model change.

## 6. Performance and measurements

| Implementation tested locally | Core testbench cycles per image |
|---|---:|
| Sequential convolution stages, one Conv2 engine, 8 dense lanes per layer | 24,019 |
| Overlap Pool1 production with Conv2 input consumption | 19,710 |
| Overlap plus two Conv2 filter groups and 24/12/10 dense lanes | 10,286 |

The ten-image simulation gave identical cycle counts for every input. The UART counter reports **10,287** because it includes the edge on which the bridge samples registered done. At 50 MHz that gives **205.74 µs** and a reciprocal compute rate of **4,860.5 images/s**. These are simulated cycles and clock-based projections. Actual Fmax, DSP/M9K mapping, power and board throughput require a fitted build and hardware measurement. Wider parallel configurations can lose clock frequency or fit margin. Rank candidates using closed clock frequency divided by cycles and record resource use.

The GUI reports the FPGA counter, core latency, reciprocal compute rate, host round trip and transaction rate. Host/link overhead is round trip minus core time and includes OS scheduling, serial framing and bridge handling. The optional map fetch has a separate timer. The score-only transaction uses 1,026 request bytes and 47 reply bytes. At 8N1, 115200 baud, those bytes alone take **93.14 ms**, before compute or host overhead. Enabling maps adds 1 command byte plus 1,576 reply bytes (about 137 ms of wire time). This distinction matters when presenting acceleration: report compute and interactive frame rates separately.

## 7. Wire protocol and source map

| Transfer | Bytes, in order |
|---|---|
| Run | ASCII IM, then 1,024 row-major uint8 pixels |
| Result | ASCII LN, digit uint8, cycles uint32 little-endian, ten int32 logits little-endian |
| Maps | ASCII F after a completed result; reply is 1,176 Pool1 bytes then 400 Pool2 bytes, both channel-major |

One host and one request in flight. There is no packet checksum or transaction ID. A reset discards a partial upload. Fetch maps only after a completed inference and before submitting the next image.

| Files | Role |
|---|---|
| app.py, link.py, verify_board.py | GUI, shared host protocol, physical-board acceptance test |
| model.py, pack.py, vectors.py, rom/ | Integer reference, ROM generation, vectors and build inputs |
| rtl/core.sv, rtl/conv_stage.sv, rtl/dense.sv | Accelerator control, convolution/pooling integration and dense pipeline |
| rtl/board.sv, rtl/uart_8n1.sv, rtl/lenet_io_bridge.sv | Board top, serial peripheral and packet bridge |
| tb_core.sv, tb_board.sv, test.sh | Full inference and serial simulation |
| board.qpf, board.qsf, board.sdc, build.sh | Quartus project, pins, constraints and compile entry point |

## 8. Apply the work to a local Git clone

The ZIP works directly. To review the changes against upstream with Git, keep the extracted copy and the Git checkout side by side:

```bash
cd ~/Documents/DSD
git clone https://github.com/Isira-Himal-Perera/lenet5-fpga-accelerator.git lenet5-git
cd lenet5-git
git switch -c de2-115-integration fc870105bcfaa01c6d80a8a967aa8641e8a8c8a2
mkdir -p de2
git -C . status --short
# Copy source from the downloaded ZIP, excluding any local build/venv output.
rsync -a --exclude=.venv --exclude=obj_dir --exclude=vectors --exclude=__pycache__ --exclude=db --exclude=incremental_db --exclude=output_files ../lenet5-de2-115/de2/ de2/
cp ../lenet5-de2-115/sw/export_mem.py sw/export_mem.py
cp ../lenet5-de2-115/sw/export/requant.json sw/export/
cp ../lenet5-de2-115/README.md README.md
git add de2 sw/export_mem.py sw/export/requant.json README.md
git diff --cached --stat
```

Review, test and commit locally. Publishing the branch is a separate team decision.
