"""Generate the original onboarding sprite and tile PNGs with Pillow."""

from pathlib import Path
from random import Random

from PIL import Image, ImageDraw

ROOT = Path(__file__).resolve().parents[1] / "assets"
INK = "#0f172a"
GOLD = "#f8cf75"

# Floor, floor highlights and joints; wall face, lower face and lit edge;
# instructor cloth, highlights and emblem. Each village has its own motif.
THEMES = {
    "origin": ("#294458", "#456478", "#1a293e", "#48627a", "#273d55", "#738c9d", "#243e76", "#4770bb", "#8cdbff"),
    "warrior": ("#68403a", "#9d5a46", "#382732", "#88493e", "#58332e", "#bb7860", "#752f39", "#aa4950", "#f9bd70"),
    "ninja": ("#293844", "#466057", "#1d2935", "#344850", "#26363d", "#677a77", "#343153", "#585079", "#b7b7f1"),
    "lancer": ("#516454", "#81946c", "#394a44", "#607b68", "#3c554f", "#9cab86", "#376463", "#548c7d", "#e8d794"),
    "mechanist": ("#5b4b43", "#95715a", "#342c32", "#777066", "#4f494b", "#a89681", "#735035", "#a47751", "#f6c87c"),
    "druid": ("#395441", "#67805a", "#283833", "#4b6c4a", "#35503e", "#91a374", "#405838", "#668953", "#a8e292"),
    "mage": ("#494363", "#746b89", "#322c49", "#635c83", "#3f3658", "#9b90b2", "#514374", "#7260a5", "#d6bcff"),
}

MOTIFS = {
    "origin": ("..x..", ".x.x.", "x...x", ".x.x.", "..x.."),
    "warrior": (".xxx.", "x...x", "xxxxx", ".xxx.", "..x.."),
    "ninja": ("....x", "...xx", ".xxxx", "xxx..", "x...."),
    "lancer": ("..x..", ".xxx.", "..x..", "..x..", "..x.."),
    "mechanist": ("x.x.x", ".xxx.", "xx.xx", ".xxx.", "x.x.x"),
    "druid": ("..xxx", ".xx.x", "x..x.", "xxx..", "x...."),
    "mage": ("..x..", "..x..", "xxxxx", "..x..", "..x.."),
}


def motif(draw, theme, x, y, color):
    for dy, row in enumerate(MOTIFS[theme]):
        for dx, mark in enumerate(row):
            if mark == "x":
                draw.point((x + dx, y + dy), fill=color)


def save(image, relative):
    target = ROOT / relative
    target.parent.mkdir(parents=True, exist_ok=True)
    image.save(target, optimize=False, compress_level=9)


def tile(theme, is_wall):
    base, light, joint, stone, shade, crest, *_ = THEMES[theme]
    image = Image.new("RGBA", (32, 32), stone if is_wall else base)
    d = ImageDraw.Draw(image)
    rng = Random(f"onboarding:{theme}:{is_wall}")
    if is_wall:
        d.rectangle((0, 0, 31, 31), outline=INK)
        d.rectangle((1, 1, 30, 3), fill=crest)
        d.rectangle((1, 21, 30, 30), fill=shade)
        d.line((1, 12, 30, 12), fill=joint)
        d.line((1, 21, 30, 21), fill=INK)
        for y, end, x in ((4, 11, 15), (13, 20, 7), (13, 20, 24), (22, 30, 15)):
            d.line((x, y, x, end), fill=joint)
            d.line((x + 1, y, x + 1, y + 2), fill=crest)
        motif(d, theme, 13, 14, crest)
    else:
        d.line((0, 15, 31, 15), fill=joint)
        d.line((0, 31, 31, 31), fill=joint)
        d.line((15, 0, 15, 14), fill=joint)
        d.line((7, 16, 7, 30), fill=joint)
        d.line((23, 16, 23, 30), fill=joint)
        for x, y in ((2, 2), (17, 2), (9, 17), (25, 17)):
            d.line((x, y, x + 3, y), fill=light)
        motif(d, theme, 20, 6, light)
    for _ in range(11):
        x, y = rng.randrange(2, 29), rng.randrange(5 if is_wall else 3, 29)
        if image.getpixel((x, y)) == image.getpixel((2, 11 if is_wall else 3)):
            d.line((x, y, x + rng.randrange(0, 3), y), fill=shade if is_wall else light)
    return image


