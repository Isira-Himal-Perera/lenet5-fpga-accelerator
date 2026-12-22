# V15 validation and viva notes

## Follow one frame

```mermaid
flowchart TD
    H[Host uploads a batch] --> M[External memory]
    P[PicoRV32] -->|Fetch slot| T[Transfer engine]
    M --> T
    T --> A[Even buffer]
    T --> B[Odd buffer]
    P -->|Launch| C[LeNet]
    A --> C
    B --> C
    C -->|Done| P
    C --> R[Result register]
    P -->|Save slot| R
    R --> M
    M -->|Ordered records| H
```

Run bash test.sh from de2. Open sim_output/sim-inspect.html locally and inspect the pooled channels. Open sim_output/sim-high.html for the batch ending at slot 99,999. The simulated images-per-second metric excludes upload and readout. Use host elapsed time when reporting user-visible throughput.

For the viva, one member can explain multiply and accumulate operations and feature dimensions, another the processor program and alternating buffers, and the third external memory, host transfers and verification. All three should explain why prefetch can overlap inference and why overlapping two classifications would need different hardware.

## Timing review before board use

The active constraints in board.sdc define clocks and exceptions. The optional external-delays.tcl template is deliberately inactive. Supply signed delay bounds in nanoseconds from the actual memory speed grade and board routing. For writes, include maximum data minus minimum clock flight time plus setup, and minimum data minus maximum clock flight time minus hold. For reads, include clock flight to the device, clock-to-output delay and return flight to the FPGA. Check the reference edge of the inverted forwarded clock, uncertainty, data-bus turnarounds and both minimum and maximum timing at every corner. Do not double count clock delay.

After assigning the four variables in a copy of the timing constraints, source the template from the project directory. Recompile both designs and review the unconstrained ports and worst read/write paths. Check pin standards, output strength and slew against the board. Positive internal slack alone cannot qualify this interface.

## Separate destructive memory diagnostic

From de2 run bash check.sh for a simulation with 2,048 words per bank, followed by an injected read error. To compile the standalone diagnostic use quartus_sh --flow compile memcheck. Its reports go to check_output. This design does not include PicoRV32 or LeNet.

**Programming this diagnostic starts a destructive test of all 128 MiB of external memory. Save anything needed before loading it.** After timing and pin review, load check_output/memcheck.sof using Quartus Programmer. Tap KEY0 to restart. HEX0 shows a dash during testing, P on pass or F on mismatch. A persistent dash is inconclusive. Each pass writes the entire address-derived pattern before reading it back. The second pass inverts the pattern. This test does not guarantee timing closure in a different fit.

Reprogram with platform_output/platform.sof, reset, then run python3 batch.py --inspect followed by python3 batch.py --count 33 --base 99967. Only after a fresh successful upload run python3 batch.py --count 33 --base 99967 --replay. Record the observed output and board revision. A replay requires unchanged memory.

### V15.1 reproducibility changes

The simulation writes into sim_output. Original reports describe V15. Use local-delays.tcl in de2 to define read_min, read_max, write_min and write_max in nanoseconds after calculation. The active constraints automatically load this optional file and the existing template. No manual source command is needed. Check unconstrained paths after recompiling. Command constants now use three bits explicitly.
