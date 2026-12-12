"""Build the walkable Star Ring City (PR-18) and the world map image from the art library.

Star Ring City uses the finished composition as one painted ground. This script adds what the
painting lacks:
  - a 32 px walk grid, so walls, gates, flower beds, stalls and lamps block the player
  - cut-outs of everything tall, drawn again above the player when the player stands behind it
  - the two city NPCs, reduced to the size of the other NPCs

Usage (from the project root, needs Pillow, numpy and opencv-python):
    python tools/build_star_ring_city.py [<art library root>] [<preview folder>]
The library root defaults to the one in tools/art_paths.py.
"""
import json
import os
import sys

import cv2
import numpy as np
from PIL import Image

from art_paths import art_dir

ART = art_dir(sys.argv[1] if len(sys.argv) > 1 else "")
PREVIEW = sys.argv[2] if len(sys.argv) > 2 else ""
TILE = 32
ORIGIN = (813, 505)  # pixel of the painting that sits on the middle of CORE_TILE
CITY = "assets/star_ring_city"
LAYOUT = "assets/maps/layouts/star_ring_city.json"

# Ground inside the walls, clockwise from the north gate (painting pixels).
GROUND = [
    (780, 172), (850, 172), (850, 214), (1155, 214), (1235, 318), (1262, 318), (1300, 322), (1322, 362),
    (1358, 372), (1362, 372), (1362, 668), (1345, 690), (1322, 712), (1276, 712), (1262, 690), (1238, 690),
    (1172, 780), (850, 780), (850, 842), (780, 842), (780, 780), (460, 780), (392, 690), (368, 690),
    (352, 712), (306, 712), (285, 690), (268, 668), (268, 372), (274, 372), (312, 362), (330, 322), (368, 318), (392, 318),
    (472, 214), (780, 214),
]

# Places on the ground that block walking (painting pixels).
BLOCKED = [
    [(700, 478), (740, 440), (886, 440), (926, 478), (880, 545), (813, 560), (746, 545)],  # atlas portal
    [(567, 240), (743, 240), (743, 294), (567, 294)],  # armillary sphere bed
    [(884, 240), (1066, 240), (1066, 294), (884, 294)],  # gear bed
    [(1120, 412), (1308, 412), (1308, 496), (1120, 496)],  # forest goddess bed
    [(376, 506), (406, 506), (406, 538), (376, 538)],  # pillar of the social plaza
    [(464, 528), (490, 528), (490, 553), (464, 553)],  # bush
    [(545, 728), (712, 728), (712, 812), (545, 812)],  # storage stall, crates and chest
    [(928, 728), (1152, 728), (1152, 812), (928, 812)],  # supply stalls
    [(470, 214), (560, 214), (440, 318), (392, 318)],  # north-west flower bed
    [(1068, 214), (1157, 214), (1236, 318), (1186, 290)],  # north-east flower bed
]

# Lamp posts: foot of each lamp (painting pixels).
LAMPS = [
    (492, 360), (576, 325), (740, 299), (893, 300), (1060, 325), (1142, 364), (1194, 558),
    (440, 606), (514, 661), (669, 712), (528, 757), (960, 713), (1120, 663), (1165, 771),
]

# Tall things the player can walk behind: name -> (rectangle around it, y of its foot).
TALL = {
    "atlas_portal": ((700, 325, 926, 572), 520),
    "armillary": ((604, 180, 682, 292), 290),
    "gear": ((930, 192, 1016, 290), 288),
    "goddess": ((1166, 372, 1248, 490), 470),
    "pillar": ((374, 494, 408, 541), 530),
    "gate_south": ((722, 655, 904, 850), 840),
    "gate_southwest": ((252, 553, 396, 735), 706),
    "gate_southeast": ((1230, 556, 1384, 738), 706),
    "storage": ((543, 692, 712, 808), 780),
    "supply": ((928, 666, 1152, 806), 780),
}

