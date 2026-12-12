"""Import delivered wild maps (PR-19, A-045) by scene id.

Each delivery folder 地圖/野外地圖/<區域>/<地圖名稱>/ has 格網配置.json, <名稱>_場景.png and
<名稱>_前景遮擋.png (format: docs/ART_PROMPTS_WILD_MAPS.md). Output:
    場景      -> assets/maps/wild/<scene_id>_ground.webp   (lossless)
    前景遮擋  -> assets/maps/wild/<scene_id>_tall.webp     (lossless)
    格網配置  -> assets/maps/layouts/<scene_id>.json
The grid is checked first; nothing is written when a check fails. A map also needs a row in
WILD_MAPS (scripts/world_registry.gd) and an encounter in data/config/enemies_config.json.

Usage: python tools/import_wild_maps.py wild_red_rock_1 [more scene ids]
"""

from __future__ import annotations

import json
import sys
from pathlib import Path

import numpy as np
from PIL import Image

sys.path.insert(0, str(Path(__file__).resolve().parent))
from art_paths import art_dir  # noqa: E402

REPO_ROOT = Path(__file__).resolve().parent.parent
OUT_DIR = REPO_ROOT / "assets/maps/wild"
LAYOUT_DIR = REPO_ROOT / "assets/maps/layouts"
MIN_SPAWN_DISTANCE = 8
AROUND = [(x, y) for y in (-1, 0, 1) for x in (-1, 0, 1) if x or y]


def check_grid(config: dict) -> list[str]:
    errors = []
    tile = config["tile_pixels"]
    (ox, oy), (w, h) = config["ground"]["origin"], config["ground"]["size"]
    walk = {tuple(c) for c in config["walkable"]}
    for x, y in walk:
        left, top = ox - tile // 2 + x * tile, oy - tile // 2 + y * tile
        if left < 0 or top < 0 or left + tile > w or top + tile > h:
            errors.append(f"walkable cell {x},{y} is outside the picture")
    edge = {(x + dx, y + dy) for x, y in walk for dx, dy in AROUND} - walk
    if edge != {tuple(c) for c in config["outer_barriers"]}:
        errors.append("outer_barriers is not exactly the ring around the walkable cells")
    marks = {k: tuple(v) for k, v in config["landmarks_and_interactions"].items()}
    for key in ("spawn", "return"):
        if key not in marks:
            errors.append(f"landmark {key} is missing")
    errors += [f"landmark {k} is not walkable" for k, c in marks.items() if c not in walk]
    if errors:
        return errors
    seen, todo = {marks["spawn"]}, [marks["spawn"]]
    while todo:
        x, y = todo.pop()
        for c in ((x + 1, y), (x - 1, y), (x, y + 1), (x, y - 1)):
            if c in walk and c not in seen:
                seen.add(c)
                todo.append(c)
    if seen != walk:
        errors.append(f"{len(walk - seen)} walkable cells cannot be reached from the spawn")
    for zone in config["monster_spawns"]:
        (cx, cy), r = zone["center"], zone["radius_tiles"]
        cells = {(x, y) for x in range(cx - r, cx + r + 1) for y in range(cy - r, cy + r + 1)
                 if (x - cx) ** 2 + (y - cy) ** 2 <= r * r}
        if not cells <= walk:
            errors.append(f"monster zone {cx},{cy} covers blocked cells")
        if np.hypot(cx - marks["spawn"][0], cy - marks["spawn"][1]) < MIN_SPAWN_DISTANCE:
            errors.append(f"monster zone {cx},{cy} is too close to the spawn")
    return errors


def load(folder: Path, config: dict) -> tuple[Image.Image, Image.Image]:
    size = tuple(config["ground"]["size"])
    ground = Image.open(folder / f"{config['name']}_場景.png").convert("RGB")
    tall = np.array(Image.open(folder / f"{config['name']}_前景遮擋.png").convert("RGBA"))
    if ground.size != size or tall.shape[1::-1] != size:
        raise SystemExit(f"{config['name']}: picture size differs from {size}")
    solid = tall[..., 3] == 255
    if (tall[..., :3][solid] != np.array(ground)[solid]).any():
        raise SystemExit(f"{config['name']}: the foreground does not match the ground picture")
    tall[tall[..., 3] == 0] = 0
    return ground, Image.fromarray(tall, "RGBA")


def main() -> None:
    wanted = sys.argv[1:]
    if not wanted:
        raise SystemExit(__doc__)
    found = {}
    for path in sorted(art_dir("地圖/野外地圖").glob("*/*/格網配置.json")):
        config = json.loads(path.read_text(encoding="utf-8"))
        found[config["scene_id"]] = (path, config)
    jobs = []
    for scene_id in wanted:
        if scene_id not in found:
            raise SystemExit(f"{scene_id} is not delivered; available: {', '.join(found) or 'none'}")
        path, config = found[scene_id]
        errors = check_grid(config)
        if errors:
            raise SystemExit(f"{scene_id}: " + "; ".join(errors))
        jobs.append((scene_id, path, config, load(path.parent, config)))
    OUT_DIR.mkdir(parents=True, exist_ok=True)
    for scene_id, path, config, (ground, tall) in jobs:
        ground.save(OUT_DIR / f"{scene_id}_ground.webp", lossless=True, quality=100, method=6)
        tall.save(OUT_DIR / f"{scene_id}_tall.webp", lossless=True, quality=100, method=6)
        text = path.read_text(encoding="utf-8").rstrip() + "\n"
        (LAYOUT_DIR / f"{scene_id}.json").write_text(text, encoding="utf-8", newline="\n")
        print(f"{scene_id} {config['name']}: {len(config['walkable'])} walkable cells, "
              f"{len(config['monster_spawns'])} monster zones, {len(config['overlays'])} foreground pieces")


if __name__ == "__main__":
    main()
