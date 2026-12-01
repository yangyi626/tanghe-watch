#!/usr/bin/env python3
"""Extract stage silhouettes from our existing MiniMax portraits; no API call.

Coordinates are authored in a 342x512 preview of the source. These are deliberately
front-facing stage portraits, not a substitute for animated character models.
"""
from pathlib import Path
from PIL import Image, ImageDraw, ImageFilter

ROOT = Path(__file__).resolve().parents[2]
VISUALS = ROOT / "assets/yongchang/visuals"
SHAPES = {
    "emperor": [(38,405),(48,369),(62,340),(78,301),(99,278),(126,262),
                (135,251),(130,239),(109,243),(99,239),(96,228),(99,218),
                (119,208),(125,205),(124,159),(128,136),(141,124),(163,117),
                (180,120),(194,136),(204,155),(208,179),(225,173),(242,174),
                (251,182),(253,193),(249,201),(211,215),(210,240),(224,253),
                (254,268),(276,295),(292,337),(305,376),(310,406)],
    "veteran": [(103,512),(119,484),(142,466),(157,439),(165,410),(175,384),
                (179,352),(192,320),(201,290),(213,265),(228,249),(229,234),
                (211,225),(196,209),(189,188),(185,165),(182,145),(177,139),
                (182,116),(186,100),(201,90),(218,83),(237,81),(258,87),
                (275,101),(288,126),(291,151),(285,178),(279,197),(290,201),
                (309,208),(326,221),(338,240),(342,263),(342,512)],
}

for name, points in SHAPES.items():
    im = Image.open(VISUALS / f"{name}.png").convert("RGBA")
    mask = Image.new("L", im.size)
    sx, sy = im.width / 342, im.height / 512
    ImageDraw.Draw(mask).polygon([(round(x*sx),round(y*sy)) for x,y in points],fill=255)
    mask = mask.filter(ImageFilter.GaussianBlur(0.8))
    im.putalpha(mask)
    bounds = mask.getbbox()
    im.crop(bounds).save(VISUALS / f"{name}_stage.png")
    print(f"{name}: local silhouette prepared")
