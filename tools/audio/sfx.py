"""Sound effects for Deus vult. Every effect is a function (r, k) -> mono or stereo array, where
r is a seeded Generator and k the variation index (1-based). render(id) finishes and normalises it.
"""
from __future__ import annotations

import numpy as np

import instruments as I
from dsp import (SR, TAU, bp, db, decorrelate, env, expdecay, fade, fm, haas, hp, limiter, loud_rms_db, lp,
                 make_ir, midi_hz, modal, ns, pan, peak, phase_from_freq, pink, brown, reverb, rng, saw, sine,
                 smooth_noise, softclip, stereo, svf_tv, trim_tail, tvec, white, width, karplus, highshelf,
                 lowshelf, onepole_lp, colored, mix_into, spectral_shape, dcblock)

# ---------------------------------------------------------------------------
# building blocks
# ---------------------------------------------------------------------------


def place(buf, x, t):
    mix_into(buf, x, ns(t) if t > 0 else 0)


def burst(n, r, lo, hi, decay, attack=0.0005, shape=1.0):
    """Band-limited noise burst with exponential decay."""
    t = tvec(n)
    x = white(n, r)
    if hi:
        x = lp(x, hi, 0.7)
    if lo:
        x = hp(x, lo, 0.7)
    e = np.minimum(1, t / attack) * np.exp(-t / decay) ** shape
    return x * e


def thump(r, f1=110.0, f2=45.0, dur=0.25, sweep=0.04, click=0.3):
    n = ns(dur * 2 + 0.05)
    t = tvec(n)
    f = f2 + (f1 - f2) * np.exp(-t / sweep)
    x = np.sin(TAU * phase_from_freq(f)) * expdecay(n, dur)
    x += lp(white(n, r), 2500) * np.exp(-t / 0.004) * click
    return x * np.minimum(1, t / 0.0008)


def metal(r, freqs, amps, decays, length=None, jitter=0.01):
    if length is None:
        length = max(decays) * 1.05
    n = ns(length)
    fr = [f * (1 + r.uniform(-jitter, jitter)) for f in freqs]
    x = modal(n, fr, amps, decays, r)
    t = tvec(n)
    return x * np.minimum(1, t / 0.0004)


def metal_clank(r, base=900.0, length=0.5, bright=1.0):
    ratios = [1.0, 1.47, 2.09, 2.56, 3.35, 4.1, 5.2, 6.7]
    amps = [1.0, 0.8, 0.65, 0.5, 0.4, 0.3, 0.22 * bright, 0.15 * bright]
    decs = [length * d for d in (1.0, 0.8, 0.7, 0.55, 0.45, 0.35, 0.25, 0.2)]
    x = metal(r, [base * q for q in ratios], amps, decs, jitter=0.03)
    x += burst(len(x), r, 2000, 12000, 0.006) * 0.8
    return x


def wood_knock(r, f0=220.0, decay=0.12, n_modes=5, bright=0.5):
    ratios = [1.0, 1.58, 2.24, 2.92, 3.71, 4.6][:n_modes]
    amps = [1.0, 0.7, 0.5, 0.35, 0.25, 0.15][:n_modes]
    decs = [decay * d for d in (1.0, 0.7, 0.5, 0.35, 0.25, 0.2)[:n_modes]]
    x = metal(r, [f0 * q for q in ratios], amps, decs, length=decay * 3, jitter=0.04)
    x += burst(len(x), r, 300, 3000 + 6000 * bright, 0.004) * 0.9
    return x


def chain_jingle(r, dur=0.25, density=60.0, amp=0.3, lo=3500, hi=8500):
    """Mail / buckles: many tiny metallic ticks."""
    n = ns(dur + 0.2)
    out = np.zeros(n)
    k = max(1, int(dur * density))
    times = np.sort(r.exponential(dur / 3.0, k).clip(0, dur))
    for tt in times:
        f = np.exp(r.uniform(np.log(lo), np.log(hi)))
        m = ns(0.04)
        tick = np.sin(TAU * f * tvec(m) + r.uniform(0, TAU)) * np.exp(-tvec(m) / r.uniform(0.004, 0.012))
        mix_into(out, tick * r.uniform(0.3, 1.0) * np.exp(-tt / dur * 1.5), ns(tt))
    return out * amp


def whoosh(r, dur=0.3, f_lo=500.0, f_hi=2500.0, peak_at=0.45, q=1.2, body=0.4, n_extra=0.15):
    """Air whoosh: noise through a swept band-pass with a bell-shaped envelope."""
    n = ns(dur + n_extra)
    t = tvec(n)
    u = np.clip(t / dur, 0, 1)
    shape = np.where(u < peak_at, (u / peak_at) ** 2, np.exp(-((u - peak_at) / (1 - peak_at)) * 3.5))
    shape *= (t <= dur + n_extra)
    fc = f_lo + (f_hi - f_lo) * np.sin(np.pi * np.clip(u / (peak_at * 2), 0, 1)) ** 1.5
    nz = pink(n, r) * 0.5 + white(n, r) * 0.5
    x = svf_tv(nz, fc, q, "bp")
    x += lp(brown(n, r), 400) * body * 0.6
    return x * shape


def creak(r, dur=0.8, rate=(30, 90), res=(380, 820, 1650), q=12.0, amp_jitter=0.6):
    """Wood creak by stick-slip impulse train through resonances."""
    n = ns(dur + 0.1)
    t = tvec(n)
    rc = np.interp(t, np.linspace(0, dur, len(rate)), rate) * (1 + 0.25 * smooth_noise(n, r, 8))
    ph = np.cumsum(np.maximum(rc, 1.0)) / SR
    imp = np.zeros(n)
    idx = np.nonzero(np.diff(np.floor(ph)) > 0)[0]
    imp[idx] = 1 + amp_jitter * r.uniform(-1, 1, len(idx))
    y = np.zeros(n)
    for i, f in enumerate(res):
        y += bp(imp, f * (1 + 0.05 * r.uniform(-1, 1)), q) / (1 + 0.5 * i)
    y += hp(imp, 2000) * 0.1
    e = env([(0, 0), (0.05, 1), (dur * 0.8, 0.8), (dur, 0)], n)
    return y * e


