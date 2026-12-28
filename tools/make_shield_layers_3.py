"""Build shield_layers_3.png and shield_refill_3.png (A-SHIELD-04, 05) from the five-layer strips.

Usage: python tools/make_shield_layers_3.py

The five-layer frames 2, 3 and 5 already show one, two and three lit gems among the middle three.
The outer two gems are painted over with the ring itself, mirrored across the diagonal of the circle.
"""

from pathlib import Path

from PIL import Image

FOLDER = Path(__file__).resolve().parent.parent / "assets/vfx/shield"
OUTER_GEM = (-30, 23)  # left one, from the center; the right one is its mirror image
GEM_REACH = (5, 6)


def without_outer_gems(frame: Image.Image) -> Image.Image:
    out = frame.copy()
    cx = cy = frame.height // 2
    for side in (1, -1):
        for y in range(-GEM_REACH[1], GEM_REACH[1] + 1):
            for x in range(-GEM_REACH[0], GEM_REACH[0] + 1):
                if abs(x) / GEM_REACH[0] + abs(y) / GEM_REACH[1] > 1.0:
                    continue
                dx, dy = OUTER_GEM[0] + x, OUTER_GEM[1] + y
                out.putpixel((cx + side * dx, cy + dy), frame.getpixel((cx - side * dy, cy - dx)))
    return out


def convert(source: str, target: str, frames: tuple[int, ...], gem_frames: tuple[int, ...]) -> None:
    strip = Image.open(FOLDER / source).convert("RGBA")
    size = strip.height
    out = Image.new("RGBA", (size * len(frames), size))
    for i, f in enumerate(frames):
        frame = strip.crop((f * size, 0, (f + 1) * size, size))
        out.paste(without_outer_gems(frame) if f in gem_frames else frame, (i * size, 0))
    out.save(FOLDER / target)


def main() -> None:
    convert("shield_layers.png", "shield_layers_3.png", (1, 2, 4), (1, 2, 4))
    # Only the last refill frames show the ring with its gems.
    convert("shield_refill.png", "shield_refill_3.png", tuple(range(8)), (3, 4, 6, 7))


if __name__ == "__main__":
    main()
