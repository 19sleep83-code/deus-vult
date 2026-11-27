"""Music cues and jingles for Deus vult. Each function returns a finished stereo array.

Modal harmony throughout (Dorian / Aeolian / Phrygian / Mixolydian); the main theme
(THEME, D Dorian) appears in the title, battle, overworld and victory cues.
"""
from __future__ import annotations

import numpy as np

import instruments as I
from dsp import SR, lp, hp, peak, lowshelf, highshelf, ns, stereo, db, fm, tvec, expdecay, white, bp, pan, softclip, TAU
from score import Song, nn, notes

# chord voicings: name -> (bass note, upper voices)
CH = {
    "Dm": ("D2", "D3 A3 F4"), "C": ("C2", "C3 G3 E4"), "G": ("G1", "D3 B3 G4"), "G/D": ("D2", "D3 B3 G4"),
    "F": ("F1", "C3 A3 F4"), "Bb": ("Bb1", "F3 D4 Bb4"), "Am": ("A1", "E3 C4 A4"), "A5": ("A1", "E3 A3 E4"),
    "Gm": ("G1", "D3 Bb3 G4"), "Em": ("E2", "E3 B3 G4"), "D5": ("D2", "A2 D3 A3 D4"), "C/D": ("D2", "C3 G3 E4"),
    "E5": ("E2", "B2 E3 B3"), "Cm": ("C2", "C3 G3 Eb4"), "Db": ("Db2", "Db3 Ab3 F4"), "Ab": ("Ab1", "Eb3 C4 Ab4"),
    "Fm": ("F1", "C3 Ab3 F4"), "Eb": ("Eb2", "Bb2 G3 Eb4"), "Gb": ("Gb1", "Db3 Bb3 Gb4"), "D": ("D2", "A2 F#3 D4"),
    "Dsus": ("D2", "A2 G3 D4"),
}


def bass(ch):
    return nn(CH[ch][0])


def upper(ch, shift=0):
    return [m + shift for m in notes(CH[ch][1])]


# The main theme of the game (D Dorian, 8 bars of 4/4)
THEME = ("D4:2 A4:1 G4:.5 F4:.5 | E4:1.5 F4:.5 G4:1 C4:1 | D4:1 F4:1 A4:1 C5:1 | B4:3 A4:1 | "
         "D5:2 C5:1 A4:1 | C5:1.5 A4:.5 G4:1 F4:1 | E4:1 G4:1 F4:1 E4:1 | D4:4")


