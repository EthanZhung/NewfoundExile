"""Pack the skill effects delivered as two layers, behind and in front of the character (DEC-335).

Source (art library, read only), 384x384 RGBA frames drawn 1:1 over the 110x99 character:
    <spin>/特效_{後方,前方}/起手/NN_{1,2}.png   first two frames of a spin, per direction
    <spin>/特效_{後方,前方}/循環/NN.png         one frame per direction (01 = south, then counter-clockwise)
    <spin>/特效_{後方,前方}/收尾/NN_{1,2}.png   the flame dying down at that direction
Output:
    assets/vfx/skills/<skill_id>_<clip>.png
    data/config/skill_vfx_layered_clips.json    GENERATED, merged with skill_vfx_clips.json by SkillVfx

Spin clips (spin_back / spin_front) hold 40 frames: 0-15 start (direction * 2 + step), 16-23 loop,
24-39 tail (direction * 2 + step).

Usage:
    python tools/import_layered_vfx.py
"""

from __future__ import annotations

import json
from pathlib import Path

import numpy as np
from PIL import Image

from art_paths import art_dir
from import_skill_vfx import OUT_DIR, REPO_ROOT, pack

OUT_JSON = REPO_ROOT / "data" / "config" / "skill_vfx_layered_clips.json"
SPIN_SRC = "素材盤點/劍士旋風斬火焰_循環版_2026-12-13/Q"
LAYERS = (("back", "特效_後方"), ("front", "特效_前方"))
SPIN_FRAME_MS = 40


def load(path: Path) -> np.ndarray:
    a = np.array(Image.open(path).convert("RGBA"))
    if a.shape != (384, 384, 4):
        raise SystemExit(f"{path}: expected 384x384, got {a.shape}")
    return a


def main() -> None:
    clips: dict[str, dict] = {"SK-WAR-01": {}}
    spin = art_dir(SPIN_SRC)
    for layer, folder in LAYERS:
        src = spin / folder
        pairs = [f"{d:02d}_{k}.png" for d in range(1, 9) for k in (1, 2)]
        files = [src / "起手" / n for n in pairs] + [src / "循環" / f"{d:02d}.png" for d in range(1, 9)] + [src / "收尾" / n for n in pairs]
        clips["SK-WAR-01"][f"spin_{layer}"] = pack(f"sk_war_01_spin_{layer}", [load(p) for p in files]) | {"frame_ms": SPIN_FRAME_MS}
    OUT_JSON.write_text(
        json.dumps({"schema_version": 1, "generated_by": "tools/import_layered_vfx.py", "clips": clips}, indent=1) + "\n",
        encoding="utf-8", newline="\n",
    )
    print(json.dumps(clips))


if __name__ == "__main__":
    main()
