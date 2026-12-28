"""Make the 2x pictures of scenery, NPCs, summons and effects with an AI upscaler (HD-ART-01, DEC-386).

The library has no larger original of these pictures. Input is the normal picture:

    small pictures   assets/<path>.png  ->  <out>/<path>.png, packed by tools/pack_hd_art.gd into assets/hd/<path>.res
    painted scenes   village surroundings and the main city  ->  assets/maps/scenes_hd/<name>.webp, used as they are
    effects          assets/vfx/**.png  ->  <out>/vfx/**.png, packed like the small ones

Model files: see tools/upscale_map.py.

Usage: python tools/upscale_art.py <out folder outside the project> <models folder> [small] [scenes] [effects] [--only <text in path>]
"""

from __future__ import annotations

import argparse
import json
import sys
from pathlib import Path

import numpy as np
from PIL import Image

sys.path.insert(0, str(Path(__file__).resolve().parent))
from upscale_map import PAD, TEXTURE, TILE, keep_texture, load_model, resize, upscale4  # noqa: E402

ASSETS = Path(__file__).resolve().parent.parent / "assets"
SCENES_OUT = ASSETS / "maps/scenes_hd"
SMALL = ["onboarding/*.png", "villages/tiles/*.png", "villages/props/*.png", "tiles/*.png", "props/*.png",
         "npc_merchants/*.png", "star_ring_city/*_merchant.png", "star_ring_city/*_keeper.png", "sky_city/tiles/*.png",
         "sky_city/props/*.png", "sky_city/royal/**/*.png", "characters/summons/mechanist_bot/*.png",
         "characters/summons/druid_wolf/*.png"]
# folder, opaque picture, pictures that are cut from it
SCENES = [("villages/backdrops", "*_back.webp", ("_trim", "_front")), ("star_ring_city", "ground.png", ("tall",))]
LARGE = ("sk_mag_03", "sk_mag_05", "sk_mec_04")  # effects stretched to a hit area of more than twice their size


def halve(a: np.ndarray, size: tuple[int, int]) -> np.ndarray:
    return np.asarray(Image.fromarray(a).resize(size, Image.Resampling.LANCZOS))


def upscale_tile(net, a: np.ndarray, wrap: bool) -> np.ndarray:
    """A map tile: continued on every side as the map does, so no seam appears between two of them."""
    h, w = a.shape[:2]
    big = np.pad(a, ((PAD, PAD), (PAD, PAD), (0, 0)), "wrap" if wrap else "edge")
    size = (big.shape[1] * 2, big.shape[0] * 2)
    out = np.dstack([halve(upscale4(net, big[..., :3]), size), halve(np.dstack([big[..., 3]] * 3), size)[..., 0]])
    out = out[PAD * 2 : (PAD + h) * 2, PAD * 2 : (PAD + w) * 2]
    return np.dstack([keep_texture(a[..., :3], out[..., :3], TEXTURE), out[..., 3]])


