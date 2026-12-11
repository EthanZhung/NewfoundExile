"""Import an "armed" animation set (weapon drawn into the body art) for a V2 job.

WP-004: unarmed jobs (ninja, ...) punch with empty fists. An armed set replaces
walk / jump / attack / idle with frames where the character holds the weapon,
so no floating overlay is needed. Death reuses the unarmed frames (the weapon
is hidden while dying).

Source layout (Codex art library, 640x576 masters):
    <src_root>/<set_cn>待機|走路|跳躍|揮砍/<男|女>/<DIR>/01..06.png
Output:
    assets/characters/v2/<job>/<gender>_<set>/{idle,walk,jump,attack}_<dir>_<f>.png
    assets/characters/v2/<job>/<gender>_<set>/sprite_frames.tres

Usage:
    python tools/import_armed_sets.py <src_root> [job] [set] [set_cn]
    e.g. python tools/import_armed_sets.py "D:/Gemini/遊戲素材/角色/職業角色/忍者/動作" ninja dagger 短劍
"""

from __future__ import annotations

import sys
from pathlib import Path

from PIL import Image

sys.path.insert(0, str(Path(__file__).resolve().parent))
from import_v2_jobs import DIRS, GENDERS, OUT_H, OUT_W, resize_clean  # noqa: E402

REPO_ROOT = Path(__file__).resolve().parent.parent

# (motion id, source folder suffix, loop, per-frame durations at speed 100)
MOTIONS = [
    ("walk", "走路", True, [11.0, 9.0, 10.0, 11.0, 9.0, 10.0]),
    ("jump", "跳躍", False, [8.0, 12.0, 9.0, 12.0, 9.0, 15.0]),
    ("attack", "揮砍", False, [12.0, 11.0, 9.0, 7.0, 11.0, 15.0]),
    ("idle", "待機", True, [16.0, 16.0, 16.0, 16.0, 16.0, 16.0]),
]
DIE_DURATIONS = [11.0, 12.0, 12.0, 11.0, 10.0, 85.0]


def build_tres(job_id: str, gender_id: str, set_id: str) -> str:
    ext_lines: list[str] = []
    id_map: dict[tuple[str, str, int], int] = {}
    next_id = 1

    def add(motion_id: str, dir_id: str, f: int, folder: str) -> None:
        nonlocal next_id
        rel = f"res://assets/characters/v2/{job_id}/{folder}/{motion_id}_{dir_id}_{f}.png"
        ext_lines.append(f'[ext_resource type="Texture2D" path="{rel}" id="{next_id}"]')
        id_map[(motion_id, dir_id, f)] = next_id
        next_id += 1

    for motion_id, _, _, _ in MOTIONS:
        for dir_id, _ in DIRS:
            for f in range(6):
                add(motion_id, dir_id, f, f"{gender_id}_{set_id}")
    for dir_id, _ in DIRS:
        for f in range(6):
            add("die", dir_id, f, gender_id)  # unarmed death frames

    anims: list[str] = []
    all_motions = [(m, loop, d) for m, _, loop, d in MOTIONS] + [("die", False, DIE_DURATIONS)]
    for motion_id, loop, durations in all_motions:
        for dir_id, _ in DIRS:
            frames = ", ".join(
                f'{{"duration": {durations[f]:.1f}, "texture": ExtResource("{id_map[(motion_id, dir_id, f)]}")}}'
                for f in range(6)
            )
            anims.append(
                f'{{"frames": [{frames}], "loop": {"true" if loop else "false"}, "name": &"{motion_id}_{dir_id}", "speed": 100.0}}'
            )

    header = f'[gd_resource type="SpriteFrames" load_steps={next_id} format=3]\n\n'
    return f"{header}" + "\n".join(ext_lines) + "\n\n[resource]\nanimations = [\n" + ",\n".join(anims) + "\n]\n"


def main() -> None:
    if len(sys.argv) < 2:
        raise SystemExit(__doc__)
    src_root = Path(sys.argv[1])
    job_id = sys.argv[2] if len(sys.argv) > 2 else "ninja"
    set_id = sys.argv[3] if len(sys.argv) > 3 else "dagger"
    set_cn = sys.argv[4] if len(sys.argv) > 4 else "短劍"
    total = 0
    for gender_id, gender_cn in GENDERS:
        dst_dir = REPO_ROOT / "assets" / "characters" / "v2" / job_id / f"{gender_id}_{set_id}"
        dst_dir.mkdir(parents=True, exist_ok=True)
        for motion_id, motion_cn, _, _ in MOTIONS:
            for dir_id, dir_cn in DIRS:
                for f in range(6):
                    src = src_root / f"{set_cn}{motion_cn}" / gender_cn / dir_cn / f"{f + 1:02d}.png"
                    if not src.exists():
                        raise FileNotFoundError(f"Missing armed frame: {src}")
                    with Image.open(src) as im:
                        resize_clean(im, OUT_W, OUT_H).save(dst_dir / f"{motion_id}_{dir_id}_{f}.png", "PNG")
                    total += 1
        (dst_dir / "sprite_frames.tres").write_text(build_tres(job_id, gender_id, set_id), encoding="utf-8")
        print(f"Imported {job_id}/{gender_id}_{set_id}")
    print(f"DONE: {total} PNG frames")


if __name__ == "__main__":
    main()
