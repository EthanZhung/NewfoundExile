"""Import the male Royal Swordsman walk, idle, 3-stage basic combo, and portrait art (WAR-WALK-01 / WAR-ATK-01).

Sources (in the external art library):
    角色/職業角色/劍士/走路/處理完成_2026-12-25/{S_南,E_東,W_西,N_北}/01..24.png
    角色/職業角色/劍士/走路/處理完成_2026-12-25/待機動畫/{S_南,E_東,W_西,N_北}/01..12.png
    角色/職業角色/劍士/動作/皇室劍士普攻_2026-12-25/{E_東,W_西}/{combo1,combo2,combo3}/01..NN.png
    角色/職業角色/劍士/立繪.png
Output:
    assets/characters/v2/warrior/male_sword_motions/walk.png
    assets/characters/v2/warrior/male_sword_motions/idle.png
    assets/characters/v2/warrior/male_sword_motions/combo.png
    assets/characters/v2/warrior/male_sword_motions/sprite_frames.tres
    assets/characters/v2/portraits/warrior/male.png
    (with --hd-out <dir>: <dir>/warrior/male_sword_motions/{walk,idle,combo}.png at 2x native resolution)

West is mirrored from east; north walk's outer cape is recolored white-and-gold to match the 2K reference.
Until dedicated south/north Royal Swordsman attack art is delivered, combo1..3_s and combo1..3_n reuse
the east-facing Royal Swordsman fiery 3-stage combo so the visual style stays consistent.

Usage:
    python tools/import_warrior_royal_walk.py [--hd-out <folder outside the project>]
    godot --headless --path . --script res://tools/pack_hd_character.gd -- --src=<folder> --only=warrior/male_sword_motions
"""

from __future__ import annotations

import argparse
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
PORTRAIT_DIR_REL = "角色/職業角色/劍士"
OUT_DIR = REPO / "assets/characters/v2/warrior/male_sword_motions"
PORTRAIT_OUT = REPO / "assets/characters/v2/portraits/warrior/male.png"
PORTRAIT_SIZE = (1199, 1312)
PORTRAIT_MAX_CONTENT = (1110, 1230)

DIRS = (("e", "E_東"), ("w", "W_西"), ("n", "N_北"), ("s", "S_南"))
ALSO = {"e": ("ne", "se"), "w": ("nw", "sw")}
COMBO_STAGES = ("combo1", "combo2", "combo3")

CELL_W, CELL_H = 140, 139
COMBO_W, COMBO_H = 240, 180  # 180 px height leaves 128 px above & 52 px below feet so N/S slashes never clip
FOOT_BELOW_CENTRE = 88.0 - 99.0 / 2.0  # 38.5 -> foot at y = 108 in 139h, y = 128.5 in 180h (zero jump)
BODY_HEIGHT = 72  # hair top to boot sole (matches warrior 69..73 px and druid 71..72 px)
WALK_SEC = 0.60   # same full-stride pace as all other V2 jobs
WALK_COLS = 12
COMBO_COLS = 12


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
    res_mult: int = 1,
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
    oy = round(cell_h / 2.0 + FOOT_BELOW_CENTRE * res_mult - ground_y * scale)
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


def _combo_dir_ready(combo_root: Path, folder_cn: str) -> bool:
    return all(any((combo_root / folder_cn / st).glob("*.png")) for st in COMBO_STAGES)


