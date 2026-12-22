package require qsys
set_module_property NAME ln12_timing
set_module_property VERSION 1.0
set_module_property DISPLAY_NAME "V12 timing - ln12_clock"
set_module_property GROUP "LeNet V12"
add_fileset synth QUARTUS_SYNTH "" ""
set_fileset_property synth TOP_LEVEL ln12_clock
add_fileset_file ln12_clock.sv SYSTEM_VERILOG PATH ln12_clock.sv TOP_LEVEL_FILE
add_interface clk_out clock start
add_interface_port clk_out clk clk Output 1
add_interface rst_out reset start
set_interface_property rst_out associatedClock clk_out
set_interface_property rst_out synchronousEdges DEASSERT
add_interface_port rst_out rst_n reset_n Output 1
set_interface_property clk_out clockRate 50000000
add_interface inputs conduit end
add_interface_port inputs CLOCK_50 clock50 Input 1
add_interface_port inputs KEY0 key0 Input 1
