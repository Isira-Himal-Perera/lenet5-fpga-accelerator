#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")"
test -s board-delays.tcl || { echo "Run python3 timing.py with measured board data first"; exit 1; }
for id in ln12_timing ln12_serial ln12_display rv_control ln16_batch; do
    test -s "ip/$id/${id}_hw.tcl" || { echo "Missing component $id" >&2; exit 1; }
done
qsys-script --search-path='./ip/ln12_timing,./ip/ln12_serial,./ip/ln12_display,./ip/rv_control,./ip/ln16_batch,$' --script=generate.tcl 2>&1 | tee generation.log
if grep -Ei 'Error:' generation.log; then exit 1; fi
test -s lenet_v16.qsys
quartus_sh --flow compile platform 2>&1 | tee compile.log
cat platform_output/platform.{fit,sta}.summary
