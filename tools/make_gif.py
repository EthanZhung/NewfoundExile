"""Join f_00.png, f_01.png ... of a folder into one looping GIF (evidence for PRs).

Usage: python tools/make_gif.py <folder> <out.gif> [--ms 20]
"""

import argparse
from pathlib import Path

from PIL import Image

ap = argparse.ArgumentParser(description=__doc__)
ap.add_argument("folder", type=Path)
ap.add_argument("out", type=Path)
ap.add_argument("--ms", type=int, default=20, help="time per frame; browsers show less than 20 ms as 100 ms")
args = ap.parse_args()

paths = sorted(args.folder.glob("f_*.png"))
if not paths:
    raise SystemExit(f"No f_*.png in {args.folder}")
frames = [Image.open(p).convert("RGB").quantize(128, dither=Image.Dither.NONE) for p in paths]
durations = [args.ms] * len(frames)
durations[-1] += 600  # pause before it repeats
frames[0].save(args.out, save_all=True, append_images=frames[1:], duration=durations, loop=0)
print(f"{args.out}: {len(frames)} frames, {args.out.stat().st_size // 1024} KB")
