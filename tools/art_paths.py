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
