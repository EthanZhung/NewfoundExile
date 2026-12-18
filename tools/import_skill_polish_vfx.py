"""Pack the polished skill effects of 2026-12-16 into sprite sheets: ninja (DEC-346), lancer (DEC-347).

Source (art library, read only), 技能/戰鬥特效/<職業>/<SK-XXX-0N_名稱>/美化版_2026-12-16/:
    後景[_v2]/<DIR>/NN.png        384x384, one drawing per direction, canvas centre = body centre
                                 (SK-NIN-03: the shuriken in flight, centre = the shuriken;
                                 SK-LAN-03: the wind column, centred like a body standing in it)
    殘影/<男|女>/<DIR>/NN.png     384x384 afterimages, one per body frame
    命中/NN.png                   144x144 hit flash, centre = the target, no direction
The delivery shows the 640x576 body at 160x144 in the 384 canvas. The game draws that body at
110x99, so every frame is scaled by 110/160 here (384 -> 264, 144 -> 99) and drawn at the body
sprite's own scale in the game.
Output:
    assets/vfx/skills/<sk_xxx_0n>_<clip>.png     clips back_<d>, flight_<d>, ghost_<gender>_<d>, hit
    data/config/skill_vfx_<job>_clips.json       GENERATED, merged with skill_vfx_clips.json by SkillVfx

Usage:
    python tools/import_skill_polish_vfx.py ninja
    python tools/import_skill_polish_vfx.py lancer
"""

from __future__ import annotations

import argparse
import json
import math
import sys
from pathlib import Path

from PIL import Image

sys.path.insert(0, str(Path(__file__).resolve().parent))
from art_paths import art_dir  # noqa: E402
from import_v2_jobs import GENDERS, resize_clean  # noqa: E402

REPO_ROOT = Path(__file__).resolve().parent.parent
OUT_DIR = REPO_ROOT / "assets" / "vfx" / "skills"
VERSION = "美化版_2026-12-16"
SCALE = 110 / 160
FRAME_MS = 20
DIRS = (("e", "E_東"), ("w", "W_西"), ("n", "N_北"), ("s", "S_南"))


def _even(ms: int, count: int) -> list[int]:
    return [i * ms for i in range(count + 1)]


# job -> (source folder, {skill id: (folder, background folder, background clip,
#   background frame starts in ms or None for 20 ms frames, afterimage frame starts in ms or None)})
JOBS = {
    "ninja": ("技能/戰鬥特效/忍者", {
        "SK-NIN-01": ("SK-NIN-01_雙重打擊", "後景_v2", "back", None, None),
        "SK-NIN-02": ("SK-NIN-02_分身斬", "後景", "back", None, [0, 35, 75, 100, 145, 190, 240]),
        "SK-NIN-03": ("SK-NIN-03_連鎖手里劍", "後景", "flight", None, None),
        "SK-NIN-04": ("SK-NIN-04_閃現打擊", "後景", "back", None, [0, 40, 80, 120, 170, 205, 240]),
    }),
    # 交付規格_2026-12-16.md: body 40/40/40/60/60/60, 100/150/750/80/60/60, 50/50/180/40/40/40, 20/20/20/40/40/40 ms.
    "lancer": ("技能/戰鬥特效/槍騎兵", {
        "SK-LAN-01": ("SK-LAN-01_突刺", "後景", "back", None, [0, 40, 80, 120, 180, 240, 300]),
        "SK-LAN-02": ("SK-LAN-02_霸王槍", "後景", "back", _even(50, 20) + [1000 + 20 * i for i in range(1, 11)], [0, 100, 250, 1000, 1080, 1140, 1200]),
        "SK-LAN-03": ("SK-LAN-03_龍捲風", "後景", "back", _even(50, 10), [0, 50, 100, 280, 320, 360, 400]),
        "SK-LAN-04": ("SK-LAN-04_槍連擊", "後景", "back", None, [0, 20, 40, 60, 100, 140, 180]),
    }),
}


