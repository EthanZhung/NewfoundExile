"""Import the Royal Swordsman (male or, with --gender female, female) walk, idle, 3-stage basic combo, jump, death and portrait art (WAR-WALK-01 / WAR-ATK-01).

Sources (in the external art library):
    角色/職業角色/劍士/動作/皇室劍士全動作_2026-12-29_四方向/{E_東,W_西,S_南,N_北}/格/NNN.png + meta.json
    角色/職業角色/劍士/立繪.png
Output:
    assets/characters/v2/warrior/male_sword_motions/walk.png
    assets/characters/v2/warrior/male_sword_motions/idle.png
    assets/characters/v2/warrior/male_sword_motions/combo.png
    assets/characters/v2/warrior/male_sword_motions/action.png   (jump and death)
    assets/characters/v2/warrior/male_sword_motions/sprite_frames.tres
    assets/characters/v2/portraits/warrior/male.png
    (with --hd-out <dir>: <dir>/warrior/male_sword_motions/{walk,idle,combo,action}.png at 2x native resolution)

Every clip is drawn by generate2dsprite (agent-sprite-forge, Codex route) in one style; west mirrors east.
The three slashes run from his right to his left, back to his right, and in one wide sweep to his left
and end with the sword at his own upper left. The meta.json beside each direction gives size, foot point
and, for every clip, its pictures in order and the time share of each. The contact frames are in
combat_config.json (basic_attack.male_combo_contact_frames), the same in all directions: change both together.

Usage:
    python tools/import_warrior_royal_walk.py [--gender female] [--hd-out <folder outside the project>]
    godot --headless --path . --script res://tools/pack_hd_character.gd -- --src=<folder> --only=warrior/male_sword_motions
(for her: --only=warrior/female_sword_motions)
"""

from __future__ import annotations

import argparse
import json
import sys
from pathlib import Path
from PIL import Image

sys.path.insert(0, str(Path(__file__).resolve().parent))
from art_paths import art_item  # noqa: E402
from import_v2_jobs import resize_clean  # noqa: E402

REPO = Path(__file__).resolve().parent.parent
SOURCES = {  # where the art lay before the library had an index, see art_item()
    "male": ("角色/職業角色/劍士/動作/皇室劍士全動作_2026-12-29_四方向", "角色/職業角色/劍士/立繪.png"),
    "female": ("角色/職業角色/劍士/動作/皇室女劍士全動作_2026-12-30_四方向", "素材盤點/2026-12-29_七職業立繪/portraits/劍士_女.png"),
}
COMBO_DIRS = (("e", "E_東"), ("w", "W_西"), ("s", "S_南"), ("n", "N_北"))
CHARACTERS = REPO / "assets/characters/v2"
PORTRAIT_SIZE = (1199, 1312)
PORTRAIT_MAX_CONTENT = (1110, 1230)

DIRS = (("e", "E_東"), ("w", "W_西"), ("n", "N_北"), ("s", "S_南"))
ALSO = {"e": ("ne", "se"), "w": ("nw", "sw")}
# combo1back = the first slash straight after the third one (the sword comes back first);
# comboend = lowering the sword when no further attack follows.
COMBO_CLIPS = ("combo1", "combo2", "combo3", "combo1back", "comboend")
ACTION_SEC = {"jump": 0.48, "die": 1.05}  # as long as JUMP_DURATION and DEATH_DURATION in player.gd

CELL_W, CELL_H = 140, 139
COMBO_W, COMBO_H = 240, 139  # wide enough for full 360-deg fiery slash arcs without clipping
FOOT_BELOW_CENTRE = 88.0 - 99.0 / 2.0  # 38.5 -> foot at y = 108 inside height 139
BODY_HEIGHT = 72  # hair top to boot sole (matches warrior 69..73 px and druid 71..72 px)
WALK_SEC = 0.60   # same full-stride pace as all other V2 jobs
WALK_COLS = 12
ACTION_COLS = 9
COMBO_COLS = 7