def voice(r, dur, f0_pts, vowels=(("bass", "a"),), morph_pts=None, shift=1.0, rough=0.5, breath=0.15,
          drive=2.0, sub=0.4, flutter=0.3, amp_pts=None):
    """Non-verbal creature voice: rough glottal source (jitter, subharmonics) through formants."""
    n = ns(dur)
    t = tvec(n)
    f0 = np.interp(t, [p[0] for p in f0_pts], [p[1] for p in f0_pts])
    f0 = f0 * (1 + 0.03 * rough * smooth_noise(n, r, 35))
    src = saw(f0)
    src = onepole_lp(src, 1200)
    subph = TAU * phase_from_freq(f0 * 0.5)
    src *= 1 + sub * np.sin(subph)
    src *= 1 + flutter * smooth_noise(n, r, 45)
    src += white(n, r) * breath
    outs = [I.formant_filter(src, v, w, bw_scale=1.8, shift=shift) for v, w in vowels]
    if len(outs) == 1:
        y = outs[0]
    else:
        m = np.interp(t, [p[0] for p in morph_pts], [p[1] for p in morph_pts])
        y = outs[0] * (1 - m) + outs[1] * m
    if amp_pts is None:
        amp_pts = [(0, 0), (0.04, 1), (dur * 0.7, 0.8), (dur, 0)]
    y *= env(amp_pts, n, curve=1.5)
    y = softclip(y * drive / (np.max(np.abs(y)) + 1e-9), 1.0)
    return y


def room(x, wet=0.15, rt=0.7, seed=3, hf=0.35):
    return reverb(x, wet=wet, dry=1.0, rt60=rt, rt60_hf=rt * hf, predelay=0.008, er_ms=25, seed=seed,
                  er_gain=0.7)


def hall(x, wet=0.25, rt=1.8, seed=5):
    return reverb(x, wet=wet, dry=1.0, rt60=rt, rt60_hf=rt * 0.45, predelay=0.02, er_ms=45, seed=seed)


def spread(x, seed=0, amount=0.35):
    if x.ndim == 2:
        return x
    return decorrelate(x, seed, amount)


def debris(r, dur=0.8, count=40, lo=800, hi=5000, decay=0.03, amp=0.4, kind="stone"):
    n = ns(dur + 0.3)
    out = np.zeros(n)
    times = np.sort(r.exponential(dur / 4, count).clip(0, dur))
    for tt in times:
        m = ns(0.1)
        if kind == "stone":
            g = burst(m, r, lo, hi, decay * r.uniform(0.3, 1.0))
        else:
            f = np.exp(r.uniform(np.log(lo), np.log(hi)))
            g = metal(r, [f, f * 1.73, f * 2.6], [1, 0.5, 0.3], [decay, decay * 0.7, decay * 0.5], length=0.1)
        mix_into(out, g * r.uniform(0.2, 1.0) * np.exp(-tt / dur * 2), ns(tt))
    return out * amp


def crackle(r, dur, density=25.0, amp=0.3, lo=1500, hi=9000):
    """Fire crackle: sparse sharp clicks of random sizes."""
    n = ns(dur)
    out = np.zeros(n)
    k = int(dur * density)
    times = r.uniform(0, dur, k)
    for tt in times:
        m = ns(0.03)
        size = r.pareto(2.5) + 0.3
        g = burst(m, r, lo / max(1, size * 0.5), hi, 0.0015 * min(4, size))
        mix_into(out, g * min(3, size) * r.uniform(0.3, 1.0), ns(tt))
    return out * amp


# ---------------------------------------------------------------------------
# combat
# ---------------------------------------------------------------------------

def _swing(r, k, level):
    dur = [0.24, 0.27, 0.36][level] * r.uniform(0.94, 1.06)
    f_hi = [2200, 2700, 2000][level] * r.uniform(0.9, 1.1)
    f_lo = [450, 550, 320][level]
    x = whoosh(r, dur, f_lo, f_hi, peak_at=r.uniform(0.4, 0.55), q=1.1, body=[0.3, 0.4, 0.8][level])
    # blade sing: faint thin tone with doppler-like pitch rise/fall
    n = len(x)
    t = tvec(n)
    u = np.clip(t / dur, 0, 1)
    fs = 2900 * r.uniform(0.9, 1.1) * (1 + 0.08 * np.sin(np.pi * u))
    sing = np.sin(TAU * phase_from_freq(fs)) * np.sin(np.pi * u) ** 3 * 0.05
    x = x + sing
    if level == 2:
        x = pad1(x, ns(dur * 1.1 + 0.2))
        n = len(x)
        t = tvec(n)
        mix_into(x, whoosh(r, dur * 1.1, 180, 700, 0.5, 0.9, body=1.0) * 0.8, 0)
        mix_into(x, chain_jingle(r, 0.2, 40, 0.15), 0)
    # pan sweep right -> left
    p = np.interp(t, [0, dur], [0.35, -0.35])
    a = (p + 1) * 0.25 * np.pi
    return np.stack([x * np.cos(a), x * np.sin(a)], axis=1) * np.sqrt(2)


def swing1(r, k):
    return _swing(r, k, 0)


def swing2(r, k):
    return _swing(r, k, 1)


def swing3(r, k):
    return room(_swing(r, k, 2), 0.1)


def spin(r, k):
    dur = 0.62
    n = ns(dur + 0.2)
    t = tvec(n)
    u = np.clip(t / dur, 0, 1)
    nz = pink(n, r) * 0.6 + white(n, r) * 0.4
    fc = 700 + 1900 * (0.5 + 0.5 * np.sin(TAU * 2 * u - np.pi / 2))
    x = svf_tv(nz, fc, 1.3, "bp")
    am = (0.55 + 0.45 * np.sin(TAU * 2 * u - np.pi / 2) ** 2) * np.sin(np.pi * u) ** 0.7 * (t <= dur + 0.05)
    x = x * am + lp(brown(n, r), 300) * am * 0.5
    sing = np.sin(TAU * phase_from_freq(3100 * (1 + 0.05 * np.sin(TAU * 2 * u)))) * am * 0.06
    x = x + sing
    p = np.sin(TAU * 2 * u)
    a = (p * 0.7 + 1) * 0.25 * np.pi
    y = np.stack([x * np.cos(a), x * np.sin(a)], axis=1) * np.sqrt(2)
    return room(y, 0.12)


