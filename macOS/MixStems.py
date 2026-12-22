#!/usr/bin/env python3
"""Plays the Sound Mixer's tunes and writes Resources/Stems, plus the Kitchen Timer's bell.

The tunes are original. Fluid (R3) GM, an MIT-licensed set of recorded instruments,
plays them. Needs fluidsynth, ffmpeg, mido and numpy:

    python3 MixStems.py /path/to/FluidR3_GM.sf2

Every stem of a tune is one exact loop with half a second of the same loop on either
side, so the app can cut a seamless pass whatever padding the AAC decoder leaves.
"""
import pathlib
import random
import subprocess
import sys
import tempfile
import wave

import mido
import numpy as np

RATE = 44100
MARGIN = RATE // 2
TICKS = 480
STEP = TICKS // 4  # a sixteenth
OUT = pathlib.Path(__file__).resolve().parent / "Resources" / "Stems"

NAMES = {"C": 0, "Db": 1, "D": 2, "Eb": 3, "E": 4, "F": 5, "Gb": 6, "G": 7, "Ab": 8, "A": 9, "Bb": 10, "B": 11}
KICK, STICK, SNARE, CLAP, HAT, PEDAL, OPEN, RIDE, SHAKER = 36, 37, 38, 39, 42, 44, 46, 51, 70


def pitch(name):
    """"Bb3" to a MIDI number, with C4 as 60."""
    return NAMES[name[:-1]] + 12 * (int(name[-1]) + 1)


class Part:
    """One instrument. Times and lengths are in sixteenths."""

    def __init__(self, program, seed, swing=0.0, bank=0, drums=False, pan=64, reverb=30):
        self.program, self.bank, self.drums, self.pan, self.reverb = program, bank, drums, pan, reverb
        self.swing, self.random, self.notes = swing, random.Random(seed), []

    def play(self, at, notes, length, velocity, spread=0.0):
        """Slightly uneven timing and touch, and an optional roll through a chord."""
        notes = [notes] if isinstance(notes, (str, int)) else notes
        late = self.swing if int(at) % 2 else 0
        for i, note in enumerate(notes):
            start = at + late + i * spread + self.random.uniform(0, 0.05)
            force = max(1, min(127, round(velocity + self.random.uniform(-6, 6))))
            self.notes.append((start, length, pitch(note) if isinstance(note, str) else note, force))


def dusk():
    """Stems are (name, part, low-pass in Hz, RMS level in dB). A slow, swung ii-V in C with electric piano and vibraphone. 75 BPM."""
    drums = Part(0, 1, 0.28, drums=True, reverb=20)
    bass = Part(32, 2, 0.28, reverb=10)
    keys = Part(4, 3, 0.28, pan=54, reverb=40)
    vibes = Part(11, 4, 0.28, pan=78, reverb=60)
    chords = [["F3", "A3", "C4", "E4"], ["F3", "A3", "B3", "E4"], ["E3", "G3", "B3", "D4"], ["G3", "B3", "C4", "E4"],
              ["F3", "A3", "C4", "E4"], ["F3", "Ab3", "B3", "Eb4"], ["E3", "G3", "B3", "D4"], ["G3", "Bb3", "Db4", "F4"]]
    roots = [("D2", "A2", "C3"), ("G2", "D2", "F2"), ("C2", "G2", "B2"), ("A2", "E2", "G2"),
             ("D2", "A2", "C3"), ("G2", "D2", "B2"), ("C2", "G2", "E2"), ("A2", "E2", "Db2")]
    for bar in range(8):
        b = bar * 16
        for k, v in [(0, 96), (7, 70), (10, 88)] + ([(15, 60)] if bar % 4 == 3 else []):
            drums.play(b + k, KICK, 2, v)
        for k in (4, 12):
            drums.play(b + k, SNARE, 2, 78)
        drums.play(b + 9, STICK, 1, 34)
        for k in range(0, 16, 2):
            drums.play(b + k, HAT, 1, 58 if k % 4 == 0 else 42)
        if bar % 2:
            drums.play(b + 14, OPEN, 2, 38)
        root, fifth, step = roots[bar]
        bass.play(b, root, 5, 92)
        bass.play(b + 7, root, 2, 70)
        bass.play(b + 10, fifth, 3, 82)
        bass.play(b + 14, step, 2, 72)
        keys.play(b, chords[bar], 6, 62, 0.08)
        keys.play(b + 7, chords[bar][1:], 3, 48, 0.04)
        keys.play(b + 11, chords[bar], 4, 54, 0.06)
    line = [(2, "E5", 3, 70), (6, "D5", 2, 60), (8, "C5", 2, 62), (10, "A4", 6, 66),
            (20, "B4", 2, 60), (22, "D5", 2, 64), (24, "E5", 6, 70),
            (34, "G5", 3, 70), (38, "E5", 2, 62), (40, "D5", 6, 64), (52, "C5", 2, 58), (54, "B4", 2, 58), (56, "G4", 6, 62),
            (66, "A4", 2, 60), (68, "C5", 2, 62), (70, "E5", 2, 66), (72, "A5", 6, 74),
            (82, "Ab5", 3, 68), (86, "F5", 2, 62), (88, "D5", 5, 64), (98, "E5", 3, 66), (102, "D5", 2, 60), (104, "B4", 6, 62),
            (116, "Db5", 2, 58), (118, "E5", 2, 60), (120, "G5", 5, 64)]
    for at, note, length, v in line:
        vibes.play(at, note, length, v)
    return 75, 8, [("Drums", drums, 4500, -21), ("Bass", bass, 2600, -21), ("Keys", keys, 5200, -24), ("Vibes", vibes, None, -27)]


