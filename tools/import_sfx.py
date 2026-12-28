"""Import the first sound effects (SFX-001) into assets/audio/sfx/.

Source: the npm package `game-sound-effects` 0.2.6 (public/sounds), which carries Kenney's CC0 packs as MP3.
Only Kenney packs are used. Each output is one source, or two mixed together, cut to its first sound, with
the same loudness inside one event and saved as 44.1 kHz mono WAV, so it starts without delay.

Usage (needs ffmpeg and numpy):
    npm pack game-sound-effects@0.2.6 && tar xzf game-sound-effects-0.2.6.tgz
    python tools/import_sfx.py package/public/sounds
"""

from __future__ import annotations

import subprocess
import sys
import wave
from pathlib import Path

import numpy as np

RATE = 44100
OUT = Path(__file__).resolve().parent.parent / "assets" / "audio" / "sfx"

# output name -> [(source, gain), ...]; {i} counts the variants.
EVENTS: dict[str, tuple[int, list[tuple[str, float]]]] = {
    "hit": (5, [("impact-sounds/impactPunch_medium_00{i}", 1.0)]),
    "hit_crit": (5, [("impact-sounds/impactPunch_heavy_00{i}", 1.0), ("impact-sounds/impactPlate_light_00{i}", 0.12)]),
    "hurt": (5, [("impact-sounds/impactGeneric_light_00{i}", 0.7), ("impact-sounds/impactSoft_medium_00{i}", 1.0)]),
    "shield_block": (5, [("impact-sounds/impactGlass_medium_00{i}", 1.0)]),
    "footstep_grass": (5, [("impact-sounds/footstep_grass_00{i}", 1.0)]),
    "footstep_stone": (5, [("impact-sounds/footstep_concrete_00{i}", 1.0)]),
    "enemy_death": (5, [("impact-sounds/impactSoft_heavy_00{i}", 1.0), ("rpg-audio/dropLeather", 0.8)]),
    "slime_death": (1, [("sci-fi-sounds/slime_000", 1.0)]),
    "boss_death": (1, [("sci-fi-sounds/explosionCrunch_003", 1.0), ("sci-fi-sounds/lowFrequency_explosion_001", 1.0)]),
    "player_death": (1, [("music-jingles/jingles_STEEL11", 1.0)]),
    "level_up": (1, [("music-jingles/jingles_STEEL10", 1.0)]),
}
PEAK = 0.7  # of full scale; how loud each event plays is set in data/config/sfx.json


def load(path: Path) -> np.ndarray:
    raw = subprocess.run(
        ["ffmpeg", "-v", "error", "-i", str(path), "-ac", "1", "-ar", str(RATE), "-f", "f32le", "-"],
        capture_output=True, check=True,
    ).stdout
    x = np.frombuffer(raw, "<f4").astype(np.float64)
    level = np.abs(x) / np.abs(x).max()
    return x[int(np.argmax(level > 0.03)):len(x) - int(np.argmax(level[::-1] > 0.003))]


def main() -> int:
    src = Path(sys.argv[1])
    OUT.mkdir(parents=True, exist_ok=True)
    for name, (count, layers) in EVENTS.items():
        for i in range(count):
            parts = [load(src / (rel.format(i=i) + ".mp3")) * gain for rel, gain in layers]
            mix = np.zeros(max(len(p) for p in parts))
            for p in parts:
                mix[:len(p)] += p
            fade = min(len(mix), int(RATE * 0.02))
            mix[-fade:] *= np.linspace(1.0, 0.0, fade)
            mix *= PEAK / np.abs(mix).max()
            target = OUT / f"{name}_{i}.wav"
            with wave.open(str(target), "wb") as w:
                w.setnchannels(1)
                w.setsampwidth(2)
                w.setframerate(RATE)
                w.writeframes((mix * 32767).astype("<i2").tobytes())
            print(f"{target.name}  {len(mix) / RATE:.2f} s")
    return 0


if __name__ == "__main__":
    sys.exit(main())
