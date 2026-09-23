#!/usr/bin/env python3
"""Builds the Shop's sound packs from nothing but arithmetic.

Every tone is synthesised here, so there is nothing to license and a pack can be
rebuilt or retuned by editing this file. Each pack writes three mono 16-bit WAVs
into `LCVI DECA Study App/Resources/`, named the way `SoundEffects` looks for
them: `answer-correct-<pack>.wav`, `answer-wrong-<pack>.wav` and
`badge-celebration-<pack>.wav`. The intro keeps the default sound in every pack.

**Every clip is level-matched to the default tone it replaces**, by A-weighted
momentary loudness (a 400 ms window), which is how `SoundEffects`' volume table
was matched in the first place. The player applies the same per-cue volume to
every pack, so a pack that is louder in the file is louder in the app: before
this script, Chime's correct tone was 4.3 dB over the default's. `--chime`
re-levels those three files too. Quiet is the one pack set below the default,
by 8 dB, because being quieter is what it is for.

Musical rules, so a new pack stays in the family:
- correct rises, two notes, under a second;
- wrong falls gently or sits low, soft attack, never harsh. The app's rule is
  that nothing aimed at a student is harsher than concern;
- the badge is a short arpeggio that rings out, under 2.6 s like the default.

Run from the repo root: python3 Scripts/make_sound_packs.py [--chime]
"""

import sys
from pathlib import Path

import numpy as np
from scipy.io import wavfile
from scipy.signal import bilinear, butter, fftconvolve, lfilter, sosfilt

FS = 44100
ROOT = Path(__file__).resolve().parent.parent / "LCVI DECA Study App" / "Resources"
RNG = np.random.default_rng(1729)  # fixed, so a rebuild is byte-identical

# Default tones' A-weighted momentary loudness, measured off the shipped files.
TARGET = {"correct": -18.1, "wrong": -23.1, "celebration": -12.3}
QUIET_OFFSET = -8.0
PEAK_CEILING = 10 ** (-1.0 / 20)  # -1 dBFS


def note(name):
    """Frequency of a note like 'C5' or 'F#4'."""
    names = {"C": 0, "C#": 1, "D": 2, "D#": 3, "E": 4, "F": 5, "F#": 6,
             "G": 7, "G#": 8, "A": 9, "A#": 10, "B": 11}
    pitch, octave = name[:-1], int(name[-1])
    return 440.0 * 2 ** ((names[pitch] + 12 * (octave + 1) - 69) / 12)


def t_axis(dur):
    return np.arange(int(dur * FS)) / FS


def fade(x, attack=0.002, release=0.02):
    a, r = int(attack * FS), int(release * FS)
    env = np.ones(len(x))
    if a:
        env[:a] = np.linspace(0, 1, a)
    if r:
        env[-r:] *= np.linspace(1, 0, r)
    return x * env


def place(buffer, sound, at):
    i = int(at * FS)
    end = min(len(buffer), i + len(sound))
    buffer[i:end] += sound[: end - i]


# ---------------------------------------------------------------- instruments

def modal(freq, dur, partials, attack=0.002, click=0.0, click_tone=4000):
    """A struck object: sine partials, each with its own decay."""
    t = t_axis(dur)
    x = np.zeros_like(t)
    for ratio, amp, decay in partials:
        phase = RNG.uniform(0, 2 * np.pi)
        x += amp * np.sin(2 * np.pi * freq * ratio * t + phase) * np.exp(-t / decay)
    if click:
        n = int(0.006 * FS)
        burst = RNG.standard_normal(n) * np.exp(-np.arange(n) / (0.0015 * FS))
        sos = butter(2, click_tone, "low", fs=FS, output="sos")
        x[:n] += click * sosfilt(sos, burst)
    return fade(x, attack, 0.015)


