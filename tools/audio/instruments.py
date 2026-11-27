"""Orchestral-ish instrument models (no samples): string sections, brass, formant choir,
timpani / war drums / frame drums, harp & lute (modal plucks), wooden flute, bells, tam-tam.

Every instrument returns a stereo array (n, 2) starting at the note onset.
"""
from __future__ import annotations

import functools

import numpy as np
from scipy import signal

from dsp import (SR, TAU, adsr, bp, db, env, expdecay, hp, lp, midi_hz, modal, ns, pan, peak,
                 phase_from_freq, saw, smooth_noise, softclip, stereo, tvec, vibrato, highshelf,
                 lowshelf, onepole_lp, white, pink)


@functools.lru_cache(maxsize=4)
def _body_ir(seed: int = 3, length: float = 0.03) -> np.ndarray:
    """Short resonant 'wooden body' impulse response: many damped modes 180 Hz - 6 kHz."""
    r = np.random.default_rng(seed)
    n = ns(length)
    t = tvec(n)
    ir = np.zeros(n)
    for f in np.exp(r.uniform(np.log(180), np.log(6000), 36)):
        ir += np.sin(TAU * f * t + r.uniform(0, TAU)) * np.exp(-t / r.uniform(0.002, 0.012)) * (f / 500) ** -0.3
    ir /= np.sqrt(np.sum(ir ** 2))
    ir[0] += 1.0  # keep the direct sound
    return ir / np.sqrt(np.sum(ir ** 2))


def body(x: np.ndarray, seed: int = 3) -> np.ndarray:
    ir = _body_ir(seed)
    y = signal.oaconvolve(x, ir[:, None] if x.ndim == 2 else ir)[: len(x)]
    return y


def _voice_pans(k: int, spread: float, center: float, r) -> list[float]:
    if k == 1:
        return [center]
    base = np.linspace(-1, 1, k) * spread + center
    return list(np.clip(base + r.uniform(-0.08, 0.08, k), -1, 1))


# ---------------------------------------------------------------------------
# strings
# ---------------------------------------------------------------------------

def strings(midi: float, dur: float, vel: float, r, voices: int = 5, attack: float | None = None,
            release: float = 0.6, bright: float = 0.5, pos: float = 0.0, spread: float = 0.5,
            vib_cents: float = 9.0, style: str = "legato", swell: float = 0.0, detune: float = 7.0) -> np.ndarray:
    """Bowed string section: detuned band-limited saws with independent vibrato, bow noise,
    body EQ. style: legato | spic (spiccato) | trem (tremolo) | marc (marcato)."""
    f0 = midi_hz(midi)
    if style == "spic":
        release = 0.12
    n = ns(dur + release + 0.03)
    t = tvec(n)
    if attack is None:
        attack = {"legato": 0.28, "spic": 0.006, "trem": 0.12, "marc": 0.03}[style]
    out = np.zeros((n, 2))
    pans = _voice_pans(voices, spread, pos, r)
    for v in range(voices):
        cents = r.uniform(-detune, detune)
        vib = vibrato(n, r.uniform(4.6, 5.8), vib_cents * r.uniform(0.6, 1.2), r,
                      delay=0.25 if style == "legato" else 0.0, drift=2.5)
        scoop = 1.0 - 0.006 * np.exp(-t / 0.05) if style in ("legato", "marc") else 1.0
        f = f0 * 2 ** (cents / 1200) * vib * scoop
        x = saw(f, r.uniform(0, 1))
        if style == "trem":
            rate = r.uniform(11.0, 14.5)
            ph = r.uniform(0, 1)
            am = 0.55 + 0.45 * np.abs(np.sin(np.pi * (rate * t + ph))) ** 0.7
            x = x * am
        # per-voice onset jitter
        d = int(r.uniform(0, 0.012 if style != "spic" else 0.004) * SR)
        if d:
            x = np.concatenate([np.zeros(d), x[:-d]])
        out += pan(x, pans[v])
    out /= np.sqrt(voices)
    # amplitude envelope
    if style == "spic":
        e = np.minimum(1.0, t / attack) * np.exp(-t / (0.09 + 0.08 * min(dur, 0.4))) * (t < dur + release)
    elif style == "marc":
        e = env([(0, 0), (attack, 1.0), (attack + 0.12, 0.62), (max(dur, attack + 0.13), 0.55),
                 (dur + release, 0.0)], n, curve=2.0)
    else:
        a = min(attack, dur * 0.7)
        sus = 0.85 + swell * 0.3
        e = env([(0, 0), (a, 0.82), (max(dur, a + 0.01), sus), (dur + release, 0.0)], n, curve=2.5)
    # brightness follows dynamics
    fc = 700 + 5200 * bright * (0.35 + 0.65 * vel)
    y = lp(out, fc, 0.6)
    y = lp(y, fc * 1.6, 0.5)
    y = hp(y, 35)
    y = peak(y, 280, 2.5, 1.0)
    y = peak(y, 2600, 2.0, 1.5)
    y = peak(y, 1350, -2.0, 1.0)
    y = body(y, 3 if midi >= 55 else 4)
    # bow noise
    bn = white(n, r)
    bn = bp(bn, min(6000, f0 * 6 + 1200), 0.8) * 0.025 * (1 + 2 * (style == "spic"))
    y += stereo(bn)
    y *= e[:, None]
    return y * vel


