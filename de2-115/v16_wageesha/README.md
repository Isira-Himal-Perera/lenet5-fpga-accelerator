# V16 | LeNet-5 on DE2-115

Based on commit 3e1175f2e783b1f29440c65c7a5b56b3055234d8. Everything for this build is inside v16-batch. The branch leaves V15, earlier projects and the repository landing page unchanged. Start in **de2-115/v16-batch/de2**. V16 requires its own LN16 programming image and host tools. Never pair them with LN15.

## Run the simulations first

Use Linux, Python 3.10+ with NumPy and Pillow, Verilator 5, make, a C++20 compiler and Tcl. The checked-in ROM runs without a cross compiler.

```bash
python3 model.py
bash test.sh
bash check.sh
```

Open sim-inspect.html for the scores and feature maps, and sim-high.csv for overlapping layer times. The integrated test exercises the bus at the byte interface. It checks ten repeated examples across 100 records, including a bank boundary, the highest logical slot, nonconsecutive source addresses and replay. The scheduling test checks 100,000 commands of each type using mock peripherals. The memory test simulates clean and corrupted burst reads. See [board qualification](VALIDATION.md) before compiling or programming.

## Accuracy and profiling

Use the original [Keras MNIST archive](https://storage.googleapis.com/tensorflow/tf-keras-datasets/mnist.npz). The evaluator checks its SHA-256, pads each image with two zero pixels and writes a 10 by 10 confusion matrix. Rows represent true labels and columns represent predictions. No dataset download happens inside the scripts.

```bash
OPENBLAS_NUM_THREADS=1 python3 evaluate.py /path/to/mnist.npz --out reference
# Run after test.sh builds obj_dir/Vtb. Use --groups 1 for a 100-image smoke test.
OPENBLAS_NUM_THREADS=1 python3 rtl_mnist.py /path/to/mnist.npz --jobs 3
```

The full RTL run compares every predicted digit and all ten signed scores per image in 100 groups of 100. This exercises the processor, scatter reads, image buffers, CNN and SDRAM model without the cable. Check the separate RESULTS.md for completed runs.

V16 ships with the original coefficient values and per-output-channel Q32 scaling ROMs in both convolutions. The default scales intentionally start equal within each layer. The optional checkpoint in experiments/qat-epoch1.npz contains distinct scales and updated coefficients. The experiment uses straight-through rounded weights, biases and clipped activations, integer-domain fine-tuning and a floating-point surrogate loss. Output layers use existing dense scales. The exported integer implementation is authoritative for accuracy. Training uses only the 60,000 training records. The test split should not be used as a tuning set.

```bash
# Use the supplied experimental checkpoint in a fresh temporary tree
bash candidate.sh
bash candidate.sh ../experiments/qat-epoch2.npz
# Or reproduce training from the unchanged default model with CPU PyTorch 2.6
python3 qat.py /path/to/mnist.npz --epochs 1 --output qat.npz
bash candidate.sh qat.npz
```

Change into the printed candidate de2 directory to run test.sh and evaluate.py. The exporter repacks all convolution and dense banks, channel multipliers, sample logits and pooled references. Never run export_qat.py in your baseline tree. candidate.sh makes an independent copy for this reason. For the default model verify_rom.py checks packing against the existing exports. Training results may vary by compute backend.

## Firmware and data flow

The register-only C scheduler in scheduler.c compiles to RV32I. Use `python3 firmware.py` with Zig 0.14.1 on PATH, or the riscv64-unknown-elf GCC and binutils toolchain, then rerun test.sh. The linked image must fit 256 bytes with no writable static data. The checked build uses no stack. Always retest after changing compiler or code. The design has no general CPU data RAM, runtime software loader, Avalon interconnect or interrupt path.

PicoRV32 reads run, first, limit, transfer idle and completion at byte addresses 256, 260, 264, 268 and 280. Stores to 272, 276, 284 and 288 request a descriptor fetch, launch, save and completion. The firmware prefetches the next image during classification and waits for the result store before launching another. A custom fixed-length DMA state machine handles bulk traffic. Buffer selection follows logical slot parity even if physical image addresses have the same parity.

| SDRAM byte address | Content |
|---|---|
| 0x00000000 to 0x063fffff | Image payloads, 1024 bytes each, 16-byte aligned |
| 0x06400000 + 16 × logical slot | Four little-endian words containing source, result address, length 1024 and tag 0x4c4e3136 |
| 0x07000000 + 96 × logical slot | Result and profiling record |

Source addresses are independently selectable. Result addresses and lengths are derived from the logical slot and fixed network geometry. The controller rejects malformed descriptors and out-of-range sources. The host additionally checks for overlapping uploads. Processing is limited to 100,000 logical slots. Every image uses 64 sequential BL4 transactions, with four 32-bit beats per burst. The controller retains single-request handshaking and auto-precharge.

The JTAG mailbox uses a six-byte batch header with the original flags, count and logical base. Next, for each image, send a four-byte little-endian SDRAM source offset followed by 1024 bytes. Replay sends the offsets only and rewrites the descriptors. Existing input bytes must still be valid. Inspection adds 1576 pooled bytes to a single result. The first 64 bytes of each record preserve the V15 fields. The next eight 32-bit words mark Conv1 start, Pool1 completion, first Conv2 input, Pool2 completion, first FC1 input, FC1 completion, FC2 completion and FC3 completion. FC2 and FC3 launch at the preceding completion edge. The CSV includes durations. Multiply cycles by 0.02 for microseconds at 50 MHz. Do not add overlapped layer durations. Elapsed cycles exclude upload, final spill and readback.

## Host examples after hardware qualification

```bash
python3 batch.py --inspect
python3 batch.py --count 10
python3 batch.py --folder ~/digits
printf '0x1000\n0x2010\n0x10\n' > /tmp/addresses.txt
python3 batch.py --count 3 --base 100 --addresses /tmp/addresses.txt
python3 batch.py --count 3 --base 100 --addresses /tmp/addresses.txt --replay
python3 batch.py --mnist ~/mnist
```

Without an address list the source defaults to 1024 times the logical slot. Address lists use one decimal or hex offset per line. For custom files use names such as 7_example.png for ground truth. Preserve CSV and HTML files before each new run because the host overwrites board-results.*.
