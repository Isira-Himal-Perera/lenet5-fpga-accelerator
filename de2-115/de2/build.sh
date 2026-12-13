#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")"
python3 pack.py
quartus_sh --flow compile board 2>&1 | tee build.log
echo 'Review these resource and timing summaries before programming:'
ls output_files/{board.fit.summary,board.sta.summary,board.sof}
cat output_files/{board.fit.summary,board.sta.summary}
