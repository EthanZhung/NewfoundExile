"""Import the repaired swordsman action pack (劍士動作修正版_v2) into the game.

Imports all four sets from ``角色/職業角色/劍士/9_封存/2026-12-20_劍士動作修正版_v2`` (read only):
    1. 普通攻擊_粉紅三段連斬_51幀 -> warrior/{male,female}_sword_combo/ + sk_war_basic_{front_e,front_w,front_s,back_n}.png
    2. Q_拔劍橫掃_33幀            -> warrior/{male,female}_sword_sweep/ + sk_war_02_sweep_{front_e,front_w,front_s,back_n}.png
    3. W_金色旋風斬_24幀          -> warrior/{male,female}_sword_whirl/ + sk_war_01_gold_{back,front}.png
    4. 怪物受擊特效_12幀          -> assets/vfx/hit/{normal,normal_flipped,crit,crit_flipped}.png + hit_spark_clips.json

Male basic attacks use the 384x384 composited cells from 男/swordsman-godot-project. Other
body sprites and skill VFX sheets are scaled 640x576 -> 110x99 (exact 1:1 pixel density
matching import_v2_jobs.py and import_skill_polish_vfx.py, drawn at body_scale centred on the
body sprite so blade and VFX align to 0 px without mixels).

Usage:
    python tools/import_warrior_actions_v2.py [--src <path>]
    python tools/import_warrior_actions_v2.py --male-combo-project <swordsman-godot-project>
"""

from __future__ import annotations

import argparse
import hashlib
import json
import math
import sys
from pathlib import Path

from PIL import Image, ImageOps

sys.path.insert(0, str(Path(__file__).resolve().parent))
from art_paths import art_dir  # noqa: E402
from import_v2_jobs import GENDERS, OUT_H, OUT_W, resize_clean  # noqa: E402

REPO_ROOT = Path(__file__).resolve().parent.parent
CHAR_ROOT = REPO_ROOT / "assets" / "characters" / "v2" / "warrior"
VFX_DIR = REPO_ROOT / "assets" / "vfx" / "skills"
HIT_DIR = REPO_ROOT / "assets" / "vfx" / "hit"
OUT_VFX_JSON = REPO_ROOT / "data" / "config" / "skill_vfx_warrior_clips.json"
OUT_HIT_JSON = REPO_ROOT / "data" / "config" / "hit_spark_clips.json"

DEFAULT_SRC = "角色/職業角色/劍士/9_封存/2026-12-20_劍士動作修正版_v2"
SOURCE_NOTE = "角色/職業角色/劍士/動作/劍士動作修正版_v2"  # its place before 2026-12-31, as written in the clips JSON
DIRS4 = (("e", "E_東"), ("w", "W_西"), ("n", "N_北"), ("s", "S_南"))
WHIRL_DIRS8 = (
    ("s", 0),
    ("sw", 1),
    ("w", 3),
    ("nw", 4),
    ("n", 6),
    ("ne", 7),
    ("e", 9),
    ("se", 10),
)

VFX_W = OUT_W      # 110 (1:1 pixel density with body sprite)
VFX_H = OUT_H      # 99
GOLD_W = OUT_W * 2 # 220 (2x crisp golden blade arc layered inside outer whirlwind ring)
GOLD_H = OUT_H * 2 # 198
HIT_SIZE = 200     # 400x400 -> 200x200
HIT_FRAME_MS = 30

# Q sweep: 6 unique poses mapped onto the 800 ms shared clock (visible draw-sword windup, hit at 360 ms on pose 3).
SWEEP_POSE_MS = (130, 130, 100, 160, 150, 130)
SWEEP_POSE_COUNTS = (6, 3, 3, 5, 8, 8)  # sums to 33

# Female basic attack and separate slash: 3 stages slicing the 51 frames (1-based: 1-12, 13-20, 21-51).
COMBO_STAGES = (
    ("combo1", 0, 12),
    ("combo2", 12, 20),
    ("combo3", 20, 51),
)


def _load_master(path: Path, expected: tuple[int, int]) -> Image.Image:
    if not path.is_file():
        raise SystemExit(f"Missing art frame: {path}")
    im = Image.open(path).convert("RGBA")
    if im.size != expected:
        raise SystemExit(f"{path}: expected {expected[0]}x{expected[1]}, got {im.size}")
    return im