def charge_ready(r, k):
    n = ns(0.9)
    t = tvec(n)
    rise = whoosh(r, 0.35, 1500, 7000, 0.9, 2.0, body=0.0, n_extra=0.0) * 0.5
    x = np.zeros(n)
    mix_into(x, rise, 0)
    ring = metal(r, [2637, 3953, 5274, 7040, 9400], [1, 0.6, 0.5, 0.3, 0.2], [0.6, 0.5, 0.4, 0.3, 0.2], length=0.6)
    ring *= 0.6
    mix_into(x, ring, ns(0.3))
    shine = fm(ns(0.5), 1760, 3.5, 2.0 * np.exp(-tvec(ns(0.5)) / 0.08)) * expdecay(ns(0.5), 0.45) * 0.3
    mix_into(x, shine, ns(0.3))
    return hall(spread(hp(x, 300), 2), 0.25, 1.4)


def hit(r, k):
    n = ns(0.35)
    th = thump(r, 140 * r.uniform(0.85, 1.15), 55, 0.09, 0.02, 0.6)
    crunch = burst(n, r, 500, 4000, 0.03 * r.uniform(0.7, 1.3)) * 0.9
    crunch = peak(crunch, 1100 * r.uniform(0.8, 1.2), 6, 1.5)
    slice_ = burst(n, r, 3500, 12000, 0.012) * 0.5
    x = np.zeros(n)
    mix_into(x, th, 0)
    x += crunch + slice_
    return room(spread(softclip(x * 1.5, 1.0), k), 0.08, 0.4)


def hit_heavy(r, k):
    n = ns(0.8)
    x = np.zeros(n)
    mix_into(x, thump(r, 120, 38, 0.22, 0.03, 0.8) * 1.3, 0)
    cr = peak(burst(n, r, 300, 5000, 0.06), 800, 6, 1.2) * 1.0
    x += cr
    mix_into(x, metal_clank(r, 520 * r.uniform(0.9, 1.1), 0.35) * 0.25, ns(0.003))
    mix_into(x, debris(r, 0.25, 10, 1500, 6000, 0.01, 0.25, "stone"), 0)
    return room(spread(softclip(x * 1.8, 1.0), k), 0.14, 0.7)


def enemy_hurt(r, k):
    dur = r.uniform(0.28, 0.38)
    f1 = r.uniform(130, 170)
    v = voice(r, dur, [(0, f1 * 1.15), (0.06, f1 * 1.25), (dur, f1 * 0.7)], vowels=(("bass", "a"), ("bass", "o")),
              morph_pts=[(0, 0), (dur, 1)], shift=0.85, rough=0.9, breath=0.25, drive=3.0, sub=0.5,
              amp_pts=[(0, 0), (0.015, 1), (dur * 0.5, 0.7), (dur, 0)])
    n = len(v) + ns(0.1)
    x = np.zeros(n)
    mix_into(x, v * 0.8, ns(0.01))
    mix_into(x, burst(ns(0.1), r, 400, 3000, 0.02) * 0.7, 0)
    mix_into(x, thump(r, 120, 60, 0.06, 0.02, 0.4) * 0.6, 0)
    return room(spread(x, k), 0.1)


def enemy_die(r, k):
    dur = 0.9
    f1 = r.uniform(120, 150)
    v = voice(r, dur, [(0, f1 * 1.2), (0.12, f1 * 1.3), (dur, f1 * 0.55)], vowels=(("bass", "a"), ("bass", "u")),
              morph_pts=[(0, 0), (dur, 1)], shift=0.82, rough=1.0, breath=0.3, drive=2.5, sub=0.6,
              amp_pts=[(0, 0), (0.02, 1), (0.4, 0.7), (dur, 0)])
    n = ns(1.8)
    x = np.zeros(n)
    mix_into(x, v * 0.7, 0)
    # body hits the ground with gear clatter
    mix_into(x, thump(r, 90, 40, 0.18, 0.03, 0.5) * 1.0, ns(0.62))
    mix_into(x, burst(ns(0.3), r, 150, 2000, 0.05) * 0.6, ns(0.62))
    mix_into(x, debris(r, 0.35, 14, 900, 4000, 0.02, 0.5, "metal"), ns(0.64))
    mix_into(x, burst(ns(0.6), r, 2000, 9000, 0.15) * 0.08, ns(0.65))
    return room(spread(x, k), 0.16, 0.8)


def player_hurt(r, k):
    n = ns(0.6)
    x = np.zeros(n)
    mix_into(x, thump(r, 110, 45, 0.12, 0.025, 0.5) * 1.1, 0)
    mix_into(x, metal_clank(r, 700 * r.uniform(0.85, 1.15), 0.22, 0.8) * 0.45, ns(0.002))
    mix_into(x, chain_jingle(r, 0.3, 90, 0.5, 3000, 8000), ns(0.005))
    mix_into(x, peak(burst(n, r, 200, 3000, 0.04), 600, 5, 1.0) * 0.7, 0)
    return room(spread(softclip(x * 1.4, 1.0), k), 0.12, 0.5)


def block(r, k):
    n = ns(0.9)
    x = np.zeros(n)
    # wooden kite shield body
    mix_into(x, wood_knock(r, 165 * r.uniform(0.9, 1.1), 0.12, bright=0.4) * 0.9, 0)
    mix_into(x, thump(r, 150, 70, 0.07, 0.02, 0.4) * 0.8, 0)
    # iron rim / boss and sword edge
    mix_into(x, metal_clank(r, 1250 * r.uniform(0.9, 1.1), 0.45) * 0.4, 0)
    mix_into(x, metal(r, [3100, 4700, 6200], [1, 0.6, 0.4], [0.35, 0.25, 0.15], jitter=0.05) * 0.12, 0)
    return room(spread(softclip(x * 1.3, 1.0), k), 0.12, 0.6)


def parry(r, k):
    n = ns(1.6)
    x = np.zeros(n)
    base = 2350 * r.uniform(0.96, 1.04)
    ring = metal(r, [base, base * 1.33, base * 1.72, base * 2.41, base * 3.1, base * 3.94],
                 [1.0, 0.7, 0.55, 0.4, 0.25, 0.15], [1.3, 1.0, 0.8, 0.55, 0.4, 0.3], length=1.5)
    mix_into(x, ring * 0.5, 0)
    mix_into(x, fm(ns(0.6), base * 2, 1.41, 3.0 * np.exp(-tvec(ns(0.6)) / 0.02)) * expdecay(ns(0.6), 0.4) * 0.15, 0)
    mix_into(x, burst(ns(0.15), r, 3000, 14000, 0.01) * 0.9, 0)  # edge contact
    mix_into(x, burst(ns(0.15), r, 5000, 14000, 0.04) * 0.15, ns(0.005))  # scrape
    # sparkle: scattered tiny high pings
    for _ in range(9):
        tt = r.uniform(0.01, 0.35)
        f = r.uniform(6500, 11000)
        m = ns(0.08)
        ping = np.sin(TAU * f * tvec(m)) * np.exp(-tvec(m) / r.uniform(0.008, 0.025))
        mix_into(x, ping * r.uniform(0.05, 0.14) * np.exp(-tt / 0.2), ns(tt))
    y = hall(spread(hp(x, 400), k), 0.22, 1.5)
    return y


