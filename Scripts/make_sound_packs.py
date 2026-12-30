#!/usr/bin/env python3
"""Cuts every sound in the app from recordings of real instruments.

Nothing here is generated: a note is a recording, moved by a few semitones at
most, and the room you hear is the one it was recorded in. Two earlier versions
were synthesised, the second from careful models of the same instruments, and
both were turned down for sounding artificial.

The recordings are all CC0 (public domain), so the app can ship them and owes no
credit. They are listed in `sound_sources.json` with where each came from, and
are fetched once into ~/Library/Caches/glass-sound-sources and checked against
their hashes. Anything added has to be CC0 as well. The well-known free Rhodes
recordings are not (non-commercial only), which is why Keys is a grand piano.

It writes AAC into `LCVI DECA Study App/Resources/`, named the way
`SoundEffects` looks for them: `answer-correct-<pack>-<take>.m4a`,
`answer-wrong-<pack>-<take>.m4a` and `badge-celebration-<pack>.m4a`. The default
pack has no `<pack>` part, and it alone has `app-intro.m4a`.

Musical rules, so a new pack stays in the family:
- correct rises, two notes;
- wrong falls gently, lower and softer. The app's rule is that nothing aimed at
  a student is harsher than concern;
- the badge climbs and resolves at 1.07 s, when the badge lands and presents
  itself in `CelebrationOverlay`;
- the intro peaks at 2.40 s, which every launch intro is timed to.

Run from the repo root: python3 Scripts/make_sound_packs.py [pack ...]
Add --wav <folder> to also keep uncompressed copies for measuring.
"""

import argparse
import hashlib
import json
import subprocess
import tempfile
import zlib
from concurrent.futures import ProcessPoolExecutor
from fractions import Fraction
from functools import lru_cache
from pathlib import Path

import numpy as np
from scipy.io import wavfile
from scipy.ndimage import minimum_filter1d
from scipy.signal import bilinear, butter, lfilter, resample_poly, sosfiltfilt

FS = 48000  # what iPhone speakers run at, so the phone never resamples
HERE = Path(__file__).resolve().parent
RESOURCES = HERE.parent / "LCVI DECA Study App" / "Resources"
CACHE = Path.home() / "Library/Caches/glass-sound-sources"
SOURCES = json.loads((HERE / "sound_sources.json").read_text())

# A-weighted loudness in the loudest 400 ms, as played: the app adds no gain.
# The right answer and the badge sit 2 dB under the old synthesised ones, because
# a real hit has a sharper peak and every take has to reach the same level.
TARGET = {"correct": -20.0, "wrong": -30.0, "celebration": -21.0, "intro": -20.0}
QUIET_OFFSET = -8.0
PEAK_CEILING = 10 ** (-1.5 / 20)
TAKES = {"correct": 4, "wrong": 3, "celebration": 1, "intro": 1}
STEMS = {"correct": "answer-correct", "wrong": "answer-wrong",
         "celebration": "badge-celebration", "intro": "app-intro"}
BADGE_LANDS = 1.07
INTRO_PEAK = 2.40


def midi(name):
    names = {"C": 0, "C#": 1, "D": 2, "D#": 3, "E": 4, "F": 5, "F#": 6,
             "G": 7, "G#": 8, "A": 9, "A#": 10, "B": 11}
    return names[name[:-1]] + 12 * (int(name[-1]) + 1)


# -------------------------------------------------------------- the recordings

def fetch(name):
    """The recording's path, downloading it the first time."""
    source = SOURCES[name]
    path = CACHE / f"{source['sha256'][:12]}{Path(name).suffix}"
    if not path.exists():
        CACHE.mkdir(parents=True, exist_ok=True)
        part = path.with_suffix(".part")
        subprocess.run(["curl", "-sfL", "--retry", "3", "-o", str(part), source["url"]], check=True)
        if hashlib.sha256(part.read_bytes()).hexdigest() != source["sha256"]:
            part.unlink()
            raise SystemExit(f"{name} is not the file this script was written for")
        part.rename(path)
    return path


@lru_cache(maxsize=None)
def recording(name, begin=None, length=None):
    """Stereo samples at 48 kHz, starting just ahead of the hit."""
    command = ["ffmpeg", "-v", "error"]
    if begin is not None:
        command += ["-ss", str(begin), "-t", str(length)]
    raw = subprocess.run(command + ["-i", str(fetch(name)), "-ac", "2", "-ar", str(FS),
                                    "-f", "f32le", "-"], check=True, capture_output=True).stdout
    x = np.frombuffer(raw, np.float32).astype(float).reshape(-1, 2).T
    level_ = np.abs(x).max(axis=0)
    hit = int(np.argmax(level_ > level_.max() * 0.03))
    return x[:, max(0, hit - int(0.003 * FS)):]


