#!/bin/bash
set -eu
verilator --binary --timing -j 4 -Wno-fatal --top-module trace_tb trace.sv ip/ln12_cnn/*.sv ip/ln12_bridge/*.sv ip/rv_control/*.*v >buildtrace 2>&1 || { tail -40 buildtrace; exit 1; }
obj_dir/Vtrace_tb >capture
grep RESULT capture
grep '^PASS' capture
