"""Pack the skill effects delivered as two layers, behind and in front of the character (DEC-335/336).

Source (art library, read only), 384x384 RGBA frames drawn 1:1 over the 110x99 character:
    <spin>/特效_{後方,前方}/起手/NN_{1,2}.png   first two frames of a spin, per direction
    <spin>/特效_{後方,前方}/循環/NN.png         one frame per direction (01 = south, then counter-clockwise)
    <spin>/特效_{後方,前方}/收尾/NN_{1,2}.png   the flame dying down at that direction
    <quake>/特效_{後方,前方}/NN.png             ground slam, frames 01-15, times in 逐格對位.csv
Output:
    assets/vfx/skills/<skill_id>_<clip>.png
    data/config/skill_vfx_layered_clips.json    GENERATED, merged with skill_vfx_clips.json by SkillVfx

`fists` in the same file: where the fist is in the slam art of every gender and direction, so that the
sparks stay on it while it charges and the cracks open where it meets the ground (picture 05).

Spin clips (spin_back / spin_front) hold 40 frames: 0-15 start (direction * 2 + step), 16-23 loop,
24-39 tail (direction * 2 + step).

Usage:
    python tools/import_layered_vfx.py
"""

from __future__ import annotations

import csv
import json
from pathlib import Path

import numpy as np
from PIL import Image

from art_paths import art_dir
from import_skill_vfx import OUT_DIR, REPO_ROOT, pack
from import_v2_jobs import DIRS, GENDERS, OUT_W

OUT_JSON = REPO_ROOT / "data" / "config" / "skill_vfx_layered_clips.json"
SPIN_SRC = "素材盤點/劍士旋風斬火焰_循環版_2026-12-13/Q"
QUAKE_SRC = "素材盤點/劍士旋風斬與震地小樣_2026-12-13_v3/R"
SLAM_BODY_SRC = "素材盤點/劍士旋風斬與震地_全方向_2026-12-13/R/八方向"
MASTER_W = 640
CANVAS_CENTRE = 192
LAYERS = (("back", "特效_後方"), ("front", "特效_前方"))
SPIN_FRAME_MS = 40
SLAM_HIT_MS = 1000


def load(path: Path) -> np.ndarray:
    a = np.array(Image.open(path).convert("RGBA"))
    if a.shape != (384, 384, 4):
        raise SystemExit(f"{path}: expected 384x384, got {a.shape}")
    return a


def fist_points(effect_rows: list[dict]) -> dict:
    """World pixels from the feet, per gender and direction."""
    k = OUT_W / MASTER_W
    out: dict[str, dict] = {}
    for gender_id, gender_cn in GENDERS:
        for dir_id, dir_cn in DIRS:
            with open(art_dir(SLAM_BODY_SRC) / gender_cn / dir_cn / "逐格對位.csv", encoding="utf-8-sig", newline="") as fh:
                body = {int(r["格號"]): r for r in csv.DictReader(fh)}

            def at(row: dict, x: str, y: str) -> tuple[float, float]:
                return (int(row[x]) - int(row["腳底X"])) * k, (int(row[y]) - int(row["腳底Y"])) * k

            charge = []
            for r in effect_rows:
                if int(r["開始毫秒"]) >= SLAM_HIT_MS:
                    break
                # The sparks are drawn around one point of the effect canvas: put that point on the fist.
                fx, fy = at(body[int(r["身體格"])], "拳心X", "拳心Y")
                charge.append([round(fx - int(r["特效圖X"]) + CANVAS_CENTRE, 1), round(fy - int(r["特效圖Y"]) + CANVAS_CENTRE, 1)])
            hit = at(body[5], "接地X", "接地Y")
            out.setdefault(gender_id, {})[dir_id] = {"hit": [round(hit[0], 1), round(hit[1], 1)], "charge": charge}
    return out


def main() -> None:
    clips: dict[str, dict] = {"SK-WAR-01": {}, "SK-WAR-04": {}}
    spin = art_dir(SPIN_SRC)
    quake = art_dir(QUAKE_SRC)
    with open(quake / "逐格對位.csv", encoding="utf-8-sig", newline="") as fh:
        rows = list(csv.DictReader(fh))
    starts = [int(r["開始毫秒"]) for r in rows]
    starts.append(starts[-1] + int(rows[-1]["持續毫秒"]))
    for layer, folder in LAYERS:
        src = spin / folder
        pairs = [f"{d:02d}_{k}.png" for d in range(1, 9) for k in (1, 2)]
        files = [src / "起手" / n for n in pairs] + [src / "循環" / f"{d:02d}.png" for d in range(1, 9)] + [src / "收尾" / n for n in pairs]
        clips["SK-WAR-01"][f"spin_{layer}"] = pack(f"sk_war_01_spin_{layer}", [load(p) for p in files]) | {"frame_ms": SPIN_FRAME_MS}
        frames = [load(quake / folder / f"{i + 1:02d}.png") for i in range(len(rows))]
        clips["SK-WAR-04"][f"slam_{layer}"] = pack(f"sk_war_04_slam_{layer}", frames) | {"frame_ms": 60, "starts_ms": starts}
    OUT_JSON.write_text(
        json.dumps({"schema_version": 1, "generated_by": "tools/import_layered_vfx.py", "clips": clips, "fists": {"SK-WAR-04": fist_points(rows)}}, indent=1) + "\n",
        encoding="utf-8", newline="\n",
    )
    print(f"packed {sum(len(c) for c in clips.values())} clips")


if __name__ == "__main__":
    main()
