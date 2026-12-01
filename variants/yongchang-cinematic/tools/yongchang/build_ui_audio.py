#!/usr/bin/env python3
"""Reproduce the original, short wooden UI click using only the standard library."""
import array
import math
from pathlib import Path
import random
import wave

ROOT = Path(__file__).resolve().parents[2]
RATE = 48000


def main():
    rng = random.Random(1388)
    samples = []
    low = 0.0
    for i in range(round(RATE * 0.12)):
        t = i / RATE
        low += 0.18 * (rng.uniform(-1, 1) - low)
        attack = min(1.0, t / 0.0015)
        wood = (math.sin(math.tau * 720 * t) * math.exp(-t * 95)
                + 0.38 * math.sin(math.tau * 1180 * t) * math.exp(-t * 110))
        body = 0.30 * math.sin(math.tau * 330 * t) * math.exp(-t * 65)
        texture = low * 0.65 * math.exp(-t * 135)
        tail = min(1.0, (0.12 - t) / 0.012)
        samples.append((wood + body + texture) * attack * tail)
    peak = max(abs(s) for s in samples)
    pcm = array.array("h", (round(s / peak * 26000) for s in samples))
    # WAV PCM is little endian even when regenerated on a big-endian system.
    import sys
    if sys.byteorder != "little":
        pcm.byteswap()
    destination = ROOT / "assets/yongchang/sound/ui_click.wav"
    with wave.open(str(destination), "wb") as stream:
        stream.setparams((1, 2, RATE, 0, "NONE", "not compressed"))
        stream.writeframes(pcm.tobytes())
    print(destination.relative_to(ROOT))


if __name__ == "__main__":
    main()
