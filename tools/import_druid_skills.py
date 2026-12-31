"""Import the druid's motions, four casts, the wolf and their effects (DRU-SK-01 A-262, DRU-WALK-01 A-264).

Sources:
    art library  角色/職業角色/德魯伊/動作/<男|女>/<走路|攻擊|死亡|立繪>
                 角色/職業角色/德魯伊/技能動作/<男|女>/<招名>(<鍵>)/<東|南|北>/<招名><方向> (N).png   480x480
                 素材盤點/2026-12-24_德魯伊特效補幀/<分類>/<組>/透明序列/NN.png
    repository   docs/druid-visual/W-wolf-{move,attack}.gif   the wolf exists only as these spec previews, so it
                 is cut out of their flat dark background here (replace when transparent masters are delivered)
Output:
    assets/characters/v2/druid/<figure>_skills/<clip>.png + sprite_frames.tres   rows e/w/n/s: heal wolf guard light
    assets/characters/v2/druid/<figure>_motions/<clip>.png + sprite_frames.tres  walk, attack, idle, her jump and die
    assets/characters/v2/portraits/druid/female.png                              her new portrait
    assets/characters/summons/druid_wolf/wolf.png + sprite_frames.tres       idle, run, attack; art faces right
    assets/vfx/skills/sk_dru_0N_<clip>.png + data/config/skill_vfx_druid_clips.json
    assets/icons/skills/sk_dru_wolf.png

West is the mirror of east, as in the delivery. Every frame of one direction is scaled and placed by its first
frame, so the feet stay on the spot where the walk and idle art has them.

Usage: python tools/import_druid_skills.py [body] [motions] [portrait] [wolf] [fx]      (needs numpy, scipy for the wolf)
"""

from __future__ import annotations

import json
import sys
from pathlib import Path

import numpy as np
from PIL import Image

sys.path.insert(0, str(Path(__file__).resolve().parent))
from art_paths import art_in_use, art_item  # noqa: E402
from import_v2_jobs import resize_clean  # noqa: E402

REPO = Path(__file__).resolve().parent.parent
CAST_SRC = "角色/職業角色/德魯伊/技能動作"
FX_SRC = "素材盤點/2026-12-24_德魯伊特效補幀"
GAME_BODY = REPO / "assets/characters/v2/druid"
# tools/import_hd_character.py makes the same sheets at twice the size in another folder with these two (DEC-386).
OUT_BODY = GAME_BODY
ZOOM = 1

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
# Hair top to boot sole of a standing druid, on the 110x99 canvas (DEC-383). The other jobs stand 67 to 73 high;
# her art is slimmer than his, so she gets one pixel more. One number per figure keeps every clip the same size.
BODY_HEIGHT = {"male": 71, "female": 72}
OLD_HEIGHT = {"male": 69, "female": 65}  # the 6-frame art, still used for jumps
APPROVED = ("female", "南")  # DRU-VIS-07: redrawn south casts with a whole beast (LOG-101)
EDGE_FADE = 90  # source px: the beast of R is cut by the canvas edge, see fade_edges()

