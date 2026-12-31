"""Pack the 504 indexed masters at V2 resolution, preserving the full foot anchor."""
import json
import shutil
from pathlib import Path

from PIL import Image

from art_paths import art_item
from import_v2_jobs import OUT_W, OUT_H, resize_clean

OUT = Path(__file__).resolve().parents[1] / "assets/ninja_v78"
DIRS = ["E", "S", "W", "N", "SE", "SW", "NW", "NE"]
CLIPS = {
    "普攻_忍刀三連斬": ("basic", 11, 8),
    "Q_雙重打擊": ("q", 8, 4),
    "待機": ("idle", 6, 8),
    "走路": ("walk", 6, 8),
    "E_影刃突襲": ("e", 4, 4),
    "R_落地斬": ("r", 5, 4),
}
GENDER = {"男": "male", "女": "female"}


def pack():
    src = art_item("ninja.v78", "角色/職業角色/忍者/1_現用")
    index = json.loads((src / "忍者_素材索引.json").read_text(encoding="utf-8-sig"))
    OUT.mkdir(parents=True, exist_ok=True)
    sheets = {}
    used = set()
    for rel in index["actions"]:
        gender, _, clip, direction, frame = Path(rel).parts  # 男/動作/走路/E_東/01.png
        key, count, rows = CLIPS[clip]
        name = f"{GENDER[gender]}_{key}"
        x, y = int(Path(frame).stem) - 1, DIRS.index(direction.split("_")[0])
        assert 0 <= x < count and y < rows and (name, x, y) not in used
        used.add((name, x, y))
        if name not in sheets:
            sheets[name] = Image.new("RGBA", (count * OUT_W, rows * OUT_H))
        with Image.open(src / rel) as im:
            assert im.size == (640, 576) and im.mode == "RGBA" and im.getbbox()
            sheets[name].paste(resize_clean(im, OUT_W, OUT_H), (x * OUT_W, y * OUT_H))
    assert len(used) == 504
    for rel in index["sourceFiles"]:
        path = src / rel
        if "輪廓光" in rel:
            name = GENDER[path.parent.name] + "_outline"
            if name not in sheets:
                sheets[name] = Image.new("RGBA", (4 * OUT_W, 4 * OUT_H))
            with Image.open(path) as im:
                assert im.size == (4 * OUT_W, OUT_H)
                sheets[name].paste(im, (0, DIRS.index(path.stem.split("_")[0]) * OUT_H))
        elif path.suffix == ".png":
            key = {"普攻": "slash", "擊中": "hit", "twin-fang-x-sheet": "fang",
                   "shadow-clone-sheet": "smoke"}.get(path.stem, path.stem)
            shutil.copyfile(path, OUT / (key + ".png"))
    for name, sheet in sheets.items():
        sheet.save(OUT / (name + ".png"))
    print(f"Packed {len(used)} poses, {len(list(OUT.glob('*.png')))} atlases")


if __name__ == "__main__":
    pack()
