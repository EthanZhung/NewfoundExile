"""Make 2x (220x198) frames of the characters from the art library masters (HD-CHAR-01, DEC-386).

Every master of a job is scaled to the 110x99 of the game, as it is and mirrored, and compared with the
frames in assets/characters/v2/. Only a master that gives a frame pixel for pixel is used for it, so a
wrong pairing is impossible and no folder names are needed here. That master is then written at
220x198 to <out>/<job>/<set>/<frame>.png. tools/pack_hd_character.gd turns that folder into
assets/characters/v2_hd/. Frames without a master are listed; their set keeps the normal pictures,
or with --models they are redrawn at 2x by AI from the normal frame (see tools/upscale_map.py).

The bare-handed walk / jump / attack of most jobs were made from art that is no longer in the library.
The druid's motions and casts are sheets: tools/import_druid_skills.py makes them again at twice the size.

Usage:
    python tools/import_hd_character.py <out folder outside the project> [--src <職業角色 folder>] [--only <job> ...]
                                        [--models <model folder>] [--druid male|female]
    godot --headless --path . --script res://tools/pack_hd_character.gd -- --src=<out folder>
"""

from __future__ import annotations

import argparse
import hashlib
import os
import sys
from concurrent.futures import ProcessPoolExecutor
from pathlib import Path

import numpy as np
from PIL import Image, ImageOps

sys.path.insert(0, str(Path(__file__).resolve().parent))
from art_paths import art_dir  # noqa: E402
from import_v2_jobs import OUT_H, OUT_W, resize_clean  # noqa: E402

GAME = Path(__file__).resolve().parent.parent / "assets" / "characters" / "v2"
JOBS = {"warrior": "劍士", "ninja": "忍者", "lancer": "槍騎兵", "mechanist": "機械師", "mage": "魔法師", "novice": "初心者", "druid": "德魯伊"}
MASTER = (640, 576)
SCALE = 2
COMBO = "9_封存/2026-12-20_劍士動作修正版_v2/男/swordsman-godot-project/assets/attack_%s.png"
# The same drawings, saved with slightly different edges: paired by name instead of by pixels.
BY_NAME = {"novice": ("die", "1_現用/%s/動作/死亡")}


def digest(im: Image.Image) -> str:
    return hashlib.md5(im.convert("RGBA").tobytes()).hexdigest()


def draw_matches(job: tuple[str, dict[str, list[str]], str]) -> int:
    """Writes the 2x picture of every game frame that this master gives."""
    path, frames, out = job
    with Image.open(path) as im:
        if im.size != MASTER:
            return 0
        im = im.convert("RGBA")
    found = 0
    for master in (im, ImageOps.mirror(im)):
        for name in frames.get(digest(resize_clean(master, OUT_W, OUT_H)), ()):
            save(resize_clean(master, OUT_W * SCALE, OUT_H * SCALE), Path(out) / name)
            found += 1
    return found


def save(im: Image.Image, path: Path) -> None:
    path.parent.mkdir(parents=True, exist_ok=True)
    im.save(path)


def import_combo(src: Path, out: Path) -> None:
    """The male triple slash: a 9-column sheet of 384x384 cells per direction, 110x110 in the game."""
    for d, name in (("e", "east"), ("w", "west"), ("n", "north"), ("s", "south")):
        sheet = Image.open(src / (COMBO % name)).convert("RGBA")
        for i in range(51):
            x, y = (i % 9) * 384, (i // 9) * 384
            cell = sheet.crop((x, y, x + 384, y + 384))
            rel = f"warrior/male_sword_combo/combo_{d}_{i}.png"
            for k in (1, SCALE):
                frame = Image.new("RGBA", (110 * k, 110 * k))
                frame.paste(cell.resize((106 * k, 106 * k), Image.Resampling.LANCZOS), (2 * k, 0))
                if k == 1 and digest(frame) != digest(Image.open(GAME / rel)):
                    raise SystemExit(f"{rel} was not made from that master")
            save(frame, out / rel)


def import_by_name(job: str, src: Path, out: Path) -> None:
    motion, folder = BY_NAME[job]
    for gender, title in (("male", "男"), ("female", "女")):
        for frame in sorted((GAME / job / gender).glob(f"{motion}_*.png")):
            _, d, i = frame.stem.split("_")
            master = next((src / (folder % title)).glob(f"{d.upper()}_*/{int(i) + 1:02d}.png"))
            im = Image.open(master).convert("RGBA")
            gap = np.abs(np.asarray(resize_clean(im, OUT_W, OUT_H)).astype(int) - np.asarray(Image.open(frame).convert("RGBA")).astype(int))
            if gap.mean() > 2:
                raise SystemExit(f"{job}/{gender}/{frame.name} does not look like {master}")
            save(resize_clean(im, OUT_W * SCALE, OUT_H * SCALE), out / job / gender / frame.name)


def redraw_missing(missing: list[Path], out: Path, models: Path) -> None:
    from import_hd_monsters import redraw
    from upscale_map import load_model

    net, done = load_model(models), {}
    for p in missing:
        im = Image.open(p).convert("RGBA")
        key = digest(im)
        if key not in done:  # most west frames are the mirror of an east one
            done[key] = Image.fromarray(redraw(net, np.array(im)))
            done[digest(ImageOps.mirror(im))] = ImageOps.mirror(done[key])
        save(done[key], out / p.relative_to(GAME))


def import_druid_sheets(out: Path, figures: list[str]) -> None:
    """Her jump comes from the single frames, so those have to be complete first."""
    import import_druid_skills as druid

    druid.OUT_BODY, druid.ZOOM = out / "druid", SCALE
    for figure in figures:
        druid.import_body(figure)
        druid.import_motions(figure)


def main() -> None:
    ap = argparse.ArgumentParser()
    ap.add_argument("out", type=Path)
    ap.add_argument("--src", type=Path, default=None)
    ap.add_argument("--only", nargs="*", default=list(JOBS))
    ap.add_argument("--models", type=Path, default=None)
    ap.add_argument("--druid", nargs="*", default=["male", "female"])
    args = ap.parse_args()
    root = args.src or art_dir("角色/職業角色")
    if "druid" in args.only:
        import import_druid_skills

        import_druid_skills.check_2x(args.druid)
    for job in args.only:
        src = root / JOBS[job]
        # Sheets with several frames are not looked up here.
        game = sorted(p for p in (GAME / job).rglob("*.png") if not p.parent.name.endswith(("_motions", "_skills")) or job != "druid")
        if job == "druid":
            game = [p for p in game if p.parent.name in args.druid]
        frames: dict[str, list[str]] = {}
        for p in game:
            frames.setdefault(digest(Image.open(p)), []).append(p.relative_to(GAME).as_posix())
        masters = [os.path.join(d, f) for d, _, fs in os.walk(src) if "特效" not in d for f in fs if f.lower().endswith(".png")]
        with ProcessPoolExecutor() as pool:
            list(pool.map(draw_matches, [(m, frames, str(args.out)) for m in masters], chunksize=16))
        if job == "warrior":
            import_combo(src, args.out)
        if job in BY_NAME:
            import_by_name(job, src, args.out)
        missing = [p for p in game if not (args.out / p.relative_to(GAME)).exists()]
        print(f"{job}: {len(game) - len(missing)} of {len(game)} frames")
        for folder in sorted({p.parent.name for p in missing}):
            print(f"    {folder}: {sum(p.parent.name == folder for p in missing)} without a master")
        if missing and args.models:
            redraw_missing(missing, args.out, args.models)
        if job == "druid":
            import_druid_sheets(args.out, args.druid)


if __name__ == "__main__":
    main()
