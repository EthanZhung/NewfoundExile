"""Make the 2x picture of a wild map with an AI upscaler (HD-MAP-01, DEC-387).

The art library has no larger original of the maps, so realesrgan-x4plus-anime redraws the ground at
4x and the result is halved, and faint ground patterns it wiped out are added back. The foreground is cut from that new ground with the enlarged outline of
the normal foreground: both pictures stay identical where they overlap, as in the delivery.

    assets/maps/wild/<scene>_ground.webp, _tall.webp  ->  assets/maps/wild_hd/<same names>

Needs `pip install ncnn` and the model files (.param and .bin), which are inside the PyPI wheel
realesrgan-ncnn-py 2.0.0 under realesrgan_ncnn_py/models/ (a wheel is a zip file). About two minutes a map
without a graphics card.

Usage: python tools/upscale_map.py <models folder> wild_red_rock_1 [more scene ids]
"""

from __future__ import annotations

import sys
from pathlib import Path

import numpy as np
from PIL import Image

MAPS = Path(__file__).resolve().parent.parent / "assets" / "maps"
MODEL = "realesrgan-x4plus-anime"
TILE, PAD = 208, 16
TEXTURE = 0.8


def load_model(folder: Path):
    import ncnn

    net = ncnn.Net()
    net.opt.use_vulkan_compute = False
    net.opt.use_fp16_arithmetic = net.opt.use_fp16_storage = net.opt.use_fp16_packed = False
    if net.load_param(str(folder / f"{MODEL}.param")) or net.load_model(str(folder / f"{MODEL}.bin")):
        raise SystemExit(f"{MODEL} not found in {folder}")
    return net


def upscale4(net, rgb: np.ndarray) -> np.ndarray:
    import ncnn

    h, w, _ = rgb.shape
    src = np.pad(rgb, ((PAD, PAD), (PAD, PAD), (0, 0)), "reflect").astype(np.float32) / 255
    out = np.zeros((h * 4, w * 4, 3), np.uint8)
    cut = slice(PAD * 4, -PAD * 4)
    for y in range(0, h, TILE):
        for x in range(0, w, TILE):
            th, tw = min(TILE, h - y), min(TILE, w - x)
            tile = np.ascontiguousarray(src[y : y + th + 2 * PAD, x : x + tw + 2 * PAD].transpose(2, 0, 1))
            run = net.create_extractor()
            mat = ncnn.Mat(tile)
            run.input("data", mat)
            code, big = run.extract("output")
            if code:
                raise SystemExit(f"upscaling failed at {x},{y}")
            big = np.array(big).transpose(1, 2, 0)[cut, cut]
            out[y * 4 : (y + th) * 4, x * 4 : (x + tw) * 4] = (big.clip(0, 1) * 255 + 0.5).astype(np.uint8)
    return out


def resize(a: np.ndarray, size: tuple[int, int], how) -> np.ndarray:
    return np.dstack([np.asarray(Image.fromarray(a[..., i]).resize(size, how)) for i in range(a.shape[2])])


def keep_texture(normal: np.ndarray, big: np.ndarray, share: float) -> np.ndarray:
    """The upscaler wipes faint patterns (cobbles, brushed metal) off large areas: add back what the
    2x picture lost against the normal one."""
    h, w = normal.shape[:2]
    lost = normal.astype(np.float32) - resize(big.astype(np.float32), (w, h), Image.Resampling.BOX)
    return np.clip(big + share * resize(lost, (w * 2, h * 2), Image.Resampling.BICUBIC), 0, 255).astype(np.uint8)


def main() -> None:
    if len(sys.argv) < 3:
        raise SystemExit(__doc__)
    net = load_model(Path(sys.argv[1]))
    out_dir = MAPS / "wild_hd"
    out_dir.mkdir(exist_ok=True)
    for scene in sys.argv[2:]:
        ground = Image.open(MAPS / "wild" / f"{scene}_ground.webp").convert("RGB")
        size = (ground.width * 2, ground.height * 2)
        big = Image.fromarray(upscale4(net, np.asarray(ground))).resize(size, Image.Resampling.LANCZOS)
        big = Image.fromarray(keep_texture(np.asarray(ground), np.asarray(big), TEXTURE))
        outline = Image.open(MAPS / "wild" / f"{scene}_tall.webp").convert("RGBA").getchannel("A").resize(size, Image.Resampling.BICUBIC)
        tall = np.dstack([np.asarray(big), np.asarray(outline)])
        tall[tall[..., 3] == 0] = 0
        big.save(out_dir / f"{scene}_ground.webp", quality=95, method=6)
        Image.fromarray(tall).save(out_dir / f"{scene}_tall.webp", lossless=True, method=6)
        print(f"{scene}: {size[0]}x{size[1]}")


if __name__ == "__main__":
    main()
