"""Turn the rows of tools/bench_party_survival.gd into markdown tables.

Usage:
    python tools/bench_party_survival_report.py rows1.jsonl [rows2.jsonl ...]

A variant is compared with `current` on the same job, seed and gear, so every table line covers the
same fights. A line whose fight counts differ between variants is an unfinished run.
"""

from __future__ import annotations

import json
import sys
from collections import defaultdict

VARIANTS = ["no_shield", "invuln_0", "invuln_0.36", "current", "layers_3", "regen_20", "layers_3_regen_20"]


def mean(rows: list[dict], key: str) -> float:
    return sum(float(r[key]) for r in rows) / len(rows)


def main() -> int:
    sys.stdout.reconfigure(encoding="utf-8")
    groups: dict[tuple, list[dict]] = defaultdict(list)
    errors = 0
    for path in sys.argv[1:]:
        with open(path, encoding="utf-8") as f:
            for line in f:
                row = json.loads(line)
                if "error" in row:
                    errors += 1
                    print("ERROR", line.strip())
                    continue
                groups[(row["encounter"], row["level"], row["gear"], row["variant"])].append(row)
    lines = sorted({k[:3] for k in groups})
    for enc in dict.fromkeys(k[0] for k in lines):
        print(f"\n### {enc}\n")
        print("| Lv | gear | variant | fights | cleared | player down | time out | adventurer downs | fight sec | player lowest HP | HP lost player | HP lost adventurers |")
        print("|---:|---|---|---:|---:|---:|---:|---:|---:|---:|---:|---:|")
        for _, level, gear in (k for k in lines if k[0] == enc):
            for variant in VARIANTS:
                rows = groups.get((enc, level, gear, variant))
                if not rows:
                    continue
                count = {o: sum(r["outcome"] == o for r in rows) for o in ("win", "player_down", "timeout")}
                print(f"| {level} | {gear} | {variant} | {len(rows)} | {count['win']} | {count['player_down']} | {count['timeout']} "
                      f"| {mean(rows, 'bot_downs'):.2f} | {mean(rows, 'fight_sec'):.1f} | {mean(rows, 'player_low_hp') * 100:.0f}% "
                      f"| {mean(rows, 'hp_lost_player'):.0f} | {mean(rows, 'hp_lost_bots'):.0f} |")
    return 1 if errors else 0


if __name__ == "__main__":
    raise SystemExit(main())
