"""Import an "armed" animation set (weapon drawn into the body art) for a V2 job.

WP-004: unarmed jobs (ninja, ...) punch with empty fists. An armed set replaces
walk / jump / attack / idle with frames where the character holds the weapon,
so no floating overlay is needed. Death reuses the unarmed frames unless the
delivery has armed death art (``--motion die=<folder>``, WP-006).

WP-005: an art delivery may contain only some motions with the weapon (e.g. the
swordsman only has the 8-direction sword swing 揮劍). Motions without armed art
fall back to the job's normal frames (``<gender>/<motion>_<dir>_<f>.png``), and
idle can be held on one frame of another motion (``--idle-from jump:0``;
``--idle-from-attack N`` is the same as ``--idle-from attack:N``).

Source layouts (Codex art library, 640x576 masters):
    set-first   : <src_root>/<prefix><motion_cn>/<男|女>/<DIR>/01..06.png   (ninja 短劍待機/短劍走路/...)
    gender-first: <src_root>/<男|女>/<motion_cn>/<DIR>/01..06.png          (劍士/動作/男/揮劍/...)
Output:
    assets/characters/v2/<job>/<gender>_<set>/{idle,walk,jump,attack}_<dir>_<f>.png  (armed motions only)
    assets/characters/v2/<job>/<gender>_<set>/sprite_frames.tres

WP-008: one skill's own body clip (e.g. the swordsman's 橫掃) is imported with ``--clip ID``.
Source: <src_root>/<男|女>/<DIR>/01..NN.png, or <src_root>/<男|女>/<FOLDER>/<DIR>/01..NN.png with
``--clip-folder FOLDER`` (as many frames as the delivery has). It gets a folder
of its own, <gender>_<set>_<clip>/, whose sprite_frames.tres only holds <clip>_<dir>, so importing it again
never touches the walk / jump / attack / idle / die art. The game merges it into the armed set
through ``skill_frames`` in data/config/weapon_hold_styles.json.

Frames are scaled with their whole canvas, so the boots stay where the master puts them
(y about 508-510). Never crop or align to the lowest pixel: a lowered sword tip can be below the boots.

<src_root> is a folder of the art library (tools/art_paths.py) or an absolute path.

Usage:
    python tools/import_armed_sets.py <src_root> [job] [set] [set_cn]                    (ninja-style, all 4 motions)
    python tools/import_armed_sets.py <src_root> <job> <set> --layout gender-first \\
        --motion attack=揮劍 --attack-durations 12,14,10,7,10,27 --idle-from-attack 0
    e.g. python tools/import_armed_sets.py "角色/職業角色/忍者/1_現用" ninja dagger --layout gender-first \\
             --motion walk=動作/走路 --motion jump=動作/跳躍 --motion attack=動作/揮砍 --motion idle=動作/待機
         python tools/import_armed_sets.py "角色/職業角色/劍士/動作" warrior sword \\
             --layout gender-first --motion attack=揮劍 --attack-durations 12,14,10,7,10,27 --idle-from-attack 0
         python tools/import_armed_sets.py "素材盤點/劍士橫掃_八方向_2026-12-13" warrior sword \\
             --clip sweep --durations sweep=6,6,4,4,5,5
         python tools/import_armed_sets.py "角色/職業角色/忍者/1_現用" ninja dagger --clip-folder 技能/Q_雙重打擊 \\
             --clip doublestrike --dirs e,w,n,s --durations doublestrike=3,3,5,4,7,4,2,2
         python tools/import_armed_sets.py "素材盤點/劍士旋風斬與震地_全方向_2026-12-13/Q" warrior sword --whirl
         python tools/import_armed_sets.py "素材盤點/劍士旋風斬與震地_全方向_2026-12-13/R/八方向" warrior sword --slam
"""

from __future__ import annotations

import argparse
import re
import sys
from pathlib import Path

from PIL import Image

sys.path.insert(0, str(Path(__file__).resolve().parent))
from art_paths import art_dir  # noqa: E402
from import_v2_jobs import DIRS, GENDERS, OUT_H, OUT_W, resize_clean  # noqa: E402

REPO_ROOT = Path(__file__).resolve().parent.parent

