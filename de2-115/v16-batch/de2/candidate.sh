#!/usr/bin/env bash
# Use a fresh destination. Never replace the checkout or its default model.
set -eu
cd "$(dirname "$0")"
dst=$(mktemp -d)
echo "Candidate workspace: $dst"
mkdir "$dst/de2"
cp -r ../sw "$dst/"
cp -r rom ip *.sv *.py *.sh *.qpf *.qsf *.sdc *.tcl *.ld *.c viewer.in "$dst/de2/"
checkpoint="${1:-../experiments/qat-epoch1.npz}"
cp "$checkpoint" "$dst/weights.npz"
cd "$dst/de2"
python3 export_qat.py ../weights.npz
python3 verify_rom.py
python3 model.py
echo "Candidate ready in $dst/de2"
