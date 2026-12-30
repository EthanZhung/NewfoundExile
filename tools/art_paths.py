"""Where the source art library (遊戲素材) lives. Every Python importer asks this module.

The library is NOT part of the repository. Its root is, in this order:
    1. the environment variable NEWFOUND_ART_ROOT
    2. "default_root" in tools/art_library.json
tools/art_paths.gd applies the same rule for the Godot importers.
"""

from __future__ import annotations

import json
import os
from pathlib import Path

CONFIG_PATH = Path(__file__).resolve().parent / "art_library.json"
INDEX_NAME = "素材索引.json"  # at the library root: which art the game uses and where it lies (DEC-428)
IN_USE, NOT_USED, ORIGINAL = "現用", "遊戲未採用", "原稿"  # 原稿: generated originals and prompts, never imported


def art_root() -> Path:
    config = json.loads(CONFIG_PATH.read_text(encoding="utf-8"))
    return Path(os.environ.get(config["env_var"], "").strip() or config["default_root"])


def art_dir(path: str | Path = "") -> Path:
    """A folder of the art library. Relative paths start at the library root, absolute
    paths are used as they are. Stops the script when the folder does not exist."""
    folder = art_root() / path
    if not folder.is_dir():
        raise SystemExit(
            f"Art folder not found: {folder}\n"
            f"Set NEWFOUND_ART_ROOT to the 遊戲素材 folder, or edit {CONFIG_PATH}"
        )
    return folder


def art_index() -> dict[str, dict]:
    """The entries of the library's index by id; empty when this library has no index yet."""
    path = art_root() / INDEX_NAME
    if not path.is_file():
        return {}
    return {e["id"]: e for e in json.loads(path.read_text(encoding="utf-8-sig"))["items"]}


def art_item(item_id: str, before_index: str) -> Path:
    """The file or folder the index gives for this id, or before_index (relative to the library root)
    when the index does not list it. Stops the script when it is missing or not the art the game uses."""
    entry = art_index().get(item_id, {"path": before_index, "status": IN_USE})
    if entry["status"] != IN_USE:
        raise SystemExit(f"{item_id} is marked {entry['status']} in {INDEX_NAME}: {entry.get('note', '')}")
    path = art_root() / entry["path"]
    if not path.exists():
        raise SystemExit(f"Art not found: {path}\nCorrect the path of {item_id} in {art_root() / INDEX_NAME}")
    return path


def art_in_use(item_id: str) -> bool:
    """True only when the index lists this art as the one in the game; no index or no entry is a no."""
    return art_index().get(item_id, {}).get("status") == IN_USE
