"""Core DSP toolkit for the Deus vult offline synthesiser.

Everything works on float64 numpy arrays at 44.1 kHz. Mono signals are 1-D,
stereo signals are shaped (n, 2). All randomness goes through explicit
numpy Generators so renders are deterministic.
"""
from __future__ import annotations

import functools
import hashlib
import os
import subprocess
import tempfile

import numpy as np
from scipy import signal
from scipy.ndimage import minimum_filter1d, uniform_filter1d
from scipy.io import wavfile

SR = 44100
TAU = 2.0 * np.pi


# ---------------------------------------------------------------------------
# basics
# ---------------------------------------------------------------------------

def rng(seed) -> np.random.Generator:
    if isinstance(seed, str):
        seed = int.from_bytes(hashlib.sha256(seed.encode("utf-8")).digest()[:8], "little")
    return np.random.default_rng(seed)


def ns(seconds: float) -> int:
    return max(1, int(round(seconds * SR)))


def tvec(n: int) -> np.ndarray:
    return np.arange(n) / SR


def midi_hz(m: float) -> float:
    return 440.0 * 2.0 ** ((m - 69.0) / 12.0)


def db(x: float) -> float:
    return 10.0 ** (x / 20.0)


def to_db(x: float) -> float:
    return 20.0 * np.log10(max(1e-12, float(x)))


def stereo(x: np.ndarray) -> np.ndarray:
    if x.ndim == 2:
        return x
    return np.stack([x, x], axis=1)


def mono(x: np.ndarray) -> np.ndarray:
    return x if x.ndim == 1 else x.mean(axis=1)


def pad_to(x: np.ndarray, n: int) -> np.ndarray:
    if len(x) >= n:
        return x[:n]
    pad = [(0, n - len(x))] + [(0, 0)] * (x.ndim - 1)
    return np.pad(x, pad)


def mix_into(buf: np.ndarray, x: np.ndarray, start: int, gain: float = 1.0) -> None:
    """Add x into buf at sample offset start (clipped to buffer bounds)."""
    if start >= len(buf):
        return
    if start < 0:
        x = x[-start:]
        start = 0
    end = min(len(buf), start + len(x))
    if buf.ndim == 2 and x.ndim == 1:
        x = stereo(x)
    buf[start:end] += x[: end - start] * gain


def pan(x: np.ndarray, p: float) -> np.ndarray:
    """Equal-power pan of a mono signal; p in [-1, 1]."""
    a = (p + 1.0) * 0.25 * np.pi
    return np.stack([x * np.cos(a), x * np.sin(a)], axis=1) * np.sqrt(2.0)


def width(x: np.ndarray, w: float) -> np.ndarray:
    """Mid/side width (1 = unchanged, 0 = mono, >1 wider)."""
    m = (x[:, 0] + x[:, 1]) * 0.5
    s = (x[:, 0] - x[:, 1]) * 0.5 * w
    return np.stack([m + s, m - s], axis=1)


def haas(x: np.ndarray, ms: float = 12.0, amount: float = 0.6) -> np.ndarray:
    """Widen a mono signal into stereo using a short decorrelating delay."""
    d = ns(ms / 1000.0)
    delayed = np.concatenate([np.zeros(d), x[:-d]]) if d < len(x) else np.zeros_like(x)
    return np.stack([x, x * (1 - amount) + delayed * amount], axis=1)


def decorrelate(x: np.ndarray, seed=0, amount: float = 0.5) -> np.ndarray:
    """Stereo decorrelation of a mono signal via two different all-pass chains."""
    r = rng(seed)
    out = []
    for ch in range(2):
        y = x.copy()
        for _ in range(4):
            d = int(r.integers(40, 400))
            g = 0.55
            # all-pass y[n] = -g x[n] + x[n-d] + g y[n-d]
            b = np.zeros(d + 1); b[0] = -g; b[d] = 1.0
            a = np.zeros(d + 1); a[0] = 1.0; a[d] = -g
            y = signal.lfilter(b, a, y)
        out.append(x * (1 - amount) + y * amount)
    return np.stack(out, axis=1)


# ---------------------------------------------------------------------------
# noise
# ---------------------------------------------------------------------------

