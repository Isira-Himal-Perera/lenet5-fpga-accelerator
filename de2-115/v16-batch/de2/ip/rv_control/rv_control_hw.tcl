package require qsys
set_module_property NAME rv_control
set_module_property VERSION 1.0
set_module_property DISPLAY_NAME "V16 PicoRV32 batch scheduler"
set_module_property GROUP "LeNet V12"
add_fileset synth QUARTUS_SYNTH "" ""
set_fileset_property synth TOP_LEVEL rv_control
add_fileset_file picorv32.v VERILOG PATH picorv32.v
add_fileset_file rv_control.sv SYSTEM_VERILOG PATH rv_control.sv TOP_LEVEL_FILE
add_interface clock clock end
add_interface_port clock clk clk Input 1
add_interface reset reset end
set_interface_property reset associatedClock clock
set_interface_property reset synchronousEdges DEASSERT
add_interface_port reset rst_n reset_n Input 1
add_interface control conduit end
set_interface_property control associatedClock clock
add_interface_port control run run Input 1
add_interface_port control idle idle Input 1
add_interface_port control completed completed Input 1
add_interface_port control first first Input 17
add_interface_port control limit limit Input 17
add_interface_port control fetch fetch Output 1
add_interface_port control launch launch Output 1
add_interface_port control spill spill Output 1
add_interface_port control finish_batch finish_batch Output 1
add_interface_port control slot slot Output 17