def glass(freq, dur):
    # Wine-glass modes are inharmonic; the detuned pair on the fundamental
    # beats slowly, which is the shimmer a real glass has.
    t = t_axis(dur)
    x = modal(freq, dur, [(1.0, 1.0, 1.1), (2.32, 0.32, 0.45),
                          (4.25, 0.12, 0.2), (6.63, 0.05, 0.1)], attack=0.004)
    x += 0.45 * np.sin(2 * np.pi * freq * 1.0016 * t) * np.exp(-t / 1.0)
    return fade(x, 0.004, 0.02)


def marimba(freq, dur):
    # A tuned bar sits near 1 : 4 : 10, and a soft mallet adds a dull knock.
    decay = 0.55 * (440 / freq) ** 0.4
    return modal(freq, dur, [(1.0, 1.0, decay), (3.93, 0.22, decay * 0.25),
                             (9.2, 0.06, decay * 0.1)], attack=0.0015,
                 click=0.25, click_tone=1800)


def kalimba(freq, dur):
    # A tine: a pure fundamental, a quick metallic overtone near 5.9x, and a
    # faint octave that rings under it.
    return modal(freq, dur, [(1.0, 1.0, 0.9), (2.0, 0.08, 0.35),
                             (5.93, 0.16, 0.06)], attack=0.001,
                 click=0.18, click_tone=6000)


def harp(freq, dur, brightness=0.35, damping=0.996):
    """Karplus-Strong pluck: a noise burst circulating in a tuned delay line.

    The two-point average is the string's loss and adds half a sample of delay;
    a first-order allpass supplies the fractional remainder, so the plucks sit
    in tune with each other rather than up to 15 cents off.
    """
    n = int(dur * FS)
    delay = FS / freq - 0.5
    whole = int(np.floor(delay))
    frac = delay - whole
    if frac < 0.1:  # keep the allpass coefficient well away from its pole
        whole -= 1
        frac += 1
    coef = (1 - frac) / (1 + frac)
    sos = butter(1, 1500 + 6000 * brightness, "low", fs=FS, output="sos")
    buf = np.zeros(n)
    burst = sosfilt(sos, RNG.uniform(-1, 1, whole))
    # Centred, because the averaging loop passes DC untouched: an off-centre
    # burst leaves an offset that builds up across overlapping plucks (it
    # reached 0.033 on the badge before this line).
    buf[:whole] = burst - burst.mean()
    x1 = y1 = 0.0
    for i in range(whole, n):
        prev = buf[i - whole - 1] if i - whole - 1 >= 0 else 0.0
        s = damping * 0.5 * (buf[i - whole] + prev)
        y = coef * s + x1 - coef * y1
        x1, y1 = s, y
        buf[i] = y
    return fade(buf * 1.2, 0.001, 0.03)


def keys(freq, dur):
    """A soft electric piano: 1:1 FM whose brightness falls as it rings."""
    t = t_axis(dur)
    index = 1.6 * np.exp(-t / 0.22) + 0.25
    body = np.sin(2 * np.pi * freq * t + index * np.sin(2 * np.pi * freq * t))
    tine = 0.05 * np.sin(2 * np.pi * freq * 14 * t) * np.exp(-t / 0.025)
    x = (body * np.exp(-t / 1.1) + tine)
    return fade(x, 0.003, 0.03)


def tap(freq, dur):
    """A soft blip for the Quiet pack: a sine and a whisper of its octave."""
    t = t_axis(dur)
    env = np.exp(-t / 0.07) * (1 - np.exp(-t / 0.004))
    x = (np.sin(2 * np.pi * freq * t) + 0.12 * np.sin(4 * np.pi * freq * t)) * env
    return fade(x, 0.004, 0.01)


# ------------------------------------------------------------------ the room

