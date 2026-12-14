#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")"
grep -q 'map_rom' rtl/core.sv
grep -q 'MAP_CAPTURE' rtl/lenet_io_bridge.sv
grep -q 'BIAS_SUM' rtl/dense.sv
grep -q 'pool2_counter' rtl/dense.sv
echo "V6 working directory: $PWD"
bash test.sh 2>&1 | tee simulation.log
bash build.sh || { echo 'Build failed. Review build.log'; exit 1; }
grep -E 'Critical Warning|Worst-case setup slack' build.log || true
grep -E '^; +[0-9.]+ MHz' output_files/board.sta.rpt || true
python3 - <<'PY'
from pathlib import Path
from zipfile import ZipFile,ZIP_DEFLATED
out=Path.home()/'Downloads'/'lenet5_V6_reports.zip'
out.parent.mkdir(exist_ok=True)
with ZipFile(out,'w',ZIP_DEFLATED) as z:
    for pattern in ('output_files/*.rpt','output_files/*.summary','*.log','board.qsf','board.sdc','rtl/*.sv','pack.py','tb*.sv'):
        for f in Path('.').glob(pattern):
            z.write(f,'de2/'+str(f))
    for pattern in ('rtl/layers/*.sv','rtl/common/*.sv'):
        for f in Path('..').glob(pattern):
            z.write(f,str(f.relative_to('..')))
print('Reports saved to',out)
PY
python3 - <<'PY'
from pathlib import Path
import re
report=Path("output_files/board.sta.summary").read_text()
checks=re.findall(r"Type\s*:\s*([^\n]+)\s+Slack\s*:\s*([-+0-9.]+)",report)
if not checks or not all(any(kind in n for n,_ in checks) for kind in ['Setup','Hold']):
    raise SystemExit('Timing checks missing. Review board.sta.rpt.')
bad=[(n,v) for n,v in checks if float(v)<0]
for n,v in bad:
    print(f'FAIL {n} {v} ns')
if bad or 'Critical Warning (332148)' in Path('build.log').read_text():
    raise SystemExit('Timing failed. Reports have been saved.')
print('No negative slack in summary. Review other warnings and I/O assignments.')
PY
