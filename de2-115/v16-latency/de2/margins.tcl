# Post-fit diagnostics only. No changes are written to the project SDC.
project_open [lindex $quartus(args) 0]
create_timing_netlist
read_sdc
update_timing_netlist
foreach_in_collection op [get_available_operating_conditions] {
    set_operating_conditions $op
    update_timing_netlist
    set corner [get_operating_conditions_info -display_name $op]
    puts "CORNER $corner"
    foreach kind {setup hold} {
        foreach_in_collection path [get_timing_paths -$kind -from_clock clk50 -to_clock clk50 -npaths 1] {
            puts "CORE $kind [get_path_info -slack $path] [get_node_info -name [get_path_info -from $path]] -> [get_node_info -name [get_path_info -to $path]]"
        }
    }
}
# Report paths with the delay bounds loaded from the project.
foreach_in_collection op [get_available_operating_conditions] {
    set_operating_conditions $op
    update_timing_netlist
    puts "PIN SLACK [get_operating_conditions_info -display_name $op]"
    foreach kind {setup hold} {
        foreach {src dst} {dram50 clk50 clk50 dram50} {
            foreach_in_collection path [get_timing_paths -$kind -from_clock $src -to_clock $dst -npaths 1] {
                puts "PIN $src -> $dst $kind [get_path_info -slack $path] [get_node_info -name [get_path_info -from $path]] -> [get_node_info -name [get_path_info -to $path]]"
            }
        }
    }
}
delete_timing_netlist
project_close
