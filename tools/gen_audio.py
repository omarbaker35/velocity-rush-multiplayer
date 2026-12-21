#!/usr/bin/env python3
"""Procedural audio for Ring Rush: every SFX and music loop is synthesised here from code
(oscillators, envelopes, noise, filters). No samples, no third-party assets: the output is
original and freely distributable with the game.

    python3 tools/gen_audio.py            # writes game/audio/{sfx,music}/*.wav

Deterministic (fixed seeds), so regenerating produces identical files.
Music loops are an exact whole number of bars, so they loop seamlessly
(Audio.play_music sets loop_end = length).
"""
from __future__ import annotations

import wave
from pathlib import Path

import numpy as np

SR = 44100
ROOT = Path(__file__).resolve().parent.parent / "game" / "audio"
rng = np.random.default_rng(1977)


# ----------------------------------------------------------------------------- primitives

def t_axis(dur: float) -> np.ndarray:
    return np.arange(int(dur * SR)) / SR


def phase(freq) -> np.ndarray:
    """Integrates a (possibly time-varying) frequency array into phase (cycles)."""
    return np.cumsum(np.asarray(freq, dtype=np.float64)) / SR


def sine(freq, dur=None):
    f = np.full(int(dur * SR), freq) if np.isscalar(freq) else freq
    return np.sin(2 * np.pi * phase(f))


def square(freq, dur=None, duty=0.5, soft=6.0):
    f = np.full(int(dur * SR), freq) if np.isscalar(freq) else freq
    ph = phase(f) % 1.0
    return np.tanh(soft * (np.sin(2 * np.pi * ph) + (0.5 - duty) * 2))  # soft-edged pulse


def saw(freq, dur=None):
    f = np.full(int(dur * SR), freq) if np.isscalar(freq) else freq
    ph = phase(f) % 1.0
    out = 2 * ph - 1
    # cheap polyBLEP-ish smoothing at the discontinuity
    dt = np.clip(f / SR, 1e-6, 0.5)
    m = ph < dt
    out[m] += 1 - (ph[m] / dt[m]) ** 2
    return out


def tri(freq, dur=None):
    f = np.full(int(dur * SR), freq) if np.isscalar(freq) else freq
    ph = phase(f) % 1.0
    return 4 * np.abs(ph - 0.5) - 1


def noise(dur):
    return rng.uniform(-1, 1, int(dur * SR))


def sweep(f0, f1, dur, curve=1.0):
    x = np.linspace(0, 1, int(dur * SR)) ** curve
    return f0 * (f1 / f0) ** x  # exponential glide


def env(n, a=0.005, d=0.05, s=0.6, r=0.1, hold=None):
    """ADSR over n samples; sustain lasts until release starts at the end."""
    a_n, d_n, r_n = int(a * SR), int(d * SR), int(r * SR)
    s_n = max(0, n - a_n - d_n - r_n)
    e = np.concatenate([
        np.linspace(0, 1, a_n, endpoint=False),
        np.linspace(1, s, d_n, endpoint=False),
        np.full(s_n, s),
        np.linspace(s, 0, r_n),
    ])
    return np.pad(e, (0, max(0, n - len(e))))[:n]


def perc(n, decay=0.1, attack=0.002):
    t = np.arange(n) / SR
    e = np.exp(-t / decay)
    a = int(attack * SR)
    if a:
        e[:a] *= np.linspace(0, 1, a)
    return e


def lowpass(x, cutoff):
    """One-pole low-pass; cutoff may be an array (Hz) for filter sweeps."""
    c = np.broadcast_to(np.asarray(cutoff, dtype=np.float64), x.shape)
    a = 1 - np.exp(-2 * np.pi * c / SR)
    y = np.empty_like(x)
    acc = 0.0
    for i in range(len(x)):  # small buffers only (SFX); music uses lowpass_static
        acc += a[i] * (x[i] - acc)
        y[i] = acc
    return y


def lowpass_static(x, cutoff):
    a = 1 - np.exp(-2 * np.pi * cutoff / SR)
    # One-pole IIR as a truncated exponential FIR (vectorised; identical to within 0.25%).
    n = int(min(4000, 6 / a))
    k = a * (1 - a) ** np.arange(n)
    return np.convolve(x, k)[: len(x)]


def highpass(x, cutoff):
    return x - lowpass_static(x, cutoff)


