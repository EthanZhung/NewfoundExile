"""Import the sound effects (SFX-001) into assets/audio/sfx/.

Sources:
    1. the npm package `game-sound-effects` 0.2.6 (public/sounds): Kenney's packs and OpenGameArt clips, all CC0
    2. human voices and blades ("0ad:") from 0 A.D. by Wildfire Games, CC BY-SA 3.0 (its audio/LICENSE.txt), in Ubuntu's
       `0ad-data` 0.0.26-1 package (usr/share/games/0ad/mods/public/public.zip).
    3. shots and spells ("flare:") from Flare, CC BY-SA 3.0, in Ubuntu's `flare-game` 1.14-1 package
       (usr/share/games/flare/mods/fantasycore/soundfx).
Each output is one source, or several mixed together, cut to its first sound, with the same loudness inside
one event and saved as 44.1 kHz mono WAV, so it starts without delay.

Usage (needs ffmpeg and numpy):
    npm pack game-sound-effects@0.2.6 && tar xzf game-sound-effects-0.2.6.tgz
    python tools/import_sfx.py package/public/sounds <unpacked public.zip>/audio <flare soundfx>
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


def voice(name: str) -> list[Layer]:
    return [(f"0ad:actor/human/death/{name}", 1.0, 0.0)]


def blow(i: int) -> Layer:
    return (f"impact-sounds/impactPunch_heavy_00{i}", 0.6, 0.0)


SLASH: Layer = ("0ad:attack/weapon/sword_attack_07", 1.0, 0.085)
CLASH: Layer = ("0ad:attack/weapon/sword_attack_05", 1.0, 0.05)
SHOT: Layer = ("flare:powers/shoot", 1.0, 0.0)

# output name -> one list of layers per variant
EVENTS: dict[str, list[list[Layer]]] = {
    # Chosen by Ethan: 砍 2 and 刀劍 5 for blades, 法術 4 for shots and spells. A crit adds a heavy blow.
    # The swing before the blow is left out, or the sound would come after the damage number.
    "hit": [[SLASH], [CLASH]],
    "hit_crit": [[SLASH, blow(0)], [CLASH, blow(1)]],
    "hit_shot": [[SHOT]],
    "hit_shot_crit": [[SHOT, blow(2)]],
    "hurt": series(5, ("impact-sounds/impactGeneric_light_00{i}", 0.7), ("impact-sounds/impactSoft_medium_00{i}", 1.0)),
    "shield_block": series(5, ("impact-sounds/impactGlass_medium_00{i}", 1.0)),
    "footstep_grass": series(5, ("impact-sounds/footstep_grass_00{i}", 1.0)),
    "footstep_stone": series(5, ("impact-sounds/footstep_concrete_00{i}", 1.0)),
    "enemy_death": series(5, ("impact-sounds/impactSoft_heavy_00{i}", 1.0), ("rpg-audio/dropLeather", 0.8)),
    "slime_death": series(1, ("sci-fi-sounds/slime_000", 1.0)),
    "boss_death": series(1, ("sci-fi-sounds/explosionCrunch_003", 1.0), ("sci-fi-sounds/lowFrequency_explosion_001", 1.0)),
    "death_male": [voice("male_death_28")],
    "death_female": [voice("female_death_10")],
    "level_up": series(1, ("music-jingles/jingles_STEEL10", 1.0)),
}
MAX_SEC = 1.8
PEAK = 0.7  # of full scale; how loud each event plays is set in data/config/sfx.json


def load(path: Path, rumble: bool) -> np.ndarray:
    raw = subprocess.run(
        ["ffmpeg", "-v", "error", "-i", str(path), *([] if rumble else ["-af", "highpass=f=70"]), "-ac", "1", "-ar", str(RATE), "-f", "f32le", "-"],
        capture_output=True, check=True,
    ).stdout
    x = np.frombuffer(raw, "<f4").astype(np.float64)
    level = np.abs(x) / np.abs(x).max()
    return x[int(np.argmax(level > 0.03)):len(x) - int(np.argmax(level[::-1] > 0.003))]


def main() -> int:
    cc0 = Path(sys.argv[1])
    other = {"0ad": Path(sys.argv[2]), "flare": Path(sys.argv[3])}
    OUT.mkdir(parents=True, exist_ok=True)
    for name, variants in EVENTS.items():
        for i, layers in enumerate(variants):
            parts = []
            for rel, gain, skip in layers:
                pack, _, name_in_pack = rel.rpartition(":")
                src = other[pack] / (name_in_pack + ".ogg") if pack else cc0 / (rel + ".mp3")
                parts.append(load(src, not pack)[int(skip * RATE):] * gain)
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
