#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")"
python3 prepare.py
cd project
V=(python3 -m verilator)
if ! python3 -m verilator --version >/dev/null 2>&1; then V=(verilator); fi
"${V[@]}" --binary -GRETURN_NS="${RETURN_NS:-13}" --timing -j 4 -Wno-fatal --top-module link_tb ../link_tb.sv board.sv stream.sv dram.sv ip/*/*.sv ip/scheduler/picorv32.v >build.log 2>&1 || { tail -30 build.log; exit 1; }
obj_dir/Vlink_tb >capture || { tail capture; exit 1; }
PYTHONPATH=..:../../v16/de2 python3 -c "from verify import verify; verify(bytes.fromhex([x[4:] for x in open('capture') if x.startswith('RAW ')][0]),1,True)"
PYTHONPATH=../../v16/de2 python3 ../verify.py
python3 ../test_host.py