def arp(song: Song, track: str, beat: float, ch: str, beats: float, step: float = 0.5, vel: float = 0.5,
        kind: str = "harp", shift: int = 12, pattern=(0, 1, 2, 3, 2, 1), up_oct: int = 0):
    """Harp/lute arpeggio over a chord (root, fifth, octave, tenth ...)."""
    tones = sorted(set([bass(ch) + 12 + up_oct] + [m + up_oct for m in upper(ch)]))
    seq = [tones[i % len(tones)] + 12 * (i // len(tones)) for i in range(6)]
    k = 0
    t = 0.0
    while t < beats - 1e-6:
        m = seq[pattern[k % len(pattern)]]
        v = vel * (1.1 if k % len(pattern) == 0 else 1.0) * song.r.uniform(0.85, 1.05)
        song.place(track, beat + t, I.pluck(m, v, song.r, kind=kind), jitter=0.006)
        t += step
        k += 1


def pad(song: Song, track: str, beat: float, ch: str, beats: float, fn, vel: float, shift: int = 0, **kw):
    song.chord(track, beat, beats, upper(ch, shift), fn, vel, **kw)


def low(song: Song, track: str, beat: float, ch: str, beats: float, vel: float, octave: bool = True, **kw):
    ms = [bass(ch) + 12] + ([bass(ch)] if octave else [])
    song.chord(track, beat, beats, ms, I.strings, vel, **kw)


def anvil(vel: float, r, f0: float = 610.0) -> np.ndarray:
    """Forge clang: inharmonic FM + modal plate ring."""
    n = ns(2.5)
    t = tvec(n)
    idx = 6.0 * np.exp(-t / 0.05) + 0.8
    x = fm(n, f0, 1.414, idx) * expdecay(n, 1.6)
    from dsp import modal
    x += modal(n, [f0 * q for q in (1.0, 2.32, 3.87, 5.1, 6.7)], [0.6, 0.5, 0.35, 0.2, 0.15],
               [2.0, 1.2, 0.8, 0.5, 0.35], r)
    x += bp(white(n, r), 3000, 0.8) * np.exp(-t / 0.01) * 0.8
    x = hp(x, 200)
    return pan(x, 0.25) * vel * 0.25


def chant(midi, dur, vel, r, vowel="a"):
    """Short accented male-choir syllable (orc war chant)."""
    return I.choir(midi, dur, vel, r, vowel=vowel, voices=7, attack=0.03, release=0.18, section="bass",
                   vib_cents=6.0, breath=0.12, spread=0.8)


# ---------------------------------------------------------------------------
# TITLE  – D Dorian, 66 bpm, solemn & heroic, main theme on horn then tutti
# ---------------------------------------------------------------------------

def title():
    s = Song("title", 66, 24)
    s.track("low", 0.5, 0.35)
    s.track("mid", 0.45, 0.45)
    s.track("vln", 0.6, 0.5)
    s.track("choir", 0.62, 0.6)
    s.track("horn", 0.8, 0.4)
    s.track("tbn", 0.65, 0.35)
    s.track("harp", 0.95, 0.45)
    s.track("timp", 1.1, 0.3)
    s.track("perc", 0.85, 0.35)

    B = s.bar
    intro = ["Dm", "C/D", "G/D", "Dm"]
    A = ["Dm", "C", "Dm", "G", "Dm", "F", "C", "Dm"]
    A2 = ["Dm", "C", "F", "G", "Bb", "F", "C", "D5"]
    outro = ["Dm", "C", "G/D", "Dm"]

    # D pedal spanning outro bars 22-23 and intro bars 0-3 (crosses the loop point)
    for m in (nn("D2"), nn("D3")):
        s.place("low", B(22), I.strings(m, 6 * 4 * s.spb, 0.5, s.r, attack=1.5, release=2.0, bright=0.3, voices=6))
    # intro: choir + harp
    for i, ch in enumerate(intro):
        pad(s, "choir", B(i), ch, 4, I.choir, 0.32 + 0.05 * i, vowel="u" if i < 2 else "a", attack=1.2, release=1.5)
        arp(s, "harp", B(i), ch, 4, step=0.5, vel=0.42)
    s.place("timp", B(3), I.timp_roll(nn("D2"), 4 * s.spb, 0.15, 0.8, s.r))
    s.place("perc", B(3) + 1, I.swell(3 * s.spb, 0.5, s.r))

    # A: horn solo theme over strings & harp
    for i, ch in enumerate(A):
        b = B(4 + i)
        low(s, "low", b, ch, 4, 0.55, attack=0.5, release=0.8, bright=0.35)
        pad(s, "mid", b, ch, 4, I.strings, 0.42, attack=0.6, release=0.9, bright=0.35, voices=4)
        pad(s, "choir", b, ch, 4, I.choir, 0.22, vowel="o", attack=0.9, release=1.2)
        arp(s, "harp", b, ch, 4, step=1.0 if i % 2 else 0.5, vel=0.36)
    s.place("timp", B(4), I.timpani(nn("D2"), 0.9, s.r))
    s.seq("horn", THEME, B(4), I.brass, vel=0.72, legato=0.98, kind="horn", pos=-0.2)

    # A2: tutti
    s.place("perc", B(12), I.tamtam(0.5, s.r))
    s.place("perc", B(12), I.impact(0.6, s.r))
    for i, ch in enumerate(A2):
        b = B(12 + i)
        low(s, "low", b, ch, 4, 0.75, attack=0.25, release=0.8, bright=0.45, style="marc")
        pad(s, "mid", b, ch, 4, I.strings, 0.6, attack=0.3, release=0.9, bright=0.45, voices=5, pos=0.25)
        pad(s, "choir", b, ch, 4, I.choir, 0.42, vowel="a", attack=0.5, release=1.4)
        arp(s, "harp", b, ch, 4, step=0.5, vel=0.3, up_oct=12)
        root = bass(ch) + 12 if bass(ch) < nn("D2") else bass(ch)
        s.hit("timp", b, I.timpani(root, 0.95, s.r))
        s.hit("timp", b + 2.5, I.timpani(root, 0.55, s.r))
        s.hit("timp", b + 3, I.timpani(root, 0.7, s.r))
        s.hit("perc", b, I.big_drum(0.6, s.r, f0=48, decay=1.6))
        s.hit("perc", b + 2, I.big_drum(0.35, s.r, f0=52, decay=1.0))
    s.place("perc", B(15) + 1, I.swell(3 * s.spb, 0.45, s.r))
    s.seq("horn", THEME, B(12), I.brass, vel=0.88, legato=0.98, kind="horn", pos=-0.25, voices=3)
    s.seq("tbn", THEME, B(12), I.brass, vel=0.75, legato=0.98, kind="trombone", transpose=-12, pos=0.3, voices=2)
    s.seq("vln", THEME, B(12), I.strings, vel=0.62, legato=1.02, transpose=12, pos=-0.45, voices=6,
          attack=0.12, release=0.5, bright=0.5)
    # final open-fifth swell
    s.place("perc", B(19), I.tamtam(0.35, s.r))

    # outro: choir + harp + horn echo, settling into the D pedal
    for i, ch in enumerate(outro):
        b = B(20 + i)
        if i < 2:
            low(s, "low", b, ch, 4, 0.45, attack=0.8, release=1.5, bright=0.3)
        pad(s, "choir", b, ch, 4, I.choir, 0.36 - 0.04 * i, vowel="o", attack=1.0, release=1.6)
        pad(s, "mid", b, ch, 4, I.strings, 0.34 - 0.04 * i, attack=0.9, release=1.4, bright=0.3, voices=4)
        arp(s, "harp", b, ch, 4, step=0.5, vel=0.36 - 0.03 * i)
    s.seq("horn", "D4:2 A4:1 G4:.5 F4:.5 | E4:4", B(20), I.brass, vel=0.5, kind="horn", pos=-0.2)
    s.seq("horn", "D4:2 F4:1 E4:1 | D4:4", B(22), I.brass, vel=0.4, kind="horn", pos=-0.2)

    return s.render(dict(rt60=3.3, rt60_hf=1.3, predelay=0.03, er_ms=70, seed=11), target_rms_db=-18.5)


# ---------------------------------------------------------------------------
# PROLOGUE – E Phrygian, 112 bpm, the fortress burns: ostinato, war drums, low horns
# ---------------------------------------------------------------------------

def _war_groove(s: Song, b: float, intensity: float, fill: bool = False):
    """One 4/4 bar of war drums."""
    r = s.r
    s.hit("drums", b, I.big_drum(0.95 * intensity, r, f0=50, decay=1.2))
    s.hit("drums", b + 1.5, I.big_drum(0.6 * intensity, r, f0=55, decay=0.8))
    s.hit("drums", b + 2, I.big_drum(0.85 * intensity, r, f0=50, decay=1.0))
    if intensity > 0.6:
        s.hit("drums", b + 3.5, I.big_drum(0.5 * intensity, r, f0=58, decay=0.7))
        for k in range(8):
            acc = 1.0 if k % 4 == 0 else 0.6 if k % 2 == 0 else 0.4
            s.hit("frame", b + k * 0.5, I.frame_drum(acc * intensity, r, f0=110, pos=-0.3, muted=k % 2 == 1))
    if intensity > 0.8:
        s.hit("snare", b + 1, I.tabor_snare(0.7, r, pos=0.25))
        s.hit("snare", b + 3, I.tabor_snare(0.75, r, pos=0.25))
    if fill:
        for k in range(8):
            s.hit("snare", b + 2 + k * 0.25, I.tabor_snare(0.35 + 0.08 * k, r, pos=0.25))


def _ostinato(s: Song, b: float, root: int, vel: float, flat2: bool = False):
    pat = [0, 0, 12, 0, 0, 12, 1 if flat2 else 0, 0]
    accents = [1.0, 0.6, 0.8, 1.0, 0.6, 0.8, 0.9, 0.7]
    for k, (iv, a) in enumerate(zip(pat, accents)):
        x = I.strings(root + iv, 0.22, vel * a, s.r, style="spic", voices=5, bright=0.5)
        s.place("ost", b + k * 0.5, x, jitter=0.004)
        if iv == 0:
            s.place("ost", b + k * 0.5, I.strings(root - 12, 0.22, vel * a * 0.7, s.r, style="spic", voices=3,
                                                     bright=0.35, pos=0.35), jitter=0.004)


def prologue():
    s = Song("prologue", 112, 32)
    s.track("ost", 0.75, 0.25)
    s.track("low", 0.45, 0.3)
    s.track("hi", 0.32, 0.45)
    s.track("choir", 0.6, 0.55)
    s.track("horn", 0.85, 0.35)
    s.track("tbn", 0.7, 0.3)
    s.track("drums", 1.15, 0.22)
    s.track("frame", 0.8, 0.2)
    s.track("snare", 1.0, 0.25)
    s.track("timp", 0.95, 0.25)
    s.track("fx", 0.5, 0.4)
    B = s.bar
    E2 = nn("E2")

    # section 0: drums + ostinato (bars 0-3)
    for i in range(4):
        _war_groove(s, B(i), 0.55 + 0.1 * i)
        _ostinato(s, B(i), E2, 0.5 + 0.06 * i, flat2=(i % 2 == 1))
    s.chord("choir", B(0), 16, [nn("E2"), nn("B2")], I.choir, 0.3, vowel="u", attack=2.0, release=2.0, section="bass")

    progA = ["Em", "Dm", "C", "Em", "F", "C", "Dm", "Em"]
    motif = ("E3:1.5 F3:.5 E3:2 | D3:1 C3:1 D3:2 | E3:1.5 F3:.5 G3:1 F3:1 | E3:4 | "
             "A3:1.5 G3:.5 F3:2 | E3:1 D3:1 C3:2 | D3:1.5 E3:.5 F3:1 D3:1 | E3:4")
    roots = {"Em": nn("E2"), "Dm": nn("D2"), "C": nn("C2"), "F": nn("F2"), "Am": nn("A1"), "G": nn("G1"),
             "E5": nn("E2")}
    # section A (bars 4-11): low horn motif
    for i, ch in enumerate(progA):
        b = B(4 + i)
        _war_groove(s, b, 0.75, fill=(i == 7))
        _ostinato(s, b, roots[ch], 0.62, flat2=(ch == "Em"))
        low(s, "low", b, ch, 4, 0.45, attack=0.4, bright=0.3)
        s.chord("choir", b, 4, upper(ch, -12)[:2], I.choir, 0.25, vowel="o", attack=0.8, release=1.0)
    s.seq("horn", motif, B(4), I.brass, vel=0.75, kind="horn", pos=-0.2, voices=3)
    s.seq("tbn", motif, B(4), I.brass, vel=0.55, kind="trombone", transpose=-12, pos=0.3)

    # section B (bars 12-19): adds high tremolo strings & choir, motif up an octave
    for i, ch in enumerate(progA):
        b = B(12 + i)
        _war_groove(s, b, 0.9, fill=(i == 7))
        _ostinato(s, b, roots[ch], 0.7, flat2=(ch == "Em"))
        low(s, "low", b, ch, 4, 0.55, attack=0.3, bright=0.35)
        pad(s, "hi", b, ch, 4, I.strings, 0.45, shift=12, style="trem", bright=0.5, voices=5)
        pad(s, "choir", b, ch, 4, I.choir, 0.36, vowel="a", attack=0.5, release=1.0)
        s.hit("timp", b, I.timpani(roots[ch] + 12 if roots[ch] < nn("D2") else roots[ch], 0.85, s.r))
    s.seq("horn", motif, B(12), I.brass, vel=0.85, kind="horn", transpose=12, pos=-0.2, voices=3)
    s.seq("tbn", motif, B(12), I.brass, vel=0.75, kind="trombone", pos=0.3, voices=2)
    s.place("fx", B(11) + 1, I.swell(3 * s.spb, 0.7, s.r))
    s.place("fx", B(12), I.tamtam(0.45, s.r))

    # section C (bars 20-27): climax, theme fragment in Phrygian
    progC = ["Am", "F", "G", "Em", "Am", "F", "G", "E5"]
    climb = ("A3:2 E4:1 D4:.5 C4:.5 | A3:1.5 C4:.5 D4:1 F4:1 | G4:2 F4:1 D4:1 | E4:4 | "
             "A4:2 G4:1 E4:1 | F4:1.5 E4:.5 D4:1 C4:1 | D4:1 G4:1 F4:1 D4:1 | E4:4")
    for i, ch in enumerate(progC):
        b = B(20 + i)
        _war_groove(s, b, 1.0, fill=(i == 3))
        _ostinato(s, b, roots[ch] if roots[ch] >= nn("C2") else roots[ch] + 12, 0.75)
        low(s, "low", b, ch, 4, 0.65, attack=0.15, bright=0.45, style="marc")
        pad(s, "hi", b, ch, 4, I.strings, 0.5, shift=12, style="trem", bright=0.55, voices=5)
        pad(s, "choir", b, ch, 4, I.choir, 0.45, vowel="a", attack=0.3, release=1.0)
        tr = roots[ch] + 12 if roots[ch] < nn("D2") else roots[ch]
        s.hit("timp", b, I.timpani(tr, 0.95, s.r))
        s.hit("timp", b + 3, I.timpani(tr, 0.6, s.r))
        s.hit("timp", b + 3.5, I.timpani(tr, 0.75, s.r))
    s.seq("horn", climb, B(20), I.brass, vel=0.95, kind="horn", pos=-0.2, voices=3, accent=1.1)
    s.seq("tbn", climb, B(20), I.brass, vel=0.85, kind="trombone", transpose=-12, pos=0.3, voices=2)
    s.seq("hi", climb, B(20), I.strings, vel=0.45, transpose=12, attack=0.08, bright=0.55, voices=6, pos=-0.4)
    s.place("fx", B(20), I.impact(0.8, s.r))
    s.place("fx", B(20), I.tamtam(0.5, s.r))

    # section D (bars 28-31): pull back to drums & ostinato, rising swell into the loop
    for i in range(4):
        b = B(28 + i)
        _war_groove(s, b, 0.6 + 0.08 * i, fill=(i == 3))
        _ostinato(s, b, E2, 0.55 + 0.04 * i, flat2=True)
    s.chord("choir", B(28), 16, [nn("E2"), nn("B2")], I.choir, 0.3, vowel="u", attack=1.0, release=2.0, section="bass")
    s.chord("hi", B(28), 16, [nn("E5"), nn("F5")], I.strings, 0.22, style="trem", attack=3.0, release=1.0, bright=0.4)
    s.place("timp", B(31), I.timp_roll(nn("E2"), 4 * s.spb, 0.2, 0.75, s.r))
    s.place("fx", B(30), I.swell(8 * s.spb, 0.6, s.r))

    return s.render(dict(rt60=2.2, rt60_hf=0.9, predelay=0.02, er_ms=50, seed=12), target_rms_db=-16.5)


# ---------------------------------------------------------------------------
# SAD – A Aeolian, 3/4, 54 bpm: lament for the dying commander
# ---------------------------------------------------------------------------

def sad():
    s = Song("sad", 54, 28, beats_per_bar=3)
    s.track("low", 0.48, 0.45)
    s.track("pad", 0.5, 0.55)
    s.track("mel", 0.62, 0.55)
    s.track("choir", 0.5, 0.65)
    s.track("harp", 1.0, 0.5)
    s.track("fx", 1.0, 0.6)
    B = s.bar
    MA = "A4:2 C5:1 | A4:1 G4:1 F4:1 | E4:2 G4:1 | D4:3 | A4:2 B4:1 | C5:1.5 D5:.5 C5:1 | B4:1 A4:1 G4:1 | A4:3"
    MB = "C5:2 E5:1 | D5:1 C5:1 G4:1 | A4:1.5 C5:.5 D5:1 | E5:3 | F5:2 E5:1 | D5:1 C5:1 A4:1 | B4:2 G4:1 | A4:3"
    PA = ["Am", "F", "C", "G", "Am", "Dm", "Em", "Am"]
    PB = ["Am", "C", "Dm", "Am", "F", "Dm", "Em", "Am"]
    CHS = {"Dm": ("D2", "D3 F3 A3"), "Em": ("E2", "E3 G3 B3")}

    def up(ch):
        if ch in CHS:
            return notes(CHS[ch][1])
        return [m - 12 if m > nn("C4") else m for m in upper(ch)]

    def harp_bar(b, ch, vel, high=False):
        root = bass(ch) + 12
        if root < nn("D2"):
            root += 12
        tones = [root, root + 7, root + 12, up(ch)[1] + 12, root + 12, root + 7]
        if high:
            tones = [t + 12 for t in tones]
        for k, m in enumerate(tones):
            s.place("harp", b + k * 0.5, I.pluck(m, vel * (1.15 if k == 0 else 1.0) * s.r.uniform(0.85, 1.05), s.r),
                    jitter=0.01)

    # intro 0-3 (A pedal crossing the loop from bar 26)
    s.place("low", B(26), I.strings(nn("A2"), 6 * 3 * s.spb, 0.42, s.r, attack=2.5, release=2.5, bright=0.25, voices=6))
    s.place("low", B(26), I.strings(nn("A1"), 6 * 3 * s.spb, 0.35, s.r, attack=2.5, release=2.5, bright=0.2, voices=4))
    for i, ch in enumerate(["Am", "F", "Am", "Em"]):
        harp_bar(B(i), ch, 0.42)
        s.chord("choir", B(i), 3, up(ch), I.choir, 0.24, vowel="u", attack=1.2, release=1.6)

    # A (4-11): strings melody
    for i, ch in enumerate(PA):
        b = B(4 + i)
        harp_bar(b, ch, 0.36)
        s.chord("low", b, 3, [bass(ch) + 12, bass(ch)], I.strings, 0.42, attack=0.7, release=1.2, bright=0.25)
        s.chord("pad", b, 3, up(ch), I.strings, 0.3, attack=0.9, release=1.3, bright=0.28, voices=4)
    s.seq("mel", MA, B(4), I.strings, vel=0.6, legato=1.04, voices=4, vib_cents=13, attack=0.35, release=0.9,
          bright=0.42, pos=-0.3, transpose=-12)

    # B (12-19): melody up an octave with soprano choir
    for i, ch in enumerate(PB):
        b = B(12 + i)
        harp_bar(b, ch, 0.3, high=(i % 2 == 1))
        s.chord("low", b, 3, [bass(ch) + 12, bass(ch)], I.strings, 0.48, attack=0.6, release=1.2, bright=0.3)
        s.chord("pad", b, 3, up(ch), I.strings, 0.36, attack=0.8, release=1.3, bright=0.32, voices=4)
        s.chord("choir", b, 3, up(ch), I.choir, 0.26, vowel="o", attack=1.0, release=1.4)
    s.seq("mel", MB, B(12), I.strings, vel=0.6, legato=1.04, voices=6, vib_cents=12, attack=0.3, release=1.0,
          bright=0.45, pos=-0.35)
    s.seq("choir", MB, B(12), I.choir, vel=0.3, vowel="a", attack=0.35, release=0.8, section="soprano", voices=5)
    s.place("fx", B(15), I.tamtam(0.2, s.r, f0=55))

    # A' (20-27): choir carries the melody, harp counterline, fading towards the pedal
    for i, ch in enumerate(PA):
        b = B(20 + i)
        harp_bar(b, ch, 0.34 - 0.015 * i)
        if i < 6:
            s.chord("low", b, 3, [bass(ch) + 12, bass(ch)], I.strings, 0.42 - 0.03 * i, attack=0.8, release=1.4,
                    bright=0.25)
        s.chord("pad", b, 3, up(ch), I.strings, 0.3 - 0.02 * i, attack=1.0, release=1.4, bright=0.26, voices=4)
    s.seq("choir", MA, B(20), I.choir, vel=0.42, vowel="o", attack=0.4, release=1.0, section="alto", voices=6,
          vel_fn=lambda bt: 1.0 - 0.3 * max(0.0, (bt - B(24)) / B(4)))
    s.seq("mel", "E4:3 | F4:3 | G4:3 | B3:3 | C4:3 | A3:3 | B3:3 | C4:3", B(20), I.strings, vel=0.35, voices=4,
          attack=0.8, release=1.2, bright=0.3, pos=0.35)

    return s.render(dict(rt60=3.8, rt60_hf=1.4, predelay=0.035, er_ms=80, seed=13), target_rms_db=-20.5)


# ---------------------------------------------------------------------------
# BATTLE – D Aeolian, 144 bpm, driving combat
# ---------------------------------------------------------------------------

def _battle_drums(s: Song, b: float, inten: float, fill: bool = False):
    r = s.r
    s.hit("drums", b, I.big_drum(0.95 * inten, r, f0=52, decay=0.9))
    s.hit("drums", b + 0.75, I.big_drum(0.45 * inten, r, f0=60, decay=0.5))
    s.hit("drums", b + 1.5, I.big_drum(0.7 * inten, r, f0=56, decay=0.6))
    s.hit("drums", b + 2, I.big_drum(0.85 * inten, r, f0=52, decay=0.8))
    s.hit("drums", b + 3, I.big_drum(0.55 * inten, r, f0=64, decay=0.5))
    s.hit("drums", b + 3.5, I.big_drum(0.6 * inten, r, f0=60, decay=0.5))
    for k in range(8):
        acc = [1.0, 0.45, 0.7, 0.5, 0.9, 0.45, 0.7, 0.55][k]
        s.hit("frame", b + k * 0.5, I.frame_drum(acc * inten, r, f0=120, pos=-0.35, muted=(k % 2 == 1)))
    s.hit("snare", b + 1, I.tabor_snare(0.75 * inten, r, pos=0.3))
    s.hit("snare", b + 3, I.tabor_snare(0.8 * inten, r, pos=0.3))
    if fill:
        for k in range(8):
            s.hit("snare", b + 2 + k * 0.25, I.tabor_snare((0.4 + 0.07 * k) * inten, r, pos=0.3))
            if k % 2 == 0:
                s.hit("drums", b + 2 + k * 0.25, I.big_drum((0.5 + 0.1 * k) * inten, r, f0=70 - 3 * k, decay=0.4))


def _battle_ost(s: Song, b: float, root: int, vel: float):
    pat = [0, 0, 12, 0, 0, 12, 0, 7]
    acc = [1.0, 0.55, 0.8, 0.95, 0.55, 0.8, 0.6, 0.75]
    for k in range(8):
        s.place("ost", b + k * 0.5, I.strings(root + pat[k], 0.18, vel * acc[k], s.r, style="spic", voices=5,
                                                bright=0.55), jitter=0.003)
        if k in (0, 3, 6):
            s.place("ost", b + k * 0.5, I.strings(root - 12, 0.2, vel * acc[k] * 0.8, s.r, style="spic",
                                                    voices=3, bright=0.35, pos=0.35), jitter=0.003)


def battle():
    s = Song("battle", 144, 48)
    for name, g, snd in [("ost", 0.75, 0.2), ("low", 0.45, 0.25), ("hi", 0.45, 0.4), ("choir", 0.5, 0.5),
                         ("horn", 0.8, 0.3), ("tbn", 0.7, 0.25), ("drums", 1.1, 0.18), ("frame", 0.7, 0.15),
                         ("snare", 1.0, 0.2), ("timp", 0.7, 0.2), ("fx", 0.5, 0.35), ("stab", 0.6, 0.25)]:
        s.track(name, g, snd)
    B = s.bar
    R = {"Dm": nn("D2"), "C": nn("C2"), "Bb": nn("Bb2"), "A5": nn("A2"), "F": nn("F2"), "Am": nn("A2"), "Gm": nn("G2")}

    S0 = ["Dm", "Dm", "Bb", "C", "Dm", "Dm", "Bb", "A5"]
    S1 = ["Dm", "C", "F", "Am", "Dm", "C", "Bb", "Dm"]
    S2 = ["Dm", "C", "Bb", "A5", "Dm", "F", "Gm", "A5"]
    S5 = ["Bb", "C", "Dm", "Dm", "Bb", "C", "A5", "A5"]
    theme = ("D4:1.5 A4:.5 A4:1 G4:.5 F4:.5 | E4:1 F4:1 G4:2 | F4:1.5 G4:.5 A4:1 C5:1 | A4:4 | "
             "D5:1.5 C5:.5 A4:1 F4:1 | G4:1.5 F4:.5 E4:1 C4:1 | D4:1 F4:1 E4:1 C4:1 | D4:4")
    counter = ("A5:2 G5:1 F5:1 | E5:2 C5:2 | F5:2 E5:1 D5:1 | E5:4 | F5:2 E5:1 D5:1 | C5:2 A4:2 | "
               "Bb4:2 A4:1 G4:1 | A4:4")

    def stab(b, ch, vel):
        for m in upper(ch, -12):
            s.place("stab", b, I.brass(m, 0.35 * s.spb, vel, s.r, kind="trombone", accent=1.0, release=0.15))

    def block(start_bar, prog, inten, ost_vel, fill_last=True):
        for i, ch in enumerate(prog):
            b = B(start_bar + i)
            _battle_drums(s, b, inten, fill=(fill_last and i == len(prog) - 1) or i == 3)
            _battle_ost(s, b, R[ch], ost_vel)
            t = R[ch] if R[ch] >= nn("D2") else R[ch] + 12
            s.hit("timp", b, I.timpani(t, 0.9 * inten, s.r))

    # S0 intro groove + brass stabs
    block(0, S0, 0.8, 0.6)
    for i, ch in enumerate(S0):
        stab(B(i), ch, 0.7)
        if i % 2 == 1:
            stab(B(i) + 2.5, ch, 0.55)
        low(s, "low", B(i), ch, 4, 0.45, attack=0.2, bright=0.35, style="marc")
    # S1 theme on horns
    block(8, S1, 0.9, 0.62)
    for i, ch in enumerate(S1):
        low(s, "low", B(8 + i), ch, 4, 0.5, attack=0.15, bright=0.4, style="marc")
        pad(s, "choir", B(8 + i), ch, 4, I.choir, 0.25, vowel="o", attack=0.4)
    s.seq("horn", theme, B(8), I.brass, vel=0.85, kind="horn", voices=3, pos=-0.2)
    s.seq("tbn", theme, B(8), I.brass, vel=0.6, kind="trombone", transpose=-12, pos=0.3)
    # S2 strings counter-melody + choir
    block(16, S2, 0.95, 0.65)
    for i, ch in enumerate(S2):
        low(s, "low", B(16 + i), ch, 4, 0.55, attack=0.15, bright=0.4, style="marc")
        pad(s, "choir", B(16 + i), ch, 4, I.choir, 0.4, vowel="a", attack=0.3)
        stab(B(16 + i), ch, 0.75)
    s.seq("hi", counter, B(16), I.strings, vel=0.6, voices=6, attack=0.07, bright=0.55, pos=-0.4, style="marc")
    s.seq("hi", counter, B(16), I.strings, vel=0.4, voices=4, attack=0.07, bright=0.45, pos=0.3, transpose=-12,
          style="marc")
    # S3 tutti theme
    s.place("fx", B(24), I.tamtam(0.5, s.r))
    s.place("fx", B(24), I.impact(0.7, s.r))
    s.place("fx", B(23) + 1, I.swell(3 * s.spb, 0.6, s.r))
    block(24, S1, 1.0, 0.68)
    for i, ch in enumerate(S1):
        low(s, "low", B(24 + i), ch, 4, 0.65, attack=0.1, bright=0.5, style="marc")
        pad(s, "choir", B(24 + i), ch, 4, I.choir, 0.48, vowel="a", attack=0.25)
        pad(s, "hi", B(24 + i), ch, 4, I.strings, 0.3, shift=12, style="trem", voices=5)
    s.seq("horn", theme, B(24), I.brass, vel=0.95, kind="horn", voices=3, pos=-0.2)
    s.seq("tbn", theme, B(24), I.brass, vel=0.85, kind="trombone", transpose=-12, voices=2, pos=0.3)
    s.seq("hi", theme, B(24), I.strings, vel=0.5, transpose=12, attack=0.06, bright=0.55, voices=6, pos=-0.45,
          style="marc")
    # S4 breakdown: drums, low ostinato, male chant
    for i in range(8):
        b = B(32 + i)
        _battle_drums(s, b, 0.75 + 0.03 * i, fill=(i == 7))
        _battle_ost(s, b, nn("D2"), 0.55)
        if i % 2 == 0:
            s.seq("choir", "D3:1.5! D3:.5 F3:1 E3:1", b, chant, vel=0.5, legato=0.6, vowel="o")
            s.seq("choir", "A2:1.5! A2:.5 C3:1 A2:1", b, chant, vel=0.4, legato=0.6, vowel="o")
    s.chord("low", B(32), 32, [nn("D2"), nn("A2")], I.strings, 0.4, attack=1.0, release=1.0, bright=0.3)
    s.seq("tbn", "D3:6 F3:2 | E3:4 C3:4 | D3:6 A2:2 | Bb2:4 A2:4", B(32), I.brass, vel=0.6, kind="trombone")
    # S5 build back up
    block(40, S5, 0.9, 0.65)
    for i, ch in enumerate(S5):
        low(s, "low", B(40 + i), ch, 4, 0.55, attack=0.15, bright=0.45, style="marc")
        pad(s, "hi", B(40 + i), ch, 4, I.strings, 0.28 + 0.03 * i, shift=12, style="trem", voices=5)
        pad(s, "choir", B(40 + i), ch, 4, I.choir, 0.3 + 0.02 * i, vowel="a", attack=0.3)
        stab(B(40 + i), ch, 0.65 + 0.03 * i)
    s.place("timp", B(46), I.timp_roll(nn("A2"), 8 * s.spb, 0.3, 0.9, s.r))
    s.place("fx", B(46), I.swell(8 * s.spb, 0.6, s.r))

    return s.render(dict(rt60=1.9, rt60_hf=0.8, predelay=0.015, er_ms=40, seed=14), target_rms_db=-16.0)


# ---------------------------------------------------------------------------
# KARROK – C Phrygian/Locrian, 76 bpm: the orc warlord, low brass & heavy drums
# ---------------------------------------------------------------------------

def karrok():
    s = Song("karrok", 76, 24)
    for name, g, snd in [("drone", 0.55, 0.3), ("tuba", 0.9, 0.3), ("tbn", 0.75, 0.3), ("hi", 0.35, 0.5),
                         ("choir", 1.1, 0.45), ("drums", 1.5, 0.2), ("anvil", 0.8, 0.35), ("timp", 1.1, 0.25),
                         ("fx", 0.55, 0.4), ("ost", 0.95, 0.2)]:
        s.track(name, g, snd)
    B = s.bar
    C1, C2 = nn("C1") + 12, nn("C2")

    def heavy(b, inten, busy=False):
        r = s.r
        s.hit("drums", b, I.big_drum(1.0 * inten, r, f0=42, decay=1.8, slap=0.8))
        s.hit("drums", b + 2, I.big_drum(0.9 * inten, r, f0=45, decay=1.5, slap=0.8))
        s.hit("drums", b + 2.75, I.big_drum(0.45 * inten, r, f0=52, decay=0.7))
        if busy:
            s.hit("drums", b + 1.5, I.big_drum(0.55 * inten, r, f0=50, decay=0.8))
            s.hit("drums", b + 3.5, I.big_drum(0.6 * inten, r, f0=48, decay=0.8))
            s.hit("drums", b + 3.75, I.big_drum(0.5 * inten, r, f0=54, decay=0.6))
        s.hit("anvil", b + 3, anvil(0.7 * inten, r))

    # drone crossing the loop point (bars 22 -> 2)
    s.place("drone", B(22), I.strings(C2, 4 * 4 * s.spb, 0.55, s.r, attack=1.5, release=1.5, bright=0.25, voices=6))
    s.place("drone", B(22), I.strings(C2 - 12, 4 * 4 * s.spb, 0.5, s.r, attack=1.5, release=1.5, bright=0.2, voices=4))
    s.chord("drone", B(2), 20 * 4, [C2, C2 + 7], I.strings, 0.45, attack=2.0, release=2.0, bright=0.25, voices=6)

    # K0 bars 0-3: heavy drums, low chant drone
    for i in range(4):
        heavy(B(i), 0.75 + 0.05 * i)
    s.chord("choir", B(0), 16, [nn("C2"), nn("G2")], I.choir, 0.35, vowel="u", attack=2.0, release=2.0, section="bass")
    motif1 = "C2:1.5 Db2:.5 C2:2 | Gb2:2 F2:1 Eb2:1 | C2:1.5 Db2:.5 Eb2:1 Db2:1 | C2:4"
    motif2 = "C2:1.5 Db2:.5 C2:2 | G2:2 Ab2:1 G2:1 | Gb2:1.5 F2:.5 Eb2:1 Db2:1 | C2:4"
    # K1 bars 4-11: low brass motif
    for i in range(8):
        heavy(B(4 + i), 0.9, busy=(i % 4 == 3))
    s.seq("tuba", motif1, B(4), I.brass, vel=0.9, kind="tuba", voices=2)
    s.seq("tbn", motif1, B(4), I.brass, vel=0.7, kind="trombone", voices=2, transpose=12, pos=0.3)
    s.seq("tuba", motif2, B(8), I.brass, vel=0.95, kind="tuba", voices=2)
    s.seq("tbn", motif2, B(8), I.brass, vel=0.8, kind="trombone", voices=2, transpose=12, pos=0.3)
    s.place("fx", B(4), I.impact(0.8, s.r, f0=36))

    # K2 bars 12-19: orc war chant, trombones an octave up, dissonant high strings
    for i in range(8):
        b = B(12 + i)
        heavy(b, 1.0, busy=True)
        s.seq("choir", "C3:.75! C3:.75 r:.5 Db3:1! C3:1", b, chant, vel=0.55, legato=0.7, vowel="a")
        s.seq("choir", "G2:.75! G2:.75 r:.5 Ab2:1! G2:1", b, chant, vel=0.45, legato=0.7, vowel="a")
        s.hit("timp", b, I.timpani(nn("C2") + 12, 0.9, s.r))
        for k in range(8):
            v = 0.6 if k % 2 == 0 else 0.4
            s.place("ost", b + k * 0.5, I.strings(C2 + (1 if k == 7 else 0), 0.2, v, s.r, style="spic", voices=4,
                                                    bright=0.35), jitter=0.004)
    s.seq("tbn", motif1, B(12), I.brass, vel=0.9, kind="trombone", voices=3, transpose=12, pos=0.25)
    s.seq("tbn", motif1, B(12), I.brass, vel=0.55, kind="horn", voices=3, transpose=24, pos=-0.25)
    s.seq("tuba", motif1, B(12), I.brass, vel=0.85, kind="tuba", voices=2)
    s.seq("tbn", motif2, B(16), I.brass, vel=0.95, kind="trombone", voices=3, transpose=12, pos=0.25)
    s.seq("tbn", motif2, B(16), I.brass, vel=0.6, kind="horn", voices=3, transpose=24, pos=-0.25)
    s.seq("tuba", motif2, B(16), I.brass, vel=0.9, kind="tuba", voices=2)
    s.chord("hi", B(12), 32, [nn("C5"), nn("Db5"), nn("G5")], I.strings, 0.3, style="trem", attack=4.0, release=2.0,
            bright=0.45)
    s.place("fx", B(12), I.tamtam(0.6, s.r, f0=50))

    # K3 bars 20-23: tritone stabs, then settle into the drone
    for i in range(4):
        b = B(20 + i)
        heavy(b, 0.95 - 0.08 * i, busy=(i < 2))
        if i < 2:
            for m in ("C3", "Gb3", "C4"):
                s.place("tbn", b, I.brass(nn(m), 1.2 * s.spb, 0.9, s.r, kind="trombone", accent=1.0))
                s.place("tbn", b + 2.5, I.brass(nn(m), 0.5 * s.spb, 0.8, s.r, kind="trombone", accent=1.0))
    s.place("tuba", B(20), I.brass(nn("C2"), 7 * s.spb, 0.9, s.r, kind="tuba", swell=0.3))
    s.place("fx", B(20), I.impact(0.8, s.r, f0=36))
    s.place("fx", B(20), I.tamtam(0.45, s.r, f0=48))
    s.place("timp", B(23), I.timp_roll(nn("C2") + 12, 4 * s.spb, 0.2, 0.8, s.r))

    return s.render(dict(rt60=2.8, rt60_hf=0.9, predelay=0.025, er_ms=60, seed=15, hf_cut=7000),
                    target_rms_db=-16.5)


# ---------------------------------------------------------------------------
# OVERWORLD – G Mixolydian, 96 bpm: wandering, hopeful (for later)
# ---------------------------------------------------------------------------

def overworld():
    s = Song("overworld", 96, 32)
    for name, g, snd in [("lute", 1.4, 0.35), ("pad", 0.36, 0.45), ("low", 0.4, 0.35), ("flute", 1.0, 0.45),
                         ("mel", 0.55, 0.45), ("horn", 0.6, 0.4), ("frame", 1.25, 0.25), ("harp", 0.85, 0.45),
                         ("choir", 0.6, 0.55)]:
        s.track(name, g, snd)
    B = s.bar
    OW = {"G": ("G1", "D3 B3 G4"), "F": ("F1", "C3 A3 F4"), "C": ("C2", "C3 G3 E4"), "Dm": ("D2", "D3 A3 F4"),
          "Am": ("A1", "E3 C4 A4"), "Em": ("E2", "E3 B3 G4")}

    def lute_bar(b, ch, vel):
        root = nn(OW[ch][0]) + 12
        if root < nn("C2"):
            root += 12
        up = notes(OW[ch][1])
        pat = [root, up[1], up[2], up[1], root + 12, up[2], up[1], up[2]]
        for k, m in enumerate(pat):
            v = vel * (1.2 if k in (0, 3, 6) else 0.9) * s.r.uniform(0.85, 1.05)
            s.place("lute", b + k * 0.5, I.pluck(m, v, s.r, kind="lute", pos=0.2), jitter=0.008)

    def drum_bar(b, vel):
        for k, a in enumerate([1.0, 0.0, 0.5, 0.7, 0.0, 0.5, 0.8, 0.4]):
            if a:
                s.hit("frame", b + k * 0.5, I.frame_drum(vel * a, s.r, f0=105, pos=0.2, muted=(a < 0.6)))

    def bed(b, ch, pv, lv):
        s.chord("pad", b, 4, notes(OW[ch][1]), I.strings, pv, attack=0.6, release=0.9, bright=0.38, voices=4)
        r = nn(OW[ch][0]) + 12
        s.chord("low", b, 4, [r, r - 12], I.strings, lv, attack=0.4, release=0.8, bright=0.3)

    P0 = ["G", "F", "C", "G"]
    P1 = ["G", "F", "G", "C", "G", "Dm", "F", "G"]
    P3 = ["Am", "Em", "F", "C", "Am", "F", "Dm", "F"]
    mel = ("G4:1.5 D5:.5 D5:1 C5:.5 B4:.5 | A4:1.5 B4:.5 C5:1 F4:1 | G4:1 B4:1 D5:1 F5:1 | E5:3 D5:1 | "
           "G5:2 F5:1 D5:1 | F5:1.5 D5:.5 C5:1 A4:1 | A4:1 C5:1 B4:1 A4:1 | G4:4")
    bridge = "E5:3 C5:1 | B4:2 G4:2 | A4:2 C5:1 A4:1 | G4:4 | C5:3 A4:1 | F4:2 A4:2 | D5:2 C5:1 A4:1 | B4:2 C5:2"

    for i, ch in enumerate(P0):
        lute_bar(B(i), ch, 0.5)
        bed(B(i), ch, 0.25, 0.3)
        if i >= 2:
            drum_bar(B(i), 0.4)
    for i, ch in enumerate(P1):
        lute_bar(B(4 + i), ch, 0.48)
        bed(B(4 + i), ch, 0.28, 0.35)
        drum_bar(B(4 + i), 0.5)
    s.seq("flute", mel, B(4), I.flute, vel=0.7, legato=0.95, pos=-0.15)
    for i, ch in enumerate(P1):
        lute_bar(B(12 + i), ch, 0.45)
        bed(B(12 + i), ch, 0.34, 0.42)
        drum_bar(B(12 + i), 0.55)
        s.chord("horn", B(12 + i), 4, [notes(OW[ch][1])[0] + 12, notes(OW[ch][1])[1]], I.brass, 0.35,
                kind="horn", attack=0.35, release=0.6)
    s.seq("mel", mel, B(12), I.strings, vel=0.62, transpose=-12, voices=5, attack=0.18, bright=0.45, pos=0.3)
    s.seq("flute", "B5:4 | A5:4 | G5:2 B5:2 | C6:4 | B5:4 | A5:2 F5:2 | A5:4 | G5:4", B(12), I.flute, vel=0.45,
          pos=-0.2)
    for i, ch in enumerate(P3):
        arp(s, "harp", B(20 + i), ch, 4, step=0.5, vel=0.35)
        bed(B(20 + i), ch, 0.36, 0.4)
        pad(s, "choir", B(20 + i), ch, 4, I.choir, 0.28, vowel="a", attack=0.8)
        if i % 2 == 0:
            drum_bar(B(20 + i), 0.35)
    s.seq("horn", bridge, B(20), I.brass, vel=0.62, kind="horn", pos=-0.2, voices=2, transpose=-12)
    s.seq("flute", bridge, B(20), I.flute, vel=0.4, pos=0.2)
    for i, ch in enumerate(["G", "F", "C", "G"]):
        lute_bar(B(28 + i), ch, 0.48 - 0.03 * i)
        bed(B(28 + i), ch, 0.28, 0.32)
        drum_bar(B(28 + i), 0.35)
    s.seq("flute", "D5:3 C5:1 | A4:4 | G4:2 E4:2 | G4:4", B(28), I.flute, vel=0.5, pos=-0.15)

    return s.render(dict(rt60=2.2, rt60_hf=1.0, predelay=0.02, er_ms=45, seed=16), target_rms_db=-18.5)


# ---------------------------------------------------------------------------
# JINGLES (non-looping)
# ---------------------------------------------------------------------------

def _jingle(name, bpm, beats):
    s = Song(name, bpm, 1, beats_per_bar=beats, tail=5.0, loop=False)
    return s


def item_get():
    s = _jingle("item_get", 120, 6)
    for t in ("harp", "brass", "pad", "bell", "timp"):
        s.track(t, 1.0, 0.35)
    for k, m in enumerate(notes("G3 B3 D4 G4 B4 D5 G5")):
        s.place("harp", k * 0.12, I.pluck(m, 0.6, s.r), jitter=0)
    s.seq("brass", "D4:.5 G4:.5 B4:.5 D5:2.5!", 1.0, I.brass, vel=0.8, kind="trumpet", voices=2)
    s.seq("brass", "B3:.5 D4:.5 G4:.5 G4:2.5", 1.0, I.brass, vel=0.65, kind="horn", voices=2, pos=0.2)
    s.chord("pad", 2.5, 2.5, notes("G3 D4 B4"), I.strings, 0.45, attack=0.15, release=1.0)
    s.place("bell", 2.5, I.bell(nn("G6"), 0.6, s.r, "glock"))
    s.place("bell", 2.75, I.bell(nn("D6"), 0.4, s.r, "glock"))
    s.place("timp", 2.5, I.timpani(nn("G2"), 0.8, s.r))
    return s.render(dict(rt60=2.0, rt60_hf=1.0, seed=21), target_rms_db=-17.0, max_len=3.8)


def secret():
    s = _jingle("secret", 100, 6)
    for t in ("harp", "choir", "bell"):
        s.track(t, 1.0, 0.5)
    seq = notes("D4 E4 F#4 A4 C#5 E5 F#5 A5")  # D Lydian shimmer
    for k, m in enumerate(seq):
        s.place("harp", k * 0.25, I.pluck(m, 0.5 + 0.04 * k, s.r), jitter=0)
    s.chord("choir", 1.5, 3.5, notes("D4 A4 E5 F#5"), I.choir, 0.45, vowel="a", attack=0.6, release=1.5)
    for k, m in enumerate(notes("A5 D6 F#6")):
        s.place("bell", 2.0 + k * 0.5, I.bell(m, 0.5, s.r, "chime", pos=-0.3 + 0.3 * k))
    return s.render(dict(rt60=3.0, rt60_hf=1.4, seed=22), target_rms_db=-19.0, max_len=4.5)


def game_over():
    s = _jingle("game_over", 72, 6)
    for t in ("low", "choir", "timp", "harp", "fx"):
        s.track(t, 1.0, 0.45)
    s.place("timp", 0, I.timpani(nn("D2"), 0.9, s.r))
    s.place("fx", 0, I.tamtam(0.35, s.r, f0=46))
    s.seq("low", "A3:.75 G3:.75 F3:.75 E3:.75 D3:3", 0, I.strings, vel=0.6, legato=1.05, voices=5, attack=0.15,
          release=1.2)
    s.seq("low", "F2:1.5 C2:1.5 D2:3", 0, I.strings, vel=0.55, legato=1.05, voices=5, attack=0.25, release=1.5)
    s.chord("choir", 1.5, 4, notes("D3 A3 D4 F4"), I.choir, 0.45, vowel="o", attack=0.7, release=1.5)
    s.place("harp", 3, I.pluck(nn("D3"), 0.5, s.r))
    s.place("harp", 3.02, I.pluck(nn("A3"), 0.4, s.r))
    s.place("timp", 3, I.timpani(nn("D2"), 0.55, s.r))
    return s.render(dict(rt60=3.0, rt60_hf=1.1, seed=23), target_rms_db=-19.0, max_len=6.0)


def quest_done():
    s = _jingle("quest_done", 96, 8)
    for t in ("brass", "pad", "timp", "harp", "choir"):
        s.track(t, 1.0, 0.4)
    s.place("timp", 0, I.timp_roll(nn("A2"), 1.5 * s.spb, 0.3, 0.8, s.r))
    s.seq("brass", "A4:.5 A4:.25 A4:.25 D5:1! E5:.5 F#5:3!", 1.5, I.brass, vel=0.8, kind="trumpet", voices=2)
    s.seq("brass", "F4:.5 F4:.25 F4:.25 A4:1 C5:.5 D5:3", 1.5, I.brass, vel=0.7, kind="horn", voices=2, pos=-0.2)
    s.seq("brass", "D3:.5 D3:.25 D3:.25 F3:1 G3:.5 D3:3", 1.5, I.brass, vel=0.7, kind="trombone", voices=2, pos=0.3)
    s.chord("pad", 3.5, 3.5, notes("D3 A3 D4 F#4 A4"), I.strings, 0.5, attack=0.1, release=1.2)
    s.chord("choir", 3.5, 3.5, notes("D4 F#4 A4"), I.choir, 0.4, attack=0.2, release=1.4)
    s.place("timp", 3.5, I.timpani(nn("D2"), 0.95, s.r))
    for k, m in enumerate(notes("D4 F#4 A4 D5 F#5 A5")):
        s.place("harp", 3.5 + k * 0.1, I.pluck(m, 0.45, s.r))
    return s.render(dict(rt60=2.4, rt60_hf=1.1, seed=24), target_rms_db=-16.5, max_len=5.5)


def save():
    s = _jingle("save", 80, 5)
    for t in ("harp", "choir", "bell"):
        s.track(t, 1.0, 0.5)
    for k, m in enumerate(notes("D4 A4 D5 E5 F#5")):
        s.place("harp", k * 0.33, I.pluck(m, 0.5, s.r))
    s.chord("choir", 1.2, 2.5, notes("D4 A4 F#5"), I.choir, 0.38, vowel="o", attack=0.4, release=1.4)
    s.place("bell", 1.33, I.bell(nn("A5"), 0.5, s.r, "chime"))
    return s.render(dict(rt60=2.6, rt60_hf=1.2, seed=25), target_rms_db=-20.0, max_len=4.0)


def victory():
    s = _jingle("victory", 120, 9)
    for t in ("brass", "tbn", "vln", "low", "choir", "timp", "perc", "harp"):
        s.track(t, 1.0, 0.4)
    s.place("timp", 0, I.timp_roll(nn("A2"), 1 * s.spb, 0.3, 0.9, s.r))
    mel = "D4:.75! A4:.75 G4:.25 F4:.25 | E4:.5 G4:.5 A4:.5 C5:.5 | D5:3!"
    s.seq("brass", mel, 1, I.brass, vel=0.85, kind="horn", voices=3, pos=-0.2)
    s.seq("brass", mel, 1, I.brass, vel=0.6, kind="trumpet", voices=2, pos=-0.1, transpose=12)
    s.seq("tbn", "D3:2 | C3:1 F3:1 | D3:3", 1, I.brass, vel=0.75, kind="trombone", voices=2, pos=0.3)
    s.seq("vln", mel, 1, I.strings, vel=0.45, voices=6, attack=0.04, style="marc", pos=-0.4, transpose=12)
    s.chord("low", 1, 2, notes("D2 D3"), I.strings, 0.6, style="marc")
    s.chord("low", 3, 1, notes("C2 C3"), I.strings, 0.6, style="marc")
    s.chord("low", 4, 1, notes("F2 F3"), I.strings, 0.6, style="marc")
    s.chord("low", 5, 3, notes("D2 A2 D3"), I.strings, 0.7, style="marc", release=1.2)
    s.chord("choir", 5, 3, notes("D4 F#4 A4 D5"), I.choir, 0.5, vowel="a", attack=0.12, release=1.4)
    for b, m in ((1, "D2"), (3, "C3"), (4, "F2"), (5, "D2")):
        s.place("timp", b, I.timpani(nn(m), 0.9, s.r))
    s.place("perc", 5, I.tamtam(0.45, s.r))
    s.place("perc", 5, I.big_drum(0.8, s.r, f0=48, decay=1.6))
    for k, m in enumerate(notes("D4 F#4 A4 D5 F#5 A5 D6")):
        s.place("harp", 5 + k * 0.12, I.pluck(m, 0.45, s.r))
    return s.render(dict(rt60=2.4, rt60_hf=1.1, seed=26), target_rms_db=-16.0, max_len=6.0)


MUSIC = {"title": title, "prologue": prologue, "sad": sad, "battle": battle, "karrok": karrok, "overworld": overworld}
JINGLES = {"item_get": item_get, "secret": secret, "game_over": game_over, "quest_done": quest_done, "save": save,
           "victory": victory}
