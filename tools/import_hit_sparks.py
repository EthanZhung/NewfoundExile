"""Pack the hit sparks (normal / crit) into sprite sheets.

Source (art library, read only), 384x384 RGBA frames whose native pixel is 2x2, centred on the canvas:
    <src>/普通命中/一次播放/NN.png
    <src>/暴擊命中/一次播放/NN.png
Output:
    assets/vfx/hit/{normal,crit}.png
    data/config/hit_spark_clips.json     GENERATED: grid, crop origin, canvas size and frame time

Size on the monster is tuned in data/config/combat_config.json (hit_feedback.spark_*).

Usage:
    python tools/import_hit_sparks.py [<src>]
"""

from __future__ import annotations

import json
import sys

from art_paths import art_dir
from import_skill_vfx import REPO_ROOT, load_native, pack

OUT_DIR = REPO_ROOT / "assets" / "vfx" / "hit"
OUT_JSON = REPO_ROOT / "data" / "config" / "hit_spark_clips.json"
FRAME_MS = 30


def main() -> None:
    src = art_dir(sys.argv[1] if len(sys.argv) > 1 else "素材盤點/命中火花小樣_2026-12-13")
    OUT_DIR.mkdir(parents=True, exist_ok=True)
    clips = {}
    for name, folder in (("normal", "普通命中"), ("crit", "暴擊命中")):
        frames = [load_native(p) for p in sorted((src / folder / "一次播放").glob("[0-9]*.png"))]
        if not frames:
            raise SystemExit(f"no frames in {src / folder}")
        clips[name] = pack(name, frames, OUT_DIR) | {
            "frame_ms": FRAME_MS, "canvas": frames[0].shape[1], "sheet": f"res://assets/vfx/hit/{name}.png",
        }
    OUT_JSON.write_text(
        json.dumps({"schema_version": 1, "generated_by": "tools/import_hit_sparks.py", "clips": clips}, indent=1) + "\n",
        encoding="utf-8", newline="\n",
    )
    print(json.dumps(clips))


if __name__ == "__main__":
    main()
