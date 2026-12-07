"""Render the two original novice pixel sprites using a shared eight-direction rig."""

from __future__ import annotations

import json
import math
from pathlib import Path
from typing import NamedTuple

from PIL import Image, ImageDraw


CANVAS = (110, 99)
GROUND = (55, 88)
DIRECTIONS = ("s", "se", "e", "ne", "n", "nw", "w", "sw")
MOTIONS = {"idle": 1, "walk": 6, "jump": 6, "attack": 6, "die": 6}
INK = "#2a222b"
SKIN = ("#a7624f", "#d68e68", "#f3b994", "#fbd2a6")
BOOT = ("#3c2830", "#68463a", "#9f7050")
PANTS = ("#34333b", "#555561", "#777786")


class Outfit(NamedTuple):
    cloth: tuple[str, str, str]
    trim: tuple[str, str, str]
    hair: tuple[str, str, str, str]
    iris: str
    cape: bool


OUTFITS = {
    "male": Outfit(("#762e2f", "#aa4d3d", "#d77b55"), ("#9e7e68", "#d6b89b", "#f0dbb4"),
                   ("#342329", "#573533", "#875041", "#b37755"), "#563d34", False),
    "female": Outfit(("#634d77", "#967dae", "#c5a9d8"), ("#87736b", "#cbb399", "#ead7b6"),
                     ("#23263c", "#303d5c", "#4a5e81", "#617da2"), "#4c596e", True),
}


