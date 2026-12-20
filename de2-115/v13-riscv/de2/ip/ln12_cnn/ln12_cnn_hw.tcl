package require qsys
set_module_property NAME ln12_cnn
set_module_property VERSION 1.0
set_module_property DISPLAY_NAME "V12 cnn - ln12_cnn"
set_module_property GROUP "LeNet V12"
add_fileset synth QUARTUS_SYNTH "" ""
set_fileset_property synth TOP_LEVEL ln12_cnn
add_fileset_file conv1.sv SYSTEM_VERILOG PATH conv1.sv
add_fileset_file conv2.sv SYSTEM_VERILOG PATH conv2.sv
add_fileset_file conv_stage.sv SYSTEM_VERILOG PATH conv_stage.sv
add_fileset_file core.sv SYSTEM_VERILOG PATH core.sv
add_fileset_file dense.sv SYSTEM_VERILOG PATH dense.sv
add_fileset_file line_buffer_5x5.sv SYSTEM_VERILOG PATH line_buffer_5x5.sv
add_fileset_file ln12_cnn.sv SYSTEM_VERILOG PATH ln12_cnn.sv TOP_LEVEL_FILE
add_fileset_file pool_2x2.sv SYSTEM_VERILOG PATH pool_2x2.sv
add_interface clock clock end
add_interface_port clock clk clk Input 1
add_interface reset reset end
set_interface_property reset associatedClock clock
set_interface_property reset synchronousEdges DEASSERT
add_interface_port reset rst_n reset_n Input 1
add_interface frame conduit end
set_interface_property frame associatedClock clock
add_interface_port frame image_we image_we Input 1
add_interface_port frame image_addr image_addr Input 10
add_interface_port frame image_data image_data Input 8
add_interface_port frame start start Input 1
add_interface_port frame ready ready Output 1
add_interface_port frame done done Output 1
add_interface_port frame digit digit Output 4
add_interface_port frame logits logits Output 320
add_interface_port frame debug_addr debug_addr Input 11
add_interface_port frame debug_data debug_data Output 8
add_interface status conduit end
set_interface_property status associatedClock clock
add_interface_port status stat_start start Output 1
add_interface_port status stat_ready ready Output 1
add_interface_port status stat_done done Output 1
add_interface_port status stat_digit digit Output 4
