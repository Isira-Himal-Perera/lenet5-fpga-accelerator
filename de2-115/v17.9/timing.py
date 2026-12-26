"""Generate a standalone Quartus diagnostic project and audit external timing."""
import argparse, json, math, re, shutil, subprocess, sys, tempfile
from pathlib import Path
root=Path(__file__).resolve().parent
groups={
 'dram_read':'DRAM_DQ[*]',
 'dram_write':'DRAM_DQ[*] DRAM_ADDR[*] DRAM_BA[*] DRAM_CAS_N DRAM_RAS_N DRAM_WE_N',
 'sram_read':'SRAM_DQ[*]',
 'sram_write':'SRAM_DQ[*] SRAM_ADDR[*] SRAM_WE_N SRAM_CE_N SRAM_OE_N'}
def constraints(path):
    s="""create_clock -name clk50 -period 20.000 [get_ports CLOCK_50]
create_generated_clock -name dram50 -source [get_ports CLOCK_50] -invert [get_ports DRAM_CLK]
derive_clock_uncertainty
set_false_path -from [get_ports KEY0]
set_false_path -to [get_ports {HEX0[*] HEX4[*] HEX5[*] HEX6[*] HEX7[*]}]
"""
    if not path:
        return s+'post_message -type warning "Internal baseline only. Both memory interfaces lack external timing bounds."\n'
    bounds=json.loads(path.read_text())
    if not str(bounds.get('source') or '').strip(): sys.exit('Missing board timing provenance')
    for name,ports in groups.items():
        lo,hi=bounds[name]
        if not all(type(n) in (int,float) and math.isfinite(n) for n in (lo,hi)) or lo>=hi:
            sys.exit('Provide real [min,max] timing bounds in ns for '+name)
        clock='dram50' if name.startswith('dram') else 'clk50'
        direction='input' if name.endswith('read') else 'output'
        for side,val in [('min',lo),('max',hi)]:
            s+=f'set_{direction}_delay -clock [get_clocks {clock}] -{side} {val} [get_ports {{{ports}}}]\n'
    return s

def audit(report):
    s=report.read_text(errors='replace')
    missing=set()
    section=''
    for line in s.splitlines():
        fields=[x.strip() for x in line.split(';')]
        if len(fields)<3: continue
        if fields[1] in ('Unconstrained Input Ports','Unconstrained Output Ports') and not fields[2]:
            section=fields[1].split()[1]
        elif section and fields[1].startswith(('SRAM_','DRAM_')):
            missing.add((section,fields[1]))
        elif len(fields)==3 and fields[1] and not fields[2]: section=''
    for d in ('Input','Output'):
        for bus in ('DRAM','SRAM'):
            print(d,bus,'unconstrained',sum(k==d and p.startswith(bus) for k,p in missing))
    summary=report.with_suffix('.summary').read_text()
    slack=[float(x) for x in re.findall(r'Slack\s*:\s*(-?[\d.]+)',summary)]
    if missing or 'Unconstrained Paths Summary' not in s or 'dram50' not in summary or not slack or min(slack)<0:
        sys.exit('BLOCKED: external paths missing, negative slack or insufficient reports')
    print('Basic checks clear. Manual review required for external paths, pulse widths and turnaround.')
if __name__=='__main__':
    if not Path("bounds.json").is_file() or not Path("project/board.sdc").is_file() or Path("project/board.sdc").read_text()!=constraints(Path("bounds.json")): sys.exit("BLOCKED: missing bounds or stale constraints")
    if Path("project/platform_output/platform.sta.rpt").stat().st_mtime < Path("project/board.sdc").stat().st_mtime: sys.exit("BLOCKED: recompile after changing constraints")
    audit(Path('project/platform_output/platform.sta.rpt'))