def clip_cells(d_dir: Path, clip: str, label: str, res_mult: int) -> tuple[list[Image.Image], list[float]]:
    """The pictures of one clip in 140x139 cells, and the time share of each."""
    meta = json.loads((d_dir / "meta.json").read_text(encoding="utf-8"))
    frames, weights = meta["clips"][clip]["frames"], meta["clips"][clip]["weights"]
    if not frames or len(weights) != len(frames):
        raise SystemExit(f"{d_dir}: {clip} has {len(frames)} frames but {len(weights)} weights")
    scale = BODY_HEIGHT * res_mult / float(meta["stand_h"])
    cells = [
        place_cell(
            Image.open(d_dir / "格" / f"{f}.png").convert("RGBA"), scale, float(meta["pivot_x"]), float(meta["foot_y"]),
            f"{label}_{i}", cell_w=CELL_W * res_mult, cell_h=CELL_H * res_mult, clean_alpha=False, res_mult=res_mult,
        )
        for i, f in enumerate(frames)
    ]
    print(f"{label} ({res_mult}x): {len(cells)} frames")
    return cells, [float(w) for w in weights]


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


def build_tres(folder: str, anims: list[tuple[str, str, bool, list[tuple[int, int, int, int, float]], float]]) -> str:
    sheets: list[str] = []
    subs: list[str] = []
    blocks: list[str] = []
    n = 0
    for clip_file, name, loop, regions, fps in anims:
        path = f"res://assets/characters/v2/warrior/{folder}/{clip_file}"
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
            '{\n"frames": [%s],\n"loop": %s,\n"name": &"%s",\n"speed": %.4g\n}'
            % (", ".join(frames), str(loop).lower(), name, fps)
        )
    ext = "\n".join(
        f'[ext_resource type="Texture2D" path="{p}" id="{i + 1}"]' for i, p in enumerate(sheets)
    )
    return (
        f'[gd_resource type="SpriteFrames" load_steps={n + len(sheets) + 1} format=3]\n\n'
        f"{ext}\n\n" + "\n".join(subs) + f'\n[resource]\nanimations = [{", ".join(blocks)}]\n'
    )


