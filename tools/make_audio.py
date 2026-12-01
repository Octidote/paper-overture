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


def grain(frame):
    bits = (frame * 747796405 + 2891336453) & 0xFFFFFFFF
    bits = (((bits >> ((bits >> 28) + 4)) ^ bits) * 277803737) & 0xFFFFFFFF
    return ((bits ^ (bits >> 22)) / 2147483648) - 1.0


def soft_grain(time, take):
    frame = int(time * RATE) + 8192 * take
    return (grain(frame) + 2 * grain(frame - 1) + grain(frame - 2)) * 0.25


def string_note(time, frequency, take, strength):
    if time < 0:
        return 0.0
    # Dry pluck, resonant pluck, and a clear attack for fast strokes.
    node, damping, brightness, wood_gain, touch = (
        (0.105, 20.0, 1.03, 0.15, 0.15),
        (0.28, 3.8, 1.52, 0.12, 0.055),
        (0.18, 9.2, 1.13, 0.085, 0.095),
    )[take]
    bend = frequency * time - (0.095 + take * 0.025) * (1 - math.exp(-time * 29))
    string = sum(
        math.sin(TAU * bend * partial) * math.sin(math.pi * partial * node)
        * math.exp(-time * (damping + partial * (0.75 + brightness * 0.22))) / partial ** brightness
        for partial in range(1, 9)
    )
    wood = (sine(183, time) + 0.42 * sine(352, time)) * math.exp(-time * 25)
    contact = soft_grain(time, take) * math.exp(-time * 125)
    return 0.53 * string + (wood_gain + strength * 0.018) * wood + (touch + strength * 0.031) * contact


D3, F3, G3, A3, C4, D4, F4 = 146.832, 174.614, 196.0, 220.0, 261.626, 293.665, 349.228
PIPA_ATTACKS = (
    ((0.0, D4, 1.0),),
    ((0.0, A3, 1.0), (0.096, D4, 0.96)),
    ((0.0, F4, 1.0), (0.078, D4, 0.93), (0.156, A3, 0.92)),
)
BELL_ATTACKS = (
    ((0.0, D3, 1.0),),
    ((0.0, G3, 0.85), (0.103, G3, 1.0)),
    ((0.0, C4, 1.0), (0.090, F3, 0.94), (0.180, D3, 0.90)),
)


def stage_pipa(time, take, strength):
    strokes = sum(gain * string_note(time - offset, note, take, strength) for offset, note, gain in PIPA_ATTACKS[take])
    if strength == 2:
        root = PIPA_ATTACKS[take][0][1]
        strokes += 0.19 * string_note(time, root * 0.5, 1, 0)
    return strokes


def stage_suona(time, take, strength):
    start, end, glide = (
        (F3, F3, 0.08), (A3, D4, 0.137), (F4, D4, 0.157),
    )[take]
    onset, sustain, slope, brightness, air, vibrato = (
        (0.009, 0.065, 32.0, 1.02, 0.030, 0.005),
        (0.014, 0.187, 18.0, 0.82, 0.040, 0.014),
        (0.019, 0.248, 13.0, 0.67, 0.069, 0.049),
    )[take]
    phrase = sustain + 0.018 * strength
    body = min(1.0, time / onset) * (0.84 + 0.16 * math.exp(-time * 8))
    release = math.exp(-max(0.0, time - phrase) * slope)
    u = min(1.0, time / glide)
    pitch_cycles = start * u * glide + (end - start) * glide * u**3 * (1.0 - 0.5 * u)
    pitch_cycles += end * max(0.0, time - glide)
    drift = vibrato * sine(5.1 + 0.4 * take, time) * (1.0 - math.exp(-time * 9))
    phase = TAU * (pitch_cycles + drift)
    reed = sum(
        math.sin(phase * partial + weight * take) * weight
        * (brightness * (0.76 + (0.24 + 0.065 * strength) * math.exp(-time * 15)) if partial > 1 else 1.0)
        for partial, weight in ((1, 0.34), (2, 0.21), (3, 0.13), (4, 0.064), (5, 0.042), (6, 0.024))
    )
    breath = soft_grain(time, take) * (air + 0.060 * math.exp(-time * 50))
    tube = 0.075 * sine(start * 0.5, time) * math.exp(-time * 13) if strength == 2 else 0.0
    return body * release * ((0.85 + strength * 0.065) * reed + breath + tube)