def guard_break(r, k):
    n = ns(1.6)
    x = np.zeros(n)
    mix_into(x, thump(r, 130, 35, 0.3, 0.04, 0.9) * 1.3, 0)
    mix_into(x, metal_clank(r, 480, 0.6) * 0.45, 0)
    mix_into(x, metal_clank(r, 1300, 0.3) * 0.25, ns(0.02))
    # wood splinter crack
    cr = np.zeros(ns(0.4))
    for i in range(12):
        mix_into(cr, burst(ns(0.05), r, 800, 7000, 0.004) * r.uniform(0.3, 1.0), ns(r.exponential(0.04)))
    mix_into(x, cr * 0.9, ns(0.005))
    mix_into(x, wood_knock(r, 140, 0.15) * 0.6, 0)
    # descending wobble of the shield rim
    m = ns(0.8)
    t = tvec(m)
    wob = np.sin(TAU * phase_from_freq(420 * (1 - 0.25 * t / 0.8))) * expdecay(m, 0.7) * (1 + 0.6 * np.sin(TAU * 9 * t))
    mix_into(x, wob * 0.18, ns(0.03))
    return hall(spread(softclip(x * 1.5, 1.0), k), 0.18, 1.1)


def arrow_shoot(r, k):
    n = ns(0.55)
    x = np.zeros(n)
    s = karplus(r.uniform(105, 125), 0.4, r, decay=0.985, bright=0.6)
    s *= expdecay(len(s), 0.25)
    mix_into(x, s * 0.7, 0)
    mix_into(x, burst(ns(0.05), r, 300, 4000, 0.006) * 0.8, 0)  # string slap
    w = whoosh(r, 0.18, 1500, 5000, 0.25, 1.5, body=0.0, n_extra=0.05) * 0.5
    mix_into(x, w, ns(0.01))
    return room(spread(x, k), 0.08)


def arrow_hit(r, k):
    n = ns(0.7)
    x = np.zeros(n)
    mix_into(x, burst(ns(0.05), r, 1000, 9000, 0.003) * 1.0, 0)
    mix_into(x, wood_knock(r, 520 * r.uniform(0.85, 1.15), 0.06, bright=0.7) * 0.8, 0)
    # shaft vibration "thrumm"
    m = ns(0.5)
    t = tvec(m)
    f = r.uniform(75, 95)
    vib = np.sin(TAU * f * t) * (0.5 + 0.5 * np.sign(np.sin(TAU * f * t)) * 0.3) * expdecay(m, 0.4)
    vib = bp(vib * (1 + 0.5 * np.sin(TAU * f * 2 * t)), 300, 0.6) * 0.5
    mix_into(x, vib, ns(0.004))
    return room(spread(x, k), 0.08)


def coin(r, k):
    n = ns(0.8)
    x = np.zeros(n)
    base = 2800 * r.uniform(0.95, 1.06)
    for j, tt in enumerate([0.0, r.uniform(0.055, 0.08)]):
        b = base * (1 if j == 0 else r.uniform(1.15, 1.3))
        c = metal(r, [b, b * 1.76, b * 2.53, b * 3.4], [1, 0.6, 0.35, 0.2], [0.45, 0.32, 0.2, 0.12], length=0.6)
        c += burst(len(c), r, 4000, 14000, 0.002) * 0.5
        mix_into(x, c * (1.0 if j == 0 else 0.75), ns(tt))
    return room(spread(hp(x, 800), k), 0.12, 0.6)


def heart(r, k):
    n = ns(1.2)
    x = np.zeros((n, 2))
    for j, m in enumerate([74, 78, 81, 86]):
        mix_into(x, I.pluck(m, 0.6, r, length=1.0), ns(j * 0.06))
    mix_into(x, I.bell(93, 0.4, r, "glock", length=0.9), ns(0.2))
    return hall(x, 0.25, 1.4)


def pickup(r, k):
    n = ns(0.8)
    x = np.zeros((n, 2))
    mix_into(x, I.pluck(79, 0.6, r, length=0.8), 0)
    mix_into(x, I.pluck(86, 0.6, r, length=0.8), ns(0.07))
    mix_into(x, stereo(whoosh(r, 0.15, 2000, 6000, 0.8, 1.5, 0.0, 0.02) * 0.15), 0)
    mix_into(x, I.bell(91, 0.3, r, "glock", length=0.7), ns(0.07))
    return hall(x, 0.2, 1.2)


# ---------------------------------------------------------------------------
# world objects
# ---------------------------------------------------------------------------

def chest_open(r, k):
    n = ns(1.5)
    x = np.zeros(n)
    mix_into(x, metal(r, [2100, 3300, 4800], [1, 0.6, 0.4], [0.08, 0.06, 0.04]) * 0.5, 0)  # latch
    mix_into(x, burst(ns(0.04), r, 1500, 8000, 0.003) * 0.6, 0)
    mix_into(x, creak(r, 0.75, rate=(25, 60, 40), res=(420, 900, 1900), q=14) * 0.5, ns(0.1))
    mix_into(x, wood_knock(r, 140, 0.14) * 0.7, ns(0.9))
    mix_into(x, thump(r, 100, 50, 0.1) * 0.6, ns(0.9))
    return room(spread(x, 1), 0.15, 0.7)


def door_unlock(r, k):
    n = ns(0.9)
    x = np.zeros(n)
    mix_into(x, burst(ns(0.2), r, 2500, 9000, 0.05) * 0.12, 0)  # key scrape
    for tt, f, a in [(0.12, 2400, 0.6), (0.2, 1900, 0.5), (0.42, 1300, 1.0)]:
        c = metal(r, [f, f * 1.6, f * 2.4, f * 3.3], [1, 0.6, 0.4, 0.2], [0.07, 0.05, 0.04, 0.03])
        c += burst(len(c), r, 1000, 9000, 0.003) * 0.8
        mix_into(x, c * a, ns(tt))
    mix_into(x, thump(r, 160, 80, 0.06, 0.01, 0.3) * 0.7, ns(0.42))  # bolt
    return room(spread(x, 2), 0.15, 0.6)