# ---------------------------------------------------------------------------
# brass
# ---------------------------------------------------------------------------

BRASS = {
    #           darkness  slope  lp_hz  vib
    "horn": (0.30, 0.55, 2800, 4.0),
    "trombone": (0.16, 0.45, 5200, 2.0),
    "trumpet": (0.10, 0.40, 7500, 5.0),
    "tuba": (0.40, 0.60, 1400, 2.0),
}


def brass(midi: float, dur: float, vel: float, r, kind: str = "horn", voices: int = 2, pos: float = 0.0,
          spread: float = 0.3, release: float = 0.22, attack: float | None = None, swell: float = 0.0,
          accent: float = 0.0) -> np.ndarray:
    """Additive brass: harmonic brightness rises with loudness (env^k law), pitch scoop, breath."""
    dark, slope, lpf, vibc = BRASS[kind]
    f0 = midi_hz(midi)
    n = ns(dur + release + 0.05)
    t = tvec(n)
    if attack is None:
        attack = 0.035 + 0.09 * (1.0 - vel)
    a = min(attack, dur * 0.8)
    pts = [(0, 0), (a, 1.0 + 0.35 * accent), (a + 0.12, 0.82 + 0.1 * (1 - accent)),
           (max(dur, a + 0.13), 0.82 + 0.25 * swell), (dur + release, 0)]
    e = env(pts, n, curve=2.0)
    b = np.clip(e * vel, 0, 1.4)
    K = int(max(1, min(28, 7500 / f0)))
    out = np.zeros((n, 2))
    pans = _voice_pans(voices, spread, pos, r)
    for v in range(voices):
        cents = r.uniform(-6, 6)
        vib = vibrato(n, r.uniform(4.5, 5.5), vibc, r, delay=0.4, drift=2.0)
        scoop = 2 ** (-(35 + 30 * accent) * np.exp(-t / 0.035) / 1200)
        f = f0 * 2 ** (cents / 1200) * vib * scoop
        ph = TAU * phase_from_freq(f, r.uniform(0, 1))
        x = np.zeros(n)
        for k in range(1, K + 1):
            amp = k ** -slope * np.exp(-(k - 1) * dark / (0.12 + b))
            x += amp * np.sin(k * ph)
        onset = int(r.uniform(0, 0.015) * SR)
        if onset:
            x = np.concatenate([np.zeros(onset), x[:-onset]])
        out += pan(x, pans[v])
    out /= np.sqrt(voices)
    out = lp(out, lpf, 0.7)
    out = hp(out, 30)
    # breath / lip noise at the attack
    nz = bp(white(n, r), min(f0 * 4, 5000), 1.2) * np.exp(-t / 0.04) * 0.08 * (0.5 + accent)
    out += stereo(nz)
    out *= e[:, None]
    return out * vel * 0.5


# ---------------------------------------------------------------------------
# choir (formant synthesis)
# ---------------------------------------------------------------------------

