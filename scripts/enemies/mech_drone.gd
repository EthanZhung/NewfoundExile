extends "res://scripts/enemies/skeleton_apprentice.gd"

## 不受控的機器人 called by the big robot: a normal one of the boss's level. Like the apprentices it
## is worth no EXP and no loot, and falls together with its master.

func setup_drone(id: String, boss: CharacterBody2D, pos: Vector2) -> void:
	setup_wild(id, boss.level, "normal", pos, boss.world_ref)
	aggro_range = boss.aggro_range
	_atk_cd = randf_range(0.6, _interval) # so that a whole group does not shoot at once
