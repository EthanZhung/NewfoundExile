"""Import the wild monsters and bosses from the art library as sprite sheets (WILD-MON-01).

Source art:
    motion  七隻怪物動作 master frames, per-action anchors and combat keyframes
    seq     一般怪/<區域>/<名稱>/<待機|移動|攻擊|受擊|倒下>/01..04.png   640x576, feet at (320, 510)
    sheet   BOSS動畫序列圖/*_動畫4x4.png   rows: move, attack, ultimate, hit + fall
    caster  <待機與移動|空手魔法彈|法杖魔力束|亡靈召喚|受擊|倒下>/01...png   512x512, robe hem at (256, 457)
    keyed   monster_<名稱>/<名稱>/<靜止呼吸|走路|發動攻擊|受到攻擊>/<動作> (n).png   640x360 on white with a grey
            ground shadow; both are cut away here (WILD-ANIM-09)
            monster_<名稱>/倒下/倒下 (1..6).png   512x512, already transparent, ground at y = 480 (generate2dsprite)
    single  one 2048x2048 picture; the game adds hops / lunges in code
MOVE_STRIPS replaces or adds the walk of a monster: one row of finished frames facing right, with
the cell size, feet and fps in 走動配置.json next to it.

Output (every monster faces RIGHT; the game mirrors it for the left):
    assets/enemies/wild/<id>.png          grid sheet, one row per animation
    data/config/enemy_clips.json          GENERATED: cell size, feet position and frames per animation;
                                          "muzzle" = where a shot leaves the picture, in sheet pixels from the feet

HEIGHTS is the idle body height in world pixels (the player is about 59). The sheets are stored at
the player's own pixel density, so a monster next to the player has pixels of the same size.

Usage:
    python tools/import_wild_monsters.py [<src_root>] [--motion-only | --fall-only] [--only <id> ...]      default: 怪物 in the art library (tools/art_paths.py)
"""

from __future__ import annotations

import json
from pathlib import Path

import numpy as np
from PIL import Image

from art_paths import art_dir

REPO_ROOT = Path(__file__).resolve().parent.parent
OUT_DIR = REPO_ROOT / "assets" / "enemies" / "wild"
OUT_JSON = REPO_ROOT / "data" / "config" / "enemy_clips.json"

SPRITE_SCALE = 0.84  # same as the player's sprite
ALPHA_MIN = 20
COLS = 4
SEQ_ANIMS = [("idle", "待機"), ("move", "移動"), ("attack", "攻擊"), ("hit", "受擊"), ("die", "倒下")]

# id: (kind, source, idle height in world px, mirror the source so that it faces right)
MOTION_DIR = "../素材盤點/七隻怪物動作_2026-12-19"
MONSTERS = {
    "masked_swordsman": ("seq", "一般怪/蒼風草原/蒙面刀客", 58, False),
    "moving_statue": ("seq", "一般怪/幽影林地/移動雕像", 62, False),
    "blade_statue": ("seq", "一般怪/幽影林地/持刀雕像", 62, False),
    "smiling_monkey": ("motion", MOTION_DIR, 46, False),
    "fierce_monkey": ("motion", MOTION_DIR, 58, False),
    "wild_spellbook": ("motion", MOTION_DIR, 42, False),
    "angry_sprite": ("motion", MOTION_DIR, 48, False),
    "corrupted_deer": ("keyed", "monster_翡翠森境_受污染梅花鹿", 66, False),
    "corrupted_cub": ("keyed", "monster_翡翠森境_受污染小熊", 50, False),
    "rogue_robot": ("motion", MOTION_DIR, 58, False),
    "masked_assassin": ("motion", MOTION_DIR, 58, False),
    "apprentice_skeleton": ("motion", MOTION_DIR, 46, False),
    "boss_skeleton_mage": ("caster", "../素材盤點/骷髏魔法師全套動作_2026-12-14", 100, False),
    "boss_gorilla": ("sheet", "BOSS動畫序列圖/boss_赤岩高原_巨大肌肉黑猩猩_動畫4x4.png", 112, False),
    "boss_corrupted_bear": ("sheet", "BOSS動畫序列圖/boss_翡翠森境_受污染的狂暴巨熊_動畫4x4.png", 100, False),
    "boss_cursed_samurai": ("sheet", "BOSS動畫序列圖/boss_幽影林地_持妖刀的蒙面刀客_動畫4x4.png", 92, False),
    "boss_bandit_chief": ("rows", "monster_蒼風草原_可怕的山賊頭目/總圖.png", 108, False),
    "boss_mech_titan": ("mech_rows", "monster_齒輪荒原_不受控的多功能大型機器人/總圖.png", 122, False),
}
# Milliseconds per frame from the artist's delivery notes. The third attack frame is the moment of the
# hit, so the first two have to add up to windup_sec in enemies_config.json.
HIT_MS, DIE_MS = [50, 80, 110, 120], [90, 110, 120, 550]
FRAME_MS = {
    "rogue_robot": {"attack": [250, 250, 80, 180], "hit": HIT_MS, "die": DIE_MS},
    "masked_assassin": {"attack": [150, 150, 80, 160], "hit": HIT_MS, "die": DIE_MS},
}
FRAME_MS["boss_skeleton_mage"] = {"idle": [220] * 4, "move": [150] * 4, "attack": [140, 180, 80, 140],
                                  "beam": [220, 300, 120, 200], "die": [160, 200, 550]}
