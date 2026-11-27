"""Seamless ambient loops: continuous beds are cross-faded around the loop point (equal power),
discrete events are folded back onto the start (loop_wrap)."""
from __future__ import annotations

import numpy as np

import instruments as I
import sfx as S
from dsp import (SR, TAU, bp, brown, db, hp, limiter, loop_wrap, lp, make_ir, mix_into, ns, pan, peak, pink,
                 reverb, rms_db, circular, rng, smooth_noise, spectral_shape, stereo, tvec, white, width, decorrelate)


def xfade_loop(x: np.ndarray, L: int, X: int) -> np.ndarray:
    """x has at least L+X samples; returns L samples whose end continues into its start."""
    x = stereo(x)
    out = x[:L].copy()
    u = np.linspace(0, 1, X)[:, None]
    out[:X] = x[:X] * np.sin(u * np.pi / 2) + x[L:L + X] * np.cos(u * np.pi / 2)
    return out


def finish(bed, events, L, target_rms):
    y = bed + loop_wrap(events, L) if events is not None else bed
    y = circular(y, lambda z: hp(z, 28, 0.6))
    y = y * db(target_rms - rms_db(y))
    return circular(y, lambda z: limiter(z, -1.0))


def fire():
    r = rng("amb:fire")
    L = ns(32.0)
    X = ns(3.0)
    n = L + X
    t = tvec(n)
    # roar: low turbulent body with slow breathing
    breath = 1 + 0.35 * smooth_noise(n, r, 0.6) + 0.15 * smooth_noise(n, r, 3)
    flick = 1 + 0.5 * smooth_noise(n, r, 5)
    hissmod = 0.6 + 0.4 * smooth_noise(n, r, 2)
    chans = []
    for c in range(2):
        roar = hp(lp(brown(n, r), 420, 0.7), 55, 0.7) * breath * 0.8
        mid = bp(pink(n, r), 480 + 60 * c, 0.6) * flick * 0.45
        hiss = hp(lp(white(n, r), 9000), 3500) * hissmod * 0.04
        chans.append(roar + mid + hiss)
    bed = np.stack(chans, axis=1)
    bed = width(bed, 0.7)
    bed = xfade_loop(bed, L, X)
    # events: crackles, pops, wood shifting
    ev = np.zeros((L + ns(3.0), 2))
    crk = S.crackle(r, 32.0, density=22, amp=0.5)
    mix_into(ev, np.stack([crk, S.crackle(r, 32.0, density=16, amp=0.4)], axis=1), 0)
    for _ in range(60):
        tt = r.uniform(0, 32.0)
        pop = S.wood_knock(r, r.uniform(500, 1400), r.uniform(0.01, 0.03), 3, 1.0) * r.uniform(0.15, 0.5)
        mix_into(ev, pan(pop, r.uniform(-0.7, 0.7)), ns(tt))
    for tt in (5.3, 13.8, 21.1, 28.4):
        tt += r.uniform(-0.5, 0.5)
        g = S.crackle(r, 0.6, 60, 0.6)
        mix_into(g, S.wood_knock(r, r.uniform(120, 200), 0.08, 4, 0.4) * 0.35, 0)
        mix_into(ev, pan(g, r.uniform(-0.4, 0.4)), ns(tt))
    ev = reverb(ev, wet=0.12, dry=1.0, rt60=0.8, rt60_hf=0.3, seed=31)
    return finish(bed, ev, L, -20.0)


