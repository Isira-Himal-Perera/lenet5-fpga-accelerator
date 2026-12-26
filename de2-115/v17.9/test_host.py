"""Check Tcl packet framing using mocked JTAG responses and real simulation records."""
import os,subprocess,tempfile
from pathlib import Path
os.chdir(Path(__file__).resolve().parent)
with tempfile.TemporaryDirectory() as d:
 p=Path(d)
 source=bytes(range(256))*160
 reply=b''.join(bytes.fromhex(x[4:]) for x in Path('project','capture').read_text().splitlines() if x.startswith('ROW '))
 (p/'in').write_bytes(source)
 (p/'ref').write_bytes(reply)
 script=Path('transfer.tcl').read_text().split('if {![llength')[0]+'''
set idx 0
set rx [open ref rb]
set tx [open sent wb]
proc write_source_data {args} {
 global rx tx result
 set b [lindex $args end]
 if {[string length $b]!=256} {error "Bad width"}
 scan [string range $b 9 15] %b n
 set tail ""
 if {[string index $b 8]} {
  binary scan [read $rx $n] B* tail
 } elseif {$n>0} {
  puts -nonewline $tx [binary format B* [string range $b 16 [expr {15+8*$n}]]]
 }
 set result "10100101[string range $b 0 7][string repeat 0 [expr {240-[string length $tail]}]]$tail"
}
proc read_probe_data {args} {global result; return $result}
run_frame
close $tx
'''
 (p/'mock.tcl').write_text(script)
 for flags in (0,32,128,160,64):
  expected=reply[2*64:42*64] if flags&96 else reply[82*64:82*64+640]
  (p/'ref').write_bytes(expected)
  subprocess.run(['tclsh','mock.tcl'],cwd=p,env=dict(os.environ,LN_COMMANDS='in',LN_OUT='out',LN_FLAGS=str(flags)),check=True)
  if (p/'sent').read_bytes()!=bytes([40,0,flags])+(b'' if flags&128 else source) or (p/'out').read_bytes()!=expected: raise ValueError('Packet mismatch')
 print('PASS mock transport')
 for flags in (4,132,168):
  (p/'in').write_bytes(source[:1024])
  expected=source[:1024] if flags!=168 else reply[:64]
  (p/'ref').write_bytes(expected)
  subprocess.run(['tclsh','mock.tcl'],cwd=p,env=dict(os.environ,LN_COMMANDS='in',LN_OUT='out',LN_FLAGS=str(flags)),check=True)
  assert (p/'sent').read_bytes()==bytes([1,0,flags])+(source[:1024] if flags==4 else b'')
  assert (p/'out').read_bytes()==expected
 print('PASS diagnostic framing')