def equipment(draw, theme, cloth, highlight, accent):
    if theme == "warrior":
        draw.polygon([(37, 49), (44, 19), (46, 15), (46, 23), (42, 50)], fill="#aab8c8", outline=INK)
        draw.line((44, 23, 39, 45), fill="#eef0df")
        draw.line((35, 43, 45, 45), fill=GOLD, width=2)
    elif theme == "ninja":
        draw.polygon([(39, 34), (41, 40), (47, 41), (42, 44), (42, 50), (38, 46), (33, 48), (35, 43), (32, 38), (37, 39)], fill="#c6ced8", outline=INK)
        draw.point((39, 42), fill=cloth)
    elif theme == "lancer":
        draw.line((41, 17, 37, 52), fill=INK, width=3)
        draw.line((41, 17, 37, 51), fill="#b18c63")
        draw.polygon([(41, 4), (45, 14), (41, 20), (38, 13)], fill=accent, outline=INK)
        draw.line((41, 7, 40, 14), fill="#ffedc4")
    elif theme == "mechanist":
        draw.rectangle((35, 34, 46, 42), fill="#655152", outline=INK)
        draw.rectangle((39, 35, 45, 36), fill=accent)
        draw.rectangle((43, 37, 46, 39), fill=INK)
        draw.rectangle((36, 42, 39, 47), fill=highlight, outline=INK)
    elif theme == "druid":
        draw.line((43, 13, 38, 51), fill=INK, width=4)
        draw.line((43, 14, 38, 51), fill="#b6936d", width=2)
        draw.polygon([(43, 20), (38, 18), (36, 12), (42, 13), (44, 6), (47, 11), (46, 17)], fill=accent, outline=INK)
        draw.line((39, 15, 43, 17), fill=highlight)
    elif theme == "mage":
        draw.polygon([(36, 33), (41, 35), (46, 33), (46, 43), (41, 45), (36, 42)], fill=accent, outline=INK)
        draw.line((41, 36, 41, 44), fill=cloth)
        draw.line((37, 37, 39, 38), fill=highlight)
        draw.line((43, 38, 45, 37), fill=highlight)
    else:
        draw.line((41, 18, 41, 51), fill=INK, width=4)
        draw.line((40, 18, 40, 50), fill=GOLD)
        draw.polygon([(41, 6), (46, 13), (44, 20), (38, 20), (36, 13)], fill=accent, outline=INK)
        draw.line((41, 8, 38, 13), fill="#e8f9ff")
        draw.line((38, 20, 44, 20), fill=GOLD, width=2)