def room(x, rt60=0.9, wet=0.16, tone=4500):
    """A small, damped room so tones sit somewhere rather than in a void."""
    n = int(rt60 * FS)
    t = np.arange(n) / FS
    ir = RNG.standard_normal(n) * np.exp(-6.91 * t / rt60)
    ir = sosfilt(butter(2, tone, "low", fs=FS, output="sos"), ir)
    ir[: int(0.012 * FS)] = 0  # predelay
    ir /= np.sqrt(np.sum(ir ** 2))
    tail = fftconvolve(x, ir)[: len(x)]
    return (1 - wet) * x + wet * tail


# ----------------------------------------------------------------- loudness

def a_weighting():
    f1, f2, f3, f4 = 20.598997, 107.65265, 737.86223, 12194.217
    num = [(2 * np.pi * f4) ** 2 * (10 ** (1.9997 / 20)), 0, 0, 0, 0]
    den = np.polymul([1, 4 * np.pi * f4, (2 * np.pi * f4) ** 2],
                     [1, 4 * np.pi * f1, (2 * np.pi * f1) ** 2])
    den = np.polymul(np.polymul(den, [1, 2 * np.pi * f3]), [1, 2 * np.pi * f2])
    return bilinear(num, den, FS)


A_B, A_A = a_weighting()
DC_BLOCK = butter(2, 25, "high", fs=FS, output="sos")


def loudness(x):
    y = lfilter(A_B, A_A, x)
    win, hop = int(0.4 * FS), int(0.01 * FS)
    if len(y) <= win:
        return 20 * np.log10(np.sqrt(np.mean(y ** 2)) + 1e-12)
    peak = max(np.sqrt(np.mean(y[i:i + win] ** 2)) for i in range(0, len(y) - win, hop))
    return 20 * np.log10(peak + 1e-12)


def level(x, target_db):
    """Scale to the target loudness. If that would clip, a soft knee takes the
    peaks down rather than the whole clip, then the gain is re-trimmed."""
    for _ in range(6):
        x = x * 10 ** ((target_db - loudness(x)) / 20)
        peak = np.max(np.abs(x))
        if peak <= PEAK_CEILING:
            return x
        knee = PEAK_CEILING * 0.7
        over = np.abs(x) > knee
        x[over] = np.sign(x[over]) * (knee + (PEAK_CEILING - knee)
                                      * np.tanh((np.abs(x[over]) - knee) / (PEAK_CEILING - knee)))
    return x


def write(name, x):
    x = np.clip(x, -1, 1)
    wavfile.write(ROOT / name, FS, (x * 32767).astype(np.int16))


# ------------------------------------------------------------------- phrases

def phrase(instrument, notes, total, gap_scale=1.0):
    """notes: (name or [names], start seconds, duration seconds)."""
    buf = np.zeros(int(total * FS))
    for names, start, dur in notes:
        names = names if isinstance(names, list) else [names]
        for n in names:
            place(buf, instrument(note(n), dur) / len(names) ** 0.5, start * gap_scale)
    return buf


