package require qsys
create_system lenet_v12
set_project_property DEVICE_FAMILY "Cyclone IV E"
set_project_property DEVICE "EP4CE115F29C7"
add_instance timing ln12_timing 1.0
add_instance serial ln12_serial 1.0
add_instance bridge ln12_bridge 1.0
add_instance cnn ln12_cnn 1.0
add_instance display ln12_display 1.0
add_connection timing.clk_out serial.clock
add_connection timing.rst_out serial.reset
add_connection timing.clk_out bridge.clock
add_connection timing.rst_out bridge.reset
add_connection timing.clk_out cnn.clock
add_connection timing.rst_out cnn.reset
add_connection timing.clk_out display.clock
add_connection timing.rst_out display.reset
add_connection serial.bytes bridge.bytes
add_connection bridge.frame cnn.frame
add_connection cnn.status display.status
add_interface inputs conduit end
set_interface_property inputs EXPORT_OF timing.inputs
add_interface displays conduit end
set_interface_property displays EXPORT_OF display.displays
add_instance supervisor rv_control 1.0
add_connection timing.clk_out supervisor.clock
add_connection timing.rst_out supervisor.reset
add_connection bridge.control supervisor.control
save_system lenet_v12.qsys
