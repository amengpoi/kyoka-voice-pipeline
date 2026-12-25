#!/usr/bin/env bash
# Train the kyoka8 RVC v2 model directly for 20 epochs.
#
# Required environment:
#   RVC_ROOT   path to an installed Retrieval-based-Voice-Conversion-WebUI checkout
#   PYTHON     Python executable from the RVC virtual environment
# Optional:
#   EXP (kyoka8), EPOCHS (20), LOG (logs/train_direct.log)
set -euo pipefail

: "${RVC_ROOT:?Set RVC_ROOT to your Retrieval-based-Voice-Conversion-WebUI checkout}"
: "${PYTHON:=python}"
EXP="${EXP:-kyoka8}"
EPOCHS="${EPOCHS:-20}"
LOG="${LOG:-logs/train_direct.log}"

cd "$RVC_ROOT"

export OPENBLAS_NUM_THREADS="${OPENBLAS_NUM_THREADS:-4}"
export OMP_NUM_THREADS="${OMP_NUM_THREADS:-4}"
export MKL_NUM_THREADS="${MKL_NUM_THREADS:-4}"
export NUMEXPR_NUM_THREADS="${NUMEXPR_NUM_THREADS:-4}"
export MALLOC_ARENA_MAX="${MALLOC_ARENA_MAX:-2}"

for f in assets/pretrained_v2/f0G32k.pth assets/pretrained_v2/f0D32k.pth; do
  if [ ! -f "$f" ]; then
    echo "Missing pretrained model: $f" >&2
    exit 1
  fi
done

mkdir -p "$(dirname "$LOG")"
echo "=== run_train_direct $(date '+%F %T') ===" >> "$LOG"

exec "$PYTHON" -m train.train \
  -e "$EXP" -sr 32k -f0 1 -bs 1 \
  -te "$EPOCHS" -se 1 \
  -pg assets/pretrained_v2/f0G32k.pth \
  -pd assets/pretrained_v2/f0D32k.pth \
  -l 1 -c 0 -sw 1 -v 2
