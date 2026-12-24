"""Make 2x (220x198) frames of a character from the art library masters (HD-CHAR-01, DEC-382).

Every 110x99 frame in assets/characters/v2/<job>/<set>/ is paired with the master it was made from.
The master is first scaled to 110x99 and must equal the frame in the game pixel for pixel, so a wrong
pairing stops the import. Then the same master is written at 220x198 to <out>/<set>/<frame>.png.
tools/pack_hd_character.gd turns that folder into assets/characters/v2_hd/.

Only the male swordsman so far.

Usage:
    python tools/import_hd_character.py <out folder outside the project> [--src <劍士 folder>]
    godot --headless --path . --script res://tools/pack_hd_character.gd -- --src=<out folder>
"""

from __future__ import annotations

import argparse
import sys
from functools import lru_cache
from pathlib import Path

from PIL import Image, ImageOps

sys.path.insert(0, str(Path(__file__).resolve().parent))
from art_paths import art_dir  # noqa: E402
from import_v2_jobs import DIRS, OUT_H, OUT_W, resize_clean  # noqa: E402
from import_warrior_actions_v2 import DIRS4, WHIRL_DIRS8  # noqa: E402

GAME = Path(__file__).resolve().parent.parent / "assets" / "characters" / "v2" / "warrior"
V2 = "動作/劍士動作修正版_v2/男"
FACING = {"e": "east", "w": "west", "s": "south", "n": "north"}
SCALE = 2


@lru_cache(maxsize=8)
def _open(path: Path) -> Image.Image:
    return Image.open(path).convert("RGBA")


def _whole(path: Path, mirror: bool = False):
    im = _open(path)
    if im.size != (640, 576):
        raise SystemExit(f"{path}: expected 640x576, got {im.size}")
    if mirror:
        im = ImageOps.mirror(im)
    return lambda k: resize_clean(im, OUT_W * k, OUT_H * k)


def _combo(sheet: Path, index: int):
    x, y = (index % 9) * 384, (index // 9) * 384
    cell = _open(sheet).crop((x, y, x + 384, y + 384))

    def draw(k: int) -> Image.Image:
        frame = Image.new("RGBA", (110 * k, 110 * k))
        frame.paste(cell.resize((106 * k, 106 * k), Image.Resampling.LANCZOS), (2 * k, 0))
        return frame

    return draw


def source(src: Path, folder: str, name: str):
    """The drawing function (scale -> picture) of one game frame."""
    dirs8, dirs4, parts = dict(DIRS), dict(DIRS4), name.split("_")
    if folder == "male_sword":
        motion = {"idle": "持劍待機", "walk": "持劍走路", "jump": "持劍跳躍", "attack": "揮劍"}[parts[0]]
        return _whole(src / "動作/男" / motion / dirs8[parts[1]] / f"{int(parts[2]) + 1:02d}.png")
    if folder == "male":
        return _whole(src / "動作/男/死亡" / dirs8[parts[1]] / f"{int(parts[2]) + 1:02d}.png")
    if folder == "male_sword_slam":
        return _whole(src / "動作/男/震地" / dirs8[parts[1]] / f"{int(parts[2]):02d}.png")
    if folder == "male_sword_sweep":
        return _whole(src / V2 / "Q_拔劍橫掃_33幀" / dirs4[parts[1]] / "body" / f"{int(parts[2]) + 1:02d}.png")
    if folder == "male_sword_whirl":
        angle = int(parts[1]) if parts[0] == "whirl12" else dict(WHIRL_DIRS8)[parts[1]]
        return _whole(src / V2 / "W_金色旋風斬_24幀/S_南/body" / f"{angle + 1:02d}.png", mirror=True)
    if folder == "male_sword_combo":
        sheet = src / V2 / "swordsman-godot-project/assets" / f"attack_{FACING[parts[1]]}.png"
        return _combo(sheet, int(parts[2]))
    raise SystemExit(f"no master known for {folder}/{name}")


def main() -> None:
    ap = argparse.ArgumentParser()
    ap.add_argument("out", type=Path)
    ap.add_argument("--src", type=Path, default=None)
    args = ap.parse_args()
    src = args.src or art_dir("角色/職業角色/劍士")
    count = 0
    for folder in ("male", "male_sword", "male_sword_combo", "male_sword_slam", "male_sword_sweep", "male_sword_whirl"):
        dst = args.out / folder
        dst.mkdir(parents=True, exist_ok=True)
        # The unarmed walk / jump / attack are not used by the armed swordsman.
        for frame in sorted((GAME / folder).glob("die_*.png" if folder == "male" else "*.png")):
            draw = source(src, folder, frame.stem)
            game = Image.open(frame).convert("RGBA")
            if draw(1).tobytes() != game.tobytes():
                raise SystemExit(f"{folder}/{frame.name} was not made from that master")
            draw(SCALE).save(dst / frame.name)
            count += 1
    print(f"DONE: {count} frames, all masters matched")


if __name__ == "__main__":
    main()
