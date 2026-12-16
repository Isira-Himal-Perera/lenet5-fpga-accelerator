create_clock -name clk50 -period 20.000 [get_ports CLOCK_50]
derive_clock_uncertainty
set_false_path -from [get_ports KEY0]
set_false_path -from [get_ports UART_RXD] -to [get_registers {*serial*r1}]
set_false_path -to [get_ports UART_TXD]

# No external capture clock on LED segments.
set_false_path -to [get_ports {HEX0[*]}]
set_false_path -to [get_ports {HEX4[*] HEX5[*] HEX6[*] HEX7[*]}]
