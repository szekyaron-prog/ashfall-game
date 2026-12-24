"""Turns the photographs taken by tools/stills.tscn into the menu's backgrounds.

    python3 tools/pack_stills.py <folder with the .png files>
"""
import sys
from pathlib import Path

from PIL import Image

src = Path(sys.argv[1])
out = Path(__file__).resolve().parent.parent / "assets" / "ui" / "menu"
out.mkdir(parents=True, exist_ok=True)
for p in sorted(src.glob("*.png")):
    im = Image.open(p).convert("RGB")
    if p.stem.endswith("_depth"):
        im = im.convert("L").resize((552, 310), Image.LANCZOS)
    im.save(out / f"{p.stem}.webp", quality=90, method=6)
    print(p.stem, im.size)
