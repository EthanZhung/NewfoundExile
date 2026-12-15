"""Pack the 26 job-skill VFX sequences into sprite sheets (SK-VFX-01).

Source layout (Codex art library, 384x384 RGBA frames whose native pixel is 2x2):
    <src_root>/<job>/<SKILL-ID>_<name>/技能規格.json
    <src_root>/<job>/<SKILL-ID>_<name>/一次播放/NN.png      -> clip "once"
    <src_root>/<job>/<SKILL-ID>_<name>/持續循環/NN.png      -> clip "loop"
Output:
    assets/vfx/skills/<skill_id>_<clip>.png   grid sheet, native resolution, cropped to the art
    data/config/skill_vfx_clips.json          GENERATED: grid, frame time and crop origin per clip

Frames are halved without loss (every 2x2 block is one colour; the script aborts otherwise).
Projectile skills get an extra "missile" clip: a few frames re-centred on the bright core, so the
game can move the projectile itself. Placement (anchor, scale, layer) is NOT here: it is tuned by
hand in data/config/skill_vfx.json.

Usage:
    python tools/import_skill_vfx.py [<src_root>]      default: 技能/戰鬥特效 in the art library (tools/art_paths.py)
    python tools/import_skill_vfx.py --clip <SKILL-ID> <clip> <src_folder> [--starts-ms 0,90,...] [--frame-ms 70]
                                                       pack native 1:1 RGBA frames into one clip and update skill_vfx_clips.json
"""

from __future__ import annotations

import argparse
import json
import math
import sys
from pathlib import Path

import numpy as np
from PIL import Image

from art_paths import art_dir

REPO_ROOT = Path(__file__).resolve().parent.parent
OUT_DIR = REPO_ROOT / "assets" / "vfx" / "skills"
OUT_JSON = REPO_ROOT / "data" / "config" / "skill_vfx_clips.json"

# skill id -> (first frame, last frame, half width, half height) in native pixels, 0-based frames.
MISSILES = {
    "SK-DRU-01": (4, 6, 30, 16),
    "SK-MAG-01": (4, 6, 30, 16),
    "SK-NIN-03": (3, 5, 26, 14),
    "SK-MEC-01": (4, 5, 46, 10),
    "SK-MEC-02": (1, 3, 12, 14),
}


def load_native(path: Path) -> np.ndarray:
    a = np.array(Image.open(path).convert("RGBA"))
    half = a[::2, ::2]
    if not np.array_equal(np.repeat(np.repeat(half, 2, 0), 2, 1), a):
        raise SystemExit(f"{path}: not a clean 2x upscale, refusing to lose detail")
    return half


def core(frame: np.ndarray, top_only: bool) -> tuple[int, int]:
    """Centre of the brightest blob: the projectile head."""
    f = frame.astype(float)
    if top_only:  # the grenade falls above its own landing ring
        f = f.copy()
        f[88:] = 0
    lum = (f[..., 0] + f[..., 1] + f[..., 2]) / 3.0 * (f[..., 3] / 255.0)
    ys, xs = np.nonzero(lum >= lum.max() * 0.9)
    return int(round(float(np.median(xs)))), int(round(float(np.median(ys))))


def pack(name: str, frames: list[np.ndarray], out_dir: Path = OUT_DIR) -> dict:
    alpha = np.max([f[..., 3] for f in frames], axis=0)
    ys, xs = np.nonzero(alpha)
    x0, x1, y0, y1 = int(xs.min()), int(xs.max()) + 1, int(ys.min()), int(ys.max()) + 1
    w, h = x1 - x0 + 2, y1 - y0 + 2  # 1 px transparent gutter on each side
    cols = math.ceil(math.sqrt(len(frames) * h / w)) or 1
    cols = min(len(frames), max(1, cols))
    rows = math.ceil(len(frames) / cols)
    sheet = np.zeros((rows * h, cols * w, 4), dtype=np.uint8)
    for i, f in enumerate(frames):
        r, c = divmod(i, cols)
        sheet[r * h + 1 : r * h + h - 1, c * w + 1 : c * w + w - 1] = f[y0:y1, x0:x1]
    Image.fromarray(sheet, "RGBA").save(out_dir / f"{name}.png", optimize=True)
    return {"frames": len(frames), "cols": cols, "cell": [w, h], "origin": [x0 - 1, y0 - 1]}


