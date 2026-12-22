"""Known-vector board smoke test. Requires a fresh reset before every run."""
import os
import subprocess
import sys
from pathlib import Path

root = Path(__file__).resolve().parent
ref = root.parent / "v16/de2"
sys.path.insert(0, str(ref))
import model

work = root / "project"
commands = work / "frames.bin"
results = work / "results.bin"
commands.write_bytes(b''.join(model.sample(i % 10).tobytes() for i in range(40)))
results.unlink(missing_ok=True)
subprocess.run(['quartus_stp', '-t', str(root / 'transfer.tcl')], check=True,
               env=dict(os.environ, LN_COMMANDS=str(commands), LN_OUT=str(results)))
raw = results.read_bytes()
if len(raw) != 40*64:
    raise ValueError('Expected 40 frames')
rows = ''.join('ROW '+raw[i:i+64].hex()+'\n' for i in range(0,len(raw),64))
subprocess.run([sys.executable, str(root.parent / 'v17.3/verify.py')],
               input=rows, text=True, check=True, env=dict(os.environ, PYTHONPATH=str(ref)))
