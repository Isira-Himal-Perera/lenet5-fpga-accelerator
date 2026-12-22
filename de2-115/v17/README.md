# V17 · Four-word SDRAM diagnostic

This standalone simulation reuses the V16 synchronous dynamic random-access memory (SDRAM) controller and reset logic. It leaves the V16 accelerator unchanged.

Run from the repository root with Verilator 5, make and a C++ compiler.

```bash
bash de2-115/v17/check.sh
```

The diagnostic writes one word per address, then reads aligned groups of four. Each 128-bit comparison checks all four 32-bit words in order. The second pass complements the pattern. V16 checked only the first word returned per read, so corruption confined to later beats could escape detection.

The reduced model covers two rows per bank across four banks (8,192 words). Verilator 5.54 passed a clean sweep and four separate fault runs. Each flips one bit on a different beat of the final burst in bank 3. The checker must fail at word address 0x18007FC. A timeout catches stalls.

This test validates digital behavior with ideal read timing. It does not verify physical timing or retention. The diagnostic overwrites memory if deployed. Before deployment, verify the fitted memory part and board delays, constrain reads and writes, refit and review timing.

## V17.1 · Diagnostic fit and timing review

Run from de2-115/v17 on Ubuntu with Quartus Lite 23.1 on PATH.

    bash check.sh
    bash build.sh --internal

Each build prints its own fresh directory under build. The internal run deliberately omits external delays. Expect a nonzero audit exit after compilation if memory ports are unconstrained. Check compile.log and check_output in that directory. The standalone memcheck project uses V16 pin assignments, timing template, reset logic and memory controller with the V17 checker. It excludes PicoRV32 and LeNet. Never use the destructive diagnostic as the accelerator programming image.

To inspect the earlier accelerator reports, supply the report prefix without its suffix.

    python3 timing.py audit ../v16/de2/platform_output/platform

The audit reads the Quartus timing report (.sta.rpt) and its timing summary (.sta.summary). It checks the three clk50 corners, negative reported slack, presence of dram50 and explicit missing memory delays. It targets the English Quartus 23.1 report format. A zero exit still requires manual review of timing exceptions, unconstrained ports, clock edges, data direction changes and minimum and maximum paths at each corner. The V16 baseline has 32 unconstrained memory inputs and 50 memory outputs.

### Board-specific build

Copy board.example.json to board.json, a local structured data file excluded from Git. Record the exact memory part and source of the timing limits. All times are nanoseconds. Arrays contain minimum and maximum values across both devices and operating conditions.

- clock_flight measures the forwarded clock from the programmable device pin to memory.
- read_flight measures the return data path. write_flight covers outgoing data, addresses, bank and command paths.
- output_change bounds the earliest data change and latest valid data after the memory clock edge for the selected latency. Check output hold and access specifications, including burst boundaries.
- setup and hold are the largest required memory input margins across the output groups.

Use board routing or measurements for flight times. Do not use arbitrary values. The existing template references the inverted forwarded clock at the output pin. Read limits sum clock flight, memory output change and return flight. Maximum write delay adds setup to maximum outgoing flight minus minimum clock flight. Minimum write delay subtracts hold and maximum clock flight from minimum outgoing flight. Negative minimum write delay is allowed.

    python3 timing.py derive board.json
    bash build.sh --board

The second command creates a local Tool Command Language script (.tcl) with the four bounds before compilation. Inspect the actual timing paths and verify that the constraints matched the intended pins. Recheck the integrated accelerator separately. A diagnostic fit alone cannot qualify another placement.
