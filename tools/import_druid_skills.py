"""Import the male druid's four casts, the wolf and their effects (DRU-SK-01, spec §4.3, A-262).

Sources:
    art library  角色/職業角色/德魯伊/技能動作/男/<招名>(<鍵>)/<東|南|北>/<招名><方向> (N).png   480x480
                 素材盤點/2026-12-24_德魯伊特效補幀/<分類>/<組>/透明序列/NN.png
    repository   docs/druid-visual/W-wolf-{move,attack}.gif   the wolf exists only as these spec previews, so it
                 is cut out of their flat dark background here (replace when transparent masters are delivered)
Output:
    assets/characters/v2/druid/male_skills/<clip>.png + sprite_frames.tres   rows e/w/n/s, clips heal wolf guard light
    assets/characters/summons/druid_wolf/wolf.png + sprite_frames.tres       idle, run, attack; art faces right
    assets/vfx/skills/sk_dru_0N_<clip>.png + data/config/skill_vfx_druid_clips.json
    assets/icons/skills/sk_dru_wolf.png

West is the mirror of east, as in the delivery. Every frame of one direction is scaled and placed by its first
frame, so the feet stay on the spot where the walk and idle art has them.

Usage: python tools/import_druid_skills.py [body] [wolf] [fx]      (needs numpy, scipy for the wolf)
"""

from __future__ import annotations

import json
import sys
from pathlib import Path

import numpy as np
from PIL import Image

sys.path.insert(0, str(Path(__file__).resolve().parent))
from art_paths import art_dir  # noqa: E402
from import_v2_jobs import resize_clean  # noqa: E402

REPO = Path(__file__).resolve().parent.parent
CAST_SRC = "角色/職業角色/德魯伊/技能動作/男"
FX_SRC = "素材盤點/2026-12-24_德魯伊特效補幀"
GAME_BODY = REPO / "assets/characters/v2/druid/male"

# clip -> (source name, key, source frame numbers)
CASTS = {
    "heal": ("治療術", "Q", [14, 18, 22, 28, 34, 40, 46, 52, 60, 66]),
    "wolf": ("召喚野狼", "W", [13, 19, 25, 31, 40, 49, 55, 61, 67, 75]),
    "guard": ("神聖守護", "E", [14, 20, 26, 31, 35, 40, 46, 52, 58, 66]),
    "light": ("神聖之光", "R", [17, 22, 29, 36, 43, 50, 60, 71, 81, 88]),
}
DIRS = (("e", "東"), ("w", None), ("n", "北"), ("s", "南"))
CELL_W, CELL_H = 140, 139  # centre = centre of the 110x99 body canvas, so the sprite offset still fits
FOOT_BELOW_CENTRE = 88 - 99 / 2
EDGE_FADE = 90  # source px: the beast of R is cut by the canvas edge, see fade_edges()

# skill -> {clip: (folder, output scale)}
EFFECTS = {
    "SK-DRU-02": {"regrowth": ("治療術/natureRegrowth", 1.0), "burst": ("治療術/greenHealBurst", 1.0)},
    "SK-DRU-03": {
        "circle": ("召喚野狼/Pixel Art Summon Circle", 1.0), "leaf": ("召喚野狼/leafDashBurst", 1.0),
        "dust": ("野狼移動/pixelArtFootstepDust", 1.0), "trail": ("野狼移動/windTrail", 1.0),
        "bite": ("野狼攻擊/pixelArtBiteAttack", 1.0), "spark": ("攻擊命中/yellowHitSpark", 1.0),
        "whiff": ("攻擊落空/missWhiff", 1.0), "landing": ("撲咬落空/lightLandingDust", 1.0),
    },
    "SK-DRU-04": {"pillar": ("神聖守護/holyPillar", 1.0), "guard": ("神聖守護/invincibleBuff", 1.0)},
    "SK-DRU-05": {"rune": ("神聖之光/pixelHolySmite", 1.0), "beam": ("神聖之光/holy-pillar-sheet", 0.5)},
}


