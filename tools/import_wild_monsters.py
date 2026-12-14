"""Import the wild monsters and bosses from the art library as sprite sheets (WILD-MON-01).

Four kinds of source art:
    seq     一般怪/<區域>/<名稱>/<待機|移動|攻擊|受擊|倒下>/01..04.png   640x576, feet at (320, 510)
    sheet   BOSS動畫序列圖/*_動畫4x4.png   rows: move, attack, ultimate, hit + fall
    caster  <待機與移動|空手魔法彈|法杖魔力束|亡靈召喚|受擊|倒下>/01...png   512x512, robe hem at (256, 457)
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
    python tools/import_wild_monsters.py [<src_root>]      default: 怪物 in the art library (tools/art_paths.py)
"""

from __future__ import annotations

import json
import sys
from pathlib import Path

import numpy as np
from PIL import Image
from scipy import ndimage

from art_paths import art_dir

REPO_ROOT = Path(__file__).resolve().parent.parent
OUT_DIR = REPO_ROOT / "assets" / "enemies" / "wild"
OUT_JSON = REPO_ROOT / "data" / "config" / "enemy_clips.json"

SPRITE_SCALE = 0.84  # same as the player's sprite
ALPHA_MIN = 20
COLS = 4
SEQ_ANIMS = [("idle", "待機"), ("move", "移動"), ("attack", "攻擊"), ("hit", "受擊"), ("die", "倒下")]

# id: (kind, source, idle height in world px, mirror the source so that it faces right)
MONSTERS = {
    "masked_swordsman": ("seq", "一般怪/蒼風草原/蒙面刀客", 58, False),
    "moving_statue": ("seq", "一般怪/幽影林地/移動雕像", 62, False),
    "blade_statue": ("seq", "一般怪/幽影林地/持刀雕像", 62, False),
    "smiling_monkey": ("single", "一般怪/monster_赤岩高原_微笑面具野猴.png", 46, True),
    "fierce_monkey": ("single", "一般怪/monster_赤岩高原_兇狠面具持刀猴.png", 58, False),
    "wild_spellbook": ("single", "一般怪/monster_星輝群峰_失控魔法書.png", 42, False),
    "angry_sprite": ("single", "一般怪/monster_星輝群峰_憤怒小精靈.png", 48, True),
    "corrupted_deer": ("single", "一般怪/monster_翡翠森境_受污染梅花鹿.png", 66, True),
    "corrupted_cub": ("single", "一般怪/monster_翡翠森境_受污染小熊.png", 50, True),
    "rogue_robot": ("seq", "一般怪/齒輪荒原/不受控機器人", 58, True),
    # At 58 px one stride covers exactly what the monster walks at its speed of 108 px/s.
    "masked_assassin": ("seq", "../素材盤點/蒙面黑衣人動畫小樣_2026-12-13_v2", 58, True),
    # Summoned by the skeleton mage; the wand points left in the source.
    "apprentice_skeleton": ("single", "一般怪/monster_星輝群峰_學徒小骷髏.png", 46, True),
    "boss_skeleton_mage": ("caster", "../素材盤點/骷髏魔法師全套動作_2026-12-14", 100, False),
    "boss_gorilla": ("sheet", "BOSS動畫序列圖/boss_赤岩高原_巨大肌肉黑猩猩_動畫4x4.png", 112, False),
    "boss_corrupted_bear": ("sheet", "BOSS動畫序列圖/boss_翡翠森境_受污染的狂暴巨熊_動畫4x4.png", 100, False),
    "boss_cursed_samurai": ("sheet", "BOSS動畫序列圖/boss_幽影林地_持妖刀的蒙面刀客_動畫4x4.png", 92, False),
}
# Milliseconds per frame from the artist's delivery notes. The third attack frame is the moment of the
# hit, so the first two have to add up to windup_sec in enemies_config.json.
HIT_MS, DIE_MS = [50, 80, 110, 120], [90, 110, 120, 550]
FRAME_MS = {
    "rogue_robot": {"idle": [170] * 4, "move": [210, 190, 210, 190], "attack": [250, 250, 80, 180], "hit": HIT_MS, "die": DIE_MS},
    "masked_assassin": {"idle": [170] * 4, "move": [160, 90, 160, 90], "attack": [150, 150, 80, 160], "hit": HIT_MS, "die": DIE_MS},
}
FRAME_MS["boss_skeleton_mage"] = {"idle": [220] * 4, "move": [150] * 4, "attack": [140, 180, 80, 140],
                                  "beam": [220, 300, 120, 200], "die": [160, 200, 550]}
# Glowing muzzle, palm or crystal at the moment of the shot: source pixels of the third attack frame.
MUZZLES = {
    "rogue_robot": {"attack": (149, 343)},
    "apprentice_skeleton": {"idle": (368, 804)},
    "boss_skeleton_mage": {"attack": (392, 369), "beam": (387, 371)},
}
CASTER_ANIMS = [("idle", "待機與移動", 4), ("move", "待機與移動", 4), ("attack", "空手魔法彈", 4), ("beam", "法杖魔力束", 4),
                ("ultimate", "亡靈召喚", 4), ("hit", "受擊", 1), ("die", "倒下", 3)]
MOVE_STRIPS = {
    "corrupted_deer": "走動動畫/翡翠森境/10幀版",
    "corrupted_cub": "走動動畫/翡翠森境/10幀版",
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


def load_single(path: Path) -> dict[str, list[Frame]]:
    a = load(path)
    xs = np.nonzero((a[..., 3] > 128).sum(0) >= 3)[0]
    return {"idle": [(a, int(xs.min() + xs.max()) // 2, bottom(a))]}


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


def main() -> None:
    src = art_dir(sys.argv[1] if len(sys.argv) > 1 else "怪物")
    OUT_DIR.mkdir(parents=True, exist_ok=True)
    clips = {}
    for mid, (kind, rel, height, mirror) in MONSTERS.items():
        anims = {"seq": load_seq, "caster": load_caster, "sheet": load_sheet, "single": load_single}[kind](src / rel)
        idle, _, feet_y = anims["idle"][0]
        scale = height / SPRITE_SCALE / (feet_y - top(idle))
        small = {name: [shrink(f, scale, mirror) for f in fs] for name, fs in anims.items()}
        fps = 0
        if mid in MOVE_STRIPS:
            small["move"], fps = load_strip(src / MOVE_STRIPS[mid], mid)
        sheet, meta = pack(small)
        if fps:
            meta["anims"]["move"]["fps"] = fps
        for name, ms in FRAME_MS.get(mid, {}).items():
            meta["anims"][name]["ms"] = ms
        for name, (x, y) in MUZZLES.get(mid, {}).items():
            _, fx, fy = anims[name][0]
            meta["anims"][name]["muzzle"] = [round((fx - x if mirror else x - fx) * scale, 1), round((y - fy) * scale, 1)]
        sheet.save(OUT_DIR / f"{mid}.png", optimize=True)
        clips[mid] = {"height": height, **meta}
        print(f"{mid:22s} {sheet.size} cell={meta['cell']} feet={meta['feet']}")
    OUT_JSON.write_text(
        json.dumps({"schema_version": 1, "sprite_scale": SPRITE_SCALE, "clips": clips}, ensure_ascii=False, indent=1) + "\n",
        encoding="utf-8",
        newline="\n",
    )


if __name__ == "__main__":
    main()