def instructor(theme):
    *_, cloth, highlight, accent = THEMES[theme]
    image = Image.new("RGBA", (48, 56))
    d = ImageDraw.Draw(image)
    d.polygon([(15, 24), (31, 23), (35, 33), (36, 47), (31, 50), (16, 50), (11, 47), (12, 34)], fill=cloth, outline=INK)
    d.polygon([(16, 26), (25, 26), (22, 36), (19, 47), (12, 47), (14, 34)], fill=highlight)
    d.polygon([(30, 27), (34, 33), (37, 40), (32, 43), (27, 33)], fill=cloth, outline=INK)
    d.polygon([(15, 27), (12, 29), (8, 38), (11, 43), (16, 38), (20, 32)], fill=highlight, outline=INK)
    d.rectangle((10, 39, 13, 42), fill="#e6b083", outline=INK)
    d.polygon([(15, 47), (21, 47), (22, 52), (14, 52)], fill="#303144", outline=INK)
    d.polygon([(25, 47), (30, 47), (33, 52), (25, 52)], fill="#303144", outline=INK)
    d.line((15, 49, 20, 49), fill=highlight)
    d.line((26, 49, 29, 49), fill=highlight)
    d.line((24, 27, 23, 38, 22, 47), fill=accent)
    d.rectangle((19, 34, 28, 36), fill=INK)
    d.rectangle((22, 34, 25, 36), fill=GOLD)
    d.polygon([(16, 11), (20, 7), (28, 7), (32, 11), (33, 20), (28, 26), (21, 26), (15, 20)], fill=highlight, outline=INK)
    d.polygon([(19, 12), (28, 12), (30, 18), (28, 23), (21, 23), (17, 19)], fill="#db9e78", outline=INK)
    d.polygon([(19, 13), (26, 13), (26, 15), (23, 15), (22, 21), (19, 19)], fill="#ffd4a6")
    d.line((17, 12, 20, 9, 25, 9), fill=accent)
    d.point((20, 17), fill=INK)
    d.point((26, 17), fill=INK)
    d.point((24, 21), fill="#875775")
    if theme == "ninja":
        d.rectangle((18, 19, 29, 23), fill=cloth)
        d.line((18, 19, 29, 19), fill=accent)
    elif theme == "mechanist":
        d.rectangle((18, 14, 28, 18), fill="#715946", outline=INK)
        d.point((20, 16), fill=accent)
        d.point((26, 16), fill=accent)
    elif theme in {"warrior", "lancer"}:
        d.polygon([(16, 13), (18, 8), (25, 6), (30, 8), (32, 13), (25, 12)], fill="#8298a2", outline=INK)
        d.line((18, 10, 23, 8), fill=accent)
    else:
        motif(d, theme, 22, 8, accent)
    motif(d, theme, 17, 39, accent)
    equipment(d, theme, cloth, highlight, accent)
    return image


def portrait(guide):
    result = Image.new("RGBA", (96, 96))
    d = ImageDraw.Draw(result)
    border = [(13, 3), (82, 3), (92, 13), (92, 82), (82, 92), (13, 92), (3, 82), (3, 13)]
    d.polygon(border, fill="#15253e", outline=GOLD, width=2)
    for x, y in ((10, 20), (17, 40), (74, 30), (81, 13), (8, 67), (76, 63), (86, 78)):
        motif(d, "mage", x, y, "#365782")
    upper = guide.crop((7, 5, 47, 37)).resize((80, 64), Image.Resampling.NEAREST)
    result.alpha_composite(upper, (8, 16))
    d.line((20, 85, 74, 85), fill="#46688a")
    motif(d, "origin", 45, 82, GOLD)
    return result


def ring():
    image = Image.new("RGBA", (96, 96))
    d = ImageDraw.Draw(image)
    d.ellipse((3, 18, 92, 77), outline=(45, 117, 208, 115), width=2)
    d.ellipse((7, 21, 88, 74), outline=(156, 224, 255, 230), width=2)
    d.ellipse((13, 25, 82, 70), outline=(89, 143, 235, 162))
    d.polygon([(48, 27), (71, 47), (48, 67), (25, 47)], outline=(255, 212, 108, 220), width=2)
    for x, y in ((46, 12), (46, 77), (1, 45), (89, 45), (20, 24), (71, 24), (20, 67), (71, 67), (46, 45)):
        motif(d, "mage", x, y, (254, 223, 135, 232))
    return image


def main():
    guide = instructor("origin")
    save(guide, "onboarding/star_guide_npc.png")
    save(portrait(guide), "onboarding/star_guide_portrait.png")
    save(ring(), "onboarding/star_ring_circle.png")
    for theme in THEMES:
        stem = "onboarding/origin" if theme == "origin" else f"villages/tiles/village_{theme}"
        save(tile(theme, False), f"{stem}_floor.png")
        save(tile(theme, True), f"{stem}_wall.png")
        if theme != "origin":
            save(instructor(theme), f"villages/props/instructor_{theme}.png")
    print("Generated 23 onboarding PNGs.")


if __name__ == "__main__":
    main()