def play(source, semitones, length):
    """One recorded note, moved by changing its speed as a tape would, which
    keeps the attack intact where a pitch shifter would smear it."""
    x = recording(*source)[:, : int((length + 0.5) * FS * 2 ** (max(semitones, 0) / 12)) + FS]
    ratio = Fraction(2 ** (-semitones / 12)).limit_denominator(600)
    if ratio != 1:
        x = resample_poly(x, ratio.numerator, ratio.denominator, axis=1)
    x = x[:, : int(length * FS)].copy()
    ramp = int(0.0015 * FS)
    x[:, :ramp] *= np.linspace(0, 1, ramp)
    return x


# --------------------------------------------------------------- instruments
# Each is a list of (sounding pitch in MIDI, cents measured, recording). The
# library names some instruments an octave below what they sound, so these are
# measured pitches and not file names. A note uses the nearest recording, and
# `layer` picks among several made at different strengths.

def upright(layer):
    return [(midi(n) + 12, c, (f"knight_vl{layer}_{n}.wav",)) for n, c in
            [("C#2", 0), ("D#2", 6), ("F2", -3), ("G2", -2), ("A2", 0), ("B2", 0), ("C#3", 0),
             ("D#3", 4), ("F3", 1), ("G3", 2), ("A3", 2), ("B3", 6), ("C#4", 5), ("D#4", 1),
             ("F4", 4), ("G4", 2), ("A4", 4), ("B4", 9)]]


STEINWAY = [(midi(n), c, (f"steinway_vl2_{n}.wav",)) for n, c in
            [("D2", 0), ("E2", -3), ("F#2", 0), ("G#2", 0), ("A#2", 0), ("C3", -1), ("D3", 0),
             ("E3", -3), ("F#3", -4), ("G#3", -3), ("A#3", -4), ("C4", -2), ("D4", -5),
             ("E4", -4), ("F#4", -3), ("G#4", -3), ("A#4", -2), ("C5", -7), ("D5", -5),
             ("E5", 0), ("F#5", -2), ("G#5", -1), ("A#5", -3)]]

HARP = [(midi(n), c, (f"harp_{n}.wav",)) for n, c in
        [("E3", -5), ("G3", -11), ("B3", -14), ("D4", -13), ("F4", -1), ("A4", -9),
         ("C5", -11), ("E5", -12), ("G5", -5), ("B5", -8), ("D6", -7)]]

CHIMES = [(midi(n) + 12, c, (f"chime_{n}.wav",)) for n, c in
          [("C4", 1), ("D4", 0), ("E4", 3), ("F#4", 5), ("G#4", 3), ("A4", 1), ("C5", 1),
           ("D5", -3), ("E5", 4), ("F#5", 2), ("G#5", 5), ("A#5", 3)]]


def marimba(layer):
    return [(midi(n) + 12, c, (f"marimba_{layer}_{n}.wav",)) for n, c in
            [("G2", 0), ("B2", 0), ("F3", 0), ("C4", 4), ("G4", -2), ("B4", 0)]]


KALIMBA = [(midi("B3"), -9, ("kalimba_k8.wav",)), (midi("C#4"), 20, ("kalimba_k7.wav",)),
           (midi("D#4"), -8, ("kalimba_k9.wav",)),
           (midi("F#4"), 14, ("kalimba_k10.wav",)), (midi("F#4"), 16, ("kalimba_k5.wav",)),
           (midi("B4"), 18, ("kalimba_k12.wav",)), (midi("B4"), 18, ("kalimba_k3.wav",)),
           (midi("D#5"), 27, ("kalimba_k13.wav",)), (midi("F#5"), 36, ("kalimba_k14.wav",))]

# Two wine glasses, tapped over and over by the same person.
GLASS = ([(midi("C#5"), 18, ("wine_glasses.mp3", at, 2.6)) for at in (0.52, 7.24, 14.48)]
         + [(midi("G#5"), -31, ("wine_glasses.mp3", at, 2.6)) for at in (22.98, 35.81, 31.67)])

# A log drum, played soft, medium and firm.
WOOD = [(midi("D#3"), c, (f"log_v{v}.wav",)) for v, c in ((1, 12), (2, 8), (3, 2))]

