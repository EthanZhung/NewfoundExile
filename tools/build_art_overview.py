"""Draw 總覽.png for each job: the portraits, motions and skill icons the game uses now, on one picture.

It is made from assets/, not from the library, so it always shows what the player sees. South-facing frames,
male on the left and female on the right.

Usage:
    python tools/build_art_overview.py [--out <folder>] [job ...]
        default folder: 角色/職業角色/<職業>/總覽.png in the art library; with --out: <folder>/<job>.png
"""

from __future__ import annotations

import argparse
import re
import sys
from pathlib import Path

from PIL import Image, ImageDraw, ImageFont

sys.path.insert(0, str(Path(__file__).resolve().parent))
from art_paths import art_dir  # noqa: E402

ASSETS = Path(__file__).resolve().parent.parent / "assets"
V2 = ASSETS / "characters/v2"
FIGURES = (("male", "男"), ("female", "女"))
FRAMES, ZOOM = 6, 2
BACK, INK = (74, 90, 78), (255, 255, 255)
BASIC = (("待機", "idle"), ("走路", "walk"), ("跳躍", "jump"), ("普攻", "attack"), ("死亡", "die"))
NINJA_ROWS = 1  # assets/ninja_v78 sheets: one row per direction in the order E, S, W, N ...; row 1 is south
SPEAR = (("Q 突刺", "pierce"), ("W 霸王槍", "overlord"), ("E 龍捲風", "tornado"), ("R 槍連擊", "rush"))
# job -> (folder name, icon prefix, [(label, sprite set with %s for the figure, clip)])
JOBS = {
    "novice": ("初心者", "", [(n, "novice/%s_dagger", c) for n, c in BASIC]),
    "warrior": ("劍士", "war", [
        *((n, "warrior/%s_sword_motions", c) for n, c in BASIC if c != "attack"),
        *((f"普攻第 {i} 刀", "warrior/%s_sword_motions", f"combo{i}") for i in (1, 2, 3)),
        ("Q 炎龍斬 1", "warrior/%s_sword_skills", "art_q1"), ("Q 炎龍斬 2", "warrior/%s_sword_skills", "art_q2"),
        ("W 次元裂斬", "warrior/%s_sword_skills", "art_w"), ("E 聖劍裁決", "warrior/%s_sword_skills", "art_e"),
        ("R 雷神劍", "warrior/%s_sword_skills", "art_r")]),
    "ninja": ("忍者", "nin", [
        ("待機", "ninja_v78", ("idle", 6)), ("走路", "ninja_v78", ("walk", 6)), ("跳躍", "ninja/%s_dagger", "jump"),
        ("普攻", "ninja_v78", ("basic", 11)), ("死亡", "ninja/%s_dagger", "die"), ("Q 雙重打擊", "ninja_v78", ("q", 8)),
        ("E 影刃突襲", "ninja_v78", ("e", 4)), ("R 閃現打擊", "ninja_v78", ("r", 5))]),
    "lancer": ("槍騎兵", "lan", [
        *((n, "lancer/%s_spear", c) for n, c in BASIC), *((n, f"lancer/%s_spear_{c}", c) for n, c in SPEAR)]),
    "mechanist": ("機械師", "mec", [(n, "mechanist/%s_gun", c) for n, c in BASIC]),
    "druid": ("德魯伊", "dru", [
        *((n, "druid/%s_motions", c) for n, c in BASIC),
        *((n, "druid/%s_skills", c) for n, c in (("Q 治療術", "heal"), ("W 召喚野狼", "wolf"), ("E 神聖守護", "guard"), ("R 神聖之光", "light")))]),
    "mage": ("魔法師", "mag", [(n, "mage/%s", c) for n, c in BASIC]),
}


def clips(sprite_set: str) -> dict[str, list[Image.Image]]:
    """The clips of one sprite_frames.tres; one picture or one region of a sheet per frame."""
    textures, regions, sheets, out, frames = {}, {}, {}, {}, []
    sub = sheet = ""
    for line in (V2 / sprite_set / "sprite_frames.tres").read_text(encoding="utf-8").splitlines():
        if line.startswith("[ext_resource"):
            textures[re.search(r' id="([^"]+)"', line)[1]] = re.search(r'path="res://assets/([^"]+)"', line)[1]
        elif line.startswith("[sub_resource"):
            sub = re.search(r' id="([^"]+)"', line)[1]
        elif line.startswith("atlas ="):
            sheet = re.search(r'"([^"]+)"', line)[1]
        elif line.startswith("region ="):
            x, y, w, h = (int(float(v)) for v in re.search(r"\((.*)\)", line)[1].split(","))
            regions[sub] = (sheet, (x, y, x + w, y + h))
        for kind, key in re.findall(r'"texture": (ExtResource|SubResource)\("([^"]+)"\)', line):
            frames.append((key, None) if kind == "ExtResource" else regions[key])
        name = re.search(r'"name": &"([^"]+)"', line)
        if name:
            out[name[1]], frames = frames, []

    def picture(key: str, box: tuple[int, int, int, int] | None) -> Image.Image:
        if key not in sheets:
            sheets[key] = Image.open(ASSETS / textures[key]).convert("RGBA")
        return sheets[key].crop(box) if box else sheets[key]

    wanted = {n: f for n, f in out.items() if n.endswith("_s")}
    return {n[:-2]: [picture(*f) for f in spread(fs)] for n, fs in wanted.items()}


