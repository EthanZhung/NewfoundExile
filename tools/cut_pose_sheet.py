"""Check a sheet drawn on a pose guide, cut it into frames and make a preview (ART-WP006-01).

The guide (guide.png, mask.png, layout.json of a folder in docs/pose-guides/) says where each pose stands.
The drawing must be the same sheet on a plain green background. All frames get one scale and one ground
line from the guide, so the size cannot change from frame to frame.

Usage:
    python tools/cut_pose_sheet.py <guide folder> <drawn sheet.png> <out folder>
Writes <out>/hd (2x) and <out>/game (1x) frames, check.png (drawing with the guide's outline), preview.gif and
report.txt. Exit code 1 and [FAIL] lines name the frames to draw again. Does not touch the game's assets.
"""

from __future__ import annotations

import argparse
import json
import sys
from pathlib import Path

import numpy as np
from PIL import Image, ImageFilter

PREVIEW_GROUND = (92, 112, 84, 255)


def keyed(sheet: Image.Image) -> Image.Image:
    """The drawing without its green background; green light on the edges is taken out."""
    p = np.asarray(sheet.convert("RGB")).astype(np.float32)
    edge = np.concatenate([p[:4].reshape(-1, 3), p[-4:].reshape(-1, 3), p[:, :4].reshape(-1, 3), p[:, -4:].reshape(-1, 3)])
    ground = np.median(edge, axis=0)
    strength = ground[1] - max(ground[0], ground[2])
    if strength < 100:
        sys.exit(f"[FAIL] sheet: the background must be plain green (#00FF00), found {ground.round().astype(int).tolist()}")
    green = p[..., 1] - np.maximum(p[..., 0], p[..., 2])
    alpha = 1.0 - np.clip((green / strength - 0.08) / 0.84, 0.0, 1.0)
    a = alpha[..., None]
    colour = np.where(a > 0.02, (p - (1.0 - a) * ground) / np.maximum(a, 0.02), 0.0)
    colour[..., 1] = np.minimum(colour[..., 1], np.maximum(colour[..., 0], colour[..., 2]))
    return Image.fromarray(np.dstack([np.clip(colour, 0, 255), alpha * 255]).round().astype(np.uint8), "RGBA")


