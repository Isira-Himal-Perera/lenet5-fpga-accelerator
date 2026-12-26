"""Physical board checks after timing review. Overwrites images and results."""
import subprocess,sys
from pathlib import Path
root=Path(__file__).resolve().parent
for n in (1,10,40):
    for mode in (['--live'],['--wide']):
        for trial in range(3):
            for flags in [mode]+[['--replay','--wide']]*3:
                print(n,trial,flags,flush=True)
                subprocess.run([sys.executable,str(root/'board_test.py'),'--count',str(n),*flags],check=True)
print('PASS all live, stored and repeated replay checks')