def delay(x, sec, fb=0.35, mix=0.3, wrap=False):
    d = int(sec * SR)
    out = np.zeros(len(x) + (0 if wrap else d * 6))
    out[: len(x)] += x
    tap = x * mix
    for k in range(1, 7):
        s = d * k
        if wrap:
            out += np.roll(np.pad(tap, (0, len(out) - len(tap))), s)
        else:
            out[s: s + len(tap)] += tap
        tap = tap * fb
    return out


def mix(*parts, length=None):
    n = length or max(len(p) for p in parts)
    out = np.zeros(n)
    for p in parts:
        out[: min(n, len(p))] += p[:n]
    return out


def place(buf, x, at):
    i = int(at * SR)
    end = min(len(buf), i + len(x))
    if end > i:
        buf[i:end] += x[: end - i]


def normalize(x, peak=0.89):
    m = np.max(np.abs(x)) or 1.0
    return x * (peak / m)


def fade_edges(x, ms=4):
    n = int(ms / 1000 * SR)
    if len(x) > 2 * n:
        x[:n] *= np.linspace(0, 1, n)
        x[-n:] *= np.linspace(1, 0, n)
    return x


def write(path: Path, x: np.ndarray, sr: int = SR):
    path.parent.mkdir(parents=True, exist_ok=True)
    data = (np.clip(x, -1, 1) * 32767).astype("<i2")
    with wave.open(str(path), "wb") as w:
        w.setnchannels(1)
        w.setsampwidth(2)
        w.setframerate(sr)
        w.writeframes(data.tobytes())


def note(n: str) -> float:
    names = {"C": 0, "C#": 1, "D": 2, "D#": 3, "E": 4, "F": 5, "F#": 6, "G": 7, "G#": 8, "A": 9, "A#": 10, "B": 11}
    name, octave = n[:-1], int(n[-1])
    return 440.0 * 2 ** ((names[name] + 12 * (octave + 1) - 69) / 12)


# ----------------------------------------------------------------------------- sound effects

def sfx_ring():
    # Two bright bell partials, the second a fifth up and slightly delayed: the classic "collect" shimmer.
    d = 0.42
    a = sine(note("E6"), d) + 0.4 * sine(note("E7"), d)
    b = sine(note("B6"), d) + 0.35 * sine(note("B7"), d)
    out = mix(a * perc(len(a), 0.09), np.pad(b * perc(len(b), 0.16), (int(0.055 * SR), 0)))
    return out


def sfx_spring():
    d = 0.38
    f = sweep(180, 1300, d, 0.6)
    wob = 1 + 0.05 * np.sin(2 * np.pi * 28 * t_axis(d))
    x = square(f * wob, duty=0.4) * 0.6 + sine(f * 0.5) * 0.5
    return x * env(len(x), 0.002, 0.08, 0.5, 0.2)


def sfx_boost_pad():
    d = 0.45
    f = sweep(300, 1800, d, 0.5)
    x = saw(f) * 0.4 + lowpass(noise(d), sweep(800, 9000, d)) * 0.5
    return x * env(len(x), 0.005, 0.1, 0.6, 0.25)


def sfx_checkpoint():
    out = np.zeros(int(0.7 * SR))
    for i, n in enumerate(["C6", "E6", "G6", "C7"]):
        tone = (tri(note(n), 0.35) * 0.7 + sine(note(n) * 2, 0.35) * 0.25)
        place(out, tone * perc(len(tone), 0.12), i * 0.07)
    return out


def sfx_enemy_pop():
    d = 0.32
    burst = lowpass(noise(d), sweep(6000, 400, d)) * perc(int(d * SR), 0.06)
    thump = sine(sweep(320, 60, d)) * perc(int(d * SR), 0.09)
    pling = sine(note("A6"), 0.2) * perc(int(0.2 * SR), 0.05) * 0.4
    return mix(burst * 0.8, thump, np.pad(pling, (int(0.03 * SR), 0)))


def sfx_splash():
    d = 0.7
    n = noise(d)
    x = lowpass(n, sweep(5000, 600, d, 0.7)) * env(len(n), 0.01, 0.15, 0.4, 0.45)
    bub = sum(sine(sweep(f, f * 1.8, 0.08)) * perc(int(0.08 * SR), 0.03) for f in (500, 700, 900))
    return mix(x, np.pad(bub * 0.3, (int(0.12 * SR), 0)))