# (motion id, default source folder name, loop, per-frame durations at speed 100)
MOTIONS = [
    ("walk", "走路", True, [11.0, 9.0, 10.0, 11.0, 9.0, 10.0]),
    ("jump", "跳躍", False, [8.0, 12.0, 9.0, 12.0, 9.0, 15.0]),
    ("attack", "揮砍", False, [12.0, 11.0, 9.0, 7.0, 11.0, 15.0]),
    ("idle", "待機", True, [16.0, 16.0, 16.0, 16.0, 16.0, 16.0]),
    ("die", "死亡", False, [11.0, 12.0, 12.0, 11.0, 10.0, 85.0]),
]
# Motions imported when no --motion is given (ninja-style); death art is opt-in.
DEFAULT_MOTIONS = ("walk", "jump", "attack", "idle")
# Unarmed V2 idle is a single held frame (see import_v2_jobs.build_sprite_frames_tres).
SINGLE_IDLE_DURATION = 25.0


def build_tres(
    job_id: str,
    gender_id: str,
    set_id: str,
    armed: set[str],
    durations: dict[str, list[float]],
    idle_from: tuple[str, int] | None,
) -> str:
    """Builds the SpriteFrames .tres. Motions in ``armed`` use the armed folder;
    the rest point at the job's normal frames. ``idle_from`` (motion, frame) makes
    idle a single held frame of that motion."""
    ext_lines: list[str] = []
    id_map: dict[tuple[str, str, int], int] = {}
    next_id = 1

    def add(motion_id: str, dir_id: str, f: int, folder: str) -> None:
        nonlocal next_id
        rel = f"res://assets/characters/v2/{job_id}/{folder}/{motion_id}_{dir_id}_{f}.png"
        ext_lines.append(f'[ext_resource type="Texture2D" path="{rel}" id="{next_id}"]')
        id_map[(motion_id, dir_id, f)] = next_id
        next_id += 1

    armed_folder = f"{gender_id}_{set_id}"
    for motion_id, _, _, _ in MOTIONS:
        if motion_id == "idle" and "idle" not in armed:
            continue  # idle is built from another motion's frame below
        folder = armed_folder if motion_id in armed else gender_id
        for dir_id, _ in DIRS:
            for f in range(6):
                add(motion_id, dir_id, f, folder)

    anims: list[str] = []
    for motion_id, _, loop, _ in MOTIONS:
        if motion_id == "idle" and "idle" not in armed:
            # Held single-frame idle: a frame with the weapon in hand or, failing that,
            # the first jump frame like the unarmed V2 sets.
            src_motion, src_frame = idle_from if idle_from is not None else ("jump", 0)
            for dir_id, _ in DIRS:
                tex = id_map[(src_motion, dir_id, src_frame)]
                anims.append(
                    f'{{"frames": [{{"duration": {SINGLE_IDLE_DURATION:.1f}, "texture": ExtResource("{tex}")}}], "loop": true, "name": &"idle_{dir_id}", "speed": 100.0}}'
                )
            continue
        for dir_id, _ in DIRS:
            frames = ", ".join(
                f'{{"duration": {durations[motion_id][f]:.1f}, "texture": ExtResource("{id_map[(motion_id, dir_id, f)]}")}}'
                for f in range(6)
            )
            anims.append(
                f'{{"frames": [{frames}], "loop": {"true" if loop else "false"}, "name": &"{motion_id}_{dir_id}", "speed": 100.0}}'
            )

    header = f'[gd_resource type="SpriteFrames" load_steps={next_id} format=3]\n\n'
    return f"{header}" + "\n".join(ext_lines) + "\n\n[resource]\nanimations = [\n" + ",\n".join(anims) + "\n]\n"


def _resolve_clip_frame(src_root: Path, gender_cn: str, dir_cn: str, frame_idx: int) -> Path:
    nested = src_root / gender_cn / dir_cn / f"{frame_idx + 1:02d}.png"
    if nested.exists():
        return nested
    short_cn = dir_cn.partition("_")[2] or dir_cn
    flat = src_root / f"{gender_cn}{short_cn}" / f"{frame_idx + 1:02d}.png"
    if flat.exists():
        return flat
    return nested