def white(n: int, r: np.random.Generator) -> np.ndarray:
    return r.standard_normal(n)


def pink(n: int, r: np.random.Generator) -> np.ndarray:
    return colored(n, r, -1.0)


def brown(n: int, r: np.random.Generator) -> np.ndarray:
    return colored(n, r, -2.0)


def colored(n: int, r: np.random.Generator, slope: float) -> np.ndarray:
    """Noise with power spectrum ~ f^slope (FFT shaped), unit RMS."""
    m = 1 << int(np.ceil(np.log2(max(n, 16))))
    spec = np.fft.rfft(r.standard_normal(m))
    f = np.fft.rfftfreq(m, 1.0 / SR)
    f[0] = f[1]
    f = np.maximum(f, 10.0)
    spec *= f ** (slope * 0.5)
    y = np.fft.irfft(spec, m)[:n]
    return y / (np.sqrt(np.mean(y ** 2)) + 1e-12)


# ---------------------------------------------------------------------------
# filters (RBJ biquads via scipy)
# ---------------------------------------------------------------------------

def _biquad(kind: str, f0: float, q: float = 0.707, gain_db: float = 0.0):
    f0 = float(np.clip(f0, 10.0, SR * 0.49))
    A = 10 ** (gain_db / 40.0)
    w0 = TAU * f0 / SR
    cw, sw = np.cos(w0), np.sin(w0)
    alpha = sw / (2 * q)
    if kind == "lp":
        b = [(1 - cw) / 2, 1 - cw, (1 - cw) / 2]; a = [1 + alpha, -2 * cw, 1 - alpha]
    elif kind == "hp":
        b = [(1 + cw) / 2, -(1 + cw), (1 + cw) / 2]; a = [1 + alpha, -2 * cw, 1 - alpha]
    elif kind == "bp":  # constant 0 dB peak
        b = [alpha, 0, -alpha]; a = [1 + alpha, -2 * cw, 1 - alpha]
    elif kind == "notch":
        b = [1, -2 * cw, 1]; a = [1 + alpha, -2 * cw, 1 - alpha]
    elif kind == "peak":
        b = [1 + alpha * A, -2 * cw, 1 - alpha * A]; a = [1 + alpha / A, -2 * cw, 1 - alpha / A]
    elif kind == "ls":
        sa = 2 * np.sqrt(A) * alpha
        b = [A * ((A + 1) - (A - 1) * cw + sa), 2 * A * ((A - 1) - (A + 1) * cw), A * ((A + 1) - (A - 1) * cw - sa)]
        a = [(A + 1) + (A - 1) * cw + sa, -2 * ((A - 1) + (A + 1) * cw), (A + 1) + (A - 1) * cw - sa]
    elif kind == "hs":
        sa = 2 * np.sqrt(A) * alpha
        b = [A * ((A + 1) + (A - 1) * cw + sa), -2 * A * ((A - 1) + (A + 1) * cw), A * ((A + 1) + (A - 1) * cw - sa)]
        a = [(A + 1) - (A - 1) * cw + sa, 2 * ((A - 1) - (A + 1) * cw), (A + 1) - (A - 1) * cw - sa]
    else:
        raise ValueError(kind)
    b = np.array(b) / a[0]
    a = np.array(a) / a[0]
    return np.concatenate([b, a])[None, :]


def biquad(x: np.ndarray, kind: str, f0: float, q: float = 0.707, gain_db: float = 0.0) -> np.ndarray:
    return signal.sosfilt(_biquad(kind, f0, q, gain_db), x, axis=0)


def lp(x, f0, q=0.707, order=1):
    for _ in range(order):
        x = biquad(x, "lp", f0, q)
    return x


def hp(x, f0, q=0.707, order=1):
    for _ in range(order):
        x = biquad(x, "hp", f0, q)
    return x


def bp(x, f0, q=1.0):
    return biquad(x, "bp", f0, q)


def peak(x, f0, gain_db, q=1.0):
    return biquad(x, "peak", f0, q, gain_db)


def lowshelf(x, f0, gain_db, q=0.707):
    return biquad(x, "ls", f0, q, gain_db)


