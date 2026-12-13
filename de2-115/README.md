# LeNet-5 V5 for DE2-115

Activate the earlier Python environment and run bash verify_v5.sh from de2 with Verilator and Quartus on PATH. Use de2/board.qpf. The historical upstream simulation and FPGA targets use other interfaces. After a successful Quartus build the script writes ~/Downloads/lenet5_V5_reports.zip before checking timing. A timing failure returns nonzero and leaves reports available.

V4 reached 42.10 MHz, with -3.752 ns worst setup at the 20 ns constraint. The 200 negative setup rows across the two slow corners included 198 FC1 and 2 FC2 paths from group selection to output features. The report limits how many paths are shown.

V5 fetches bias during ISSUE and registers the bias sum and scaled value before rounding. Two extra cycles per group across 5 + 7 + 1 groups add 26 cycles. The 50 MHz constraint and UART protocol remain unchanged. The map lookup uses 13 binary digits per entry instead of four hexadecimal digits. All 2048 values were checked against V4.

See verification.txt for simulation results. V5 requires a fresh Quartus fit. Review timing at every corner and the I/O assignment and pooling loop warnings before deployment.