def _clip_frame_count(src_root: Path, dirs: list[tuple[str, str]], clip_folder: str = "") -> int:
    """Frames per direction. Every gender and selected direction must hold 01..NN with no gap and the
    same NN, so a partial delivery stops the import before anything is written."""
    counts: dict[str, int] = {}
    for _, gender_cn in GENDERS:
        gender_cn += clip_folder and f"/{clip_folder}"
        for _, dir_cn in dirs:
            count = 0
            while _resolve_clip_frame(src_root, gender_cn, dir_cn, count).exists():
                count += 1
            folder = _resolve_clip_frame(src_root, gender_cn, dir_cn, 0).parent
            numbered = sorted(int(f.stem) for f in folder.glob("[0-9][0-9].png")) if folder.is_dir() else []
            if numbered != list(range(1, count + 1)):
                raise SystemExit(f"{folder}: frames {numbered} are not 01..{count:02d} without a gap")
            counts[f"{gender_cn}/{dir_cn}"] = count
    if len(set(counts.values())) > 1:
        raise SystemExit(f"{src_root}: directions differ in frame count {counts}")
    return next(iter(counts.values()), 0)


def _tres_frame_counts(tres: Path) -> dict[str, int]:
    """Frames of every animation in a sprite_frames.tres written by this tool (one animation a line)."""
    out: dict[str, int] = {}
    for line in tres.read_text(encoding="utf-8").splitlines():
        m = re.search(r'"name": &"([^"]+)"', line)
        if m:
            out[m.group(1)] = line.count('"texture"')
    return out


def import_clip(
    src_root: Path,
    job_id: str,
    set_id: str,
    clip_id: str,
    durations: list[float] | None,
    out_root: Path,
    only_dirs: list[tuple[str, str]] | None = None,
    clip_folder: str = "",
) -> int:
    """Imports a skill clip into its own folder. When ``durations`` is given, writes sprite_frames.tres
    for the selected directions (all 8 by default, or ``only_dirs`` for a 4-direction clip). When
    ``only_dirs`` is given without ``durations``, replaces only those PNGs and keeps sprite_frames.tres."""
    selected_dirs = only_dirs if only_dirs is not None else list(DIRS)
    count = _clip_frame_count(src_root, selected_dirs, clip_folder)
    if count == 0:
        raise FileNotFoundError(f"No clip frames under {src_root}")
    if durations is not None and len(durations) != count:
        raise SystemExit(f"{src_root} has {count} frames per direction but --durations gives {len(durations)}")
    sources: dict[str, list[tuple[Path, str]]] = {}
    for gender_id, gender_cn in GENDERS:
        gender_cn += clip_folder and f"/{clip_folder}"
        sources[gender_id] = [
            (_resolve_clip_frame(src_root, gender_cn, dir_cn, f), f"{clip_id}_{dir_id}_{f}.png")
            for dir_id, dir_cn in selected_dirs
            for f in range(count)
        ]
    missing = [str(src) for items in sources.values() for src, _ in items if not src.exists()]
    if missing:
        raise FileNotFoundError("Missing clip frames:\n" + "\n".join(missing))
    if durations is None:
        missing_tres = [
            str(out_root / job_id / f"{gender_id}_{set_id}_{clip_id}" / "sprite_frames.tres")
            for gender_id, _ in GENDERS
            if not (out_root / job_id / f"{gender_id}_{set_id}_{clip_id}" / "sprite_frames.tres").is_file()
        ]
        if missing_tres:
            raise FileNotFoundError("Partial --dirs update requires existing sprite_frames.tres:\n" + "\n".join(missing_tres))
        for gender_id, _ in GENDERS:
            tres = out_root / job_id / f"{gender_id}_{set_id}_{clip_id}" / "sprite_frames.tres"
            have = _tres_frame_counts(tres)
            wrong = {f"{clip_id}_{d}": have.get(f"{clip_id}_{d}") for d, _ in selected_dirs if have.get(f"{clip_id}_{d}") != count}
            if wrong:
                raise SystemExit(f"{tres}: {wrong} frames, the delivery has {count}; import with --durations instead")
    for items in sources.values():
        for src, _ in items:
            with Image.open(src) as im:
                if im.size != (640, 576):
                    raise SystemExit(f"{src}: expected a 640x576 master, got {im.size}")
    total = 0
    for gender_id, items in sources.items():
        folder = f"{gender_id}_{set_id}_{clip_id}"
        dst_dir = out_root / job_id / folder
        dst_dir.mkdir(parents=True, exist_ok=True)
        ext: list[str] = []
        for n, (src, name) in enumerate(items, 1):
            with Image.open(src) as im:
                resize_clean(im, OUT_W, OUT_H).save(dst_dir / name, "PNG")
            ext.append(f'[ext_resource type="Texture2D" path="res://assets/characters/v2/{job_id}/{folder}/{name}" id="{n}"]')
            total += 1
        if durations is not None:
            anims: list[str] = []
            for d, (dir_id, _) in enumerate(selected_dirs):
                frames = ", ".join(f'{{"duration": {durations[f]:.1f}, "texture": ExtResource("{d * count + f + 1}")}}' for f in range(count))
                anims.append(f'{{"frames": [{frames}], "loop": false, "name": &"{clip_id}_{dir_id}", "speed": 100.0}}')
            tres = f'[gd_resource type="SpriteFrames" load_steps={len(items) + 1} format=3]\n\n'
            tres += "\n".join(ext) + "\n\n[resource]\nanimations = [\n" + ",\n".join(anims) + "\n]\n"
            (dst_dir / "sprite_frames.tres").write_text(tres, encoding="utf-8")
            print(f"Imported {job_id}/{folder} (dirs: {','.join(d for d, _ in selected_dirs)})")
        else:
            print(f"Updated {job_id}/{folder} PNGs (dirs: {','.join(d for d, _ in selected_dirs)})")
    return total