BOWED_GLASS = [(midi("D#5"), 28, ("bowed_glass1.wav",)), (midi("F#5"), -10, ("bowed_glass2.wav",)),
               (midi("B5"), -43, ("bowed_glass3.wav",)), (midi("D6"), 4, ("bowed_glass4.wav",))]


def choose(instrument, pitch, take):
    """The nearest recording, going round those equally near by take."""
    gap = min(abs(m - pitch) for m, _, _ in instrument)
    near = [r for r in instrument if abs(r[0] - pitch) == gap]
    return near[take % len(near)]


# --------------------------------------------------------------- the player

class Hand:
    """One performance: the same phrase never comes out quite the same twice."""

    def __init__(self, seed):
        self.rng = np.random.default_rng(zlib.crc32(seed.encode()))

    def shift(self, by):
        return by * np.clip(self.rng.standard_normal(), -2, 2)


# ----------------------------------------------------------------- loudness

def a_weighting():
    f1, f2, f3, f4 = 20.598997, 107.65265, 737.86223, 12194.217
    num = [(2 * np.pi * f4) ** 2 * (10 ** (1.9997 / 20)), 0, 0, 0, 0]
    den = np.polymul([1, 4 * np.pi * f4, (2 * np.pi * f4) ** 2],
                     [1, 4 * np.pi * f1, (2 * np.pi * f1) ** 2])
    den = np.polymul(np.polymul(den, [1, 2 * np.pi * f3]), [1, 2 * np.pi * f2])
    return bilinear(num, den, FS)


A_B, A_A = a_weighting()


def loudness(x):
    """Loudest 400 ms, A-weighted, of the mix a single speaker would play."""
    y = lfilter(A_B, A_A, np.atleast_2d(x).mean(axis=0)) ** 2
    win, hop = int(0.4 * FS), int(0.01 * FS)
    if len(y) <= win:
        return 10 * np.log10(np.mean(y) + 1e-12)
    total = np.concatenate([[0], np.cumsum(y)])
    ends = np.arange(win, len(total), hop)
    return 10 * np.log10(np.max(total[ends] - total[ends - win]) / win + 1e-12)


# ------------------------------------------------------------------- phrases
# A note is (name, start in seconds, level in dB). Notes ring until the clip ends.

def climb(names, end, soft, loud, start=0.02):
    """A run that leans forward a little and grows as it goes."""
    steps = np.linspace(0, 1, len(names))
    return [(n, start + (end - start) * s ** 0.88, soft + (loud - soft) * s)
            for n, s in zip(names, steps)]


def lands(names, level, at=BADGE_LANDS, roll=0.016):
    """A chord rolled from the bottom, as two hands would."""
    return [(n, at + roll * i, level - (0 if i in (0, len(names) - 1) else 3))
            for i, n in enumerate(names)]


