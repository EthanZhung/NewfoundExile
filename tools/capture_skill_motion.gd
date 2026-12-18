extends SceneTree
## MOTION-1 (DEC-348) screenshots in the real game: 躍擊 take-off / peak / landing / after, 雙重打擊
## before and after each step, and an engine dash of 90 px stopped by a village wall and by the sky
## walkway edge. Every crop is fixed on the ground (not on the player), so movement shows; the red
## line marks where the feet started, the yellow line the wall or walkway edge.
## Saves <out>/<row>_<shot>.png; tools/make_motion_sheet.py puts them into sheet.png.
##
## Needs a real renderer (not --headless):
##   godot --path . --script res://tools/capture_skill_motion.gd -- --out=C:/tmp/motion1

const JobSystem = preload("res://scripts/core/job_system.gd")
const Saves = preload("res://scripts/save_manager.gd")

const SLOW := 0.05
const CELL := Vector2i(320, 320)
const RED := Color(0.95, 0.2, 0.2)
const YELLOW := Color(1.0, 0.85, 0.1)

var game: Node
var world: Node2D
var player: CharacterBody2D
var out := ""

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--out="):
			out = arg.substr(6)
	if out == "":
		printerr("capture_skill_motion: pass --out=<absolute folder>")
		quit(1)
		return
	DirAccess.make_dir_recursive_absolute(out)
	var stamp := Time.get_ticks_usec()
	Saves.save_path = "user://playtest_capture_motion_%d.json" % stamp
	Saves.account_path = "user://playtest_capture_motion_account_%d.json" % stamp
	game = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	root.add_child(game)
	current_scene = game
	world = game.get_node("World")
	player = game.get_node("Player")
	for i in range(5):
		await process_frame
	player.call("debug_max_out", "warrior")
	await _switch("wild_red_rock_1")
	var spot: Vector2 = player.global_position + Vector2(176, 0)
	await _leap(spot)
	await _double_strike(spot)
	await _switch("village_warrior")
	await _dash_to("wall", Vector2i(68, 55), Vector2i(66, 55))
	await _switch("sky_city")
	await _dash_to("bridge", Vector2i(66, 56), Vector2i(65, 56))
	Engine.time_scale = 1.0
	game.free()
	Saves.delete_save()
	Saves.delete_account_save()
	print("CAPTURE_SKILL_MOTION done -> %s" % out)
	quit(0)

func _switch(scene_id: String) -> void:
	game.call("switch_scene", scene_id)
	await create_timer(1.6).timeout
	(game.get_node("HUD") as CanvasLayer).visible = false
	(player.get_node("Camera2D") as Camera2D).position_smoothing_enabled = false
	for bot in get_nodes_in_group("bots"):
		(bot as Node).queue_free()

func _job(job: String) -> void:
	for e in (world.get("enemy_container") as Node).get_children():
		e.free()
	player.call("set_character", job, "male")
	player.level = 100
	player.job_tier = 4
	player.unlocked_skill_ids = JobSystem.expected_unlocked_skills(job, 4)
	player.call("recalculate_stats")
	player.hp = player.max_hp
	player.skill_caster.reset_all()

func _monster(at: Vector2) -> Node2D:
	var m := (load("res://scripts/enemies/wild_enemy.gd") as GDScript).new() as Node2D
	m.call("setup_wild", "masked_swordsman", 25, "normal", at, world)
	(world.get("enemy_container") as Node).add_child(m)
	m.set("max_hp", 100000)
	m.set("hp", 100000)
	(m.get("_base_combat_stats") as Dictionary)["evasion"] = 0
	m.set_physics_process(false)
	return m

## Waits `sec` of game time from now (not wall time).
func _wait_game(sec: float) -> void:
	var t := 0.0
	while t < sec - 0.0001:
		await physics_frame
		t += player.get_physics_process_delta_time()

