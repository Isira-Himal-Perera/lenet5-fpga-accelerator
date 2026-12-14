# DE2-115 accelerator · V8.1

**[Choose a version and download the board package](../README.md#which-version-should-i-run)**. Start with V8.1. Keep V6 as the fallback. Skip V8. V7 is a benchmark.

For development, follow the [Ubuntu and Windows guide](../README.md#working-from-source). Run `bash verify_v8.sh` from `de2` on Ubuntu. The project is `de2/board.qpf`. Keep the sibling RTL and exported weights alongside it.

V8.1 uses 2 Conv1 engines, 4 Conv2 engines and 30/14/10 dense lanes. Expect 6,842 core cycles and 6,843 on UART. Hardware testing is pending.

[Simulation](verification.txt) · [Performance](PERFORMANCE.md) · [Quartus summaries](results/v8.1) · [Protocol](de2/README.md)