def import_combo(
    root: Path,
    anims: list[tuple[str, str, bool, list[tuple[int, int, int, int, float]], float]] | None,
    out_dir: Path,
    res_mult: int = 1,
) -> None:
    cw, ch = COMBO_W * res_mult, COMBO_H * res_mult

    all_cells: list[Image.Image] = []
    stage_ranges: dict[tuple[str, str], list[tuple[int, int, int, int, float]]] = {}

    for d, folder_cn in COMBO_DIRS:
        dir_root = root / folder_cn
        meta = json.loads((dir_root / "meta.json").read_text(encoding="utf-8"))
        scale = (BODY_HEIGHT * res_mult) / float(meta["stand_h"])
        at: dict[str, tuple[int, int]] = {}  # each picture is stored once, clips may share it
        for name in sorted({f for clip in COMBO_CLIPS for f in meta["clips"][clip]["frames"]}):
            cell = place_cell(
                Image.open(dir_root / "格" / f"{name}.png").convert("RGBA"), scale, float(meta["pivot_x"]), float(meta["foot_y"]),
                f"combo_{d}_{name}", cell_w=cw, cell_h=ch, clean_alpha=False, res_mult=res_mult,
            )
            idx = len(all_cells)
            all_cells.append(cell)
            at[name] = ((idx % COMBO_COLS) * cw, (idx // COMBO_COLS) * ch)
        for clip in COMBO_CLIPS:
            frames, weights = meta["clips"][clip]["frames"], meta["clips"][clip]["weights"]
            if len(weights) != len(frames):
                raise SystemExit(f"{dir_root}: {clip} has {len(frames)} frames but {len(weights)} weights")
            stage_ranges[(clip, d)] = [(*at[f], cw, ch, float(w)) for f, w in zip(frames, weights)]
        print(f"combo_{d} ({res_mult}x): {len(at)} pictures, scale={scale:.4f}")

    rows = -(-len(all_cells) // COMBO_COLS)
    sheet = Image.new("RGBA", (cw * COMBO_COLS, ch * rows), (0, 0, 0, 0))
    for idx, cell in enumerate(all_cells):
        sheet.paste(cell, ((idx % COMBO_COLS) * cw, (idx // COMBO_COLS) * ch))
    sheet.save(out_dir / "combo.png", optimize=True)
    print(f"Wrote {out_dir / 'combo.png'} ({sheet.size}, {len(all_cells)} cells)")

    if anims is not None:
        for d, _folder in COMBO_DIRS:
            for stage in COMBO_CLIPS:
                anims.append(("combo.png", f"{stage}_{d}", False, stage_ranges[(stage, d)], 100.0))


def import_portrait(figure: str) -> None:
    src = art_item(f"warrior.{figure}.portrait", SOURCES[figure][1])
    out = CHARACTERS / f"portraits/warrior/{figure}.png"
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
    out.parent.mkdir(parents=True, exist_ok=True)
    canvas.save(out, optimize=True)
    print(f"Wrote {out} ({canvas.size}, fig={dst_w}x{dst_h}, bbox={canvas.getchannel('A').getbbox()})")


def build_sheets(figure: str, root: Path, out_dir: Path, res_mult: int = 1, write_tres: bool = True) -> None:
    out_dir.mkdir(parents=True, exist_ok=True)
    cw, ch = CELL_W * res_mult, CELL_H * res_mult

    walk_cells = {d: clip_cells(root / folder, "walk", f"walk_{d}", res_mult)[0] for d, folder in DIRS}
    idle_cells = {d: clip_cells(root / folder, "idle", f"idle_{d}", res_mult)[0] for d, folder in DIRS}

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

    rows = [(clip, d, folder) for clip in ACTION_SEC for d, folder in DIRS]
    action_sheet = Image.new("RGBA", (cw * ACTION_COLS, ch * len(rows)), (0, 0, 0, 0))
    for row, (clip, d, folder) in enumerate(rows):
        cells, weights = clip_cells(root / folder, clip, f"{clip}_{d}", res_mult)
        regions = []
        for col, (cell, weight) in enumerate(zip(cells, weights)):
            action_sheet.paste(cell, (col * cw, row * ch))
            regions.append((col * cw, row * ch, cw, ch, weight))
        if anims is not None:
            for alias in (d, *ALSO.get(d, ())):
                anims.append(("action.png", f"{clip}_{alias}", False, regions, sum(weights) / ACTION_SEC[clip]))
    action_sheet.save(out_dir / "action.png", optimize=True)

    import_combo(root, anims, out_dir, res_mult=res_mult)

    if write_tres and anims is not None:
        (out_dir / "sprite_frames.tres").write_text(build_tres(f"{figure}_sword_motions", anims), encoding="utf-8", newline="\n")
    print(f"Wrote {out_dir / 'walk.png'} ({walk_sheet.size}), idle.png ({idle_sheet.size}), action.png ({action_sheet.size}), combo.png ({res_mult}x)")


def main() -> None:
    ap = argparse.ArgumentParser(description="Import Royal Swordsman motions, combo, and portrait.")
    ap.add_argument("--gender", dest="figure", choices=sorted(SOURCES), default="male")
    ap.add_argument("--hd-out", type=Path, default=None, help="Also write 2x sheets under <dir>/warrior/<figure>_sword_motions/ for pack_hd_character.gd")
    ap.add_argument("--skip-portrait", action="store_true", help="Skip updating the portrait")
    args = ap.parse_args()

    root = art_item(f"warrior.{args.figure}.motions", SOURCES[args.figure][0])
    folder = f"warrior/{args.figure}_sword_motions"
    build_sheets(args.figure, root, CHARACTERS / folder, res_mult=1, write_tres=True)
    if args.hd_out is not None:
        build_sheets(args.figure, root, args.hd_out / folder, res_mult=2, write_tres=False)
    if not args.skip_portrait:
        import_portrait(args.figure)


if __name__ == "__main__":
    main()
