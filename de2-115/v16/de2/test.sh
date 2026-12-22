#!/bin/bash
set -eu
cd "$(dirname "$0")"
if command -v verilator >/dev/null; then V=(verilator); else V=(python3 -m verilator); fi
"${V[@]}" --binary --timing -j 4 -Wno-fatal --top-module tb tb.sv batch.sv dram.sv ip/ln12_cnn/*.sv ip/rv_control/*.*v >build.log 2>&1 || { tail -40 build.log; exit 1; }
export SIM_DIR=sim_output
mkdir -p "$SIM_DIR"
obj_dir/Vtb >"$SIM_DIR/capture"
python3 batch.py --check
python3 test_host.py
"${V[@]}" --binary --timing -j 4 -Wno-fatal --top-module schedule schedule.sv ip/rv_control/*.*v >schedule.log 2>&1 || { tail -40 schedule.log; exit 1; }
obj_dir/Vschedule