def _dedup_body_frames(body_dir: Path, count: int) -> tuple[list[Path], list[int]]:
    """Returns (unique_paths_in_order, frame_to_unique_idx) for 01..NN.png."""
    seen: dict[str, int] = {}
    unique_paths: list[Path] = []
    indices: list[int] = []
    for i in range(1, count + 1):
        p = body_dir / f"{i:02d}.png"
        if not p.is_file():
            raise SystemExit(f"Missing body frame: {p}")
        h = hashlib.md5(p.read_bytes()).hexdigest()
        if h not in seen:
            seen[h] = len(unique_paths)
            unique_paths.append(p)
        indices.append(seen[h])
    return unique_paths, indices


def _pack_vfx(out_dir: Path, name: str, frames: list[Image.Image], canvas_w: int, canvas_h: int) -> dict:
    box = None
    for f in frames:
        b = f.getbbox()
        if b is not None:
            box = b if box is None else (min(box[0], b[0]), min(box[1], b[1]), max(box[2], b[2]), max(box[3], b[3]))
    if box is None:
        raise SystemExit(f"{name}: every frame is empty")
    x0, y0, x1, y1 = box
    w, h = x1 - x0 + 2, y1 - y0 + 2
    cols = min(len(frames), max(1, math.ceil(math.sqrt(len(frames) * h / w))))
    rows = math.ceil(len(frames) / cols)
    sheet = Image.new("RGBA", (cols * w, rows * h), (0, 0, 0, 0))
    for i, f in enumerate(frames):
        r, c = divmod(i, cols)
        sheet.paste(f.crop(box), (c * w + 1, r * h + 1))
    sheet.save(out_dir / f"{name}.png", optimize=True)
    return {
        "frames": len(frames),
        "cols": cols,
        "cell": [w, h],
        "origin": [x0 - 1, y0 - 1],
        "center": [canvas_w / 2, canvas_h / 2],
    }


def _sweep_starts_ms() -> list[int]:
    """34 timestamps mapping the 33 VFX frames onto the 6 pose intervals (0..420 ms)."""
    starts: list[int] = []
    t = 0.0
    for count, span in zip(SWEEP_POSE_COUNTS, SWEEP_POSE_MS):
        for k in range(count):
            starts.append(round(t + span * k / count))
        t += span
    starts.append(round(t))
    # Guarantee strictly increasing integer timestamps
    for i in range(1, len(starts)):
        if starts[i] <= starts[i - 1]:
            starts[i] = starts[i - 1] + 1
    return starts