def strut():
    """A funk vamp between A minor and D with muted guitar and brass. 100 BPM."""
    drums = Part(0, 11, 0.08, drums=True, reverb=12)
    bass = Part(33, 12, 0.08, reverb=4)
    guitar = Part(28, 13, 0.08, pan=40, reverb=16)
    horns = Part(61, 14, 0.04, pan=76, reverb=34)
    for bar in range(8):
        b, first, last = bar * 16, bar % 2 == 0, bar == 7
        for k, v in [(0, 112), (3, 78), (6, 92), (10, 100)] if first else [(0, 108), (2, 80), (9, 90), (11, 84)]:
            drums.play(b + k, KICK, 1, v)
        for k in (4, 12):
            drums.play(b + k, SNARE, 1, 108)
        for k in (7, 9, 15):
            drums.play(b + k, SNARE, 1, 32)
        for k in range(16):
            if not (last and k == 14):
                drums.play(b + k, HAT, 1, 74 if k % 4 == 0 else 56 if k % 2 == 0 else 38)
        if last:
            drums.play(b + 14, OPEN, 2, 78)
        riff = [(0, "A1", 2, 110), (3, "A1", 1, 82), (4, "G1", 1, 78), (6, "A1", 2, 100), (10, "C2", 1, 92), (11, "D2", 1, 88),
                (13, "E2", 1, 86), (14, "G2", 2, 94)] if first else \
               [(0, "D2", 2, 108), (3, "D2", 1, 82), (6, "C2", 1, 88), (7, "D2", 2, 96), (10, "Gb2", 1, 86), (11, "A2", 1, 90),
                (13, "C2", 1, 84), (14, "G1", 1, 88), (15, "Ab1", 1, 84)]
        for k, note, length, v in riff:
            bass.play(b + k, note, length * 0.85, v)
        chord = ["G3", "C4", "E4"] if first else ["Gb3", "C4", "E4"]
        for k, v in [(2, 84), (3, 54), (5, 72), (8, 60), (10, 86), (11, 56), (13, 74)]:
            guitar.play(b + k, chord, 0.6, v, 0.02)
        if first and bar % 4 == 2:
            horns.play(b + 8, ["C4", "E4", "G4", "A4"], 1, 92)
            horns.play(b + 11, ["C4", "E4", "G4", "A4"], 1, 84)
            horns.play(b + 14, ["D4", "Gb4", "A4", "B4"], 1.6, 98)
        elif bar % 4 == 3:
            horns.play(b, ["C4", "Gb4", "A4", "D5"], 7, 88)
            if last:
                for k, note in enumerate(["A4", "B4", "C5", "D5"]):
                    horns.play(b + 10 + k, note, 0.9, 84 + 4 * k)
        elif bar % 4 == 0:
            horns.play(b, ["C4", "E4", "G4", "A4"], 1.4, 94)
    return 100, 8, [("Drums", drums, None, -21), ("Bass", bass, 3800, -21), ("Guitar", guitar, None, -27), ("Horns", horns, None, -25)]


