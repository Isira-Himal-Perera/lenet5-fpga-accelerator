"""Compute min/max delays in ns against the forwarded SDRAM clock at the FPGA pin."""
import argparse, json, math
from pathlib import Path

def bounds(p):
    for name in ('clock','write','read','tac'):
        lo,hi=p[name]
        if not (0<=lo<=hi and math.isfinite(hi)): raise ValueError(name)
    if not all(math.isfinite(p[k]) for k in ('setup','hold')): raise ValueError('setup/hold')
    return dict(read_min=p['clock'][0]+p['tac'][0]+p['read'][0],
                read_max=p['clock'][1]+p['tac'][1]+p['read'][1],
                write_min=p['write'][0]-p['clock'][1]-p['hold'],
                write_max=p['write'][1]-p['clock'][0]+p['setup'])

if __name__=='__main__':
    parser=argparse.ArgumentParser()
    parser.add_argument('spec',type=Path)
    a=parser.parse_args()
    p=json.loads(a.spec.read_text())
    if not p.get('part') or not p.get('revision'): parser.error('Identify SDRAM part and board revision')
    delays=bounds(p)
    if delays['write_min']>delays['write_max']: parser.error('Reversed bounds')
    Path('board-delays.tcl').write_text(''.join(f'set {k} {v:.9f}\n' for k,v in delays.items()))
    print(delays)
