"""Get a fresh worktree (Orca, Claude Code or `git worktree add`) ready for work.

A new worktree is a clean checkout: no Godot import cache, so every texture would be missing until
Godot imports the project once. This script, run from the worktree root (orca.yaml runs it for
every new Orca workspace):
    1. finds the Godot 4.7.2 console executable
    2. imports the project headless (about 5 min with the cache .worktreeinclude copies, 8 without)
    3. checks that the art library and the devlog mirror can be found (warnings only)
    4. prints the rules every agent must read before starting

Godot is looked up, in this order: the environment variable NEWFOUND_GODOT, then
Godot_v4.7.2-stable_win64_console.exe on PATH, then any Godot*console*.exe on PATH.

Exit code 0 = ready. 1 = Godot not found or the import failed (the agent should not start).

Usage:
    python tools/worktree_setup.py [--skip-import]
"""

from __future__ import annotations

import os
import shutil
import subprocess
import sys
import time
from pathlib import Path

REPO_ROOT = Path(__file__).resolve().parent.parent
sys.path.insert(0, str(Path(__file__).resolve().parent))

from art_paths import art_root  # noqa: E402
from sync_devlog_mirror import mirror_root  # noqa: E402

GODOT_NAME = "Godot_v4.7.2-stable_win64_console.exe"
IMPORT_TIMEOUT_SEC = 1800


def find_godot() -> Path | None:
    configured = os.environ.get("NEWFOUND_GODOT", "").strip()
    if configured:
        return Path(configured) if Path(configured).is_file() else None
    found = shutil.which(GODOT_NAME)
    if found:
        return Path(found)
    for folder in os.environ.get("PATH", "").split(os.pathsep):
        if folder and Path(folder).is_dir():
            for exe in sorted(Path(folder).glob("Godot*console*.exe")):
                return exe
    return None


def run_import(godot: Path) -> bool:
    cached = (REPO_ROOT / ".godot" / "imported").is_dir()
    print(f"Importing the project ({'cache copied, about 5 minutes' if cached else 'no cache, about 8 minutes'}) ...")
    start = time.monotonic()
    try:
        result = subprocess.run(
            [str(godot), "--headless", "--path", str(REPO_ROOT), "--import"],
            capture_output=True, text=True, encoding="utf-8", errors="replace", timeout=IMPORT_TIMEOUT_SEC,
        )
    except subprocess.TimeoutExpired:
        print(f"[FAIL] Godot import did not finish within {IMPORT_TIMEOUT_SEC} s")
        return False
    errors = [line for line in (result.stdout + result.stderr).splitlines()
              if line.startswith("ERROR") and "resources still in use at exit" not in line]
    for line in errors[:20]:
        print("  " + line)
    print(f"Import finished in {time.monotonic() - start:.0f} s, exit {result.returncode}, {len(errors)} error line(s)")
    return result.returncode == 0 and not errors


def main() -> int:
    sys.stdout.reconfigure(encoding="utf-8")
    print(f"Worktree: {REPO_ROOT}")
    ok = True
    godot = find_godot()
    if godot is None:
        print(f"[FAIL] Godot not found. Put {GODOT_NAME} on PATH or set NEWFOUND_GODOT to its full path.")
        ok = False
    else:
        print(f"Godot: {godot}")
        if "--skip-import" not in sys.argv[1:]:
            ok = run_import(godot) and ok

    art = art_root()
    print(f"Art library: {art}" if art.is_dir() else
          f"[WARN] Art library not found: {art} (only importers need it; set NEWFOUND_ART_ROOT)")
    mirror = mirror_root()
    print(f"Devlog mirror: {mirror}" if mirror.is_dir() else
          f"[WARN] Devlog mirror not found: {mirror} (set NEWFOUND_DEVLOG_MIRROR)")

    print()
    print("Before any work, read AGENTS.md (section 7 covers several agents working at once).")
    print("Run checks only through tools/run_all_checks.ps1; it lets one run go at a time.")
    print("READY" if ok else "NOT READY")
    return 0 if ok else 1


if __name__ == "__main__":
    sys.exit(main())