VOWELS = {
    # freq list, amp dB list, bandwidth list   (Csound formant table)
    ("bass", "a"): ([600, 1040, 2250, 2450, 2750], [0, -7, -9, -9, -20], [60, 70, 110, 120, 130]),
    ("bass", "o"): ([400, 750, 2400, 2600, 2900], [0, -11, -21, -20, -40], [40, 80, 100, 120, 120]),
    ("bass", "u"): ([350, 600, 2400, 2675, 2950], [0, -20, -32, -28, -36], [40, 80, 100, 120, 120]),
    ("tenor", "a"): ([650, 1080, 2650, 2900, 3250], [0, -6, -7, -8, -22], [80, 90, 120, 130, 140]),
    ("tenor", "o"): ([400, 800, 2600, 2800, 3000], [0, -10, -12, -12, -26], [40, 80, 100, 120, 120]),
    ("tenor", "u"): ([350, 600, 2700, 2900, 3300], [0, -20, -17, -14, -26], [40, 60, 100, 120, 120]),
    ("alto", "a"): ([800, 1150, 2800, 3500, 4950], [0, -4, -20, -36, -60], [80, 90, 120, 130, 140]),
    ("alto", "o"): ([450, 800, 2830, 3500, 4950], [0, -9, -16, -28, -55], [70, 80, 100, 130, 135]),
    ("alto", "u"): ([325, 700, 2530, 3500, 4950], [0, -12, -30, -40, -64], [50, 60, 170, 180, 200]),
    ("soprano", "a"): ([800, 1150, 2900, 3900, 4950], [0, -6, -32, -20, -50], [80, 90, 120, 130, 140]),
    ("soprano", "o"): ([450, 800, 2830, 3800, 4950], [0, -11, -22, -22, -50], [70, 80, 100, 130, 135]),
    ("soprano", "u"): ([325, 700, 2700, 3800, 4950], [0, -16, -35, -40, -60], [50, 60, 170, 180, 200]),
}


def formant_filter(x: np.ndarray, voice: str, vowel: str, bw_scale: float = 1.4, shift: float = 1.0) -> np.ndarray:
    fs, amps, bws = VOWELS[(voice, vowel)]
    y = np.zeros_like(x)
    for f, a, b in zip(fs, amps, bws):
        f = f * shift
        q = f / (b * bw_scale)
        y += bp(bp(x, f, q), f, q * 0.7) * db(a) * 1.6
    return y


def choir(midi: float, dur: float, vel: float, r, vowel: str = "a", voices: int = 6, attack: float = 0.45,
          release: float = 0.9, pos: float = 0.0, spread: float = 0.7, section: str | None = None,
          vib_cents: float = 16.0, breath: float = 0.05) -> np.ndarray:
    """Choir 'aah/ooh' pad: detuned glottal sources (vibrato + jitter) through formant filter banks."""
    f0 = midi_hz(midi)
    if section is None:
        section = "bass" if midi < 50 else "tenor" if midi < 60 else "alto" if midi < 67 else "soprano"
    n = ns(dur + release + 0.05)
    t = tvec(n)
    src = np.zeros((n, 2))
    pans = _voice_pans(voices, spread, pos, r)
    for v in range(voices):
        cents = r.uniform(-10, 10)
        vib = vibrato(n, r.uniform(4.8, 6.0), vib_cents * r.uniform(0.6, 1.2), r, delay=0.3, drift=5.0)
        jit = 1 + 0.003 * smooth_noise(n, r, 30)
        f = f0 * 2 ** (cents / 1200) * vib * jit
        x = saw(f, r.uniform(0, 1))
        x = onepole_lp(x, 900 + f0 * 2)  # glottal spectral tilt
        d = int(r.uniform(0, 0.05) * SR)
        if d:
            x = np.concatenate([np.zeros(d), x[:-d]])
        am = 1 + 0.08 * smooth_noise(n, r, 3)
        src += pan(x * am, pans[v])
    src /= np.sqrt(voices)
    src += np.stack([white(n, r), white(n, r)], axis=1) * breath
    shift = r.uniform(0.98, 1.03)
    y = np.stack([formant_filter(src[:, c], section, vowel, shift=shift) for c in range(2)], axis=1)
    y = hp(y, 60)
    a = min(attack, dur * 0.8)
    e = env([(0, 0), (a, 1.0), (max(dur, a + 0.01), 0.9), (dur + release, 0)], n, curve=2.5)
    return y * e[:, None] * vel * 1.4