def import_native_clip(skill_id: str, clip_name: str, src_folder: Path, starts_ms: list[int] | None, frame_ms: int | None) -> None:
    paths = sorted(src_folder.glob("[0-9]*.png"))
    if not paths:
        raise SystemExit(f"{src_folder}: no numbered PNG frames found")
    frames = [np.array(Image.open(p).convert("RGBA")) for p in paths]
    sizes = {f.shape[:2] for f in frames}
    if len(sizes) != 1:
        raise SystemExit(f"{src_folder}: mixed frame sizes {sizes}")
    if starts_ms is not None:
        if len(starts_ms) != len(frames) + 1 or starts_ms[0] != 0 or any(b <= a for a, b in zip(starts_ms, starts_ms[1:])):
            raise SystemExit(f"Bad --starts-ms {starts_ms}: need {len(frames) + 1} strictly increasing ms starting at 0")
        avg_ms = round(starts_ms[-1] / len(frames)) if frame_ms is None else frame_ms
    else:
        avg_ms = 60 if frame_ms is None else frame_ms
    OUT_DIR.mkdir(parents=True, exist_ok=True)
    stem = skill_id.lower().replace("-", "_")
    entry = pack(f"{stem}_{clip_name}", frames) | {"frame_ms": int(avg_ms)}
    if starts_ms is not None:
        entry["starts_ms"] = starts_ms
    data = json.loads(OUT_JSON.read_text(encoding="utf-8")) if OUT_JSON.is_file() else {"schema_version": 1, "generated_by": "tools/import_skill_vfx.py", "clips": {}}
    data.setdefault("clips", {}).setdefault(skill_id, {})[clip_name] = entry
    OUT_JSON.write_text(json.dumps(data, indent=1) + "\n", encoding="utf-8", newline="\n")
    print(f"packed {skill_id}.{clip_name}: {len(frames)} frames, cell={entry['cell']}, origin={entry['origin']}")


def main() -> None:
    if len(sys.argv) >= 2 and sys.argv[1] == "--clip":
        ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
        ap.add_argument("--clip", nargs=3, metavar=("SKILL_ID", "CLIP", "SRC_FOLDER"), required=True)
        ap.add_argument("--starts-ms", default="", help="comma-separated frame boundary times in ms (N+1 values)")
        ap.add_argument("--frame-ms", type=int, default=None, help="fallback frame duration in ms")
        args = ap.parse_args()
        starts = [int(v.strip()) for v in args.starts_ms.split(",") if v.strip() != ""] if args.starts_ms else None
        import_native_clip(args.clip[0], args.clip[1], art_dir(args.clip[2]), starts, args.frame_ms)
        return
    if len(sys.argv) > 2:
        raise SystemExit(__doc__)
    src = art_dir(sys.argv[1] if len(sys.argv) > 1 else "技能/戰鬥特效")
    OUT_DIR.mkdir(parents=True, exist_ok=True)
    clips: dict[str, dict] = {}
    for spec_path in sorted(src.glob("*/SK-*/技能規格.json"), key=lambda p: p.parent.name):
        spec = json.loads(spec_path.read_text(encoding="utf-8"))
        sid = spec["ID"]
        stem = sid.lower().replace("-", "_")
        entry: dict[str, dict] = {}
        once: list[np.ndarray] = []
        for clip, folder, ms_key, n_key in (
            ("once", "一次播放", "一次播放格長_ms", "一次播放格數"),
            ("loop", "持續循環", "循環格長_ms", "循環格數"),
        ):
            frames = [load_native(p) for p in sorted((spec_path.parent / folder).glob("[0-9]*.png"))]
            if len(frames) != int(spec[n_key]):
                raise SystemExit(f"{sid} {folder}: {len(frames)} frames, spec says {spec[n_key]}")
            if not frames:
                continue
            entry[clip] = pack(f"{stem}_{clip}", frames) | {"frame_ms": int(spec[ms_key])}
            if clip == "once":
                once = frames
        if sid in MISSILES:
            a, b, hw, hh = MISSILES[sid]
            cut = []
            for f in once[a : b + 1]:
                cx, cy = core(f, sid == "SK-MEC-02")
                padded = np.pad(f, ((64, 64), (64, 64), (0, 0)))
                cut.append(padded[cy + 64 - hh : cy + 64 + hh, cx + 64 - hw : cx + 64 + hw])
            entry["missile"] = pack(f"{stem}_missile", cut) | {"frame_ms": 60, "center": [hw, hh]}
        clips[sid] = entry
    if len(clips) != 26:
        raise SystemExit(f"expected 26 skills, found {len(clips)}")
    OUT_JSON.write_text(
        json.dumps({"schema_version": 1, "generated_by": "tools/import_skill_vfx.py", "clips": clips}, indent=1) + "\n",
        encoding="utf-8", newline="\n",
    )
    print(f"packed {sum(len(c) for c in clips.values())} clips for {len(clips)} skills")


if __name__ == "__main__":
    main()
