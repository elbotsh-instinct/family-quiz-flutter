"""Render the game sound set from original synthesis and bundled CC0 Foley."""
from array import array
from math import exp, sin, tau
from pathlib import Path
from random import Random
import wave

ROOT = Path(__file__).resolve().parents[2] / "assets/audio"
RATE = 24000
# note sequence, interval (ms), decay (ms), peak dBFS
SCORE = {
    "tap": ([740], 0, 72, -15),
    "tick": ([1175], 0, 95, -14),
    "correct": ([587, 740, 880, 1175], 69, 420, -9),
    "wrong": ([330, 247], 112, 315, -10),
    "question": ([147, 220, 294, 440, 554], 89, 660, -12),
    "lock": ([147, 110], 181, 540, -10),
    "reveal": ([440, 554, 659], 39, 220, -15),
    "climb": ([880, 1175], 73, 285, -12),
    "help": ([659, 988, 1319, 988], 57, 310, -12),
    "fall": ([294, 277, 220, 147], 142, 680, -9),
    "slot": ([392, 784], 96, 142, -13),
    "sheet": ([], 0, 280, -13),
    "palm": ([131], 0, 237, -10),
    "cheer": ([784, 988], 63, 339, -11),
    "board": ([392, 587, 784], 47, 252, -13),
    "timeout": ([523, 392, 262], 100, 300, -12),
    "finale": ([294, 440, 587, 740, 880, 1175, 1479, 1760], 99, 950, -8),
}
FOLEY = {
    "slot": ("ml_fx_tile_click", 92),
    "palm": ("ml_fx_paddle_slap", 0),
    "sheet": ("ml_fx_paper_turn", 0),
    "cheer": ("applause", 0),
    "lock": ("ml_fx_thud_wrong", 0),
    "board": ("ml_fx_stone_click", 0),
    "tap": ("ml_fx_light_click", 0),
    "finale": ("applause", 450),
}


def render(name, notes, interval, decay, db):
    rng = Random(name)
    samples = [0.] * ((decay + max(0, len(notes) - 1) * interval) * RATE // 1000)
    for index, hz in enumerate(notes):
        start = index * interval * RATE // 1000
        for i in range(decay * RATE // 1000):
            t = i / RATE
            phase = tau * hz * t
            envelope = min(1, t * 350) * exp(-5300 * t / decay)
            bell = sin(phase) + .32 * sin(phase * 2.002) + .16 * sin(phase * 3.01)
            samples[start + i] += envelope * (bell + .16 * rng.uniform(-1, 1) * exp(-190 * t))

    if name in FOLEY:
        source, delay = FOLEY[name]
        with wave.open(str(ROOT / (source + ".wav"))) as sound:
            assert sound.getparams()[:3] == (1, 2, RATE)
            data = array("h", sound.readframes(sound.getnframes()))
        peak = max(map(abs, data))
        for i, value in enumerate(data, delay * RATE // 1000):
            if i >= len(samples):
                break
            samples[i] += value / peak * (1.5 if name == "palm" else .73)

    # Two early reflections. Keep the dry attack distinct on small speakers.
    dry = samples.copy()
    for delay, gain in ((.023, .13), (.041, .08)):
        offset = int(delay * RATE)
        for i in range(offset, len(samples)):
            samples[i] += dry[i - offset] * gain
    for i in range(240):
        samples[i] *= min(1, i / 22)
        samples[-1 - i] *= i / 240
    scale = 32767 * 10 ** (db / 20) / max(map(abs, samples))
    pcm = array("h", (round(x * scale) for x in samples))
    with wave.open(str(ROOT / f"show_{name}.wav"), "wb") as out:
        out.setparams((1, 2, RATE, len(pcm), "NONE", "not compressed"))
        out.writeframes(pcm.tobytes())


# Add a tuned body under each recorded impact and remove low frequency drift.
# Preserve attack timing and sample count so animation sync stays unchanged.
IMPACTS = {
    "paddle_slap": (196, -10), "hammer_knock": (147, -9),
    "stamp_press": (185, -10), "paper_turn": (0, -13),
    "tile_click": (659, -12), "stone_click": (392, -12),
    "tick": (988, -15), "ring_right": (1175, -10),
    "thud_wrong": (110, -10), "button_press": (494, -11),
    "step_cell": (247, -11), "card_turn": (0, -12),
    "pen_paper": (0, -14), "light_click": (1319, -14),
    "buzzer_wrong": (123, -11), "win_sting": (0, -8),
    "horn_wrong": (165, -11), "wooden_stop": (330, -10),
}


def mix_impact(name, frequency, db):
    filename = f"ml_fx_{name}.wav"
    source = Path(__file__).parent / "originals" / filename
    with wave.open(str(source)) as sound:
        params = sound.getparams()
        assert params[:3] == (1, 2, RATE)
        data = array("h", sound.readframes(params.nframes))
    peak = max(map(abs, data))
    onset = next(i for i, x in enumerate(data) if abs(x) > peak * .15)
    mix = []
    previous = 0
    for i, value in enumerate(data):
        x = value / peak
        previous += .018 * (x - previous)
        t = max(0, i - onset) / RATE
        cavity = sin(tau * frequency * t) * exp(-34 * t)
        early = data[i - 312] / peak if i >= 312 else 0
        mixed = x - previous + .14 * early + .30 * cavity
        mix.append(mixed / (1 + .38 * abs(mixed)) * min(1, (len(data) - i - 1) / 96))
    scale = 32767 * 10 ** (db / 20) / max(map(abs, mix))
    with wave.open(str(ROOT / filename), "wb") as out:
        out.setparams(params)
        out.writeframes(array("h", (round(x * scale) for x in mix)).tobytes())


if __name__ == "__main__":
    for impact, (pitch, level) in IMPACTS.items():
        mix_impact(impact, pitch, level)
    for cue, score in SCORE.items():
        render(cue, *score)