def wind_night():
    r = rng("amb:wind")
    L = ns(40.0)
    X = ns(5.0)
    n = L + X
    chans = []
    gust = np.clip(0.55 + 0.45 * smooth_noise(n, r, 0.12) + 0.15 * smooth_noise(n, r, 0.5), 0.1, 1.6)
    for c in range(2):
        x = pink(n, r)
        g_t = gust  # shared gusts, independent noise per channel

        tt = np.arange(n) / SR

        def shape(f, t, g_t=g_t, tt=tt):
            g = np.interp(t, tt, g_t)
            fc = 260 + 520 * g
            bw = 0.9
            band = np.exp(-0.5 * (np.log2(np.maximum(f, 20) / fc) / bw) ** 2)
            return band * g * 1.0 + 0.08 * (f < 200)

        y = spectral_shape(x, shape, 4096)
        # howl: narrow resonance following the gusts
        how = bp(bp(white(n, r), 760 + 90 * c, 25), 760 + 90 * c, 25) * np.maximum(0, g_t - 0.6) ** 1.5 * 2.2
        how2 = bp(bp(white(n, r), 1130 - 60 * c, 30), 1130 - 60 * c, 30) * np.maximum(0, g_t - 0.75) ** 1.5 * 1.6
        y = y + how + how2
        y += lp(brown(n, r), 120) * 0.25 * g_t
        chans.append(y)
    bed = np.stack(chans, axis=1)
    bed = xfade_loop(bed, L, X)
    return finish(bed, None, L, -24.0)


def castle_battle_distant():
    r = rng("amb:castle")
    L = ns(30.0)
    X = ns(4.0)
    n = L + X
    # crowd roar bed: noise through shifting vowel formants, slowly swelling
    sw = np.clip(0.6 + 0.4 * smooth_noise(n, r, 0.15), 0.15, 1.3)
    crowd = []
    for c in range(2):
        src = pink(n, r) * 0.7
        y = I.formant_filter(src, "tenor", "a", bw_scale=3.0) * 0.6 + I.formant_filter(src, "bass", "o", bw_scale=3.0) * 0.4
        crowd.append(y * sw)
    bed = np.stack(crowd, axis=1) * 0.5
    bed += stereo(lp(brown(n, r), 90)) * 0.35 * (0.8 + 0.2 * smooth_noise(n, r, 0.3))[:, None]
    bed = lp(bed, 1800, 0.7)  # distance (filtered before the loop cross-fade so the seam stays clean)
    bed = xfade_loop(bed, L, X)

    ev = np.zeros((L + ns(5.0), 2))
    # clashes in clusters
    t = 0.2
    while t < 30.0:
        cluster = int(r.integers(2, 7))
        for _ in range(cluster):
            tt = t + r.uniform(0, 1.2)
            if tt >= 30.0:
                break
            c = S.metal_clank(r, r.uniform(700, 1800), r.uniform(0.15, 0.35), 0.5) * r.uniform(0.2, 0.7)
            mix_into(ev, pan(c, r.uniform(-0.8, 0.8)), ns(tt))
        t += r.uniform(1.5, 3.5)
    # shouts
    for _ in range(26):
        tt = r.uniform(0, 29.0)
        d = r.uniform(0.4, 1.3)
        f = r.uniform(120, 230)
        v = S.voice(r, d, [(0, f * 0.9), (d * 0.3, f * 1.25), (d, f * 0.85)],
                    vowels=(("tenor", "a"), ("tenor", "o")), morph_pts=[(0, 0), (d, r.uniform(0, 1))], rough=0.5,
                    breath=0.3, drive=1.5, sub=0.1)
        mix_into(ev, pan(v * r.uniform(0.15, 0.4), r.uniform(-0.9, 0.9)), ns(tt))
    # distant war drum phrases & booms
    for start in (3.0, 17.5):
        for k in range(8):
            mix_into(ev, I.big_drum(0.5, r, f0=55, decay=0.8), ns(start + k * 0.75))
    for tt in (9.2, 24.6):
        mix_into(ev, I.impact(0.5, r, 34), ns(tt))
        mix_into(ev, stereo(S.debris(r, 0.8, 25, 400, 2500, 0.04, 0.3)), ns(tt + 0.02))
    # distance: low-pass, big wet hall
    ev = lp(ev, 2200, 0.7)
    ev = reverb(ev, wet=0.9, dry=0.35, rt60=3.2, rt60_hf=1.2, predelay=0.05, seed=33)
    return finish(bed, ev, L, -27.0)


AMBIENT = {"fire": fire, "wind_night": wind_night, "castle_battle_distant": castle_battle_distant}
