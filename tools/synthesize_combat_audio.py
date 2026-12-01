#!/usr/bin/env python3
"""Original material-specific combat foley, rendered once and played offline."""
from pathlib import Path
import wave
import numpy as np

ROOT = Path(__file__).resolve().parents[1] / "assets/audio"
RATE = 24000
rng = np.random.default_rng(1386)


def save(name, duration, function):
    t = np.arange(int(RATE * duration)) / RATE
    sound = function(t)
    sound *= np.minimum(t / 0.006, 1) * np.minimum((duration - t) / 0.018, 1)
    sound = np.clip(sound, -0.85, 0.85)
    with wave.open(str(ROOT / (name + ".wav")), "wb") as output:
        output.setnchannels(1)
        output.setsampwidth(2)
        output.setframerate(RATE)
        output.writeframes((sound * 32767).astype("<i2").tobytes())


def noise(t, width=5):
    return np.convolve(rng.normal(0, 1, len(t)), np.ones(width) / width, mode="same")


save("blade_swing", .28, lambda t: noise(t, 3) * np.sin(np.pi*t/.28)**1.6 * .27)
save("body_hit", .30, lambda t: (np.sin(2*np.pi*132*t)*.26 + noise(t, 13)*.25)*np.exp(-t*23))
save("blade_parry", .85, lambda t: sum(np.sin(2*np.pi*f*t)*a*np.exp(-t*d) for f,a,d in [(1720,.19,9),(2310,.12,7),(3490,.06,12)])+noise(t,2)*np.exp(-t*85)*.25)
save("wood_hit", .65, lambda t: (noise(t,4)*.31+np.sin(2*np.pi*94*t)*.22)*np.exp(-t*12)+noise(t,2)*np.exp(-((t-.12)/.014)**2)*.14)
save("stone_drop", .55, lambda t: (np.sin(2*np.pi*78*t)*.24+noise(t,9)*.20)*np.exp(-t*20)+np.sin(2*np.pi*740*t)*np.exp(-t*26)*.05)
save("step_soft", .24, lambda t: noise(t,18)*np.exp(-t*22)*.22+np.sin(2*np.pi*75*t)*np.exp(-t*35)*.12)
print("Prepared six original combat/interaction foley files.")
