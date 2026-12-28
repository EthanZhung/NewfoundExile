extends SceneTree
## Hands-on playtest launcher for Royal Swordsman v2 skills (WAR-SK-V2 / DEC-402).
## Opens as Lv.100 4th-job Royal Swordsman in wild_red_rock_1 with warrior_kit_version = "v2".
##   Q 炎龍斬 (2段) / W 次元裂斬 / E 聖劍裁決 / R 萬劍天罰
## Hotkeys:
##   F6 = spawn 7 trial monsters around player
##   F7 = toggle male / female
##   F8 = toggle cannot-die
##   F9 = toggle CD preset (fast 3/5/9/18s <-> proposal 5/7/12/45s)
##   F11 = toggle skill kit version (v2 <-> legacy)

const TRIAL_IDS := [
	"smiling_monkey", "angry_sprite", "fierce_monkey", "wild_spellbook",
	"masked_assassin", "rogue_robot", "apprentice_skeleton",
]

const JobSystem = preload("res://scripts/core/job_system.gd")
const SkillData = preload("res://scripts/skills/skill_data.gd")
const Saves = preload("res://scripts/save_manager.gd")

var _gender := "male"
var _scene := "wild_red_rock_1"
var _safe := true
var _player: CharacterBody2D
var _world: Node2D
var _held := {}

func _initialize() -> void:
	SkillData.warrior_kit_override = "v2"
	SkillData.warrior_v2_tuning_override = "fast"
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--gender="):
			_gender = "female" if arg.substr(9) == "female" else "male"
		elif arg.begins_with("--scene="):
			_scene = arg.substr(8)
		elif arg == "--proposal":
			SkillData.warrior_v2_tuning_override = "proposal"
	_run.call_deferred()

func _run() -> void:
	Saves.save_path = "user://playtest_warrior_v2.json"
	Saves.account_path = "user://playtest_warrior_v2_account.json"
	Saves.delete_save()
	Saves.delete_account_save()
	var game: Node = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	root.add_child(game)
	current_scene = game
	_world = game.get_node("World")
	_player = game.get_node("Player")
	for i in range(5):
		await process_frame
	_player.call("debug_max_out", "warrior")
	_player.call("set_character", "warrior", _gender)
	_give_skills()
	game.call("switch_scene", _scene)
	await create_timer(1.6).timeout
	(game.get_node("HUD") as Node).call("close_panels")
	var open: Vector2 = _player.global_position + Vector2(176, 0)
	if not _scene.ends_with("_boss") and bool(_world.call("is_cell_walkable_for_bot", _world.call("world_to_tile", open))):
		_player.call("teleport_to", open)
	_say("劍士新版四技能(v2/快節奏)：Q 炎龍斬(二段) W 次元裂斬 E 聖劍裁決 R 萬劍天罰｜F6 刷怪 F9 切冷卻 F11 切舊版")
	print("PLAY_WARRIOR_V2 ready: kit=%s tuning=%s scene=%s" % [SkillData.get_warrior_kit_version(), SkillData.get_warrior_v2_tuning(), _scene])

func _give_skills() -> void:
	_player.level = 100
	_player.job_tier = 4
	_player.unlocked_skill_ids = JobSystem.expected_unlocked_skills("warrior", 4)
	_player.call("recalculate_stats")
	_player.hp = _player.max_hp

func _process(_delta: float) -> bool:
	if not is_instance_valid(_player):
		return false
	if _safe and not _player.call("is_dead"):
		_player.hp = _player.max_hp
	if _pressed(KEY_F6):
		_spawn_ring()
	if _pressed(KEY_F7):
		_gender = "female" if _gender == "male" else "male"
		_player.call("set_character", "warrior", _gender)
		_give_skills()
	if _pressed(KEY_F8):
		_safe = not _safe
		_say("不會死亡：%s" % ("開" if _safe else "關"))
	if _pressed(KEY_F9):
		var next_t := "proposal" if SkillData.get_warrior_v2_tuning() == "fast" else "fast"
		SkillData.warrior_v2_tuning_override = next_t
		_player.skill_caster.reset_all()
		_say("冷卻檔位：%s" % ("提案 5/7/12/45s" if next_t == "proposal" else "快節奏 3/5/9/18s"))
	if _pressed(KEY_F11):
		var next_v := "legacy" if SkillData.is_warrior_v2_active() else "v2"
		SkillData.warrior_kit_override = next_v
		_player.skill_caster.reset_all()
		_player.skill_executor.reset()
		_say("技能版本：%s" % ("新版四技能 (v2)" if next_v == "v2" else "舊版技能 (legacy)"))
	return false

func _pressed(key: Key) -> bool:
	var down := Input.is_physical_key_pressed(key)
	var hit := down and not bool(_held.get(key, false))
	_held[key] = down
	return hit

func _say(text: String) -> void:
	_player.call("_float_message", text, Color("#fde047"), 16)

func _spawn_ring() -> void:
	var spots := _trial_spots()
	if spots.size() != TRIAL_IDS.size():
		_say("附近空間不足，請移到空曠處再按 F6")
		return
	for previous in get_nodes_in_group("warrior_f6"):
		previous.free()
	for i in TRIAL_IDS.size():
		_spawn_trial(TRIAL_IDS[i], spots[i])

func _trial_spots() -> Array[Vector2]:
	var center := _player.global_position
	var cell: Vector2i = _world.world_to_tile(center)
	var candidates: Array[Vector2] = []
	for y in range(-4, 5):
		for x in range(-4, 5):
			var tile := cell + Vector2i(x, y)
			var point: Vector2 = _world.tile_to_world(tile)
			if point.distance_to(center) >= 48.0 and _world.is_cell_walkable_for_bot(tile):
				candidates.append(point)
	var spots: Array[Vector2] = []
	for i in TRIAL_IDS.size():
		var target := center + Vector2.RIGHT.rotated(TAU * i / TRIAL_IDS.size()) * 100.0
		var best := -1
		for j in candidates.size():
			if best < 0 or candidates[j].distance_squared_to(target) < candidates[best].distance_squared_to(target):
				best = j
		if best < 0:
			break
		spots.append(candidates.pop_at(best))
	return spots

func _spawn_trial(id: String, at: Vector2) -> void:
	var path := "res://scripts/enemies/skeleton_apprentice.gd" if id == "apprentice_skeleton" else "res://scripts/enemies/wild_enemy.gd"
	var enemy := (load(path) as GDScript).new() as CharacterBody2D
	enemy.setup_wild(id, 25, "normal", at, _world)
	enemy.max_hp = 8000
	enemy.hp = enemy.max_hp
	enemy.add_to_group("warrior_f6")
	(_world.get("enemy_container") as Node).add_child(enemy)
