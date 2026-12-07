# Intel Quartus Prime Project (`fpga/quartus/`)

Hardware synthesis, place-and-route, timing constraints, and board pin assignments targeting the Intel Cyclone V FPGA.

## Tracked Files
- Project and settings files (`.qpf`, `.qsf`)
- Synopsys Design Constraints (`.sdc`) for clock definitions and I/O timing
- Pin assignment scripts (`.tcl`) for the target Cyclone V development board

*Note: Generated build directories (`db/`, `incremental_db/`, `output_files/`) and programming bitstreams (`.sof`, `.pof`) are excluded via `.gitignore`.*