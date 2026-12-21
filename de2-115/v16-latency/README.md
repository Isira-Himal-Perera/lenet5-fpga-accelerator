# V16 | Low-latency LeNet on DE2-115

This project targets EP4CE115F29C7 at 50 MHz. The measured final build uses the
direct board revision in de2/board.qpf. See [measurement results](reports/REVIEW.md)
and the [simulation records](de2/sim-inspect.csv). V15 remains a separate project.

## Data path

The CPU still executes the 22-instruction PicoRV32 scheduler. The six-byte host
header, LN15 JTAG instance, control addresses, slot layout and 64-byte result
format are unchanged. The reusable batch component retains its ln15_batch ID
so existing integration scripts can find it. The new system is lenet_v16.
All model exports, integer scales, biases, pooling, saturation, class ordering
and lower-index tie handling are preserved.

1. **Upload and prefetch**. The byte receiver can assemble a new word while
   the previous address and word remain stable until SDRAM acknowledges them.
   It backpressures the fourth byte if the pending write has not retired.
   The frame index advances only after the last acknowledgement. Refresh
   and single-word auto-precharge commands remain in place.
2. **First-image cache**. During a fresh upload the first image is also written
   to its parity-selected on-chip bank. The first matching processor fetch
   consumes this one-use cache flag. Replay always fetches SDRAM. Upload still
   stores every slot externally, even on a cache hit.
3. **Word-wide image writes**. A read acknowledgement delivers all four
   bytes directly into a 512 x 32 dual-image array. The CNN still reads a
   byte at a time in little-endian order. The old four-cycle unpack state
   disappears. Prefetch targets the other image bank.
4. **Conv2**. All 150 taps across six channels issue for one output filter per
   cycle. The old four filter groups needed 24 issues per spatial window.
   V16 needs 16, saving 800 issues over 100 windows. A 1,200-bit row supplies
   the coefficients. Eight registered pairwise reductions grow the signed
   width from 17 to 25 bits. A 33-bit biased value feeds the original Q32
   rounding and saturation. The validity and filter tags follow the pipeline.
   Filter 15 commits last, so its pool count safely publishes each position.
5. **Dense tail**. FC1 retains its 60 interleaved lanes and streams Pool2.
   FC2 issues 42 outputs per group, reducing three 120-term passes to two.
   FC3 starts with FC2, pauses until group zero commits, consumes its first
   42 activations while FC2 computes group one, then waits for the final write.
   Stalls hold term and weight indices. The registered argmax is unchanged.

6. **SDRAM timing**. The original rising-edge read sampled only half a
   clock after the CAS-2 data launch. V16 captures DQ at the next falling
   edge, a full period after launch, then transfers the sample into the
   rising-edge domain before acknowledging the read. This adds one cycle
   per external read. The CNN overlaps this cost during prefetch, and a
   fresh first image bypasses the read entirely. The controller retains
   the original inverted forwarded clock and write schedule.

## Reproduce the checks

Run from de2 with Questa Altera FPGA Edition tools, Python 3.10+, NumPy and
Tcl on PATH. The Windows script also accepts a Python interpreter path.
The optional comparison reads the uncompressed MNIST t10k IDX pair. It copies
V15 sources to an ignored simulation directory and never builds inside V15.

~~~powershell
./questa.ps1 -Python ../../../.venv/Scripts/python.exe -Compare
~~~

Omit -Compare for the self-contained 100-record regression. The script
regenerates the two changed ROM layouts with pack16.py. It checks integrated
batch execution, mock firmware scheduling, SDRAM diagnostics, the Tcl transport
and intermediate tensors. The Linux Verilator alternative is bash test.sh
followed by bash check.sh. Generated reports overwrite the local capture and
sim-* files. Run one Questa session at a time with a single-seat license.

## Build

From de2, put the Quartus bin64 and sopc_builder/bin directories on PATH.
The checked-in ROMs are ready to use. Re-run pack16.py after changing the
exported weights for Conv2 or FC2. Keep the other layer ROMs and bias files
consistent with the trained model.

~~~powershell
quartus_sh --flow compile board
quartus_sta -t margins.tcl board
~~~

The optional Platform Designer build uses bash platform.sh, which regenerates
lenet_v16.qsys and compiles platform.qpf. Rebuild after changes to the IP.
The direct revision and Platform Designer use the same accelerator, CPU,
memory controller, JTAG transport and display RTL. Use a fresh timing report
for each fit. The constraints in io16.sdc are provisional design targets in
nanoseconds. They assume external read delays from 0 to 7.5 and write delays
from -1.5 to 2.5 relative to the inverted forwarded clock. They have not
been established for a particular PCB or memory speed grade. The margins
script reports the worst paths under the active constraints.

## Hardware validation

Before using the board, validate the SDRAM clock phase, speed grade, board
delays, input/output constraints, turnaround, drive strength and slew. See
de2/external-delays.tcl for the required min/max parameters. Refit and check
every timing corner. The separate memcheck design overwrites all SDRAM when
programmed. Preserve any needed data before that destructive hardware test.

After timing and board validation, use output_files/board.sof, reset with KEY0
and run the existing host interface from de2.

~~~text
python batch.py --inspect
python batch.py --count 33 --base 99967
python batch.py --count 33 --base 99967 --replay
python batch.py --mnist ../../../sw/data/MNIST/raw
~~~

Replay requires an unchanged upload, ordering, labels and base address. Reset,
power loss or reprogramming requires a new upload. Elapsed clocks in result
records exclude upload and final readback. Only a physical host test can
quantify USB-Blaster wall time.
