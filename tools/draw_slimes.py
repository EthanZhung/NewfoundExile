"""Draw the sharp dungeon slimes (HD-ART-01, DEC-386).

The normal ones are 16x16 and 32x32 blocks drawn by scripts/pixel_art.gd: too little to upscale. These are drawn
as smooth shapes with the same colours, inside the same outline box, so size and hit area do not change.
Output is 8x (4x for the kings) and is packed by tools/pack_hd_art.gd.

Usage: python tools/draw_slimes.py <out folder of tools/upscale_art.py>
"""

from __future__ import annotations

import sys
from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw, ImageFilter

OVER = 4  # drawn larger, then reduced

# top light, middle, bottom dark, rim, eye white, pupil, crown light, crown dark, jewel
LOOKS = {
    "slime_green": ("a3ffde", "55efc4", "27ae60", "0f5a33", "ffffff", "1e272e", None, None, None),
    "slime_orange": ("ffd58a", "f39c12", "d35400", "6e2c00", "fff5cc", "2c1608", None, None, None),
    "slime_purple": ("e9d5ff", "a855f7", "6d28d9", "35106e", "fef08a", "1e1b4b", "fef08a", "facc15", None),
    "slime_king_dungeon": ("86efac", "22c55e", "166534", "052e16", "fef08a", "991b1b", "facc15", "f59e0b", "ef4444"),
    "slime_king_sky": ("bae6fd", "38bdf8", "1d4ed8", "0f172a", "fef9c3", "3b0764", "fef08a", "eab308", "a855f7"),
}


def rgb(code: str) -> np.ndarray:
    return np.array([int(code[i : i + 2], 16) for i in (0, 2, 4)], float)


def soft(mask: Image.Image, radius: float) -> np.ndarray:
    return np.asarray(mask.filter(ImageFilter.GaussianBlur(radius))).astype(float) / 255


