"""Reuse the compiled core testbench with temporary data. Leave the bundled samples intact."""
from pathlib import Path
from tempfile import TemporaryDirectory
import subprocess
import numpy as np
from model import infer, HERE

rng = np.random.default_rng(901)
y,x=np.indices((32,32))
patterns = [np.zeros((32,32)),np.full((32,32),255),255*((x+y)%2),
            (x+32*y)%256,255*(x==y),255*((x==0)|(x==31)|(y==0)|(y==31))]
with TemporaryDirectory() as temp:
    root=Path(temp)
    work=root/'de2'
    export=root/'sw/export'
    export.mkdir(parents=True)
    (work/'vectors').mkdir(parents=True)
    (work/'rom').symlink_to(HERE/'rom',target_is_directory=True)
    for name in ('fc1_bias.hex','fc2_bias.hex','fc3_bias.hex'):
        (export/name).symlink_to(HERE.parent/'sw/export'/name)
    for b in range(5):
        for i in range(10):
            n=b*10+i
            pixels=(patterns[n].astype(np.uint8) if n<len(patterns)
                    else rng.integers(0,256,size=(32,32),dtype=np.uint8))
            trace,scores=infer(pixels)
            np.savetxt(export/f'input_img_{i}.hex',pixels.ravel(),fmt='%02x')
            maps=np.concatenate([trace[1].ravel(),trace[3].ravel()])
            np.savetxt(work/f'vectors/maps{i}.hex',maps,fmt='%02x')
            np.savetxt(work/f'vectors/scores{i}.hex',scores.astype(np.uint32),fmt='%08x')
        r=subprocess.run([HERE/'obj_dir/Vtb_core'],cwd=work,stdout=subprocess.PIPE,stderr=subprocess.STDOUT,text=True)
        if r.returncode or r.stdout.count('PASS image')!=10 or '%Warning' in r.stdout:
            raise SystemExit(f'Stress batch {b} failed\n{r.stdout}')
print('PASS 50 stress inputs (6 patterns, 44 random), all logits and pooled bytes')
