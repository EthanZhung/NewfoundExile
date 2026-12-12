"""Import the painted surroundings of the star ring field and the six villages (ART-BG-01).

Each delivery folder in 地圖/原野與教官村莊背景美化/<場景>/ has a 背景配置.json and three
2304x1408 layers that share one canvas with the walkable tiles of the scene:
    外圍背景  -> assets/villages/backdrops/<scene_id>_back.webp   (below the floor tiles)
    交界裝飾  -> assets/villages/backdrops/<scene_id>_trim.webp   (above tiles and edges, below props)
    前景遮擋  -> assets/villages/backdrops/<scene_id>_front.webp  (tree tops that cover the player)
The canvas position and the foreground pieces are written to "ground" and "overlays" of
assets/maps/layouts/<scene_id>.json; walkable cells and interaction points are not touched.
合成預覽 and 格網疊圖 are review images and are not imported.

Lossless WebP keeps every visible pixel and is far smaller than the PNG masters.

Usage: python tools/import_scene_backdrops.py [<場景 folder root>]
"""

from __future__ import annotations

import json
import re
import sys
from pathlib import Path

import numpy as np
from PIL import Image

sys.path.insert(0, str(Path(__file__).resolve().parent))
from art_paths import art_dir  # noqa: E402

REPO_ROOT = Path(__file__).resolve().parent.parent
OUT_DIR = REPO_ROOT / "assets/villages/backdrops"
LAYOUT_DIR = REPO_ROOT / "assets/maps/layouts"
LAYERS = {"back": "外圍背景", "trim": "交界裝飾", "front": "前景遮擋"}
SCENES = 7


def load(folder: Path, name: str, size: list[int]) -> dict[str, Image.Image]:
    images = {}
    for part, title in LAYERS.items():
        with Image.open(folder / f"{name}_{title}.png") as im:
            if list(im.size) != size:
                raise SystemExit(f"{name}_{title}: {im.size}, config says {size}")
            if part == "back":
                images[part] = im.convert("RGB")
                continue
            px = np.array(im.convert("RGBA"))
            px[px[..., 3] == 0] = 0  # hidden colours only make the file bigger
            images[part] = Image.fromarray(px, "RGBA")
    return images


def write_layout(path: Path, config: dict) -> None:
    """Adds the two keys at the end of the file so the rest of it stays as delivered."""
    text = path.read_bytes().decode("utf-8").replace("\r\n", "\n")
    text = re.sub(r',\n  "ground": .*\n  "overlays": .*\n}\s*$', "\n}", text)
    extra = "".join(f',\n  "{key}": {json.dumps(config[key], ensure_ascii=False)}' for key in ("ground", "overlays"))
    text = text.rstrip().removesuffix("}").rstrip() + extra + "\n}\n"
    json.loads(text)
    path.write_text(text, encoding="utf-8", newline="\n")


def main() -> None:
    if len(sys.argv) > 2:
        raise SystemExit(__doc__)
    src = art_dir(sys.argv[1] if len(sys.argv) > 1 else "地圖/原野與教官村莊背景美化")
    jobs = []
    for config_path in sorted(src.glob("*/背景配置.json")):  # check everything before the first write
        config = json.loads(config_path.read_text(encoding="utf-8"))
        layout_path = LAYOUT_DIR / f"{config['scene_id']}.json"
        layout = json.loads(layout_path.read_text(encoding="utf-8"))
        for key in ("landmarks_and_interactions", "lights"):
            if layout[key] != config[key]:
                raise SystemExit(f"{config['scene_id']}: {key} differs from the game layout, the art was made for another one")
        jobs.append((config, layout_path, load(config_path.parent, config["name"], config["ground"]["size"])))
    if len(jobs) != SCENES:
        raise SystemExit(f"expected {SCENES} scenes in {src}, found {len(jobs)}")
    OUT_DIR.mkdir(parents=True, exist_ok=True)
    for config, layout_path, images in jobs:
        total = 0
        for part, image in images.items():
            out = OUT_DIR / f"{config['scene_id']}_{part}.webp"
            image.save(out, lossless=True, quality=100, method=6)
            total += out.stat().st_size
        write_layout(layout_path, config)
        print(f"{config['scene_id']:18s} {config['name']} 3 layers, {total / 1e6:.1f} MB, {len(config['overlays'])} foreground pieces")


if __name__ == "__main__":
    main()
