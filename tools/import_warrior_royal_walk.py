"""Import the male Royal Swordsman walk, idle, and 3-stage basic combo art (WAR-WALK-01 / WAR-ATK-01).

Sources (in the external art library):
    角色/職業角色/劍士/走路/處理完成_2026-12-25/{S_南,E_東,W_西,N_北}/01..24.png
    角色/職業角色/劍士/走路/處理完成_2026-12-25/待機/{S_南,E_東,W_西,N_北}.png
    角色/職業角色/劍士/動作/皇室劍士普攻_2026-12-25/{E_東,W_西}/{combo1,combo2,combo3}/01..NN.png
Output:
    assets/characters/v2/warrior/male_sword_motions/walk.png
    assets/characters/v2/warrior/male_sword_motions/idle.png
    assets/characters/v2/warrior/male_sword_motions/combo.png
    assets/characters/v2/warrior/male_sword_motions/sprite_frames.tres

West is mirrored from east; north walk's outer cape is recolored white-and-gold to match the 2K reference.
Until dedicated south/north Royal Swordsman attack art is delivered, combo1..3_s and combo1..3_n reuse
the east-facing Royal Swordsman fiery 3-stage combo so the visual style stays consistent.

Usage: python tools/import_warrior_royal_walk.py
"""

from __future__ import annotations

import json
import sys
from pathlib import Path
from PIL import Image

sys.path.insert(0, str(Path(__file__).resolve().parent))
from art_paths import art_dir  # noqa: E402
from import_v2_jobs import resize_clean  # noqa: E402

REPO = Path(__file__).resolve().parent.parent
SRC_REL = "角色/職業角色/劍士/走路/處理完成_2026-12-25"
COMBO_REL = "角色/職業角色/劍士/動作/皇室劍士普攻_2026-12-25"
OUT_DIR = REPO / "assets/characters/v2/warrior/male_sword_motions"

DIRS = (("e", "E_東"), ("w", "W_西"), ("n", "N_北"), ("s", "S_南"))
ALSO = {"e": ("ne", "se"), "w": ("nw", "sw")}
COMBO_STAGES = ("combo1", "combo2", "combo3")

CELL_W, CELL_H = 140, 139
COMBO_W, COMBO_H = 240, 139  # wide enough for full 360-deg fiery slash arcs without clipping
FOOT_BELOW_CENTRE = 88.0 - 99.0 / 2.0  # 38.5 -> foot at y = 108 inside height 139
BODY_HEIGHT = 72  # hair top to boot sole (matches warrior 69..73 px and druid 71..72 px)
WALK_SEC = 0.60   # same full-stride pace as all other V2 jobs
WALK_COLS = 12
COMBO_COLS = 7


def solid_metrics(im: Image.Image) -> tuple[int, int, float]:
    """Return (top_y, bottom_y, head_center_x) of solid pixels (alpha > 140)."""
    alpha = im.getchannel("A")
    mask = alpha.point(lambda v: 255 if v > 140 else 0)
    bb = mask.getbbox()
    if bb is None:
        raise ValueError("Empty transparent frame")
    top, bottom = bb[1], bb[3]
    head_end = top + max(12, int((bottom - top) * 0.22))
    head_crop = mask.crop((0, top, im.width, head_end))
    hbb = head_crop.getbbox()
    if hbb is None:
        head_cx = 0.5 * (bb[0] + bb[2])
    else:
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


