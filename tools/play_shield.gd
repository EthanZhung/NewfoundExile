extends "res://tools/play_warrior.gd"
## Hands-on test of the base shield (SHIELD-001, DEC-388) with a character like the ones in the LOG-100
## simulation: Lv.60 warrior, seven uncommon Lv.60 items without potential, stat points spent.
## The other launchers start without gear or points, which makes every fight far harder than in the game.
## Started by play_shield.cmd. Own save files.
## Extra keys: F6 = four Lv.60 monsters, F7 = male / female, F8 = cannot die (off at the start).

const LEVEL := 60
const PACK := 4

func _init() -> void:
	_save_tag = "shield"
	_scene = "wild_emerald_2"
	_safe = false
	_hint = "護盾 3 層試玩　F8 不會死亡：關"

func _give_skills() -> void:
	# Loaded here: these scripts name autoloads, which do not exist yet when this one compiles.
	var generator: GDScript = load("res://scripts/equipment/equipment_generator.gd")
	var items: GDScript = load("res://scripts/item_db.gd")
	_player.level = LEVEL
	_player.job_tier = 3
	_player.unlocked_skill_ids = JobSystem.expected_unlocked_skills(_job, 3)
	var points := (LEVEL - 1) * 5
	_player.allocated_stats = {"attack": roundi(points * 0.4), "max_hp": roundi(points * 0.4),
		"defense": points - 2 * roundi(points * 0.4), "hit": 0, "evasion": 0}
	_player.unspent_stat_points = 0
	var weapon := ""
	for id: String in items.V2_WEAPON_IDS:
		if weapon == "" and str(items.ITEMS[id].get("job_limit", "")) == _job:
			weapon = id
	for id: String in [weapon] + Array(items.V2_ARMOR_ACCESSORY_IDS):
		var item: Dictionary = generator.create_instance(id, LEVEL, "uncommon")
		_player.equipment_slots[str(item["slot"])] = item
	_player.call("recalculate_stats")
	_player.hp = _player.max_hp
	_player.hp_changed.emit(_player.hp, _player.max_hp)
	_player.equipment_changed.emit(_player.equipment_slots)

func _spawn_ring() -> void:
	var spawner: GDScript = load("res://scripts/enemies/wild_spawner.gd")
	for i in PACK:
		var at := _player.global_position + Vector2(100, 0).rotated(TAU * i / PACK)
		if _world.is_cell_walkable_for_bot(_world.world_to_tile(at)):
			spawner.spawn_monster(_world, TRIAL_IDS[i], LEVEL, "normal", at)
	print("PLAY F6 Lv.%d" % LEVEL)