def sfx_secret():
    out = np.zeros(int(1.2 * SR))
    for i, n in enumerate(["G5", "F#5", "D#5", "A4", "G#4", "E5", "G#5", "C6"]):
        tone = sine(note(n), 0.3) * 0.7 + tri(note(n) * 2, 0.3) * 0.2
        place(out, tone * perc(len(tone), 0.15), i * 0.085)
    return delay(out, 0.12, 0.3, 0.25)[: int(1.5 * SR)]


def sfx_ui_move():
    d = 0.06
    x = sine(note("A5"), d) * 0.7 + square(note("A6"), d) * 0.15
    return x * perc(len(x), 0.02)


def sfx_ui_select():
    out = np.zeros(int(0.22 * SR))
    for i, n in enumerate(["E6", "B6"]):
        tone = sine(note(n), 0.14) + square(note(n), 0.14, soft=3) * 0.2
        place(out, tone * perc(len(tone), 0.05), i * 0.045)
    return out


def sfx_ui_back():
    d = 0.14
    x = tri(sweep(note("E5"), note("A4"), d)) * 0.8
    return x * perc(len(x), 0.05)


def sfx_ui_denied():
    d = 0.24
    x = square(np.full(int(d * SR), 140.0), soft=3) * 0.5 + square(np.full(int(d * SR), 147.0), soft=3) * 0.5
    return x * env(len(x), 0.003, 0.02, 0.8, 0.08)


def sfx_whoosh():
    d = 0.55
    n = noise(d)
    c = 300 + 5000 * np.sin(np.linspace(0, np.pi, len(n))) ** 2
    x = lowpass(n, c)
    return x * np.sin(np.linspace(0, np.pi, len(n))) ** 1.5


def sfx_logo():
    out = np.zeros(int(2.0 * SR))
    for i, n in enumerate(["C5", "G5", "C6", "E6"]):
        tone = sine(note(n), 1.6) * 0.5 + tri(note(n), 1.6) * 0.25 + sine(note(n) * 3, 1.6) * 0.08
        place(out, tone * perc(len(tone), 0.6, 0.01), i * 0.11)
    swell = lowpass(noise(0.6), sweep(500, 8000, 0.6)) * np.linspace(0, 1, int(0.6 * SR)) ** 2 * 0.25
    place(out, swell, 0)
    return delay(out, 0.18, 0.25, 0.2)[: int(2.4 * SR)]


def sfx_select_char():
    d = 0.5
    a = saw(sweep(200, 900, 0.18)) * env(int(0.18 * SR), 0.002, 0.05, 0.6, 0.1) * 0.5
    chord = sum(sine(note(n), d) for n in ("C6", "E6", "G6")) / 2
    return mix(a, np.pad(chord * perc(len(chord), 0.2), (int(0.12 * SR), 0)))


def sfx_countdown():
    d = 0.22
    x = square(note("A5"), d, duty=0.5, soft=4) * 0.5 + sine(note("A6"), d) * 0.3
    return x * env(len(x), 0.002, 0.03, 0.7, 0.08)


def sfx_go():
    d = 0.6
    x = square(note("A6"), d, soft=4) * 0.45 + sine(note("E7"), d) * 0.3 + saw(note("A5"), d) * 0.2
    return x * env(len(x), 0.002, 0.05, 0.75, 0.3)


def sfx_finish():
    out = np.zeros(int(1.4 * SR))
    for i, n in enumerate(["G5", "C6", "E6", "G6"]):
        tone = square(note(n), 0.5, soft=3) * 0.35 + sine(note(n), 0.5) * 0.5
        place(out, tone * env(len(tone), 0.004, 0.05, 0.6, 0.2), i * 0.1)
    chord = sum(sine(note(n), 0.9) for n in ("C6", "E6", "G6", "C7")) / 3
    place(out, chord * perc(len(chord), 0.35), 0.42)
    return out


def sfx_victory():
    out = np.zeros(int(2.6 * SR))
    melody = [("C6", 0.0, 0.14), ("C6", 0.16, 0.14), ("C6", 0.32, 0.14), ("C6", 0.5, 0.36),
              ("G#5", 0.9, 0.36), ("A#5", 1.28, 0.36), ("C6", 1.66, 0.16), ("A#5", 1.84, 0.12), ("C6", 1.98, 0.6)]
    for n, at, dur in melody:
        tone = square(note(n), dur, soft=3) * 0.35 + saw(note(n) / 2, dur) * 0.15 + sine(note(n), dur) * 0.4
        place(out, tone * env(len(tone), 0.004, 0.04, 0.7, 0.06), at)
    for n in ("C4", "G4", "E5"):
        pad = saw(note(n), 0.7) * 0.15
        place(out, lowpass_static(pad, 1800) * env(len(pad), 0.02, 0.1, 0.7, 0.3), 1.98)
    return out


