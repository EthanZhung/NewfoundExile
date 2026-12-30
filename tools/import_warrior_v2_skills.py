"""Import the body and effect pictures of the Royal Swordsman's four new skills (WAR-V2-ART, DEC-426).

Source (external art library, drawn with generate2dsprite, zips unpack into one folder):
    角色/職業角色/劍士/動作/遊戲素材包_四招_2026-12-30/*.zip  (body/, fx/, manifest.json)
Output:
    assets/characters/v2/warrior/male_sword_skills/{q1,q2,w,e,r}.png + sprite_frames.tres
        clips art_<q1|q2|w|e|r>_<e|w|n|s>; west mirrors east; r = 5 draw + 4 hold + 13 release pictures
    assets/vfx/skills/warrior_v2/<sheet>.webp      effect pictures, cut to their figure, 2 px per world px
    data/config/skill_vfx_warrior_v2_clips.json    every effect of the manifest with its place on the sheet
    (with --hd-out <dir>: <dir>/warrior/male_sword_skills/*.png at 2x)

Usage:
    python tools/import_warrior_v2_skills.py [--src <unpacked folder>] [--hd-out <folder outside the project>]
    godot --headless --path . --script res://tools/pack_hd_character.gd -- --src=<folder> --only=warrior/male_sword_skills
"""

from __future__ import annotations

import argparse
import json
import sys
import tempfile
import zipfile
from pathlib import Path

from PIL import Image, ImageOps

sys.path.insert(0, str(Path(__file__).resolve().parent))
from art_paths import art_dir  # noqa: E402
from import_warrior_royal_walk import build_tres  # noqa: E402

REPO = Path(__file__).resolve().parent.parent
SRC_REL = "角色/職業角色/劍士/動作/遊戲素材包_四招_2026-12-30"
CELL = (240, 139)
COLS = 8
DIRS = ("e", "w", "n", "s")
CLIPS = {"q1": ("q1",), "q2": ("q2",), "w": ("w",), "e": ("e",), "r": ("r_draw", "r_hold", "r_release")}
SHEET_W = 2048
KEEP = ("id", "dirs", "layer", "attach", "offset", "world_size", "start_ms", "end_ms", "frame_ms", "frame_at", "loop",
        "sync", "first_index", "hold_last", "alpha", "scale", "scale_x", "move", "rotation_deg", "flip_h_every_ms",
        "blink", "jitter_x_world", "grow_in", "skill", "ref", "color", "sword_land_ms")


def body_cells(src: Path, clip: str, d: str) -> list[Image.Image]:
    out = []
    for part in CLIPS[clip]:
        for f in sorted((src / "body" / part / ("e" if d == "w" else d)).glob("*.png")):
            im = Image.open(f).convert("RGBA")
            if im.size != (CELL[0] * 2, CELL[1] * 2):
                raise SystemExit(f"{f}: {im.size}, expected {CELL[0] * 2}x{CELL[1] * 2}")
            out.append(ImageOps.mirror(im) if d == "w" else im)
    return out


