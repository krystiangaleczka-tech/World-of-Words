# /// script
# requires-python = ">=3.11"
# dependencies = ["numpy>=2.0"]
# ///
"""Synthesize the original World of Words sound set and music, dedicated to CC0-1.0.

Run `uv run --no-project tools/generate_audio.py`. Effects are written as mono PCM16 WAV; the
music loop needs ffmpeg for the Ogg Vorbis encoding. Everything is additive synthesis: a kalimba
voice, a glass bell, a soft pad and filtered noise. No sample or recording is used.
"""

import subprocess
import wave
from pathlib import Path

import numpy as np

RATE = 44100
ROOT = Path(__file__).resolve().parents[1]
EFFECTS = ROOT / "game/assets/audio/p1"
MUSIC = ROOT / "game/assets/audio/music/sky_islands.ogg"
RNG = np.random.default_rng(500)
A4 = 440.0


def hz(note: int) -> float:
    return A4 * 2 ** ((note - 69) / 12)


def kalimba(note: int, length: float, level: float = 1.0) -> np.ndarray:
    t = np.arange(int(RATE * length)) / RATE
    f = hz(note)
    body = np.sin(2 * np.pi * f * t) * np.exp(-t / 0.42)
    body += 0.30 * np.sin(2 * np.pi * f * 2.0 * t + 0.4) * np.exp(-t / 0.16)
    body += 0.14 * np.sin(2 * np.pi * f * 5.42 * t) * np.exp(-t / 0.045)
    pluck = RNG.normal(size=t.size) * np.exp(-t / 0.004) * 0.10
    attack = np.minimum(t / 0.003, 1.0)
    release = np.clip((length - t) / 0.03, 0.0, 1.0)
    return level * (body + pluck) * attack * release


def bell(note: int, length: float, level: float = 1.0) -> np.ndarray:
    t = np.arange(int(RATE * length)) / RATE
    f = hz(note)
    tone = np.zeros(t.size)
    for ratio, gain, decay in ((1, 1, 0.9), (2.0, 0.45, 0.6), (3.01, 0.22, 0.3), (4.2, 0.12, 0.18)):
        tone += gain * np.sin(2 * np.pi * f * ratio * t) * np.exp(-t / (decay * length / 2))
    return level * tone * np.minimum(t / 0.004, 1.0) * np.clip((length - t) / 0.05, 0.0, 1.0)


def pad(note: int, length: float, level: float = 1.0) -> np.ndarray:
    t = np.arange(int(RATE * length)) / RATE
    f = hz(note)
    tone = np.zeros(t.size)
    for detune in (-0.0022, 0.0, 0.0025):
        phase = 2 * np.pi * f * (1 + detune) * t
        tone += np.sin(phase) + 0.28 * np.sin(2 * phase + 0.7) + 0.08 * np.sin(3 * phase)
    swell = np.sin(np.pi * np.clip(t / length, 0, 1)) ** 1.2
    return level * tone / 3 * swell


def low_pass(signal: np.ndarray, cutoff: float) -> np.ndarray:
    spectrum = np.fft.rfft(signal)
    frequencies = np.fft.rfftfreq(signal.size, 1 / RATE)
    return np.fft.irfft(spectrum / (1 + (frequencies / cutoff) ** 4), signal.size)


def room(length: float, decay: float, cutoff: float) -> np.ndarray:
    t = np.arange(int(RATE * length)) / RATE
    tail = low_pass(RNG.normal(size=t.size) * np.exp(-t / decay), cutoff)
    tail[: int(0.012 * RATE)] = 0
    return tail / np.sqrt(np.sum(tail**2))


def convolve(signal: np.ndarray, impulse: np.ndarray) -> np.ndarray:
    size = signal.size + impulse.size - 1
    n = 1 << (size - 1).bit_length()
    return np.fft.irfft(np.fft.rfft(signal, n) * np.fft.rfft(impulse, n), n)[:size]


def place(canvas: np.ndarray, voice: np.ndarray, seconds: float) -> None:
    start = int(seconds * RATE)
    end = min(start + voice.size, canvas.size)
    canvas[start:end] += voice[: end - start]


def finish(signal: np.ndarray, peak: float, wet: float = 0.16, length: float = 0.0) -> np.ndarray:
    mixed = np.concatenate([signal, np.zeros(int(0.35 * RATE))])
    if wet > 0:
        mixed = mixed + wet * convolve(mixed, room(0.7, 0.16, 5200))[: mixed.size]
    if length:
        mixed = mixed[: int(length * RATE)]
    fade = int(0.04 * RATE)
    mixed[-fade:] *= np.linspace(1, 0, fade)
    return mixed * peak / np.max(np.abs(mixed))


