# DE2-115 accelerator · V6

[Ubuntu and Windows installation guide](../README.md) · [First prediction](../README.md#first-prediction) · [Quartus build](../README.md#quartus) · [Board test](../README.md#board-test)

Run commands from [de2](de2). Keep [rtl](rtl) and [sw/export](sw/export) alongside it. The Quartus project is [board.qpf](de2/board.qpf).

## V6 address generation

FC1 reads 16 feature maps in channel order. A five-bit offset advances from 0 through 24 before the four-bit channel counter advances. The testbench compares every issued address with the original division and remainder calculation. The dense layers retain 24, 12 and 10 lanes.

Run `bash verify_v6.sh` from `de2` with the environment active. The script writes `~/Downloads/lenet5_V6_reports.zip` after compilation and checks timing.

[Simulation results](verification.txt) · [Performance history](PERFORMANCE.md) · [Quartus summaries](results/v6) · [Protocol and source map](de2/README.md)