def door_shut(r, k):
    n = ns(1.6)
    x = np.zeros(n)
    mix_into(x, whoosh(r, 0.18, 150, 500, 0.7, 0.8, 1.0) * 0.3, 0)
    mix_into(x, thump(r, 90, 38, 0.35, 0.04, 0.6) * 1.4, ns(0.18))
    mix_into(x, wood_knock(r, 110, 0.2) * 0.9, ns(0.18))
    mix_into(x, metal(r, [1500, 2600, 3700], [1, 0.6, 0.3], [0.15, 0.1, 0.07]) * 0.25, ns(0.2))  # latch rattle
    mix_into(x, metal(r, [1650, 2750], [1, 0.5], [0.1, 0.07]) * 0.15, ns(0.27))
    return hall(spread(softclip(x * 1.3, 1.0), 3), 0.2, 1.2)


def door_open(r, k):
    n = ns(1.7)
    x = np.zeros(n)
    mix_into(x, metal(r, [1800, 2900], [1, 0.5], [0.06, 0.04]) * 0.4, 0)
    mix_into(x, creak(r, 1.1, rate=(18, 45, 70, 35), res=(300, 640, 1350), q=16) * 0.55, ns(0.08))
    mix_into(x, whoosh(r, 0.8, 120, 400, 0.5, 0.7, 0.6) * 0.2, ns(0.2))
    mix_into(x, wood_knock(r, 95, 0.12) * 0.25, ns(1.25))
    return room(spread(x, 4), 0.18, 0.9)


def cut_bush(r, k):
    n = ns(0.6)
    x = np.zeros(n)
    for i in range(int(r.integers(14, 22))):
        tt = r.exponential(0.08)
        g = burst(ns(0.06), r, 1800, 9000, r.uniform(0.006, 0.025))
        g = peak(g, r.uniform(3000, 6000), 6, 2)
        mix_into(x, g * r.uniform(0.2, 0.7), ns(tt))
    for i in range(3):
        tt = r.uniform(0.0, 0.05)
        mix_into(x, wood_knock(r, r.uniform(900, 1600), 0.015, 3, 1.0) * 0.5, ns(tt))  # twig snap
    mix_into(x, whoosh(r, 0.2, 800, 2500, 0.3, 1.0, 0.0, 0.05) * 0.4, 0)
    return room(spread(x, k), 0.06)


def pot_break(r, k):
    n = ns(1.2)
    x = np.zeros(n)
    mix_into(x, thump(r, 200, 90, 0.05, 0.01, 0.4) * 0.6, 0)
    mix_into(x, burst(ns(0.1), r, 600, 9000, 0.012) * 1.1, 0)
    mix_into(x, metal(r, [1200, 1900, 2700], [1, 0.7, 0.5], [0.05, 0.04, 0.03], jitter=0.1) * 0.6, 0)  # ceramic body
    # shards
    for i in range(int(r.integers(26, 38))):
        tt = r.exponential(0.12)
        f = np.exp(r.uniform(np.log(2200), np.log(8000)))
        g = metal(r, [f, f * 1.5, f * 2.3], [1, 0.5, 0.3], [0.02, 0.015, 0.01], length=0.05)
        mix_into(x, g * r.uniform(0.1, 0.5) * np.exp(-tt / 0.4), ns(tt + 0.01))
    mix_into(x, debris(r, 0.4, 15, 1200, 6000, 0.01, 0.3), ns(0.05))
    return room(spread(x, k), 0.12, 0.6)


def torch_light(r, k):
    n = ns(1.3)
    x = np.zeros(n)
    w = whoosh(r, 0.5, 200, 1400, 0.35, 0.8, 1.0, 0.4)
    mix_into(x, w * 0.8, 0)
    mix_into(x, crackle(r, 1.0, 25, 0.25), ns(0.1))
    t = tvec(n)
    roar = lp(brown(n, r), 500) * np.clip(t / 0.15, 0, 1) * np.exp(-t / 0.8) * 0.25
    x += roar
    return room(spread(x, 5), 0.1)


def lantern_on(r, k):
    n = ns(0.9)
    x = np.zeros(n)
    mix_into(x, metal(r, [2600, 3900, 5600], [1, 0.6, 0.4], [0.05, 0.04, 0.03]) * 0.5, 0)  # hinge click
    mix_into(x, whoosh(r, 0.35, 300, 1500, 0.3, 0.8, 0.6, 0.2) * 0.45, ns(0.08))
    mix_into(x, I.bell(96, 0.2, r, "glock", length=0.6)[:, 0], ns(0.12))  # glass ting
    return room(spread(x, 6), 0.1)


def lantern_off(r, k):
    n = ns(0.7)
    x = np.zeros(n)
    t = tvec(ns(0.3))
    puff = lp(white(len(t), r), 1200) * np.minimum(1, t / 0.01) * np.exp(-t / 0.07)
    mix_into(x, puff * 0.6, 0)
    mix_into(x, metal(r, [2400, 3600, 5100], [1, 0.6, 0.4], [0.05, 0.04, 0.03]) * 0.45, ns(0.18))
    return room(spread(x, 7), 0.08)


# ---------------------------------------------------------------------------
# creatures
# ---------------------------------------------------------------------------

def troll_roar(r, k):
    dur = 1.9
    f = 68
    v = voice(r, dur, [(0, f * 0.8), (0.25, f * 1.25), (0.9, f * 1.35), (dur, f * 0.75)],
              vowels=(("bass", "o"), ("bass", "a")), morph_pts=[(0, 0), (0.3, 1), (1.3, 1), (dur, 0.2)],
              shift=0.62, rough=1.2, breath=0.45, drive=4.0, sub=0.8, flutter=0.5,
              amp_pts=[(0, 0), (0.12, 0.8), (0.4, 1.0), (1.2, 0.9), (dur, 0)])
    v2 = voice(r, dur, [(0, f * 1.6), (0.3, f * 2.4), (1.0, f * 2.5), (dur, f * 1.4)], vowels=(("bass", "a"),),
               shift=0.7, rough=1.0, breath=0.6, drive=3.0, sub=0.3,
               amp_pts=[(0, 0), (0.2, 0.6), (1.0, 0.5), (dur, 0)])
    x = v + v2 * 0.35
    x = lowshelf(x, 150, 5)
    return hall(spread(x, 8, 0.25), 0.25, 1.8)


