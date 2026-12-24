extends SceneTree
## Casts every job skill in a real scene and saves one contact sheet per job, so the VFX can be
## reviewed without playing. Rows: skills (basic, Q, W, E, R). Columns: moments after the cast.
##
## Needs a real renderer (not --headless):
##   godot --path . --script res://tools/capture_skill_vfx.gd -- --out=C:/tmp/skill_vfx [--job=mage] [--aim=left]
##   [--gender=male] [--times=0.06,0.12,...] [--slow=0.1] (slow motion, for moments closer together than a screenshot takes)

const JobSystem = preload("res://scripts/core/job_system.gd")
const Saves = preload("res://scripts/save_manager.gd")

const JOBS: Array[String] = ["warrior", "ninja", "lancer", "mechanist", "druid", "mage"]
var _times: Array[float] = [0.06, 0.16, 0.3, 0.45, 0.65, 0.9, 1.2, 1.8]
const CROP := Vector2i(880, 660)
const CELL := Vector2i(440, 330)
const DUMMY_SRC := """extends CharacterBody2D
var hp: int = 1000000
var max_hp: int = 1000000
func _ready() -> void:
	add_to_group("enemies")
	collision_layer = 0
	collision_mask = 0
func get_combat_stats(_lv: int = -1) -> Dictionary:
	return {"level": 1, "defense": 0, "evasion": 0, "crit_resist": 0.0, "hp": hp}
func take_damage(amount: int, _kb: Vector2, _crit: bool = false, _attacker: Node = null) -> void:
	hp = maxi(1, hp - amount)
func _draw() -> void:
	draw_circle(Vector2(0, -10), 11.0, Color("#5fbf5f"))
	draw_circle(Vector2(0, 2), 9.0, Color(0, 0, 0, 0.25))
"""

var _out := ""
var _jobs: Array[String] = JOBS
var _aim := Vector2.RIGHT
var _slow := 1.0
var _gender := ""
var world: Node2D
var player: CharacterBody2D
var _dummy_script: GDScript

func _initialize() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--out="):
			_out = arg.substr(6)
		elif arg.begins_with("--job="):
			_jobs = [arg.substr(6)]
		elif arg.begins_with("--aim="):
			_aim = {"left": Vector2.LEFT, "up": Vector2.UP, "down": Vector2.DOWN, "upright": Vector2(1, -1).normalized(), "downleft": Vector2(-1, 1).normalized()}.get(arg.substr(6), Vector2.RIGHT)
		elif arg.begins_with("--gender="):
			_gender = arg.substr(9)
		elif arg.begins_with("--times="):
			_times.clear()
			for t in arg.substr(8).split_floats(","):
				_times.append(t)
		elif arg.begins_with("--slow="):
			_slow = clampf(arg.substr(7).to_float(), 0.02, 1.0)
	if _out == "":
		printerr("capture_skill_vfx: pass --out=<absolute folder>")
		quit(1)
		return
	DirAccess.make_dir_recursive_absolute(_out)
	_run.call_deferred()

func _wait(sec: float) -> void:
	await create_timer(sec).timeout

func _run() -> void:
	var stamp := Time.get_ticks_usec()
	Saves.save_path = "user://capture_vfx_%d.json" % stamp
	Saves.account_path = "user://capture_vfx_account_%d.json" % stamp
	_dummy_script = GDScript.new()
	_dummy_script.source_code = DUMMY_SRC
	_dummy_script.reload()
	var game: Node = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	root.add_child(game)
	world = game.get_node("World")
	player = game.get_node("Player")
	await _wait(0.3)
	game.call("switch_scene", "village_warrior")
	await _wait(1.5)
	(game.get_node("HUD") as CanvasLayer).visible = false
	for job: String in _jobs:
		await _capture_job(job)
	game.free()
	Saves.delete_save()
	Saves.delete_account_save()
	quit(0)

func _clear() -> void:
	for e in get_nodes_in_group("enemies"):
		e.free()
	for c in (world.get("projectile_container") as Node).get_children():
		c.free()

func _capture_job(job: String) -> void:
	var slots: Array[String] = ["Q", "W", "E", "R"]
	if JobSystem.get_basic_skill_id(job) != "":
		slots.push_front("basic")
	var sheet := Image.create(CELL.x * _times.size(), CELL.y * slots.size(), false, Image.FORMAT_RGBA8)
	for row in range(slots.size()):
		_clear()
		if _gender == "":
			player.call("set_character", job)
		else:
			player.call("set_character", job, _gender)
		player.level = 100
		player.job_tier = 4
		player.unlocked_skill_ids = JobSystem.expected_unlocked_skills(job, 4)
		player.call("recalculate_stats")
		player.skill_caster.reset_all()
		player.skill_executor.reset()
		player.call("teleport_to", world.call("get_spawn_world_pos"))
		for off: Vector2 in [_aim * 58.0, _aim * 110.0 + _aim.orthogonal() * 40.0]:
			var d := CharacterBody2D.new()
			d.set_script(_dummy_script)
			d.global_position = player.global_position + off
			(world.get("enemy_container") as Node).add_child(d)
		await _wait(0.5)
		player.skill_aim_override = player.global_position + _aim * 70.0
		Engine.time_scale = _slow
		var t0 := Time.get_ticks_msec()
		if slots[row] == "basic":
			_basic()
		else:
			player.call("try_use_skill_slot", slots[row])
		for col in range(_times.size()):
			while Time.get_ticks_msec() - t0 < int(_times[col] * 1000.0 / _slow):
				await process_frame
			await RenderingServer.frame_post_draw
			var img := root.get_texture().get_image()
			img.convert(Image.FORMAT_RGBA8)
			var at: Vector2 = root.get_final_transform() * root.get_canvas_transform() * (player.global_position + _aim * 30.0)
			var src := Rect2i(Vector2i(at) - CROP / 2, CROP)
			var cell := img.get_region(src)
			cell.resize(CELL.x, CELL.y, Image.INTERPOLATE_BILINEAR)
			sheet.blit_rect(cell, Rect2i(Vector2i.ZERO, CELL), Vector2i(col * CELL.x, row * CELL.y))
		if slots[row] != "basic":
			_press_again(player, slots[row])
		Engine.time_scale = 1.0
	sheet.save_png("%s/%s.png" % [_out, job])
	print("saved %s" % job)

## Same spec the weapon attack uses, without needing an equipped weapon.
func _basic() -> void:
	var sk: Dictionary = player.call("get_basic_attack_skill")
	player.call("_spawn_wind_projectile", _aim, 10, false, {"projectile_range": 280.0, "vfx_id": str(sk.get("id", ""))}, 1.0)

## A second press of `slot` stops its toggled skill (lancer R, warrior W) if it is still running.
func _press_again(player: Node, slot: String) -> void:
	if str((player.get("skill_executor") as Object).call("get_channel_slot")) == slot.to_upper():
		player.call("try_use_skill_slot", slot)