def sfx_defeat():
    out = np.zeros(int(1.8 * SR))
    for i, n in enumerate(["G5", "F#5", "F5", "E5"]):
        dur = 0.32 if i < 3 else 0.9
        tone = tri(note(n), dur) * 0.6 + square(note(n), dur, soft=2) * 0.15
        if i == 3:
            tone *= 1 + 0.004 * np.sin(2 * np.pi * 5.5 * t_axis(dur))
        place(out, tone * env(len(tone), 0.005, 0.05, 0.6, 0.2), i * 0.3)
    return out


def sfx_death():
    d = 0.8
    f = sweep(900, 80, d, 0.8)
    x = square(f, soft=3) * 0.5 + tri(f * 1.01) * 0.3
    return x * env(len(x), 0.002, 0.05, 0.8, 0.4)


def sfx_hurt():
    d = 0.35
    f = sweep(700, 220, d)
    x = square(f * (1 + 0.06 * np.sign(np.sin(2 * np.pi * 35 * t_axis(d)))), soft=3) * 0.6
    x = mix(x, lowpass(noise(d), 3000) * 0.3)
    return x * env(len(x), 0.002, 0.04, 0.6, 0.2)


def sfx_ring_scatter():
    out = np.zeros(int(0.9 * SR))
    for i in range(7):
        f = note("E6") * (1 + rng.uniform(-0.12, 0.12))
        tone = sine(f, 0.25) + 0.3 * sine(f * 2, 0.25)
        place(out, tone * perc(len(tone), 0.07) * (0.9 - i * 0.1), i * 0.045)
    return out


def sfx_respawn():
    d = 0.6
    f = sweep(200, 1600, d, 0.7)
    x = sine(f) * 0.5 + sine(f * 1.5) * 0.25
    trem = 0.6 + 0.4 * np.sin(2 * np.pi * 18 * t_axis(d))
    return x * trem * env(len(x), 0.01, 0.1, 0.7, 0.25)


def sfx_jump():
    d = 0.16
    f = sweep(330, 820, d, 0.6)
    x = square(f, duty=0.35, soft=3) * 0.5 + sine(f) * 0.4
    return x * env(len(x), 0.002, 0.03, 0.6, 0.08)


def sfx_boost():
    d = 0.7
    f = sweep(90, 260, d, 0.5)
    roar = saw(f) * 0.5 + saw(f * 1.01) * 0.4
    roar = lowpass_static(roar, 2400)
    hiss = highpass(noise(d), 2500) * 0.35
    x = mix(roar, hiss)
    return x * env(len(x), 0.01, 0.1, 0.8, 0.35)


def sfx_rift_dash():
    d = 0.42
    zap = sine(sweep(2400, 300, d, 0.4)) * 0.5
    ring_mod = zap * sine(np.full(int(d * SR), 73.0))
    tail = lowpass(noise(d), sweep(9000, 300, d)) * 0.35
    x = mix(zap * 0.5, ring_mod * 0.6, tail)
    return x * perc(len(x), 0.12)


def sfx_charge_roll():
    d = 0.55
    f = sweep(140, 900, d, 0.5)
    rev = square(f, soft=2) * 0.35 + saw(f * 0.5) * 0.3
    x = mix(lowpass_static(rev, 3000), lowpass(noise(d), sweep(1000, 7000, d)) * 0.3)
    return x * env(len(x), 0.004, 0.05, 0.8, 0.2)


def sfx_pause():
    out = np.zeros(int(0.3 * SR))
    for i, n in enumerate(["E6", "C6"]):
        tone = tri(note(n), 0.12)
        place(out, tone * perc(len(tone), 0.05), i * 0.07)
    return out


def sfx_laser():
    d = 0.3
    x = square(sweep(1800, 1200, d), soft=4) * 0.4 * (0.5 + 0.5 * np.sin(2 * np.pi * 40 * t_axis(d)))
    return x * env(len(x), 0.002, 0.03, 0.6, 0.1)


SFX = {name[4:]: fn for name, fn in globals().items() if name.startswith("sfx_") and callable(fn)}


# ----------------------------------------------------------------------------- music

