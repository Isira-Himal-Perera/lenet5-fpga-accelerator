package require qsys
set_module_property NAME ln12_bridge
set_module_property VERSION 1.0
set_module_property DISPLAY_NAME "V12 bridge - lenet_io_bridge"
set_module_property GROUP "LeNet V12"
add_fileset synth QUARTUS_SYNTH "" ""
set_fileset_property synth TOP_LEVEL lenet_io_bridge
add_fileset_file lenet_io_bridge.sv SYSTEM_VERILOG PATH lenet_io_bridge.sv TOP_LEVEL_FILE
add_interface clock clock end
add_interface_port clock clk clk Input 1
add_interface reset reset end
set_interface_property reset associatedClock clock
set_interface_property reset synchronousEdges DEASSERT
add_interface_port reset rst_n reset_n Input 1
add_interface bytes conduit end
set_interface_property bytes associatedClock clock
add_interface_port bytes rx_data rx_data Input 8
add_interface_port bytes rx_valid rx_valid Input 1
add_interface_port bytes tx_data tx_data Output 8
add_interface_port bytes tx_valid tx_valid Output 1
add_interface_port bytes tx_ready tx_ready Input 1
add_interface frame conduit end
set_interface_property frame associatedClock clock
add_interface_port frame image_we image_we Output 1
add_interface_port frame image_addr image_addr Output 10
add_interface_port frame image_data image_data Output 8
add_interface_port frame core_start start Output 1
add_interface_port frame core_ready ready Input 1
add_interface_port frame core_done done Input 1
add_interface_port frame core_digit digit Input 4
add_interface_port frame core_logits logits Input 320
add_interface_port frame debug_addr debug_addr Output 11
add_interface_port frame debug_data debug_data Input 8

add_interface control conduit end
set_interface_property control associatedClock clock
add_interface_port control request request Output 1
add_interface_port control grant grant Input 1
add_interface_port control completed completed Output 1