def slam(r, k):
    n = ns(1.8)
    x = np.zeros(n)
    mix_into(x, thump(r, 90, 30, 0.6, 0.05, 1.0) * 1.5, 0)
    mix_into(x, burst(ns(0.6), r, 80, 2500, 0.08) * 0.9, 0)
    mix_into(x, debris(r, 0.9, 50, 600, 5000, 0.03, 0.5), ns(0.02))
    t = tvec(n)
    rumble = lp(brown(n, r), 120) * np.exp(-t / 0.6) * np.minimum(1, t / 0.02) * 0.6
    x += rumble
    return hall(spread(softclip(x * 1.6, 1.0), 9), 0.2, 1.6)


def orc_grunt(r, k):
    dur = r.uniform(0.45, 0.65)
    f = r.uniform(85, 105)
    shape = r.integers(0, 3)
    if shape == 0:
        pts = [(0, f), (0.1, f * 1.2), (dur, f * 0.8)]
    elif shape == 1:
        pts = [(0, f * 0.9), (dur * 0.6, f * 1.1), (dur, f * 0.7)]
    else:
        pts = [(0, f * 1.2), (dur, f * 0.75)]
    v = voice(r, dur, pts, vowels=(("bass", "o"), ("bass", "a")), morph_pts=[(0, r.uniform(0, 0.5)), (dur, 1)],
              shift=0.75, rough=1.1, breath=0.35, drive=3.5, sub=0.7, flutter=0.45,
              amp_pts=[(0, 0), (0.03, 1), (dur * 0.6, 0.8), (dur, 0)])
    return room(spread(lowshelf(v, 200, 3), k), 0.12, 0.6)


def skeleton_rattle(r, k):
    dur = 0.6
    n = ns(dur + 0.2)
    x = np.zeros(n)
    for i in range(int(r.integers(28, 40))):
        tt = r.uniform(0, dur) ** 1.3 / dur ** 0.3
        f = np.exp(r.uniform(np.log(900), np.log(3200)))
        g = metal(r, [f, f * 2.3, f * 3.9], [1, 0.4, 0.2], [0.02, 0.012, 0.008], length=0.05, jitter=0.1)
        g += burst(len(g), r, 1500, 8000, 0.001) * 0.6
        mix_into(x, g * r.uniform(0.2, 1.0), ns(tt))
    x += burst(n, r, 400, 2000, 0.25) * 0.05
    return room(spread(x, k), 0.12, 0.6)


def ghoul_moan(r, k):
    dur = 2.2
    f = 150
    v = voice(r, dur, [(0, f * 1.1), (0.6, f * 1.25), (dur, f * 0.7)], vowels=(("tenor", "o"), ("tenor", "u")),
              morph_pts=[(0, 0), (dur, 1)], shift=0.9, rough=0.4, breath=0.9, drive=1.5, sub=0.2, flutter=0.2,
              amp_pts=[(0, 0), (0.5, 1), (1.4, 0.8), (dur, 0)])
    t = tvec(len(v))
    v *= 1 + 0.25 * np.sin(TAU * 5.5 * t)
    v2 = voice(r, dur, [(0, f * 1.5), (0.7, f * 1.68), (dur, f * 1.0)], vowels=(("alto", "u"),), shift=1.0,
               rough=0.3, breath=1.0, drive=1.2, sub=0.0, flutter=0.1,
               amp_pts=[(0, 0), (0.7, 1), (1.6, 0.6), (dur, 0)])
    x = v + v2 * 0.4
    return hall(spread(x, 10, 0.5), 0.4, 2.5)


def boss_hurt(r, k):
    dur = 0.75
    f = 78
    v = voice(r, dur, [(0, f * 1.4), (0.08, f * 1.7), (dur, f * 0.9)], vowels=(("bass", "a"), ("bass", "o")),
              morph_pts=[(0, 0), (dur, 1)], shift=0.66, rough=1.2, breath=0.4, drive=4.0, sub=0.8, flutter=0.4,
              amp_pts=[(0, 0), (0.02, 1), (0.35, 0.8), (dur, 0)])
    n = ns(1.2)
    x = np.zeros(n)
    mix_into(x, v * 0.9, 0)
    mix_into(x, thump(r, 110, 40, 0.18, 0.03, 0.7) * 0.9, 0)
    mix_into(x, metal_clank(r, 600, 0.3) * 0.25, 0)
    return hall(spread(lowshelf(x, 160, 3), 11), 0.2, 1.4)


def boss_die(r, k):
    dur = 2.6
    f = 80
    v = voice(r, dur, [(0, f * 1.5), (0.3, f * 1.8), (1.4, f * 1.2), (dur, f * 0.45)],
              vowels=(("bass", "a"), ("bass", "u")), morph_pts=[(0, 0), (1.2, 0.4), (dur, 1)], shift=0.64,
              rough=1.3, breath=0.5, drive=3.5, sub=0.9, flutter=0.5,
              amp_pts=[(0, 0), (0.05, 1), (1.2, 0.85), (2.2, 0.4), (dur, 0)])
    n = ns(4.5)
    x = np.zeros(n)
    mix_into(x, v * 0.8, 0)
    t0 = 2.3
    mix_into(x, thump(r, 80, 28, 0.8, 0.05, 1.0) * 1.4, ns(t0))
    mix_into(x, debris(r, 1.0, 60, 500, 5000, 0.04, 0.5), ns(t0))
    mix_into(x, debris(r, 0.6, 20, 700, 3500, 0.15, 0.4, "metal"), ns(t0 + 0.02))
    tt = tvec(n)
    rumble = lp(brown(n, r), 100) * np.exp(-np.maximum(0, tt - t0) / 0.9) * (tt > t0) * 0.7
    x += rumble
    return hall(spread(softclip(x * 1.4, 1.0), 12), 0.28, 2.4)


