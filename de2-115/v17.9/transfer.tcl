# Run under quartus_stp. Binary strings are MSB first.
proc exchange {seq word} {
    global idx
    write_source_data -instance_index $idx -value $word
    set last ""
    set deadline [expr {[clock milliseconds]+60000}]
    while {[clock milliseconds] < $deadline} {
        set p [string trim [read_probe_data -instance_index $idx]]
            if {[string length $p]!=256 || [regexp {[^01]} $p]} {error "Unexpected probe format"}
        if {[string range $p 0 15] eq "10100101$seq" && $p eq $last} {return $p}
        set last $p
    }
    error "No stable acknowledgement. Reprogram platform.sof, tap KEY0 and retry."
}
proc run_frame {} {
    global env
    set zero [string repeat 0 256]
    exchange 00000000 $zero
    set seq 0
    set f [open $env(LN_COMMANDS) rb]
    set out [open $env(LN_OUT) wb]
    set count [expr {[file size $env(LN_COMMANDS)] / 1024}]
    set flags $env(LN_FLAGS)
    set window $count
    set chunks {16}
    if {$flags & 4} {set chunks [concat [lrepeat 34 30] 4]}
    if {$flags & 96} {set chunks {30 30 4}}
    if {$flags & 64} {set window [expr {min(2,$count)}]}
    set header [binary format ccc [expr {$count&255}] [expr {($count>>8)&255}] [expr {($count>>16)|$flags}]]
    binary scan [binary format cca30 1 3 $header] B* bits
    exchange 00000001 $bits
    set seq 1
    for {set k 0} {$k < $count+$window-1} {incr k} {
        if {$k < $count && !($flags & 128)} {
            for {set i 0} {$i < 1024} {incr i 30} {
                set n [expr {min(30,1024-$i)}]
                set chunk [read $f $n]
                if {[string length $chunk]!=$n} {error "Short frame"}
                set seq [expr {1+$seq%255}]
                binary scan [binary format cca30 $seq $n $chunk] B* bits
                exchange [string range $bits 0 7] $bits
            }
        }
        if {$k >= $window-1} {
            foreach n $chunks {
                set seq [expr {1+$seq%255}]
                binary scan [binary format ccx30 $seq [expr {128+$n}]] B* bits
                set p [exchange [string range $bits 0 7] $bits]
                puts -nonewline $out [binary format B* [string range $p [expr {256-8*$n}] end]]
            }
            flush $out
        }
    }
    close $f
    close $out
    exchange 00000000 $zero
    puts LN_DONE
}
if {![llength [info commands get_insystem_source_probe_instance_info]]} {load_package insystem_source_probe}
set targets {}
foreach cable [get_hardware_names] {
    foreach dev [get_device_names -hardware_name $cable] {
        if {![string match -nocase *EP4CE115* $dev] && ![string match -nocase *020F70DD* $dev]} {continue}
        foreach info [get_insystem_source_probe_instance_info -hardware_name $cable -device_name $dev] {
            if {[lsearch -exact $info L177]>=0} {lappend targets [list $cable $dev [lindex $info 0]]}
        }
    }
}
if {[llength $targets]!=1} {error "Expected one EP4CE115 with L177. Check jtagconfig and program V17.9 JTAG."}
lassign [lindex $targets 0] cable dev idx
start_insystem_source_probe -hardware_name $cable -device_name $dev
set failed [catch {run_frame} why]
end_insystem_source_probe
if {$failed} {error $why}
