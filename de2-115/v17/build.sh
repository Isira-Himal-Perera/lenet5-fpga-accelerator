#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")"
src=../v16/de2
mkdir -p build
out=$(mktemp -d build/run.XXXXXX)
echo "Working directory: $PWD/$out"
mkdir -p "$out/ip/ln12_timing"
cp "$src"/{memcheck.qpf,memcheck.qsf,board.sdc,external-delays.tcl,dram.sv} "$out/"
cp "$src/ip/ln12_timing/ln12_clock.sv" "$out/ip/ln12_timing/"
cp memcheck.sv "$out/"
case "${1:-}" in
  --internal) echo 'Internal baseline only. Expect a blocked timing audit.' ;;
  --board) python3 timing.py derive board.json > "$out/local-delays.tcl" ;;
  --prepare) exit 0 ;;
  *) echo 'Choose --prepare, --internal or --board' >&2; exit 2 ;;
esac
(cd "$out" && quartus_sh --flow compile memcheck 2>&1 | tee compile.log)
python3 timing.py audit "$out/check_output/memcheck"