# Frames 02-09 of a spin delivery turn counter-clockwise on screen, like SPIN_DIRS in skill_executor.gd.
WHIRL_DIRS = ("s", "se", "e", "ne", "n", "nw", "w", "sw")


def import_whirl(src_root: Path, job_id: str, set_id: str, out_root: Path) -> int:
    """Imports the held spin: <src_root>/<男|女>/<DIR>/01 = wind-up and 10 = finish of that direction,
    S_南/02-09 = the one turn every direction shares. Returns the number of frames."""
    total = 0
    for gender_id, gender_cn in GENDERS:
        src = src_root / gender_cn
        dirs_cn = dict(DIRS)
        frames = [(f"whirlready_{d}", src / dirs_cn[d] / "01.png") for d in WHIRL_DIRS]
        frames += [(f"whirl_{d}", src / dirs_cn["s"] / f"{i + 2:02d}.png") for i, d in enumerate(WHIRL_DIRS)]
        frames += [(f"whirlend_{d}", src / dirs_cn[d] / "10.png") for d in WHIRL_DIRS]
        missing = [str(p) for _, p in frames if not p.exists()]
        if missing:
            raise FileNotFoundError("Missing spin frames:\n" + "\n".join(missing))
        folder = f"{gender_id}_{set_id}_whirl"
        write_single_frame_clips(frames, out_root / job_id / folder, f"{job_id}/{folder}")
        total += len(frames)
    return total


# Ground slam: picture shown and time in 1/100 s of every step; the fist lands with picture 5.
SLAM_STEPS = ((1, 18), (2, 18), (3, 18), (2, 18), (3, 18), (4, 10), (5, 6), (6, 18), (7, 7), (8, 8), (9, 7))


def import_slam(src_root: Path, job_id: str, set_id: str, out_root: Path) -> int:
    """Imports the ground slam: <src_root>/<男|女>/<DIR>/01..09.png. Returns the number of frames."""
    total = 0
    for gender_id, gender_cn in GENDERS:
        folder = f"{gender_id}_{set_id}_slam"
        dst_dir = out_root / job_id / folder
        dst_dir.mkdir(parents=True, exist_ok=True)
        ext: list[str] = []
        anims: list[str] = []
        for d, (dir_id, dir_cn) in enumerate(DIRS):
            for f in range(1, 10):
                path = src_root / gender_cn / dir_cn / f"{f:02d}.png"
                with Image.open(path) as im:
                    if im.size != (640, 576):
                        raise SystemExit(f"{path}: expected a 640x576 master, got {im.size}")
                    resize_clean(im, OUT_W, OUT_H).save(dst_dir / f"slam_{dir_id}_{f}.png", "PNG")
                ext.append(f'[ext_resource type="Texture2D" path="res://assets/characters/v2/{job_id}/{folder}/slam_{dir_id}_{f}.png" id="{d * 9 + f}"]')
                total += 1
            frames = ", ".join(f'{{"duration": {t:.1f}, "texture": ExtResource("{d * 9 + f}")}}' for f, t in SLAM_STEPS)
            anims.append(f'{{"frames": [{frames}], "loop": false, "name": &"slam_{dir_id}", "speed": 100.0}}')
        tres = f'[gd_resource type="SpriteFrames" load_steps={len(ext) + 1} format=3]\n\n'
        tres += "\n".join(ext) + "\n\n[resource]\nanimations = [\n" + ",\n".join(anims) + "\n]\n"
        (dst_dir / "sprite_frames.tres").write_text(tres, encoding="utf-8")
        print(f"Imported {job_id}/{folder}")
    return total


