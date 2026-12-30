"""Rockets and explosion of the robots' basic attack (BOSS-MECH-02).

Cuts 普攻飛彈總圖.png (384 px cells: big rocket 2, small rocket 2, explosion 6) into one strip each. The
body of a rocket stays in the middle of its frame, because the game turns it around that point.

Usage: python tools/import_rocket_fx.py
"""

from __future__ import annotations

import sys
from pathlib import Path

from PIL import Image

sys.path.insert(0, str(Path(__file__).resolve().parent))
from art_paths import art_dir  # noqa: E402

SHEET = "monster_齒輪荒原_不受控的多功能大型機器人/普攻飛彈/普攻飛彈總圖.png"
OUT = Path(__file__).resolve().parent.parent / "assets/enemies/effects"
CELL = 384
# name: (row, frames, half width, half height) around the middle of the cell
STRIPS = {"rocket_big": (0, 2, 120, 32), "rocket_small": (1, 2, 72, 20), "rocket_blast": (2, 6, 192, 192)}


def main() -> None:
    src = Image.open(art_dir("怪物") / SHEET).convert("RGBA")
    OUT.mkdir(parents=True, exist_ok=True)
    for name, (row, frames, hw, hh) in STRIPS.items():
        strip = Image.new("RGBA", (frames * hw * 2, hh * 2))
        for i in range(frames):
            cx, cy = i * CELL + CELL // 2, row * CELL + CELL // 2
            whole = src.crop((i * CELL, row * CELL, (i + 1) * CELL, (row + 1) * CELL)).getbbox()
            part = src.crop((cx - hw, cy - hh, cx + hw, cy + hh))
            box = part.getbbox()
            if (box[2] - box[0], box[3] - box[1]) != (whole[2] - whole[0], whole[3] - whole[1]):
                raise SystemExit(f"{name} {i + 1}: the picture does not fit its frame")
            strip.paste(part, (i * hw * 2, 0))
        strip.save(OUT / f"{name}.png", optimize=True)
        print(name, strip.size)


if __name__ == "__main__":
    main()
