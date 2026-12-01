"""Render third-chapter phrase and note assets with NumPy and SciPy.

Run after make_audio.py has produced the shared drum and clapper samples.
"""
import math
import wave
from functools import cache
from pathlib import Path

import numpy as np
from scipy.signal import butter, fftconvolve, resample_poly, sosfilt

ASSETS = Path(__file__).resolve().parents[1] / "assets"
OUTPUT = ASSETS / "rehearsal"
RATE = 48000
BEAT = 60 / 112
TAU = math.tau


def clock(duration):
    return np.arange(round(duration * RATE)) / RATE


def smoothstep(value):
    u = np.clip(value, 0.0, 1.0)
    return u * u * (3 - 2 * u)


def tail(signal, seconds):
    count = min(len(signal), round(seconds * RATE))
    fade = smoothstep(np.arange(count, 0, -1) / count)
    signal[-count:] *= fade[:, None] if signal.ndim == 2 else fade
    signal[-1] = 0.0
    return signal


def lowpass(signal, frequency):
    return sosfilt(butter(2, frequency, fs=RATE, output="sos"), signal)


def add(mix, beat, sample, amplitude, pan=0.0):
    frame = round(beat * BEAT * RATE)
    count = min(len(sample), len(mix) - frame)
    if count > 0:
        spread = np.array([math.sqrt(1 - pan), math.sqrt(1 + pan)])
        mix[frame:frame + count] += sample[:count, None] * amplitude * spread


def frequency(midi):
    return 440.0 * 2 ** ((midi - 69) / 12)


def tone_level(note, rms):
    # Match perceived emphasis near the strike while leaving each decay intact.
    opening = lowpass(note[:round(0.36 * RATE)], 3100)
    return note * (rms / np.sqrt(np.mean(opening ** 2)))


def noise(shape, seed, cutoff):
    signal = np.random.default_rng(seed).standard_normal(shape)
    return lowpass(signal, cutoff)


@cache
def pipa(midi):
    t = clock(1.16)
    phase = TAU * frequency(midi) * t + 0.18 * np.exp(-26 * t)
    body = np.zeros_like(t)
    for index, weight in enumerate((0.63, 0.27, 0.15, 0.082, 0.044, 0.025), 1):
        body += weight * np.sin(index * phase + 0.07 * index) * np.exp(-(2.8 + index * 1.05) * t)
    attack = noise(len(t), 19 + midi, 2300) * 0.052 * np.exp(-58 * t)
    wood = 0.14 * np.sin(TAU * 182 * t) * np.exp(-23 * t)
    return tail((body + attack + wood) * smoothstep(t / 0.007), 0.18)


@cache
def suona(midi):
    sustain = 0.49
    t = clock(sustain + 0.55)
    phase = TAU * (frequency(midi) * t + 0.045 * np.exp(-28 * t))
    phase += 0.125 * np.sin(TAU * 4.7 * t) * smoothstep((t - 0.11) / 0.19)
    body = np.zeros_like(t)
    for index, weight in enumerate((0.63, 0.15, 0.18, 0.046, 0.042, 0.016), 1):
        body += weight * np.sin(index * phase + index * 0.11)
    breath = noise(len(t), 32 + midi, 1900) * 0.095
    envelope = smoothstep(t / 0.047) * (1.0 - 0.26 * smoothstep(t / sustain))
    envelope *= np.exp(-11.0 * np.maximum(0, t - sustain))
    return tail((body + breath) * envelope, 0.14)


@cache
def bells(midi):
    t = clock(2.05)
    body = np.zeros_like(t)
    for ratio, weight, damping in ((1, 0.82, 1.8), (1.50, 0.13, 3.8),
                                   (2.04, 0.14, 5.3), (2.68, 0.052, 8.5), (3.94, 0.021, 13.0)):
        body += weight * np.sin(TAU * frequency(midi) * ratio * t) * np.exp(-damping * t)
    mallet = 0.08 * np.sin(TAU * 370 * t) * np.exp(-35 * t)
    return tail((body + mallet) * smoothstep(t / 0.009), 0.38)


@cache
def bowed(midi, beats, release=0.34):
    sustain = beats * BEAT
    t = clock(sustain + release)
    phase = TAU * frequency(midi) * t + 0.16 * np.sin(TAU * 4.45 * t) * smoothstep(t / 0.33)
    body = np.zeros_like(t)
    for index, weight in enumerate((0.76, 0.34, 0.18, 0.068, 0.044, 0.02), 1):
        body += weight * np.sin(index * phase + 0.35 * index)
    rosin = 0.085 * noise(len(t), 777 + midi, 1350)
    envelope = smoothstep(t / 0.14) * (1 - smoothstep((t - sustain) / release))
    return (body + rosin) * envelope * (0.96 + 0.04 * np.sin(TAU * 1.35 * t))


