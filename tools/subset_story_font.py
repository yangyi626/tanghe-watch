#!/usr/bin/env python3
"""Subset an OFL Noto Serif SC source; retain the license and use a new family name."""
from pathlib import Path
import sys
from fontTools import ttLib, subset

root = Path(__file__).resolve().parents[1]
source = Path(sys.argv[1])
text = ''.join(chr(i) for i in range(32, 127))
for folder, extension in [('scripts', '*.gd'), ('data', '*.json')]:
    for path in (root / folder).rglob(extension):
        text += path.read_text()
font = ttLib.TTFont(source)
options = subset.Options()
options.layout_features = ['*']
subsetter = subset.Subsetter(options=options)
subsetter.populate(text=text)
subsetter.subset(font)
for name in font['name'].names:
    if name.nameID in [1, 3, 4, 6]:
        value = 'TangHeStorySerif' if name.nameID == 6 else 'TangHe Story Serif'
        name.string = value.encode(name.getEncoding(), errors='replace')
font.save(root / 'assets/fonts/TangHeStorySerif.otf')