def bell_note(time, frequency, take, strength):
    if time < 0:
        return 0.0
    # Deep bronze, a dry rim strike, and a lighter mallet.
    low, bright, damping, contact = (
        (1.22, 0.64, 0.76, 0.85),
        (0.83, 1.45, 2.7, 1.16),
        (1.02, 1.14, 1.42, 1.04),
    )[take]
    modes = ((1, 0.34, 4.0), (1.50, 0.18, 5.4), (2.09, 0.16, 8.0), (2.74, 0.071, 12.0),
             (3.91, 0.043, 20.0), (5.24, 0.022, 33.0))
    metal = sum(
        sine(frequency * mode * (1.0 + 0.002 * take * (mode - 1.0)), time)
        * gain * math.exp(-time * decay * damping) * (low if mode < 2.0 else bright)
        for mode, gain, decay in modes
    )
    mallet = (soft_grain(time, take) * 0.18 + sine(322, time) * 0.12) * math.exp(-time * 88) * contact
    resonance = 0.075 * sine(frequency * 0.5, time) * math.exp(-time * 5.2) if strength == 2 else 0.0
    return (0.86 + strength * 0.065) * metal + (0.78 + strength * 0.19) * mallet + resonance


def stage_bells(time, take, strength):
    return sum(gain * bell_note(time - offset, note, take, strength) for offset, note, gain in BELL_ATTACKS[take])


