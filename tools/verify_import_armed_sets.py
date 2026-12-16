"""Checks that import_armed_sets.py --clip refuses an incomplete delivery before writing anything.

Builds throw-away 640x576 sources in a temp folder (never the art library):
    1. east lacks 04.png            -> stops, nothing written
    2. a complete delivery          -> imports 2 genders x 2 dirs x 6 frames
    3. --dirs PNG-only updates over it, one where east lacks 04.png and one with 5 frames everywhere
       -> both stop, the old PNGs and sprite_frames.tres stay untouched (the old importer wrote
          frames 01-03 or 01-05 and reported success)

Usage:
    python tools/verify_import_armed_sets.py      exit 0 = PASS
"""

from __future__ import annotations

import hashlib
import sys
import tempfile
from pathlib import Path

from PIL import Image

sys.path.insert(0, str(Path(__file__).resolve().parent))
from import_armed_sets import import_clip  # noqa: E402

DIRS = [("e", "E_東"), ("w", "W_西")]
failures = 0


def check(ok: bool, what: str) -> None:
    global failures
    print(f"  {'ok' if ok else '[FAIL]'}  {what}")
    failures += 0 if ok else 1


def make_source(root: Path, frames: int, skip: tuple[str, str, int] | None = None, tint: int = 0) -> None:
    for gender_cn in ("男", "女"):
        for _, dir_cn in DIRS:
            folder = root / gender_cn / dir_cn
            folder.mkdir(parents=True, exist_ok=True)
            for f in range(1, frames + 1):
                if skip != (gender_cn, dir_cn, f):
                    Image.new("RGBA", (640, 576), (f * 30, tint, 0, 255)).save(folder / f"{f:02d}.png")


def snapshot(root: Path) -> dict[str, str]:
    return {str(p.relative_to(root)): hashlib.sha1(p.read_bytes()).hexdigest() for p in sorted(root.rglob("*")) if p.is_file()}


def refused(call) -> bool:
    try:
        call()
    except (SystemExit, FileNotFoundError):
        return True
    return False


def main() -> None:
    with tempfile.TemporaryDirectory() as tmp:
        base = Path(tmp)
        gap = base / "gap"
        make_source(gap, 6, skip=("男", "E_東", 4))
        out = base / "out_gap"
        out.mkdir()
        check(refused(lambda: import_clip(gap, "ninja", "dagger", "test", [1.0] * 6, out, DIRS)), "a direction without 04.png stops the import")
        check(snapshot(out) == {}, "and nothing is written")

        full = base / "full"
        make_source(full, 6)
        out = base / "out"
        total = import_clip(full, "ninja", "dagger", "test", [1.0] * 6, out, DIRS)
        check(total == 24 and len(list(out.rglob("*.png"))) == 24, "a complete delivery imports 24 frames")

        before = snapshot(out)
        gap2 = base / "gap2"
        make_source(gap2, 6, skip=("男", "E_東", 4), tint=200)
        check(refused(lambda: import_clip(gap2, "ninja", "dagger", "test", None, out, DIRS)), "a PNG-only update where east lacks 04.png stops")
        short = base / "short"
        make_source(short, 5, tint=100)
        check(refused(lambda: import_clip(short, "ninja", "dagger", "test", None, out, DIRS)), "a 5-frame PNG-only update of a 6-frame clip stops")
        check(snapshot(out) == before, "and the old PNGs and sprite_frames.tres stay as they were")
    print(f"VERIFY_IMPORT_ARMED_SETS {failures} failures")
    sys.exit(1 if failures else 0)


if __name__ == "__main__":
    main()