PACKS = {
    # An instrument is a list, or one list per take where there are several
    # strengths to choose from. `low` is where rumble under the notes is cut.
    "default": dict(
        correct=[upright(2)], wrong=[upright(1)], celebration=[upright(2)], low=90,
        notes=dict(
            correct=[("C5", 0.00, -4), ("E5", 0.105, -7), ("G5", 0.112, 0)],
            wrong=[("F4", 0.00, 0), ("D4", 0.155, -1)],
            celebration=climb(["C3", "G3", "C4", "E4", "G4", "B4", "D5"], 0.88, -9, -4)
            + lands(["C3", "G3", "E4", "C5", "E5", "G5"], 0)),
        length=dict(correct=1.9, wrong=1.4, celebration=3.8)),
    "chime": dict(
        correct=[CHIMES], wrong=[CHIMES], celebration=[CHIMES], low=250,
        notes=dict(
            correct=[("D5", 0.00, -3), ("A5", 0.120, 0)],
            wrong=[("F#5", 0.00, 0), ("D5", 0.175, -1)],
            celebration=climb(["D5", "F#5", "A5", "C#6", "E6"], 0.86, -7, -4)
            + lands(["D5", "A5", "D6", "F#6"], 0, roll=0.03)),
        length=dict(correct=1.9, wrong=1.5, celebration=3.6)),
    "glass": dict(
        correct=[GLASS], wrong=[GLASS], celebration=[GLASS], low=330,
        notes=dict(
            correct=[("C#5", 0.00, -3), ("G#5", 0.115, 0)],
            wrong=[("C#5", 0.00, 0), ("A#4", 0.170, -1)],
            celebration=climb(["C#5", "F5", "G#5", "A#5"], 0.82, -7, -4)
            + lands(["C#5", "G#5", "C#6"], 0, roll=0.035)),
        length=dict(correct=1.8, wrong=1.4, celebration=3.2)),
    "marimba": dict(
        correct=[marimba("med"), marimba("loud")], wrong=[marimba("med"), marimba("soft")],
        celebration=[marimba("loud")], low=110,
        notes=dict(
            correct=[("C5", 0.00, -3), ("G5", 0.095, 0)],
            wrong=[("F4", 0.00, 0), ("D4", 0.155, -1)],
            celebration=climb(["C4", "E4", "G4", "C5", "D5", "E5", "G5"], 0.92, -7, -3)
            + lands(["C4", "G4", "E5", "C6"], 0, roll=0.012)),
        length=dict(correct=1.3, wrong=1.2, celebration=2.6)),
    "kalimba": dict(
        correct=[KALIMBA], wrong=[KALIMBA], celebration=[KALIMBA], low=120,
        notes=dict(
            correct=[("B4", 0.00, -3), ("F#5", 0.110, 0)],
            wrong=[("F#4", 0.00, 0), ("D#4", 0.165, -1)],
            celebration=climb(["B3", "F#4", "B4", "D#5", "C#5", "F#5"], 0.88, -6, -3)
            + lands(["F#4", "B4", "D#5", "B5"], 0, roll=0.022)),
        length=dict(correct=1.5, wrong=1.3, celebration=2.8)),
    "harp": dict(
        correct=[HARP], wrong=[HARP], celebration=[HARP], low=90,
        notes=dict(
            correct=[("A4", 0.00, -3), ("E5", 0.105, 0)],
            wrong=[("F4", 0.00, 0), ("D4", 0.165, -1)],
            celebration=climb(["G3", "A3", "B3", "D4", "E4", "G4", "A4", "B4", "D5", "E5", "G5"],
                              0.96, -9, -3)
            + lands(["G3", "D4", "B4", "G5", "B5"], 0, roll=0.024)),
        length=dict(correct=1.9, wrong=1.5, celebration=3.8)),
    "keys": dict(
        correct=[STEINWAY], wrong=[STEINWAY], celebration=[STEINWAY], low=60,
        notes=dict(
            correct=[("C4", 0.00, -5), ("G4", 0.006, -5), ("B4", 0.122, -5), ("E5", 0.128, 0)],
            wrong=[("A3", 0.00, 0), ("F#3", 0.170, -1)],
            celebration=climb(["C3", "G3", "B3", "D4", "E4", "G4"], 0.86, -8, -4)
            + lands(["C3", "G3", "E4", "B4", "D5", "G5"], 0, roll=0.014)),
        length=dict(correct=1.9, wrong=1.5, celebration=3.8)),
    "quiet": dict(
        correct=[WOOD], wrong=[WOOD[:2]], celebration=[WOOD], low=150, offset=QUIET_OFFSET,
        notes=dict(
            correct=[("D#4", 0.00, -3), ("G#4", 0.090, 0)],
            wrong=[("C4", 0.00, 0), ("A3", 0.140, -1)],
            celebration=climb(["D#4", "F4", "G#4", "A#4"], 0.82, -6, -3)
            + lands(["G#4", "D#5"], 0, roll=0.02)),
        length=dict(correct=0.7, wrong=0.7, celebration=1.9)),
}

INTRO = (climb(["D2", "A2", "E3", "A3", "D4", "F#4", "A4", "C#5", "E5"], 2.12, -14, -7, start=0.12)
         + lands(["D2", "D3", "A3", "F#4", "D5", "A5"], 0, at=INTRO_PEAK, roll=0.012))
INTRO_LEN = 6.7


def perform(instrument, notes, length, hand, take, loose):
    out = np.zeros((2, int(length * FS)))
    pitches = [midi(n) for n, _, _ in notes]
    middle = (min(pitches) + max(pitches)) / 2
    for i, (name, start, level) in enumerate(notes):
        at = max(0.0, start + (hand.shift(0.005) if loose and i else 0))
        begin = int(at * FS)
        root, cents, source = choose(instrument, midi(name), take + (i if loose else 0))
        note = play(source, midi(name) - root - cents / 100, length - at)
        # Recordings come at every level, so each is set by how loud it sounds.
        note *= 10 ** ((level + (hand.shift(0.8) if loose else 0) - loudness(note)) / 20)
        side = np.clip((midi(name) - middle) * 0.01, -0.2, 0.2)
        note *= np.array([[1 - side], [1 + side]])
        n = min(out.shape[1] - begin, note.shape[1])
        out[:, begin: begin + n] += note[:, :n]
    return out