def sleeve_sound(time, catching):
    frame = round(time * RATE)
    wool = sum(grain(frame // 2 - offset) for offset in range(5)) * 0.2
    travel = min(1.0, time / (0.013 if catching else 0.041)) * math.exp(-time * (34 if catching else 17))
    thump = 0.12 * sine(125, time) * math.exp(-time * 45) if catching else 0.0
    return (0.26 * wool + thump) * travel


def boss_board_contact(time, landing):
    tap = soft_grain(time, 3) * math.exp(-time * 108.0)
    frequency = 70 if landing else 93
    decay = 15.0 if landing else 31.0
    body = (0.72 * sine(frequency, time) + 0.24 * sine(147, time)) * math.exp(-time * decay)
    wood = (0.15 * sine(287, time) + 0.078 * sine(461, time)) * math.exp(-time * 51.0)
    return body + wood + tap * (0.29 if landing else 0.40)


def boss_sweep_foley(time):
    frame = round(time * RATE)
    coarse = (grain(frame // 7) + 2 * grain(frame // 7 - 1) + grain(frame // 7 - 2)) * 0.25
    fabric = 0.82 * coarse + 0.18 * soft_grain(time, 5)
    rise = min(1.0, time / 0.037)
    envelope = rise * math.exp(-max(0.0, time - 0.037) * 13.0)
    return envelope * (fabric * 0.50 + 0.12 * sine(107 - 60 * time, time))


def boss_paper_foley(time):
    frame = round(time * RATE)
    edge = 0.75 * grain(frame) - 0.30 * grain(frame - 1)
    crackle = sum(math.exp(-(time - offset) * decay) * gain
                  for offset, decay, gain in ((0.0, 81, 0.53), (0.011, 96, 0.27), (0.021, 97, 0.16))
                  if time >= offset)
    fold = 0.16 * sine(418, time) * math.exp(-time * 51.0)
    return edge * crackle + fold


def write_boss_foley():
    write_clip("boss-land", 0.32, lambda t: boss_board_contact(t, True), release=0.077, target_rms=0.20)
    write_clip("boss-step", 0.14, lambda t: boss_board_contact(t, False), release=0.036, target_rms=0.17)
    write_clip("boss-sweep", 0.32, boss_sweep_foley, release=0.060, target_rms=0.19)
    write_clip("boss-paper", 0.15, boss_paper_foley, release=0.035, target_rms=0.16)


def write_instruments():
    voices = (
        ("pipa", stage_pipa, 0.55, 0.088),
        ("suona", stage_suona, 0.47, 0.119),
        ("bells", stage_bells, 0.96, 0.104),
    )
    for name, voice, combat_tail, action_rms in voices:
        for strength, label in enumerate(("plain", "beat", "ensemble")):
            for take, suffix in enumerate("abc"):
                asset = name if strength == 0 and take == 0 else f"{name}-{label}-{suffix}"
                write_clip(asset, combat_tail, lambda t: voice(t, take, strength),
                           release=0.10, target_rms=action_rms * (1.0, 1.12, 1.23)[strength])
    write_clip("bells-echo", 0.35, lambda t: bell_note(t, D3, 0, 0), release=0.12, target_rms=0.094)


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


def write_rehearsal():
    write_clip("rehearsal-clapper", 0.14, rehearsal_clapper)
    write_clip("rehearsal-drum", 0.46, rehearsal_drum)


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


def soft_peak(sample):
    excess = max(0.0, abs(sample) - 18000)
    if excess == 0.0:
        return sample
    return math.copysign(18000 + 9000 * excess / (9000 + excess), sample)


def write_clip(name, seconds, source, release=230 / RATE, target_rms=None):
    total = round(RATE * seconds)
    samples = array("h")
    for i in range(total):
        taper = min(1, i / 120, (total - i) / (release * RATE))
        if release > 0.01:
            taper = taper * taper * (3.0 - 2.0 * taper)
        signal = max(-1, min(1, taper * source(i / RATE)))
        samples.append(round(signal * 32000))
    if target_rms is not None:
        target = 32000 * target_rms
        gain = target / math.sqrt(sum(sample * sample for sample in samples) / total)
        for _ in range(4):
            leveled = array("h", (round(soft_peak(gain * sample)) for sample in samples))
            rms = math.sqrt(sum(sample * sample for sample in leveled) / total)
            gain *= target / rms
        samples = leveled
    with wave.open(str(ASSETS / (name + ".wav")), "wb") as handle:
        handle.setnchannels(1)
        handle.setsampwidth(2)
        handle.setframerate(RATE)
        handle.writeframes(samples.tobytes())


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--impact-only", action="store_true")
    parser.add_argument("--transition-only", action="store_true")
    parser.add_argument("--rehearsal-only", action="store_true",
                        help="Render the shared clapper and drum for make_rehearsal_audio.py.")
    parser.add_argument("--finale-only", action="store_true")
    parser.add_argument("--endless-only", action="store_true")
    parser.add_argument("--beat-only", action="store_true")
    parser.add_argument("--instruments-only", action="store_true")
    parser.add_argument("--boss-foley-only", action="store_true")
    args = parser.parse_args()
    if args.boss_foley_only:
        write_boss_foley()
        raise SystemExit(0)
    if args.instruments_only:
        write_instruments()
        write_clip("boss-sleeve-open", 0.21, lambda t: sleeve_sound(t, False))
        write_clip("boss-sleeve-block", 0.16, lambda t: sleeve_sound(t, True))
        raise SystemExit(0)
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
        write_instruments()
        write_clip("boss-sleeve-open", 0.21, lambda t: sleeve_sound(t, False))
        write_clip("boss-sleeve-block", 0.16, lambda t: sleeve_sound(t, True))
        write_clip("impact", 0.16, lambda t: 0.34 * drum(t, False))
        write_boss_foley()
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
