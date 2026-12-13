"""Copy the daily logs (docs/開發日誌/*.md) to the external mirror folder.

AGENTS.md asks for a copy of every daily log outside the repository. Written as "../開發日誌/"
that copy only lands in the right place from the main checkout; from an Orca or Claude worktree it
would end up next to the worktree. This script always uses the configured folder:
    1. the environment variable NEWFOUND_DEVLOG_MIRROR
    2. "default_root" in tools/devlog_mirror.json

New and changed logs are copied; nothing in the mirror is ever deleted. A mirror copy that has
lines the repository version lacks (edited by hand) is left alone and reported. A missing mirror folder is
reported and skipped (exit 0), so a machine without it can still finish its work.

Usage:
    python tools/sync_devlog_mirror.py            copy every daily log that is new or different
    python tools/sync_devlog_mirror.py --check    only list what would be copied
"""

from __future__ import annotations

import json
import os
import shutil
import sys
from pathlib import Path

REPO_ROOT = Path(__file__).resolve().parent.parent
LOG_DIR = REPO_ROOT / "docs" / "開發日誌"
CONFIG_PATH = Path(__file__).resolve().parent / "devlog_mirror.json"


def mirror_root() -> Path:
    config = json.loads(CONFIG_PATH.read_text(encoding="utf-8"))
    return Path(os.environ.get(config["env_var"], "").strip() or config["default_root"])


def _lines(path: Path) -> list[str]:
    return path.read_text(encoding="utf-8").replace("\r\n", "\n").split("\n")


def main() -> int:
    sys.stdout.reconfigure(encoding="utf-8")
    check_only = "--check" in sys.argv[1:]
    target = mirror_root()
    if not target.is_dir():
        print(f"Mirror folder not found, nothing copied: {target}")
        print(f"Set NEWFOUND_DEVLOG_MIRROR or edit {CONFIG_PATH.name} if it lives elsewhere.")
        return 0
    copied = kept = 0
    for log in sorted(LOG_DIR.glob("*.md")):
        dest = target / log.name
        if dest.is_file():
            ours, theirs = _lines(log), _lines(dest)
            if ours == theirs:
                continue
            extra = set(theirs) - set(ours)
            if any(line.strip() for line in extra):
                print(f"kept (the mirror has lines the repository lacks): {log.name}")
                kept += 1
                continue
        print(("would copy " if check_only else "copied ") + log.name)
        if not check_only:
            shutil.copy2(log, dest)
        copied += 1
    print(f"{copied} log(s) {'to copy' if check_only else 'copied'}, {kept} kept -> {target}")
    return 0


if __name__ == "__main__":
    sys.exit(main())