def body_metrics(im: Image.Image) -> tuple[int, int, float]:
    """(hair top, boot bottom, x of the boots) of one standing frame."""
    a = np.asarray(im.convert("RGBA")).astype(int)
    solid = a[..., 3] > 150
    hair = solid & (a[..., 0] > 95) & (a[..., 0] - a[..., 1] > 50) & (a[..., 2] < 90)
    rows = hair.sum(1)
    top = int(np.where(rows >= max(3, rows.max() * 0.25))[0][0])
    bottom = int(np.where(solid.any(1))[0][-1])
    band = solid[bottom - max(2, (bottom - top) // 12) : bottom + 1].any(0)
    xs = np.where(band)[0]
    return top, bottom, float(xs.mean())


def fade_edges(im: Image.Image, side: bool) -> Image.Image:
    """The beast dissolves into flecks towards the cut instead of ending in a line; staff and body stay whole."""
    a = np.asarray(im).astype(float).copy()
    h, w = a.shape[:2]
    y, x = np.mgrid[0:h, 0:w]
    edge = np.minimum(np.minimum(x, w - 1 - x), y)  # the ground side never touches the canvas
    if side:  # seen from the side its neck also ends in a flat line, at row 194 behind the shoulder
        edge = np.where((x < 165) & (y < 200), np.minimum(edge, np.maximum(0, 194 - y) * 1.6), edge)
    rng = np.random.default_rng(5)  # same flecks in every frame, so nothing flickers
    noise = sum(
        np.asarray(Image.fromarray(rng.random((h // n + 2, w // n + 2)).astype("float32")).resize((w, h), Image.Resampling.BICUBIC)) * k
        for n, k in ((48, 0.6), (18, 0.4))
    )
    keep = np.clip((edge / EDGE_FADE - noise * 0.75) / 0.25, 0, 1)
    r, g, b = a[..., 0], a[..., 1], a[..., 2]
    glow = (g > r + 12) | (g > 150)
    wood = ~glow & (edge > 1)
    keep = np.where(wood, np.maximum(keep, np.clip(edge / 6, 0, 1)), keep)
    a[..., 3] *= keep
    return Image.fromarray(a.astype("uint8"), "RGBA")


def tres(sheet: str, anims: list[tuple[str, bool, list[tuple[int, int, int, int]], float]]) -> str:
    """SpriteFrames over one or more sheets; anims = (name, loop, regions, fps). sheet may hold {clip}."""
    sheets: list[str] = []
    subs: list[str] = []
    blocks: list[str] = []
    n = 0
    for name, loop, regions, fps in anims:
        path = sheet.format(clip=name.rsplit("_", 1)[0])
        if path not in sheets:
            sheets.append(path)
        frames = []
        for r in regions:
            n += 1
            subs.append(f'[sub_resource type="AtlasTexture" id="a{n}"]\natlas = ExtResource("{sheets.index(path) + 1}")\nregion = Rect2({r[0]}, {r[1]}, {r[2]}, {r[3]})\n')
            frames.append('{\n"duration": 1.0,\n"texture": SubResource("a%d")\n}' % n)
        blocks.append('{\n"frames": [%s],\n"loop": %s,\n"name": &"%s",\n"speed": %.1f\n}' % (", ".join(frames), str(loop).lower(), name, fps))
    ext = "\n".join(f'[ext_resource type="Texture2D" path="{p}" id="{i + 1}"]' for i, p in enumerate(sheets))
    return f'[gd_resource type="SpriteFrames" load_steps={n + len(sheets) + 1} format=3]\n\n{ext}\n\n' + "\n".join(subs) + f'\n[resource]\nanimations = [{", ".join(blocks)}]\n'


def import_body() -> None:
    out_dir = REPO / "assets/characters/v2/druid/male_skills"
    out_dir.mkdir(parents=True, exist_ok=True)
    src = art_dir(CAST_SRC)
    anims = []
    for clip, (name, key, picks) in CASTS.items():
        sheet = Image.new("RGBA", (CELL_W * len(picks), CELL_H * len(DIRS)))
        for row, (d, cn) in enumerate(DIRS):
            cn = cn or "東"
            game_top, game_bottom, game_x = body_metrics(Image.open(GAME_BODY / f"jump_{'e' if d == 'w' else d}_0.png"))
            frames = [Image.open(src / f"{name}({key})" / cn / f"{name}{cn} ({n}).png").convert("RGBA") for n in picks]
            top, bottom, foot_x = body_metrics(frames[0])
            scale = (game_bottom - game_top) / (bottom - top)
            ox = round(CELL_W / 2 + (game_x - 55) - foot_x * scale)
            oy = round(CELL_H / 2 + FOOT_BELOW_CENTRE - (bottom + 1) * scale)
            for col, im in enumerate(frames):
                if clip == "light":
                    im = fade_edges(im, cn == "東")
                small = resize_clean(im, round(im.width * scale), round(im.height * scale))
                cell = Image.new("RGBA", (CELL_W, CELL_H))
                cell.paste(small, (ox, oy))
                if d == "w":
                    cell = cell.transpose(Image.Transpose.FLIP_LEFT_RIGHT)
                sheet.paste(cell, (col * CELL_W, row * CELL_H))
            print(f"{clip}_{d}: scale {scale:.3f} at ({ox}, {oy})")
            anims.append((f"{clip}_{d}", False, [(c * CELL_W, row * CELL_H, CELL_W, CELL_H) for c in range(len(picks))], 12.0))
        sheet.save(out_dir / f"{clip}.png", optimize=True)
    (out_dir / "sprite_frames.tres").write_text(tres("res://assets/characters/v2/druid/male_skills/{clip}.png", anims), encoding="utf-8", newline="\n")


def cut_wolf(gif: Path) -> list[Image.Image]:
    from scipy import ndimage

    out = []
    im = Image.open(gif)
    for i in range(im.n_frames):
        im.seek(i)
        a = np.asarray(im.convert("RGB")).astype(int)
        # The backdrop is flat navy (red < 30, red < green); the wolf is grey, purple or teal.
        mask = (a[..., 0] > 30) | (a[..., 1] > 70) | ((a[..., 0] > a[..., 1]) & (a[..., 0] >= 20))
        mask[:40] = mask[205:] = False  # captions
        mask = ndimage.binary_closing(mask, iterations=2)
        labels, count = ndimage.label(mask, np.ones((3, 3)))
        mask = labels == 1 + int(np.argmax(ndimage.sum(mask, labels, range(1, count + 1))))
        holes, count = ndimage.label(ndimage.binary_fill_holes(mask) & ~mask)
        for k in range(1, count + 1):
            if (holes == k).sum() < 60:
                mask |= holes == k
        out.append(Image.fromarray(np.dstack([a, mask * 255]).astype("uint8"), "RGBA"))
    return out


def import_wolf() -> None:
    src = REPO / "docs/druid-visual"
    move, attack = cut_wolf(src / "W-wolf-move.gif"), cut_wolf(src / "W-wolf-attack.gif")
    scale, ground, cw, ch = 0.42, 186, 100, 72
    rows = [("idle", True, [attack[5]], 4.0), ("run", True, move, 10.0), ("attack", False, attack, 10.0)]
    sheet = Image.new("RGBA", (cw * 6, ch * 3))
    anims = []
    for row, (name, loop, frames, fps) in enumerate(rows):
        for col, im in enumerate(frames):
            x0, _, x1, _ = im.getbbox()
            # The game moves the wolf itself, so every frame is centred; only its height above ground stays.
            crop = im.crop((round((x0 + x1) / 2) - 119, 0, round((x0 + x1) / 2) + 119, ground + 1))
            small = resize_clean(crop, round(crop.width * scale), round(crop.height * scale))
            cell = Image.new("RGBA", (cw, ch))
            cell.paste(small, ((cw - small.width) // 2, ch - 4 - small.height))
            sheet.paste(cell, (col * cw, row * ch))
        anims.append((name, loop, [(c * cw, row * ch, cw, ch) for c in range(len(frames))], fps))
    out_dir = REPO / "assets/characters/summons/druid_wolf"
    out_dir.mkdir(parents=True, exist_ok=True)
    sheet.save(out_dir / "wolf.png", optimize=True)
    (out_dir / "sprite_frames.tres").write_text(tres("res://assets/characters/summons/druid_wolf/wolf.png", anims), encoding="utf-8", newline="\n")
    # Icon: the standing wolf's head on a leaf-green medal, in the chunky pixels of the other icons.
    x0, y0, x1, _ = attack[5].getbbox()
    head = resize_clean(attack[5].crop((x1 - 92, y0 - 12, x1 + 8, y0 + 88)), 80, 80)
    yy, xx = np.mgrid[0:80, 0:80]
    r = np.hypot(xx - 39.5, yy - 39.5)
    medal = np.zeros((80, 80, 4), "uint8")
    for radius, colour in ((39, (24, 32, 28)), (37, (214, 160, 56)), (34, (120, 78, 28)), (32.5, (46, 104, 62)), (26, (66, 138, 80))):
        medal[r < radius] = (*colour, 255)
    icon = Image.fromarray(medal, "RGBA")
    inside = Image.fromarray(np.where(r < 32.5, np.asarray(head.getchannel("A")), 0).astype("uint8"), "L")
    icon.paste(head, (0, 0), inside)
    canvas = Image.new("RGBA", (256, 256))
    canvas.paste(icon.resize((240, 240), Image.Resampling.NEAREST), (8, 8))
    canvas.save(REPO / "assets/icons/skills/sk_dru_wolf.png", optimize=True)


def import_fx() -> None:
    src = art_dir(FX_SRC)
    listing = {e["path"]: e for e in json.loads((src / "特效清單.json").read_text(encoding="utf-8-sig"))}
    clips: dict[str, dict] = {}
    for sid, entries in EFFECTS.items():
        for clip, (folder, scale) in entries.items():
            frames = [Image.open(p).convert("RGBA") for p in sorted((src / folder / "透明序列").glob("*.png"))]
            if scale != 1.0:
                frames = [resize_clean(f, round(f.width * scale), round(f.height * scale)) for f in frames]
            boxes = [b for b in (f.getchannel("A").point(lambda v: 255 if v > 8 else 0).getbbox() for f in frames) if b]
            box = (min(b[0] for b in boxes), min(b[1] for b in boxes), max(b[2] for b in boxes), max(b[3] for b in boxes))
            w, h, cols = box[2] - box[0], box[3] - box[1], 6
            sheet = Image.new("RGBA", (w * cols, h * -(-len(frames) // cols)))
            for i, f in enumerate(frames):
                sheet.paste(f.crop(box), (i % cols * w, i // cols * h))
            sheet.save(REPO / "assets/vfx/skills" / f"{sid.lower().replace('-', '_')}_{clip}.png", optimize=True)
            clips.setdefault(sid, {})[clip] = {
                "frames": len(frames), "cols": cols, "cell": [w, h], "origin": [box[0], box[1]],
                "center": [frames[0].width / 2, frames[0].height / 2], "frame_ms": listing[folder]["ms"],
            }
            print(sid, clip, len(frames), (w, h))
    out = {"schema_version": 1, "generated_by": "tools/import_druid_skills.py", "clips": clips}
    (REPO / "data/config/skill_vfx_druid_clips.json").write_text(json.dumps(out, indent=1) + "\n", encoding="utf-8", newline="\n")


if __name__ == "__main__":
    wanted = sys.argv[1:] or ["body", "wolf", "fx"]
    for part in wanted:
        {"body": import_body, "wolf": import_wolf, "fx": import_fx}[part]()