# Outlines drawn by hand where the automatic cut-out cannot tell the object from its surroundings.
OUTLINES = {
    "armillary": [
        [(643 + 36 * np.cos(t), 216 + 35 * np.sin(t)) for t in np.linspace(0, 2 * np.pi, 40)],
        [(628, 240), (658, 240), (668, 256), (690, 262), (693, 280), (680, 289), (608, 289), (598, 280), (600, 262), (620, 256)],
    ],
    "goddess": [[
        (1212, 376), (1226, 378), (1243, 393), (1245, 410), (1240, 433), (1256, 453), (1233, 480), (1190, 480),
        (1166, 458), (1176, 447), (1181, 430), (1168, 413), (1170, 398), (1196, 380)]],
}
LAMP_OUTLINE = [
    [(-12, -42), (-6, -42), (-3, -36), (-3, -20), (-10, -13), (-16, -20), (-16, -36)],
    [(-12, -40), (-10, -47), (-3, -50), (4, -47), (9, -40), (3, -40), (-3, -44), (-8, -40)],
    [(2, -46), (9, -42), (10, -2), (1, -2)],
    [(8, -41), (15, -38), (14, -16), (8, -12)],
    [(-13, 0), (-4, -6), (12, -6), (16, 1), (6, 5), (-8, 5)],
]

CELLS = {
    "spawn": (0, 3),
    "atlas": (0, 1),
    "stash": (-10, 7),
    "merchant": (3, 5),
    "origin": (-13, 3),
    "gate_village_mage": (0, -10),
    "gate_village_warrior": (15, -5),
    "gate_village_mechanist": (15, 6),
    "gate_village_lancer": (0, 10),
    "gate_village_druid": (-15, 6),
    "gate_village_ninja": (-15, -5),
}


def cell_box(i, j):
    x = ORIGIN[0] - TILE // 2 + i * TILE
    y = ORIGIN[1] - TILE // 2 + j * TILE
    return x, y, x + TILE, y + TILE


def polygon(shape, pts):
    m = np.zeros(shape, np.uint8)
    cv2.fillPoly(m, [np.array(pts, np.int32)], 1)
    return m


def cut_out(rgb, rect, shape=None):
    """Separates a tall object from the pavement inside `rect`. `shape` is a rough outline of it."""
    x0, y0, x1, y1 = rect
    pad = 14
    X0, Y0 = max(0, x0 - pad), max(0, y0 - pad)
    X1, Y1 = min(rgb.shape[1], x1 + pad), min(rgb.shape[0], y1 + pad)
    if shape is not None:
        keep = np.zeros((Y1 - Y0, X1 - X0), np.uint8)
        for pts in shape:
            cv2.fillPoly(keep, [(np.array(pts) - (X0, Y0)).astype(np.int32)], 1)
        return (X0, Y0, X1, Y1), keep * 255
    part = cv2.cvtColor(rgb[Y0:Y1, X0:X1], cv2.COLOR_RGB2BGR)
    mask = np.zeros(part.shape[:2], np.uint8)
    cv2.grabCut(part, mask, (x0 - X0, y0 - Y0, x1 - x0, y1 - y0), np.zeros((1, 65)), np.zeros((1, 65)), 8,
                cv2.GC_INIT_WITH_RECT)
    keep = np.isin(mask, (cv2.GC_FGD, cv2.GC_PR_FGD)).astype(np.uint8)
    n, lab, stats, _ = cv2.connectedComponentsWithStats(keep, connectivity=8)
    for k in range(1, n):  # drop loose specks of pavement
        if stats[k, cv2.CC_STAT_AREA] < 60:
            keep[lab == k] = 0
    return (X0, Y0, X1, Y1), keep * 255


