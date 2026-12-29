"""Make 2x sheets of the wild monsters (HD-MON-01, DEC-386).

Every frame of assets/enemies/wild/<id>.png is made again at twice the size, in the same cell:
    1. from its original in the art library, when that original still gives the frame in the game
       pixel for pixel (so a wrong pairing is never used);
    2. otherwise from the frame itself with the AI upscaler of tools/upscale_map.py. The keyed originals
       of the seven MOTION_DIR monsters and of the bear's 10-frame walk are no longer in the library.
       Do not run it on those seven: tools/refine_hd_monsters.py gives them better frames.
The sheets go to <out>/<id>.png; tools/pack_hd_monsters.gd turns them into assets/enemies/wild_hd/.

Usage:
    python tools/import_hd_monsters.py <out folder outside the project> <models folder> [--src <怪物 folder>] [--only <id> ...]
    godot --headless --path . --script res://tools/pack_hd_monsters.gd -- --src=<out folder>
"""

from __future__ import annotations

import argparse
import json
import sys
from pathlib import Path

import numpy as np
from PIL import Image

sys.path.insert(0, str(Path(__file__).resolve().parent))
import import_wild_monsters as normal  # noqa: E402
from art_paths import art_dir  # noqa: E402
from upscale_map import load_model, upscale4  # noqa: E402

# Moved in the library since tools/import_wild_monsters.py was written.
MOVED = {"boss_skeleton_mage": "星輝群峰_不死的骷髏魔法師"}


def originals(src: Path, mid: str) -> dict[str, list[tuple[normal.Frame, normal.Frame]]]:
    """(1x frame, 2x frame) of every animation whose original is still in the library."""
    kind, rel, height, mirror = normal.MONSTERS[mid]
    if kind == "motion":
        return {}
    folder = src / MOVED.get(mid, rel)
    anims = normal.load_keyed(folder, mid) if kind == "keyed" else normal.LOADERS[kind](folder)
    idle, _, feet_y = anims["idle"][0]
    scale = height / normal.SPRITE_SCALE / (feet_y - normal.top(idle))
    scales = {name: normal.action_scale(mid, name, scale) for name in anims}
    return {name: [(normal.shrink(f, scales[name], mirror), normal.shrink(f, scales[name] * 2, mirror)) for f in fs] for name, fs in anims.items()}


def in_cell(frame: normal.Frame, w: int, h: int, feet: tuple[int, int]) -> np.ndarray:
    a, fx, fy = frame
    cell = np.zeros((h, w, 4), np.uint8)
    dx, dy = feet[0] - fx, feet[1] - fy
    x0, y0, x1, y1 = max(0, dx), max(0, dy), min(w, dx + a.shape[1]), min(h, dy + a.shape[0])
    cell[y0:y1, x0:x1] = a[y0 - dy : y1 - dy, x0 - dx : x1 - dx]
    return cell


def redraw(net, sheet: np.ndarray) -> np.ndarray:
    """2x by AI. The colours are first spread outwards so that no dark rim appears at the outline."""
    from scipy import ndimage

    ys, xs = np.nonzero(sheet[..., 3])
    if not len(ys):
        return np.zeros((sheet.shape[0] * 2, sheet.shape[1] * 2, 4), np.uint8)
    y0, y1, x0, x1 = max(0, ys.min() - 4), ys.max() + 5, max(0, xs.min() - 4), xs.max() + 5
    whole, sheet = sheet, sheet[y0:y1, x0:x1]  # only the drawn part: much faster
    alpha = sheet[..., 3]
    near = ndimage.distance_transform_edt(alpha == 0, return_distances=False, return_indices=True)
    size = (sheet.shape[1] * 2, sheet.shape[0] * 2)
    half = lambda a: np.asarray(Image.fromarray(upscale4(net, a)).resize(size, Image.Resampling.LANCZOS))  # noqa: E731
    out = np.dstack([half(sheet[..., :3][near[0], near[1]]), half(np.dstack([alpha] * 3))[..., 0]])
    a = out[..., 3]
    a[a < normal.ALPHA_MIN] = 0
    a[a > 235] = 255
    out[a == 0] = 0
    full = np.zeros((whole.shape[0] * 2, whole.shape[1] * 2, 4), np.uint8)
    full[y0 * 2 : y0 * 2 + size[1], x0 * 2 : x0 * 2 + size[0]] = out
    return full


def main() -> None:
    ap = argparse.ArgumentParser()
    ap.add_argument("out", type=Path)
    ap.add_argument("models", type=Path)
    ap.add_argument("--src", type=Path, default=None)
    ap.add_argument("--only", nargs="*", default=None)
    args = ap.parse_args()
    src = args.src or art_dir("怪物")
    args.out.mkdir(parents=True, exist_ok=True)
    clips = json.loads(normal.OUT_JSON.read_text(encoding="utf-8"))["clips"]
    net = None
    for mid, clip in clips.items():
        if args.only and mid not in args.only:
            continue
        sheet = np.array(Image.open(normal.OUT_DIR / f"{mid}.png").convert("RGBA"))
        (w, h), feet = clip["cell"], clip["feet"]
        big = np.zeros((sheet.shape[0] * 2, sheet.shape[1] * 2, 4), np.uint8)
        pairs, todo, kept = originals(src, mid), [], 0
        for name, anim in clip["anims"].items():
            for i in range(anim["frames"]):
                y, x = anim["row"] * h, i * w
                cell = sheet[y : y + h, x : x + w]
                pair = pairs.get(name, [])[i : i + 1]
                if pair and np.array_equal(in_cell(pair[0][0], w, h, feet), cell):
                    big[y * 2 : (y + h) * 2, x * 2 : (x + w) * 2] = in_cell(pair[0][1], w * 2, h * 2, (feet[0] * 2, feet[1] * 2))
                    kept += 1
                else:
                    todo.append((y, x, cell))
        if todo:
            net = net or load_model(args.models)
            for y, x, cell in todo:
                big[y * 2 : (y + h) * 2, x * 2 : (x + w) * 2] = redraw(net, cell)
        Image.fromarray(big).save(args.out / f"{mid}.png")
        print(f"{mid}: {kept} from originals, {len(todo)} by AI", flush=True)


if __name__ == "__main__":
    main()
