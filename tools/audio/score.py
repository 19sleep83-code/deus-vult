"""Tiny score/sequencer engine: tracks, note strings, reverb bus, seamless loop folding, mastering."""
from __future__ import annotations

import re

import numpy as np

from dsp import (SR, circular, compress, db, fade, hp, limiter, loop_wrap, make_ir, ns, pad_to, reverb, rms_db, rng,
                 softknee, stereo, trim_tail, lowshelf, highshelf, peak)

NOTE_PC = {"C": 0, "D": 2, "E": 4, "F": 5, "G": 7, "A": 9, "B": 11}


def nn(name: str) -> int:
    """'D4' -> 62, 'Bb1' -> 34, 'F#3' -> 54."""
    m = re.fullmatch(r"([A-G])([#b]*)(-?\d)", name.strip())
    if not m:
        raise ValueError(name)
    pc = NOTE_PC[m.group(1)] + m.group(2).count("#") - m.group(2).count("b")
    return 12 * (int(m.group(3)) + 1) + pc


def notes(names: str) -> list[int]:
    return [nn(s) for s in names.split()]


def parse_seq(seq: str):
    """'D4:2 A4:1 r:1 C5:.5!' -> [(beat, dur, midi|None, accent)]. '|' is ignored (bar line)."""
    out = []
    beat = 0.0
    for tok in seq.split():
        if tok == "|":
            continue
        accent = tok.endswith("!")
        tok = tok.rstrip("!")
        if ":" in tok:
            name, d = tok.split(":")
            d = float(d)
        else:
            name, d = tok, 1.0
        if name != "r":
            out.append((beat, d, nn(name), accent))
        beat += d
    return out, beat


class Song:
    def __init__(self, name: str, bpm: float, bars: int, beats_per_bar: int = 4, tail: float = 9.0,
                 loop: bool = True):
        self.name = name
        self.bpm = bpm
        self.spb = 60.0 / bpm
        self.bpb = beats_per_bar
        self.beats = bars * beats_per_bar
        self.loop = loop
        self.loop_n = ns(self.beats * self.spb)
        self.n = self.loop_n + ns(tail)
        self.r = rng(name)
        self.tracks: dict[str, dict] = {}

    # -- tracks -----------------------------------------------------------
    def track(self, name: str, gain: float = 1.0, send: float = 0.3, fx=None):
        self.tracks[name] = {"buf": np.zeros((self.n, 2)), "gain": gain, "send": send, "fx": fx}

    def sec(self, beat: float) -> float:
        return beat * self.spb

    def bar(self, b: float) -> float:
        """Bar index -> beat."""
        return b * self.bpb

    def place(self, track: str, beat: float, x: np.ndarray, gain: float = 1.0, jitter: float = 0.0):
        tr = self.tracks[track]
        t = self.sec(beat) + (self.r.uniform(-jitter, jitter) if jitter else 0.0)
        s = int(round(t * SR))
        if s < 0 and self.loop:
            s += self.loop_n  # early (humanised) notes at the very start belong to the end of the loop
        x = stereo(x)
        need = s + len(x)
        if need > len(tr["buf"]):
            for other in self.tracks.values():
                other["buf"] = pad_to(other["buf"], need + SR)
            self.n = need + SR
        s0 = max(0, s)
        tr["buf"][s0:s + len(x)] += x[s0 - s:] * gain

    # -- note helpers ------------------------------------------------------
    def seq(self, track: str, seq: str, start: float, fn, vel: float = 0.7, legato: float = 0.96,
            transpose: int = 0, jitter: float = 0.008, accent: float = 1.18, vel_fn=None, **kw):
        evs, length = parse_seq(seq)
        for beat, d, m, acc in evs:
            v = vel * (accent if acc else 1.0)
            if vel_fn is not None:
                v *= vel_fn(start + beat)
            v *= self.r.uniform(0.94, 1.03)
            x = fn(m + transpose, d * self.spb * legato, v, self.r, **kw)
            self.place(track, start + beat, x, jitter=jitter)
        return length

    def chord(self, track: str, beat: float, beats: float, midis, fn, vel: float = 0.6, jitter: float = 0.012,
              legato: float = 1.0, **kw):
        for m in midis:
            x = fn(m, beats * self.spb * legato, vel * self.r.uniform(0.93, 1.03), self.r, **kw)
            self.place(track, beat, x, jitter=jitter)

    def hit(self, track: str, beat: float, x: np.ndarray, gain: float = 1.0, jitter: float = 0.004):
        self.place(track, beat, x, gain=gain, jitter=jitter)

    # -- render ------------------------------------------------------------
    def render(self, ir_kw: dict, target_rms_db: float = -17.0, ceiling_db: float = -1.0,
               master_fx=None, report: bool = False, max_len: float | None = None) -> np.ndarray:
        n = self.n
        dry = np.zeros((n, 2))
        send = np.zeros((n, 2))
        levels = {}
        for name, tr in self.tracks.items():
            b = tr["buf"]
            if tr["fx"] is not None:
                b = tr["fx"](b)
            b = b * tr["gain"]
            if report:
                levels[name] = rms_db(b[: self.loop_n]) if np.any(b) else -120
            dry += b
            send += b * tr["send"]
        ir = make_ir(**ir_kw)
        wet = reverb(send, wet=1.0, dry=0.0, ir=ir)
        mix = pad_to(stereo(dry), len(wet)) + wet
        mix = hp(mix, 28, 0.6)
        mix = lowshelf(mix, 160, -2.0)       # keep the low strings from muddying the mix
        mix = peak(mix, 2800, 1.5, 0.8)      # a little presence for brass & choir
        if master_fx is not None:
            mix = master_fx(mix)
        if self.loop:
            mix = loop_wrap(mix, self.loop_n)
            g = db(target_rms_db) / (10 ** (rms_db(mix) / 20.0))
            mix = mix * g
            mix = circular(mix, lambda z: compress(z, thresh_db=target_rms_db + 5, ratio=2.0, attack_ms=25,
                                                   release_ms=300))
            mix = softknee(mix, 0.8)
            out = circular(mix, lambda z: limiter(z, ceiling_db))
        else:
            g = db(target_rms_db) / (10 ** (rms_db(trim_tail(mix, -50)) / 20.0))
            mix = mix * g
            mix = softknee(mix, 0.8)
            out = limiter(mix, ceiling_db)
            out = trim_tail(out, -62, 0.3)
            if max_len is not None and len(out) > ns(max_len):
                out = fade(out[: ns(max_len)], 0.0, min(1.5, max_len * 0.3))
        if report:
            print(self.name, {k: round(v, 1) for k, v in levels.items()})
        return out
