#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")"
grep -q 'map_rom' rtl/core.sv
grep -q 'MAP_CAPTURE' rtl/lenet_io_bridge.sv
grep -q 'BIAS_SUM' rtl/dense.sv
grep -q 'pool2_counter' rtl/dense.sv
grep -q "LANES(60)" rtl/core.sv
grep -q "LANES(28)" rtl/core.sv
echo "V12 working directory: $PWD"
grep -q 'shared_scale' rtl/dense.sv
grep -q 'GROUPS=C==1 ? 6 : 4' rtl/conv_stage.sv
status=0
bash test.sh 2>&1 | tee simulation.log || status=$?
if (( status == 0 )); then
    python3 stress.py 2>&1 | tee -a simulation.log || status=$?
fi
if (( status == 0 )); then
bash build.sh || status=$?
fi
grep -E 'Critical Warning|Worst-case setup slack' build.log || true
grep -E '^; +[0-9.]+ MHz' output_files/board.sta.rpt || true
python3 - <<'PY'
from pathlib import Path
from zipfile import ZipFile,ZIP_DEFLATED
out=Path.home()/'Downloads'/'lenet5_V12_JTAG_reports.zip'
out.parent.mkdir(exist_ok=True)
with ZipFile(out,'w',ZIP_DEFLATED) as z:
    for pattern in ('output_files/*.rpt','output_files/*.summary','*.log','*.tcl','board.qsf','board.sdc','rtl/*.sv','*.py','*.sh','tb*.sv'):
        for f in Path('.').glob(pattern):
            z.write(f,'de2/'+str(f))
    for pattern in ('rtl/layers/*.sv','rtl/common/*.sv'):
        for f in Path('..').glob(pattern):
            z.write(f,str(f.relative_to('..')))
print('Reports saved to',out)
PY
if (( status != 0 )); then
    echo 'Verification failed. Inspect simulation.log and build.log if present.'
    exit "$status"
fi
test -s output_files/board.sof
python3 - <<'PY'
from pathlib import Path
import re
report=Path("output_files/board.sta.summary").read_text()
checks=re.findall(r"Type\s*:\s*([^\n]+)\s+Slack\s*:\s*([-+0-9.]+)",report)
if len(checks)<15 or not all(any(kind in n for n,_ in checks) for kind in ['Setup','Hold']):
    raise SystemExit('Timing checks missing. Review board.sta.rpt.')
bad=[(n,v) for n,v in checks if float(v)<0]
for n,v in bad:
    print(f'FAIL {n} {v} ns')
if bad or 'Critical Warning' in Path('build.log').read_text():
    raise SystemExit('Timing failed or critical warning found. Reports have been saved.')
print('No negative slack in summary. Review other warnings and I/O assignments.')
PY
python3 - <<'PY'
from pathlib import Path
import re, hashlib
fit=Path('output_files/board.fit.summary').read_text()
used=re.search(r'Embedded Multiplier 9-bit elements\s*:\s*([0-9,]+)',fit)
if not used:
    raise SystemExit("Review multiplier count in board.fit.summary")
n=int(used[1].replace(',',''))
print('V12 embedded multiplier elements',n,'of 532')
if n>505:
    raise SystemExit('Over 95% multiplier budget. Send the report ZIP for review.')
pins=re.findall(r'set_location_assignment PIN_(\w+) -to (\S+)',Path('board.qsf').read_text())
rpt=Path('output_files/board.fit.rpt').read_text(errors='replace')
if len(pins)!=37 or not all(re.search(r'^; +'+re.escape(k)+r' +; +'+pin+r' +;',rpt,re.M) for pin,k in pins):
    raise SystemExit('Check fitted pins against board.qsf')
print('PASS 37 pin locations. SOF SHA256',hashlib.sha256(Path('output_files/board.sof').read_bytes()).hexdigest())
PY
