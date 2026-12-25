"""Closes the top of the base-shield ring (DRU-SK-01, A-SHIELD-01 / 03): the delivered art ends in two flat cuts.

The missing arc is built from the ring's own pixels beside the gap, turned round the ring centre. Frames
of shield_refill.png that only hold loose sparks are left alone. Running it again changes nothing.

Usage: python tools/complete_shield_ring.py      (rewrites assets/vfx/shield/, then re-import in Godot)
"""

from __future__ import annotations

from pathlib import Path

import numpy as np
from PIL import Image

SHIELD = Path(__file__).resolve().parent.parent / "assets/vfx/shield"
# file: (cell size, ring centre, first row of the delivered ring, frames that show the ring)
SHEETS = {
    "shield_layers.png": (96, (47.5, 48.5), 28, range(5)),
    "shield_refill.png": (160, (79.5, 80.5), 60, range(3, 8)),
}
RADII = (32.0, 42.0)
SOURCE_DEG = (62.0, 76.0)  # clean stretch of ring, degrees from straight up


def close_ring(cell: np.ndarray, centre: tuple[float, float], cut_row: int) -> None:
    cx, cy = centre
    src = cell.copy()
    span = SOURCE_DEG[1] - SOURCE_DEG[0]
    for y in range(cut_row):
        for x in range(cell.shape[1]):
            r = float(np.hypot(x - cx, y - cy))
            if not RADII[0] <= r <= RADII[1] or cell[y, x, 3] > 0:
                continue
            deg = abs(np.degrees(np.arctan2(x - cx, cy - y)))
            back = (SOURCE_DEG[0] - deg) % (2 * span)  # walk to and fro over the clean stretch
            a = np.radians(SOURCE_DEG[0] + (back if back <= span else 2 * span - back))
            sx = cx + np.sin(a) * r * (1 if x > cx else -1)
            cell[y, x] = src[round(cy - np.cos(a) * r), round(sx)]


for name, (size, centre, cut_row, frames) in SHEETS.items():
    sheet = np.asarray(Image.open(SHIELD / name).convert("RGBA")).copy()
    top = round(centre[1] - 37)
    if sheet[top - 1 : top + 2, frames[-1] * size + round(centre[0]), 3].any():
        print(f"{name}: already closed")
        continue
    for i in frames:
        close_ring(sheet[:, i * size : (i + 1) * size], centre, cut_row)
    Image.fromarray(sheet, "RGBA").save(SHIELD / name, optimize=True)
    print(f"{name}: closed {len(frames)} frames")