def upscale_surroundings(net, rgb: np.ndarray) -> np.ndarray:
    """The village surroundings are coarse: each drawn dot covers about 2x2 pixels, which the upscaler takes for
    real corners. Halved first and redrawn at 4x they come out as drawn shapes."""
    h, w = rgb.shape[:2]
    return upscale4(net, resize(rgb, (w // 2, h // 2), Image.Resampling.BOX))


def cut_out(big: np.ndarray, alpha: np.ndarray, coarse: bool) -> np.ndarray:
    """A part of the ground picture that lies in front of the player or fades over the tiles. Taken from the new
    ground, so both stay identical where they overlap, as in the originals."""
    h, w = alpha.shape
    solid = not ((alpha > 8) & (alpha < 247)).any()
    a = Image.fromarray(alpha)
    if coarse:
        a = a.resize((w // 2, h // 2), Image.Resampling.BOX)
    new = np.asarray(a.resize((w * 2, h * 2), Image.Resampling.BICUBIC)).astype(np.float32)
    if coarse and solid:  # keep the outline firm
        new = (new - 128) * 3 + 128
    out = np.dstack([big, new.clip(0, 255).astype(np.uint8)])
    out[out[..., 3] == 0] = 0
    return out


def upscale_scene(net, a: np.ndarray) -> np.ndarray:
    """A large picture with alpha; empty parts are skipped."""
    from scipy import ndimage

    h, w = a.shape[:2]
    near = ndimage.distance_transform_edt(a[..., 3] == 0, return_distances=False, return_indices=True)
    rgb = np.pad(a[..., :3][near[0], near[1]], ((PAD, PAD), (PAD, PAD), (0, 0)), "reflect")
    out = np.zeros((h * 2, w * 2, 4), np.uint8)
    for y in range(0, h, TILE):
        for x in range(0, w, TILE):
            th, tw = min(TILE, h - y), min(TILE, w - x)
            if not a[y : y + th, x : x + tw, 3].any():
                continue
            part = upscale4(net, rgb[y : y + th + 2 * PAD, x : x + tw + 2 * PAD])
            part = halve(part, ((tw + 2 * PAD) * 2, (th + 2 * PAD) * 2))
            out[y * 2 : (y + th) * 2, x * 2 : (x + tw) * 2, :3] = part[PAD * 2 : -PAD * 2, PAD * 2 : -PAD * 2]
    out[..., 3] = np.asarray(Image.fromarray(a[..., 3]).resize((w * 2, h * 2), Image.Resampling.BICUBIC))
    out[out[..., 3] == 0] = 0
    return out


def few_colours(a: np.ndarray) -> bool:
    """Flat dot art, unlike the painted effect sheets with thousands of colours."""
    return len(np.unique(a[a[..., 3] > 0][:, :3], axis=0)) < 100


def upscale_flat(net, a: np.ndarray, large: bool) -> np.ndarray:
    """Flat dot effects get an outline that is redrawn too. 4x for the ones that are drawn over twice their size."""
    from scipy import ndimage

    near = ndimage.distance_transform_edt(a[..., 3] == 0, return_distances=False, return_indices=True)
    alpha = upscale4(net, np.dstack([a[..., 3]] * 3))[..., 0]
    out = np.dstack([upscale4(net, a[..., :3][near[0], near[1]]), np.where(alpha > 6, alpha, 0)])
    if not large:
        out = reduce(out)
    out[out[..., 3] == 0] = 0
    return out


def reduce(a: np.ndarray) -> np.ndarray:
    """Half the size, without dark rims where the picture ends."""
    f = a.astype(np.float32)
    f[..., :3] *= f[..., 3:] / 255
    f = resize(f, (a.shape[1] // 2, a.shape[0] // 2), Image.Resampling.BOX)
    f[..., :3] *= 255 / np.maximum(f[..., 3:], 1)
    return (f + 0.5).clip(0, 255).astype(np.uint8)


def effect_sheets() -> list[Path]:
    """Skill effects and the shield. Sheets that the game draws at half size or less already have pixels to spare."""
    skills = json.loads((ASSETS.parent / "data/config/skill_vfx.json").read_text(encoding="utf-8"))["skills"]
    five_gems = ("shield_layers", "shield_refill")  # the shield has three layers now (DEC-388)
    out = [p for p in sorted(ASSETS.glob("vfx/shield/*.png")) if p.stem not in five_gems]
    for p in sorted(ASSETS.glob("vfx/skills/*.png")):
        _, job, number, clip = p.stem.split("_", 3)
        entries = skills.get(f"SK-{job}-{number}".upper(), {})
        scales = [e.get("scale", 1.0) for name, e in entries.items() if isinstance(e, dict) and e.get("clip", name) == clip and "ref" not in e]
        if not scales or max(scales) > 0.5:
            out.append(p)
    return out


def main() -> None:
    from import_hd_monsters import redraw

    ap = argparse.ArgumentParser()
    ap.add_argument("out", type=Path)
    ap.add_argument("models", type=Path)
    ap.add_argument("kinds", nargs="*", default=["small", "scenes", "effects"])
    ap.add_argument("--only", default="")
    args = ap.parse_args()
    net = load_model(args.models)
    if "small" in args.kinds:
        jobs = [(p, args.out / p.relative_to(ASSETS)) for pattern in SMALL for p in sorted(ASSETS.glob(pattern))]
        for src, dst in jobs:
            if args.only not in src.as_posix():
                continue
            a = np.array(Image.open(src).convert("RGBA"))
            if src.parent.name == "tiles" or src.stem.startswith(("origin_floor", "origin_wall", "origin_edge")):
                big = upscale_tile(net, a, "floor" in src.stem or "water" in src.stem)
            else:
                big = redraw(net, np.pad(a, ((8, 8), (8, 8), (0, 0))))[16:-16, 16:-16]
            dst.parent.mkdir(parents=True, exist_ok=True)
            Image.fromarray(big).save(dst)
            print(dst.relative_to(args.out).as_posix(), flush=True)
    if "effects" in args.kinds:
        for src in effect_sheets():
            dst = args.out / src.relative_to(ASSETS)
            if args.only not in src.as_posix() or dst.exists():
                continue
            dst.parent.mkdir(parents=True, exist_ok=True)
            a = np.array(Image.open(src).convert("RGBA"))
            Image.fromarray(upscale_flat(net, a, src.stem.startswith(LARGE)) if few_colours(a) else upscale_scene(net, a)).save(dst)
            print(dst.relative_to(args.out).as_posix(), flush=True)
    if "scenes" in args.kinds:
        SCENES_OUT.mkdir(parents=True, exist_ok=True)
        for folder, ground, parts in SCENES:
            for src in sorted((ASSETS / folder).glob(ground)):
                if args.only not in src.as_posix():
                    continue
                rgb = np.array(Image.open(src).convert("RGB"))
                coarse = folder == "villages/backdrops"
                if coarse:
                    big = upscale_surroundings(net, rgb)
                else:
                    big = halve(upscale4(net, rgb), (rgb.shape[1] * 2, rgb.shape[0] * 2))
                    big = keep_texture(rgb, big, TEXTURE)
                name = src.stem if coarse else f"{src.parent.name}_{src.stem}"
                Image.fromarray(big).save(SCENES_OUT / f"{name}.webp", quality=95, method=6)
                for part in parts:
                    cut = src.with_name(src.name.replace(ground.strip("*").split(".")[0], part))
                    alpha = np.array(Image.open(cut).convert("RGBA"))[..., 3]
                    out = Image.fromarray(cut_out(big, alpha, coarse))
                    out.save(SCENES_OUT / f"{name.replace(src.stem, cut.stem)}.webp", lossless=True, method=6)
                print(name, big.shape, flush=True)


if __name__ == "__main__":
    main()
