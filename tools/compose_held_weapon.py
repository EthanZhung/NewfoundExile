"""Put a weapon into the hand of finished bare-handed frames (ART-WP006-01 trial).

The body is never redrawn: the weapon is cut out of a frame of the same character that already holds it,
turned, and laid under the fist. Where to put it in each frame is written in a JSON file.
Every pixel away from the weapon is checked to be the same as in the source frame.

Usage:
    python tools/compose_held_weapon.py <bare frames folder> <armed frames folder> <out folder>
                                        [--config tools/held_weapon_trial.json]
All frames of one run must have the same size: 220x198 (tools/export_hd_frames.gd) or 640x576 masters.
Write the output outside the project; the art owner approves it before it is imported.
"""

from __future__ import annotations

import argparse
import json
import math
import sys
from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw, ImageFilter

OVERSAMPLE = 4


def load(path: Path, size: tuple[int, int] | None = None) -> Image.Image:
    im = Image.open(path).convert("RGBA")
    if size is not None and im.size != size:
        sys.exit(f"{path}: {im.size}, expected {size}")
    return im


def premultiplied(im: Image.Image) -> Image.Image:
    a = np.asarray(im).astype(np.float32)
    a[..., :3] *= a[..., 3:] / 255.0
    return Image.fromarray(a.round().astype(np.uint8), "RGBA")


def straight(im: Image.Image) -> Image.Image:
    a = np.asarray(im).astype(np.float32)
    alpha = np.maximum(a[..., 3:], 1.0)
    a[..., :3] = np.where(a[..., 3:] > 0, np.minimum(a[..., :3] * 255.0 / alpha, 255.0), 0.0)
    return Image.fromarray(a.round().astype(np.uint8), "RGBA")


def skin_mask(im: Image.Image, min_red: int) -> np.ndarray:
    p = np.asarray(im).astype(int)
    r, g, b, a = p[..., 0], p[..., 1], p[..., 2], p[..., 3]
    return (a > 128) & (r > min_red) & (r - b > 40) & (r - g > 15) & (g > 90) & (b > 60)


def only(im: Image.Image, box: list[float], k: float) -> Image.Image:
    """The picture with everything outside `box` cleared, on the same canvas."""
    b = [round(v * k) for v in box]
    out = Image.new("RGBA", im.size, (0, 0, 0, 0))
    out.paste(im.crop(b), (b[0], b[1]))
    return out


def weapon_layer(cfg: dict, armed: Path, size: tuple[int, int], k: float) -> Image.Image:
    """The weapon alone, blade to the right: guard and blade. The rest of the grip is inside the fist."""
    w = cfg["weapon"]
    return only(load(armed / w["frame"], size), w["blade_box"], k)


def turned(layer: Image.Image, grip: list[float], fist: list[float], angle: float, k: float) -> Image.Image:
    """`layer` turned about its grip and moved onto the fist, resampled once from a larger copy."""
    n = OVERSAMPLE
    big = premultiplied(layer).resize((layer.width * n, layer.height * n), Image.BICUBIC)
    c, s = math.cos(math.radians(angle)), math.sin(math.radians(angle))
    gx, gy, fx, fy = (v * k * n for v in (*grip, *fist))
    big = big.transform(big.size, Image.AFFINE, (c, s, gx - c * fx - s * fy, -s, c, gy + s * fx - c * fy), Image.BICUBIC)
    return straight(big.resize(layer.size, Image.BOX))


def fist_layer(body: Image.Image, fist: list[float], radius: float, min_red: int, k: float) -> Image.Image:
    """The holding hand with its dark outline, to lay over the grip."""
    disc = Image.new("L", body.size, 0)
    x, y, r = fist[0] * k, fist[1] * k, radius * k
    ImageDraw.Draw(disc).ellipse((x - r, y - r, x + r, y + r), fill=255)
    skin = Image.fromarray((skin_mask(body, min_red) * 255).astype(np.uint8), "L")
    grown = skin.filter(ImageFilter.MaxFilter(2 * max(1, round(k)) + 1))
    mask = np.minimum(np.asarray(disc), np.asarray(grown))
    a = np.asarray(body).copy()
    a[..., 3] = np.minimum(a[..., 3], mask)
    return Image.fromarray(a, "RGBA")


def main() -> int:
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument("bare", type=Path)
    ap.add_argument("armed", type=Path)
    ap.add_argument("out", type=Path)
    ap.add_argument("--config", type=Path, default=Path(__file__).with_name("held_weapon_trial.json"))
    args = ap.parse_args()
    cfg = json.loads(args.config.read_text(encoding="utf-8"))
    size = load(args.bare / cfg["frames"][0]["file"]).size
    k = size[0] / cfg["canvas"][0]
    layer = weapon_layer(cfg, args.armed, size, k)
    args.out.mkdir(parents=True, exist_ok=True)
    failed = 0
    for f in cfg["frames"]:
        body = load(args.bare / f["file"], size)
        weapon = turned(layer, cfg["weapon"]["grip"], f["fist"], f["angle"], k)
        out = body.copy()
        out.alpha_composite(weapon)
        near = np.asarray(weapon)[..., 3] > 0
        fist = np.asarray(fist_layer(body, f["fist"], cfg["fist_radius"], cfg["skin_min_red"], k)).copy()
        fist[~near] = 0  # half-transparent edges must not be laid on themselves
        out.alpha_composite(Image.fromarray(fist, "RGBA"))
        out.save(args.out / f["file"])
        same = bool((np.asarray(out)[~near] == np.asarray(body)[~near]).all())
        box = weapon.getbbox()
        inside = box is not None and box[0] > 0 and box[1] > 0 and box[2] < size[0] and box[3] < size[1]
        failed += not (same and inside)
        print(f"{'ok' if same and inside else '[FAIL]'} {f['file']}: weapon {box}, body unchanged={same}, inside canvas={inside}")
    return 1 if failed else 0


if __name__ == "__main__":
    sys.exit(main())
