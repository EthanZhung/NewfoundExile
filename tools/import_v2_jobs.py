"""Import V2 8-direction male/female job animations into Godot assets/characters/v2."""

from __future__ import annotations

import sys
from pathlib import Path
from PIL import Image

sys.path.insert(0, str(Path(__file__).resolve().parent))
from art_paths import art_dir, art_root  # noqa: E402

LIBRARY = "角色/職業角色"
OUT_ROOT = Path(__file__).resolve().parent.parent / "assets" / "characters" / "v2"

OUT_W = 110
OUT_H = 99

JOBS = [
    ("warrior", "劍士"),  # WP-005: the art library folder (and display name) is 劍士; job id stays "warrior"
    ("ninja", "忍者"),
    ("lancer", "槍騎兵"),
    ("mechanist", "機械師"),
    ("druid", "德魯伊"),
    ("mage", "魔法師"),
]

GENDERS = [
    ("male", "男"),
    ("female", "女"),
]

MOTIONS = [
    ("walk", "走路", True, [11.0, 9.0, 10.0, 11.0, 9.0, 10.0]),
    ("jump", "跳躍", False, [8.0, 12.0, 9.0, 12.0, 9.0, 15.0]),
    ("attack", "攻擊", False, [12.0, 11.0, 9.0, 7.0, 11.0, 15.0]),
    ("die", "死亡", False, [11.0, 12.0, 12.0, 11.0, 10.0, 85.0]),
]

DIRS = [
    ("s", "S_南"),
    ("se", "SE_東南"),
    ("e", "E_東"),
    ("ne", "NE_東北"),
    ("n", "N_北"),
    ("nw", "NW_西北"),
    ("w", "W_西"),
    ("sw", "SW_西南"),
]


def resize_clean(src: Image.Image, dst_w: int, dst_h: int) -> Image.Image:
    rgba = src.convert("RGBA")
    premul = rgba.convert("RGBa")
    resized = premul.resize((dst_w, dst_h), Image.Resampling.LANCZOS).convert("RGBA")
    r, g, b, a = resized.split()
    a = a.point(lambda v: 0 if v < 20 else (255 if v > 235 else v))
    mask = a.point(lambda v: 255 if v > 0 else 0)
    out = Image.new("RGBA", (dst_w, dst_h), (0, 0, 0, 0))
    out.paste(Image.merge("RGBA", (r, g, b, a)), (0, 0), mask)
    return out


def build_sprite_frames_tres(job_id: str, gender_id: str) -> str:
    ext_lines: list[str] = []
    id_map: dict[tuple[str, str, int], int] = {}
    next_id = 1
    for motion_id, _, _, _ in MOTIONS:
        for dir_id, _ in DIRS:
            for f in range(6):
                rel = f"res://assets/characters/v2/{job_id}/{gender_id}/{motion_id}_{dir_id}_{f}.png"
                ext_lines.append(f'[ext_resource type="Texture2D" path="{rel}" id="{next_id}"]')
                id_map[(motion_id, dir_id, f)] = next_id
                next_id += 1

    anim_lines: list[str] = []
    for motion_id, _, loop, durations in MOTIONS:
        loop_str = "true" if loop else "false"
        for dir_id, _ in DIRS:
            frames = ", ".join(
                f'{{"duration": {durations[f]:.1f}, "texture": ExtResource("{id_map[(motion_id, dir_id, f)]}")}}'
                for f in range(6)
            )
            anim_lines.append(
                f'{{"frames": [{frames}], "loop": {loop_str}, "name": &"{motion_id}_{dir_id}", "speed": 100.0}}'
            )

    for dir_id, _ in DIRS:
        idle_tex_id = id_map[("jump", dir_id, 0)]
        anim_lines.append(
            f'{{"frames": [{{"duration": 25.0, "texture": ExtResource("{idle_tex_id}")}}], "loop": true, "name": &"idle_{dir_id}", "speed": 100.0}}'
        )

    header = f'[gd_resource type="SpriteFrames" load_steps={next_id} format=3]\n\n'
    ext_block = "\n".join(ext_lines)
    anim_block = ",\n".join(anim_lines)
    return f"{header}{ext_block}\n\n[resource]\nanimations = [\n{anim_block}\n]\n"


