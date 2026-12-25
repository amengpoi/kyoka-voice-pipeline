#!/usr/bin/env python3
"""Mix a converted vocal with the original accompaniment and export MP3 files.

Example:
    python scripts/mix_pitch12.py \
        --vocal converted_vocal.wav \
        --inst original_accompaniment.wav \
        --outdir output
"""
from __future__ import annotations

import argparse
import os
import subprocess
import tempfile

import librosa
import numpy as np
import soundfile as sf

TARGET_SR = 44100


def norm_rms(x: np.ndarray, target: float) -> np.ndarray:
    return x * (target / (np.sqrt(np.mean(x**2)) + 1e-9))


def main() -> None:
    parser = argparse.ArgumentParser(description="Mix converted vocal and accompaniment.")
    parser.add_argument("--vocal", required=True, help="converted vocal wav")
    parser.add_argument("--inst", required=True, help="original accompaniment wav")
    parser.add_argument("--outdir", default="output", help="output directory")
    parser.add_argument("--name", default="cover", help="output file stem")
    args = parser.parse_args()

    os.makedirs(args.outdir, exist_ok=True)

    v, vsr = sf.read(args.vocal, dtype="float32")
    if v.ndim > 1:
        v = v.mean(axis=1)
    if vsr != TARGET_SR:
        v = librosa.resample(v, orig_sr=vsr, target_sr=TARGET_SR)

    inst, isr = sf.read(args.inst, dtype="float32")
    if inst.ndim == 1:
        inst = np.stack([inst, inst], axis=1)
    if isr != TARGET_SR:
        inst = librosa.resample(inst.T, orig_sr=isr, target_sr=TARGET_SR).T

    n = min(len(v), len(inst))
    v, inst = v[:n], inst[:n]

    v = norm_rms(v, 0.17)
    inst = norm_rms(inst, 0.06)
    vocal_stereo = np.stack([v, v], axis=1)
    mix = vocal_stereo + inst
    mix = mix / (np.max(np.abs(mix)) + 1e-9) * 0.95

    full_mp3 = os.path.join(args.outdir, f"{args.name}_full.mp3")
    dry_mp3 = os.path.join(args.outdir, f"{args.name}_vocal_only.mp3")

    with tempfile.TemporaryDirectory(prefix="kyoka_mix_") as tmp:
        full_wav = os.path.join(tmp, "full.wav")
        dry_wav = os.path.join(tmp, "dry.wav")
        sf.write(full_wav, mix, TARGET_SR, subtype="PCM_16")
        sf.write(dry_wav, vocal_stereo, TARGET_SR, subtype="PCM_16")

        for src, dst in ((full_wav, full_mp3), (dry_wav, dry_mp3)):
            subprocess.run(
                [
                    "ffmpeg", "-y", "-v", "error", "-i", src,
                    "-codec:a", "libmp3lame", "-b:a", "320k", dst,
                ],
                check=True,
            )

    print(
        "mixed %.1fs RMS=%.4f peak=%.3f"
        % (len(mix) / TARGET_SR, float(np.sqrt(np.mean(mix**2))), float(np.max(np.abs(mix))))
    )
    print("output:", full_mp3)
    print("output:", dry_mp3)


if __name__ == "__main__":
    main()
