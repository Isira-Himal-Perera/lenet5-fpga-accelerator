# Run under quartus_stp. Binary strings are MSB first.
proc exchange {seq word} {
    global idx
    write_source_data -instance_index $idx -value $word
    set last ""
    for {set i 0} {$i<100} {incr i} {
        set p [string trim [read_probe_data -instance_index $idx]]
            if {[string length $p]!=256 || [regexp {[^01]} $p]} {error "Unexpected probe format"}
        if {[string range $p 0 15] eq "10100101$seq" && $p eq $last} {return $p}
        set last $p
    }
    error "No stable acknowledgement. Reprogram board.sof, tap KEY0 and retry."
}
proc run_frame {} {
    global env
    set f [open $env(LN_COMMANDS) r]
    set commands [split [string trim [read $f]] "\n"]
    close $f
    set zero [string repeat 0 256]
    exchange 00000000 $zero
    foreach cmd $commands {
        set p [exchange [string range $cmd 0 7] $cmd]
        if {[string index $cmd 8] eq "1"} {puts "LN_REPLY=$p"}
    }
    exchange 00000000 $zero
    puts "LN_DONE"
}
if {![llength [info commands get_insystem_source_probe_instance_info]]} {load_package insystem_source_probe}
set targets {}
foreach cable [get_hardware_names] {
    foreach dev [get_device_names -hardware_name $cable] {
        if {![string match -nocase *EP4CE115* $dev]} {continue}
        foreach info [get_insystem_source_probe_instance_info -hardware_name $cable -device_name $dev] {
            if {[lsearch -exact $info LN12]>=0} {lappend targets [list $cable $dev [lindex $info 0]]}
        }
    }
}
if {[llength $targets]!=1} {error "Expected one EP4CE115 with LN12. Check jtagconfig and program V12 JTAG."}
lassign [lindex $targets 0] cable dev idx
start_insystem_source_probe -hardware_name $cable -device_name $dev
set failed [catch {run_frame} why]
end_insystem_source_probe
if {$failed} {error $why}
