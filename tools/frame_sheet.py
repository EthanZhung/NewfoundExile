"""Join f_000.png, f_001.png ... into one sheet, 8 per row, each labelled "frame seconds" in red.

Usage: python tools/frame_sheet.py <folder> <out image> [--first 0] [--count 32] [--cols 8] [--fps 30]
"""

import argparse
from pathlib import Path

from PIL import Image, ImageDraw, ImageFont

ap = argparse.ArgumentParser(description=__doc__)
ap.add_argument("folder", type=Path)
ap.add_argument("out", type=Path)
ap.add_argument("--first", type=int, default=0)
ap.add_argument("--count", type=int, default=32)
ap.add_argument("--cols", type=int, default=8)
ap.add_argument("--fps", type=float, default=30.0)
args = ap.parse_args()

paths = sorted(args.folder.glob("f_*.png"))[args.first : args.first + args.count]
if not paths:
    raise SystemExit(f"No f_*.png in {args.folder}")
font = ImageFont.load_default(size=16)
w, h = Image.open(paths[0]).size
sheet = Image.new("RGB", (w * args.cols, h * -(-len(paths) // args.cols)))
for i, path in enumerate(paths):
    cell = Image.open(path).convert("RGB")
    n = args.first + i
    ImageDraw.Draw(cell).text((5, 3), f"{n} {n / args.fps:.2f}", fill=(255, 0, 0), font=font, stroke_width=1, stroke_fill=(255, 0, 0))
    sheet.paste(cell, (i % args.cols * w, i // args.cols * h))
args.out.parent.mkdir(parents=True, exist_ok=True)
sheet.save(args.out, quality=90)
print(args.out, sheet.size)