# ---------------------------------------------------------------------------
# percussion
# ---------------------------------------------------------------------------

def timpani(midi: float, vel: float, r, length: float = 4.0, pos: float = 0.0) -> np.ndarray:
    f0 = midi_hz(midi)
    n = ns(length)
    t = tvec(n)
    glide = 1 + 0.02 * vel * np.exp(-t / 0.05)
    k = 0.55 + 0.45 * vel
    ratios = [1.0, 1.50, 1.98, 2.44, 2.89, 3.36]
    amps = [1.0, 0.55, 0.32, 0.2, 0.11, 0.06]
    t60 = [3.2 * k, 2.3 * k, 1.6 * k, 1.1 * k, 0.8 * k, 0.55 * k]
    x = modal(n, [f0 * q for q in ratios], amps, t60, r, glide=glide)
    x += 0.9 * np.sin(TAU * phase_from_freq(f0 * 0.62 * glide)) * expdecay(n, 0.35)
    mallet = lp(white(n, r), 900 + 2500 * vel) * np.exp(-t / 0.006) * 0.6
    x += mallet
    x = lp(x, 3500 + 2500 * vel)
    x = softclip(x * 0.8, 1.2)
    return pan(x, pos) * vel * 0.5


def timp_roll(midi: float, dur: float, v0: float, v1: float, r, rate: float = 16.0) -> np.ndarray:
    n = ns(dur + 3.5)
    out = np.zeros((n, 2))
    k = int(dur * rate)
    for i in range(k):
        u = i / max(1, k - 1)
        v = (v0 + (v1 - v0) * u ** 1.6) * r.uniform(0.85, 1.0)
        s = int((i / rate + r.uniform(-0.006, 0.006)) * SR)
        h = timpani(midi, v * 0.6, r, length=1.2 if i < k - 1 else 3.5, pos=0.05 * (-1) ** i)
        e = min(n, max(0, s) + len(h))
        out[max(0, s):e] += h[: e - max(0, s)]
    return out


def big_drum(vel: float, r, f0: float = 52.0, decay: float = 1.1, pos: float = 0.0, slap: float = 0.6) -> np.ndarray:
    """Large war drum / taiko: pitch-dropping membrane + inharmonic overtones + skin slap."""
    n = ns(decay * 1.6 + 0.2)
    t = tvec(n)
    pe = 1 + 1.3 * np.exp(-t / 0.022) + 0.15 * np.exp(-t / 0.2)
    body = np.sin(TAU * phase_from_freq(f0 * pe)) * expdecay(n, decay)
    over = modal(n, [f0 * q for q in (1.59, 2.14, 2.30, 2.65, 3.16)], [0.35, 0.25, 0.2, 0.15, 0.1],
                 [0.35, 0.3, 0.25, 0.2, 0.15], r, glide=pe)
    nz = white(n, r)
    skin = bp(nz, 380, 0.9) * np.exp(-t / 0.025) * 1.2 * slap
    stick = bp(nz, 1700, 1.0) * np.exp(-t / 0.007) * 0.5 * slap
    x = body + over + skin + stick
    x = softclip(x * 1.4, 1.5)
    x = lp(x, 5000)
    return pan(x, pos) * vel * 0.7


def frame_drum(vel: float, r, f0: float = 95.0, pos: float = 0.0, muted: bool = False) -> np.ndarray:
    """Medieval frame drum / tabor (bodhran-like)."""
    d = 0.25 if muted else 0.55
    n = ns(d * 1.5 + 0.1)
    t = tvec(n)
    pe = 1 + 0.5 * np.exp(-t / 0.015)
    x = np.sin(TAU * phase_from_freq(f0 * pe)) * expdecay(n, d)
    x += modal(n, [f0 * q for q in (1.6, 2.2, 2.75, 3.4)], [0.3, 0.25, 0.15, 0.1], [0.2, 0.15, 0.12, 0.1], r)
    nz = white(n, r)
    x += bp(nz, 900, 0.8) * np.exp(-t / 0.012) * 0.9
    x += bp(nz, 3500, 1.0) * np.exp(-t / 0.004) * 0.3
    x = softclip(x, 1.2)
    return pan(x, pos) * vel * 0.45