def drift():
    """A quiet pattern in F for piano, strings, double bass and brushes. 80 BPM."""
    drums = Part(40, 21, 0.0, drums=True, reverb=60)
    bass = Part(32, 22, reverb=30)
    piano = Part(0, 23, pan=56, reverb=70)
    strings = Part(48, 24, pan=70, reverb=80)
    bars = [("F2", ["F3", "C4", "G4", "A4"], ["A3", "C4", "F4", "C5"]), ("D2", ["D3", "A3", "E4", "F4"], ["A3", "D4", "F4", "A4"]),
            ("Bb1", ["Bb2", "F3", "C4", "D4"], ["Bb3", "D4", "F4", "Bb4"]), ("C2", ["C3", "G3", "D4", "E4"], ["G3", "C4", "E4", "G4"]),
            ("A1", ["A2", "E3", "C4", "G4"], ["G3", "C4", "E4", "G4"]), ("D2", ["D3", "A3", "F4", "C5"], ["A3", "C4", "F4", "A4"]),
            ("G2", ["G2", "D3", "Bb3", "F4"], ["Bb3", "D4", "F4", "G4"]), ("C2", ["C3", "G3", "Bb3", "E4"], ["Bb3", "C4", "E4", "G4"])]
    top = ["C5", "A4", "D5", "G4", "E5", "C5", "Bb4", "G4"]
    for bar, (root, roll, chord) in enumerate(bars):
        b = bar * 16
        bass.play(b, root, 11, 74)
        bass.play(b + 12, root, 3.5, 56)
        for k, n in enumerate([0, 1, 2, 3, 2, 1, 2, 3]):
            piano.play(b + 2 * k, roll[n], 5, 58 - 4 * (k % 2), 0)
        piano.play(b + 4, top[bar], 9, 72)
        strings.play(b, chord, 16.3, 52)
        for k in range(0, 16, 2):
            drums.play(b + k, SHAKER, 1, 40 if k % 4 else 52)
        drums.play(b, KICK, 2, 58)
        drums.play(b + 8, STICK, 1, 46)
        if bar % 2:
            drums.play(b + 10, KICK, 2, 44)
        if bar % 4 == 3:
            drums.play(b + 12, RIDE, 4, 34)
    return 80, 8, [("Drums", drums, 6000, -33), ("Bass", bass, 2400, -23), ("Piano", piano, None, -22), ("Strings", strings, 7000, -26)]


