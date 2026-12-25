#!/usr/bin/env bash
# Example RVC inference script for a separated vocal track:
# +12 semitones, index-rate 0, protect 0.4.
#
# Required environment:
#   RVC_ROOT   path to an installed Retrieval-based-Voice-Conversion-WebUI checkout
#   PYTHON     Python executable from the RVC virtual environment
#   SRC        separated vocal wav to convert
#   OUT_VOCAL  output vocal wav
# Optional:
#   MODEL      model path (default: assets/weights/kyoka8_e20_s51275.pth)
#   PITCH      pitch shift in semitones (default: 12)
#   SEG        chunk length in seconds (default: 25; 1 second overlap)
#   WORK       temporary chunk directory
set -euo pipefail

: "${RVC_ROOT:?Set RVC_ROOT to your Retrieval-based-Voice-Conversion-WebUI checkout}"
: "${PYTHON:=python}"
: "${SRC:?Set SRC to the separated vocal wav file}"
: "${OUT_VOCAL:?Set OUT_VOCAL to the output vocal wav file}"
MODEL="${MODEL:-assets/weights/kyoka8_e20_s51275.pth}"
PITCH="${PITCH:-12}"
SEG="${SEG:-25}"
STEP="${STEP:-24}"
WORK="${WORK:-$(mktemp -d)}"

if [ ! -f "$SRC" ]; then
  echo "SRC not found: $SRC" >&2
  exit 1
fi
if [ ! -d "$WORK" ]; then
  mkdir -p "$WORK"
fi
mkdir -p "$(dirname "$OUT_VOCAL")"

# Keep all path handling in the caller's working directory until we cd to RVC_ROOT.
SRC="$(cd "$(dirname "$SRC")" && pwd)/$(basename "$SRC")"
OUT_VOCAL="$(cd "$(dirname "$OUT_VOCAL")" && pwd)/$(basename "$OUT_VOCAL")"
WORK="$(cd "$WORK" && pwd)"

DUR="$(ffprobe -v error -show_entries format=duration -of csv=p=0 "$SRC")"
TOTAL="$(printf '%s\n' "$DUR" | awk '{print int($1)}')"
echo "src=${DUR}s pitch=+${PITCH} model=${MODEL}"

rm -f "$WORK"/in_*.wav "$WORK"/out_*.wav
i=0
t=0
while [ "$t" -lt "$TOTAL" ]; do
  ffmpeg -y -v error -ss "$t" -t "$SEG" -i "$SRC" -ar 32000 -ac 1 -c:a pcm_s16le \
    "$WORK/in_$(printf '%02d' "$i").wav"
  i=$((i + 1))
  t=$((t + STEP))
done
echo "chunks=$i"

cd "$RVC_ROOT"
if [ ! -f "$MODEL" ]; then
  echo "Model not found: $MODEL (place your own trained model under assets/weights/)" >&2
  exit 1
fi

for f in "$WORK"/in_*.wav; do
  b="$(basename "$f" .wav)"
  "$PYTHON" -m infer.cli --model "$MODEL" --input "$f" --output "$WORK/out_${b#in_}.wav" \
    --pitch "$PITCH" --index-rate 0 --protect 0.4 --format wav >/dev/null 2>&1
  echo -n "${b#in_} "
done
echo
echo "DETAIL_DONE"

WORK="$WORK" OUT_VOCAL="$OUT_VOCAL" STEP="$STEP" "$PYTHON" - <<'PY'
import glob
import os
import numpy as np
import soundfile as sf

work = os.environ["WORK"]
out_vocal = os.environ["OUT_VOCAL"]
files = sorted(glob.glob(os.path.join(work, "out_*.wav")))
if not files:
    raise SystemExit("No output chunks were produced")

sr = sf.info(files[0]).samplerate
step = int(os.environ.get("STEP", "24")) * sr
pieces = []
for f in files:
    audio, _ = sf.read(f, dtype="float32")
    if audio.ndim > 1:
        audio = audio.mean(axis=1)
    pieces.append(audio[:step])

audio = np.concatenate(pieces)
sf.write(out_vocal, audio, sr)
print("vocal output %.1fs sr=%d" % (len(audio) / sr, sr))
PY

echo "VOCAL_DONE"
