"""Check 素材索引.json of the art library and rewrite the list of art in use in the library's README.md.

The index is the one place that says which art the game uses and where it lies (DEC-428). Checked: every id is
there once, the status is known, the art exists in the library, the pictures it became exist in this project
("game" may hold patterns such as assets/tiles/*.png), and every picture under assets/ belongs to exactly one entry.

Usage:
    python tools/check_art_index.py            only check; exit 1 when something is wrong
    python tools/check_art_index.py --readme   also rewrite the list between the two marks in README.md
"""

from __future__ import annotations

import json
import sys
from collections import Counter
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
from art_paths import IN_USE, INDEX_NAME, NOT_USED, ORIGINAL, art_root  # noqa: E402

REPO = Path(__file__).resolve().parent.parent
PICTURES = {".png", ".webp", ".jpg", ".svg"}
START, END = "<!-- 現用清單開始：由 tools/check_art_index.py 產生，請勿手改 -->", "<!-- 現用清單結束 -->"


def claimed(pattern: str) -> set[Path]:
    """The pictures of the project that a "game" value stands for: a file, a whole folder or a pattern."""
    path = REPO / pattern
    found = REPO.glob(pattern) if "*" in pattern else path.rglob("*") if path.is_dir() else [path]
    return {p for p in found if p.is_file() and p.suffix.lower() in PICTURES}


def problems(items: list[dict]) -> list[str]:
    out, seen = [], set()
    unclaimed, owner = claimed("assets"), {}
    for e in items:
        if e["id"] in seen:
            out.append(f"{e['id']}: listed twice")
        seen.add(e["id"])
        if e["status"] not in (IN_USE, NOT_USED, ORIGINAL):
            out.append(f"{e['id']}: unknown status {e['status']}")
        if not (art_root() / e["path"]).exists():
            out.append(f"{e['id']}: not in the library: {e['path']}")
        for game in e["game"]:
            pictures = claimed(game)
            if not pictures:
                out.append(f"{e['id']}: no pictures in the project: {game}")
            for other in sorted({owner[p] for p in pictures if owner.get(p, e["id"]) != e["id"]}):
                out.append(f"{e['id']}: {game} holds pictures that {other} lists too")
            owner.update(dict.fromkeys(pictures, e["id"]))
            unclaimed -= pictures
        if e["tool"] and not (REPO / "tools" / e["tool"]).is_file():
            out.append(f"{e['id']}: no such tool: {e['tool']}")
    folders = Counter(p.parent.relative_to(REPO).as_posix() for p in unclaimed)
    return out + [f"no entry for {n} pictures in {folder}" for folder, n in sorted(folders.items())]


def readme_list(items: list[dict]) -> str:
    lines = [START, "## 遊戲現用素材", "", f"依 [{INDEX_NAME}]({INDEX_NAME}) 產生。各職業資料夾最外層的 `總覽.png` 可以直接看圖。"]
    sections = dict.fromkeys((e["status"], e["category"] if e["status"] == IN_USE else "") for e in items)
    for status, category in sorted(sections, key=lambda s: (IN_USE, NOT_USED, ORIGINAL).index(s[0])):
        lines += ["", f"### {status}{'｜' if category else ''}{category}", "", "| 素材 | 日期 | 位置 | 備註 |", "|---|---|---|---|"]
        for e in items:
            if e["status"] == status and category in ("", e["category"]):
                lines.append(f"| {e['title']} | {e['date']} | [{e['path']}](<{e['path']}>) | {e.get('note', '')} |")
    return "\n".join([*lines, END])


def write_readme(items: list[dict]) -> None:
    path = art_root() / "README.md"
    text = path.read_bytes().decode("utf-8")
    newline = "\r\n" if "\r\n" in text else "\n"
    block = readme_list(items).replace("\n", newline)
    if text.count(START) != text.count(END) or text.count(START) > 1 or text.find(START) > text.find(END):
        raise SystemExit(f"{path}: the two marks of the list are damaged, nothing was written")
    if START in text:
        text = text[: text.index(START)] + block + text[text.index(END) + len(END) :]
    else:  # first time: right under the title
        title, _, rest = text.partition("\n")
        text = title + "\n" + newline + block + newline + rest
    path.write_bytes(text.encode("utf-8"))
    print(f"Wrote the list in {path}")


def main() -> None:
    path = art_root() / INDEX_NAME
    if not path.is_file():
        raise SystemExit(f"No index: {path}")
    items = json.loads(path.read_text(encoding="utf-8-sig"))["items"]
    found = problems(items)
    for line in found:
        print(f"[FAIL] {line}")
    print(f"check_art_index: {len(items)} entries, {len(found)} problems")
    if found:
        raise SystemExit(1)
    if "--readme" in sys.argv[1:]:
        write_readme(items)


if __name__ == "__main__":
    main()
