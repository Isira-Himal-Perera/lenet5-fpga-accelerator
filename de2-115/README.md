# DE2-115 · V10

[Download V10 and follow the board guide](../README.md#which-version-should-i-run). Use V9 as the first fallback and V6 for comparison. Physical testing is pending.

From `de2`, run `bash verify_v10.sh` on Ubuntu to simulate and compile. Expect 4,736 core cycles and 4,737 cycles over UART. Keep `rtl` and `sw/export` alongside `de2`.

[Results](results/v10) · [Verification](verification.txt) · [Performance](PERFORMANCE.md) · [Protocol](de2/README.md)

HEX0 shows the FPGA prediction until the next result. Check JP7 at 2.5 V before programming. Press KEY0 for a dash. Use `verify_board.py PORT --visual` for a manual display check.
