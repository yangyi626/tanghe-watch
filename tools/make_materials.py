#!/usr/bin/env python3
"""Deterministic original surface maps for TangHe's small historical sets."""
from pathlib import Path
import numpy as np
from PIL import Image, ImageFilter

OUT = Path(__file__).resolve().parents[1] / 'assets/materials'
OUT.mkdir(parents=True, exist_ok=True)
RNG = np.random.default_rng(1387)
SIZE = 512


def noise(scale):
    small = Image.fromarray(RNG.integers(0, 255, (scale, scale), dtype=np.uint8))
    return np.asarray(small.resize((SIZE, SIZE), Image.Resampling.BICUBIC), dtype=float) / 255 - .5


def write(name, height, variation, roughness=.85):
    height = np.clip(height, 0, 1)
    shade = np.clip(variation, .04, 1)
    rgb = np.stack([shade * 1.015, shade, shade * .98], axis=2)
    Image.fromarray(np.uint8(np.clip(rgb, 0, 1) * 255)).save(OUT / f'{name}_color.png')
    dx = np.roll(height, -1, axis=1) - np.roll(height, 1, axis=1)
    dy = np.roll(height, -1, axis=0) - np.roll(height, 1, axis=0)
    normal = np.stack([-dx * 6, dy * 6, np.ones_like(height)], axis=2)
    normal /= np.linalg.norm(normal, axis=2, keepdims=True)
    Image.fromarray(np.uint8((normal * .5 + .5) * 255)).save(OUT / f'{name}_normal.png')
    rough = np.clip(roughness + noise(16) * .12, .15, 1)
    Image.fromarray(np.uint8(rough * 255)).save(OUT / f'{name}_roughness.png')


y, x = np.mgrid[:SIZE, :SIZE]
fine = noise(128) * .035 + noise(32) * .05
# Staggered, bevelled stone slabs with small mineral marks and worn centres.
row = y // 128
px = (x + (row % 2) * 128) % 256
py = y % 128
edge = np.minimum.reduce([px, 255 - px, py, 127 - py]).astype(float)
bevel = np.clip((edge - 2) / 5, 0, 1)
stone_variation = .68 + noise(4) * .13 + fine + noise(64) * .025
write('stone', bevel * .12 + fine * .2, stone_variation * (.68 + bevel * .32), .69)

# Grain follows the length of structural timbers, with a quiet lacquer sheen.
grain = (np.sin(x * .23 + noise(8) * 5) + np.sin(x * .09 + noise(6) * 3)) * .5
wood = .73 + grain * .045 + noise(16) * .08 + fine
write('timber', grain * .018 + fine * .08 + .5, wood, .65)

plaster = .82 + noise(4) * .06 + noise(12) * .06 + fine * .6
write('plaster', .5 + noise(32) * .03 + fine * .08, plaster, .94)

soil = .66 + noise(7) * .17 + noise(32) * .10 + noise(128) * .08
write('soil', .5 + noise(32) * .07 + fine * .13, soil, .95)

# Curved clay roof tiles, staggered at the ends of each row.
tx = (x + (y // 128 % 2) * 32) % 64
ty = y % 128
curve = np.sin(np.pi * tx / 64)
overlap = np.clip(ty / 7, 0, 1) * np.clip((127 - ty) / 3, 0, 1)
tile = .60 + curve * .13 + fine * .55 + noise(8) * .045
write('roof', .45 + curve * .10 + overlap * .035, tile * (.70 + overlap * .30), .57)

# Soft contact shadow used beneath characters and loose props, never a black disc.
n = 128
yy, xx = np.mgrid[:n, :n] / (n - 1) * 2 - 1
alpha = np.clip(1 - np.sqrt(xx**2 + yy**2), 0, 1)**2 * .37
rgba = np.zeros((n, n, 4), dtype=np.uint8)
rgba[:, :, :3] = [13, 18, 23]
rgba[:, :, 3] = np.uint8(alpha * 255)
Image.fromarray(rgba).save(OUT / 'contact_shadow.png')
print('Wrote 16 original surface/contact maps, seed1387.')
