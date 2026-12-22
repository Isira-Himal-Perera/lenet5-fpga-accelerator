#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")"
python3 prepare.py
cd project
V=(python3 -m verilator)
if ! python3 -m verilator --version >/dev/null 2>&1; then V=(verilator); fi
for top in tb link_tb; do
 "${V[@]}" --binary --timing -j 4 -Wno-fatal --top-module "$top" --Mdir "obj_$top" "../$top.sv" board.sv stream.sv dram.sv ip/*/*.sv ip/scheduler/picorv32.v >"$top.log" 2>&1 || { tail -30 "$top.log"; exit 1; }
 bases=(0)
 if [[ "$top" == tb ]]; then bases+=(7ff8 fff8 17ff8 1fff8 fffffff8); fi
 for base in "${bases[@]}"; do
   echo "$top starting at 0x$base"
   "obj_$top/V$top" "+base=$base" | tee "$top.capture" | PYTHONPATH=../../v16/de2 python3 -u ../verify.py "$base" >"$top-$base.txt" || { tail "$top-$base.txt"; exit 1; }
   grep PASS "$top-$base.txt"
 done
done
python3 ../test_host.py
