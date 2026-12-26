#!/usr/bin/env bash
set -eu
cd "$(dirname "$0")"
v=(verilator)
if python3 -m verilator --version >/dev/null 2>&1; then v=(python3 -m verilator); fi
mkdir -p project/mem
"${v[@]}" --binary --timing -j 4 --Mdir project/mem/sim --top-module tb -Wno-fatal memtest/tb.sv memtest/checkmem.sv dram.sv ../v16/de2/ip/ln12_timing/ln12_clock.sv >project/mem/simulation.log 2>&1 || { tail -35 project/mem/simulation.log; exit 1; }
for fault in '+timeout' '' '+dram' '+sram' '+dram +sram'; do project/mem/sim/Vtb $fault; done
