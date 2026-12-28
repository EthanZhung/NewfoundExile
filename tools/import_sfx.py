"""Import the sound effects (SFX-001) into assets/audio/sfx/.

Sources:
    1. the npm package `game-sound-effects` 0.2.6 (public/sounds): Kenney's packs and OpenGameArt clips, all CC0
    2. human voices ("ufo:") from UFO: Alien Invasion, CC BY-SA 3.0, in Ubuntu's `ufoai-sound` 2.5-2 package
       (usr/share/games/ufoai/base/0snd.pk3 is a zip file). Its other sounds have other licences: check
       usr/share/doc/ufoai-sound/copyright before taking more.
Each output is one source, or several mixed together, cut to its first sound, with the same loudness inside
one event and saved as 44.1 kHz mono WAV, so it starts without delay.

Usage (needs ffmpeg and numpy):
    npm pack game-sound-effects@0.2.6 && tar xzf game-sound-effects-0.2.6.tgz
    python tools/import_sfx.py package/public/sounds <unpacked 0snd.pk3>/sound
"""

from __future__ import annotations

import subprocess
import sys
import wave
from pathlib import Path

import numpy as np

RATE = 44100
OUT = Path(__file__).resolve().parent.parent / "assets" / "audio" / "sfx"

Layer = tuple[str, float, float]  # source, gain, seconds left out at its start


def series(count: int, *layers: tuple[str, float]) -> list[list[Layer]]:
    """Variants that differ only in the number at the end of each source ({i})."""
    return [[(rel.format(i=i), gain, 0.0) for rel, gain in layers] for i in range(count)]


def cut(blade: str, skip: float, flesh: str, punch: str) -> list[Layer]:
    """A blade going through: the slicing part of a knife, something wet and a dull blow, all at once."""
    return [(f"rpg-audio/{blade}", 1.0, skip), (f"opengameart/{flesh}", 0.7, 0.0), (f"impact-sounds/{punch}", 0.8, 0.0)]


def voice(name: str) -> list[Layer]:
    return [(f"ufo:{name}", 1.0, 0.0)]


# output name -> one list of layers per variant
EVENTS: dict[str, list[list[Layer]]] = {
    "hit": [
        cut("knifeSlice", 0.12, "squish-4", "impactPunch_medium_000"),
        cut("knifeSlice2", 0.20, "squish-3", "impactPunch_medium_001"),
        cut("drawKnife3", 0.0, "squish-5", "impactPunch_medium_002"),
        cut("knifeSlice", 0.15, "squish-3", "impactPunch_medium_003"),
        cut("knifeSlice2", 0.23, "squish-4", "impactPunch_medium_004"),
    ],
    "hit_crit": [
        cut("knifeSlice2", 0.20, "squish-4", "impactPunch_heavy_000") + [("impact-sounds/impactPlate_light_000", 0.2, 0.0)],
        cut("knifeSlice", 0.12, "squish-3", "impactPunch_heavy_001") + [("impact-sounds/impactPlate_light_001", 0.2, 0.0)],
        cut("drawKnife3", 0.0, "squish-4", "impactPunch_heavy_002") + [("impact-sounds/impactPlate_light_002", 0.2, 0.0)],
    ],
    "hurt": series(5, ("impact-sounds/impactGeneric_light_00{i}", 0.7), ("impact-sounds/impactSoft_medium_00{i}", 1.0)),
    "shield_block": series(5, ("impact-sounds/impactGlass_medium_00{i}", 1.0)),
    "footstep_grass": series(5, ("impact-sounds/footstep_grass_00{i}", 1.0)),
    "footstep_stone": series(5, ("impact-sounds/footstep_concrete_00{i}", 1.0)),
    "enemy_death": series(5, ("impact-sounds/impactSoft_heavy_00{i}", 1.0), ("rpg-audio/dropLeather", 0.8)),
    "slime_death": series(1, ("sci-fi-sounds/slime_000", 1.0)),
    "boss_death": series(1, ("sci-fi-sounds/explosionCrunch_003", 1.0), ("sci-fi-sounds/lowFrequency_explosion_001", 1.0)),
    "death_male": [voice("civilians/civmaledeath01a"), voice("civilians/civmaledeath02a")],
    "death_female": [voice("civilians/civfemdeath01a"), voice("civilians/civfemdeath02a")],
    "death_foe": [voice(f"soldiers/maledeath0{n}") for n in (1, 2, 5)],
    "level_up": series(1, ("music-jingles/jingles_STEEL10", 1.0)),
}
MAX_SEC = 1.8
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
    cc0, ufo = Path(sys.argv[1]), Path(sys.argv[2])
    OUT.mkdir(parents=True, exist_ok=True)
    for name, variants in EVENTS.items():
        for i, layers in enumerate(variants):
            parts = []
            for rel, gain, skip in layers:
                src = ufo / (rel[4:] + ".ogg") if rel.startswith("ufo:") else cc0 / (rel + ".mp3")
                parts.append(load(src)[int(skip * RATE):] * gain)
            mix = np.zeros(max(len(p) for p in parts))
            for p in parts:
                mix[:len(p)] += p
            fade = min(len(mix), int(RATE * 0.02))
            if len(mix) > MAX_SEC * RATE:
                mix, fade = mix[:int(MAX_SEC * RATE)], int(RATE * 0.35)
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