def grown(mask: np.ndarray, by: int) -> np.ndarray:
    im = Image.fromarray((mask * 255).astype(np.uint8), "L")
    small = im.resize((im.width // 4, im.height // 4), Image.BOX).point(lambda v: 255 if v else 0)
    return np.asarray(small.filter(ImageFilter.MaxFilter(2 * (by // 4) + 1)).resize(im.size, Image.NEAREST)) > 0


def mannequin_marks(cell: np.ndarray) -> float:
    """Share of the drawing still in the guide's flat blue, green, yellow or magenta."""
    r, g, b = (cell[..., i].astype(int) for i in range(3))
    solid = cell[..., 3] > 200
    blue = (b > 200) & (r < 140) & (g > 130) & (g < 190)
    yellow = (r > 235) & (g > 205) & (b < 110)
    magenta = (r > 220) & (b > 220) & (g < 80)
    teal = (g > 190) & (r < 130) & (b > 130) & (b < 175)
    return float(((blue | yellow | magenta | teal) & solid).sum() / max(1, solid.sum()))


def problems(cell: np.ndarray, mask: np.ndarray, want: dict) -> list[str]:
    ink = cell[..., 3] > 128
    if not ink.any():
        return ["empty cell"]
    bad = []
    border = np.concatenate([ink[:2].ravel(), ink[-2:].ravel(), ink[:, :2].ravel(), ink[:, -2:].ravel()])
    if border.any():
        bad.append("the drawing touches the edge of its cell")
    cover = (ink & (mask == 1)).sum() / max(1, (mask == 1).sum())
    if cover < want["body_cover"]:
        bad.append(f"pose differs from the guide (covers {cover:.0%} of the body, needs {want['body_cover']:.0%})")
    sword = (ink & (mask == 2)).sum() / max(1, (mask == 2).sum())
    if sword < want["sword_cover"]:
        bad.append(f"the sword is not where the guide has it ({sword:.0%}, needs {want['sword_cover']:.0%})")
    spread = (ink & ~grown(mask > 0, want["margin"])).sum() / ink.sum()
    if spread > want["spread"]:
        bad.append(f"too much is drawn far from the pose ({spread:.0%}, at most {want['spread']:.0%})")
    low = int(np.nonzero(ink.any(1))[0][-1] - np.nonzero((mask > 0).any(1))[0][-1])
    if low > want["low"]:
        bad.append(f"the drawing ends {low} px below the guide")
    marks = mannequin_marks(cell)
    if marks > want["marks"]:
        bad.append(f"mannequin colours are left ({marks:.1%})")
    return bad


def placed(cell: Image.Image, lay: dict, times: int) -> tuple[Image.Image, bool]:
    """The cell at the game's size on the game's canvas. Also tells whether all of it fits."""
    game = lay["game"]
    k = game["standing_height"] * times / lay["standing_height"]
    size = round(lay["cell"] * k)
    pre = np.asarray(cell).astype(np.float32)
    pre[..., :3] *= pre[..., 3:] / 255.0
    small = np.asarray(Image.fromarray(pre.round().astype(np.uint8), "RGBA").resize((size, size), Image.LANCZOS)).astype(np.float32)
    alpha = small[..., 3:]
    small[..., :3] = np.where(alpha > 0, np.minimum(small[..., :3] * 255.0 / np.maximum(alpha, 1.0), 255.0), 0.0)
    small[small[..., 3] <= 8] = 0
    im = Image.fromarray(small.round().astype(np.uint8), "RGBA")
    out = Image.new("RGBA", (game["cell"][0] * times, game["cell"][1] * times), (0, 0, 0, 0))
    x, y = (out.width - size) // 2, round(game["ground_y"] * times - lay["ground_y"] * k)
    out.paste(im, (x, y))
    box = im.getbbox()
    fits = box is None or (x + box[0] >= 0 and y + box[1] >= 0 and x + box[2] <= out.width and y + box[3] <= out.height)
    return out, fits


def main() -> int:
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument("guide", type=Path)
    ap.add_argument("sheet", type=Path)
    ap.add_argument("out", type=Path)
    args = ap.parse_args()
    lay = json.loads((args.guide / "layout.json").read_text(encoding="utf-8"))
    size = tuple(lay["sheet"])
    sheet = Image.open(args.sheet).convert("RGB")
    if abs(sheet.width / sheet.height - size[0] / size[1]) > 0.02:
        sys.exit(f"[FAIL] sheet: {sheet.size} does not have the shape of the guide {size}")
    if sheet.size != size:
        sheet = sheet.resize(size, Image.LANCZOS)
    art = keyed(sheet)
    mask = np.asarray(Image.open(args.guide / "mask.png"))
    for folder in ("hd", "game"):
        (args.out / folder).mkdir(parents=True, exist_ok=True)
    c, lines, shown, failed = lay["cell"], [], [], 0
    for n in range(len(lay["durations_ms"])):
        x, y = n % lay["columns"] * c, n // lay["columns"] * c
        cell = art.crop((x, y, x + c, y + c))
        bad = problems(np.asarray(cell), mask[y:y + c, x:x + c], lay["checks"])
        for folder, times in (("hd", 2), ("game", 1)):
            im, fits = placed(cell, lay, times)
            im.save(args.out / folder / f"{lay['name']}_{n}.png")
            if folder == "hd":
                shown.append(im)
                if not fits:
                    bad.append("the drawing does not fit the game's canvas")
        failed += bool(bad)
        lines.append(f"[FAIL] frame {n + 1}: " + "; ".join(bad) if bad else f"ok frame {n + 1}")
    outline = Image.fromarray(((mask > 0) * 255).astype(np.uint8), "L").filter(ImageFilter.FIND_EDGES)
    check = Image.new("RGBA", size, PREVIEW_GROUND)
    check.alpha_composite(art)
    check.paste((255, 0, 255, 255), (0, 0), outline)
    check.convert("RGB").save(args.out / "check.png")
    views = []
    for im in shown:
        v = Image.new("RGBA", im.size, PREVIEW_GROUND)
        v.alpha_composite(im)
        views.append(v.convert("RGB"))
    views[0].save(args.out / "preview.gif", save_all=True, append_images=views[1:], duration=lay["durations_ms"], loop=0)
    (args.out / "report.txt").write_text("\n".join(lines) + "\n", encoding="utf-8")
    print("\n".join(lines))
    return 1 if failed else 0


if __name__ == "__main__":
    sys.exit(main())
