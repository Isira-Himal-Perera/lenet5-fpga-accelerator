#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")"
python3 model.py
python3 pack.py
python3 vectors.py
for top in tb_hex tb_argmax tb_core tb_board; do
    "${VERILATOR:-verilator}" --binary --timing -j 4 -Wno-fatal --top-module "$top" -f sources.f "$top.sv"
    "./obj_dir/V$top"
done