def tabor_snare(vel: float, r, pos: float = 0.0) -> np.ndarray:
    """Rope-tensioned field drum with gut snare buzz."""
    n = ns(0.5)
    t = tvec(n)
    x = np.sin(TAU * phase_from_freq(190 * (1 + 0.4 * np.exp(-t / 0.01)))) * expdecay(n, 0.18)
    nz = white(n, r)
    buzz = bp(nz, 4200, 0.7) * np.exp(-t / 0.08) * 0.6 + bp(nz, 2000, 0.9) * np.exp(-t / 0.03) * 0.5
    x = x * 0.6 + buzz
    x = lp(x, 9000)
    return pan(x, pos) * vel * 0.35


def tamtam(vel: float, r, length: float = 7.0, f0: float = 70.0, pos: float = 0.0) -> np.ndarray:
    """Gong/tam-tam: dense inharmonic partials with delayed high-frequency bloom."""
    n = ns(length)
    t = tvec(n)
    x = np.zeros(n)
    freqs = np.exp(r.uniform(np.log(f0), np.log(4500), 70))
    for f in freqs:
        bloom = np.clip(f / 4500, 0, 1)
        tau_on = 0.02 + 0.7 * bloom
        e = (1 - np.exp(-t / tau_on)) * np.exp(-t / (length * (0.35 - 0.2 * bloom)))
        x += np.sin(TAU * (f * t + r.uniform())) * e * (f / f0) ** -0.35
    x += bp(white(n, r), 2500, 0.5) * (1 - np.exp(-t / 0.4)) * np.exp(-t / 1.2) * 0.4
    x += np.sin(TAU * f0 * t) * expdecay(n, length * 0.6) * 1.5
    x /= np.max(np.abs(x)) + 1e-9
    return np.stack([x, np.roll(x, 211)], axis=1) * vel * 0.5


def swell(dur: float, vel: float, r, kind: str = "cymbal") -> np.ndarray:
    """Rising noise swell (suspended cymbal roll / wind) that peaks at dur."""
    n = ns(dur + 1.5)
    t = tvec(n)
    nz = np.stack([white(n, r), white(n, r)], axis=1)
    if kind == "cymbal":
        nz = hp(nz, 2500)
        nz = peak(nz, 6000, 4, 0.8)
    else:
        nz = bp(nz, 700, 0.6)
    e = np.where(t < dur, (t / dur) ** 2.5, np.exp(-(t - dur) / 0.35))
    return nz * e[:, None] * vel * 0.15


def impact(vel: float, r, f0: float = 42.0) -> np.ndarray:
    """Cinematic low boom (felt more than heard)."""
    n = ns(3.0)
    t = tvec(n)
    x = np.sin(TAU * phase_from_freq(f0 * (1 + 0.8 * np.exp(-t / 0.05)))) * expdecay(n, 2.2)
    x += lp(white(n, r), 300) * np.exp(-t / 0.08) * 0.6
    x = softclip(x * 1.3, 1.3)
    return stereo(x) * vel * 0.6


# ---------------------------------------------------------------------------
# plucked & blown
# ---------------------------------------------------------------------------

