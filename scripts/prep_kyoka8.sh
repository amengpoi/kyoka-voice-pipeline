#!/usr/bin/env bash
# Prepare the kyoka8 dataset for RVC v2 training.
#
# Required environment:
#   RVC_ROOT   path to an installed Retrieval-based-Voice-Conversion-WebUI checkout
#   DATA_ROOT  directory that contains dataset_raw/
# Optional:
#   RAW_A, RAW_B   two cleaned speech directories to merge
#   EXP (kyoka8), PYTHON (python)
set -euo pipefail

: "${RVC_ROOT:?Set RVC_ROOT to your Retrieval-based-Voice-Conversion-WebUI checkout}"
: "${DATA_ROOT:?Set DATA_ROOT to the directory containing dataset_raw/}"
: "${PYTHON:=python}"
EXP="${EXP:-kyoka8}"
RAW_A="${RAW_A:-${DATA_ROOT}/dataset_raw/kyoka6}"
RAW_B="${RAW_B:-${DATA_ROOT}/dataset_raw/kyoka7}"

if [ ! -d "$RAW_A" ] || [ ! -d "$RAW_B" ]; then
  echo "RAW_A/RAW_B not found. Set RAW_A and RAW_B to two cleaned speech directories." >&2
  exit 1
fi
if [ ! -d "$RVC_ROOT/train" ]; then
  echo "RVC_ROOT does not look like an RVC WebUI checkout: $RVC_ROOT" >&2
  exit 1
fi

cd "$RVC_ROOT"
mkdir -p "logs/${EXP}" logs/mute

export OPENBLAS_NUM_THREADS="${OPENBLAS_NUM_THREADS:-4}"
export OMP_NUM_THREADS="${OMP_NUM_THREADS:-4}"
export MKL_NUM_THREADS="${MKL_NUM_THREADS:-4}"
export NUMEXPR_NUM_THREADS="${NUMEXPR_NUM_THREADS:-4}"

echo "=== 0/5 merge datasets ==="
DST="${DATA_ROOT}/dataset_raw/${EXP}"
mkdir -p "$DST"
rm -f "$DST"/*.wav

i=0
for f in "$RAW_A"/*.wav; do
  [ -f "$f" ] || continue
  cp "$f" "$DST/k6_$(printf '%04d' "$i").wav"
  i=$((i + 1))
done

j=0
for f in "$RAW_B"/*.wav; do
  [ -f "$f" ] || continue
  cp "$f" "$DST/n7_$(printf '%04d' "$j").wav"
  j=$((j + 1))
done

if [ $((i + j)) -eq 0 ]; then
  echo "No .wav files found in RAW_A or RAW_B." >&2
  exit 1
fi
echo "Merged: $i + $j = $((i + j)) wav files"

echo "=== 1/5 preprocess ==="
"$PYTHON" -m train.preprocess "$DST" 32000 4 "logs/${EXP}" False 3.7 2>&1 | tail -6

echo "=== 2/5 extract F0 (RMVPE) ==="
"$PYTHON" -m train.dataset.extract_f0 cpu "logs/${EXP}" 4 rmvpe 2>&1 | tail -4

echo "=== 3/5 extract HuBERT 768 ==="
"$PYTHON" -m train.dataset.extract_hubert_feature cpu 1 0 "logs/${EXP}" v2 False 2>&1 | tail -4

echo "=== 4/5 build filelist ==="
RVC_ROOT="$RVC_ROOT" EXP="$EXP" "$PYTHON" - <<'PY'
import glob
import os
import random

rvc = os.environ["RVC_ROOT"]
exp = os.environ["EXP"]
base = os.path.join(rvc, "logs", exp)
gt = sorted(glob.glob(os.path.join(base, "0_gt_wavs", "*.wav")))

lines = []
for g in gt:
    name = os.path.basename(g)
    f768 = os.path.join(base, "3_feature768", name.replace(".wav", ".npy"))
    f0a = os.path.join(base, "2a_f0", name + ".npy")
    f0b = os.path.join(base, "2b-f0nsf", name + ".npy")
    if not (os.path.exists(f768) and os.path.exists(f0a) and os.path.exists(f0b)):
        continue
    lines.append(f"{g}|{f768}|{f0a}|{f0b}|0")

mute = os.path.join(rvc, "logs", "mute", "0_gt_wavs", "mute32k.wav")
if os.path.exists(mute):
    for _ in range(2):
        lines.append(
            f"{mute}|{os.path.join(rvc, 'logs', 'mute', '3_feature768', 'mute.npy')}|"
            f"{os.path.join(rvc, 'logs', 'mute', '2a_f0', 'mute.wav.npy')}|"
            f"{os.path.join(rvc, 'logs', 'mute', '2b-f0nsf', 'mute.wav.npy')}|0"
        )

random.shuffle(lines)
with open(os.path.join(base, "filelist.txt"), "w", encoding="utf-8") as f:
    f.write("\n".join(lines))
print(f"filelist lines: {len(lines)}")
PY

cp configs/v2/32k.json "logs/${EXP}/config.json"

echo "=== 5/5 build index ==="
"$PYTHON" -m train.train_index "$EXP" v2 assets/indices 4 2>&1 | tail -4 || echo "index failed (index-rate 0 inference does not require a rebuilt index)"

echo "PREP_DONE total=$(find "$DST" -maxdepth 1 -name '*.wav' | wc -l)"
