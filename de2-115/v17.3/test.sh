#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")"
out="$PWD/out"
mkdir -p "$out"
if [[ ${LENET_PY_VERILATOR:-0} == 0 ]] && command -v verilator >/dev/null; then V=(verilator); else V=(python3 -m verilator); fi
cd ../v16/de2
s=../../v17.3
"${V[@]}" --binary --timing -j 4 -Wno-fatal --top-module tb --Mdir "$out/obj" "$s"/{tb,stream,scheduler}.sv dram.sv ip/ln12_cnn/*.sv ip/rv_control/picorv32.v >"$out/build.log" 2>&1 || { tail -30 "$out/build.log"; exit 1; }
"$out/obj/Vtb" | tee "$out/capture" | PYTHONPATH=. python3 -u "$s/verify.py"