def draw(name: str) -> Image.Image:
    light, mid, dark, rim, white, pupil, crown_light, crown_dark, jewel = LOOKS[name]
    king = "king" in name
    cells, density = (32, 4) if king else (16, 8)
    n = cells * density * OVER
    u = n / 32  # everything below is in 32nds of the picture
    left, right, bottom = (2, 30, 29) if king else (4, 28, 28)
    top = 7 if king else 8
    mid_x = (left + right) / 2

    # The body: a dome that spreads at the ground.
    t = np.linspace(0, np.pi, 200)
    half, tall = (right - left) / 2, bottom - top
    xs = mid_x - np.sign(np.cos(t)) * np.abs(np.cos(t)) ** 0.8 * half
    ys = bottom - 3 - np.sin(t) ** 0.85 * (tall - 3)
    points = [(x * u, y * u) for x, y in zip(xs, ys)]
    body = Image.new("L", (n, n))
    d = ImageDraw.Draw(body)
    d.polygon(points, fill=255)
    d.rounded_rectangle((left * u, (bottom - 6) * u, right * u - 1, bottom * u - 1), 2.9 * u, fill=255)
    inside = np.asarray(body) > 127

    yy, xx = np.mgrid[0:n, 0:n] / u
    down = ((yy - top) / tall).clip(0, 1)[..., None]
    col = np.where(down < 0.5, rgb(light) * (1 - down * 2) * 0.35 + rgb(mid) * (1 - (1 - down * 2) * 0.35), rgb(mid) * (2 - down * 2) + rgb(dark) * (down * 2 - 1))
    core = soft(body, 1.6 * u)[..., None]  # darker towards the outline, as a drop is
    col = col * (0.72 + 0.28 * ((core - 0.5) * 2).clip(0, 1)) + 0
    glow = np.exp(-(((xx - mid_x) / 7) ** 2 + ((yy - bottom + 4) / 3.2) ** 2))[..., None]  # light that falls through
    col = col * (1 - glow * 0.4) + rgb(mid) * glow * 0.4
    line = inside & (np.asarray(body.filter(ImageFilter.GaussianBlur(0.45 * u))) < 215)
    col[line] = rgb(rim)
    out = np.dstack([col.clip(0, 255), inside * 255.0]).astype(np.uint8)
    im = Image.fromarray(out, "RGBA")
    d = ImageDraw.Draw(im)

    def dot(cx: float, cy: float, rx: float, ry: float, colour: str, alpha: int = 255) -> None:
        layer = Image.new("RGBA", (n, n))
        ImageDraw.Draw(layer).ellipse(((cx - rx) * u, (cy - ry) * u, (cx + rx) * u, (cy + ry) * u), fill=(*rgb(colour).astype(int), alpha))
        im.alpha_composite(layer)

    shine_y = top + tall * (0.36 if king else 0.22)
    dot(mid_x - half * 0.52, shine_y + 0.6, 1.9, 1.1, "ffffff", 150)
    dot(mid_x - half * 0.72, shine_y + 3.0, 0.8, 0.8, "ffffff", 120)
    eye_y = top + tall * (0.58 if king else 0.5)
    for side in (-1, 1):
        x = mid_x + side * half * 0.36
        dot(x, eye_y, 2.35, 2.75, rim)
        dot(x, eye_y, 1.95, 2.35, white)
        dot(x + 0.45, eye_y + 0.35, 1.15, 1.6, pupil)
        dot(x + 0.05, eye_y - 0.45, 0.5, 0.55, "ffffff")
        if king:  # stern brow
            d.line([((x - side * 2.6) * u, (eye_y - 2.0) * u), ((x + side * 2.4) * u, (eye_y - 3.3) * u)], fill=(*rgb(rim).astype(int), 255), width=int(0.9 * u))
    mouth = eye_y + 3.6
    d.arc(((mid_x - 2) * u, (mouth - 1.6) * u, (mid_x + 2) * u, (mouth + 1) * u), 20, 160, fill=(*rgb(rim).astype(int), 255), width=int(0.7 * u))

    if crown_light:
        w, y1, y0 = (7.2, 9.6, 0.4) if king else (6, 9.2, 2.4)
        tips = [(mid_x - w, y0 + 1.3), (mid_x - w * 0.5, y0 + 4.4), (mid_x, y0), (mid_x + w * 0.5, y0 + 4.4), (mid_x + w, y0 + 1.3)]
        shape = [(x * u, y * u) for x, y in [*tips, (mid_x + w * 0.86, y1), (mid_x - w * 0.86, y1)]]
        mask = Image.new("L", (n, n))
        ImageDraw.Draw(mask).polygon(shape, fill=255)
        ring = mask.filter(ImageFilter.GaussianBlur(0.35 * u)).point(lambda v: 255 if v > 30 else 0)
        edge = "7c4a03" if not king else rim
        im.paste(tuple(rgb(edge).astype(int)), (0, 0), ring)
        shade = ((yy - y0) / (y1 - y0)).clip(0, 1)[..., None]
        gold = Image.fromarray((rgb(crown_light) * (1 - shade) + rgb(crown_dark) * shade).astype(np.uint8), "RGB")
        im.paste(gold, (0, 0), mask)
        d = ImageDraw.Draw(im)
        d.line([((mid_x - w * 0.87) * u, (y1 - 1.7) * u), ((mid_x + w * 0.87) * u, (y1 - 1.7) * u)], fill=(*rgb(edge).astype(int), 255), width=int(0.4 * u))
        if jewel:
            dot(mid_x, y1 - 4.1, 1.35, 1.6, rim)
            dot(mid_x, y1 - 4.1, 1.0, 1.25, jewel)
            dot(mid_x - 0.3, y1 - 4.6, 0.35, 0.4, "ffffff", 220)
    a = np.asarray(im).astype(np.float32).copy()
    a[..., :3] *= a[..., 3:] / 255
    size = (cells * density,) * 2
    a = np.dstack([np.asarray(Image.fromarray(a[..., i]).resize(size, Image.Resampling.BOX)) for i in range(4)])
    a[..., :3] *= 255 / np.maximum(a[..., 3:], 1)
    return Image.fromarray(a.clip(0, 255).astype(np.uint8), "RGBA")


def main() -> None:
    out = Path(sys.argv[1]) / "generated"
    out.mkdir(parents=True, exist_ok=True)
    for name in LOOKS:
        draw(name).save(out / f"{name}.png")


if __name__ == "__main__":
    main()
