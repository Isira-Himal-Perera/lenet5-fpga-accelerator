"""Run the existing 100-record regression over all 10,000 MNIST test images.
Use independent working directories, eliminating any writes to model or ROM files.
"""
from pathlib import Path
import argparse, subprocess, tempfile, struct
from concurrent.futures import ThreadPoolExecutor
import numpy as np
import model
from evaluate import dataset,evaluate

root=Path(__file__).resolve().parent

def regression(i):
    with tempfile.TemporaryDirectory() as tmp:
        path=Path(tmp)/'images'
        path.write_bytes(images[i:i+100].tobytes())
        run=subprocess.run([root/'obj_dir/Vtb','+mnist='+str(path)],cwd=root,capture_output=True,text=True)
        if run.returncode: raise RuntimeError(run.stdout[-500:]+run.stderr[-500:])
        records=[struct.unpack('<I10iIII8x8I',bytes.fromhex(line[4:])) for line in run.stdout.splitlines() if line.startswith('ROW ')]
        if len(records)!=100: raise ValueError('Incomplete output')
        selected=range(i,i+100)
        for row,idx in zip(records,selected):
            if row[0]!=pred[idx] or tuple(row[1:11])!=tuple(scores[idx]):
                raise AssertionError(f'RTL mismatch at test image {idx}')
        return len(records)

if __name__=='__main__':
    p=argparse.ArgumentParser()
    p.add_argument('archive')
    p.add_argument('--jobs',type=int,default=2)
    p.add_argument('--groups',type=int,default=100)
    args=p.parse_args()
    if not 1<=args.groups<=100: p.error('Invalid group count')
    data=dataset(args.archive)
    images=np.pad(data['x_test'],((0,0),(2,2),(2,2)))
    scores,cm=evaluate(data,model.WEIGHTS,model.BIAS,model.SCALES)
    pred=scores.argmax(1)
    with ThreadPoolExecutor(args.jobs) as pool:
        total=sum(pool.map(regression,range(0,100*args.groups,100)))
    print('PASS',args.groups*100,'distinct images,',total,'records')
