#!/usr/bin/env python3
"""Reproducible original rain and wet-stone footsteps; requires ffmpeg."""
import array
import math
from pathlib import Path
import random
import subprocess
import tempfile
import wave

ROOT = Path(__file__).resolve().parents[2]
RATE = 32000


def encode(name, samples, channels):
    destination = ROOT / "assets/yongchang/sound" / (name + ".ogg")
    destination.parent.mkdir(parents=True, exist_ok=True)
    with tempfile.TemporaryDirectory() as folder:
        raw = Path(folder) / "source.wav"
        with wave.open(str(raw), "wb") as stream:
            stream.setparams((channels, 2, RATE, 0, "NONE", "not compressed"))
            stream.writeframes(samples.tobytes())
        subprocess.run(["ffmpeg", "-v", "error", "-y", "-i", str(raw),
                        "-c:a", "libvorbis", "-q:a", "5", str(destination)], check=True)
    print(destination.relative_to(ROOT))


def main():
    rng = random.Random(301388)
    seconds = 24
    # Independent channels, softened midrange hiss and low runoff. Start/end
    # overlap removes a discontinuity when Godot loops the ambience.
    buffers = []
    for _ in range(2):
        low = deep = 0.0
        channel = []
        for i in range(RATE * (seconds + 1)):
            noise = rng.uniform(-1, 1)
            low += 0.23 * (noise - low)
            deep += 0.006 * (noise - deep)
            swell = 0.87 + 0.10 * math.sin(i / RATE * math.tau / 8)
            channel.append((low * 0.60 + deep * 1.8 + noise * 0.045) * swell)
        overlap = RATE
        for i in range(overlap):
            t = i / overlap
            channel[i] = channel[-overlap+i] * (1-t) + channel[i] * t
        buffers.append(channel[:RATE*seconds])
    rain = array.array("h")
    for pair in zip(*buffers):
        rain.extend(int(max(-1, min(1, s)) * 28000) for s in pair)
    encode("rain", rain, 2)
    step = array.array("h")
    low = 0.0
    for i in range(int(RATE * 0.52)):
        t = i / RATE
        noise = rng.uniform(-1, 1)
        low += 0.11 * (noise-low)
        heel = math.exp(-t*42) * (low*1.4 + math.sin(t*math.tau*86)*0.15)
        sole = math.exp(-((t-0.075)/0.042)**2) * noise * 0.07
        envelope = min(1.0, t/0.003)
        step.append(int(max(-1, min(1, (heel+sole)*envelope))*29000))
    encode("step", step, 1)


if __name__ == "__main__":
    main()
