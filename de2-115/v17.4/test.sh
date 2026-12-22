#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")"
python3 prepare.py
cd project
V=(python3 -m verilator)
if ! python3 -m verilator --version >/dev/null 2>&1; then V=(verilator); fi
for top in tb link_tb; do
 "${V[@]}" --binary --timing -j 4 -Wno-fatal --top-module "$top" --Mdir "obj_$top" "../$top.sv" board.sv stream.sv dram.sv ip/*/*.sv ip/scheduler/picorv32.v >"$top.log" 2>&1 || { tail -30 "$top.log"; exit 1; }
 "obj_$top/V$top" | tee "$top.capture" | PYTHONPATH=../../v16/de2 python3 -u ../../v17.3/verify.py
done
python3 ../test_host.py
