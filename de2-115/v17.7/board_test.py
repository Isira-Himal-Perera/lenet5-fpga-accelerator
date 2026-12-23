"""Use only after board validation and reset before first upload only. Overwrites external memory."""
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
parser.add_argument('--wide',action='store_true')
parser.add_argument('--live',action='store_true')
parser.add_argument('--replay',action='store_true')
parser.add_argument('--prepare-only',action='store_true')
parser.add_argument('--image',type=Path,help='one 32x32 grayscale image, bright digit on black')
args=parser.parse_args()
if args.image: args.count=1
if args.live and (args.replay or args.wide):
    parser.error('live always returns full records and requires upload')
if not 1<=args.count<=(32768 if args.wide else 131072):
    parser.error('count outside memory capacity')
flags=128*args.replay+64*args.live+32*args.wide
work = root / 'project'
work.mkdir(exist_ok=True)
commands = work / 'frames.bin'
results = work / 'results.bin'
samples = [model.sample(i) for i in range(10)]
if args.image:
    from PIL import Image
    import numpy as np
    with Image.open(args.image) as im:
        if im.size!=(32,32): parser.error('expected exactly 32x32 pixels')
        samples=[np.array(im.convert('L'),dtype=np.uint8)]
    print('Software reference digit',model.infer(samples[0])[1].argmax())
with commands.open('wb') as f:
    for i in range(args.count):
        f.write(samples[i % 10].tobytes())
if args.prepare_only: sys.exit()
results.unlink(missing_ok=True)
subprocess.run(['quartus_stp','-t',str(root/'transfer.tcl')],check=True,
    env=dict(os.environ,LN_COMMANDS=str(commands),LN_OUT=str(results),LN_FLAGS=str(flags)))
from verify import verify
verify(results.read_bytes(),args.count,args.wide or args.live,samples)
if args.count==1:
    print('Hardware digit',struct.unpack_from('<I',results.read_bytes())[0])
