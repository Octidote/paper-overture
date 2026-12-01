"""Synthesize the Demo's redistributable PCM assets at 112 BPM."""

import argparse
import math
import wave
from array import array
from pathlib import Path

RATE = 44100
BPM = 112
TAU = math.tau
ASSETS = Path(__file__).resolve().parents[1] / "assets"


def sine(hz, time):
    return math.sin(TAU * hz * time)


def drum(time, accent):
    if time > 0.36:
        return 0.0
    bend = 47 * time + 3.7 * (1 - math.exp(-time * 25))
    drumhead = math.sin(TAU * bend) * math.exp(-time * 19)
    clap = (sine(397, time) + 0.5 * sine(761, time)) * math.exp(-time * 89)
    gain = 0.66 if accent else 0.52
    return (drumhead * 0.83 + 0.14 * clap) * gain


def pluck(time, frequency):
    if time < 0:
        return 0.0
    return sum(
        sine(frequency * n, time) * math.exp(-time * (7 + n * 2.3)) / (n * 1.35)
        for n in range(1, 7)
    )


def arena_beat(time):
    beat = time * BPM / 60
    number = int(beat)
    return drum((beat - number) * 60 / BPM, number % 4 == 0)


def backing(time):
    beat = time * BPM / 60
    number = int(beat)
    phase = (beat - number) * 60 / BPM
    motif = (146.83, 174.61, 196.0, 220.0, 196.0, 174.61, 164.81)
    melody = motif[(number // 4) % len(motif)]
    bed = 0.084 * pluck(phase, melody) if number % 2 == 0 else 0.0
    offbeat = 0.042 * pluck(phase - 0.27, melody * 2)
    return drum(phase, number % 4 == 0) + bed + offbeat


def pipa(time):
    return 0.25 * sum(pluck(time - index * 0.024, hz) for index, hz in enumerate((349.23, 440.0, 523.25)))


def suona(time):
    center = 360 * time + 2.0 * (1 - math.exp(-time * 25))
    envelope = min(1.0, time / 0.021) * math.exp(-time * 11)
    buzz = sum(math.sin(TAU * center * h) / (h * 1.25) for h in (1, 2, 3, 5, 7))
    return 0.51 * envelope * buzz


def bells(time):
    return sum(
        sine(hz, time) * math.exp(-time * rate) * gain
        for hz, rate, gain in ((218, 5.4, 0.31), (331, 7, 0.18), (479, 13, 0.10), (612, 16, 0.08))
    )


def grain(frame):
    bits = (frame * 747796405 + 2891336453) & 0xFFFFFFFF
    bits = (((bits >> ((bits >> 28) + 4)) ^ bits) * 277803737) & 0xFFFFFFFF
    return ((bits ^ (bits >> 22)) / 2147483648) - 1.0


def paper_hit(time):
    frame = round(time * RATE)
    crackle = 0.50 * grain(frame) - 0.24 * grain(frame - 1)
    snap = 0.24 * sine(1440, time) + 0.12 * sine(2407, time)
    flick = 0.17 * sine(365, time) * math.exp(-time * 45)
    return (crackle * (0.75 + 0.25 * sine(115, time))) * math.exp(-time * 47) + snap * math.exp(-time * 80) + flick


def paper_beat(time):
    phase = 59 * time + 1.7 * (1 - math.exp(-time * 29))
    drumhead = math.sin(TAU * phase) * math.exp(-time * 29)
    return 0.78 * paper_hit(time) + 0.48 * drumhead


def wood_chain(time):
    grain_pop = 0.14 * grain(round(time * RATE)) * math.exp(-time * 135)
    body = 0.42 * sine(490, time) * math.exp(-time * 57)
    edge = (0.19 * sine(1137, time) + 0.10 * sine(1839, time)) * math.exp(-time * 83)
    return grain_pop + body + edge


def chest_drop(time):
    phase = 46 * time + 1.3 * (1 - math.exp(-time * 23))
    body = 0.52 * math.sin(TAU * phase) * math.exp(-time * 19)
    wood = 0.18 * sine(167, time) * math.exp(-time * 33)
    frame = round(time * RATE)
    scraps = 0.15 * (0.55 * grain(frame) + 0.45 * grain(frame - 1)) * math.exp(-time * 55)
    return body + wood + scraps


def cutscene_rustle(time, duration):
    if not 0.0 < time < duration:
        return 0.0
    frame = round(time * RATE)
    envelope = math.sin(math.pi * time / duration) ** 2
    low = grain(frame // 27) * 0.24 + grain(frame // 8) * 0.39
    woven = grain(frame) * 0.37 + 0.21 * sine(118, time)
    return envelope * (low + woven)


def chapter_transition(time):
    floor = 0.0
    if 0 <= time < 0.42:
        frame = round(time * RATE)
        fold = sine(2.1, time) ** 2
        floor = (0.09 * grain(frame) + 0.05 * grain(frame - 1)) * fold
    if 0.48 < time < 1.46:
        hinge = time - 0.48
        bearing = sine(152, hinge) + 0.30 * sine(231, hinge)
        floor += 0.043 * bearing * sine(0.51, hinge) ** 2 * (0.7 + 0.3 * sine(21, hinge))
    if time >= 1.48:
        floor += 0.74 * chest_drop(time - 1.48)
    if time >= 1.66:
        strike = time - 1.66
        ring = 0.18 * sine(1392, strike) + 0.12 * sine(2167, strike) + 0.06 * sine(2791, strike)
        floor += 0.29 * wood_chain(strike) + ring * math.exp(-strike * 39)
        floor += (0.092 * sine(813, strike) + 0.033 * sine(1229, strike)) * math.exp(-strike * 4.5)
    floor += 0.35 * cutscene_rustle(time - 1.70, 0.81)
    if time >= 2.55:
        floor += 0.24 * pluck(time - 2.55, 293.66) + 0.16 * pluck(time - 3.24, 440)
    if time >= 3.05:
        step = time - 3.05
        floor += 0.19 * chest_drop(step) + 0.08 * grain(round(time * RATE)) * math.exp(-step * 26)
    return floor


def chapter_wing(time):
    beat = 0.37 * cutscene_rustle(time, 0.28)
    beat += 0.58 * cutscene_rustle(time - 0.14, 0.47)
    if 0.22 < time < 0.61:
        gust = time - 0.22
        beat += 0.21 * sine(67, gust) * math.exp(-gust * 9) * min(1, gust / 0.045)
    return beat


def chapter_town(time):
    strike = time - 0.38
    if strike < 0:
        return 0.0
    partials = ((173, 0.30), (258, 0.12), (401, 0.14), (648, 0.08), (931, 0.04))
    tail = sum(gain * sine(hz, strike) * math.exp(-strike * (3 + hz / 190)) for hz, gain in partials)
    return min(1, strike / 0.030) * tail * min(1, max(0, (1.06 - time) / 0.13))


def rehearsal_clapper(time):
    frame = round(time * RATE)
    snap = (grain(frame) - 0.48 * grain(frame - 1)) * math.exp(-time * 112)
    wood = sum(sine(mode, time) * gain for mode, gain in ((760, 0.23), (1296, 0.16), (2123, 0.08)))
    return 0.31 * snap + wood * math.exp(-time * 63)


def rehearsal_drum(time):
    frame = round(time * RATE)
    skin = sine(75, time) + 0.31 * sine(121, time) + 0.15 * sine(188, time)
    mallet = grain(frame) * math.exp(-time * 115)
    return 0.56 * skin * math.exp(-time * 12) + 0.20 * mallet


def rehearsal_reed(time):
    frequency = 293.665
    envelope = min(1.0, time / 0.036) * math.exp(-time * 6.0) * min(1.0, (0.49 - time) / 0.06)
    buzz = sum(gain * sine(frequency * harmonic, time) for harmonic, gain in ((1, 0.37), (2, 0.18), (3, 0.21), (5, 0.1), (7, 0.045)))
    return buzz * envelope


def rehearsal_bell(time):
    return sum(
        gain * sine(293.665 * mode, time) * math.exp(-time * decay)
        for mode, gain, decay in ((1, 0.48, 6.5), (2.01, 0.13, 10), (2.67, 0.15, 12), (3.82, 0.07, 19))
    )


def write_rehearsal():
    write_clip("rehearsal-clapper", 0.14, rehearsal_clapper)
    write_clip("rehearsal-drum", 0.46, rehearsal_drum)
    write_clip("rehearsal-pipa", 0.48, lambda time: 0.75 * pluck(time, 293.665))
    write_clip("rehearsal-suona", 0.49, rehearsal_reed)
    write_clip("rehearsal-bells", 0.73, rehearsal_bell)


def finale_reed(time, frequency, sustain):
    breath = min(1.0, time / 0.045, (sustain - time) / 0.14)
    phase = TAU * frequency * time + 0.19 * sine(5.1, time)
    buzz = sum(gain * math.sin(phase * harmonic) for harmonic, gain in
               ((1, 0.42), (2, 0.20), (3, 0.17), (5, 0.08), (7, 0.03)))
    return buzz * breath


def write_finale():
    beat = 60 / BPM
    length = 16 * beat
    mix = [0.0] * round(length * RATE)

    def land(at, length_seconds, voice, gain):
        start = round(at * beat * RATE)
        for offset in range(min(len(mix) - start, round(length_seconds * RATE))):
            mix[start + offset] += voice(offset / RATE) * gain

    # Two answering lines, then a held tonic. The wood and drum share the cadence.
    melody = (
        (0, 293.665, 0.87), (1, 329.628, 0.84), (2, 391.995, 0.68),
        (2.75, 440.0, 0.58), (3.5, 391.995, 0.43), (4, 293.665, 1.58),
        (6, 440.0, 0.89), (7, 493.883, 0.82), (8, 587.330, 1.14),
        (9.25, 493.883, 0.67), (10, 440.0, 1.04), (11.25, 391.995, 0.67),
        (12, 329.628, 0.90), (13, 391.995, 0.91), (14, 293.665, 1.92),
    )
    for at, frequency, sustain in melody:
        duration = sustain * beat
        land(at, duration, lambda t: finale_reed(t, frequency, duration), 0.60)
        land(at + 0.09, duration, lambda t: finale_reed(t, frequency, duration), 0.07)
    for at in (1, 3, 5, 5.5, 7, 9, 11, 12.5, 13, 13.5, 14):
        land(at, 0.14, rehearsal_clapper, 0.47)
    for at in (0, 2, 4, 6, 7.5, 8, 10, 12, 13.75, 14):
        land(at, 0.52, rehearsal_drum, 0.68 if at in (0, 8, 14) else 0.42)
    gain = 0.78 / max(0.78, max(abs(sample) for sample in mix))
    write_clip("boss-finale", length, lambda t: mix[round(t * RATE)] * gain)


def write_endless():
    write_clip("endless-fuse", 0.31, lambda t: 0.62 * pluck(t, 660 + 930 * t)
               + 0.12 * sine(1391, t) * math.exp(-t * 11))
    write_clip("endless-shield", 0.18, lambda t: 0.72 * wood_chain(t)
               + 0.37 * paper_hit(t) + 0.11 * pluck(t, 196))
    write_clip("endless-rush", 0.47, lambda t: 0.56 * drum(t, False)
               + 0.84 * drum(t - 0.21, True) if t >= 0.21 else 0.56 * drum(t, False))
    write_clip("endless-burst", 0.41, lambda t: 0.92 * drum(t, True)
               + 0.59 * paper_beat(t) + 0.20 * sine(63, t) * math.exp(-t * 12))


def write_clip(name, seconds, source):
    total = round(RATE * seconds)
    samples = array("h")
    for i in range(total):
        taper = min(1, i / 120, (total - i) / 230)
        signal = max(-1, min(1, taper * source(i / RATE)))
        samples.append(round(signal * 32000))
    with wave.open(str(ASSETS / (name + ".wav")), "wb") as handle:
        handle.setnchannels(1)
        handle.setsampwidth(2)
        handle.setframerate(RATE)
        handle.writeframes(samples.tobytes())


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--impact-only", action="store_true")
    parser.add_argument("--transition-only", action="store_true")
    parser.add_argument("--rehearsal-only", action="store_true")
    parser.add_argument("--finale-only", action="store_true")
    parser.add_argument("--endless-only", action="store_true")
    parser.add_argument("--beat-only", action="store_true")
    args = parser.parse_args()
    if args.beat_only:
        write_clip("arena-beat", 15.0, arena_beat)
        raise SystemExit(0)
    if args.endless_only:
        write_endless()
        raise SystemExit(0)
    if args.finale_only:
        write_finale()
        raise SystemExit(0)
    if args.rehearsal_only:
        write_rehearsal()
        raise SystemExit(0)
    if not args.impact_only and not args.transition_only:
        write_clip("backing", 15.0, backing)
        write_clip("arena-beat", 15.0, arena_beat)
        write_clip("pipa", 0.44, pipa)
        write_clip("suona", 0.31, suona)
        write_clip("bells", 0.78, bells)
        write_clip("ensemble", 0.45, lambda t: 0.70 * bells(t) + 0.44 * drum(t, True))
        write_clip("impact", 0.16, lambda t: 0.34 * drum(t, False))
        write_rehearsal()
        write_finale()
    if not args.transition_only:
        write_clip("paper-hit", 0.092, paper_hit)
        write_clip("paper-beat", 0.148, paper_beat)
        write_clip("wood-chain", 0.085, wood_chain)
        write_clip("chest-drop", 0.205, chest_drop)
        write_endless()
    if not args.impact_only:
        write_clip("chapter-transition", 3.20, chapter_transition)
        write_clip("chapter-wing", 0.71, chapter_wing)
        write_clip("chapter-town", 1.06, chapter_town)
