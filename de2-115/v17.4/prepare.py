"""Stage a self-contained Quartus project without changing previous revisions."""
from pathlib import Path
from shutil import copy2, copytree
import os
os.chdir(Path(__file__).resolve().parent)
src=Path('../v16/de2')
out=Path('project')
out.mkdir(exist_ok=True)
copytree(src.parent/"sw/export","sw/export",dirs_exist_ok=True)
for name in ('board.sdc','external-delays.tcl','dram.sv','platform.qpf'):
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
for ip in ('scheduler','ln174_stream'):
    (out/'ip'/ip).mkdir(parents=True,exist_ok=True)
copy2('../v17.3/scheduler.sv',out/'ip/scheduler')
copy2(src/'ip/rv_control/picorv32.v',out/'ip/scheduler')
for old,new,direction in [('rv_control','scheduler','Output'),('ln16_batch','ln174_stream','Input')]:
    opposite='Input' if direction=='Output' else 'Output'
    edit(f'ip/{old}/{old}_hw.tcl',[(old,new),('V16','V17.4'),('batch','stream'),
        (f'add_interface_port control limit limit {opposite} 17\n',''),
        ('finish_stream finish_stream','trap trap')],f'ip/{new}/{new}_hw.tcl')
edit('ip/ln12_serial/jtag_link.sv',[('LN16','L174')])
rename=[('lenet_v16','lenet_v174')]
edit('generate.tcl',rename+[('ln16_batch','ln174_stream'),('rv_control','scheduler')])
edit('platform.qsf',rename)
edit('platform.sh',rename+[('ln16_batch','ln174_stream'),('rv_control','scheduler')])
edit('board.sv',rename+[('finish_batch','trap'),('first,limit,slot','first,slot'),('rv_control','scheduler'),
    ('batch engine','stream engine'),('start,ready,done,digit,run,idle,completed,first,limit,fetch,launch,spill,trap,slot','run,idle,completed,start,ready,done,digit,first,fetch,launch,spill,trap,slot')])
print(out.resolve())