def male_combo_frames(project: Path, direction: str) -> list[Image.Image]:
    """Keep the baked slash and use a fixed pivot across the entire swing."""
    sheet_path = project / "assets" / f"attack_{direction}.png"
    sheet = _load_master(sheet_path, (9 * 384, 6 * 384))
    frames = []
    for i in range(51):
        x, y = (i % 9) * 384, (i // 9) * 384
        cell = sheet.crop((x, y, x + 384, y + 384))
        if not cell.getbbox():
            raise ValueError(f"Empty frame {i + 1} in {sheet_path}")
        # Boots at y=336 map to 38 px below the sprite centre, like the idle pose.
        frame = Image.new("RGBA", (110, 110))
        frame.paste(cell.resize((106, 106), Image.Resampling.LANCZOS), (2, 0))
        frames.append(frame)
    return frames


def import_combo_body(src: Path, male_project: Path | None = None) -> None:
    for gender_id, gender_cn in GENDERS:
        if male_project and gender_id != "male":
            continue
        folder = f"{gender_id}_sword_combo"
        dst_dir = CHAR_ROOT / folder
        dst_dir.mkdir(parents=True, exist_ok=True)
        male = gender_id == "male"
        if male:
            project = male_project or src / gender_cn / "swordsman-godot-project"
            sheets = {d[0]: male_combo_frames(project, d) for d in ("east", "west", "north", "south")}
        stages = (("combo1", 0, 12), ("combo2", 12, 22), ("combo3", 22, 51)) if male else COMBO_STAGES
        ext: list[str] = []
        anims: list[str] = []
        next_id = 1
        for dir_id, dir_cn in DIRS4:
            if male:
                textures = sheets[dir_id]
                indices = list(range(51))
            else:
                bdir = src / gender_cn / "普通攻擊_粉紅三段連斬_51幀" / dir_cn / "body"
                unique_paths, indices = _dedup_body_frames(bdir, 51)
                textures = [resize_clean(_load_master(p, (640, 576)), OUT_W, OUT_H) for p in unique_paths]
            dir_ids: list[int] = []
            for u_idx, texture in enumerate(textures):
                name = f"combo_{dir_id}_{u_idx}.png"
                texture.save(dst_dir / name, optimize=male)
                ext.append(f'[ext_resource type="Texture2D" path="res://assets/characters/v2/warrior/{folder}/{name}" id="{next_id}"]')
                dir_ids.append(next_id)
                next_id += 1
            for stage_name, start, end in stages:
                frames = ", ".join(
                    f'{{"duration": 4.0, "texture": ExtResource("{dir_ids[indices[i]]}")}}'
                    for i in range(start, end)
                )
                anims.append(f'{{"frames": [{frames}], "loop": false, "name": &"{stage_name}_{dir_id}", "speed": 100.0}}')
        tres = f'[gd_resource type="SpriteFrames" load_steps={next_id} format=3]\n\n'
        tres += "\n".join(ext) + "\n\n[resource]\nanimations = [\n" + ",\n".join(anims) + "\n]\n"
        (dst_dir / "sprite_frames.tres").write_text(tres, encoding="utf-8", newline="\n")
        print(f"Imported warrior/{folder} ({next_id - 1} unique textures, {len(anims)} clips)")


def import_sweep_body(src: Path) -> None:
    sweep_starts = _sweep_starts_ms()
    frame_ms = [sweep_starts[i + 1] - sweep_starts[i] for i in range(33)]
    for gender_id, gender_cn in GENDERS:
        folder = f"{gender_id}_sword_sweep"
        dst_dir = CHAR_ROOT / folder
        dst_dir.mkdir(parents=True, exist_ok=True)
        for old in dst_dir.glob("sweep_*.png"):
            old.unlink()
        ext: list[str] = []
        anims: list[str] = []
        next_id = 1
        for dir_id, dir_cn in DIRS4:
            bdir = src / gender_cn / "Q_拔劍橫掃_33幀" / dir_cn / "body"
            frame_entries: list[str] = []
            for i in range(33):
                p = bdir / f"{i + 1:02d}.png"
                name = f"sweep_{dir_id}_{i}.png"
                resize_clean(_load_master(p, (640, 576)), OUT_W, OUT_H).save(dst_dir / name, "PNG")
                ext.append(f'[ext_resource type="Texture2D" path="res://assets/characters/v2/warrior/{folder}/{name}" id="{next_id}"]')
                frame_entries.append(f'{{"duration": {frame_ms[i] / 10.0:.1f}, "texture": ExtResource("{next_id}")}}')
                next_id += 1
            anims.append(f'{{"frames": [{", ".join(frame_entries)}], "loop": false, "name": &"sweep_{dir_id}", "speed": 100.0}}')
        tres = f'[gd_resource type="SpriteFrames" load_steps={next_id} format=3]\n\n'
        tres += "\n".join(ext) + "\n\n[resource]\nanimations = [\n" + ",\n".join(anims) + "\n]\n"
        (dst_dir / "sprite_frames.tres").write_text(tres, encoding="utf-8", newline="\n")
        print(f"Imported warrior/{folder} ({next_id - 1} textures, 4 dirs x 33 continuous frames)")


def import_whirl_body(src: Path) -> None:
    for gender_id, gender_cn in GENDERS:
        folder = f"{gender_id}_sword_whirl"
        dst_dir = CHAR_ROOT / folder
        dst_dir.mkdir(parents=True, exist_ok=True)
        bdir = src / gender_cn / "W_金色旋風斬_24幀" / "S_南" / "body"
        scaled12 = [
            resize_clean(ImageOps.mirror(_load_master(bdir / f"{i + 1:02d}.png", (640, 576))), OUT_W, OUT_H)
            for i in range(12)
        ]
        entries: list[tuple[str, Image.Image]] = []
        for d8, idx12 in WHIRL_DIRS8:
            entries.append((f"whirlready_{d8}", scaled12[idx12]))
        for d8, idx12 in WHIRL_DIRS8:
            entries.append((f"whirl_{d8}", scaled12[idx12]))
        for d8, idx12 in WHIRL_DIRS8:
            entries.append((f"whirlend_{d8}", scaled12[idx12]))
        for i in range(12):
            entries.append((f"whirl12_{i}", scaled12[i]))
        ext: list[str] = []
        anims: list[str] = []
        for n, (anim, img) in enumerate(entries, 1):
            img.save(dst_dir / f"{anim}.png", "PNG")
            ext.append(f'[ext_resource type="Texture2D" path="res://assets/characters/v2/warrior/{folder}/{anim}.png" id="{n}"]')
            anims.append(f'{{"frames": [{{"duration": 1.0, "texture": ExtResource("{n}")}}], "loop": false, "name": &"{anim}", "speed": 100.0}}')
        tres = f'[gd_resource type="SpriteFrames" load_steps={len(entries) + 1} format=3]\n\n'
        tres += "\n".join(ext) + "\n\n[resource]\nanimations = [\n" + ",\n".join(anims) + "\n]\n"
        (dst_dir / "sprite_frames.tres").write_text(tres, encoding="utf-8", newline="\n")
        print(f"Imported warrior/{folder} ({len(entries)} single-frame clips incl. 12-angle spin)")


def import_warrior_vfx(src: Path) -> None:
    VFX_DIR.mkdir(parents=True, exist_ok=True)
    male_root = src / "男"
    clips: dict[str, dict] = {"SK-WAR-BASIC": {}, "SK-WAR-01": {}, "SK-WAR-02": {}}

    # 1) Basic attack 51-frame pink VFX (front for e/w/s, back for n)
    for dir_id, dir_cn in DIRS4:
        layer = "vfx_back" if dir_id == "n" else "vfx_front"
        clip_key = f"back_{dir_id}" if dir_id == "n" else f"front_{dir_id}"
        frames = [
            resize_clean(_load_master(male_root / "普通攻擊_粉紅三段連斬_51幀" / dir_cn / layer / f"{i:02d}.png", (640, 576)), VFX_W, VFX_H)
            for i in range(1, 52)
        ]
        clips["SK-WAR-BASIC"][clip_key] = _pack_vfx(VFX_DIR, f"sk_war_basic_{clip_key}", frames, VFX_W, VFX_H) | {"frame_ms": 40}

    # 2) Q sweep 33-frame blue-white VFX (front for e/w/s, back for n)
    sweep_starts = _sweep_starts_ms()
    for dir_id, dir_cn in DIRS4:
        layer = "vfx_back" if dir_id == "n" else "vfx_front"
        clip_key = f"sweep_back_{dir_id}" if dir_id == "n" else f"sweep_front_{dir_id}"
        frames = [
            resize_clean(_load_master(male_root / "Q_拔劍橫掃_33幀" / dir_cn / layer / f"{i:02d}.png", (640, 576)), VFX_W, VFX_H)
            for i in range(1, 34)
        ]
        clips["SK-WAR-02"][clip_key] = _pack_vfx(VFX_DIR, f"sk_war_02_{clip_key}", frames, VFX_W, VFX_H) | {
            "frame_ms": 13,
            "starts_ms": sweep_starts,
        }

    # 3) W whirlwind 24-frame golden VFX (mirrored to clockwise, 2x crisp, brightened for visibility on terrain)
    for layer_id, folder_name in (("gold_back", "vfx_back"), ("gold_front", "vfx_front")):
        frames = [
            _boost_gold_vfx(
                resize_clean(ImageOps.mirror(_load_master(male_root / "W_金色旋風斬_24幀" / "S_南" / folder_name / f"{i:02d}.png", (640, 576))), GOLD_W, GOLD_H)
            )
            for i in range(1, 25)
        ]
        clips["SK-WAR-01"][layer_id] = _pack_vfx(VFX_DIR, f"sk_war_01_{layer_id}", frames, GOLD_W, GOLD_H) | {"frame_ms": 40}

    OUT_VFX_JSON.write_text(
        json.dumps(
            {
                "schema_version": 1,
                "generated_by": "tools/import_warrior_actions_v2.py",
                "source": SOURCE_NOTE,
                "clips": clips,
            },
            indent=1,
            ensure_ascii=False,
        ) + "\n",
        encoding="utf-8",
        newline="\n",
    )
    total_px = 0
    for sid, sc in clips.items():
        for cname, info in sc.items():
            cols = info["cols"]
            rows = math.ceil(info["frames"] / cols)
            total_px += info["cell"][0] * cols * info["cell"][1] * rows
    print(f"Packed {sum(len(c) for c in clips.values())} warrior VFX sheets (RGBA mem = {total_px * 4 / 1048576:.2f} MB)")


def _boost_gold_vfx(im: Image.Image) -> Image.Image:
    """Boosts alpha and warm golden saturation so the inner blade arc reads clearly over terrain."""
    out = im.copy()
    px = out.load()
    w, h = out.size
    for y in range(h):
        for x in range(w):
            r, g, b, a = px[x, y]
            if a == 0:
                continue
            na = min(255, int(a * 1.45 + 24))
            nr = min(255, int(r * 1.10 + 18))
            ng = min(255, int(g * 1.04 + 10))
            nb = max(0, int(b * 0.78))
            px[x, y] = (nr, ng, nb, na)
    return out


def _warm_crit_tint(im: Image.Image) -> Image.Image:
    """Subtle golden boost for crit variant while preserving the crisp white-blue core."""
    out = im.copy()
    px = out.load()
    w, h = out.size
    for y in range(h):
        for x in range(w):
            r, g, b, a = px[x, y]
            if a == 0:
                continue
            nr = min(255, int(r * 1.12 + 12))
            ng = min(255, int(g * 1.04 + 6))
            nb = max(0, int(b * 0.90))
            px[x, y] = (nr, ng, nb, a)
    return out


def import_hit_vfx(src: Path) -> None:
    HIT_DIR.mkdir(parents=True, exist_ok=True)
    hit_root = src / "怪物受擊特效_12幀"
    clips: dict[str, dict] = {}
    for variant, subdir in (("default", "default"), ("flipped", "flipped")):
        frames = [
            resize_clean(_load_master(hit_root / subdir / f"{i:02d}.png", (400, 400)), HIT_SIZE, HIT_SIZE)
            for i in range(1, 13)
        ]
        norm_key = "normal" if variant == "default" else "normal_flipped"
        crit_key = "crit" if variant == "default" else "crit_flipped"
        norm_meta = _pack_vfx(HIT_DIR, norm_key, frames, HIT_SIZE, HIT_SIZE)
        crit_frames = [_warm_crit_tint(f) for f in frames]
        crit_meta = _pack_vfx(HIT_DIR, crit_key, crit_frames, HIT_SIZE, HIT_SIZE)
        clips[norm_key] = {
            "frames": norm_meta["frames"],
            "cols": norm_meta["cols"],
            "cell": norm_meta["cell"],
            "origin": norm_meta["origin"],
            "frame_ms": HIT_FRAME_MS,
            "canvas": HIT_SIZE,
            "sheet": f"res://assets/vfx/hit/{norm_key}.png",
        }
        clips[crit_key] = {
            "frames": crit_meta["frames"],
            "cols": crit_meta["cols"],
            "cell": crit_meta["cell"],
            "origin": crit_meta["origin"],
            "frame_ms": HIT_FRAME_MS,
            "canvas": HIT_SIZE,
            "sheet": f"res://assets/vfx/hit/{crit_key}.png",
        }
    OUT_HIT_JSON.write_text(
        json.dumps(
            {
                "schema_version": 1,
                "generated_by": "tools/import_warrior_actions_v2.py",
                "source": f"{SOURCE_NOTE}/怪物受擊特效_12幀",
                "clips": clips,
            },
            indent=1,
            ensure_ascii=False,
        ) + "\n",
        encoding="utf-8",
        newline="\n",
    )
    print(f"Packed {len(clips)} hit spark sheets (12 frames x {HIT_FRAME_MS} ms)")


def main() -> None:
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument("--src", default=DEFAULT_SRC, help="Path to 劍士動作修正版_v2 (relative to NEWFOUND_ART_ROOT or absolute)")
    ap.add_argument("--male-combo-project", type=Path, help="Only import the male swordsman Godot attack sheets")
    args = ap.parse_args()
    if args.male_combo_project:
        import_combo_body(args.male_combo_project, args.male_combo_project)
        return
    src = art_dir(args.src)
    import_combo_body(src)
    import_sweep_body(src)
    import_whirl_body(src)
    import_warrior_vfx(src)
    import_hit_vfx(src)
    print("IMPORT_WARRIOR_ACTIONS_V2_OK")


if __name__ == "__main__":
    main()
