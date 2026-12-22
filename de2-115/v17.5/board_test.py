"""Use only after board validation and a fresh reset. Overwrites external memory."""
import argparse
import os
from pathlib import Path
import struct
import subprocess
import sys

root = Path(__file__).resolve().parent
sys.path.insert(0, str(root.parent / 'v16/de2'))
import model

parser = argparse.ArgumentParser(description=__doc__)
parser.add_argument('--count', type=int, default=40, help='number of repeated reference frames')
parser.add_argument('--window', type=int, default=40, help='maximum uncollected frames')
parser.add_argument('--prepare-only', action='store_true')
args = parser.parse_args()
if not 1 <= args.window <= 131072 or not 1 <= args.count <= 2**32-1:
    parser.error('window must be 1..131072 and count 1..4294967295')
work = root / 'project'
work.mkdir(exist_ok=True)
commands = work / 'frames.bin'
results = work / 'results.bin'
samples = [model.sample(i) for i in range(10)]
with commands.open('wb') as f:
    for i in range(args.count):
        f.write(samples[i % 10].tobytes())
print('Input bytes', commands.stat().st_size, 'window', min(args.window,args.count))
if args.prepare_only:
    sys.exit()
results.unlink(missing_ok=True)
subprocess.run(['quartus_stp', '-t', str(root / 'transfer.tcl')], check=True,
               env=dict(os.environ, LN_COMMANDS=str(commands), LN_OUT=str(results),
                        LN_WINDOW=str(args.window)))
reference = [model.infer(x)[1] for x in samples]
peak = 0
with results.open('rb') as f:
    for i in range(args.count):
        digit,*values = struct.unpack('<I10i5I',f.read(64))
        expected = reference[i % 10]
        duration, ticks, ticket, received, busy = values[10:]
        depth = (received-ticket) % 2**32
        if (ticket != i or not 1 <= depth <= args.window or duration != 3442
                or digit != expected.argmax() or values[:10] != expected.tolist()):
            raise ValueError(f'Mismatch at {i}: {values}')
        peak = max(peak,depth)
    if f.read(1):
        raise ValueError('Unexpected trailing results')
print('PASS',args.count,'records. Maximum sampled queue depth',peak)