def import_combo(
    anims: list[tuple[str, str, bool, list[tuple[int, int, int, int, float]], float]] | None,
    out_dir: Path,
    res_mult: int = 1,
) -> None:
    combo_root = art_dir(COMBO_REL)
    base_meta = json.loads((combo_root / "meta.json").read_text(encoding="utf-8"))
    cw, ch = COMBO_W * res_mult, COMBO_H * res_mult

    all_cells: list[Image.Image] = []
    stage_ranges: dict[tuple[str, str], list[tuple[int, int, int, int, float]]] = {}
    native_dirs: set[str] = set()

    for d, folder_cn in (("e", "E_東"), ("w", "W_西"), ("s", "S_南"), ("n", "N_北")):
        if d in ("s", "n") and not _combo_dir_ready(combo_root, folder_cn):
            continue
        native_dirs.add(d)
        dir_meta_path = combo_root / folder_cn / "meta.json"
        meta = json.loads(dir_meta_path.read_text(encoding="utf-8")) if dir_meta_path.is_file() else base_meta
        scale = (BODY_HEIGHT * res_mult) / float(meta["stand_h"])
        pivot_x = float(meta["pivot_x"])
        foot_y = float(meta["foot_y"])
        fw_map = meta.get("frame_weights", {}) if isinstance(meta.get("frame_weights"), dict) else {}
        for stage in COMBO_STAGES:
            sdir = combo_root / folder_cn / stage
            pngs = sorted(sdir.glob("*.png"))
            if not pngs:
                raise SystemExit(f"No combo frames in {sdir}")
            stage_weights = fw_map.get(stage) if isinstance(fw_map.get(stage), list) else None
            regions: list[tuple[int, int, int, int, float]] = []
            for i, p in enumerate(pngs):
                im = Image.open(p).convert("RGBA")
                cell = place_cell(
                    im, scale, pivot_x, foot_y, f"{stage}_{d}_{i}",
                    cell_w=cw, cell_h=ch, clean_alpha=False, res_mult=res_mult,
                )
                idx = len(all_cells)
                all_cells.append(cell)
                x = (idx % COMBO_COLS) * cw
                y = (idx // COMBO_COLS) * ch
                if stage_weights is not None and i < len(stage_weights):
                    dur = float(stage_weights[i])
                else:
                    # Heavy 3rd-stage pacing: deliberate wind-up, heavy impact hitstop on frame 2, smooth arc, clean hold
                    combo3_durs = (5.0, 5.0, 7.0, 6.0, 5.0, 5.0, 12.0)
                    dur = combo3_durs[i] if (stage == "combo3" and i < len(combo3_durs)) else 4.0
                regions.append((x, y, cw, ch, dur))
            stage_ranges[(stage, d)] = regions
            print(f"{stage}_{d} ({res_mult}x): {len(pngs)} frames, scale={scale:.4f}")

    rows = -(-len(all_cells) // COMBO_COLS)
    sheet = Image.new("RGBA", (cw * COMBO_COLS, ch * rows), (0, 0, 0, 0))
    for idx, cell in enumerate(all_cells):
        sheet.paste(cell, ((idx % COMBO_COLS) * cw, (idx // COMBO_COLS) * ch))
    sheet.save(out_dir / "combo.png", optimize=True)
    print(f"Wrote {out_dir / 'combo.png'} ({sheet.size}, {len(all_cells)} cells, native_dirs={sorted(native_dirs)})")

    if anims is not None:
        # Use dedicated S/N frames automatically when present; otherwise fall back to E until S/N video art lands
        for d in ("e", "w", "s", "n"):
            src_d = d if d in native_dirs else "e"
            for stage in COMBO_STAGES:
                anims.append(("combo.png", f"{stage}_{d}", False, stage_ranges[(stage, src_d)], 100.0))


def import_portrait() -> None:
    src = art_dir(PORTRAIT_DIR_REL) / "立繪.png"
    if not src.is_file():
        raise SystemExit(f"Missing portrait art: {src}")
    im = Image.open(src).convert("RGBA")
    r, g, b, a = im.split()
    a = a.point(lambda v: 0 if v <= 8 else v)
    bb = a.getbbox()
    if bb is None:
        raise SystemExit(f"Empty portrait art: {src}")
    cleaned = Image.new("RGBA", im.size, (0, 0, 0, 0))
    cleaned.paste(Image.merge("RGBA", (r, g, b, a)), (0, 0), a.point(lambda v: 255 if v > 0 else 0))
    cropped = cleaned.crop(bb)
    max_w, max_h = PORTRAIT_MAX_CONTENT
    scale = min(max_w / cropped.width, max_h / cropped.height)
    dst_w = max(1, round(cropped.width * scale))
    dst_h = max(1, round(cropped.height * scale))
    premul = cropped.convert("RGBa").resize((dst_w, dst_h), Image.Resampling.LANCZOS).convert("RGBA")
    pr, pg, pb, pa = premul.split()
    pa = pa.point(lambda v: 0 if v <= 8 else v)
    final_fig = Image.new("RGBA", (dst_w, dst_h), (0, 0, 0, 0))
    final_fig.paste(Image.merge("RGBA", (pr, pg, pb, pa)), (0, 0), pa.point(lambda v: 255 if v > 0 else 0))
    canvas = Image.new("RGBA", PORTRAIT_SIZE, (0, 0, 0, 0))
    ox = (PORTRAIT_SIZE[0] - dst_w) // 2
    oy = PORTRAIT_SIZE[1] - dst_h - 36
    canvas.paste(final_fig, (ox, oy))
    PORTRAIT_OUT.parent.mkdir(parents=True, exist_ok=True)
    canvas.save(PORTRAIT_OUT, optimize=True)
    print(f"Wrote {PORTRAIT_OUT} ({canvas.size}, fig={dst_w}x{dst_h}, bbox={canvas.getchannel('A').getbbox()})")


def build_sheets(out_dir: Path, res_mult: int = 1, write_tres: bool = True) -> None:
    src_root = art_dir(SRC_REL)
    out_dir.mkdir(parents=True, exist_ok=True)
    cw, ch = CELL_W * res_mult, CELL_H * res_mult
    body_h = BODY_HEIGHT * res_mult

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
        scale = body_h / float(median_h)
        ground_y = max(b for _, b, _ in metrics)
        walk_cells[d] = [
            place_cell(im, scale, cx, ground_y, f"walk_{d}_{i}", cell_w=cw, cell_h=ch, res_mult=res_mult)
            for i, (im, (_t, _b, cx)) in enumerate(zip(raw_frames, metrics))
        ]
        print(f"walk_{d} ({res_mult}x): {len(raw_frames)} frames, median_h={median_h}, scale={scale:.4f}, ground_y={ground_y}")

        # Prefer multi-frame battle-ready breathing idle sequence (待機動畫/<dir>/01..12.png), fallback to single frame
        idle_anim_dir = src_root / "待機動畫" / folder_name
        idle_pngs = sorted(idle_anim_dir.glob("*.png")) if idle_anim_dir.is_dir() else []
        if idle_pngs:
            idle_raw = [Image.open(p).convert("RGBA") for p in idle_pngs]
            it0, ib0, icx0 = solid_metrics(idle_raw[0])
            idle_scale = body_h / float(ib0 - it0)
            idle_cells[d] = [
                place_cell(im, idle_scale, icx0, ib0, f"idle_{d}_{i}", cell_w=cw, cell_h=ch, res_mult=res_mult)
                for i, im in enumerate(idle_raw)
            ]
            print(f"idle_{d} ({res_mult}x): {len(idle_raw)} frames (battle-ready), h0={ib0 - it0}, scale={idle_scale:.4f}")
        else:
            idle_path = src_root / "待機" / f"{folder_name}.png"
            if not idle_path.is_file():
                raise SystemExit(f"Missing idle art: {idle_path}")
            idle_im = Image.open(idle_path).convert("RGBA")
            it, ib, icx = solid_metrics(idle_im)
            idle_scale = body_h / float(ib - it)
            idle_cells[d] = [place_cell(idle_im, idle_scale, icx, ib, f"idle_{d}", cell_w=cw, cell_h=ch, res_mult=res_mult)]
            print(f"idle_{d} ({res_mult}x): 1 frame, h={ib - it}, scale={idle_scale:.4f}")

    rows_per_dir = {d: -(-len(walk_cells[d]) // WALK_COLS) for d, _ in DIRS}
    sheet_w = cw * min(WALK_COLS, max(len(walk_cells[d]) for d, _ in DIRS))
    sheet_h = ch * sum(rows_per_dir.values())
    walk_sheet = Image.new("RGBA", (sheet_w, sheet_h), (0, 0, 0, 0))
    anims: list[tuple[str, str, bool, list[tuple[int, int, int, int, float]], float]] | None = [] if write_tres else None
    top_row = 0
    for d, _ in DIRS:
        regions = []
        for i, cell in enumerate(walk_cells[d]):
            x = (i % WALK_COLS) * cw
            y = (top_row + i // WALK_COLS) * ch
            walk_sheet.paste(cell, (x, y))
            regions.append((x, y, cw, ch, 1.0))
        top_row += rows_per_dir[d]
        if anims is not None:
            fps = len(regions) / WALK_SEC
            for alias in (d, *ALSO.get(d, ())):
                anims.append(("walk.png", f"walk_{alias}", True, regions, fps))
    walk_sheet.save(out_dir / "walk.png", optimize=True)

    idle_cols = max(len(v) for v in idle_cells.values())
    idle_sheet = Image.new("RGBA", (cw * idle_cols, ch * len(DIRS)), (0, 0, 0, 0))
    for row, (d, _) in enumerate(DIRS):
        y = row * ch
        regions = []
        for col, cell in enumerate(idle_cells[d]):
            x = col * cw
            idle_sheet.paste(cell, (x, y))
            regions.append((x, y, cw, ch, 1.0))
        if anims is not None:
            idle_fps = 10.0 if len(regions) > 1 else 4.0
            for alias in (d, *ALSO.get(d, ())):
                anims.append(("idle.png", f"idle_{alias}", True, regions, idle_fps))
    idle_sheet.save(out_dir / "idle.png", optimize=True)

    import_combo(anims, out_dir, res_mult=res_mult)

    if write_tres and anims is not None:
        (out_dir / "sprite_frames.tres").write_text(build_tres(anims), encoding="utf-8", newline="\n")
    print(f"Wrote {out_dir / 'walk.png'} ({walk_sheet.size}), idle.png ({idle_sheet.size}), combo.png ({res_mult}x)")


def main() -> None:
    ap = argparse.ArgumentParser(description="Import male Royal Swordsman motions, combo, and portrait.")
    ap.add_argument("--hd-out", type=Path, default=None, help="Also write 2x sheets under <dir>/warrior/male_sword_motions/ for pack_hd_character.gd")
    ap.add_argument("--skip-portrait", action="store_true", help="Skip updating warrior/male portrait")
    args = ap.parse_args()

    build_sheets(OUT_DIR, res_mult=1, write_tres=True)
    if args.hd_out is not None:
        build_sheets(args.hd_out / "warrior/male_sword_motions", res_mult=2, write_tres=False)
    if not args.skip_portrait:
        import_portrait()


if __name__ == "__main__":
    main()
