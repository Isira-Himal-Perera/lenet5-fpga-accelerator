package require qsys
set_module_property NAME ln12_display
set_module_property VERSION 1.0
set_module_property DISPLAY_NAME "V12 display - ln12_display"
set_module_property GROUP "LeNet V12"
add_fileset synth QUARTUS_SYNTH "" ""
set_fileset_property synth TOP_LEVEL ln12_display
add_fileset_file ln12_display.sv SYSTEM_VERILOG PATH ln12_display.sv TOP_LEVEL_FILE
add_interface clock clock end
add_interface_port clock clk clk Input 1
add_interface reset reset end
set_interface_property reset associatedClock clock
set_interface_property reset synchronousEdges DEASSERT
add_interface_port reset rst_n reset_n Input 1
add_interface status conduit end
set_interface_property status associatedClock clock
add_interface_port status start start Input 1
add_interface_port status ready ready Input 1
add_interface_port status done done Input 1
add_interface_port status digit digit Input 4
add_interface displays conduit end
add_interface_port displays HEX0 hex0 Output 7
add_interface_port displays HEX4 hex4 Output 7
add_interface_port displays HEX5 hex5 Output 7
add_interface_port displays HEX6 hex6 Output 7
add_interface_port displays HEX7 hex7 Output 7
