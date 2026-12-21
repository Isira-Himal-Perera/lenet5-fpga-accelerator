#!/bin/bash
set -eu
cd "$(dirname "$0")"
if command -v verilator >/dev/null; then V=(verilator); else V=(python3 -m verilator); fi
"${V[@]}" --binary --timing -j 4 -Wno-fatal --top-module check_tb check_tb.sv memory_model.sv memcheck.sv dram.sv ip/ln12_timing/ln12_clock.sv >check.log 2>&1 || { tail -30 check.log; exit 1; }
obj_dir/Vcheck_tb
