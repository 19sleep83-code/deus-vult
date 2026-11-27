#!/usr/bin/env python3
"""Render every Deus vult sound to assets/audio/{sfx,music,ambient}/<id>.ogg.

Usage:
    python3 tools/audio/render_all.py            # everything (parallel)
    python3 tools/audio/render_all.py battle hit # only ids containing one of the given substrings
    python3 tools/audio/render_all.py --list     # list ids
    python3 tools/audio/render_all.py --jobs 1   # single process

Deterministic: every sound uses a seed derived from its id, and the Vorbis encode is bit-exact.
Requires python3, numpy, scipy and ffmpeg (libvorbis).
"""
from __future__ import annotations

import argparse
import os
import sys
import time
from concurrent.futures import ProcessPoolExecutor

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
ROOT = os.path.abspath(os.path.join(HERE, "..", ".."))
OUT = os.path.join(ROOT, "assets", "audio")


def jobs():
    import music
    import ambient
    import sfx
    out = []
    for k in music.MUSIC:
        out.append(("music", k))
    for k in music.JINGLES:
        out.append(("music", k))
    for k in ambient.AMBIENT:
        out.append(("ambient", k))
    for k in sfx.all_ids():
        out.append(("sfx", k))
    return out


def render_one(job):
    cat, key = job
    import numpy as np
    import dsp
    import music
    t0 = time.time()
    if cat == "music":
        fn = music.MUSIC.get(key) or music.JINGLES[key]
        x = fn()
    elif cat == "ambient":
        import ambient
        x = ambient.AMBIENT[key]()
    else:
        import sfx
        x = sfx.render(key)
    x = np.asarray(x, dtype=np.float64)
    assert np.all(np.isfinite(x)), key
    path = os.path.join(OUT, cat, key + ".ogg")
    dsp.write_ogg(path, x, quality=5)
    seam = ""
    if cat == "ambient" or (cat == "music" and key in music.MUSIC):
        import analyze
        j, d = analyze.seam_score(x)
        seam = f"  seam {j:5.1f}% {d:4.1f} dB"
    return cat, key, len(x) / dsp.SR, dsp.peak_db(x), dsp.rms_db(x), time.time() - t0, seam


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("filters", nargs="*")
    ap.add_argument("--jobs", type=int, default=os.cpu_count() or 2)
    ap.add_argument("--list", action="store_true")
    a = ap.parse_args()
    js = jobs()
    if a.filters:
        js = [j for j in js if any(f == j[1] or f in j[1] or f == j[0] for f in a.filters)]
    if a.list:
        for c, k in js:
            print(f"{c}/{k}")
        return
    # longest jobs first for better packing
    order = {"music": 0, "ambient": 1, "sfx": 2}
    js.sort(key=lambda j: order[j[0]])
    t0 = time.time()
    if a.jobs <= 1:
        results = [render_one(j) for j in js]
    else:
        with ProcessPoolExecutor(max_workers=a.jobs) as ex:
            results = list(ex.map(render_one, js))
    for cat, key, dur, pk, rms, dt, seam in sorted(results):
        print(f"{cat:8s} {key:24s} {dur:7.2f}s  peak {pk:6.1f} dB  rms {rms:6.1f} dB  ({dt:.1f}s){seam}")
    print(f"{len(results)} files in {time.time() - t0:.1f}s -> {OUT}")


if __name__ == "__main__":
    main()