def load_scaled(folder: Path, size: int) -> list[Image.Image]:
    paths = sorted(folder.glob("[0-9][0-9].png"))
    if not paths:
        raise SystemExit(f"{folder}: no NN.png frames")
    frames = []
    for p in paths:
        im = Image.open(p).convert("RGBA")
        if im.size != (size, size):
            raise SystemExit(f"{p}: expected {size}x{size}, got {im.size}")
        out = round(size * SCALE)
        frames.append(resize_clean(im, out, out))
    return frames


def pack(name: str, frames: list[Image.Image], canvas: int) -> dict:
    """Crops every frame to their common box (1 px gutter) and lays them out in a grid."""
    box = None
    for f in frames:
        b = f.getbbox()
        if b is not None:
            box = b if box is None else (min(box[0], b[0]), min(box[1], b[1]), max(box[2], b[2]), max(box[3], b[3]))
    if box is None:
        raise SystemExit(f"{name}: every frame is empty")
    x0, y0, x1, y1 = box
    w, h = x1 - x0 + 2, y1 - y0 + 2
    cols = min(len(frames), max(1, math.ceil(math.sqrt(len(frames) * h / w))))
    rows = math.ceil(len(frames) / cols)
    sheet = Image.new("RGBA", (cols * w, rows * h), (0, 0, 0, 0))
    for i, f in enumerate(frames):
        r, c = divmod(i, cols)
        sheet.paste(f.crop(box), (c * w + 1, r * h + 1))
    sheet.save(OUT_DIR / f"{name}.png", optimize=True)
    return {"frames": len(frames), "cols": cols, "cell": [w, h], "origin": [x0 - 1, y0 - 1], "center": [canvas / 2, canvas / 2]}


def timed(frames: list[Image.Image], starts: list[int] | None, what: str) -> dict:
    if starts is None:
        return {"frame_ms": FRAME_MS}
    if len(frames) + 1 != len(starts):
        raise SystemExit(f"{what}: {len(frames)} frames, timing has {len(starts) - 1}")
    return {"frame_ms": FRAME_MS, "starts_ms": starts}


def main() -> None:
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument("job", choices=sorted(JOBS))
    job = ap.parse_args().job
    src_root, skills = JOBS[job]
    OUT_DIR.mkdir(parents=True, exist_ok=True)
    root = art_dir(src_root)
    clips: dict[str, dict] = {}
    for sid, (folder, back_dir, back_clip, back_starts, ghost_starts) in skills.items():
        src = root / folder / VERSION
        stem = sid.lower().replace("-", "_")
        out: dict[str, dict] = {}
        canvas = round(384 * SCALE)
        for dir_id, dir_cn in DIRS:
            frames = load_scaled(src / back_dir / dir_cn, 384)
            out[f"{back_clip}_{dir_id}"] = pack(f"{stem}_{back_clip}_{dir_id}", frames, canvas) | timed(frames, back_starts, f"{sid} {back_dir} {dir_cn}")
            if ghost_starts is None:
                continue
            for gender_id, gender_cn in GENDERS:
                frames = load_scaled(src / "殘影" / gender_cn / dir_cn, 384)
                name = f"ghost_{gender_id}_{dir_id}"
                out[name] = pack(f"{stem}_{name}", frames, canvas) | timed(frames, ghost_starts, f"{sid} 殘影 {gender_cn} {dir_cn}")
        out["hit"] = pack(f"{stem}_hit", load_scaled(src / "命中", 144), round(144 * SCALE)) | {"frame_ms": FRAME_MS}
        clips[sid] = out
    out_json = REPO_ROOT / "data" / "config" / f"skill_vfx_{job}_clips.json"
    out_json.write_text(
        json.dumps({"schema_version": 1, "generated_by": f"tools/import_skill_polish_vfx.py {job}", "source": f"{src_root}/<{next(iter(skills))[:7]}0N>/{VERSION}", "clips": clips}, indent=1, ensure_ascii=False) + "\n",
        encoding="utf-8", newline="\n",
    )
    print(f"packed {sum(len(c) for c in clips.values())} clips")


if __name__ == "__main__":
    main()