def rehearsal_room(mix):
    wet = np.zeros_like(mix)
    for channel, taps in enumerate((
            ((0.019, 0.095), (0.042, 0.063), (0.074, 0.047), (0.111, 0.039)),
            ((0.026, 0.096), (0.049, 0.074), (0.068, 0.046), (0.127, 0.035)))):
        for delay, strength in taps:
            step = round(delay * RATE)
            wet[step:, channel] += mix[:-step, 1 - channel] * strength
    room_time = clock(0.52)
    for channel in range(2):
        impulse = noise(len(room_time), 321 + channel, 2800)
        impulse *= smoothstep(room_time / 0.08) * np.exp(-9.5 * room_time)
        impulse *= 0.073 / np.linalg.norm(impulse)
        wet[:, channel] += fftconvolve(mix[:, channel], impulse)[:len(mix)]
    return mix + wet


def write_wav(path, mix):
    if np.max(np.abs(mix)) >= 1.0:
        raise ValueError(f"Clipping in {path.name}")
    samples = np.rint(mix * 32767).astype("<i2")
    with wave.open(str(path), "wb") as stream:
        stream.setnchannels(2)
        stream.setsampwidth(2)
        stream.setframerate(RATE)
        stream.writeframes(samples.tobytes())


# Rows carry onset (in beats), MIDI pitch, and gain. Sustained rows also set the hold.
PLUCKED = {
    "tea": ((0, 62, 0.17), (1.5, 65, 0.12), (2, 57, 0.10)),
    "inn": ((0, 62, 0.18), (2, 60, 0.13), (3, 62, 0.12), (4, 65, 0.15), (6, 60, 0.15)),
    "alley": ((0, 62, 0.17), (3, 65, 0.135), (4, 62, 0.16), (6, 60, 0.16)),
    "stone-lamp": ((2.56, 62, 0.11), (4, 62, 0.155), (6, 57, 0.15)),
    "lantern-stage": ((0, 62, 0.19), (2, 57, 0.13), (2.56, 65, 0.105),
                     (4, 65, 0.15), (6, 60, 0.17)),
    "count-in": (),
}
STRINGS = {
    "tea": ((0, 50, 1.7, 0.036), (2.55, 50, 1.55, 0.050)),
    "inn": ((0, 50, 3.5, 0.054), (3.88, 43, 2.4, 0.055),
            (5.90, 48, 1.04, 0.045), (6.94, 50, 1.08, 0.060)),
    "alley": ((0, 50, 3.7, 0.059), (3.9, 43, 2.32, 0.061),
              (4.0, 50, 2.4, 0.031), (6.1, 48, 0.85, 0.045), (6.94, 50, 1.06, 0.066)),
    "stone-lamp": ((0, 50, 2.42, 0.060), (2.7, 43, 2.21, 0.058),
                   (3.7, 50, 1.63, 0.032), (4.9, 48, 2.02, 0.055), (6.94, 50, 1.1, 0.070)),
    "lantern-stage": ((0, 50, 3.6, 0.071), (1.4, 57, 2.3, 0.027),
                     (3.9, 43, 1.82, 0.072), (4, 50, 2.3, 0.044),
                     (5.88, 48, 1.0, 0.054), (6.94, 50, 1.12, 0.077),
                     (7.1, 57, 0.8, 0.026)),
    "count-in": ((2.6, 50, 1.6, 0.038),),
}
NOTE_STRENGTHS = {60: 0.115, 62: 0.124, 65: 0.120, 67: 0.110}


def phrase(name):
    root = "lantern-stage" if name == "lantern-outro" else name
    beats = 4 if root in ("tea", "count-in") else 8
    mix = np.zeros((round((beats * BEAT + 1.45) * RATE), 2))
    for beat, pitch, strength in PLUCKED[root]:
        add(mix, beat, pipa(pitch), strength, -0.22)
    for beat, pitch, length, strength in STRINGS[root]:
        if name == "lantern-outro" and beat >= 6.94:
            length += 1.30
        add(mix, beat, bowed(pitch, length), strength, -0.13)
    return tail(rehearsal_room(mix), 0.10)


def one_shot(signal, gain, pan):
    mix = np.zeros((len(signal) + round(0.30 * RATE), 2))
    add(mix, 0, signal, gain, pan)
    return tail(rehearsal_room(mix), 0.12)


def shared_percussion(name):
    with wave.open(str(ASSETS / f"rehearsal-{name}.wav"), "rb") as stream:
        assert stream.getnchannels() == 1 and stream.getsampwidth() == 2
        samples = np.frombuffer(stream.readframes(stream.getnframes()), dtype="<i2") / 32768.0
        divisor = math.gcd(RATE, stream.getframerate())
        return resample_poly(samples, RATE // divisor, stream.getframerate() // divisor)


def main():
    OUTPUT.mkdir(exist_ok=True)
    for name in (*PLUCKED, "lantern-outro"):
        write_wav(OUTPUT / f"{name}.wav", phrase(name))
    for name, voice in (("pipa", pipa), ("suona", suona), ("bells", bells)):
        for midi, level in NOTE_STRENGTHS.items():
            write_wav(OUTPUT / f"{name}-{midi}.wav", one_shot(tone_level(voice(midi), level), 1.0, 0.095))
    write_wav(OUTPUT / "clapper.wav", one_shot(lowpass(shared_percussion("clapper"), 2400), 0.23, 0.16))
    write_wav(OUTPUT / "drum.wav", one_shot(shared_percussion("drum"), 0.30, 0.0))


if __name__ == "__main__":
    main()