def highshelf(x, f0, gain_db, q=0.707):
    return biquad(x, "hs", f0, q, gain_db)


def onepole_lp(x, f0):
    a = np.exp(-TAU * f0 / SR)
    return signal.lfilter([1 - a], [1, -a], x, axis=0)


def dcblock(x, f0=12.0):
    return hp(x, f0, 0.6)


def svf_tv(x: np.ndarray, fc: np.ndarray, q: float = 0.8, mode: str = "bp") -> np.ndarray:
    """Time-varying state-variable filter (TPT/Zavalishin). Sample loop: use on short sounds."""
    n = len(x)
    fc = np.broadcast_to(np.asarray(fc, dtype=float), (n,))
    g = np.tan(np.pi * np.clip(fc, 20.0, SR * 0.45) / SR)
    k = 1.0 / q
    a1 = 1.0 / (1.0 + g * (g + k))
    a2 = g * a1
    a3 = g * a2
    out = np.empty(n)
    ic1 = ic2 = 0.0
    xl = x.tolist(); a1l = a1.tolist(); a2l = a2.tolist(); a3l = a3.tolist()
    sel = {"lp": 0, "bp": 1, "hp": 2}[mode]
    for i in range(n):
        v0 = xl[i]
        v3 = v0 - ic2
        v1 = a1l[i] * ic1 + a2l[i] * v3
        v2 = ic2 + a2l[i] * ic1 + a3l[i] * v3
        ic1 = 2 * v1 - ic1
        ic2 = 2 * v2 - ic2
        if sel == 0:
            out[i] = v2
        elif sel == 1:
            out[i] = v1
        else:
            out[i] = v0 - k * v1 - v2
    return out


def spectral_shape(x: np.ndarray, gain_fn, nfft: int = 2048) -> np.ndarray:
    """Time-varying spectral filter: gain_fn(freqs[F], times[T]) -> gains[F, T]."""
    hop = nfft // 4
    f, t, Z = signal.stft(x, SR, nperseg=nfft, noverlap=nfft - hop, boundary="even", padded=True)
    G = gain_fn(f[:, None], t[None, :])
    _, y = signal.istft(Z * G, SR, nperseg=nfft, noverlap=nfft - hop, boundary=True)
    return pad_to(y, len(x))


# ---------------------------------------------------------------------------
# envelopes & oscillators
# ---------------------------------------------------------------------------

def env(points, n: int, curve: float = 0.0) -> np.ndarray:
    """Piecewise envelope from [(t_seconds, value), ...]. curve>0 makes segments exponential-ish."""
    ts = np.array([p[0] for p in points], dtype=float) * SR
    vs = np.array([p[1] for p in points], dtype=float)
    idx = np.arange(n)
    if curve == 0.0:
        return np.interp(idx, ts, vs)
    out = np.empty(n)
    out[:] = vs[-1]
    out[idx < ts[0]] = vs[0]
    for i in range(len(ts) - 1):
        a, b = ts[i], ts[i + 1]
        m = (idx >= a) & (idx < b)
        if not m.any() or b <= a:
            continue
        u = (idx[m] - a) / (b - a)
        u = (1 - np.exp(-curve * u)) / (1 - np.exp(-curve))
        out[m] = vs[i] + (vs[i + 1] - vs[i]) * u
    return out


def adsr(n: int, a: float, d: float, s: float, r: float, hold: float) -> np.ndarray:
    """Attack/decay/sustain level/release with note length hold (seconds)."""
    t = tvec(n)
    e = np.empty(n)
    a = max(a, 1e-4)
    e = np.where(t < a, (t / a) ** 0.8, s + (1 - s) * np.exp(-(t - a) / max(d, 1e-4)))
    rel_start = max(hold, a)
    lvl = s + (1 - s) * np.exp(-(rel_start - a) / max(d, 1e-4)) if rel_start > a else min(1.0, rel_start / a)
    after = t >= rel_start
    e[after] = lvl * np.exp(-(t[after] - rel_start) / max(r, 1e-4) * 3.0)
    return e


def expdecay(n: int, t60: float) -> np.ndarray:
    return np.exp(-6.9078 * tvec(n) / max(t60, 1e-4))