def player_die(r, k):
    n = ns(3.2)
    x = np.zeros(n)
    # knees hit the ground, then the body, then the sword
    mix_into(x, thump(r, 100, 45, 0.15, 0.03, 0.5) * 0.9, 0)
    mix_into(x, metal_clank(r, 650, 0.3) * 0.4, 0)
    mix_into(x, chain_jingle(r, 0.4, 80, 0.6), 0)
    mix_into(x, thump(r, 90, 35, 0.3, 0.04, 0.6) * 1.2, ns(0.45))
    mix_into(x, metal_clank(r, 480, 0.4) * 0.45, ns(0.46))
    mix_into(x, chain_jingle(r, 0.5, 90, 0.7), ns(0.46))
    mix_into(x, burst(ns(0.4), r, 200, 3000, 0.06) * 0.5, ns(0.45))
    sword = metal(r, [1480, 2190, 3420, 4870, 6100], [1, 0.8, 0.5, 0.35, 0.2], [1.6, 1.2, 0.9, 0.6, 0.4])
    mix_into(x, sword * 0.35, ns(0.95))
    mix_into(x, metal(r, [1490, 2200, 3400], [1, 0.6, 0.4], [0.6, 0.5, 0.3]) * 0.2, ns(1.12))
    mix_into(x, I.impact(0.9, r, 38)[:, 0] * 0.6, ns(0.45))
    return hall(spread(softclip(x * 1.3, 1.0), 13), 0.25, 2.2)


# ---------------------------------------------------------------------------
# player / UI
# ---------------------------------------------------------------------------

def step(r, k):
    n = ns(0.35)
    x = np.zeros(n)
    heel = thump(r, 95 * r.uniform(0.85, 1.15), 55, 0.04, 0.012, 0.2)
    grit = burst(ns(0.08), r, 500, 5000, 0.012 * r.uniform(0.7, 1.3))
    grit = peak(grit, r.uniform(1200, 2500), 4, 1.5)
    mix_into(x, heel * 0.7 + pad1(grit, len(heel)) * 0.6, 0)
    toe = ns(r.uniform(0.05, 0.08))
    mix_into(x, burst(ns(0.06), r, 1200, 7000, 0.008) * 0.4, toe)
    mix_into(x, hp(chain_jingle(r, 0.12, 45, 0.25, 4000, 9000), 3000), ns(0.01))
    return room(spread(x, k, 0.2), 0.08, 0.4)


def pad1(x, n):
    return np.pad(x, (0, max(0, n - len(x))))[:n]


def stairs(r, k):
    n = ns(1.3)
    x = np.zeros((n, 2))
    for i in range(4):
        rr = rng(f"stairs{i}")
        s = step(rr, i + 1) * (0.8 + 0.1 * i)
        mix_into(x, s, ns(i * 0.27))
    return x


def text_blip(r, k):
    n = ns(0.06)
    t = tvec(n)
    x = bp(white(n, r), r.uniform(2800, 4200), 1.5) * np.exp(-t / 0.0025) * np.minimum(1, t / 0.0005)
    x += lp(white(n, r), 1200) * np.exp(-t / 0.008) * 0.25
    return spread(x, k, 0.1)


def menu_move(r, k):
    x = I.pluck(81, 0.5, r, kind="lute", pos=0.0, length=0.35)
    x = fade(x, 0, 0.1)
    return x


def menu_select(r, k):
    n = ns(1.0)
    x = np.zeros((n, 2))
    mix_into(x, I.pluck(74, 0.6, r, length=0.9), 0)
    mix_into(x, I.pluck(81, 0.6, r, length=0.9), ns(0.06))
    mix_into(x, I.bell(93, 0.35, r, "glock", length=0.8), ns(0.06))
    return hall(x, 0.15, 1.0)


def menu_back(r, k):
    n = ns(0.6)
    x = np.zeros((n, 2))
    mix_into(x, I.pluck(74, 0.5, r, kind="lute", length=0.5), 0)
    mix_into(x, I.pluck(69, 0.45, r, kind="lute", length=0.5), ns(0.07))
    return x


def low_health(r, k):
    n = ns(0.8)
    x = np.zeros(n)
    # heartbeat "lub-dub": low thumps plus a soft upper knock so it reads on small speakers too
    for tt, a in ((0.0, 1.0), (0.2, 0.75)):
        mix_into(x, thump(r, 95, 48, 0.12, 0.02, 0.0) * a, ns(tt))
        mix_into(x, wood_knock(r, 210, 0.04, 3, 0.0) * 0.25 * a, ns(tt))
    x = lp(x, 900)
    return stereo(x)


def heal(r, k):
    n = ns(1.8)
    x = np.zeros((n, 2))
    mix_into(x, I.choir(nn_("D5"), 0.8, 0.5, r, vowel="a", attack=0.25, release=0.6, voices=5), 0)
    mix_into(x, I.choir(nn_("A5"), 0.7, 0.4, r, vowel="a", attack=0.3, release=0.6, voices=5), ns(0.1))
    for j, m in enumerate([74, 78, 81, 86, 90, 93]):
        mix_into(x, I.pluck(m, 0.45, r, length=1.0), ns(j * 0.05))
    mix_into(x, I.bell(98, 0.3, r, "glock", length=1.0), ns(0.3))
    return hall(x, 0.3, 1.8)


def nn_(name):
    from score import nn
    return nn(name)


def error(r, k):
    n = ns(0.35)
    x = np.zeros(n)
    mix_into(x, wood_knock(r, 180, 0.05, 3, 0.2) * 0.7, 0)
    mix_into(x, wood_knock(r, 140, 0.07, 3, 0.2) * 0.7, ns(0.1))
    t = tvec(n)
    buzz = saw(np.full(n, 98.0)) * np.exp(-t / 0.1) * 0.1
    x += lp(buzz, 700)
    return stereo(x)


# ---------------------------------------------------------------------------
# fire & destruction
# ---------------------------------------------------------------------------

def fire_whoosh(r, k):
    n = ns(1.6)
    t = tvec(n)
    x = np.zeros(n)
    w = whoosh(r, 0.9, 180, 1600, 0.3, 0.7, 1.2, 0.5)
    mix_into(x, w, 0)
    roar = lp(brown(n, r), 700) * np.clip(t / 0.1, 0, 1) * np.exp(-t / 0.5) * 0.6
    x += roar
    mix_into(x, crackle(r, 1.6, 30, 0.2) * np.exp(-tvec(ns(1.6)) / 0.7), 0)
    return room(spread(softclip(x * 1.3, 1.0), 14), 0.12, 0.8)


