"""Bring the 2x sheets of the MOTION_DIR monsters up to date without their lost masters (HD-MON-02).

For every monster whose sheet in assets/enemies/wild/ got a new fall (import_wild_monsters.py --fall-only) or whose
action pictures are in the library again:
    fall      cut again from its 512x512 pictures at 2x
    others    the present 2x frame moved into the new cell. Inside the body its AI-made colours give way to the
              colours of the real picture; the outline, glow and alpha stay, because the pictures have a background.
A picture is used only where it gives back the frame in the game (mean difference below MAX_DIFF).

Pictures: 素材盤點/小怪動作拼圖_20261229/<名稱>_<動作>.png, 640x360 a picture, six a row, in the order of the file numbers.

Usage:
    python tools/refine_hd_monsters.py <folder with the present 2x <id>.png> <present enemy_clips.json> <out folder>
    godot --headless --path . --script res://tools/pack_hd_monsters.gd -- --src=<out folder>
The present clips file is the one the 2x sheets were made with (git show <commit>:data/config/enemy_clips.json).
"""

from __future__ import annotations

import argparse
import json
import sys
from multiprocessing import Pool
from pathlib import Path

import numpy as np
from PIL import Image
from scipy import fft, ndimage

sys.path.insert(0, str(Path(__file__).resolve().parent))
import import_wild_monsters as normal  # noqa: E402
from art_paths import art_dir  # noqa: E402
from import_hd_monsters import in_cell  # noqa: E402

SHEETS = "素材盤點/小怪動作拼圖_20261229"
NAMES = {
    "smiling_monkey": "微笑面具野猴", "fierce_monkey": "兇狠面具持刀猴", "wild_spellbook": "失控魔法書",
    "angry_sprite": "憤怒小精靈", "rogue_robot": "不受控機器人", "masked_assassin": "蒙面黑衣人",
}
MAX_DIFF = 6.0  # of 255, mean over the inside of the body at the normal size