def phase_from_freq(freq: np.ndarray, phase0: float = 0.0) -> np.ndarray:
    """Phase in cycles (not radians)."""
    return phase0 + np.cumsum(freq) / SR


def sine(freq, n=None, phase0=0.0):
    if np.isscalar(freq):
        return np.sin(TAU * (phase0 + freq * tvec(n)))
    return np.sin(TAU * phase_from_freq(freq, phase0))


def _polyblep(t, dt):
    out = np.zeros_like(t)
    m = t < dt
    x = t[m] / dt[m]
    out[m] = x + x - x * x - 1.0
    m = t > 1.0 - dt
    x = (t[m] - 1.0) / dt[m]
    out[m] = x * x + x + x + 1.0
    return out


def saw(freq: np.ndarray, phase0: float = 0.0) -> np.ndarray:
    """Band-limited sawtooth (polyBLEP) from an instantaneous frequency array."""
    dt = np.clip(freq / SR, 1e-7, 0.49)
    ph = np.mod(phase0 + np.cumsum(dt), 1.0)
    return 2.0 * ph - 1.0 - _polyblep(ph, dt)


def square(freq: np.ndarray, phase0: float = 0.0, duty: float = 0.5) -> np.ndarray:
    dt = np.clip(freq / SR, 1e-7, 0.49)
    ph = np.mod(phase0 + np.cumsum(dt), 1.0)
    y = np.where(ph < duty, 1.0, -1.0)
    y += _polyblep(ph, dt)
    y -= _polyblep(np.mod(ph + 1 - duty, 1.0), dt)
    return y


