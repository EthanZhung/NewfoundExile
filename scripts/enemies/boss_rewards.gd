extends RefCounted

## BOSS-RWD-001 (DEC-409): what every boss drops on top of its gold: equipment with a lowest
## possible quality, and an atlas roll. Numbers: enemies_config.json `runtime.boss_equipment_min_rarity`
## (one item per entry), loot_config.json `atlas_drop_rarity_mult.boss`.

const EquipmentGenerator = preload("res://scripts/equipment/equipment_generator.gd")
const EnemyDataScript = preload("res://scripts/enemies/enemy_data.gd")
const AtlasInstance = preload("res://scripts/dungeon/atlas_instance.gd")
const DropBonus = preload("res://scripts/equipment/drop_bonus.gd")

## `guaranteed` false = the same number of items, but of any quality.
static func drop(world: Node2D, pos: Vector2, item_level: int, player: Variant, guaranteed: bool = true) -> void:
	# A weapon with a guaranteed quality is one this character can use.
	var job := str(player.get("job_id")) if is_instance_valid(player) else ""
	for entry: Variant in EnemyDataScript.runtime().get("boss_equipment_min_rarity", ["common"]):
		var min_rarity := str(entry) if guaranteed else "common"
		var item := EquipmentGenerator.generate_random_equipment(item_level, "", job if min_rarity != "common" else "", null, {}, {}, min_rarity)
		if not item.is_empty():
			world.spawn_equipment_loot(item, pos + Vector2(randf_range(-24.0, 24.0), randf_range(-18.0, 18.0)))
	AtlasInstance.drop_atlas_at(world, pos, "boss", DropBonus.item_mult(player)) # DUN-001

## Tuned numbers of a slime king; its script keeps the fallback values.
static func slime_king(boss_id: String) -> Dictionary:
	return EnemyDataScript._dict(EnemyDataScript._dict(EnemyDataScript.runtime(), "slime_kings"), boss_id)
