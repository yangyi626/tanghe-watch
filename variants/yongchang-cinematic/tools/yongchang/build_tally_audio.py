#!/usr/bin/env python3
"""Rebuild the original copper-on-wood cinematic cue, without external assets."""
import array
import math
from pathlib import Path
import random
import sys
import wave

RATE = 48000
ROOT = Path(__file__).resolve().parents[2]


def main():
    rng = random.Random(1389)
    samples = []
    for i in range(round(RATE * 0.65)):
        t = i / RATE
        attack = min(1.0, t / 0.0015)
        ring = sum(weight * math.sin(math.tau * hz * t) * math.exp(-t * decay)
                   for hz, weight, decay in [(682, 1, 12), (1093, .45, 16),
                                             (1817, .22, 22), (247, .5, 40)])
        impact = rng.uniform(-1, 1) * .24 * math.exp(-t * 150)
        samples.append((ring + impact) * attack * min(1, (.65 - t) / .02))
    peak = max(abs(s) for s in samples)
    pcm = array.array('h', (round(s / peak * 24000) for s in samples))
    if sys.byteorder != 'little':
        pcm.byteswap()
    destination = ROOT / 'assets/yongchang/sound/tally.wav'
    with wave.open(str(destination), 'wb') as stream:
        stream.setparams((1, 2, RATE, 0, 'NONE', 'not compressed'))
        stream.writeframes(pcm.tobytes())
    print(destination.relative_to(ROOT))


if __name__ == '__main__':
    main()
