create_clock -name clk50 -period 20.000 [get_ports CLOCK_50]
create_generated_clock -name dram50 -source [get_ports CLOCK_50] -invert [get_ports DRAM_CLK]
derive_clock_uncertainty
set_false_path -from [get_ports KEY0]

# No external capture clock on LED segments.
set_false_path -to [get_ports {HEX0[*]}]
set_false_path -to [get_ports {HEX4[*] HEX5[*] HEX6[*] HEX7[*]}]