def intro_swell():
    """A finger round the rims of four wine glasses, cresting with the piano."""
    t = np.arange(int(INTRO_LEN * FS)) / FS
    shape = np.where(t < INTRO_PEAK, np.clip(t / INTRO_PEAK, 0, 1) ** 1.8,
                     np.exp(-(t - INTRO_PEAK) / 1.2))
    out = np.zeros((2, len(t)))
    for name, level in [("D5", 0), ("F#5", -2), ("A5", -3), ("D6", -8)]:
        root, cents, source = choose(BOWED_GLASS, midi(name), 0)
        # Past the start, where the glass is still finding its note.
        whole = recording(*source)[:, int(2.0 * FS):]
        ratio = Fraction(2 ** ((root + cents / 100 - midi(name)) / 12)).limit_denominator(600)
        rim = resample_poly(whole, ratio.numerator, ratio.denominator, axis=1)[:, : len(t)]
        rim = rim * 10 ** ((level - loudness(rim)) / 20)
        out[:, : rim.shape[1]] += rim
    return out * shape


def ease_peaks(x):
    """Turns the few milliseconds of a hit that pass the ceiling down, smoothly
    and in both ears alike. The wave keeps its shape, so nothing distorts."""
    need = np.minimum(1, PEAK_CEILING / np.maximum(np.abs(x).max(axis=0), 1e-9))
    reach = int(0.006 * FS)
    window = np.hanning(reach)
    held = minimum_filter1d(need, 2 * reach + 1)
    return x * np.convolve(np.pad(held, reach, constant_values=1), window / window.sum(),
                           "same")[reach:-reach]


def finish(x, target, low):
    """Clear rumble below the notes, let the clip die away, and set the level."""
    x = sosfiltfilt(butter(2, low, "high", fs=FS, output="sos"), x)
    tail = int(min(0.45 * x.shape[1] / FS, 1.0) * FS)
    x[:, -tail:] *= np.cos(np.linspace(0, np.pi / 2, tail)) ** 2
    ramp = int(0.001 * FS)
    x[:, :ramp] *= np.linspace(0, 1, ramp)
    for _ in range(3):
        x = ease_peaks(x * 10 ** ((target - loudness(x)) / 20))
    return x


def render(job):
    pack, cue, take, wav_folder = job
    spec = PACKS[pack]
    hand = Hand(f"{pack}/{cue}/{take}")
    if cue == "intro":
        x = perform(STEINWAY, INTRO, INTRO_LEN, hand, 0, loose=False)
        swell = intro_swell()
        x += swell * 10 ** ((loudness(x) - 9 - loudness(swell)) / 20)
        low = 45
    else:
        layers = spec[cue]
        x = perform(layers[(take - 1) % len(layers)], spec["notes"][cue], spec["length"][cue],
                    hand, (take - 1) // len(layers), loose=cue != "celebration")
        low = spec["low"]
    target = TARGET[cue] + spec.get("offset", 0.0)
    x = finish(x, target, low)

    name = STEMS[cue] + ("" if pack == "default" else f"-{pack}") + (f"-{take}" if TAKES[cue] > 1 else "")
    pcm = np.round(x * 32767).astype(np.int16).T
    with tempfile.TemporaryDirectory() as folder:
        wav = Path(wav_folder or folder) / f"{name}.wav"
        wavfile.write(wav, FS, pcm)
        subprocess.run(["afconvert", "-f", "m4af", "-d", "aac", "-b", "160000", "-q", "127",
                        str(wav), str(RESOURCES / f"{name}.m4a")], check=True)
    return (f"{name:28s} {x.shape[1] / FS:4.1f}s  loudness {loudness(x):6.1f} (target {target:6.1f})  "
            f"peak {20 * np.log10(np.max(np.abs(x))):6.1f} dBFS")


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("packs", nargs="*", default=[])
    parser.add_argument("--wav")
    args = parser.parse_args()
    if args.wav:
        Path(args.wav).mkdir(parents=True, exist_ok=True)
    with ProcessPoolExecutor(6) as pool:  # waiting on the network, not working
        list(pool.map(fetch, SOURCES))
    jobs = [(pack, cue, take, args.wav)
            for pack in (args.packs or PACKS)
            for cue in STEMS if cue != "intro" or pack == "default"
            for take in range(1, TAKES[cue] + 1)]
    with ProcessPoolExecutor(3) as pool:
        for line in pool.map(render, jobs):
            print(line, flush=True)


if __name__ == "__main__":
    main()
