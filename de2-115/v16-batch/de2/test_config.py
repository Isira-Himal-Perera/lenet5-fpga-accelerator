"""Exercise host address protocol and timing equations without programming a board."""
import sys, tempfile, subprocess, os, struct
from pathlib import Path
from timing import bounds
p=dict(clock=[1,2],read=[1,3],write=[1,4],tac=[2,5],setup=2,hold=1)
assert bounds(p)==dict(read_min=4,read_max=10,write_min=-2,write_max=5)
with tempfile.TemporaryDirectory() as d:
    d=Path(d)
    mock=d/'quartus_stp'
    mock.write_text('#!/bin/sh\ncp "$LN_COMMANDS" "$CAPTURE"\nexit 88\n')
    mock.chmod(0o755)
    addr=d/'list'
    buf=d/'raw'
    for values,replay,valid in [([0,16],False,False),([1,1024],True,False),
            ([0,0x063ffc10],False,False),([0x063ffc00,16],False,True),([16,16],True,True)]:
        addr.write_text('\n'.join(map(hex,values)))
        buf.unlink(missing_ok=True)
        r=subprocess.run([sys.executable,'batch.py','--count','2','--addresses',addr]+(['--replay'] if replay else []),
            env=dict(os.environ,PATH=str(d)+':'+os.environ['PATH'],CAPTURE=str(buf)),capture_output=True)
        if not valid:
            assert r.returncode==2 and not buf.exists()
            continue
        expected=bytearray(struct.pack('<I',2+(replay<<23))+bytes(2))
        for i,a in enumerate(values):
            expected.extend(struct.pack('<I',a))
            if not replay: expected.extend(bytes.fromhex(Path(f'../sw/export/input_img_{i}.hex').read_text()))
        assert buf.read_bytes()==expected and b'88' in r.stderr
print('PASS host descriptors, invalid ranges, replay and synthetic timing bounds')
