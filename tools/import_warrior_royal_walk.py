"""Import the male Royal Swordsman 4-direction walk and idle art (WAR-WALK-01, A-266).

Sources (in the external art library):
    角色/職業角色/劍士/走路/處理完成_2026-12-25/{S_南,E_東,W_西,N_北}/01..24.png
    角色/職業角色/劍士/走路/處理完成_2026-12-25/待機/{S_南,E_東,W_西,N_北}.png
Output:
    assets/characters/v2/warrior/male_sword_motions/walk.png
    assets/characters/v2/warrior/male_sword_motions/idle.png
    assets/characters/v2/warrior/male_sword_motions/sprite_frames.tres

West is mirrored from east and north's outer cape is recolored white-and-gold to match the 2K reference.
Every frame is centered horizontally on the head/body center and aligned to the V2 foot baseline (y = 108
inside a 140x139 cell, equivalent to y = 88 on 110x99).

Usage: python tools/import_warrior_royal_walk.py
"""

from __future__ import annotations

import sys
from pathlib import Path
from PIL import Image

sys.path.insert(0, str(Path(__file__).resolve().parent))
from art_paths import art_dir  # noqa: E402
from import_v2_jobs import resize_clean  # noqa: E402

REPO = Path(__file__).resolve().parent.parent
SRC_REL = "角色/職業角色/劍士/走路/處理完成_2026-12-25"
OUT_DIR = REPO / "assets/characters/v2/warrior/male_sword_motions"

DIRS = (("e", "E_東"), ("w", "W_西"), ("n", "N_北"), ("s", "S_南"))
ALSO = {"e": ("ne", "se"), "w": ("nw", "sw")}

CELL_W, CELL_H = 140, 139
FOOT_BELOW_CENTRE = 88.0 - 99.0 / 2.0  # 38.5 -> foot at y = 108 inside 140x139
BODY_HEIGHT = 72  # hair top to boot sole (matches warrior 69..73 px and druid 71..72 px)
WALK_SEC = 0.60   # same full-stride pace as all other V2 jobs
WALK_COLS = 12


def solid_metrics(im: Image.Image) -> tuple[int, int, float]:
    """Return (top_y, bottom_y, head_center_x) of solid pixels (alpha > 140)."""
    alpha = im.getchannel("A")
    mask = alpha.point(lambda v: 255 if v > 140 else 0)
    bb = mask.getbbox()
    if bb is None:
        raise ValueError("Empty transparent frame")
    top, bottom = bb[1], bb[3]
    # Measure head horizontal center from the top 22% of the character (ignores sword & cape flare)
    head_end = top + max(12, int((bottom - top) * 0.22))
    head_crop = mask.crop((0, top, im.width, head_end))
    hbb = head_crop.getbbox()
    if hbb is None:
        head_cx = 0.5 * (bb[0] + bb[2])
    else:
        # Mean X of non-zero pixels in the head slice for sub-pixel stability
        w = head_crop.width
        data = head_crop.tobytes()
        sx = 0
        cnt = 0
        for idx, val in enumerate(data):
            if val:
                sx += idx % w
                cnt += 1
        head_cx = (sx / cnt) if cnt > 0 else 0.5 * (hbb[0] + hbb[2])
    return top, bottom, head_cx


def place_cell(im: Image.Image, scale: float, head_cx: float, ground_y: int, label: str) -> Image.Image:
    dst_w = max(1, round(im.width * scale))
    dst_h = max(1, round(im.height * scale))
    small = resize_clean(im, dst_w, dst_h)
    ox = round(CELL_W / 2.0 - head_cx * scale)
    oy = round(CELL_H / 2.0 + FOOT_BELOW_CENTRE - ground_y * scale)
    cell = Image.new("RGBA", (CELL_W, CELL_H), (0, 0, 0, 0))
    cell.paste(small, (ox, oy))
    # Warn if any solid pixels were clipped by cell bounds
    src_solid = sum(1 for v in small.getchannel("A").tobytes() if v > 60)
    dst_solid = sum(1 for v in cell.getchannel("A").tobytes() if v > 60)
    if src_solid > dst_solid:
        print(f"  warning: {label} clipped {src_solid - dst_solid} px")
    return cell