def pluck(midi: float, vel: float, r, kind: str = "harp", pos: float | None = None, length: float | None = None) -> np.ndarray:
    """Modal plucked string: partial amplitudes from pluck position, frequency-dependent decay,
    slight inharmonicity. kind = harp | lute (double course, body resonances)."""
    f0 = midi_hz(midi)
    if kind == "harp":
        T0 = float(np.clip(5.0 * (196.0 / f0) ** 0.55, 1.3, 7.0))
        p = 0.27
        tilt = 1.25
        Kmax = 9000
    else:
        T0 = float(np.clip(2.4 * (196.0 / f0) ** 0.5, 0.8, 3.2))
        p = 0.13
        tilt = 0.95
        Kmax = 7000
    if length is None:
        length = T0 * 1.1 + 0.1
    n = ns(length)
    t = tvec(n)
    K = int(max(1, min(40, Kmax / f0)))
    B = 0.00012 if kind == "harp" else 0.00025
    courses = [0.0] if kind == "harp" else [-1.8, 1.8]
    x = np.zeros(n)
    for c in courses:
        fr, am, dec = [], [], []
        for k in range(1, K + 1):
            fk = f0 * k * np.sqrt(1 + B * k * k) * 2 ** (c / 1200)
            a = abs(np.sin(np.pi * k * p)) / k ** tilt
            a *= np.exp(-(k - 1) * (0.18 * (1.0 - vel) + 0.03))
            fr.append(fk); am.append(a)
            dec.append(T0 / (1 + 0.22 * (k - 1) ** 1.15))
        x += modal(n, fr, am, dec, r)
    x /= len(courses)
    nz = white(n, r)
    x += lp(nz, 3500) * np.exp(-t / 0.003) * 0.12 * vel
    # soft attack (finger), avoids click
    x *= np.minimum(1.0, t / 0.0015)
    if kind == "lute":
        x = peak(x, 120, 4.0, 1.2)
        x = peak(x, 260, 3.0, 1.4)
        x = peak(x, 540, 2.0, 1.5)
        x = hp(x, 70)
        x = lp(x, 6500)
    else:
        x = hp(x, 50)
    if pos is None:
        pos = float(np.clip((midi - 62) / 30.0, -0.6, 0.6))
    return pan(x, pos) * vel * 0.6


def flute(midi: float, dur: float, vel: float, r, pos: float = 0.0, release: float = 0.12) -> np.ndarray:
    """Wooden flute / recorder: near-sinusoidal partials + breath noise + chiff."""
    f0 = midi_hz(midi)
    n = ns(dur + release + 0.05)
    t = tvec(n)
    vib = vibrato(n, 5.0, 14.0, r, delay=0.35, drift=3.0)
    f = f0 * vib
    ph = TAU * phase_from_freq(f, r.uniform())
    x = np.zeros(n)
    for k, a in enumerate([1.0, 0.32, 0.14, 0.07, 0.035, 0.02], start=1):
        x += a * np.sin(k * ph + 0.3 * k)
    nz = white(n, r)
    breath = bp(nz, min(f0 * 2, 6000), 3.0) * 0.12 + hp(nz, 3000) * 0.02
    chiff = bp(nz, min(f0 * 3, 7000), 2.0) * np.exp(-t / 0.03) * 0.5
    a = 0.05
    e = env([(0, 0), (a, 1.0), (a + 0.1, 0.85), (max(dur, a + 0.11), 0.8), (dur + release, 0)], n, curve=2.0)
    x = (x * (0.85 + 0.15 * smooth_noise(n, r, 4)) + breath) * e + chiff * min(1, vel)
    x = lp(x, 7000)
    return pan(x, pos) * vel * 0.45


BELL_RATIOS = {
    "chime": ([1.0, 2.0, 2.76, 4.07, 5.4, 6.8], [1.0, 0.35, 0.6, 0.25, 0.25, 0.1], [3.0, 2.0, 1.4, 0.9, 0.6, 0.4]),
    "church": ([0.5, 1.0, 1.183, 1.506, 2.0, 2.514, 2.662, 3.011, 4.166], [0.7, 1.0, 0.8, 0.5, 0.9, 0.3, 0.3, 0.25, 0.15],
               [7.0, 4.5, 3.5, 2.5, 3.0, 1.6, 1.4, 1.1, 0.8]),
    "glock": ([1.0, 2.76, 5.4, 8.93], [1.0, 0.3, 0.12, 0.05], [2.2, 0.8, 0.4, 0.2]),
}


def bell(midi: float, vel: float, r, kind: str = "chime", pos: float = 0.0, length: float | None = None) -> np.ndarray:
    f0 = midi_hz(midi)
    ratios, amps, decs = BELL_RATIOS[kind]
    if length is None:
        length = max(decs) * 1.1
    n = ns(length)
    t = tvec(n)
    fr = [f0 * q * (1 + r.uniform(-0.002, 0.002)) for q in ratios]
    x = modal(n, fr, amps, decs, r)
    # slight beating doublets for realism
    x += 0.4 * modal(n, [f * 1.0015 for f in fr], amps, decs, r)
    x += lp(white(n, r), 6000) * np.exp(-t / 0.002) * 0.15
    x *= np.minimum(1.0, t / 0.001)
    return pan(x, pos) * vel * 0.3
