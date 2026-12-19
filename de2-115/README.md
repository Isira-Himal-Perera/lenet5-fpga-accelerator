# LeNet-5 on the DE2-115

| Version | Where to start | Connections |
|---|---|---|
| V12 JTAG | [Precompiled board guide](../README.md#v12-quick-start-with-the-precompiled-design) · [Source](v12-jtag/de2) | USB-Blaster for programming, images and results |
| V11 UART | [Board guide](../README.md#v11-uart-board-quick-start) · [Source](de2) | USB-Blaster for programming and RS-232 for images and results |

Use the matching programming file and Python app. Both builds require board power. Physical testing is pending.

## V11 UART

[Download V11 and follow the board guide](../README.md#v11-and-earlier-uart-versions). Use V10 as the first fallback and V6 for comparison. Physical testing is pending.

From `de2`, run `bash verify_v11.sh` on Ubuntu to simulate and compile. Expect 3,965 core cycles and 3,966 cycles over UART. Keep `rtl` and `sw/export` alongside `de2`.

[Results](results/v11) · [Verification](verification.txt) · [Performance](PERFORMANCE.md) · [Protocol](de2/README.md)

HEX0 shows the FPGA prediction until the next result. HEX7–4 show the core cycle count. Enter both readings, e.g. `3965 7` for sample 0. Check JP6 at 3.3 V and JP7 at 2.5 V before programming. Press KEY0 for a dash. Use `verify_board.py PORT --visual` for a manual display check.