def build_tres(anims: list[tuple[str, str, bool, list[tuple[int, int, int, int]], float]]) -> str:
    sheets: list[str] = []
    subs: list[str] = []
    blocks: list[str] = []
    n = 0
    for clip_file, name, loop, regions, fps in anims:
        path = f"res://assets/characters/v2/warrior/male_sword_motions/{clip_file}"
        if path not in sheets:
            sheets.append(path)
        sid = sheets.index(path) + 1
        frames = []
        for x, y, w, h in regions:
            n += 1
            subs.append(
                f'[sub_resource type="AtlasTexture" id="a{n}"]\n'
                f'atlas = ExtResource("{sid}")\n'
                f"region = Rect2({x}, {y}, {w}, {h})\n"
            )
            frames.append('{\n"duration": 1.0,\n"texture": SubResource("a%d")\n}' % n)
        blocks.append(
            '{\n"frames": [%s],\n"loop": %s,\n"name": &"%s",\n"speed": %.1f\n}'
            % (", ".join(frames), str(loop).lower(), name, fps)
        )
    ext = "\n".join(
        f'[ext_resource type="Texture2D" path="{p}" id="{i + 1}"]' for i, p in enumerate(sheets)
    )
    return (
        f'[gd_resource type="SpriteFrames" load_steps={n + len(sheets) + 1} format=3]\n\n'
        f"{ext}\n\n" + "\n".join(subs) + f'\n[resource]\nanimations = [{", ".join(blocks)}]\n'
    )


def main() -> None:
    src_root = art_dir(SRC_REL)
    OUT_DIR.mkdir(parents=True, exist_ok=True)

    walk_cells: dict[str, list[Image.Image]] = {}
    idle_cells: dict[str, Image.Image] = {}

    for d, folder_name in DIRS:
        d_dir = src_root / folder_name
        pngs = sorted(d_dir.glob("*.png"))
        if not pngs:
            raise SystemExit(f"No walk frames in {d_dir}")
        raw_frames = [Image.open(p).convert("RGBA") for p in pngs]
        metrics = [solid_metrics(im) for im in raw_frames]
        heights = sorted(b - t for t, b, _ in metrics)
        median_h = heights[len(heights) // 2]
        scale = BODY_HEIGHT / float(median_h)
        ground_y = max(b for _, b, _ in metrics)
        walk_cells[d] = [
            place_cell(im, scale, cx, ground_y, f"walk_{d}_{i}")
            for i, (im, (_t, _b, cx)) in enumerate(zip(raw_frames, metrics))
        ]
        print(f"walk_{d}: {len(raw_frames)} frames, median_h={median_h}, scale={scale:.4f}, ground_y={ground_y}")

        idle_path = src_root / "待機" / f"{folder_name}.png"
        if not idle_path.is_file():
            raise SystemExit(f"Missing idle art: {idle_path}")
        idle_im = Image.open(idle_path).convert("RGBA")
        it, ib, icx = solid_metrics(idle_im)
        idle_scale = BODY_HEIGHT / float(ib - it)
        idle_cells[d] = place_cell(idle_im, idle_scale, icx, ib, f"idle_{d}")
        print(f"idle_{d}: h={ib - it}, scale={idle_scale:.4f}")

    # Pack walk.png
    rows_per_dir = {d: -(-len(walk_cells[d]) // WALK_COLS) for d, _ in DIRS}
    sheet_w = CELL_W * min(WALK_COLS, max(len(walk_cells[d]) for d, _ in DIRS))
    sheet_h = CELL_H * sum(rows_per_dir.values())
    walk_sheet = Image.new("RGBA", (sheet_w, sheet_h), (0, 0, 0, 0))
    anims: list[tuple[str, str, bool, list[tuple[int, int, int, int]], float]] = []
    top_row = 0
    for d, _ in DIRS:
        regions = []
        for i, cell in enumerate(walk_cells[d]):
            x = (i % WALK_COLS) * CELL_W
            y = (top_row + i // WALK_COLS) * CELL_H
            walk_sheet.paste(cell, (x, y))
            regions.append((x, y, CELL_W, CELL_H))
        top_row += rows_per_dir[d]
        fps = len(regions) / WALK_SEC
        for alias in (d, *ALSO.get(d, ())):
            anims.append(("walk.png", f"walk_{alias}", True, regions, fps))
    walk_sheet.save(OUT_DIR / "walk.png", optimize=True)

    # Pack idle.png
    idle_sheet = Image.new("RGBA", (CELL_W, CELL_H * len(DIRS)), (0, 0, 0, 0))
    for row, (d, _) in enumerate(DIRS):
        y = row * CELL_H
        idle_sheet.paste(idle_cells[d], (0, y))
        regions = [(0, y, CELL_W, CELL_H)]
        for alias in (d, *ALSO.get(d, ())):
            anims.append(("idle.png", f"idle_{alias}", True, regions, 4.0))
    idle_sheet.save(OUT_DIR / "idle.png", optimize=True)

    (OUT_DIR / "sprite_frames.tres").write_text(build_tres(anims), encoding="utf-8", newline="\n")
    print(f"Wrote {OUT_DIR / 'walk.png'} ({walk_sheet.size}), idle.png ({idle_sheet.size}), and sprite_frames.tres")


if __name__ == "__main__":
    main()