def pictures(mid: str, anim: str) -> dict[int, np.ndarray]:
    sheet = Image.open(art_dir(SHEETS) / f"{NAMES[mid]}_{normal.KEYED_DIRS[anim]}.png").convert("RGBA")
    out = {}
    for i in range(sheet.height // 360 * 6):
        x, y = i % 6 * 640, i // 6 * 360
        tile = sheet.crop((x, y, x + 640, y + 360))
        if tile.getextrema()[3][1]:
            paper = Image.new("RGBA", tile.size, (255, 255, 255, 255))
            paper.alpha_composite(tile)
            out[i + 1] = np.array(paper)
    return out


def inside(alpha: np.ndarray, rim: int) -> np.ndarray:
    return ndimage.binary_erosion(alpha > 250, iterations=rim)


def locate(cell: np.ndarray, pics: dict[int, np.ndarray]) -> tuple[int, int, int]:
    """Which picture a 2x frame came from and where (number, x, y): least squares over all places."""
    mask = inside(cell[..., 3], 2).astype(np.float32)
    colour = cell[..., :3].astype(np.float32)
    best = None
    for number, pic in pics.items():
        size = (pic.shape[0] + cell.shape[0], pic.shape[1] + cell.shape[1])
        turn = lambda a: fft.rfft2(a, size)  # noqa: E731
        m = np.conj(turn(mask))
        total = 0
        for c in range(3):
            p = pic[..., c].astype(np.float32)
            total = total + turn(p**2) * m - 2 * turn(p) * np.conj(turn(colour[..., c] * mask))
        error = fft.irfft2(total, size)
        y, x = np.unravel_index(error.argmin(), error.shape)
        if best is None or error[y, x] < best[0]:
            best = (error[y, x], number, int(x) - (size[1] if x > pic.shape[1] else 0), int(y) - (size[0] if y > pic.shape[0] else 0))
    return best[1:]


def refine(job: tuple) -> str:
    mid, hd_folder, clips_file, out = job
    old = json.loads(Path(clips_file).read_text(encoding="utf-8"))["clips"][mid]
    new = json.loads(normal.OUT_JSON.read_text(encoding="utf-8"))["clips"][mid]
    (ow, oh), (ox, oy), (w, h), (fx, fy) = old["cell"], old["feet"], new["cell"], new["feet"]
    big_old = np.array(Image.open(Path(hd_folder) / f"{mid}.png").convert("RGBA"))
    sheet = np.array(Image.open(normal.OUT_DIR / f"{mid}.png").convert("RGBA"))
    if big_old.shape[:2] != (old["rows"] * oh * 2, old["cols"] * ow * 2):
        raise SystemExit(f"{mid}: the 2x sheet does not belong to {clips_file}")
    big = np.zeros((sheet.shape[0] * 2, sheet.shape[1] * 2, 4), np.uint8)
    scale = normal.MONSTERS[mid][2] / normal.SPRITE_SCALE / normal.BODY_PX[mid]
    report = []

    def put(row: int, i: int, cell: np.ndarray) -> None:
        big[row * h * 2 : (row + 1) * h * 2, i * w * 2 : (i + 1) * w * 2] = cell

    for name, anim in new["anims"].items():
        row, count = anim["row"], anim["frames"]
        if name == "die" and mid in normal.FALL_DIRS:
            for i, f in enumerate(normal.load_fall(art_dir("怪物") / normal.FALL_DIRS[mid], mid)):
                put(row, i, in_cell(normal.shrink(f, normal.action_scale(mid, "die", scale * 2), False), w * 2, h * 2, (fx * 2, fy * 2)))
            continue
        r = old["anims"][name]["row"]
        cells = [big_old[r * oh * 2 : (r + 1) * oh * 2, i * ow * 2 : (i + 1) * ow * 2].copy() for i in range(count)]
        if mid in NAMES and name in normal.KEYED_DIRS:
            pics = pictures(mid, name)
            size = (round(640 * scale * 2), round(360 * scale * 2))
            small = {n: np.array(Image.fromarray(p).convert("RGB").resize(size, Image.Resampling.LANCZOS)) for n, p in pics.items()}
            found = []
            for i, cell in enumerate(cells):
                near = {n: p for n, p in small.items() if abs(n - 1 - i) <= 3} if count == 30 else small
                found.append(locate(cell, near or small))
            spot = np.median([(x, y) for _, x, y in found], axis=0)
            guess = [round((spot[0] + ox * 2) / scale / 2), round((spot[1] + oy * 2) / scale / 2)]

            def difference(i: int, n: int, ax: int, ay: int) -> float:
                now = sheet[row * h : (row + 1) * h, i * w : (i + 1) * w]
                mask = inside(now[..., 3], 1)
                again = in_cell(normal.shrink((pics[n], ax, ay), scale, False), w, h, (fx, fy))
                return float(np.abs(again[..., :3].astype(int) - now[..., :3])[mask].mean())

            # One foot point for the whole action, as in the first import: to the pixel of the picture.
            probe = sorted({0, count // 2, count - 1})
            foot = min(((sum(difference(i, found[i][0], guess[0] + dx, guess[1] + dy) for i in probe), guess[0] + dx, guess[1] + dy)
                        for dx in range(-4, 5) for dy in range(-4, 5)))[1:]
            used, worst = 0, 0.0
            for i, cell in enumerate(cells):
                close = [n for n in pics if abs(n - found[i][0]) <= 1]
                diff, n = min((difference(i, n, *foot), n) for n in close)
                worst = max(worst, diff)
                if diff >= MAX_DIFF:
                    continue
                again = in_cell(normal.shrink((pics[n], *foot), scale * 2, False), ow * 2, oh * 2, (ox * 2, oy * 2))
                body = inside(cell[..., 3], 1) & (again[..., 3] > 250)
                cell[body, :3] = again[body, :3]
                used += 1
            report.append(f"{name} {used}/{count} feet {foot} worst {worst:.1f}")
        for i, cell in enumerate(cells):
            put(row, i, in_cell((cell, ox * 2, oy * 2), w * 2, h * 2, (fx * 2, fy * 2)))
    Image.fromarray(big).save(Path(out) / f"{mid}.png")
    return f"{mid}: " + ("; ".join(report) or "fall only")


def main() -> None:
    ap = argparse.ArgumentParser()
    ap.add_argument("hd", type=Path)
    ap.add_argument("clips", type=Path)
    ap.add_argument("out", type=Path)
    args = ap.parse_args()
    args.out.mkdir(parents=True, exist_ok=True)
    todo = [mid for mid, m in normal.MONSTERS.items() if m[0] == "motion"]
    with Pool() as pool:
        for line in pool.imap_unordered(refine, [(mid, args.hd, args.clips, args.out) for mid in todo]):
            print(line, flush=True)


if __name__ == "__main__":
    main()
