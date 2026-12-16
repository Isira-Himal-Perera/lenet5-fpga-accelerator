# DE2-115 · V11

[Download V11 and follow the board guide](../README.md#which-version-should-i-run). Use V10 as the first fallback and V6 for comparison. Physical testing is pending.

From `de2`, run `bash verify_v11.sh` on Ubuntu to simulate and compile. Expect 3,965 core cycles and 3,966 cycles over UART. Keep `rtl` and `sw/export` alongside `de2`.

[Results](results/v11) · [Verification](verification.txt) · [Performance](PERFORMANCE.md) · [Protocol](de2/README.md)

HEX0 shows the FPGA prediction until the next result. HEX7–4 show the core cycle count. Enter both readings, e.g. `3965 7` for sample 0. Check JP6 at 3.3 V and JP7 at 2.5 V before programming. Press KEY0 for a dash. Use `verify_board.py PORT --visual` for a manual display check.
