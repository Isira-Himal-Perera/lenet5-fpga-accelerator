#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")"
Q="${Q:-$HOME/intelFPGA_lite/23.1std/quartus}"
export PATH="$Q/bin:$Q/sopc_builder/bin:$PATH"
qsys-script --search-path='./ip/**/*,$' --script=generate.tcl
grep -q supervisor lenet_v12.qsys
quartus_sh --flow compile board 2>&1 | tee compile.log
cat output_files/board.{fit,sta}.summary
grep -im4 'rv_control\|picorv32' output_files/board.fit.rpt || echo 'Check supervisor hierarchy manually'