def draw_sprite(outfit: Outfit, direction: str, motion: str, frame: int) -> tuple[Image.Image, tuple[int, int]]:
    angle = DIRECTIONS.index(direction) * math.tau / 8
    c, s = math.cos(angle), math.sin(angle)
    if abs(c) < 0.01:
        c = 0
    if abs(s) < 0.01:
        s = 0
    walk = (0, 1, 0.72, 0, -1, -0.72)[frame] if motion == "walk" else 0
    lift = (0, 4, 10, 12, 7, 1)[frame] if motion == "jump" else 0
    strike = (0, -0.52, 0.65, 1, 0.55, 0.16)[frame] if motion == "attack" else 0
    collapse = (0, 0.13, 0.35, 0.63, 0.85, 1)[frame] if motion == "die" else 0
    bob = (0, 1, 2, 1, 0, 1)[frame] if motion == "walk" else 0
    center_y = GROUND[1] - lift - bob
    image = Image.new("RGBA", CANVAS)
    pen = ImageDraw.Draw(image)

    def point(x: float, y: float) -> tuple[int, int]:
        # Fall sideways on the ground plane. Horizontal poses are foreshortened.
        alpha = collapse * 1.42 * (-1 if s < 0 else 1)
        return (
            round(GROUND[0] + x * math.cos(alpha) - y * math.sin(alpha) * 0.69),
            round(center_y + (x * math.sin(alpha) + y * math.cos(alpha)) * (1 - 0.40 * collapse) - 6 * collapse),
        )

    def poly(points, fill, outline=None):
        pen.polygon([point(*p) for p in points], fill=fill, outline=outline)

    def line(points, fill, width=1):
        pen.line([point(*p) for p in points], fill=fill, width=width)

    def dot(x, y, fill):
        pen.point(point(x, y), fill=fill)

    def capsule(a, b, width, base, light):
        ax, ay = a
        bx, by = b
        length = max(1, math.hypot(bx - ax, by - ay))
        dx, dy = (by - ay) * width / length, (ax - bx) * width / length
        poly([(ax - dx, ay - dy), (ax + dx, ay + dy), (bx + dx, by + dy), (bx - dx, by - dy)], base, INK)
        line([(ax - dx * 0.38, ay - dy * 0.38), (bx - dx * 0.38, by - dy * 0.38)], light)

    def leg(side):
        stride = walk * side
        step = 5 * max(0, stride)
        x = side * (4.4 + abs(c)) + s * (stride * 7 + 2 * collapse)
        hip = (side * (3.8 + 2 * abs(c)), -24)
        knee = (x * 0.72 + 3 * s * bool(lift), -13 - step * 0.7 - 4 * bool(lift))
        ankle = (x, -5 - step - 3 * bool(lift) + side * s * 1.8)
        capsule(hip, knee, 4.5, PANTS[1], PANTS[2])
        capsule(knee, ankle, 3.8, PANTS[0], PANTS[1])
        ax, ay = ankle
        toes = ax + 4.8 * s
        poly([(ax - 3, ay - 4), (ax + 3, ay - 4), (toes + 4, ay + 2),
              (toes + 3, ay + 5), (ax - 4, ay + 5), (ax - 4, ay)], BOOT[1], INK)
        line([(ax - 2, ay - 2), (ax + 2, ay - 2)], BOOT[2])
        line([(toes - 1, ay + 2), (toes + 2, ay + 2)], BOOT[2])

    def arm(side):
        near = side == (1 if s >= 0 else -1)
        side_x = side * (6.5 + 3.7 * abs(c))
        y = -41 + 2.1 * side * s
        thrust = max(0, strike) if near else 0
        swing = -walk * side * 4
        windup = min(0, strike) if near else 0
        hand = (side_x + side * (0.8 + 2.7 * thrust) + s * (swing + 11 * thrust + 9 * windup),
                -22 + 2.1 * side * s - 6 * bool(lift) - 10 * thrust + 4 * windup)
        shoulder = (side_x * 0.82, y)
        elbow = ((shoulder[0] + hand[0]) * .5 + side * 1.5, y + 8)
        capsule(shoulder, elbow, 3.5, outfit.trim[1], outfit.trim[2])
        capsule(elbow, hand, 2.4, SKIN[1], SKIN[2])
        hx, hy = hand
        poly([(hx - 2, hy - 2), (hx + 2, hy - 2), (hx + 3, hy), (hx + 1, hy + 3),
              (hx - 2, hy + 2), (hx - 3, hy)], SKIN[2], SKIN[0])
        dot(hx + 1, hy, SKIN[3])
        return point(hx, hy)

    near = 1 if s >= 0 else -1
    leg(-near)
    leg(near)
    arm(-near)

    waist = 6.3 + 2.7 * abs(c)
    shoulder = waist + 2
    lean = s * (3 * strike + 2 * bool(lift)) + (1 - abs(s)) * walk * 1.1
    poly([(-shoulder, -39), (-6 + lean, -45), (7 + lean, -45),
          (shoulder, -39), (waist, -23), (-waist, -23)], outfit.cloth[1], INK)
    poly([(-shoulder + 1, -38), (-6, -43), (-3, -42), (-5, -28), (-waist + 1, -24)], outfit.cloth[0])
    front_x = s * 5 + lean
    if c > 0.12:
        poly([(front_x - 4, -43), (front_x + 4, -43), (front_x + 2, -33),
              (front_x + 3, -26), (front_x - 2, -26)], outfit.trim[2])
        line([(front_x, -39), (front_x, -34)], outfit.trim[0])
        dot(front_x + 3, -31, outfit.cloth[2])
    else:
        line([(-3 + lean, -41), (s * 3, -33), (1, -26)], outfit.cloth[2])
    if outfit.cape:
        cape_tail = 4.5 * s + 2 * walk
        poly([(-shoulder + lean, -40), (-6 + lean, -46), (6 + lean, -46),
              (shoulder + lean, -40), (shoulder + 1 + cape_tail, -34),
              (3 + cape_tail, -32), (-1 + cape_tail, -34), (-shoulder + cape_tail, -33)], outfit.cloth[0], INK)
        poly([(-shoulder + 1 + lean, -40), (-6 + lean, -44), (6 + lean, -44),
              (shoulder + lean, -39), (shoulder + cape_tail, -35), (4 + cape_tail, -34),
              (-shoulder + 1 + cape_tail, -35)], outfit.cloth[2])
        line([(-5 + lean, -43), (-7 + cape_tail, -37), (-9 + cape_tail, -35)], outfit.cloth[1])
        if c > -0.25:
            clasp = 5 * s
            poly([(clasp, -41), (clasp + 2, -39), (clasp, -37), (clasp - 2, -39)], "#e3ba7a", "#8a694f")
    poly([(-waist, -27), (waist - 1, -28), (waist, -24), (-waist + 1, -23)], BOOT[0], INK)
    if c > -0.25:
        line([(front_x - 1, -25), (front_x + 2, -25)], "#e4bb7a", 2)
        dot(front_x, -25, BOOT[0])
    if not outfit.cape:
        poly([(-waist + 1, -26), (-waist + 5, -25), (-waist + 5, -20), (-waist + 1, -20)], BOOT[1], INK)
        dot(-waist + 3, -24, BOOT[2])

    hand_anchor = arm(near)
    hx = 1.5 * s + lean
    hy = -55

    def head(points, fill, outline=None):
        poly([(hx + x, hy + y) for x, y in points], fill, outline)

    def head_line(points, fill):
        line([(hx + x, hy + y) for x, y in points], fill)

    facing_away = c < -0.3
    side_view = abs(s) > 0.8
    head([(-4, 6), (4, 6), (4, 12), (-3, 12)], SKIN[1], SKIN[0])
    if outfit.cape:
        head([(-12,-6),(-9,-11),(-4,-14),(4,-14),(10,-10),(13,-4),(12,8),
              (8,11),(5,8),(-6,9),(-10,11),(-13,8)], outfit.hair[1], INK)
        head([(-11,-6),(-7,-11),(-3,-12),(-5,8),(-9,10),(-12,6)], outfit.hair[2])
    else:
        head([(-12,-3),(-10,-10),(-6,-11),(-3,-15),(1,-13),(6,-12),(10,-10),
              (12,-6),(13,-3),(10,5),(5,8),(-6,8),(-10,4)], outfit.hair[1], INK)

    if not facing_away:
        face_x = 4 * s
        chin = 2 if side_view else 5.3
        head([(face_x - 8, -4), (face_x + 7, -5), (face_x + 7.5, 2),
              (face_x + chin, 8), (face_x - 4, 8), (face_x - 7, 5)], SKIN[1], SKIN[0])
        head([(face_x - 6, -3), (face_x + 6, -3), (face_x + 6, 3),
              (face_x + 4, 6), (face_x - 3, 7), (face_x - 6, 4)], SKIN[2])
        for eye in ((face_x + 3 * s,) if side_view else (face_x - 4, face_x + 4)):
            head([(eye-1.5,0),(eye+1.5,0),(eye+1.5,2.8),(eye-1.5,2.8)], SKIN[3])
            head_line([(eye, 0), (eye, 2)], outfit.iris)
            dot(hx + eye, hy, "#fff2d2")
        dot(hx + face_x + s, hy + 5, "#b26659")

    # Layer the crown and fringe after the face to preserve a crisp silhouette.
    if outfit.cape:
        fringe = 2.5 * s
        head([(-12,-6),(-8,-12),(-3,-14),(5,-13),(10,-10),(12,-5),
              (10,3),(6 + fringe,-1),(1 + fringe,-5),(-5 + fringe,0),(-9,2)], outfit.hair[1], INK)
        head([(-10,-6),(-6,-11),(-1,-12),(5,-11),(8,-9),(1,-9),(-6,-4),(-10,-2)], outfit.hair[2])
        head_line([(-7,-8),(-4,-10),(0,-11),(3,-10)], outfit.hair[3])
        if facing_away:
            head_line([(5,-8),(8,-3),(8,4),(6,7)], outfit.hair[2])
            head_line([(-2,-8),(-4,-2),(-4,5)], outfit.hair[2])
        else:
            pin = -7 if s >= 0 else 7
            head_line([(pin,-4),(pin+2,-5)], outfit.cloth[2])
    else:
        head([(-12,-3),(-10,-10),(-7,-10),(-3,-15),(0,-13),(5,-13),(11,-9),(13,-5),
              (10,2),(7+s*3,-1),(4+s*3,-4),(0,-1),(-3,-3),(-8,2)], outfit.hair[1], INK)
        head([(-10,-5),(-7,-9),(-4,-9),(-2,-13),(2,-11),(6,-11),(10,-8),
              (4,-9),(-1,-7),(-6,-3)], outfit.hair[2])
        head_line([(-5,-8),(-2,-10),(2,-10),(5,-9)], outfit.hair[3])
        if facing_away:
            head_line([(6,-7),(8,-3),(7,3),(4,5)], outfit.hair[2])
            head_line([(-3,-5),(-5,0),(-4,5)], outfit.hair[2])
    return image, hand_anchor


def build_characters(characters: Path) -> None:
    for name, outfit in OUTFITS.items():
        folder = characters / f"novice_{name}"
        folder.mkdir(parents=True, exist_ok=True)
        hands = {}
        for motion, frame_count in MOTIONS.items():
            for direction in DIRECTIONS:
                for frame in range(frame_count):
                    sprite, hand = draw_sprite(outfit, direction, motion, frame)
                    stem = f"{motion}_{direction}_{frame}"
                    sprite.save(folder / f"{stem}.png")
                    if motion != "die":
                        hands[stem] = hand
        (folder / "hand_anchors.json").write_text(json.dumps(hands, indent=2) + "\n", encoding="utf-8")
        portrait_source, _ = draw_sprite(outfit, "se", "idle", 0)
        portrait = portrait_source.crop((39, 17, 73, 51))
        portrait.resize((68, 68), Image.Resampling.NEAREST).save(folder / "portrait.png")


if __name__ == "__main__":
    build_characters(Path(__file__).resolve().parents[1] / "assets" / "characters")
