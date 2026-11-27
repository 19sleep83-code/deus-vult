#!/usr/bin/env python3
"""Analyse rendered audio: duration, peak, RMS, DC offset, clipping, spectral centroid,
and for loops the seam continuity (end -> start). Optional spectrogram PNGs (needs Pillow).

    python3 tools/audio/analyze.py                 # all files under assets/audio
    python3 tools/audio/analyze.py --png out_dir   # also write spectrograms
"""
from __future__ import annotations

import argparse
import glob
import os
import sys

import numpy as np

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
import dsp  # noqa: E402

ROOT = os.path.abspath(os.path.join(HERE, "..", ".."))


def seam_score(x: np.ndarray) -> tuple[float, float]:
    """(jump percentile, spectral distance dB). The second difference across the seam is ranked among
    those in the 100 ms around it (a percentile < ~99 means nothing stands out). Spectral distance
    compares the 1 s windows before and after the seam (bands within 40 dB of the loudest)."""
    m = x.mean(axis=1)
    k = dsp.ns(0.05)
    around = np.concatenate([m[-k:], m[:k]])
    d2 = np.abs(around[2:] - 2 * around[1:-1] + around[:-2])  # curvature: a click shows up here
    seam = max(d2[k - 2], d2[k - 1])
    jump = 100.0 * np.mean(d2 < seam)
    w = dsp.SR
    a = np.abs(np.fft.rfft(m[-w:] * np.hanning(w)))
    b = np.abs(np.fft.rfft(m[:w] * np.hanning(w)))
    bands = np.logspace(np.log10(40), np.log10(16000), 24)
    f = np.fft.rfftfreq(w, 1 / dsp.SR)
    ea, eb = [], []
    for lo, hi in zip(bands[:-1], bands[1:]):
        sel = (f >= lo) & (f < hi)
        ea.append(10 * np.log10(np.mean(a[sel] ** 2) + 1e-12))
        eb.append(10 * np.log10(np.mean(b[sel] ** 2) + 1e-12))
    ea, eb = np.array(ea), np.array(eb)
    keep = np.maximum(ea, eb) > max(ea.max(), eb.max()) - 40
    return float(jump), float(np.mean(np.abs(ea - eb)[keep]))


def centroid(x: np.ndarray) -> float:
    m = x.mean(axis=1)
    s = np.abs(np.fft.rfft(m)) ** 2
    f = np.fft.rfftfreq(len(m), 1 / dsp.SR)
    return float(np.sum(f * s) / (np.sum(s) + 1e-12))


def spectrogram_png(x: np.ndarray, path: str, width: int = 1400, height: int = 360):
    from PIL import Image
    m = x.mean(axis=1)
    nfft = 2048
    hop = max(64, len(m) // width)
    frames = []
    win = np.hanning(nfft)
    for i in range(0, max(1, len(m) - nfft), hop):
        frames.append(np.abs(np.fft.rfft(m[i:i + nfft] * win)))
    S = np.array(frames).T
    f = np.fft.rfftfreq(nfft, 1 / dsp.SR)
    # log frequency axis 30 Hz .. 18 kHz
    rows = np.logspace(np.log10(30), np.log10(18000), height)
    idx = np.searchsorted(f, rows).clip(0, len(f) - 1)
    S = 20 * np.log10(S[idx] + 1e-9)
    S = np.clip((S - (S.max() - 80)) / 80, 0, 1)[::-1]
    img = (np.stack([S ** 0.8, S ** 1.6, S ** 3.5 * 0.4 + S * 0.3], axis=-1) * 255).astype(np.uint8)
    Image.fromarray(img).save(path)


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("filters", nargs="*")
    ap.add_argument("--png", default=None)
    a = ap.parse_args()
    files = sorted(glob.glob(os.path.join(ROOT, "assets", "audio", "*", "*.ogg")))
    if a.filters:
        files = [p for p in files if any(f in p for f in a.filters)]
    loops = set(["title", "prologue", "sad", "battle", "karrok", "overworld", "fire", "wind_night",
                 "castle_battle_distant"])
    print(f"{'file':34s} {'dur':>7s} {'peak':>6s} {'rms':>6s} {'dc':>8s} {'clip':>5s} {'cent':>6s}  seam(jump%, dB)")
    for p in files:
        x = dsp.read_audio(p)
        name = os.path.splitext(os.path.basename(p))[0]
        rel = os.path.relpath(p, os.path.join(ROOT, "assets", "audio"))
        pk = dsp.peak_db(x)
        rms = dsp.rms_db(x)
        dc = float(np.max(np.abs(x.mean(axis=0))))
        clip = int(np.sum(np.abs(x) >= 0.999))
        line = f"{rel:34s} {len(x) / dsp.SR:7.2f} {pk:6.1f} {rms:6.1f} {dc:8.5f} {clip:5d} {centroid(x):6.0f}"
        if name in loops:
            j, d = seam_score(x)
            line += f"  {j:5.1f}, {d:4.1f}"
        print(line)
        if a.png:
            os.makedirs(a.png, exist_ok=True)
            spectrogram_png(x, os.path.join(a.png, name + ".png"))


if __name__ == "__main__":
    main()
