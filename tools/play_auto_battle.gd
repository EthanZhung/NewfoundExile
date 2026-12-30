extends "res://tools/play_warrior.gd"
## A Lv.20 character in the dungeon with gear of that level, to try auto-battle around walls
## (AUTO-005..007). Own save files (user://playtest_auto*.json). Started by play_auto_battle.cmd.
## Extra keys: F4 = next job (warrior, mage, novice), F5 = open an atlas dungeon. F6 to F8 as in play_warrior.gd.

const LEVEL := 20
const JOBS := ["warrior", "mage", "novice"]
const GEAR := ["eq_armor", "eq_pants", "eq_boots", "eq_gloves", "eq_earring", "eq_ring"]

func _initialize() -> void:
	_save_tag = "auto"
	_scene = "dungeon"
	_hint = "開啟自動戰鬥試試看　F4 換職業　F5 輿圖副本"
	super()

func _give_skills() -> void:
	var tier := 0 if _job == "novice" else 1
	_player.level = LEVEL
	_player.job_tier = tier
	_player.unlocked_skill_ids = JobSystem.expected_unlocked_skills(_job, tier)
	var generator: GDScript = load("res://scripts/equipment/equipment_generator.gd")
	for slot: String in _player.equipment_slots:
		_player.equipment_slots[slot] = null
	for id: String in GEAR:
		var item: Dictionary = generator.create_instance(id, LEVEL, "common")
		_player.equipment_slots[str(item["slot"])] = item
	_player.call("recalculate_stats")
	_player.hp = _player.max_hp

func _process(delta: float) -> bool:
	if is_instance_valid(_player) and _pressed(KEY_F4):
		_job = JOBS[(JOBS.find(_job) + 1) % JOBS.size()]
		_player.call("set_character", _job, _gender)
		_give_skills()
		_say("職業：%s" % JobSystem.get_job_data(_job).get("name", _job))
	if is_instance_valid(_player) and _pressed(KEY_F5):
		open_atlas()
	return super(delta)

func open_atlas() -> void:
	var game := current_scene
	game.call("switch_scene", "star_ring_city")
	await create_timer(1.6).timeout
	_player.call("pickup_item", "dungeon_atlas", 1)
	game.call("open_atlas_dungeon")
