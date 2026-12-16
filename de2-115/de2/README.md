# DE2-115 V11 · Developer reference

[Ubuntu and Windows setup](../../README.md) · [Run simulations](../../README.md#rtl-simulation) · [Compile in Quartus](../../README.md#quartus) · [V11 implementation notes](../README.md)

This is the working directory for the GUI, simulation and Quartus commands. The board interface uses 115200 baud, 8N1.

## UART protocol and source map


| Transfer | Bytes, in order |
|---|---|
| Run | ASCII IM, then 1,024 row-major uint8 pixels |
| Result | ASCII LN, digit uint8, cycles uint32 little-endian, ten int32 logits little-endian |
| Maps | ASCII F after a completed result; reply is 1,176 Pool1 bytes then 400 Pool2 bytes, both channel-major |

One host and one request in flight. There is no packet checksum or transaction ID. A reset discards a partial upload. Fetch maps only after a completed inference and before submitting the next image.

| Files | Role |
|---|---|
| app.py, link.py, verify_board.py | GUI, shared host protocol, physical-board acceptance test |
| model.py, pack.py, vectors.py, rom/ | Integer reference, ROM generation, vectors and build inputs |
| rtl/core.sv, rtl/conv_stage.sv, rtl/dense.sv | Accelerator control, convolution/pooling integration and dense pipeline |
| rtl/board.sv, rtl/uart_8n1.sv, rtl/lenet_io_bridge.sv | Board top, serial peripheral and packet bridge |
| tb_hex.sv, tb_argmax.sv, tb_core.sv, tb_board.sv, test.sh | Full inference and serial simulation |
| board.qpf, board.qsf, board.sdc, build.sh | Quartus project, pins, constraints and compile entry point |
| verify_v11.sh | Ubuntu regression, Quartus build, report archive and timing check |

HEX0 shows the FPGA prediction until the next result. HEX7–4 show the core cycle count. Enter both readings, e.g. `3965 7` for sample 0. Check JP6 at 3.3 V and JP7 at 2.5 V before programming. Press KEY0 for a dash. Use `verify_board.py PORT --visual` for a manual display check.