# Motions (DRU-WALK-01) that replace the 6-frame ones. Source frame numbers per direction.
# walk: ONE full stride from a heel strike on; the male delivery holds two strides (east, north) or repeats
# frames (south), hers is one stride of 43 near-equal frames, of which every other one is plenty at 0.6 s.
MOTION_SRC = "角色/職業角色/德魯伊/動作"
FIGURES = {"male": "男", "female": "女"}
SIDES = {"e": ("東", "E_東"), "n": ("北", "N_北"), "s": ("南", "S_南")}
KEPT_WALKS = {"male": ("s", "n")}  # the library's version differs from the game's, which stays (DEC-428)
ALSO = {"e": ("ne", "se"), "w": ("nw", "sw")}  # no diagonal art delivered: the side view, as the casts do
WALK_SEC = 0.6  # same pace as the 6-frame walks of the other jobs
WALKS = {
    "male": {
        "e": [*range(23, 43), 21, 22],
        "n": [*range(12, 23), *range(2, 12)],
        "s": [n for n in range(1, 44) if n not in (4, 9, 13, 18, 23, 28, 33, 37, 42)],
    },
    "female": {"e": [*range(1, 42, 2)], "n": [*range(2, 43, 2)], "s": [*range(1, 42, 2)]},
}
# attack: {frame: hundredths of a second}. The bolt leaves at once and the pose is shown for 0.44 s at most,
# so the wind-up is short, the flash comes early and the recovery ends with the pose. Frame 3 is the stretched
# staff, the contact frame of combat_config.json. The first frames of the delivery only stand still.
ATTACKS = {
    "male": {5: 3, 7: 3, 9: 3, 11: 3, 13: 4, 15: 4, 17: 4, 19: 4, 21: 5, 23: 5, 25: 6},
    "female": {4: 3, 7: 3, 10: 3, 12: 3, 13: 3, 14: 4, 15: 4, 16: 4, 17: 4, 19: 4, 22: 4, 24: 5},
}
HER_SIDE_WALK_TONE = -18  # that one set is delivered paler (blacks at 50) than her other two (blacks at 32)
MATCH_BACK_WALK = ("male", "walk", "n")  # delivered browner and darker, and darkening over the stride: see match_tone()
# She stands still in the walk's art, both feet down, so stopping does not change her style (DEC-390). He keeps
# frame 1 of his attack, which matches his walk.
STAND_IN_WALK = {"female": {"e": 11, "n": 18, "s": 5}}
# Her attack and casts are drawn stockier and yellower than her walk, and facing south hold the staff in the other
# hand. No cast art in the walk's style exists, so slender() reshapes and recolours these frames (DEC-391).
HEAD_PART = 0.25  # share of her standing height that is head, in the cast art
HEAD_SCALE = 0.74  # head height; the body takes up the difference, so she stays as tall as before
JUMP_HEAD = (0.33, 0.66)  # the same two for the old jump art, whose head is larger still
SIDE_SCALE = 0.80  # width of everything
UPRIGHT = (1.0, 1.0, 0.8, 0.5, 0.25, 0.0)  # her six death frames, see slender()
DEATH = {1: 11, 2: 12, 3: 12, 4: 11, 5: 10, 6: 85}  # his death art is the one the game already has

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