# Frames of the white-background deliveries that go into the game (numbers as in the file names). Idle and walk are
# one seamless round each. Attack: two wind-up poses, the strike, the recovery. The deer's idle PNGs lack the first
# eight frames, so its idle comes from the GIF beside the folder, which has all thirty.
KEYED = {
    "corrupted_deer": ("受汙染梅花鹿", {"idle": range(1, 25), "move": range(12, 28), "attack": [4, 10, 12, 22], "hit": [6, 16, 21]}),
    "corrupted_cub": ("受污染小熊", {"idle": range(1, 21), "move": range(7, 30), "attack": [7, 10, 13, 20], "hit": [5, 8, 20]}),
}
KEYED_DIRS = {"idle": "靜止呼吸", "move": "走路", "attack": "發動攻擊", "hit": "受到攻擊"}
# The fall was drawn larger: (times the size of the other actions, x between the feet of its first frame).
KEYED_FALL = {
    "corrupted_deer": (1.16, 240), "corrupted_cub": (1.45, 292),
    "smiling_monkey": (1.25, 262), "fierce_monkey": (1.25, 262), "wild_spellbook": (1.3, 262),
    "angry_sprite": (1.32, 280), "apprentice_skeleton": (1.35, 278),
}
# Falls of the MOTION_DIR monsters (WILD-ANIM-10). Their other actions stay as shipped; see --fall-only.
FALL_DIRS = {
    "smiling_monkey": "monster_赤岩高原_微笑面具野猴", "fierce_monkey": "monster_赤岩高原_兇狠面具持刀猴",
    "wild_spellbook": "monster_星輝群峰_失控魔法書", "angry_sprite": "monster_星輝群峰_憤怒小精靈",
    "apprentice_skeleton": "monster_星輝群峰_學徒小骷髏",
}
FALL_MS = [90, 110, 120, 180, 260, 550]
FRAME_MS["boss_bandit_chief"] = {"idle": [220] * 4, "move": [120] * 6, "attack": [350, 250, 100, 200], "spin": [70] * 4,
                                 "weak": [620, 480], "die": FALL_MS}
FRAME_MS["boss_mech_titan"] = {"idle": [240] * 4, "move": [160] * 6, "attack": [300, 200, 100, 200], "salvo": [100] * 4,
                               "vent": [420, 420], "die": FALL_MS}