def render(part, bpm, steps, soundfont, folder):
    """Three passes in a row, so the middle one carries the tails of the one before."""
    channel = 9 if part.drums else 0
    events = []
    for lap in range(3):
        for start, length, note, velocity in part.notes:
            on = round((start + lap * steps) * STEP)
            events += [(on, 1, note, velocity), (on + max(20, round(length * STEP)), 0, note, 0)]
    track = mido.MidiTrack([mido.MetaMessage("set_tempo", tempo=60_000_000 // bpm)])
    for control, value in ((0, part.bank), (7, 100), (10, part.pan), (91, part.reverb), (93, 0)):
        track.append(mido.Message("control_change", channel=channel, control=control, value=value))
    track.append(mido.Message("program_change", channel=channel, program=part.program))
    clock = 0
    for at, on, note, velocity in sorted(events):
        track.append(mido.Message("note_on" if on else "note_off", channel=channel, note=note, velocity=velocity, time=at - clock))
        clock = at
    song = mido.MidiFile(ticks_per_beat=TICKS)
    song.tracks.append(track)
    song.save(folder / "part.mid")
    subprocess.run(["fluidsynth", "-ni", "-q", "-g", "0.6", "-r", str(RATE), "-F", str(folder / "part.wav"),
                    soundfont, str(folder / "part.mid")], check=True, stdout=subprocess.DEVNULL)
    with wave.open(str(folder / "part.wav")) as source:
        return np.frombuffer(source.readframes(source.getnframes()), np.int16).reshape(-1, 2) / 32768


def soften(sound, cutoff):
    """A gentle low-pass, applied to the whole render before the loop is cut."""
    if cutoff is None:
        return sound
    spectrum = np.fft.rfft(sound, axis=0)
    ratio = np.fft.rfftfreq(len(sound), 1 / RATE) / cutoff
    return np.fft.irfft(spectrum / np.sqrt(1 + ratio[:, None] ** 4), len(sound), axis=0)


def cut(sound, frames):
    loop = sound[frames:2 * frames].copy()
    fade = RATE // 50
    ramp = np.linspace(0, 1, fade)[:, None]
    loop[:fade] = sound[2 * frames:2 * frames + fade] * (1 - ramp) + loop[:fade] * ramp
    return loop


def ring():
    """A wind-up bell: a clapper on a small brass gong, in three bursts."""
    rng = np.random.default_rng(7)
    sound = np.zeros(int(RATE * 4.2))
    clock = np.arange(int(RATE * 1.1)) / RATE
    for burst in range(3):
        for strike in range(15):
            at = int(RATE * (burst * 1.25 + strike * 0.055 + rng.uniform(0, 0.004)))
            tone = sum(level * np.sin(2 * np.pi * hertz * clock) * np.exp(-clock * decay)
                       for hertz, level, decay in ((2093, 1, 5), (2110, 0.6, 5), (3520, 0.55, 8), (5587, 0.4, 13), (8130, 0.2, 24)))
            piece = tone * rng.uniform(0.75, 1)
            end = min(len(sound), at + len(piece))
            sound[at:end] += piece[:end - at]
    sound *= 0.55 / np.abs(sound).max()
    sound[-RATE // 5:] *= np.linspace(1, 0, RATE // 5)
    with wave.open(str(OUT.parent / "KitchenTimer.wav"), "wb") as sink:
        sink.setnchannels(1), sink.setsampwidth(2), sink.setframerate(RATE)
        sink.writeframes((sound * 32767).astype("<i2").tobytes())


def main():
    ring()
    soundfont = sys.argv[1]
    OUT.mkdir(parents=True, exist_ok=True)
    for tune in (dusk, strut, drift):
        bpm, bars, stems = tune()
        frames, rest = divmod(bars * 4 * 60 * RATE, bpm)
        assert rest == 0, "Pick a tempo with a whole number of frames in each loop"
        with tempfile.TemporaryDirectory() as folder:
            folder = pathlib.Path(folder)
            loops = {}
            for name, part, cutoff, level in stems:
                loop = cut(soften(render(part, bpm, bars * 16, soundfont, folder), cutoff), frames)
                loops[name] = loop * 10 ** (level / 20) / np.sqrt(np.mean(loop ** 2))
            # One gain for the whole tune keeps the balance and leaves headroom for every stem at once.
            gain = 0.84 / max(np.abs(sum(loops.values())).max(), max(np.abs(x).max() for x in loops.values()))
            for name, loop in loops.items():
                padded = np.concatenate([loop[-MARGIN:], loop, loop[:MARGIN]]) * gain
                path = folder / "stem.wav"
                with wave.open(str(path), "wb") as sink:
                    sink.setnchannels(2), sink.setsampwidth(2), sink.setframerate(RATE)
                    sink.writeframes((padded * 32767).astype("<i2").tobytes())
                subprocess.run(["ffmpeg", "-v", "error", "-y", "-i", str(path), "-c:a", "aac", "-b:a", "112k", "-map_metadata", "-1",
                                "-fflags", "+bitexact", "-flags:a", "+bitexact", str(OUT / f"{tune.__name__.title()}-{name}.m4a")], check=True)
            print(tune.__name__, bpm, "BPM", frames, "frames, gain", round(gain, 2))


if __name__ == "__main__":
    main()