def place_cell(
    im: Image.Image,
    scale: float,
    pivot_x: float,
    ground_y: float,
    label: str,
    cell_w: int = CELL_W,
    cell_h: int = CELL_H,
    clean_alpha: bool = True,
) -> Image.Image:
    dst_w = max(1, round(im.width * scale))
    dst_h = max(1, round(im.height * scale))
    if clean_alpha:
        small = resize_clean(im, dst_w, dst_h)
    else:
        # Keep smooth translucent flame glow alpha during downscaling
        premul = im.convert("RGBA").convert("RGBa")
        small = premul.resize((dst_w, dst_h), Image.Resampling.LANCZOS).convert("RGBA")
        r, g, b, a = small.split()
        a = a.point(lambda v: 0 if v < 12 else v)
        mask = a.point(lambda v: 255 if v > 0 else 0)
        cleaned = Image.new("RGBA", (dst_w, dst_h), (0, 0, 0, 0))
        cleaned.paste(Image.merge("RGBA", (r, g, b, a)), (0, 0), mask)
        small = cleaned
    ox = round(cell_w / 2.0 - pivot_x * scale)
    oy = round(cell_h / 2.0 + FOOT_BELOW_CENTRE - ground_y * scale)
    cell = Image.new("RGBA", (cell_w, cell_h), (0, 0, 0, 0))
    cell.paste(small, (ox, oy))
    src_solid = sum(1 for v in small.getchannel("A").tobytes() if v > 60)
    dst_solid = sum(1 for v in cell.getchannel("A").tobytes() if v > 60)
    if src_solid > dst_solid:
        print(f"  warning: {label} clipped {src_solid - dst_solid} px")
    return cell


def build_tres(anims: list[tuple[str, str, bool, list[tuple[int, int, int, int, float]], float]]) -> str:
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
        for x, y, w, h, dur in regions:
            n += 1
            subs.append(
                f'[sub_resource type="AtlasTexture" id="a{n}"]\n'
                f'atlas = ExtResource("{sid}")\n'
                f"region = Rect2({x}, {y}, {w}, {h})\n"
            )
            frames.append('{\n"duration": %.1f,\n"texture": SubResource("a%d")\n}' % (dur, n))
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


