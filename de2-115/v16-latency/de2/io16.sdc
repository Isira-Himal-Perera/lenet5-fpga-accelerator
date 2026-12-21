# V16 design envelope in ns, NOT measured PCB/device specifications.
# Replace with characterized external delays before board sign-off.
source board.sdc
set read_min 0.0
set read_max 7.5
set write_min -1.5
set write_max 2.5
source external-delays.tcl
