package require qsys
set_module_property NAME ln12_serial
set_module_property VERSION 1.0
set_module_property DISPLAY_NAME "V12 serial - jtag_link"
set_module_property GROUP "LeNet V12"
add_fileset synth QUARTUS_SYNTH "" ""
set_fileset_property synth TOP_LEVEL jtag_link
add_fileset_file jtag_link.sv SYSTEM_VERILOG PATH jtag_link.sv TOP_LEVEL_FILE
add_interface clock clock end
add_interface_port clock clk clk Input 1
add_interface reset reset end
set_interface_property reset associatedClock clock
set_interface_property reset synchronousEdges DEASSERT
add_interface_port reset rst_n reset_n Input 1
add_interface bytes conduit end
set_interface_property bytes associatedClock clock
add_interface_port bytes rx rx_data Output 8
add_interface_port bytes rv rx_valid Output 1
add_interface_port bytes tx tx_data Input 8
add_interface_port bytes tv tx_valid Input 1
add_interface_port bytes tr tx_ready Output 1
add_interface_port bytes accept rx_ready Input 1