def import_combo(anims: list[tuple[str, str, bool, list[tuple[int, int, int, int, float]], float]]) -> None:
    combo_root = art_dir(COMBO_REL)
    meta = json.loads((combo_root / "meta.json").read_text(encoding="utf-8"))
    scale = BODY_HEIGHT / float(meta["stand_h"])
    pivot_x = float(meta["pivot_x"])
    foot_y = float(meta["foot_y"])

    all_cells: list[Image.Image] = []
    stage_ranges: dict[tuple[str, str], list[tuple[int, int, int, int, float]]] = {}

    for d, folder_cn in (("e", "E_東"), ("w", "W_西")):
        for stage in COMBO_STAGES:
            sdir = combo_root / folder_cn / stage
            pngs = sorted(sdir.glob("*.png"))
            if not pngs:
                raise SystemExit(f"No combo frames in {sdir}")
            regions: list[tuple[int, int, int, int, float]] = []
            for i, p in enumerate(pngs):
                im = Image.open(p).convert("RGBA")
                cell = place_cell(
                    im, scale, pivot_x, foot_y, f"{stage}_{d}_{i}",
                    cell_w=COMBO_W, cell_h=COMBO_H, clean_alpha=False,
                )
                idx = len(all_cells)
                all_cells.append(cell)
                x = (idx % COMBO_COLS) * COMBO_W
                y = (idx // COMBO_COLS) * COMBO_H
                # Heavy 3rd-stage pacing: deliberate wind-up, heavy impact hitstop on frame 2, smooth arc, clean hold
                combo3_durs = (5.0, 5.0, 7.0, 6.0, 5.0, 5.0, 12.0)
                dur = combo3_durs[i] if (stage == "combo3" and i < len(combo3_durs)) else 4.0
                regions.append((x, y, COMBO_W, COMBO_H, dur))
            stage_ranges[(stage, d)] = regions
            print(f"{stage}_{d}: {len(pngs)} frames, scale={scale:.4f}")

    rows = -(-len(all_cells) // COMBO_COLS)
    sheet = Image.new("RGBA", (COMBO_W * COMBO_COLS, COMBO_H * rows), (0, 0, 0, 0))
    for idx, cell in enumerate(all_cells):
        sheet.paste(cell, ((idx % COMBO_COLS) * COMBO_W, (idx // COMBO_COLS) * COMBO_H))
    sheet.save(OUT_DIR / "combo.png", optimize=True)
    print(f"Wrote {OUT_DIR / 'combo.png'} ({sheet.size}, {len(all_cells)} cells)")

    # Map E/W directly; S/N temporarily reuse east-facing Royal Swordsman combo until dedicated S/N art arrives
    for d, src_d in (("e", "e"), ("w", "w"), ("s", "e"), ("n", "e")):
        for stage in COMBO_STAGES:
            anims.append(("combo.png", f"{stage}_{d}", False, stage_ranges[(stage, src_d)], 100.0))


def main() -> None:
    src_root = art_dir(SRC_REL)
    OUT_DIR.mkdir(parents=True, exist_ok=True)

    walk_cells: dict[str, list[Image.Image]] = {}
    idle_cells: dict[str, list[Image.Image]] = {}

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

        # Prefer multi-frame battle-ready breathing idle sequence (待機動畫/<dir>/01..12.png), fallback to single frame
        idle_anim_dir = src_root / "待機動畫" / folder_name
        idle_pngs = sorted(idle_anim_dir.glob("*.png")) if idle_anim_dir.is_dir() else []
        if idle_pngs:
            idle_raw = [Image.open(p).convert("RGBA") for p in idle_pngs]
            it0, ib0, icx0 = solid_metrics(idle_raw[0])
            idle_scale = BODY_HEIGHT / float(ib0 - it0)
            idle_cells[d] = [
                place_cell(im, idle_scale, icx0, ib0, f"idle_{d}_{i}")
                for i, im in enumerate(idle_raw)
            ]
            print(f"idle_{d}: {len(idle_raw)} frames (battle-ready), h0={ib0 - it0}, scale={idle_scale:.4f}")
        else:
            idle_path = src_root / "待機" / f"{folder_name}.png"
            if not idle_path.is_file():
                raise SystemExit(f"Missing idle art: {idle_path}")
            idle_im = Image.open(idle_path).convert("RGBA")
            it, ib, icx = solid_metrics(idle_im)
            idle_scale = BODY_HEIGHT / float(ib - it)
            idle_cells[d] = [place_cell(idle_im, idle_scale, icx, ib, f"idle_{d}")]
            print(f"idle_{d}: 1 frame, h={ib - it}, scale={idle_scale:.4f}")

    rows_per_dir = {d: -(-len(walk_cells[d]) // WALK_COLS) for d, _ in DIRS}
    sheet_w = CELL_W * min(WALK_COLS, max(len(walk_cells[d]) for d, _ in DIRS))
    sheet_h = CELL_H * sum(rows_per_dir.values())
    walk_sheet = Image.new("RGBA", (sheet_w, sheet_h), (0, 0, 0, 0))
    anims: list[tuple[str, str, bool, list[tuple[int, int, int, int, float]], float]] = []
    top_row = 0
    for d, _ in DIRS:
        regions = []
        for i, cell in enumerate(walk_cells[d]):
            x = (i % WALK_COLS) * CELL_W
            y = (top_row + i // WALK_COLS) * CELL_H
            walk_sheet.paste(cell, (x, y))
            regions.append((x, y, CELL_W, CELL_H, 1.0))
        top_row += rows_per_dir[d]
        fps = len(regions) / WALK_SEC
        for alias in (d, *ALSO.get(d, ())):
            anims.append(("walk.png", f"walk_{alias}", True, regions, fps))
    walk_sheet.save(OUT_DIR / "walk.png", optimize=True)

    idle_cols = max(len(v) for v in idle_cells.values())
    idle_sheet = Image.new("RGBA", (CELL_W * idle_cols, CELL_H * len(DIRS)), (0, 0, 0, 0))
    for row, (d, _) in enumerate(DIRS):
        y = row * CELL_H
        regions = []
        for col, cell in enumerate(idle_cells[d]):
            x = col * CELL_W
            idle_sheet.paste(cell, (x, y))
            regions.append((x, y, CELL_W, CELL_H, 1.0))
        idle_fps = 10.0 if len(regions) > 1 else 4.0
        for alias in (d, *ALSO.get(d, ())):
            anims.append(("idle.png", f"idle_{alias}", True, regions, idle_fps))
    idle_sheet.save(OUT_DIR / "idle.png", optimize=True)

    import_combo(anims)

    (OUT_DIR / "sprite_frames.tres").write_text(build_tres(anims), encoding="utf-8", newline="\n")
    print(f"Wrote {OUT_DIR / 'walk.png'} ({walk_sheet.size}), idle.png ({idle_sheet.size}), combo.png, and sprite_frames.tres")


if __name__ == "__main__":
    main()
