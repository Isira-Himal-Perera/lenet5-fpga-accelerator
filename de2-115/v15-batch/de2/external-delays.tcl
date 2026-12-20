# Optional timing template. Supply board-specific bounds before sourcing.
foreach key {read_min read_max write_min write_max} {
    if {![info exists $key] || ![string is double -strict [set $key]]} {
        error "Missing measured or derived SDRAM timing bound $key in ns"
    }
}
if {$read_min > $read_max || $write_min > $write_max} {error "Reversed bounds"}
set dq [get_ports {DRAM_DQ[*]}]
set outputs [get_ports {DRAM_DQ[*] DRAM_ADDR[*] DRAM_BA[*] DRAM_CAS_N DRAM_RAS_N DRAM_WE_N}]
set_input_delay -clock [get_clocks dram50] -min $read_min $dq
set_input_delay -clock [get_clocks dram50] -max $read_max $dq
set_output_delay -clock [get_clocks dram50] -min $write_min $outputs
set_output_delay -clock [get_clocks dram50] -max $write_max $outputs