# A round of the walk takes one second, as with the ten-frame walks these replace.
KEYED_MS = {"corrupted_deer": {"idle": 100, "move": 60}, "corrupted_cub": {"idle": 100, "move": 45}}
# Glowing muzzle, palm or crystal at the moment of the shot: source pixels of the third attack frame.
MUZZLES = {
    "rogue_robot": {"attack": (490, 196)},
    "apprentice_skeleton": {"attack": (424, 152)},
    "wild_spellbook": {"attack": (403, 135)},
    "angry_sprite": {"attack": (392, 174)},
    "boss_mech_titan": {"attack": (505, 517)},
    "boss_skeleton_mage": {"attack": (392, 369), "beam": (387, 371)},
}
# One row of 768 px cells per delivery, feet at (384, 704): (row, first column, frames). The fall opens with the flinch.
ROW_CELL, ROW_FEET = 768, (384, 704)
ROW_ANIMS = {"idle": (0, 0, 4), "move": (1, 0, 6), "attack": (2, 0, 4), "ultimate": (3, 0, 2), "spin": (3, 2, 4),
             "weak": (3, 6, 2), "hit": (4, 0, 1), "die": (4, 0, 6)}
# He was drawn at a different size in each delivery (measured on the width of his hat): times this to match the idle.
# The robot stands still while he fires his missiles and lets off steam instead of catching his breath.
MECH_NAMES = {"spin": "salvo", "weak": "vent"}
ROW_SCALE = {
    "boss_bandit_chief": {"move": 1.29, "attack": 1.15, "ultimate": 1.09, "spin": 1.09, "weak": 1.09, "hit": 1.1, "die": 1.1},
    "boss_mech_titan": {"move": 1.21, "attack": 1.25, "ultimate": 1.02, "salvo": 1.02, "vent": 1.02, "hit": 1.12, "die": 1.12},
}
CASTER_ANIMS = [("idle", "待機與移動", 4), ("move", "待機與移動", 4), ("attack", "空手魔法彈", 4), ("beam", "法杖魔力束", 4),
                ("ultimate", "亡靈召喚", 4), ("hit", "受擊", 1), ("die", "倒下", 3)]
MOVE_STRIPS = {
    "boss_corrupted_bear": "走動動畫/翡翠森境/10幀版",
}
SHEET_ANIMS = {
    "idle": [(0, 0), (0, 3)],
    "move": [(0, 0), (0, 1), (0, 2), (0, 3)],
    "attack": [(1, 0), (1, 1), (1, 2), (1, 3)],
    "ultimate": [(2, 0), (2, 1), (2, 2), (2, 3)],
    "hit": [(3, 0)],
    "die": [(3, 0), (3, 1), (3, 2), (3, 3)],
}

Frame = tuple[np.ndarray, int, int]  # RGBA pixels, feet x, feet y


def clean(a: np.ndarray) -> np.ndarray:
    a = a.copy()
    a[a[..., 3] < ALPHA_MIN] = 0
    return a


def load(path: Path) -> np.ndarray:
    return clean(np.array(Image.open(path).convert("RGBA")))


def bottom(a: np.ndarray) -> int:
    """Last row with a real run of pixels (ignores single stray specks)."""
    rows = np.nonzero((a[..., 3] > 128).sum(1) >= 3)[0]
    return int(rows.max()) + 1


def top(a: np.ndarray) -> int:
    return int(np.nonzero((a[..., 3] > 128).sum(1) >= 3)[0].min())


def load_seq(folder: Path) -> dict[str, list[Frame]]:
    return {anim: [(load(folder / name / f"{i:02d}.png"), 320, 510) for i in range(1, 5)] for anim, name in SEQ_ANIMS}


def load_caster(folder: Path) -> dict[str, list[Frame]]:
    return {anim: [(load(folder / name / f"{i:02d}.png"), 256, 457) for i in range(1, n + 1)] for anim, name, n in CASTER_ANIMS}