def vibrato(n: int, rate: float, cents: float, r: np.random.Generator, delay: float = 0.0, drift: float = 3.0) -> np.ndarray:
    """Multiplicative frequency factor: periodic vibrato with fade-in plus slow random drift."""
    t = tvec(n)
    rate_mod = rate * (1 + 0.06 * np.sin(TAU * 0.37 * t + r.uniform(0, TAU)))
    ph = np.cumsum(rate_mod) / SR + r.uniform(0, 1)
    fade = np.clip((t - delay) / 0.6, 0, 1) if delay > 0 else 1.0
    v = np.sin(TAU * ph) * cents * fade
    if drift > 0:
        k = max(4, n // 2000)
        pts = r.standard_normal(k + 2)
        d = np.interp(np.linspace(0, k, n), np.arange(k + 2), pts) * drift
        v = v + d
    return 2.0 ** (v / 1200.0)


def smooth_noise(n: int, r: np.random.Generator, rate_hz: float) -> np.ndarray:
    """Band-limited random control signal (~unit std) changing at roughly rate_hz."""
    k = max(4, int(n / SR * rate_hz) + 4)
    pts = r.standard_normal(k)
    x = np.linspace(0, k - 3, n)
    i = np.floor(x).astype(int)
    u = x - i
    p0, p1, p2, p3 = pts[i], pts[i + 1], pts[i + 2], pts[np.minimum(i + 3, k - 1)]
    # Catmull-Rom spline
    return 0.5 * ((2 * p1) + (-p0 + p2) * u + (2 * p0 - 5 * p1 + 4 * p2 - p3) * u * u + (-p0 + 3 * p1 - 3 * p2 + p3) * u ** 3)


# ---------------------------------------------------------------------------
# synthesis helpers
# ---------------------------------------------------------------------------

def modal(n: int, freqs, amps, t60s, r: np.random.Generator | None = None, phases=None, glide=None) -> np.ndarray:
    """Bank of exponentially decaying sinusoids (modal synthesis)."""
    t = tvec(n)
    out = np.zeros(n)
    for i, (f, a, d) in enumerate(zip(freqs, amps, t60s)):
        ph = phases[i] if phases is not None else (r.uniform(0, 1) if r is not None else 0.0)
        if f >= SR * 0.48 or a == 0:
            continue
        m = min(n, int(d * 1.5 * SR) + 1)  # stop once the partial is ~90 dB down
        tt = t[:m]
        if glide is not None:
            fr = f * glide[:m]
            out[:m] += a * np.sin(TAU * phase_from_freq(fr, ph)) * np.exp(-6.9078 * tt / d)
        else:
            out[:m] += a * np.sin(TAU * (f * tt + ph)) * np.exp(-6.9078 * tt / d)
    return out


def karplus(freq: float, dur: float, r: np.random.Generator, decay: float = 0.996, bright: float = 0.5,
            excite: np.ndarray | None = None) -> np.ndarray:
    """Karplus-Strong plucked string, block-vectorised. bright in [0,1] shapes the loop filter."""
    n = ns(dur)
    period = SR / freq
    s = 0.5 + 0.5 * bright  # weight for current tap vs averaging (loop low-pass)
    base = period - (1.0 - s)  # the two-tap average adds (1-s) samples of delay
    D = max(int(np.floor(base)), 2)
    frac = float(np.clip(base - D, 0.0, 1.0))
    y = np.zeros(n + D + 2)
    if excite is None:
        excite = r.uniform(-1, 1, D)
        excite = lp(excite, 1500 + 9000 * bright)
    y[2:2 + len(excite[:D])] = excite[:D]
    # loop: y[k] = decay * ((1-frac)*y[k-D] + frac*y[k-D-1]) smoothed with brightness
    w0 = (1 - frac)
    w1 = frac
    start = D + 2
    k = start
    total = len(y)
    while k < total:
        e = min(k + D, total)
        idx = np.arange(k, e)
        a = y[idx - D]
        b = y[idx - D - 1]
        c = y[idx - D - 2]
        cur = w0 * a + w1 * b
        prev = w0 * b + w1 * c
        y[k:e] = decay * (s * cur + (1 - s) * prev)
        k = e
    return y[2:2 + n]


def fm(n: int, fc, ratio, index_env, r=None, fb=0.0):
    """Two-operator FM: carrier fc, modulator fc*ratio, index envelope (array)."""
    t = tvec(n)
    fc_arr = np.broadcast_to(np.asarray(fc, float), (n,))
    pc = phase_from_freq(fc_arr)
    pm = phase_from_freq(fc_arr * ratio)
    mod = np.sin(TAU * pm)
    return np.sin(TAU * pc + index_env * mod)


# ---------------------------------------------------------------------------
# reverb (synthesised impulse response, convolution)
# ---------------------------------------------------------------------------

@functools.lru_cache(maxsize=16)
def make_ir(rt60: float = 2.5, rt60_hf: float = 1.0, length: float | None = None, predelay: float = 0.02,
            er_ms: float = 60.0, er_gain: float = 0.5, hf_cut: float = 9000.0, seed: int = 7,
            diffusion_ms: float = 25.0) -> np.ndarray:
    """Stereo impulse response: decorrelated noise with frequency-dependent exponential decay
    (Jot-style per-band RT60), a diffusion build-up and sparse early reflections."""
    r = rng(seed)
    if length is None:
        length = min(8.0, rt60 * 1.25 + predelay + 0.1)
    n = ns(length)
    chans = []
    for ch in range(2):
        x = r.standard_normal(n)
        nfft = 1024
        hop = nfft // 4

        def gain(f, t):
            lf = np.log2(np.maximum(f, 50.0) / 250.0) / np.log2(8000.0 / 250.0)
            rt = rt60 * (rt60_hf / rt60) ** np.clip(lf, 0.0, 1.0)
            g = 10.0 ** (-3.0 * t / rt)
            g = g * (1.0 / (1.0 + (f / hf_cut) ** 4))
            g = g * (f > 25.0)
            return g

        y = spectral_shape(x, gain, nfft)
        t = tvec(n)
        y *= 1.0 - np.exp(-t / (diffusion_ms / 1000.0))
        # early reflections
        er = np.zeros(n)
        k = 14
        times = np.sort(r.uniform(0.004, er_ms / 1000.0, k))
        for tt in times:
            i = ns(tt)
            if i < n:
                er[i] += r.choice([-1, 1]) * (1.0 - tt / (er_ms / 1000.0 * 1.3)) * r.uniform(0.4, 1.0)
        er = lp(er, 6000)
        y = y / (np.sqrt(np.sum(y ** 2)) + 1e-12)
        er = er / (np.sqrt(np.sum(er ** 2)) + 1e-12) * er_gain
        full = y + er
        pd = ns(predelay)
        full = np.concatenate([np.zeros(pd), full])[:n]
        chans.append(full)
    ir = np.stack(chans, axis=1)
    ir /= np.sqrt(np.sum(ir ** 2) / 2.0)
    return ir


def reverb(x: np.ndarray, wet: float = 0.25, dry: float = 1.0, ir: np.ndarray | None = None,
           tail: bool = True, **irkw) -> np.ndarray:
    """Convolution reverb on a mono or stereo signal. Output length grows by the IR if tail."""
    if ir is None:
        ir = make_ir(**irkw)
    x = stereo(x)
    n = len(x) + (len(ir) if tail else 0)
    out = np.zeros((n, 2))
    out[: len(x)] += x * dry
    # true stereo with mild cross-feed
    wl = signal.oaconvolve(x[:, 0] * 0.8 + x[:, 1] * 0.2, ir[:, 0])
    wr = signal.oaconvolve(x[:, 1] * 0.8 + x[:, 0] * 0.2, ir[:, 1])
    out[:, 0] += pad_to(wl, n) * wet
    out[:, 1] += pad_to(wr, n) * wet
    return out


# ---------------------------------------------------------------------------
# dynamics / mastering
# ---------------------------------------------------------------------------

def softclip(x: np.ndarray, drive: float = 1.0) -> np.ndarray:
    """tanh saturation with unity small-signal gain (output saturates at 1/drive)."""
    return np.tanh(x * drive) / drive


def softknee(x: np.ndarray, knee: float = 0.75) -> np.ndarray:
    """Transparent below knee, smooth tanh shoulder above it (output stays < 1)."""
    a = np.abs(x)
    over = a > knee
    y = x.copy()
    h = 1.0 - knee
    y[over] = np.sign(x[over]) * (knee + h * np.tanh((a[over] - knee) / h))
    return y


def limiter(x: np.ndarray, ceiling_db: float = -1.0, lookahead_ms: float = 4.0, release_ms: float = 120.0,
            preroll: np.ndarray | None = None) -> np.ndarray:
    """Look-ahead brickwall-ish peak limiter (linked stereo). preroll lets loops be limited circularly."""
    x = stereo(x)
    pre = 0
    if preroll is not None:
        pre = len(preroll)
        x = np.concatenate([stereo(preroll), x])
    ceil = db(ceiling_db)
    pk = np.max(np.abs(x), axis=1)
    g = np.minimum(1.0, ceil / np.maximum(pk, 1e-12))
    la = max(1, ns(lookahead_ms / 1000.0))
    # hold minimum over the look-ahead window (window ends at the current sample + la)
    gm = minimum_filter1d(g, size=2 * la + 1, mode="nearest")
    gs = uniform_filter1d(gm, size=la, mode="nearest")
    gs = np.minimum(gs, gm)
    a = np.exp(-1.0 / (release_ms / 1000.0 * SR))
    rel = signal.lfilter([1 - a], [1, -a], gs, zi=[gs[0] * a])[0]
    gfin = np.minimum(gs, rel)
    gfin = np.minimum(gfin, g)  # guarantee
    y = x * gfin[:, None]
    return y[pre:]


def compress(x: np.ndarray, thresh_db: float = -18.0, ratio: float = 3.0, attack_ms: float = 10.0,
             release_ms: float = 150.0, makeup_db: float = 0.0) -> np.ndarray:
    x2 = stereo(x)
    lvl = np.sqrt(uniform_filter1d(np.mean(x2 ** 2, axis=1), size=ns(attack_ms / 1000.0), mode="nearest")) + 1e-9
    ldb = 20 * np.log10(lvl)
    over = np.maximum(0.0, ldb - thresh_db)
    gr_db = -over * (1 - 1 / ratio)
    a = np.exp(-1.0 / (release_ms / 1000.0 * SR))
    gr_s = signal.lfilter([1 - a], [1, -a], gr_db)
    gr = 10 ** ((np.minimum(gr_db, gr_s) + makeup_db) / 20.0)
    out = x2 * gr[:, None]
    return out if x.ndim == 2 else out[:, 0]


def peak_db(x: np.ndarray) -> float:
    return to_db(np.max(np.abs(x)))


def rms_db(x: np.ndarray) -> float:
    return to_db(np.sqrt(np.mean(x ** 2)))


def loud_rms_db(x: np.ndarray, win: float = 0.05) -> float:
    """RMS of the loudest window (for consistent short-SFX normalisation)."""
    m = np.mean(stereo(x) ** 2, axis=1)
    w = max(1, ns(win))
    if len(m) <= w:
        return to_db(np.sqrt(np.mean(m)))
    s = uniform_filter1d(m, size=w, mode="constant")
    return to_db(np.sqrt(np.max(s)))


def normalize_peak(x: np.ndarray, target_db: float = -1.0) -> np.ndarray:
    return x * (db(target_db) / (np.max(np.abs(x)) + 1e-12))


def fade(x: np.ndarray, fin: float = 0.0, fout: float = 0.0) -> np.ndarray:
    x = x.copy()
    n = len(x)
    if fin > 0:
        k = min(n, ns(fin))
        r = np.sin(np.linspace(0, np.pi / 2, k)) ** 2
        x[:k] *= r if x.ndim == 1 else r[:, None]
    if fout > 0:
        k = min(n, ns(fout))
        r = np.cos(np.linspace(0, np.pi / 2, k)) ** 2
        x[n - k:] *= r if x.ndim == 1 else r[:, None]
    return x


def trim_tail(x: np.ndarray, thresh_db: float = -70.0, fade_s: float = 0.05) -> np.ndarray:
    """Cut trailing silence below thresh (relative to peak) and fade the end."""
    pk = np.max(np.abs(x)) + 1e-12
    a = np.max(np.abs(stereo(x)), axis=1) / pk
    idx = np.nonzero(a > db(thresh_db))[0]
    end = (idx[-1] + ns(fade_s)) if len(idx) else len(x)
    y = x[: min(len(x), end)]
    return fade(y, 0.0, fade_s)


def circular(x: np.ndarray, fn, pre_s: float = 2.0) -> np.ndarray:
    """Apply a stateful process (filter, compressor, look-ahead limiter...) to a loop as if it had been
    playing forever: the loop's end is fed in before it and its start after it, then cut back out."""
    k = min(len(x), ns(pre_s))
    y = fn(np.concatenate([x[-k:], x, x[:k]]))
    return y[k:k + len(x)]


def loop_wrap(x: np.ndarray, loop_len: int) -> np.ndarray:
    """Fold everything after loop_len back onto the start so the file loops seamlessly."""
    x = stereo(x)
    out = x[:loop_len].copy()
    tail = x[loop_len:]
    k = 0
    while k < len(tail):
        seg = tail[k:k + loop_len]
        out[: len(seg)] += seg
        k += loop_len
    return out


# ---------------------------------------------------------------------------
# I/O
# ---------------------------------------------------------------------------

def write_ogg(path: str, x: np.ndarray, quality: float = 5.0) -> None:
    os.makedirs(os.path.dirname(path), exist_ok=True)
    x = stereo(x).astype(np.float32)
    x = np.clip(x, -1.0, 1.0)
    fd, tmp = tempfile.mkstemp(suffix=".wav")
    os.close(fd)
    try:
        wavfile.write(tmp, SR, x)
        subprocess.run(
            ["ffmpeg", "-y", "-loglevel", "error", "-i", tmp, "-c:a", "libvorbis", "-q:a", str(quality),
             "-fflags", "+bitexact", "-flags:a", "+bitexact", "-map_metadata", "-1", path],
            check=True,
        )
    finally:
        os.unlink(tmp)


def read_audio(path: str) -> np.ndarray:
    """Decode any audio file to float stereo via ffmpeg (for analysis)."""
    p = subprocess.run(["ffmpeg", "-loglevel", "error", "-i", path, "-f", "f32le", "-ac", "2", "-ar", str(SR), "-"],
                       check=True, capture_output=True)
    return np.frombuffer(p.stdout, dtype=np.float32).reshape(-1, 2).astype(np.float64)