def spread(frames: list) -> list:
    """At most FRAMES of them, evenly over the clip, the first and the last included."""
    if len(frames) <= FRAMES:
        return frames
    return [frames[round(i * (len(frames) - 1) / (FRAMES - 1))] for i in range(FRAMES)]


def ninja(figure: str, key: str, count: int) -> list[Image.Image]:
    sheet = Image.open(ASSETS / f"ninja_v78/{figure}_{key}.png").convert("RGBA")
    return spread([sheet.crop((i * 110, NINJA_ROWS * 99, (i + 1) * 110, (NINJA_ROWS + 1) * 99)) for i in range(count)])


def skill_icons(prefix: str) -> list[Path]:
    """The icons the game shows, in skill order; the folder also holds ones it no longer uses."""
    script = (ASSETS.parent / "scripts/pixel_art.gd").read_text(encoding="utf-8")
    found = [ASSETS / rel for rel in re.findall(rf'"skill_sk_{prefix}_\d+": "res://assets/([^"]+)"', script)]
    if not found:
        raise SystemExit(f"No skill icons for {prefix} in scripts/pixel_art.gd")
    return found


def overview(job: str) -> Image.Image:
    title, icon, rows = JOBS[job]
    loaded: dict[str, dict[str, list[Image.Image]]] = {}
    cw, ch, label, head, face = 110 * ZOOM, 116 * ZOOM, 170, 100, 420
    half = cw * FRAMES
    icons = skill_icons(icon) if icon else []
    height = head + face + ch * len(rows) + (170 if icons else 20)
    sheet = Image.new("RGB", (label + half * 2, height), BACK)
    draw = ImageDraw.Draw(sheet)
    big, small = (ImageFont.truetype("msjh.ttc", s) for s in (34, 24))
    draw.text((20, 10), f"{title}｜遊戲現用", font=big, fill=INK)
    for f, (figure, cn) in enumerate(FIGURES):
        left = label + half * f
        draw.text((left + 40, 54), cn, font=big, fill=INK)
        im = Image.open(V2 / f"portraits/{job}/{figure}.png").convert("RGBA")
        im = im.crop(im.getbbox())
        im.thumbnail((half - 80, face - 20), Image.Resampling.LANCZOS)
        sheet.paste(im, (left + 40, head + face - 10 - im.height), im)
        for r, (_name, sprite_set, clip) in enumerate(rows):
            if sprite_set == "ninja_v78":
                frames = ninja(figure, *clip)
            else:
                folder = sprite_set % figure
                for name in (folder, f"{job}/{figure}"):
                    if name not in loaded:
                        loaded[name] = clips(name)
                # Not in this set: the game falls back to the job's plain one.
                frames = loaded[folder].get(clip) or loaded[f"{job}/{figure}"][clip]
            for i, im in enumerate(frames):
                im = im.resize((im.width * ZOOM, im.height * ZOOM), Image.Resampling.NEAREST)
                # Every canvas has the character in the middle; a wide sword arc may reach into the next cell.
                at = (left + i * cw + (cw - im.width) // 2, head + face + r * ch + (ch - im.height) // 2)
                sheet.paste(im, at, im)
    for r, (name, _set, _clip) in enumerate(rows):
        draw.text((16, head + face + r * ch + ch // 2 - 14), name, font=small, fill=INK)
    draw.text((16, head + face // 2), "立繪", font=small, fill=INK)
    if icons:
        draw.text((16, height - 100), "技能圖示", font=small, fill=INK)
    for i, path in enumerate(icons):
        im = Image.open(path).convert("RGBA").resize((140, 140), Image.Resampling.LANCZOS)
        sheet.paste(im, (label + 40 + i * 160, height - 155), im)
    return sheet


def main() -> None:
    ap = argparse.ArgumentParser()
    ap.add_argument("--out", type=Path, default=None)
    ap.add_argument("job", nargs="*")
    args = ap.parse_args()
    for job in args.job or JOBS:
        path = args.out / f"{job}.png" if args.out else art_dir(f"角色/職業角色/{JOBS[job][0]}") / "總覽.png"
        im = overview(job)
        path.parent.mkdir(parents=True, exist_ok=True)
        im.save(path, optimize=True)
        print(f"Wrote {path} {im.size}")


if __name__ == "__main__":
    main()