def import_body(src: Path, hd_out: Path | None, figure: str) -> None:
    body_out = REPO / f"assets/characters/v2/warrior/{figure}_sword_skills"
    body_out.mkdir(parents=True, exist_ok=True)
    anims = []
    for clip in CLIPS:
        cells = {d: body_cells(src, clip, d) for d in DIRS}
        n = len(cells["e"])
        if any(len(c) != n for c in cells.values()):
            raise SystemExit(f"{clip}: the directions have different picture counts")
        rows = -(-n // COLS)
        for mult, folder in ((1, body_out), (2, hd_out)):
            if folder is None:
                continue
            cw, ch = CELL[0] * mult, CELL[1] * mult
            sheet = Image.new("RGBA", (cw * COLS, ch * rows * len(DIRS)))
            for di, d in enumerate(DIRS):
                regions = []
                for i, im in enumerate(cells[d]):
                    x, y = (i % COLS) * cw, (di * rows + i // COLS) * ch
                    pic = im
                    if mult == 1:
                        pic = im.convert("RGBa").resize((cw, ch), Image.Resampling.LANCZOS).convert("RGBA")
                    sheet.paste(pic, (x, y))
                    regions.append((x, y, cw, ch, 1.0))
                if mult == 1:
                    anims.append((f"{clip}.png", f"art_{clip}_{d}", False, regions, 12.0))
            folder.mkdir(parents=True, exist_ok=True)
            sheet.save(folder / f"{clip}.png", optimize=True)
        print(f"{clip}: {n} pictures x {len(DIRS)} directions")
    tres = build_tres(anims).replace("male_sword_motions", f"{figure}_sword_skills")
    (body_out / "sprite_frames.tres").write_text(tres, encoding="utf-8", newline="\n")


def sheet_of(effect: dict) -> str:
    skill = effect["skill"]
    if skill == "r":
        return "r_" + effect["color"]
    return skill


def import_effects(src: Path, figure: str) -> None:
    folder = "warrior_v2" if figure == "male" else f"warrior_v2_{figure}"
    fx_out = REPO / "assets/vfx/skills" / folder
    fx_json = REPO / f"data/config/skill_vfx_{folder}_clips.json"
    manifest = json.loads((src / "manifest.json").read_text(encoding="utf-8"))
    wanted: dict[str, dict[str, Image.Image]] = {}
    boxes: dict[str, tuple[int, int, int, int]] = {}
    for e in manifest["effects"]:
        for f in e["files"]:
            pics = wanted.setdefault(sheet_of(e), {})
            if f in pics:
                continue
            im = Image.open(src / f).convert("RGBA")
            im.putalpha(im.getchannel("A").point(lambda v: 0 if v < 4 else v))
            boxes[f] = im.getbbox() or (0, 0, 1, 1)
            pics[f] = im.crop(boxes[f])
    fx_out.mkdir(parents=True, exist_ok=True)
    at: dict[tuple[str, str], tuple[int, int]] = {}
    for name, pics in wanted.items():
        x = y = shelf = 0
        for f, im in sorted(pics.items(), key=lambda kv: -kv[1].height):
            if x + im.width > SHEET_W:
                x, y, shelf = 0, y + shelf + 2, 0
            at[(name, f)] = (x, y)
            shelf = max(shelf, im.height)
            x += im.width + 2
        sheet = Image.new("RGBA", (SHEET_W, y + shelf))
        for f, im in pics.items():
            sheet.paste(im, at[(name, f)])
        sheet.save(fx_out / f"{name}.webp", quality=92, alpha_quality=100, method=6)
        print(f"{name}.webp {sheet.size}, {len(pics)} pictures, {(fx_out / f'{name}.webp').stat().st_size // 1024} KB")
    effects = []
    for e in manifest["effects"]:
        out = {k: e[k] for k in KEEP if k in e}
        sheet = sheet_of(e)
        ax, ay = e["anchor"]
        # x, y, w, h on the sheet, then the top left corner from the anchor (all picture px)
        out["sheet"] = f"{folder}/{sheet}"
        out["pictures"] = [
            [*at[(sheet, f)], boxes[f][2] - boxes[f][0], boxes[f][3] - boxes[f][1], round(boxes[f][0] - ax, 2), round(boxes[f][1] - ay, 2)]
            for f in e["files"]
        ]
        effects.append(out)
    lines = ",\n\t\t".join(json.dumps(e, ensure_ascii=False) for e in effects)
    fx_json.write_text(
        '{\n\t"_doc": "WAR-V2-ART (DEC-426): written by tools/import_warrior_v2_skills.py from the art pack manifest; do not edit. '
        'Times are ms from ref, sizes world px, pictures [x, y, w, h, left, top] in sheet px (2 per world px) from the anchor.",\n'
        f'\t"effects": [\n\t\t{lines}\n\t]\n}}\n',
        encoding="utf-8", newline="\n",
    )


def main() -> None:
    ap = argparse.ArgumentParser(description=__doc__)
    ap.add_argument("--src", type=Path, help="unpacked art pack (default: the zips in the art library)")
    ap.add_argument("--hd-out", type=Path)
    ap.add_argument("--gender", dest="figure", choices=("male", "female"), default="male", help="female: her own pack; her manifest lists only the effects that differ from his")
    args = ap.parse_args()
    if args.figure == "female" and args.src is None:
        raise SystemExit("--gender female needs --src")
    with tempfile.TemporaryDirectory() as tmp:
        src = args.src
        if src is None:
            src = Path(tmp)
            for z in sorted(art_dir(SRC_REL).glob("*.zip")):
                with zipfile.ZipFile(z) as pack:
                    pack.extractall(src)
        import_body(src, args.hd_out / f"warrior/{args.figure}_sword_skills" if args.hd_out else None, args.figure)
        import_effects(src, args.figure)


if __name__ == "__main__":
    main()
