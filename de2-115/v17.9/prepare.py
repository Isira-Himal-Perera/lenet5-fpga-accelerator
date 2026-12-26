"""Stage a self-contained Quartus project without changing previous revisions."""
from pathlib import Path
from shutil import copy2, copytree
import os
os.chdir(Path(__file__).resolve().parent)
src=Path('../v16/de2')
out=Path('project')
out.mkdir(exist_ok=True)
copytree(src.parent/"sw/export","sw/export",dirs_exist_ok=True)
for name in ('platform.qpf',):
    copy2(src/name,out)
for name in ('rom','ip/ln12_cnn','ip/ln12_timing','ip/ln12_display','ip/ln12_serial'):
    copytree(src/name,out/name,dirs_exist_ok=True)
def edit(name,changes,dest=None):
    text=(src/name).read_text()
    for before,after in changes:
        if before not in text:
            raise ValueError((name,before))
        text=text.replace(before,after)
    (out/(dest or name)).write_text(text)
copy2('stream.sv',out)
copy2('dram.sv',out)
for ip in ('scheduler','ln177_stream'):
    (out/'ip'/ip).mkdir(parents=True,exist_ok=True)
copy2('../v17.3/scheduler.sv',out/'ip/scheduler')
copy2(src/'ip/rv_control/picorv32.v',out/'ip/scheduler')
for old,new,direction in [('rv_control','scheduler','Output'),('ln16_batch','ln177_stream','Input')]:
    opposite='Input' if direction=='Output' else 'Output'
    edit(f'ip/{old}/{old}_hw.tcl',[(old,new),('V16','V17.9'),('batch','stream'),
        (f'add_interface_port control limit limit {opposite} 17\n',''),
        ('finish_stream finish_stream','trap trap')],f'ip/{new}/{new}_hw.tcl')
edit('ip/ln12_serial/jtag_link.sv',[('LN16','L177')])
rename=[('lenet_v16','lenet_v179')]
edit('generate.tcl',rename+[('ln16_batch','ln177_stream'),('rv_control','scheduler')])
edit('platform.qsf',rename)
edit('platform.sh',rename+[('ln16_batch','ln177_stream'),('rv_control','scheduler')])
edit('board.sv',rename+[('finish_batch','trap'),('first,limit,slot','first,slot'),('rv_control','scheduler'),
    ('batch engine','stream engine'),('start,ready,done,digit,run,idle,completed,first,limit,fetch,launch,spill,trap,slot','run,idle,completed,start,ready,done,digit,first,fetch,launch,spill,trap,slot')])
print(out.resolve())
# Use a 128-bit synchronous image store and register the byte lane with its address.
edit('ip/ln12_cnn/core.sv', [
 ('[7:0] image_data','[127:0] image_data'),
 ('[7:0] image[0:2047]', '[127:0] image[0:127]'),
 ('image[{wrbank,image_addr}]','image[{wrbank,image_addr[9:4]}]'),
 ('logic [7:0] pixel_q;\n    always_ff @(posedge clk) pixel_q <= image[{rdbank,a1}];',
  """wire [9:0] probe_addr=debug_addr[10] ? debug_addr[9:0] : a1;
    logic [127:0] row_q;
    logic [3:0] lane_q;
    always_ff @(posedge clk) begin
        row_q <= image[{rdbank,probe_addr[9:4]}];
        lane_q <= probe_addr[3:0];
    end
    wire [7:0] pixel_q=row_q[lane_q*8+:8];""")])
# Terasic DE2-115 User Manual, Table 4-27. Recheck the board revision.
pins={'ADDR':'AB7 AD7 AE7 AC7 AB6 AE6 AB5 AC5 AF5 T7 AF2 AD3 AB4 AC3 AA4 AB11 AC11 AB9 AB8 T8',
      'DQ':'AH3 AF4 AG4 AH4 AF6 AG6 AH6 AF7 AD1 AD2 AE2 AE1 AE3 AE4 AF3 AG3',
      'CE_N':'AF8','OE_N':'AD5','WE_N':'AE8','LB_N':'AD4','UB_N':'AC4'}
board=out/'board.sv'
text=board.read_text()
decl=[]; direct=[]; system=[]
with (out/'platform.qsf').open('a') as q, (out/'ip/ln177_stream/ln177_stream_hw.tcl').open('a') as t:
    print('',file=q); print('',file=t)
    for name,locations in pins.items():
        port='SRAM_'+name
        role='sr_'+name.lower()
        loc=locations.split()
        n=len(loc)
        io='inout' if name=='DQ' else 'output'
        decl.append(f'{io} wire '+(f'[{n-1}:0] ' if n>1 else '')+port)
        direct.append(port)
        system.append(f'.mem_{role}({port})')
        direction='Bidir' if io=='inout' else 'Output'
        print(f'add_interface_port mem {port} {role} {direction} {n}',file=t)
        for i,pin in enumerate(loc):
            signal=port+(f'[{i}]' if n>1 else '')
            print(f'set_location_assignment PIN_{pin} -to {signal}',file=q)
            print(f'set_instance_assignment -name IO_STANDARD "3.3-V LVTTL" -to {signal}',file=q)
board.write_text(text.replace('DRAM_WE_N);','DRAM_WE_N,'+','.join(decl)+');',1)
    .replace('.mem_a(',','.join(system)+',.mem_a(')
    .replace('trap,slot);','trap,slot,'+','.join(direct)+');'))
core=out/'ip/ln12_cnn/core.sv'
s=core.read_text()
assert 'assign debug_data=map_byte_q;' in s
core.write_text(s.replace('assign debug_data=map_byte_q;', 'assign debug_data=debug_addr[10] ? pixel_q : map_byte_q;'))
from timing import constraints
bounds=Path('bounds.json')
(out/'board.sdc').write_text(constraints(bounds) if bounds.exists() else Path('internal.sdc').read_text())