def kick(n_dur=0.35):
    d = n_dur
    return mix(sine(sweep(150, 42, d, 0.3)) * perc(int(d * SR), 0.12) * 1.1, lowpass(noise(0.01), 4000) * 0.2)


def snare(d=0.22):
    body = sine(np.full(int(d * SR), 190.0)) * perc(int(d * SR), 0.05) * 0.6
    sn = highpass(noise(d), 1200) * perc(int(d * SR), 0.08) * 0.7
    return body + sn


def hat(d=0.06, open_=False):
    x = highpass(noise(d if not open_ else 0.25), 7000)
    return x * perc(len(x), 0.012 if not open_ else 0.08) * 0.35


def chord_notes(root: str, kind: str) -> list[float]:
    r = note(root)
    iv = {"maj": [0, 4, 7], "min": [0, 3, 7], "maj7": [0, 4, 7, 11], "min7": [0, 3, 7, 10],
          "sus2": [0, 2, 7], "add9": [0, 4, 7, 14], "dom7": [0, 4, 7, 10]}[kind]
    return [r * 2 ** (i / 12) for i in iv]


def render_song(bpm, progression, style, bars_per_chord=1, repeats=2):
    beat = 60.0 / bpm
    bar = beat * 4
    total_bars = len(progression) * bars_per_chord * repeats
    length = total_bars * bar
    n = int(round(length * SR))
    # One spare bar catches notes/echoes ringing past the loop end; it is folded back onto the start.
    n_ext = n + int(bar * SR) * 2
    drums, bass, pads, lead = (np.zeros(n_ext) for _ in range(4))
    k, s, h, ho = kick(), snare(), hat(), hat(open_=True)

    for b in range(total_bars):
        t0 = b * bar
        root, kind = progression[(b // bars_per_chord) % len(progression)]
        notes = chord_notes(root, kind)
        # drums
        if style == "menu":
            for q in (0, 2):
                place(drums, k * 0.8, t0 + q * beat)
            place(drums, s * 0.6, t0 + 1 * beat)
            place(drums, s * 0.6, t0 + 3 * beat)
            for e in range(8):
                place(drums, h * (0.7 if e % 2 else 1.0), t0 + e * beat / 2)
        elif style == "shores":
            for q in (0, 1.5, 2, 2.75):
                place(drums, k, t0 + q * beat)
            place(drums, s, t0 + beat)
            place(drums, s, t0 + 3 * beat)
            for e in range(16):
                place(drums, h * (1.0 if e % 4 == 2 else 0.55), t0 + e * beat / 4)
            place(drums, ho, t0 + 3.5 * beat)
        elif style == "abyss":
            for q in range(4):
                place(drums, k * 1.1, t0 + q * beat)
            place(drums, s * 0.9, t0 + beat)
            place(drums, s * 0.9, t0 + 3 * beat)
            if b % 2 == 1:
                place(drums, s * 0.5, t0 + 3.75 * beat)
            for e in range(16):
                place(drums, h * (0.9 if e % 2 else 0.4), t0 + e * beat / 4)
        elif style == "results":
            place(drums, k * 0.7, t0)
            place(drums, k * 0.5, t0 + 2.5 * beat)
            place(drums, s * 0.45, t0 + 2 * beat)
            for e in range(8):
                place(drums, h * 0.6, t0 + e * beat / 2)

        # bass
        r = notes[0] / 4 if style != "menu" else notes[0] / 4
        if style in ("shores", "menu"):
            pattern = [(0, 0.45, r), (0.75, 0.2, r), (1.5, 0.45, r * 1.5), (2.5, 0.45, r), (3.25, 0.2, r * 2), (3.5, 0.4, r * 1.5)]
        elif style == "abyss":
            pattern = [(e * 0.5, 0.22, r * (2 if e % 4 == 3 else 1)) for e in range(8)]
        else:
            pattern = [(0, 1.8, r), (2, 1.8, r * 1.5)]
        for at, dur, f in pattern:
            seg = int(dur * beat * SR)
            wave_ = (saw(np.full(seg, f)) * 0.6 + square(np.full(seg, f), soft=2) * 0.3) if style == "abyss" else (
                tri(np.full(seg, f)) * 0.8 + square(np.full(seg, f), soft=1.5) * 0.25)
            place(bass, wave_ * env(seg, 0.004, 0.06, 0.7, 0.05), t0 + at * beat)

        # pads (chord per bar)
        seg = int(bar * SR)
        pad = sum(saw(np.full(seg, f)) + saw(np.full(seg, f * 1.004)) for f in notes) / (2 * len(notes))
        place(pads, pad * env(seg, 0.08, 0.2, 0.8, 0.12), t0)

        # lead / arpeggio
        if style == "menu":
            arp = notes + [notes[1] * 2]
            for e in range(8):
                f = arp[e % len(arp)] * 2
                seg = int(beat / 2 * SR * 0.9)
                tone = tri(np.full(seg, f)) * 0.5 + sine(np.full(seg, f * 2)) * 0.15
                place(lead, tone * perc(seg, 0.12), t0 + e * beat / 2)
        elif style == "shores":
            arp = [notes[0] * 2, notes[1] * 2, notes[2] * 2, notes[1] * 4, notes[2] * 2, notes[1] * 2]
            for e in range(16):
                if (b % 4 == 3 and e >= 12):
                    continue
                f = arp[e % len(arp)]
                seg = int(beat / 4 * SR * 0.85)
                tone = square(np.full(seg, f), duty=0.25, soft=3) * 0.3 + sine(np.full(seg, f)) * 0.25
                place(lead, tone * perc(seg, 0.06), t0 + e * beat / 4)
        elif style == "abyss":
            arp = [notes[0] * 2, notes[2] * 2, notes[0] * 4, notes[1] * 2]
            for e in range(16):
                f = arp[(e * 3) % len(arp)]
                seg = int(beat / 4 * SR * 0.7)
                tone = saw(np.full(seg, f)) * 0.3
                place(lead, tone * perc(seg, 0.05), t0 + e * beat / 4)
        elif style == "results":
            for e, idx in enumerate([0, 1, 2, 1]):
                f = notes[idx] * 2
                seg = int(beat * SR * 0.95)
                tone = sine(np.full(seg, f)) * 0.4 + tri(np.full(seg, f * 2)) * 0.1
                place(lead, tone * perc(seg, 0.4), t0 + e * beat)

    pads = lowpass_static(pads, 1400 if style != "abyss" else 900)
    bass = lowpass_static(bass, 900)
    lead = delay(lead, beat * 0.75, 0.3, 0.25)[:n_ext]
    full = drums * 0.55 + bass * 0.55 + pads * 0.35 + lead * 0.45
    # Fold everything past the loop end back onto the start: playback then sounds exactly as if the
    # song continued, so the loop point has no click or dropped tail.
    out = full[:n].copy()
    out[: n_ext - n] += full[n:]
    out -= out.mean()
    return normalize(out, 0.8)


MUSIC = {
    "menu": dict(bpm=104, style="menu", repeats=2,
                 progression=[("C4", "maj7"), ("A3", "min7"), ("F3", "maj7"), ("G3", "dom7")]),
    "shores": dict(bpm=148, style="shores", repeats=2,
                   progression=[("D4", "maj"), ("B3", "min"), ("G3", "maj"), ("A3", "sus2"),
                                ("D4", "maj"), ("F#3", "min"), ("G3", "add9"), ("A3", "dom7")]),
    "abyss": dict(bpm=156, style="abyss", repeats=2,
                  progression=[("A3", "min"), ("A3", "min"), ("F3", "maj"), ("G3", "maj"),
                               ("A3", "min"), ("C4", "maj"), ("E3", "min"), ("E3", "maj")]),
    "results": dict(bpm=96, style="results", repeats=2,
                    progression=[("F3", "maj7"), ("G3", "dom7"), ("E3", "min7"), ("A3", "min7")]),
}


def main():
    (ROOT / "sfx").mkdir(parents=True, exist_ok=True)
    (ROOT / "music").mkdir(parents=True, exist_ok=True)
    for name, fn in sorted(SFX.items()):
        x = fade_edges(normalize(fn(), 0.85))
        write(ROOT / "sfx" / f"{name}.wav", x)
        print(f"sfx   {name:14s} {len(x) / SR:5.2f}s")
    for name, spec in MUSIC.items():
        x = render_song(spec["bpm"], spec["progression"], spec["style"], repeats=spec["repeats"])
        # 22.05 kHz keeps loops small; music has little content above 10 kHz.
        down = lowpass_static(lowpass_static(x, 9000), 9000)[::2]
        write(ROOT / "music" / f"{name}.wav", down, SR // 2)
        print(f"music {name:14s} {len(down) / (SR // 2):5.2f}s  ({spec['bpm']} bpm)")


if __name__ == "__main__":
    main()