def write_single_frame_clips(frames: list[tuple[str, Path]], dst_dir: Path, rel: str) -> None:
    """One animation of one picture per (name, master), with the sprite_frames.tres that holds them."""
    dst_dir.mkdir(parents=True, exist_ok=True)
    ext: list[str] = []
    anims: list[str] = []
    for n, (anim, path) in enumerate(frames, 1):
        with Image.open(path) as im:
            if im.size != (640, 576):
                raise SystemExit(f"{path}: expected a 640x576 master, got {im.size}")
            resize_clean(im, OUT_W, OUT_H).save(dst_dir / f"{anim}.png", "PNG")
        ext.append(f'[ext_resource type="Texture2D" path="res://assets/characters/v2/{rel}/{anim}.png" id="{n}"]')
        anims.append(f'{{"frames": [{{"duration": 1.0, "texture": ExtResource("{n}")}}], "loop": false, "name": &"{anim}", "speed": 100.0}}')
    tres = f'[gd_resource type="SpriteFrames" load_steps={len(frames) + 1} format=3]\n\n'
    tres += "\n".join(ext) + "\n\n[resource]\nanimations = [\n" + ",\n".join(anims) + "\n]\n"
    (dst_dir / "sprite_frames.tres").write_text(tres, encoding="utf-8")
    print(f"Imported {rel}")


def _parse_durations(text: str, count: int | None = 6) -> list[float]:
    vals = [float(v) for v in text.split(",") if v.strip() != ""]
    if not vals or (count is not None and len(vals) != count):
        raise SystemExit(f"Expected {count or 'some'} comma-separated durations, got: {text}")
    return vals


def _parse_idle_from(text: str) -> tuple[str, int]:
    motion_id, _, frame = text.partition(":")
    if not frame.isdigit() or int(frame) > 5:
        raise SystemExit(f"Bad --idle-from '{text}' (expected MOTION:FRAME with frame 0-5)")
    return motion_id, int(frame)


