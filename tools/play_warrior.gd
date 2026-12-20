extends SceneTree
## Opens the real game as a Lv.100 fourth-job warrior next to wild monsters, for trying out the skills
## by hand. Uses its own save files, so real saves are never touched. Started by play_warrior.cmd.
## play_skeleton_mage.cmd starts the same thing in the arena of the skeleton mage.
##   godot --path . --script res://tools/play_warrior.gd [-- --gender=female --scene=wild_red_rock_1]
## Extra keys: F6 = trial monsters around the player, F7 = male / female, F8 = cannot die (on at the start).

const TRIAL_IDS := [
	"smiling_monkey", "angry_sprite", "fierce_monkey", "wild_spellbook",
	"masked_assassin", "rogue_robot", "apprentice_skeleton",
]

const JobSystem = preload("res://scripts/core/job_system.gd")
const Saves = preload("res://scripts/save_manager.gd")

## Overridden by the launchers of the other jobs (play_ninja.gd).
var _job := "warrior"
## Save file name tag; empty uses the job (user://playtest_<job>.json).
var _save_tag := ""
var _hint := "W 旋風斬 7 秒，再按停止　Q 橫掃　R 震地"
var _gender := "male"
var _scene := "wild_red_rock_1"
var _safe := true
var _player: CharacterBody2D
var _world: Node2D
## Self-check: spin among trial monsters, save this picture and quit.
var _shot := ""
var _held := {}

func _initialize() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--gender="):
			_gender = "female" if arg.substr(9) == "female" else "male"
		elif arg.begins_with("--scene="):
			_scene = arg.substr(8)
		elif arg.begins_with("--shot="):
			_shot = arg.substr(7)
	_run.call_deferred()

func _run() -> void:
	var tag := _save_tag if _save_tag != "" else _job
	Saves.save_path = "user://playtest_%s.json" % tag
	Saves.account_path = "user://playtest_%s_account.json" % tag
	Saves.delete_save()
	Saves.delete_account_save()
	var game: Node = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	root.add_child(game)
	current_scene = game
	_world = game.get_node("World")
	_player = game.get_node("Player")
	for i in range(5):
		await process_frame
	_player.call("debug_max_out", _job)
	_player.call("set_character", _job, _gender)
	_give_skills()
	game.call("switch_scene", _scene)
	await create_timer(1.6).timeout
	(game.get_node("HUD") as Node).call("close_panels")
	var open: Vector2 = _player.global_position + Vector2(176, 0) # away from the portal and the panels
	if not _scene.ends_with("_boss") and bool(_world.call("is_cell_walkable_for_bot", _world.call("world_to_tile", open))):
		_player.call("teleport_to", open)
	var summon := "F6 召喚七種怪物" if _job == "warrior" else "F6 召喚怪物"
	_say(_hint + "　" + summon + "　F7 換性別")
	print("PLAY ready: %s %s tier %d, scene %s" % [_player.job_id, _player.gender, _player.job_tier, _scene])
	if _shot != "":
		_spawn_ring()
		_player.call("try_use_skill_slot", "w")
		await create_timer(1.3).timeout
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png(_shot)
		quit(0)

func _give_skills() -> void:
	_player.level = 100
	_player.job_tier = 4
	_player.unlocked_skill_ids = JobSystem.expected_unlocked_skills(_job, 4)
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
		_player.call("set_character", _job, _gender)
		_give_skills()
	if _pressed(KEY_F8):
		_safe = not _safe
		_say("不會死亡：%s" % ("開" if _safe else "關"))
	return false

func _pressed(key: Key) -> bool:
	var down := Input.is_physical_key_pressed(key)
	var hit := down and not bool(_held.get(key, false))
	_held[key] = down
	return hit

func _say(text: String) -> void:
	_player.call("_float_message", text, Color("#fde047"), 16)

func _spawn_ring() -> void:
	if _job != "warrior":
		for i in range(16):
			var offset := Vector2(95.0 if i % 2 else 65.0, 0).rotated(TAU * i / 16.0)
			_spawn_trial("masked_swordsman", _player.global_position + offset)
		return

	var spots := _trial_spots()
	if spots.size() != TRIAL_IDS.size():
		_say("附近空間不足，請移到空曠處再按 F6")
		return
	for previous in get_nodes_in_group("warrior_f6"):
		previous.free()
	for i in TRIAL_IDS.size():
		_spawn_trial(TRIAL_IDS[i], spots[i])
	print("PLAY F6 ", TRIAL_IDS)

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
	enemy.max_hp = 3000
	enemy.hp = enemy.max_hp
	if _job == "warrior":
		enemy.add_to_group("warrior_f6")
	_world.enemy_container.add_child(enemy)
