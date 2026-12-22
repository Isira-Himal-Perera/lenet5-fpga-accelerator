# V17 · Four-word SDRAM diagnostic

This standalone simulation reuses the V16 synchronous dynamic random-access memory (SDRAM) controller and reset logic. It leaves the V16 accelerator unchanged.

Run from the repository root with Verilator 5, make and a C++ compiler.

```bash
bash de2-115/v17/check.sh
```

The diagnostic writes one word per address, then reads aligned groups of four. Each 128-bit comparison checks all four 32-bit words in order. The second pass complements the pattern. V16 checked only the first word returned per read, so corruption confined to later beats could escape detection.

The reduced model covers two rows per bank across four banks (8,192 words). Verilator 5.54 passed a clean sweep and four separate fault runs. Each flips one bit on a different beat of the final burst in bank 3. The checker must fail at word address 0x18007FC. A timeout catches stalls.

This test validates digital behavior with ideal read timing. It does not verify physical timing or retention. The diagnostic overwrites memory if deployed. Before deployment, verify the fitted memory part and board delays, constrain reads and writes, refit and review timing.