def stand_height(im: Image.Image) -> int:
    """Hair top to boot sole. Follows the column through the head, so staff and leaves do not count."""
    from scipy import ndimage

    a = np.asarray(im.convert("RGBA")).astype(int)
    solid = a[..., 3] > 150
    rows = np.where(solid.any(1))[0]
    span = rows[-1] - rows[0]
    hair = solid & (a[..., 0] > 75) & (a[..., 0] - a[..., 1] > 30) & (a[..., 2] < 90)
    hair[rows[0] + span // 2 :] = False
    labels, count = ndimage.label(hair, np.ones((3, 3)))
    head = labels == 1 + int(np.argmax(ndimage.sum(hair, labels, range(1, count + 1))))
    ys, xs = np.where(head)
    mid, half = int(np.median(xs)), max(2, span // 18)
    column = solid[:, mid - half : mid + half + 1].sum(1) >= half
    top = int(ys.min())
    while top > 0 and column[top - 1]:
        top -= 1
    return int(rows[-1]) - top + 1


def scaled(im: Image.Image, scale: float) -> Image.Image:
    return resize_clean(im, round(im.width * scale) * ZOOM, round(im.height * scale) * ZOOM)


def in_cell(small: Image.Image, x: int, y: int, name: str) -> Image.Image:
    cell = Image.new("RGBA", (CELL_W * ZOOM, CELL_H * ZOOM))
    cell.paste(small, (x * ZOOM, y * ZOOM))
    check_cell(cell, small, name)
    return cell


def check_cell(cell: Image.Image, frame: Image.Image, name: str) -> None:
    """Says so when the cell cuts off part of a scaled frame."""
    lost = int((np.asarray(frame)[..., 3] > 60).sum() - (np.asarray(cell)[..., 3] > 60).sum())
    if lost > 0:
        print(f"  warning: {name} loses {lost} px at the cell edge")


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
    """SpriteFrames over one or more sheets; anims = (name, loop, regions, fps). sheet may hold {clip}.
    A region may carry a fifth number: its duration in frames of `fps`."""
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
            frames.append('{\n"duration": %.1f,\n"texture": SubResource("a%d")\n}' % (r[4] if len(r) > 4 else 1.0, n))
        blocks.append('{\n"frames": [%s],\n"loop": %s,\n"name": &"%s",\n"speed": %.1f\n}' % (", ".join(frames), str(loop).lower(), name, fps))
    ext = "\n".join(f'[ext_resource type="Texture2D" path="{p}" id="{i + 1}"]' for i, p in enumerate(sheets))
    return f'[gd_resource type="SpriteFrames" load_steps={n + len(sheets) + 1} format=3]\n\n{ext}\n\n' + "\n".join(subs) + f'\n[resource]\nanimations = [{", ".join(blocks)}]\n'


def head_top(im: Image.Image) -> int:
    """Topmost row of her hair, also while she bends down or something glows above her."""
    from scipy import ndimage

    a = np.asarray(im).astype(int)
    solid = a[..., 3] > 150
    rows = np.where(solid.any(1))[0]
    hair = solid & (a[..., 0] > 75) & (a[..., 0] - a[..., 1] > 30) & (a[..., 2] < 90)
    hair[rows[0] + int((rows[-1] - rows[0]) * 0.6) :] = False
    labels, count = ndimage.label(ndimage.binary_opening(hair, iterations=2), np.ones((3, 3)))
    head = labels == 1 + int(np.argmax(ndimage.sum(hair, labels, range(1, count + 1))))
    return int(np.where(head)[0].min())


def cloth_and_warm(im: Image.Image) -> tuple[np.ndarray, np.ndarray]:
    """Soft masks (0 to 1) of the olive cloth and of the hair, leather, wood and skin."""
    hsv = np.asarray(im.convert("RGB").convert("HSV")).astype(float)
    hue, sat, val = hsv[..., 0] * 360 / 255, hsv[..., 1] / 255, hsv[..., 2] / 255
    cloth = np.clip((hue - 33) / 6, 0, 1) * np.clip((88 - hue) / 8, 0, 1) * np.clip((sat - 0.28) / 0.12, 0, 1) * np.clip((0.98 - val) / 0.1, 0, 1)
    warm = np.clip((39 - hue) / 6, 0, 1) * (sat > 0.2)
    return cloth, warm


def slender(frames: list[Image.Image], stand: Image.Image, height: int, ground: int, axis: float, ref: Image.Image, upright: tuple[float, ...] = (), head: tuple[float, float] = (HEAD_PART, HEAD_SCALE)) -> list[Image.Image]:
    """Gives her attack, cast, jump and death frames the build and colours of her walk. ref = her standing cell in the
    walk's art. Feet and standing height stay where they are, so scale and placement of the caller still hold.
    upright = how much of the reshaping each frame gets, 1 standing to 0 lying; lying down, length is width."""
    from scipy import ndimage

    def means(pic: Image.Image, top: float, sole: float, tall: float) -> list[np.ndarray]:
        a = np.asarray(pic).astype(float)
        on = a[..., 3] > 200
        on[: int(top)] = False
        on[int(sole - tall * 0.2) :] = False
        return [a[on & (m > 0.9)][:, :3].mean(0) for m in cloth_and_warm(pic)]

    ref_ground = int(np.where((np.asarray(ref)[..., 3] > 150).any(1))[0][-1])
    theirs = means(ref, head_top_small(ref), ref_ground, BODY_HEIGHT["female"])
    mine = means(stand, head_top(stand), ground, height)
    gains = [t / m for t, m in zip(theirs, mine)]
    gains[1] = np.minimum(gains[1], 1.0)  # brightening would bleach her hands
    head_part, head_scale = head
    body_scale = (1 - head_part * head_scale) / (1 - head_part)
    out = []
    for i, im in enumerate(frames):
        stands = upright[i] if upright else 1.0
        side_scale = 1 - (1 - SIDE_SCALE) * stands
        a = np.asarray(im).astype(float).copy()
        h, w = a.shape[:2]
        top = head_top(im)
        chin = top + height * head_part
        cloth, warm = cloth_and_warm(im)
        cloth[:top] = 0  # antlers of the beast
        cloth[int(ground - height * 0.2) :] = 0  # circles on the ground
        cloth = cloth[..., None]
        warm = warm[..., None] * (1 - cloth)
        a[..., :3] *= 1 + cloth * (gains[0] - 1) + warm * (gains[1] - 1)
        a[..., :3] = a[..., :3].clip(0, 255) * a[..., 3:] / 255
        new_chin = ground - (ground - chin) * body_scale
        new_top = new_chin - (chin - top) * head_scale
        new_chin, new_top = chin + (new_chin - chin) * stands, top + (new_top - top) * stands
        rows = np.interp(np.arange(h), [new_top - h, new_top, new_chin, ground, ground + h], [top - h, top, chin, ground, ground + h])
        cols = axis + (np.arange(w) - axis) / side_scale
        at = np.meshgrid(rows, cols, indexing="ij")
        b = np.stack([ndimage.map_coordinates(a[..., k], at, order=1) for k in range(4)], -1)
        b[..., :3] *= 255 / np.maximum(b[..., 3:], 1e-6)
        out.append(Image.fromarray(b.clip(0, 255).astype("uint8"), "RGBA"))
    return out


def standing_cell(d: str) -> Image.Image:
    """Her idle cell, facing east for both sides. Import her motions before her casts when the walk changes."""
    row = {"e": 0, "w": 0, "n": 2, "s": 3}[d]
    sheet = Image.open(GAME_BODY / "female_motions/idle.png").convert("RGBA")
    return sheet.crop((0, row * CELL_H, CELL_W, (row + 1) * CELL_H))


def head_top_small(cell: Image.Image) -> int:
    """head_top() for a cell in game size."""
    sole = int(np.where((np.asarray(cell)[..., 3] > 150).any(1))[0][-1])
    return sole + 1 - stand_height(cell)


def import_body(figure: str) -> None:
    out_dir = OUT_BODY / f"{figure}_skills"
    out_dir.mkdir(parents=True, exist_ok=True)
    src = art_item(f"druid.{figure}.skills", f"{CAST_SRC}/{FIGURES[figure]}")
    anims = []
    for clip, (name, key, picks) in CASTS.items():
        sheet = Image.new("RGBA", (CELL_W * len(picks) * ZOOM, CELL_H * len(DIRS) * ZOOM))
        for row, (d, cn) in enumerate(DIRS):
            cn = cn or "東"
            _top, _bottom, game_x = body_metrics(Image.open(GAME_BODY / figure / f"jump_{'e' if d == 'w' else d}_0.png"))
            frames = [Image.open(src / f"{name}({key})" / cn / f"{name}{cn} ({n}).png").convert("RGBA") for n in picks]
            her = figure == "female"
            if her and d == "s":  # the staff in the hand that holds it while she walks
                frames = [im.transpose(Image.Transpose.FLIP_LEFT_RIGHT) for im in frames]
            _top, bottom, foot_x = body_metrics(frames[0])
            approved = (figure, cn) == APPROVED
            # The approved set starts E and R bent or with a bowed head and ends every cast upright.
            stand = frames[-1 if approved else 0]
            scale = BODY_HEIGHT[figure] / stand_height(stand)
            ox = round(CELL_W / 2 + (game_x - 55) - foot_x * scale)
            oy = round(CELL_H / 2 + FOOT_BELOW_CENTRE - (bottom + 1) * scale)
            if clip == "light" and not approved:
                frames = [fade_edges(im, cn == "東") for im in frames]
            if her:
                frames = slender(frames, stand, stand_height(stand), bottom, foot_x, standing_cell(d))
            for col, im in enumerate(frames):
                cell = in_cell(scaled(im, scale), ox, oy, f"{figure} {clip}_{d} {picks[col]}")
                if d == "w":
                    cell = cell.transpose(Image.Transpose.FLIP_LEFT_RIGHT)
                sheet.paste(cell, (col * CELL_W * ZOOM, row * CELL_H * ZOOM))
            print(f"{figure} {clip}_{d}: scale {scale:.3f} at ({ox}, {oy})")
            anims.append((f"{clip}_{d}", False, [(c * CELL_W, row * CELL_H, CELL_W, CELL_H) for c in range(len(picks))], 12.0))
        sheet.save(out_dir / f"{clip}.png", optimize=True)
    if ZOOM > 1:
        return
    (out_dir / "sprite_frames.tres").write_text(tres(f"res://assets/characters/v2/druid/{figure}_skills/{{clip}}.png", anims), encoding="utf-8", newline="\n")


def hair_x(im: Image.Image) -> float:
    a = np.asarray(im).astype(int)
    hair = (a[..., 3] > 150) & (a[..., 0] > 95) & (a[..., 0] - a[..., 1] > 50) & (a[..., 2] < 90)
    hair[im.getbbox()[1] + 60 :] = False
    return float(np.where(hair)[1].mean())


def write_anchors(figure: str, counts: dict[str, int]) -> None:
    """Spreads the fist path of the 6-frame clips over the longer ones, in the new size, for carried items."""
    grow = BODY_HEIGHT[figure] / OLD_HEIGHT[figure]
    sole = FOOT_BELOW_CENTRE * 0.84 - 25  # below the player's origin, see the sprite offset in player.gd
    folder = REPO / "assets/characters"
    base = json.loads((folder / "hand_anchors.json").read_text(encoding="utf-8"))["jobs"]["druid"][figure]
    path = folder / "hand_anchor_overrides.json"
    over = json.loads(path.read_text(encoding="utf-8"))
    mine = over["jobs"].setdefault("druid", {}).setdefault(figure, {})
    side = {n: d for d, names in ALSO.items() for n in names}
    for name, count in counts.items():
        clip, d = name.split("_")
        if clip == "die":
            continue
        pts = np.array(base[f"{clip}_{d if clip == 'jump' else side.get(d, d)}"])
        pts = np.column_stack([pts[:, 0] * grow, sole + (pts[:, 1] - sole) * grow])
        if clip == "walk":
            at = np.arange(count) * len(pts) / count  # a loop
        else:
            at = np.linspace(0, len(pts) - 1, count)
        lo = at.astype(int)
        mix = (at - lo)[:, None]
        mine[name] = (pts[lo] * (1 - mix) + pts[(lo + 1) % len(pts)] * mix).round(1).tolist()
    for name in [n for n in counts if n.startswith("idle_") and figure in STAND_IN_WALK]:
        d = side.get(name[5:], name[5:])
        art = "e" if d == "w" else d
        mine[name] = [mine[f"walk_{d}"][WALKS[figure][art].index(STAND_IN_WALK[figure][art])]]
    path.write_text(json.dumps(over, separators=(",", ":")) + "\n", encoding="utf-8", newline="\n")


def match_tone(im: Image.Image, ref: Image.Image) -> Image.Image:
    """Gives hair and clothes the colours of the standing pose, frame by frame, so nothing shifts when he starts to walk."""

    def parts(pic: Image.Image) -> tuple[np.ndarray, np.ndarray, np.ndarray]:
        a = np.asarray(pic).astype(float)
        h = stand_height(pic)
        solid = a[..., 3] > 150
        sole = np.where(solid.any(1))[0][-1]
        y, x = np.mgrid[0 : a.shape[0], 0 : a.shape[1]]
        near = np.abs(x - hair_x(pic)) < h * 0.17
        hair = near & (y < sole - h * 0.79)
        torso = solid & near & (y > sole - h * 0.72) & (y < sole - h * 0.3)
        return a, hair, torso

    a, hair, torso = parts(im)
    b, ref_hair, ref_torso = parts(ref)
    out = a.copy()
    for where, mine, theirs in ((~hair, torso, ref_torso), (hair, hair & (a[..., 3] > 150), ref_hair & (b[..., 3] > 150))):
        p, q = a[mine][:, :3], b[theirs][:, :3]
        out[where, :3] = (a[where, :3] - p.mean(0)) * (q.std(0) / p.std(0)) + q.mean(0)
    return Image.fromarray(out.clip(0, 255).astype("uint8"), "RGBA")


def clear_white(im: Image.Image) -> Image.Image:
    """Her walk was cut out of a white sheet: removes the white left between limbs, in her hair and in the staff's crook.
    The clothes are cream, so away from the staff only neutral white counts."""
    from scipy import ndimage

    a = np.asarray(im).copy()
    rgb = a[..., :3].astype(int)
    low, spread = rgb.min(2), rgb.max(2) - rgb.min(2)
    hair = np.where((a[..., 3] > 150) & (rgb[..., 0] > 95) & (rgb[..., 0] - rgb[..., 1] > 50) & (rgb[..., 2] < 90))
    top = im.getbbox()[1]
    head = hair[0] < top + 45
    x = np.arange(a.shape[1])
    crook = np.abs(x - np.median(hair[1][head]))[None, :] > 22
    crook = crook & (np.arange(a.shape[0]) < top + 45)[:, None]
    white = ((low > 200) & (spread < 30)) | (crook & (low > 170) & (spread < 70))
    rim = ndimage.binary_dilation(white) & (low > 150) & (spread < 45)
    a[..., 3][white | rim] = 0
    return Image.fromarray(a, "RGBA")


def motion_frames(figure: str, clip: str, d: str) -> tuple[list[Image.Image], list[float], Image.Image]:
    """(frames, durations, standing frame that gives the scale; the first frame when the clip has its own)."""
    cn, folder = SIDES[d]
    src = art_item(f"druid.{figure}.motions", f"{MOTION_SRC}/{FIGURES[figure]}")
    if clip == "walk":
        pattern, picks = f"走路/{folder}/走路{cn} ({{}}).png", {n: 1.0 for n in WALKS[figure][d]}
    elif clip == "die":
        pattern, picks = f"死亡/{folder}/{{:02d}}.png", DEATH
    else:
        pattern = f"攻擊/{cn}/" + (f"德魯伊攻擊{cn} ({{}}).png" if figure == "male" else "{:02d}.png")
        picks = ATTACKS[figure] if clip == "attack" else {1: 25}
    frames = [Image.open(src / pattern.format(n)).convert("RGBA") for n in picks]
    if (figure, clip) == ("female", "walk"):
        frames = [clear_white(im) for im in frames]
    if (figure, clip, d) == ("female", "walk", "e"):
        for i, im in enumerate(frames):
            r, g, b, a = im.split()
            frames[i] = Image.merge("RGBA", [c.point(lambda v: max(0, v + HER_SIDE_WALK_TONE)) for c in (r, g, b)] + [a])
    if (figure, clip, d) == MATCH_BACK_WALK:
        ref = Image.open(src / f"攻擊/{cn}/德魯伊攻擊{cn} (1).png").convert("RGBA")
        frames = [match_tone(im, ref) for im in frames]
    stand = Image.open(src / pattern.format(1)).convert("RGBA") if clip != "walk" else frames[0]
    if (figure, d) == ("female", "s") and clip in ("attack", "die"):  # the staff in the hand that holds it while she walks
        frames, stand = [[im.transpose(Image.Transpose.FLIP_LEFT_RIGHT) for im in pics] for pics in (frames, [stand])]
        stand = stand[0]
    return frames, list(picks.values()), stand


def grow_jump(figure: str, out_dir: Path) -> list:
    """No new jump art: the old frames in the new size, so she does not shrink in the air."""
    grow = BODY_HEIGHT[figure] / OLD_HEIGHT[figure]
    order = ("s", "se", "e", "ne", "n", "nw", "w", "sw")
    sheet = Image.new("RGBA", (CELL_W * 6 * ZOOM, CELL_H * len(order) * ZOOM))
    anims = []
    for row, d in enumerate(order):
        regions = []
        olds = [Image.open(OUT_BODY / figure / f"jump_{d}_{i}.png").convert("RGBA") for i in range(6)]
        big = [im.resize((im.width * 4 // ZOOM, im.height * 4 // ZOOM), Image.Resampling.BICUBIC) for im in olds]
        if d == "s":  # the staff in the hand that holds it while she walks
            big = [im.transpose(Image.Transpose.FLIP_LEFT_RIGHT) for im in big]
        olds = slender(big, big[0], stand_height(big[0]), 88 * 4 - 1, 55 * 4, standing_cell("s" if d == "s" else "n" if "n" in d else "e"), (), JUMP_HEAD)
        for i, ticks in enumerate((8, 12, 9, 12, 9, 15)):
            small = resize_clean(olds[i], round(olds[i].width / 4 * grow) * ZOOM, round(olds[i].height / 4 * grow) * ZOOM)
            x, y = round(CELL_W / 2 - 55 * grow), round(CELL_H / 2 + FOOT_BELOW_CENTRE - 88 * grow)
            sheet.paste(in_cell(small, x, y, f"{figure} jump_{d}"), (i * CELL_W * ZOOM, row * CELL_H * ZOOM))
            regions.append((i * CELL_W, row * CELL_H, CELL_W, CELL_H, ticks))
        anims.append((f"jump_{d}", False, regions, 100.0))
    sheet.save(out_dir / "jump.png", optimize=True)
    return anims


def keeps_walk(figure: str) -> bool:
    """The game's walk.png stays unless the index says outright that the library's version is the one in use."""
    return not all(art_in_use(f"druid.{figure}.walk.{d}") for d in KEPT_WALKS.get(figure, ()))


def check_2x(figures: list[str]) -> None:
    """Call before the first write: the 2x walk of the game cannot be made again from the library."""
    for figure in figures:
        if keeps_walk(figure):
            raise SystemExit(f"The library's {figure} druid walk is not the one the game uses, so no 2x sheets were made. Leave {figure} out of --druid.")


def import_motions(figure: str) -> None:
    out_dir = OUT_BODY / f"{figure}_motions"
    if ZOOM > 1:
        check_2x([figure])
    out_dir.mkdir(parents=True, exist_ok=True)
    cols, order = 11, ("e", "w", "n", "s")
    anims = []
    for clip in ("walk", "attack", "idle") + (("die",) if figure == "female" else ()):
        cells: dict[str, list[Image.Image]] = {}
        times: dict[str, list[float]] = {}
        for d in ("e", "n", "s"):
            if clip == "idle" and figure in STAND_IN_WALK:
                cells[d], times[d] = [walk_cells[d][WALKS[figure][d].index(STAND_IN_WALK[figure][d])]], [25]
                continue
            frames, times[d], stand = motion_frames(figure, clip, d)
            walk = clip == "walk"
            game = Image.open(GAME_BODY / figure / f"{'walk' if walk else 'jump'}_{d}_0.png").convert("RGBA")
            _top, _bottom, game_x = body_metrics(game)
            measured = frames if walk else [stand]
            spans = [body_metrics(f) for f in measured]
            scale = BODY_HEIGHT[figure] / float(np.median([stand_height(f) for f in measured]))
            ground = max(b for _t, b, _x in spans)
            cells[d] = []
            if figure == "female" and clip in ("attack", "die"):
                ref = walk_cells[d][WALKS[figure][d].index(STAND_IN_WALK[figure][d])] if ZOOM == 1 else standing_cell(d)
                frames = slender(frames, stand, stand_height(stand), ground, spans[0][2], ref, UPRIGHT if clip == "die" else ())
            for im in frames:
                # The game moves a walker, so his head stays on one spot sideways; otherwise the feet do.
                x = round(CELL_W / 2 + (hair_x(game) - 55) - hair_x(im) * scale) if walk else round(CELL_W / 2 + (game_x - 55) - spans[0][2] * scale)
                y = round(CELL_H / 2 + FOOT_BELOW_CENTRE - (ground + 1) * scale)
                cells[d].append(in_cell(scaled(im, scale), x, y, f"{figure} {clip}_{d}"))
            print(f"{figure} {clip}_{d}: {len(frames)} frames, scale {scale:.3f}")
        if clip == "walk":
            walk_cells = dict(cells)
        cells["w"] = [c.transpose(Image.Transpose.FLIP_LEFT_RIGHT) for c in cells["e"]]
        times["w"] = times["e"]
        rows = {d: -(-len(cells[d]) // cols) for d in order}
        width = min(cols, max(len(c) for c in cells.values()))
        sheet = Image.new("RGBA", (CELL_W * width * ZOOM, CELL_H * sum(rows.values()) * ZOOM))
        top = 0
        for d in order:
            regions = []
            for i, cell in enumerate(cells[d]):
                at = (i % cols * CELL_W, (top + i // cols) * CELL_H)
                sheet.paste(cell, (at[0] * ZOOM, at[1] * ZOOM))
                regions.append((*at, CELL_W, CELL_H, times[d][i]))
            top += rows[d]
            fps = len(regions) / WALK_SEC if clip == "walk" else 100.0
            for name in (d, *ALSO.get(d, ())):
                anims.append((f"{clip}_{name}", clip in ("walk", "idle"), regions, fps))
        if clip == "walk" and keeps_walk(figure):
            print(f"{figure} walk.png kept: the index does not list the library's version as in use")
        else:
            sheet.save(out_dir / f"{clip}.png", optimize=True)
    if figure == "female":
        anims += grow_jump(figure, out_dir)
    if ZOOM > 1:
        return
    write_anchors(figure, {name: len(regions) for name, _loop, regions, _fps in anims})
    path = f"res://assets/characters/v2/druid/{figure}_motions/{{clip}}.png"
    (out_dir / "sprite_frames.tres").write_text(tres(path, anims), encoding="utf-8", newline="\n")


def import_portrait() -> None:
    src = art_item("druid.female.portrait", f"{MOTION_SRC}/女/立繪/德魯伊_女.png")
    (REPO / "assets/characters/v2/portraits/druid/female.png").write_bytes(src.read_bytes())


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
    src = art_item("druid.vfx", FX_SRC)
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
    wanted = sys.argv[1:] or ["body", "motions", "portrait", "wolf", "fx"]
    for part in wanted:
        if part in ("body", "motions"):
            for g in FIGURES:
                {"body": import_body, "motions": import_motions}[part](g)
        else:
            {"portrait": import_portrait, "wolf": import_wolf, "fx": import_fx}[part]()