def build_npc(src, out, height):
    im = np.array(Image.open(src).convert("RGB"))
    # The library image is a 96x96 sprite enlarged to 2048: read the middle of every cell.
    n = 96
    step = im.shape[0] / n
    idx = ((np.arange(n) + 0.5) * step).astype(int)
    small = im[idx][:, idx]
    # The backdrop is a soft grey; the figure has a dark outline, so flood in from the border.
    f = small.astype(int)
    grey = (np.ptp(f, axis=2) < 34) & (f.mean(axis=2) > 95) & (f.mean(axis=2) < 200)
    flood = np.zeros((n, n), bool)
    stack = [(y, x) for y in range(n) for x in range(n) if (y in (0, n - 1) or x in (0, n - 1))]
    while stack:
        y, x = stack.pop()
        if 0 <= y < n and 0 <= x < n and not flood[y, x] and grey[y, x] or (
                0 <= y < n and 0 <= x < n and not flood[y, x] and (y < 3 or x < 3 or y > n - 4 or x > n - 4)):
            flood[y, x] = True
            stack += [(y + 1, x), (y - 1, x), (y, x + 1), (y, x - 1)]
    alpha = (~flood).astype(np.uint8)
    cnt, lab, stats, _ = cv2.connectedComponentsWithStats(alpha, connectivity=8)
    big = 1 + int(np.argmax(stats[1:, cv2.CC_STAT_AREA]))
    alpha = (lab == big).astype(np.uint8) * 255
    rgba = Image.fromarray(np.dstack([small, alpha]), "RGBA")
    rgba = rgba.crop(rgba.getbbox())
    w = round(rgba.width * height / rgba.height)
    # Premultiplied reduction keeps the outline dark, then a hard edge like the other NPCs.
    a = np.array(rgba).astype(np.float32)
    a[..., :3] *= a[..., 3:] / 255.0
    r = cv2.resize(a, (w, height), interpolation=cv2.INTER_AREA)
    solid = r[..., 3] > 110
    rgb = np.where(r[..., 3:] > 0, r[..., :3] * 255.0 / np.maximum(r[..., 3:], 1), 0)
    res = np.dstack([np.clip(rgb, 0, 255), solid * 255]).astype(np.uint8)
    canvas = Image.new("RGBA", (max(48, w + 4), 56))
    canvas.alpha_composite(Image.fromarray(res, "RGBA"), ((canvas.width - w) // 2, 54 - height))
    canvas.save(out)


def main():
    os.makedirs(CITY, exist_ok=True)
    os.makedirs("assets/ui", exist_ok=True)
    ground = Image.open(f"{ART}/地圖/星環城/精修/星環城場景_精修構圖.png").convert("RGB")
    ground.save(f"{CITY}/ground.png", optimize=True)
    rgb = np.array(ground)
    h, w = rgb.shape[:2]

    tall = dict(TALL)
    for k, (x, y) in enumerate(LAMPS):
        tall[f"lamp_{k}"] = ((x - 33, y - 64, x + 24, y + 4), y - 4)
    sheet = np.zeros((h, w, 4), np.uint8)
    overlays = []
    for name, (rect, foot) in tall.items():
        shape = OUTLINES.get(name)
        if name.startswith("lamp_"):
            lx, ly = LAMPS[int(name[5:])]
            shape = [[(lx + a, ly + b) for a, b in pts] for pts in LAMP_OUTLINE]
        (x0, y0, x1, y1), alpha = cut_out(rgb, rect, shape)
        ys, xs = np.where(alpha > 0)
        if len(ys) == 0:
            raise SystemExit(f"nothing cut out for {name}")
        bx0, by0, bx1, by1 = x0 + xs.min(), y0 + ys.min(), x0 + xs.max() + 1, y0 + ys.max() + 1
        piece = np.dstack([rgb[by0:by1, bx0:bx1], alpha[by0 - y0:by1 - y0, bx0 - x0:bx1 - x0]])
        area = sheet[by0:by1, bx0:bx1]
        area[piece[..., 3] > 0] = piece[piece[..., 3] > 0]
        overlays.append({"name": name, "rect": [int(bx0), int(by0), int(bx1 - bx0), int(by1 - by0)], "foot_y": foot})
    Image.fromarray(sheet, "RGBA").save(f"{CITY}/tall.png", optimize=True)

    free = polygon((h, w), GROUND)
    for pts in BLOCKED:
        free[polygon((h, w), pts) > 0] = 0
    walkable = []
    for j in range(-16, 16):
        for i in range(-26, 27):
            x0, y0, x1, y1 = cell_box(i, j)
            if x0 < 0 or y0 < 0 or x1 > w or y1 > h:
                continue
            if free[y0:y1, x0:x1].mean() >= 0.62:
                walkable.append((i, j))
    walk = set(walkable) | {CELLS[k] for k in CELLS if k.startswith("gate_")}
    for x, y in LAMPS:
        walk.discard(((x - ORIGIN[0] + TILE // 2) // TILE, (y - 4 - ORIGIN[1] + TILE // 2) // TILE))
    walk.discard(CELLS["atlas"])
    # Keep only what can be reached from the spawn point.
    seen, todo = {CELLS["spawn"]}, [CELLS["spawn"]]
    while todo:
        i, j = todo.pop()
        for c in ((i + 1, j), (i - 1, j), (i, j + 1), (i, j - 1)):
            if c in walk and c not in seen:
                seen.add(c)
                todo.append(c)
    barriers = {(i + a, j + b) for i, j in seen for a in (-1, 0, 1) for b in (-1, 0, 1)} - seen
    for k, c in CELLS.items():
        if k != "atlas" and c not in seen:
            raise SystemExit(f"{k} {c} cannot be reached")
    layout = {
        "scene_id": "star_ring_city",
        "name": "星環城",
        "tile_pixels": TILE,
        "coordinate_origin": "CORE_TILE",
        "ground": {"texture": "star_ring_city_ground", "tall_texture": "star_ring_city_tall",
                   "origin": list(ORIGIN), "size": [w, h]},
        "walkable": [list(c) for c in sorted(seen)],
        "outer_barriers": [list(c) for c in sorted(barriers)],
        "boundary_tiles": [],
        "landmarks_and_interactions": {k: list(v) for k, v in CELLS.items()},
        "lights": [],
        "overlays": overlays,
    }
    with open(LAYOUT, "w", encoding="utf-8", newline="\n") as fh:
        json.dump(layout, fh, ensure_ascii=False, separators=(",", ":"))
        fh.write("\n")

    build_npc(f"{ART}/角色/NPC/npc_星環城_倉庫管理員.png", f"{CITY}/stash_keeper.png", 50)
    build_npc(f"{ART}/角色/NPC/npc_星環城_補給商人.png", f"{CITY}/supply_merchant.png", 50)
    Image.open(f"{ART}/地圖/世界大地圖/世界大地圖_構圖稿.png").convert("RGB").save(
        "assets/ui/world_map.webp", quality=92, method=6)
    print(f"walkable {len(seen)} cells, {len(barriers)} barriers, {len(overlays)} cut-outs")

    if PREVIEW:
        dim = (rgb * 0.45).astype(np.uint8)
        for i, j in seen:
            x0, y0, x1, y1 = cell_box(i, j)
            dim[y0 + 1:y1 - 1, x0 + 1:x1 - 1] = (rgb[y0 + 1:y1 - 1, x0 + 1:x1 - 1] * 0.75 + np.array([0, 60, 0])).clip(0, 255)
        for c in CELLS.values():
            x0, y0, x1, y1 = cell_box(*c)
            dim[y0 + 6:y1 - 6, x0 + 6:x1 - 6] = (255, 60, 60)
        Image.fromarray(dim).save(f"{PREVIEW}/grid.png")
        back = Image.new("RGBA", (w, h), (255, 0, 255, 255))
        back.alpha_composite(Image.fromarray(sheet, "RGBA"))
        back.save(f"{PREVIEW}/tall.png")
        npc = Image.new("RGBA", (130, 60), (120, 120, 130, 255))
        for k, f in enumerate(("stash_keeper", "supply_merchant")):
            npc.alpha_composite(Image.open(f"{CITY}/{f}.png"), (k * 64, 2))
        npc.resize((780, 360), 0).save(f"{PREVIEW}/npc.png")


main()