## Crop of `crop` world px around `anchor`, with vertical marker lines at the given world x.
func _shot(name: String, anchor: Vector2, crop: float, marks: Dictionary) -> void:
	await RenderingServer.frame_post_draw
	var img := root.get_texture().get_image()
	img.convert(Image.FORMAT_RGBA8)
	var xf := root.get_final_transform() * root.get_canvas_transform()
	var side := int(crop * xf.get_scale().x)
	var corner := Vector2i(xf * anchor) - Vector2i(side, side) / 2
	var cell := img.get_region(Rect2i(corner, Vector2i(side, side)))
	for x: float in marks.keys():
		var px := int((xf * Vector2(x, anchor.y)).x) - corner.x
		if px >= 0 and px < side:
			cell.fill_rect(Rect2i(px, int(side * 0.72), 2, int(side * 0.2)), marks[x])
	cell.resize(CELL.x, CELL.y, Image.INTERPOLATE_NEAREST)
	cell.save_png("%s/%s.png" % [out, name])
	var b: Node2D = player.get("_body_root")
	print("SHOT %s: feet %s lift %.1f scale %s lean %.1f deg anim %s" % [name, str(player.global_position.round()), -b.position.y, str(b.scale), rad_to_deg(b.rotation), String((player.get("_sprite") as AnimatedSprite2D).animation)])

func _leap(spot: Vector2) -> void:
	_job("warrior")
	player.call("teleport_to", spot)
	var m := _monster(spot + Vector2(150, 0))
	await create_timer(0.5).timeout
	var anchor := spot + Vector2(80, -10)
	var marks := {spot.x: RED}
	player.skill_aim_override = m.global_position
	Engine.time_scale = SLOW
	player.call("try_use_skill_slot", "e")
	var done := 0.0
	for moment: Array in [[0.02, "1_leap_takeoff"], [0.19, "2_leap_peak"], [0.39, "3_leap_landing"], [0.5, "4_leap_after"]]:
		await _wait_game(float(moment[0]) - done)
		done = float(moment[0])
		await _shot("leap_" + str(moment[1]), anchor, 230.0, marks)
	Engine.time_scale = 1.0
	await create_timer(0.5).timeout

func _double_strike(spot: Vector2) -> void:
	_job("ninja")
	player.call("teleport_to", spot)
	var m := _monster(spot + Vector2(60, 0))
	await create_timer(0.5).timeout
	var anchor := spot + Vector2(28, -12)
	var marks := {spot.x: RED}
	await _shot("double_1_before", anchor, 120.0, marks)
	player.skill_aim_override = m.global_position
	Engine.time_scale = SLOW
	player.call("try_use_skill_slot", "q")
	var done := 0.0
	for moment: Array in [[0.055, "2_after_step1"], [0.15, "3_between"], [0.215, "4_after_step2"]]:
		await _wait_game(float(moment[0]) - done)
		done = float(moment[0])
		await _shot("double_" + str(moment[1]), anchor, 120.0, marks)
	Engine.time_scale = 1.0
	await create_timer(0.5).timeout

## A 90 px engine dash east from `start_cell`; the cell east of `edge_cell` is a wall / open sky.
func _dash_to(name: String, edge_cell: Vector2i, start_cell: Vector2i) -> void:
	_job("warrior")
	var start: Vector2 = world.call("tile_to_world", start_cell)
	player.call("teleport_to", start)
	await create_timer(0.5).timeout
	var edge_x := float((edge_cell.x + 1) * 32)
	var anchor := Vector2((start.x + edge_x) * 0.5, start.y - 14.0)
	var marks := {start.x: RED, edge_x: YELLOW}
	await _shot("%s_1_before" % name, anchor, 150.0, marks)
	var sk := {"id": "SK-TEST", "name": "dash", "mechanics": {"motion": {"tracks": [
		{"on": "cast", "type": "dash", "dist_px": 90.0, "dur": 0.12, "ease": "out"},
		{"on": "cast", "type": "lean", "deg": 8.0, "dur": 0.16},
	]}}}
	player.skill_executor.motion.start(sk, Vector2.RIGHT)
	await create_timer(0.4).timeout
	print("%s dash plan %s" % [name, str(player.skill_executor.motion.last_plan)])
	await _shot("%s_2_after_90px_dash" % name, anchor, 150.0, marks)
