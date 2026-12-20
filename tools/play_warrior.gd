extends SceneTree
## Opens the real game as a Lv.100 fourth-job warrior next to wild monsters, for trying out the skills
## by hand. Uses its own save files, so real saves are never touched. Started by play_warrior.cmd.
## play_skeleton_mage.cmd starts the same thing in the arena of the skeleton mage.
##   godot --path . --script res://tools/play_warrior.gd [-- --gender=female --scene=wild_red_rock_1]
## Extra keys: F6 = 16 monsters around the player, F7 = male / female, F8 = cannot die (on at the start).

const JobSystem = preload("res://scripts/core/job_system.gd")
const Saves = preload("res://scripts/save_manager.gd")

## Overridden by the launchers of the other jobs (play_ninja.gd).
var _job := "warrior"
## Save file name tag; empty uses the job (user://playtest_<job>.json).
var _save_tag := ""
var _hint := "按住 W 旋風斬　Q 橫掃　R 震地"
## Name of the save files when a launcher wants its own (play_skill_motion.gd); else the job.
var _save_tag := ""
var _gender := "male"
var _scene := "wild_red_rock_1"
var _safe := true
var _player: CharacterBody2D
var _world: Node2D
## Self-check: spin among 16 monsters, save this picture and quit.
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
	_say(_hint + "　F6 召喚怪物　F7 換性別")
	print("PLAY ready: %s %s tier %d, scene %s" % [_player.job_id, _player.gender, _player.job_tier, _scene])
	if _shot != "":
		_spawn_ring()
		_player.set("skill_hold_override", true)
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
	for i in range(16):
		var m := (load("res://scripts/enemies/wild_enemy.gd") as GDScript).new() as Node2D
		var at := _player.global_position + Vector2(95.0 if i % 2 else 65.0, 0).rotated(TAU * i / 16.0)
		m.call("setup_wild", "masked_swordsman", 25, "normal", at, _world)
		(_world.get("enemy_container") as Node).add_child(m)
		m.set("max_hp", 3000) # lasts long enough to watch a full spin
		m.set("hp", 3000)