# What this tool may take from the library. The other jobs hold a weapon there, so their pictures would arm the
# empty-handed sets; import_armed_sets.py and the job's own importer read them. With --src nothing is refused.
FROM_LIBRARY = {"mage": ("walk", "jump", "attack", "die"), "ninja": ("die",)}


def motion_dir(job_dir: Path, gender_cn: str, motion_cn: str) -> Path:
    """Jobs sorted into 1_現用, 2_製作中 ... (DEC-428) keep their motions in 1_現用/<男|女>/動作."""
    if (job_dir / "1_現用").is_dir():
        return job_dir / "1_現用" / gender_cn / "動作" / motion_cn
    return job_dir / "動作" / gender_cn / motion_cn


def main() -> None:
    """Usage: python tools/import_v2_jobs.py [--src <職業角色 root>] [--out <assets/characters/v2>] [--motion ID] [job ...]

    --src defaults to 角色/職業角色 in the art library (tools/art_paths.py).
    --motion replaces the pictures of one motion only (walk, jump, attack or die); sprite_frames.tres stays the same.
    """
    src_root, out_root, only = LIBRARY, OUT_ROOT, ""
    argv = sys.argv[1:]
    while argv and argv[0] in ("--src", "--out", "--motion"):
        if len(argv) < 2:
            raise SystemExit(main.__doc__)
        if argv[0] == "--src":
            src_root = argv[1]
        elif argv[0] == "--motion":
            only = argv[1]
        else:
            out_root = Path(argv[1])
        argv = argv[2:]
    motions = [m for m in MOTIONS if only in ("", m[0])]
    if not motions:
        raise SystemExit(f"Bad --motion '{only}' (ids: {[m[0] for m in MOTIONS]})")
    requested = set(argv)
    jobs_to_run = [j for j in JOBS if not requested or j[0] in requested]
    if not jobs_to_run:
        raise SystemExit(f"No matching jobs for: {sorted(requested)}")
    from_library = art_dir(src_root).resolve() == (art_root() / LIBRARY).resolve()
    for job_id, _ in jobs_to_run:
        allowed = FROM_LIBRARY.get(job_id, ())
        if from_library and not {m[0] for m in motions} <= set(allowed):
            raise SystemExit(f"Nothing was imported. {job_id} takes only these motions from the library: {', '.join(allowed) or 'none'}. Name the jobs to import, see --motion")
    src_root = art_dir(src_root)
    missing = [
        folder
        for _, job_cn in jobs_to_run
        for _, gender_cn in GENDERS
        for _, motion_cn, _, _ in motions
        if not (folder := motion_dir(src_root / job_cn, gender_cn, motion_cn)).is_dir()
    ]
    if missing:  # stop before the first write, so a job is never half replaced
        raise SystemExit("Nothing was imported. Missing art folders:\n" + "\n".join(map(str, missing)))
    total_pngs = 0
    for job_id, job_cn in jobs_to_run:
        for gender_id, gender_cn in GENDERS:
            dst_dir = out_root / job_id / gender_id
            dst_dir.mkdir(parents=True, exist_ok=True)
            for motion_id, motion_cn, _, _ in motions:
                for dir_id, dir_cn in DIRS:
                    for f in range(6):
                        src_path = motion_dir(src_root / job_cn, gender_cn, motion_cn) / dir_cn / f"{f + 1:02d}.png"
                        if not src_path.exists():
                            raise FileNotFoundError(f"Missing sprite frame: {src_path}")
                        dst_path = dst_dir / f"{motion_id}_{dir_id}_{f}.png"
                        with Image.open(src_path) as im:
                            out = resize_clean(im, OUT_W, OUT_H)
                            out.save(dst_path, "PNG")
                        total_pngs += 1
            if only:
                continue
            tres_path = dst_dir / "sprite_frames.tres"
            tres_path.write_text(build_sprite_frames_tres(job_id, gender_id), encoding="utf-8")
            print(f"Imported {job_id}/{gender_id} (192 png + sprite_frames.tres)")
    print(f"DONE: Imported {total_pngs} PNG frames across {len(jobs_to_run) * len(GENDERS)} sets.")


if __name__ == "__main__":
    main()