def beam_fall(r, k):
    n = ns(4.0)
    x = np.zeros(n)
    # fibres snapping
    cr = np.zeros(ns(0.7))
    for i in range(25):
        tt = (r.uniform(0, 1) ** 0.6) * 0.6
        mix_into(cr, burst(ns(0.04), r, 600, 8000, r.uniform(0.002, 0.008)) * r.uniform(0.2, 1.0) * (0.3 + tt), ns(tt))
    mix_into(x, cr * 0.8, 0)
    mix_into(x, creak(r, 0.6, rate=(15, 40), res=(220, 480, 1000), q=10) * 0.5, 0)
    mix_into(x, wood_knock(r, 180, 0.1) * 0.6, ns(0.62))  # final snap
    # fall: burning whoosh
    mix_into(x, whoosh(r, 0.55, 150, 900, 0.8, 0.8, 1.2, 0.1) * 0.7, ns(0.62))
    mix_into(x, crackle(r, 1.0, 20, 0.2), ns(0.6))
    # impact
    ti = 1.15
    mix_into(x, thump(r, 85, 30, 0.6, 0.05, 1.0) * 1.6, ns(ti))
    mix_into(x, wood_knock(r, 95, 0.3) * 1.0, ns(ti))
    mix_into(x, burst(ns(0.5), r, 100, 4000, 0.08) * 1.0, ns(ti))
    mix_into(x, debris(r, 1.0, 50, 500, 4000, 0.03, 0.55), ns(ti + 0.01))
    # embers / sparks hiss and crackle
    mix_into(x, crackle(r, 2.2, 35, 0.25) * np.exp(-tvec(ns(2.2)) / 1.0), ns(ti + 0.05))
    t = tvec(n)
    rumble = lp(brown(n, r), 110) * np.exp(-np.maximum(0, t - ti) / 0.7) * (t > ti) * 0.6
    x += rumble
    return hall(spread(softclip(x * 1.4, 1.0), 15), 0.22, 2.0)


def gate_crash(r, k):
    n = ns(4.0)
    x = np.zeros(n)
    t = tvec(n)
    mix_into(x, thump(r, 75, 26, 0.9, 0.06, 1.0) * 1.7, 0)
    mix_into(x, wood_knock(r, 80, 0.4) * 1.0, 0)
    mix_into(x, wood_knock(r, 130, 0.25) * 0.7, ns(0.01))
    sp = np.zeros(ns(1.0))
    for i in range(40):
        tt = r.exponential(0.12)
        mix_into(sp, burst(ns(0.05), r, 700, 9000, r.uniform(0.002, 0.01)) * r.uniform(0.2, 1.0), ns(tt))
    mix_into(x, sp * 0.8, 0)
    mix_into(x, metal_clank(r, 310, 1.2, 0.6) * 0.5, ns(0.005))  # iron bands
    mix_into(x, metal_clank(r, 470, 0.8, 0.6) * 0.35, ns(0.04))
    mix_into(x, debris(r, 1.6, 70, 400, 4000, 0.04, 0.55), ns(0.03))
    mix_into(x, debris(r, 0.8, 12, 600, 2400, 0.2, 0.35, "metal"), ns(0.3))
    rumble = lp(brown(n, r), 100) * np.exp(-t / 1.0) * np.minimum(1, t / 0.02) * 0.8
    x += rumble
    return hall(spread(softclip(x * 1.5, 1.0), 16), 0.3, 2.4)


# ---------------------------------------------------------------------------
# registry, normalisation
# ---------------------------------------------------------------------------

# id -> (function, variations, loudness target (dB, loudest 50 ms window RMS))
SFX = {
    "swing1": (swing1, 3, -14), "swing2": (swing2, 3, -13), "swing3": (swing3, 2, -12),
    "charge_ready": (charge_ready, 1, -15), "spin": (spin, 1, -12),
    "hit": (hit, 4, -10), "hit_heavy": (hit_heavy, 2, -9), "enemy_hurt": (enemy_hurt, 3, -11),
    "enemy_die": (enemy_die, 2, -11), "player_hurt": (player_hurt, 3, -10), "block": (block, 3, -10),
    "parry": (parry, 2, -11), "guard_break": (guard_break, 1, -9),
    "arrow_shoot": (arrow_shoot, 2, -14), "arrow_hit": (arrow_hit, 3, -12),
    "coin": (coin, 3, -15), "heart": (heart, 1, -15), "pickup": (pickup, 1, -15),
    "chest_open": (chest_open, 1, -14), "door_unlock": (door_unlock, 1, -14), "door_shut": (door_shut, 1, -11),
    "door_open": (door_open, 1, -15), "text_blip": (text_blip, 3, -30), "menu_move": (menu_move, 1, -21),
    "menu_select": (menu_select, 1, -17), "menu_back": (menu_back, 1, -20), "cut_bush": (cut_bush, 3, -14),
    "pot_break": (pot_break, 2, -12), "torch_light": (torch_light, 1, -15), "lantern_on": (lantern_on, 1, -17),
    "lantern_off": (lantern_off, 1, -18), "troll_roar": (troll_roar, 1, -10), "slam": (slam, 1, -8),
    "orc_grunt": (orc_grunt, 3, -12), "skeleton_rattle": (skeleton_rattle, 2, -14),
    "ghoul_moan": (ghoul_moan, 1, -14), "low_health": (low_health, 1, -16), "stairs": (stairs, 1, -17),
    "boss_hurt": (boss_hurt, 1, -9), "boss_die": (boss_die, 1, -9), "player_die": (player_die, 1, -11),
    "step": (step, 4, -21), "heal": (heal, 1, -15), "error": (error, 1, -18),
    "fire_whoosh": (fire_whoosh, 1, -12), "beam_fall": (beam_fall, 1, -9), "gate_crash": (gate_crash, 1, -8),
}


def all_ids():
    out = []
    for k, (_, v, _) in SFX.items():
        if v <= 1:
            out.append(k)
        else:
            out.extend(f"{k}_{i}" for i in range(1, v + 1))
    return out


def split_id(sid):
    if sid in SFX:
        return sid, 1
    base, _, num = sid.rpartition("_")
    return base, int(num)


def render(sid: str) -> np.ndarray:
    base, k = split_id(sid)
    fn, _, target = SFX[base]
    r = rng("sfx:" + sid)
    x = stereo(np.asarray(fn(r, k), dtype=float))
    x = dcblock(x, 18.0)
    x = trim_tail(x, -60, 0.03)
    x = fade(x, 0.0005, 0.0)
    lvl = loud_rms_db(x, 0.05)
    g = db(target - lvl)
    pk = np.max(np.abs(x)) * g
    if pk > db(-1.5):  # -1.5 dBFS leaves headroom for Vorbis overshoot
        x = limiter(x * g, -1.5, lookahead_ms=2.0, release_ms=60.0)
    else:
        x = x * g
    return x