def main() -> None:
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument("src_root", type=art_dir)
    ap.add_argument("job", nargs="?", default="ninja")
    ap.add_argument("set", nargs="?", default="dagger")
    ap.add_argument("set_cn", nargs="?", default="短劍", help="set-first layout: folder prefix (e.g. 短劍)")
    ap.add_argument("--layout", choices=["set-first", "gender-first"], default="set-first")
    ap.add_argument(
        "--motion",
        action="append",
        default=[],
        metavar="ID=FOLDER",
        help="armed motion and its source folder name; repeatable. Default: all 4 motions (ninja-style).",
    )
    ap.add_argument("--attack-durations", default="", help="6 comma-separated attack frame durations")
    ap.add_argument(
        "--durations",
        action="append",
        default=[],
        metavar="ID=D1,..,D6",
        help="6 comma-separated frame durations (1 = 10 ms) for one motion; repeatable",
    )
    ap.add_argument("--idle-from-attack", type=int, default=None, help="same as --idle-from attack:N")
    ap.add_argument("--idle-from", default="", metavar="MOTION:FRAME", help="hold this armed frame (0-5) as idle, e.g. jump:0")
    ap.add_argument("--clip", default="", metavar="ID", help="import one skill clip (e.g. sweep) into its own folder; needs --durations ID=... (one per frame) unless --dirs does a PNG-only update")
    ap.add_argument("--clip-folder", default="", metavar="FOLDER", help="with --clip only, the clip's folder inside <男|女> (e.g. 技能/Q_雙重打擊)")
    ap.add_argument("--dirs", default="", metavar="D1,D2,...", help="with --clip only, select specific directions (e.g. e,w,s,n)")
    ap.add_argument("--whirl", action="store_true", help="import a held spin (<男|女>/<DIR>/01..10.png)")
    ap.add_argument("--slam", action="store_true", help="import a ground slam (<男|女>/<DIR>/01..09.png)")
    ap.add_argument("--out-root", type=Path, default=REPO_ROOT / "assets" / "characters" / "v2")
    args = ap.parse_args()

    motion_ids = [m[0] for m in MOTIONS]
    if args.dirs and (not args.clip or args.whirl or args.slam):
        raise SystemExit("--dirs requires --clip and cannot be combined with --whirl or --slam")
    if args.clip_folder and not args.clip:
        raise SystemExit("--clip-folder requires --clip")
    if sum(bool(x) for x in (args.whirl, args.slam, args.clip)) > 1:
        raise SystemExit("--whirl, --slam and --clip are mutually exclusive")
    if args.whirl:
        print(f"DONE: {import_whirl(args.src_root, args.job, args.set, args.out_root)} PNG frames")
        return
    if args.slam:
        print(f"DONE: {import_slam(args.src_root, args.job, args.set, args.out_root)} PNG frames")
        return
    if args.clip:
        only_dirs: list[tuple[str, str]] | None = None
        if args.dirs:
            dir_lookup = dict(DIRS)
            parsed_dirs = [d.strip().lower() for d in args.dirs.split(",") if d.strip() != ""]
            bad_dirs = [d for d in parsed_dirs if d not in dir_lookup]
            if not parsed_dirs or bad_dirs:
                raise SystemExit(f"Bad --dirs '{args.dirs}' (valid: {sorted(dir_lookup)})")
            seen: set[str] = set()
            only_dirs = []
            for d in parsed_dirs:
                if d not in seen:
                    seen.add(d)
                    only_dirs.append((d, dir_lookup[d]))
        clip_durations = [s.partition("=")[2] for s in args.durations if s.startswith(args.clip + "=")]
        if not args.clip.isalpha() or args.clip in motion_ids or args.motion:
            raise SystemExit(f"--clip needs a new name (not {motion_ids}) and no --motion")
        if args.durations:
            if len(args.durations) != 1 or len(clip_durations) != 1:
                raise SystemExit(f"--clip needs exactly one --durations {args.clip}=D1,..,Dn")
            dur: list[float] | None = _parse_durations(clip_durations[0], None)
        elif only_dirs is not None:
            dur = None
        else:
            raise SystemExit(f"--clip needs --durations {args.clip}=D1,..,Dn (or --dirs for a PNG-only update)")
        total = import_clip(args.src_root, args.job, args.set, args.clip, dur, args.out_root, only_dirs, args.clip_folder)
        print(f"DONE: {total} PNG frames")
        return
    if args.motion:
        folders: dict[str, str] = {}
        for spec in args.motion:
            mid, _, folder = spec.partition("=")
            if mid not in motion_ids or folder == "":
                raise SystemExit(f"Bad --motion '{spec}' (ids: {motion_ids})")
            folders[mid] = folder
    else:
        folders = {mid: (args.set_cn + cn if args.layout == "set-first" else cn) for mid, cn, _, _ in MOTIONS if mid in DEFAULT_MOTIONS}
    if args.idle_from_attack is not None:
        args.idle_from = args.idle_from or f"attack:{args.idle_from_attack}"
    idle_from = _parse_idle_from(args.idle_from) if args.idle_from else None
    if idle_from is not None and ("idle" in folders or idle_from[0] not in folders):
        raise SystemExit("--idle-from needs an armed source motion and no armed idle motion")
    durations = {mid: list(d) for mid, _, _, d in MOTIONS}
    if args.attack_durations:
        durations["attack"] = _parse_durations(args.attack_durations)
    for spec in args.durations:
        mid, _, vals = spec.partition("=")
        if mid not in motion_ids:
            raise SystemExit(f"Bad --durations '{spec}' (ids: {motion_ids})")
        durations[mid] = _parse_durations(vals)

    total = 0
    for gender_id, gender_cn in GENDERS:
        dst_dir = args.out_root / args.job / f"{gender_id}_{args.set}"
        dst_dir.mkdir(parents=True, exist_ok=True)
        for motion_id, folder in folders.items():
            for dir_id, dir_cn in DIRS:
                for f in range(6):
                    if args.layout == "set-first":
                        src = args.src_root / folder / gender_cn / dir_cn / f"{f + 1:02d}.png"
                    else:
                        src = args.src_root / gender_cn / folder / dir_cn / f"{f + 1:02d}.png"
                    if not src.exists():
                        raise FileNotFoundError(f"Missing armed frame: {src}")
                    with Image.open(src) as im:
                        resize_clean(im, OUT_W, OUT_H).save(dst_dir / f"{motion_id}_{dir_id}_{f}.png", "PNG")
                    total += 1
        tres = build_tres(args.job, gender_id, args.set, set(folders), durations, idle_from)
        (dst_dir / "sprite_frames.tres").write_text(tres, encoding="utf-8")
        print(f"Imported {args.job}/{gender_id}_{args.set} (armed: {', '.join(folders)})")
    print(f"DONE: {total} PNG frames")


if __name__ == "__main__":
    main()
