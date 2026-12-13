# DE2-115 accelerator · V5

[Ubuntu and Windows installation guide](../README.md) · [First prediction](../README.md#first-prediction) · [Quartus build](../README.md#quartus) · [Board test](../README.md#board-test)

Run commands from [de2](de2). Keep [rtl](rtl) and [sw/export](sw/export) alongside it. The Quartus project is [board.qpf](de2/board.qpf).

## V5 implementation notes

V4 reached 42.10 MHz, with -3.752 ns worst setup at the 20 ns constraint. The 200 negative setup rows across the two slow corners included 198 FC1 and 2 FC2 paths from group selection to output features. The report limits how many paths are shown.

V5 fetches bias during ISSUE and registers the bias sum and scaled value before rounding. Two extra cycles per group across 5 + 7 + 1 groups add 26 cycles. The 50 MHz constraint and UART protocol remain unchanged. The map lookup uses 13 binary digits per entry instead of four hexadecimal digits. All 2048 values were checked against V4.

See [verification.txt](verification.txt) for simulation results. V5 requires a fresh Quartus fit. Review timing at every corner and the I/O assignment and pooling loop warnings before deployment.


[Performance history](PERFORMANCE.md) · [V5 reports](results/v5) · [Protocol and source map](de2/README.md)