def load_sheet(path: Path) -> dict[str, list[Frame]]:
    """Cut by connected shape, not by grid line, so a blade that crosses a line stays whole."""
    from scipy import ndimage

    a = load(path)
    cell = a.shape[0] // 4
    labels, n = ndimage.label(a[..., 3] > 0, structure=np.ones((3, 3)))
    centres = ndimage.center_of_mass(np.ones_like(labels), labels, range(1, n + 1))
    owner = np.full(n + 1, -1)
    for i, (cy, cx) in enumerate(centres, start=1):
        owner[i] = min(3, int(cy // cell)) * 4 + min(3, int(cx // cell))
    owner_map = owner[labels]
    cells: dict[tuple[int, int], Frame] = {}
    for row in range(4):
        for col in range(4):
            part = np.where((owner_map == row * 4 + col)[..., None], a, 0)
            cells[(row, col)] = (part, col * cell + cell // 2, bottom(part))
    return {anim: [cells[rc] for rc in rcs] for anim, rcs in SHEET_ANIMS.items()}


def load_rows(path: Path) -> dict[str, list[Frame]]:
    a = load(path)
    c = ROW_CELL
    return {anim: [(a[row * c : (row + 1) * c, i * c : (i + 1) * c], *ROW_FEET) for i in range(first, first + n)]
            for anim, (row, first, n) in ROW_ANIMS.items()}


def load_mech_rows(path: Path) -> dict[str, list[Frame]]:
    return {MECH_NAMES.get(anim, anim): frames for anim, frames in load_rows(path).items()}


def make_missile(folder: Path) -> None:
    """The falling missile of the big robot: two frames side by side, the nose on the lower edge."""
    sheet = Image.new("RGBA", (88, 100))
    for i in range(2):
        a = Image.open(folder / "飛彈" / f"飛彈 ({i + 1}).png").convert("RGBa").crop((40, 26, 216, 226))
        sheet.paste(a.resize((88, 100), Image.Resampling.LANCZOS).convert("RGBA").crop((22, 0, 66, 100)), (i * 44, 0))
    path = OUT_DIR.parent / "effects" / "mech_missile.png"
    path.parent.mkdir(exist_ok=True)
    sheet.save(path, optimize=True)


def load_single(path: Path) -> dict[str, list[Frame]]:
    a = load(path)
    xs = np.nonzero((a[..., 3] > 128).sum(0) >= 3)[0]
    return {"idle": [(a, int(xs.min() + xs.max()) // 2, bottom(a))]}


def cut_out(rgb: np.ndarray) -> tuple[np.ndarray, tuple[int, int]]:
    """Removes the white background and the grey ground shadow. Returns the RGBA picture and the shadow's centre.

    Glow and outline pixels were blended with the white: they get back their own colour and a soft alpha.
    """
    from scipy import ndimage

    c = rgb.astype(np.float32)
    low, chroma = c.min(2), c.max(2) - c.min(2)
    height = rgb.shape[0]
    labels, n = ndimage.label((low >= 232) & (chroma < 14), structure=np.ones((3, 3)))
    edge = set(np.unique(np.concatenate([labels[0], labels[-1], labels[:, 0], labels[:, -1]]))) - {0}
    white = np.isin(labels, list(edge))
    tint = (chroma > 7) & (c[..., 2] >= c.max(2) - 1)  # purple and blue light
    bright = tint & (chroma > 20) & (c[..., 2] > 190)
    for i, box in enumerate(ndimage.find_objects(labels), start=1):
        if i in edge:
            continue
        part = labels[box] == i
        grown = tuple(slice(max(0, s.start - 2), s.stop + 2) for s in box)
        ring = ndimage.binary_dilation(labels[grown] == i, iterations=2) & (labels[grown] != i)
        # Gaps between antlers, legs and arms are background too; teeth, claws and the white heart of a slash are not.
        paper = np.median(low[box][part]) >= 249 and np.median(chroma[box][part]) <= 4
        if part.sum() >= (3 if paper else 40) and bright[grown][ring].mean() < 0.5:
            white[box] |= part
    grey = (chroma < 16) & (low > 125) & (low < 232)
    grey[: int(height * 0.84)] = False
    labels, n = ndimage.label(grey)
    sizes = ndimage.sum(grey, labels, range(1, n + 1))
    shadow = np.isin(labels, [i + 1 for i, s in enumerate(sizes) if s >= 25])
    ys, xs = np.nonzero(shadow)
    centre = (int(xs.min() + xs.max()) // 2, int(ys.min() + ys.max()) // 2)
    band = np.zeros_like(shadow)
    band[ys.min() - 3 : ys.max() + 4, max(0, xs.min() - 3) : xs.max() + 4] = True
    shadow = ndimage.binary_propagation(shadow, mask=shadow | (band & (chroma < 34) & (low > 100)), structure=np.ones((3, 3)))

    gone = white | shadow
    alpha = np.where(gone, 0.0, 1.0)
    back = np.full(low.shape, 253.0, np.float32)
    rim = ndimage.binary_dilation(white, iterations=2) & ~gone
    haze = ndimage.binary_propagation(rim, mask=(rim | (tint & (low > 70))) & ~gone)
    alpha[haze] = np.clip((253 - low[haze]) / 170, 0, 1)
    dim = ndimage.binary_dilation(shadow, iterations=2) & ~gone & (chroma < 40)
    back[dim] = 172.0
    alpha[dim] = np.minimum(alpha[dim], np.clip((172 - low[dim]) / 110, 0, 1))
    # Crumbs: the shadow's dithered rim in the GIFs, and sparks smaller than one pixel of the game.
    labels, n = ndimage.label(alpha > 0, structure=np.ones((3, 3)))
    sizes = ndimage.sum(alpha > 0, labels, range(1, n + 1))
    weights = ndimage.sum(alpha, labels, range(1, n + 1))
    alpha[band & np.isin(labels, [i + 1 for i, s in enumerate(sizes) if s < 40])] = 0.0
    alpha[np.isin(labels, [i + 1 for i, w in enumerate(weights) if w < 14])] = 0.0
    a = np.maximum(alpha, 1e-3)[..., None]
    own = np.clip((c - (1 - a) * back[..., None]) / a, 0, 255)
    return clean(np.dstack([own, alpha * 255]).round().astype(np.uint8)), centre


def load_keyed(folder: Path, mid: str) -> dict[str, list[Frame]]:
    name, groups = KEYED[mid]
    anims = {}
    for anim, numbers in groups.items():
        action = KEYED_DIRS[anim]
        files = [folder / name / action / f"{action} ({i}).png" for i in numbers]
        if all(f.exists() for f in files) and mid + anim != "corrupted_deeridle":
            pictures = [np.array(Image.open(f).convert("RGB")) for f in files]
        else:
            gif = Image.open(folder / f"{name}-{action}.gif")
            pictures = []
            for i in numbers:
                gif.seek(i - 1)
                pictures.append(np.array(gif.convert("RGB")))
        cut = [cut_out(p) for p in pictures]
        # One foot point for the whole group, so that steps and leaps keep their height.
        fx, fy = cut[0][1][0], bottom(cut[0][0])
        anims[anim] = [(a, fx, fy) for a, _ in cut]
    anims["die"] = load_fall(folder, mid)
    return anims


def load_fall(folder: Path, mid: str) -> list[Frame]:
    return [(load(folder / "倒下" / f"倒下 ({i}).png"), KEYED_FALL[mid][1], 480) for i in range(1, len(FALL_MS) + 1)]


def action_scale(mid: str, anim: str, scale: float) -> float:
    scale *= ROW_SCALE.get(mid, {}).get(anim, 1.0)
    return scale / KEYED_FALL[mid][0] if anim == "die" and mid in KEYED_FALL else scale


def load_strip(folder: Path, mid: str) -> tuple[list[Frame], int]:
    meta = json.loads((folder / "走動配置.json").read_text(encoding="utf-8"))[mid]
    (w, h), (fx, fy) = meta["cell"], meta["feet"]
    a = load(folder / f"{mid}_move.png")
    if a.shape[:2] != (h, w * meta["cols"]) or meta["facing"] != "right":
        raise SystemExit(f"{mid}: the walk strip does not match 走動配置.json")
    return [(a[:, i * w : (i + 1) * w], fx, fy) for i in range(meta["cols"])], meta["fps"]


def shrink(frame: Frame, scale: float, mirror: bool) -> Frame:
    a, fx, fy = frame
    if mirror:
        a, fx = a[:, ::-1], a.shape[1] - fx
    # Pad so that the feet land exactly on an output pixel: no jitter between frames.
    step = 1.0 / scale
    left = int(np.ceil(fx / step))
    up = int(np.ceil(fy / step))
    right = int(np.ceil((a.shape[1] - fx) / step))
    down = int(np.ceil((a.shape[0] - fy) / step))
    box = (fx - left * step, fy - up * step, fx + right * step, fy + down * step)
    pad = int(np.ceil(step)) + 1
    img = Image.fromarray(np.pad(a, ((pad, pad), (pad, pad), (0, 0)))).convert("RGBa")
    img = img.resize((left + right, up + down), Image.Resampling.LANCZOS, box=tuple(v + pad for v in box)).convert("RGBA")
    out = np.array(img)
    alpha = out[..., 3]
    alpha[alpha < ALPHA_MIN] = 0
    alpha[alpha > 235] = 255
    out[alpha == 0] = 0
    return out, left, up


def pack(anims: dict[str, list[Frame]]) -> tuple[Image.Image, dict]:
    frames = [f for fs in anims.values() for f in fs]
    l = r = u = d = 1
    for a, fx, fy in frames:
        ys, xs = np.nonzero(a[..., 3])
        l, r = max(l, fx - int(xs.min())), max(r, int(xs.max()) + 1 - fx)
        u, d = max(u, fy - int(ys.min())), max(d, int(ys.max()) + 1 - fy)
    w, h = l + r, u + d
    cols = max(len(fs) for fs in anims.values())
    sheet = np.zeros((h * len(anims), w * cols, 4), np.uint8)
    clips = {}
    for row, (name, fs) in enumerate(anims.items()):
        clips[name] = {"row": row, "frames": len(fs)}
        for col, (a, fx, fy) in enumerate(fs):
            ys, xs = np.nonzero(a[..., 3])
            y0, y1, x0, x1 = ys.min(), ys.max() + 1, xs.min(), xs.max() + 1
            oy, ox = row * h + u - fy, col * w + l - fx
            sheet[oy + y0 : oy + y1, ox + x0 : ox + x1] = a[y0:y1, x0:x1]
    return Image.fromarray(sheet), {"cell": [w, h], "feet": [l, u], "cols": cols, "rows": len(anims), "anims": clips}


# Body heights on the 640x360 masters exclude floating gaps, smoke and spell effects.
BODY_PX = {
    "wild_spellbook": 204, "apprentice_skeleton": 270, "angry_sprite": 254, "masked_assassin": 231,
    "fierce_monkey": 284, "smiling_monkey": 245, "rogue_robot": 255,
}


def existing(mid: str, clip: dict, anim: str) -> list[Frame]:
    """The frames of an action as shipped, pixel for pixel."""
    sheet = np.array(Image.open(OUT_DIR / f"{mid}.png").convert("RGBA"))
    w, h = clip["cell"]
    row = clip["anims"][anim]
    y = row["row"] * h
    return [(sheet[y:y+h, i*w:(i+1)*w], *clip["feet"]) for i in range(row["frames"])]


def add_fall(src: Path, mid: str, clip: dict) -> tuple[Image.Image, dict]:
    """Adds (or replaces) the fall only: the masters of the other actions are no longer in the library."""
    scale = MONSTERS[mid][2] / SPRITE_SCALE / BODY_PX[mid]
    small = {name: existing(mid, clip, name) for name in clip["anims"] if name != "die"}
    small["die"] = [shrink(f, action_scale(mid, "die", scale), False) for f in load_fall(src / FALL_DIRS[mid], mid)]
    sheet, meta = pack(small)
    for name, anim in meta["anims"].items():
        anim.update({k: v for k, v in clip["anims"].get(name, {}).items() if k not in ("row", "frames")})
    meta["anims"]["die"]["ms"] = FALL_MS
    return sheet, {"height": clip["height"], **meta}


def load_motion(folder: Path, mid: str) -> dict[str, list[Frame]]:
    anchors = json.loads((folder / "inspection.json").read_text(encoding="utf-8"))["anchors"][mid]
    keys = json.loads((folder / "game/selection.json").read_text(encoding="utf-8"))[mid]
    # These two have a longer 360 ms hit reaction with a fourth pose for recovery.
    if mid in ("masked_assassin", "rogue_robot"):
        keys["hit"].append(29)
    frames = {}
    for name in ("idle", "move", "attack", "hit"):
        indices = range(1, 31) if name in ("idle", "move") else keys[name]
        frames[name] = [(load(folder / "master" / mid / name / f"{i:02d}.png"), *anchors[name]) for i in indices]
    return frames


LOADERS = {"seq": load_seq, "caster": load_caster, "sheet": load_sheet, "single": load_single, "rows": load_rows, "mech_rows": load_mech_rows}


def main() -> None:
    import argparse

    parser = argparse.ArgumentParser()
    parser.add_argument("src_root", nargs="?", default="怪物")
    parser.add_argument("--motion-only", action="store_true")
    parser.add_argument("--fall-only", action="store_true", help="only the falls of FALL_DIRS; every other frame stays")
    parser.add_argument("--only", nargs="*", default=None)
    args = parser.parse_args()
    src = art_dir(args.src_root)
    OUT_DIR.mkdir(parents=True, exist_ok=True)
    clips = json.loads(OUT_JSON.read_text(encoding="utf-8"))["clips"]
    for mid, (kind, rel, height, mirror) in MONSTERS.items():
        if args.only and mid not in args.only:
            continue
        if args.fall_only:
            if mid in FALL_DIRS:
                sheet, clips[mid] = add_fall(src, mid, clips[mid])
                sheet.save(OUT_DIR / f"{mid}.png", optimize=True)
                print(f"{mid:22s} {sheet.size} cell={clips[mid]['cell']} feet={clips[mid]['feet']} fall added")
            continue
        if kind == "motion":
            anims = load_motion(src / rel, mid)
            scale = height / SPRITE_SCALE / BODY_PX[mid]
        elif args.motion_only:
            continue
        else:
            anims = load_keyed(src / rel, mid) if kind == "keyed" else LOADERS[kind](src / rel)
            idle, _, feet_y = anims["idle"][0]
            scale = height / SPRITE_SCALE / (feet_y - top(idle))
        small = {name: [shrink(f, action_scale(mid, name, scale), mirror) for f in fs] for name, fs in anims.items()}
        if kind == "motion" and "die" in FRAME_MS.get(mid, {}):
            small["die"] = existing(mid, clips[mid], "die")
        elif mid in FALL_DIRS:
            small["die"] = [shrink(f, action_scale(mid, "die", scale), mirror) for f in load_fall(src / FALL_DIRS[mid], mid)]
        fps = 0
        if mid in MOVE_STRIPS:
            small["move"], fps = load_strip(src / MOVE_STRIPS[mid], mid)
        sheet, meta = pack(small)
        if kind == "motion":
            for name in ("idle", "move"):
                meta["anims"][name]["ms"] = [100] * len(small[name])
        if fps:
            meta["anims"]["move"]["fps"] = fps
        for name, ms in KEYED_MS.get(mid, {}).items():
            meta["anims"][name]["ms"] = [ms] * len(small[name])
        if mid in KEYED_FALL:
            meta["anims"]["die"]["ms"] = FALL_MS
        for name, ms in FRAME_MS.get(mid, {}).items():
            meta["anims"][name]["ms"] = ms
        for name, (x, y) in MUZZLES.get(mid, {}).items():
            _, fx, fy = anims[name][0]
            size = action_scale(mid, name, scale)
            meta["anims"][name]["muzzle"] = [round((fx - x if mirror else x - fx) * size, 1), round((y - fy) * size, 1)]
        sheet.save(OUT_DIR / f"{mid}.png", optimize=True)
        if kind == "mech_rows":
            make_missile((src / rel).parent)
        # The nameplate and HP bar must clear hovering bodies, wings and idle effects.
        if kind == "motion":
            extent = max(fy - top(a) for name in ("idle", "move") for a, _, fy in small[name])
            height = max(height, int(np.ceil(extent * SPRITE_SCALE)))
        clips[mid] = {"height": height, **meta}
        print(f"{mid:22s} {sheet.size} cell={meta['cell']} feet={meta['feet']}")
    OUT_JSON.write_text(
        json.dumps({"schema_version": 1, "sprite_scale": SPRITE_SCALE, "clips": clips}, ensure_ascii=False, indent=1) + "\n",
        encoding="utf-8",
        newline="\n",
    )


if __name__ == "__main__":
    main()
