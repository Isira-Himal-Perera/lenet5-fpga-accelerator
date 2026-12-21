package require qsys
set_module_property NAME ln15_batch
set_module_property VERSION 1.0
set_module_property DISPLAY_NAME "V16 LeNet and memory transfers"
set_module_property GROUP "LeNet V12"
add_fileset synth QUARTUS_SYNTH "" ""
set_fileset_property synth TOP_LEVEL batch
add_fileset_file batch.sv SYSTEM_VERILOG PATH ../../batch.sv TOP_LEVEL_FILE
add_fileset_file dram.sv SYSTEM_VERILOG PATH ../../dram.sv
add_fileset_file conv1.sv SYSTEM_VERILOG PATH ../ln12_cnn/conv1.sv
add_fileset_file conv2.sv SYSTEM_VERILOG PATH ../ln12_cnn/conv2.sv
add_fileset_file conv_stage.sv SYSTEM_VERILOG PATH ../ln12_cnn/conv_stage.sv
add_fileset_file core.sv SYSTEM_VERILOG PATH ../ln12_cnn/core.sv
add_fileset_file dense.sv SYSTEM_VERILOG PATH ../ln12_cnn/dense.sv
add_fileset_file line_buffer_5x5.sv SYSTEM_VERILOG PATH ../ln12_cnn/line_buffer_5x5.sv
add_fileset_file pool_2x2.sv SYSTEM_VERILOG PATH ../ln12_cnn/pool_2x2.sv
add_interface clock clock end
add_interface_port clock clk clk Input 1
add_interface reset reset end
set_interface_property reset associatedClock clock
set_interface_property reset synchronousEdges DEASSERT
add_interface_port reset rst_n reset_n Input 1
add_interface control conduit end
set_interface_property control associatedClock clock
add_interface_port control run run Output 1
add_interface_port control idle idle Output 1
add_interface_port control completed completed Output 1
add_interface_port control first first Output 17
add_interface_port control limit limit Output 17
add_interface_port control fetch fetch Input 1
add_interface_port control launch launch Input 1
add_interface_port control spill spill Input 1
add_interface_port control finish_batch finish_batch Input 1
add_interface_port control slot slot Input 17
add_interface bytes conduit end
set_interface_property bytes associatedClock clock
add_interface_port bytes rx rx_data Input 8
add_interface_port bytes rv rx_valid Input 1
add_interface_port bytes tx tx_data Output 8
add_interface_port bytes tv tx_valid Output 1
add_interface_port bytes tr tx_ready Input 1
add_interface_port bytes accept rx_ready Output 1
add_interface status conduit end
set_interface_property status associatedClock clock
add_interface_port status start start Output 1
add_interface_port status ready ready Output 1
add_interface_port status done done Output 1
add_interface_port status digit digit Output 4
add_interface mem conduit end
set_interface_property mem associatedClock clock
add_interface_port mem a a Output 13
add_interface_port mem ba ba Output 2
add_interface_port mem cmd cmd Output 3
add_interface_port mem dq dq Bidir 32