def effects() -> dict[str, np.ndarray]:
    def score(length: float, notes: list[tuple]) -> np.ndarray:
        canvas = np.zeros(int(length * RATE))
        for voice, note, at, hold, level in notes:
            place(canvas, voice(note, hold, level), at)
        return canvas

    whoosh_t = np.arange(int(0.34 * RATE)) / RATE
    whoosh = low_pass(RNG.normal(size=whoosh_t.size), 2600)
    whoosh *= np.sin(np.pi * whoosh_t / 0.34) ** 2 * 0.9
    shuffle = score(
        0.5, [(kalimba, n, 0.05 * i, 0.3, 0.55) for i, n in enumerate((79, 74, 76, 72))]
    )
    place(shuffle, whoosh, 0.0)
    return {
        "tile_touch": finish(score(0.22, [(kalimba, 72, 0, 0.22, 1)]), 0.50, 0.08, 0.28),
        "word_valid": finish(
            score(
                0.9,
                [(kalimba, n, 0.075 * i, 0.7, 0.8 + 0.1 * i) for i, n in enumerate((72, 76, 79))]
                + [(bell, 84, 0.225, 0.65, 0.55)],
            ),
            0.62,
            0.18,
        ),
        "word_bonus": finish(
            score(
                1.1,
                [(bell, n, 0.06 * i, 0.8, 0.6) for i, n in enumerate((79, 84, 88, 91))]
                + [(bell, 96, 0.30, 0.7, 0.35)],
            ),
            0.55,
            0.22,
        ),
        "word_already": finish(
            score(0.3, [(kalimba, 69, 0, 0.16, 1), (kalimba, 69, 0.11, 0.18, 0.8)]), 0.42, 0.08, 0.4
        ),
        "word_invalid": finish(
            low_pass(score(0.32, [(kalimba, 52, 0, 0.16, 1), (kalimba, 49, 0.10, 0.2, 1)]), 700),
            0.55,
            0.05,
            0.38,
        ),
        "shuffle": finish(shuffle, 0.42, 0.10),
        "hint": finish(
            score(0.9, [(bell, n, 0.09 * i, 0.75, 0.7) for i, n in enumerate((76, 83, 88))]),
            0.50,
            0.22,
        ),
        "level_complete": finish(
            score(
                2.4,
                [
                    (kalimba, n, 0.085 * i, 1.4, 0.75)
                    for i, n in enumerate((60, 64, 67, 72, 76, 79, 84))
                ]
                + [(bell, n, 0.62, 1.7, 0.4) for n in (84, 88, 91)]
                + [(pad, n, 0.25, 2.1, 0.35) for n in (60, 67, 72, 76)],
            ),
            0.70,
            0.24,
        ),
    }


def write_wav(path: Path, signal: np.ndarray) -> None:
    samples = np.round(np.clip(signal, -1, 1) * 32767).astype("<i2")
    channels = 1 if samples.ndim == 1 else samples.shape[1]
    with wave.open(str(path), "wb") as stream:
        stream.setnchannels(channels)
        stream.setsampwidth(2)
        stream.setframerate(RATE)
        stream.writeframes(samples.tobytes())


# Four-bar phrases over slow chords; pentatonic melody rests more than it plays.
CHORDS = [
    (48, 55, 64, 71),
    (45, 52, 60, 67),
    (41, 53, 60, 64),
    (43, 55, 62, 69),
    (48, 55, 64, 71),
    (40, 52, 59, 67),
    (41, 53, 57, 64),
    (43, 50, 59, 62),
]
SCALE = (72, 74, 76, 79, 81, 84, 86, 88)
BEAT = 60 / 66
BAR = BEAT * 4


def music() -> np.ndarray:
    total = int(len(CHORDS) * 2 * BAR * RATE)
    tail = int(6 * RATE)
    left = np.zeros(total + tail)
    right = np.zeros(total + tail)
    rng = np.random.default_rng(66)
    step = 3
    for index in range(len(CHORDS) * 2):
        chord = CHORDS[index % len(CHORDS)]
        at = index * BAR
        for voice, note in enumerate(chord):
            tone = pad(note, BAR * 1.55, 0.22 if voice else 0.30)
            place(left, tone * (1.0 - 0.12 * voice), at)
            place(right, tone * (0.64 + 0.12 * voice), at)
        for beat, note in ((0, chord[0] + 12), (1.5, chord[1] + 12), (2.5, chord[2])):
            tone = kalimba(note, 2.2, 0.16)
            place(left, tone * 0.9, at + beat * BEAT)
            place(right, tone * 0.6, at + beat * BEAT)
        for eighth in range(8):
            if rng.random() > (0.42 if index % 4 != 3 else 0.2):
                continue
            step = int(np.clip(step + rng.integers(-2, 3), 0, len(SCALE) - 1))
            pan = rng.uniform(0.3, 0.8)
            tone = kalimba(SCALE[step], 2.0, 0.17 * rng.uniform(0.7, 1.0))
            place(left, tone * (1 - pan) * 1.6, at + eighth * BEAT / 2)
            place(right, tone * pan * 1.6, at + eighth * BEAT / 2)
        if index % 4 == 0:
            place(right, bell(SCALE[-1], 3.0, 0.05), at + BEAT * 3)
            place(left, bell(SCALE[-3], 3.0, 0.04), at + BEAT * 3.5)
    channels = []
    for signal in (left, right):
        wet = signal + 0.5 * convolve(signal, room(2.6, 0.75, 3600))[: signal.size]
        # Fold the ring-out back onto the start so the loop has no seam.
        wet[:tail] += wet[total:]
        channels.append(low_pass(wet[:total], 9000))
    mixed = np.stack(channels, axis=1)
    return mixed * 0.17 / np.max(np.abs(mixed))


def main() -> None:
    EFFECTS.mkdir(parents=True, exist_ok=True)
    MUSIC.parent.mkdir(parents=True, exist_ok=True)
    for cue, signal in effects().items():
        write_wav(EFFECTS / f"{cue}.wav", signal)
    raw = MUSIC.with_suffix(".wav")
    write_wav(raw, music())
    encode = ["ffmpeg", "-y", "-loglevel", "error", "-i", str(raw)]
    encode += ["-map_metadata", "-1", "-c:a", "libvorbis", "-q:a", "3", str(MUSIC)]
    subprocess.run(encode, check=True)
    raw.unlink()


if __name__ == "__main__":
    main()
