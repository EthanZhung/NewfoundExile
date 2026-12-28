"""Add one action (attack, hit, die ...) to a monster that is already in the game (WILD-ANIM-08, DEC-401).

The new frames come from agent-sprite-forge (painted_motion.py join): <set>/clips.json and <set>/clean/*.png, drawn
at the pixel size of the normal sheet and facing right. The frames already in the game are kept pixel for pixel;
only the cell grows when the new pose is wider:
    assets/enemies/wild/<id>.png     one row more (or the row of that action replaced)
    data/config/enemy_clips.json     cell, feet and rows of this monster, and the frame times of the action
    <hd out>/<id>.png                the 2x sheet: old frames copied, new frames enlarged with the AI upscaler
Then pack the 2x sheet with tools/pack_hd_monsters.gd.

List the action under KEPT_ACTIONS and FRAME_MS in tools/import_wild_monsters.py, or the next full import drops it.

Usage:
    python tools/add_monster_action.py <id> <action> <set folder> --ms 190 190 180 120 \
        --hd <folder with the present 2x <id>.png> --models <models folder> --hd-out <folder outside the project>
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
from import_hd_monsters import redraw  # noqa: E402
from upscale_map import load_model  # noqa: E402


def new_frames(folder: Path) -> list[normal.Frame]:
    meta = json.loads((folder / "clips.json").read_text(encoding="utf-8"))
    if len(meta["clips"]) != 1:
        raise SystemExit("the set must hold exactly one action")
    order = next(iter(meta["clips"].values()))["frames"]
    fx, fy = meta["anchor_px"]
    return [(normal.load(folder / meta["frames"][i]["file"]), fx, fy) for i in order]


def main() -> None:
    ap = argparse.ArgumentParser()
    ap.add_argument("monster")
    ap.add_argument("action")
    ap.add_argument("set", type=Path)
    ap.add_argument("--ms", type=int, nargs="+", required=True)
    ap.add_argument("--hd", type=Path, required=True)
    ap.add_argument("--models", type=Path, required=True)
    ap.add_argument("--hd-out", type=Path, required=True)
    args = ap.parse_args()

    config = json.loads(normal.OUT_JSON.read_text(encoding="utf-8"))
    old = config["clips"][args.monster]
    path = normal.OUT_DIR / f"{args.monster}.png"
    (w, h), (fx, fy) = old["cell"], old["feet"]
    big_old = np.array(Image.open(args.hd / f"{args.monster}.png").convert("RGBA"))
    if big_old.shape[:2] != (old["rows"] * h * 2, old["cols"] * w * 2):
        raise SystemExit("the 2x sheet does not belong to the present sheet")
    anims = {name: normal.existing(args.monster, old, name) for name in old["anims"] if name != args.action}
    anims[args.action] = new_frames(args.set)
    if len(args.ms) != len(anims[args.action]):
        raise SystemExit("--ms needs one time for each frame")
    sheet_img, meta = normal.pack(anims)
    sheet = np.array(sheet_img)
    (nw, nh), (nx, ny) = meta["cell"], meta["feet"]

    net = load_model(args.models)
    big = np.zeros((sheet.shape[0] * 2, sheet.shape[1] * 2, 4), np.uint8)
    for name, clip in meta["anims"].items():
        for i in range(clip["frames"]):
            y, x = clip["row"] * nh, i * nw
            if name == args.action:
                cell = redraw(net, sheet[y : y + nh, x : x + nw])
            else:
                oy, ox = old["anims"][name]["row"] * h * 2, i * w * 2
                cell = _moved(big_old[oy : oy + h * 2, ox : ox + w * 2], (nx - fx) * 2, (ny - fy) * 2, nw * 2, nh * 2)
            big[y * 2 : (y + nh) * 2, x * 2 : (x + nw) * 2] = cell
        clip.update({k: v for k, v in old["anims"].get(name, {}).items() if k not in ("row", "frames")})
    meta["anims"][args.action]["ms"] = args.ms

    sheet_img.save(path, optimize=True)
    args.hd_out.mkdir(parents=True, exist_ok=True)
    Image.fromarray(big).save(args.hd_out / f"{args.monster}.png")
    config["clips"][args.monster] = {"height": old["height"], **meta}
    normal.OUT_JSON.write_text(json.dumps(config, ensure_ascii=False, indent=1) + "\n", encoding="utf-8", newline="\n")
    print(f"{args.monster}: cell {old['cell']} -> {meta['cell']}, feet {old['feet']} -> {meta['feet']}, {args.action} added")


def _moved(a: np.ndarray, dx: int, dy: int, w: int, h: int) -> np.ndarray:
    ys, xs = np.nonzero(a[..., 3])
    if ys.min() + dy < 0 or xs.min() + dx < 0 or ys.max() + dy >= h or xs.max() + dx >= w:
        raise SystemExit("a 2x frame does not fit into the new cell")
    out = np.zeros((h, w, 4), np.uint8)
    out[ys + dy, xs + dx] = a[ys, xs]
    return out


if __name__ == "__main__":
    main()