PACKS = {
    "glass": dict(
        inst=glass, rt60=1.1, wet=0.2,
        correct=[("A5", 0.00, 0.9), ("E6", 0.09, 0.9)], correct_len=1.0,
        wrong=[("E5", 0.00, 0.6), ("C#5", 0.12, 0.6)], wrong_len=0.8,
        celebration=[("C6", 0.00, 1.8), ("E6", 0.11, 1.8), ("G6", 0.22, 1.8),
                     ("C7", 0.33, 2.0)], celebration_len=2.4,
    ),
    "marimba": dict(
        inst=marimba, rt60=0.7, wet=0.14,
        correct=[("C5", 0.00, 0.6), ("G5", 0.08, 0.7)], correct_len=0.85,
        wrong=[("E4", 0.00, 0.5), ("C#4", 0.13, 0.55)], wrong_len=0.75,
        celebration=[("C5", 0.00, 0.6), ("E5", 0.08, 0.6), ("G5", 0.16, 0.6),
                     ("C6", 0.24, 0.8), ("E6", 0.32, 0.8),
                     (["C5", "G5", "C6"], 0.52, 1.4)], celebration_len=2.2,
    ),
    "kalimba": dict(
        inst=kalimba, rt60=0.8, wet=0.16,
        correct=[("D5", 0.00, 0.8), ("A5", 0.09, 0.9)], correct_len=1.0,
        wrong=[("A4", 0.00, 0.6), ("F#4", 0.13, 0.65)], wrong_len=0.8,
        celebration=[("D5", 0.00, 1.0), ("F#5", 0.09, 1.0), ("A5", 0.18, 1.0),
                     ("B5", 0.27, 1.0), ("D6", 0.36, 1.6)], celebration_len=2.2,
    ),
    "harp": dict(
        inst=harp, rt60=1.0, wet=0.18,
        correct=[("G4", 0.00, 0.9), ("D5", 0.08, 0.95)], correct_len=1.0,
        wrong=[("D4", 0.00, 0.7), ("B3", 0.14, 0.7)], wrong_len=0.85,
        celebration=[(n, 0.045 * i, 1.8 - 0.045 * i) for i, n in enumerate(
            ["C4", "D4", "E4", "G4", "A4", "C5", "D5", "E5", "G5", "A5", "C6"])]
        + [(["C5", "E5", "G5"], 0.55, 1.6)], celebration_len=2.4,
    ),
    "keys": dict(
        inst=keys, rt60=0.9, wet=0.15,
        correct=[(["C5", "E5"], 0.00, 0.8), (["E5", "G5", "C6"], 0.11, 0.85)], correct_len=1.0,
        wrong=[("A4", 0.00, 0.55), ("F#4", 0.14, 0.6)], wrong_len=0.8,
        celebration=[("C4", 0.00, 2.0), ("E4", 0.10, 1.9), ("G4", 0.20, 1.8),
                     ("B4", 0.30, 1.7), ("D5", 0.40, 1.6)], celebration_len=2.4,
    ),
    "quiet": dict(
        inst=tap, rt60=0.5, wet=0.1, offset=QUIET_OFFSET,
        correct=[("E5", 0.00, 0.25), ("A5", 0.07, 0.3)], correct_len=0.45,
        wrong=[("A3", 0.00, 0.35)], wrong_len=0.45,
        celebration=[("E5", 0.00, 0.3), ("A5", 0.08, 0.3), ("C#6", 0.16, 0.3),
                     ("E6", 0.24, 0.5)], celebration_len=0.9,
    ),
}

FILES = {"correct": "answer-correct", "wrong": "answer-wrong", "celebration": "badge-celebration"}


def build():
    for pack, spec in PACKS.items():
        for cue, stem in FILES.items():
            x = phrase(spec["inst"], spec[cue], spec[f"{cue}_len"])
            x = room(x, spec["rt60"], spec["wet"])
            x = sosfilt(DC_BLOCK, x)
            # Long enough that a tone still ringing at the cut dies away
            # rather than stopping.
            x = fade(x, 0.001, 0.3 if cue == "celebration" else 0.15)
            target = TARGET[cue] + spec.get("offset", 0.0)
            x = level(x, target)
            write(f"{stem}-{pack}.wav", x)
            print(f"{stem}-{pack}.wav  {len(x) / FS:4.2f}s  loudness {loudness(x):6.1f} dB "
                  f"(target {target:6.1f})  peak {20 * np.log10(np.max(np.abs(x))):5.1f} dBFS")


def relevel_chime():
    for cue, stem in FILES.items():
        path = ROOT / f"{stem}-chime.wav"
        _, raw = wavfile.read(path)
        x = raw.astype(float) / 32768
        before = loudness(x)
        x = level(x, TARGET[cue])
        write(path.name, x)
        print(f"{path.name}  {before:6.1f} -> {loudness(x):6.1f} dB")


if __name__ == "__main__":
    build()
    if "--chime" in sys.argv:
        relevel_chime()
