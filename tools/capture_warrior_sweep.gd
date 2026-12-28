extends SceneTree
## Casts 橫掃 (SK-WAR-02) for both genders in all 8 directions in a real scene. Saves one sheet per
## moment (8 directions x male / female): hit.png, and f_00.png, f_01.png ... every 20 ms of game
## time, which tools/make_gif.py turns into a real-speed GIF.
##
## Needs a real renderer (not --headless):
##   godot --path . --script res://tools/capture_warrior_sweep.gd -- --out=C:/tmp/sweep
##   python tools/make_gif.py C:/tmp/sweep C:/tmp/sweep.gif --ms 20

const JobSystem = preload("res://scripts/core/job_system.gd")
const Saves = preload("res://scripts/save_manager.gd")

const SLOW := 0.08
const STEP_SEC := 0.02
const STEPS := 25
const HIT_STEP := 9 # 0.18 s: the first step after the hit at 0.17 s
const CROP_PX := 300.0 # world pixels
const CELL := Vector2i(180, 180)

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	var out := ""
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--out="):
			out = arg.substr(6)
	if out == "":
		printerr("capture_warrior_sweep: pass --out=<absolute folder>")
		quit(1)
		return
	DirAccess.make_dir_recursive_absolute(out)
	var stamp := Time.get_ticks_usec()
	Saves.save_path = "user://capture_sweep_%d.json" % stamp
	Saves.account_path = "user://capture_sweep_account_%d.json" % stamp
	var game: Node = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	root.add_child(game)
	var world: Node2D = game.get_node("World")
	var player: CharacterBody2D = game.get_node("Player")
	JobSystem._get_skills_config()["skills"]["SK-WAR-02"]["disabled"] = false # off in game (DEC-407); its mechanics stay covered
	await create_timer(0.3).timeout
	game.call("switch_scene", "village_warrior")
	await create_timer(1.5).timeout
	(game.get_node("HUD") as CanvasLayer).visible = false
	var sheets: Array[Image] = []
	for i in range(STEPS):
		sheets.append(Image.create(CELL.x * 8, CELL.y * 2, false, Image.FORMAT_RGBA8))
	for row in range(2):
		for col in range(8):
			for c in (world.get("projectile_container") as Node).get_children():
				c.free()
			player.call("set_character", "warrior", ["male", "female"][row])
			player.level = 100
			player.job_tier = 4
			player.unlocked_skill_ids = JobSystem.expected_unlocked_skills("warrior", 4)
			player.call("recalculate_stats")
			player.call("teleport_to", world.call("get_spawn_world_pos") + Vector2(0, -60))
			await create_timer(0.4).timeout
			player.skill_aim_override = player.global_position + Vector2.RIGHT.rotated(TAU * col / 8.0) * 80.0
			Engine.time_scale = SLOW
			var t0 := Time.get_ticks_msec()
			if not bool(player.call("try_use_skill_slot", "q")):
				printerr("[FAIL] cast refused")
				quit(1)
				return
			for i in range(STEPS):
				while Time.get_ticks_msec() - t0 < int(STEP_SEC * i * 1000.0 / SLOW):
					await process_frame
				await RenderingServer.frame_post_draw
				var img := root.get_texture().get_image()
				img.convert(Image.FORMAT_RGBA8)
				var at: Vector2 = root.get_final_transform() * root.get_canvas_transform() * (player.global_position + Vector2(0, -15))
				var side := int(CROP_PX * (root.get_final_transform() * root.get_canvas_transform()).get_scale().x)
				var cell := img.get_region(Rect2i(Vector2i(at) - Vector2i(side, side) / 2, Vector2i(side, side)))
				cell.resize(CELL.x, CELL.y, Image.INTERPOLATE_LANCZOS)
				sheets[i].blit_rect(cell, Rect2i(Vector2i.ZERO, CELL), Vector2i(col * CELL.x, row * CELL.y))
			Engine.time_scale = 1.0
	for i in range(STEPS):
		sheets[i].save_png("%s/f_%02d.png" % [out, i])
	sheets[HIT_STEP].save_png("%s/hit.png" % out)
	print("saved %d sheets" % STEPS)
	game.free()
	Saves.delete_save()
	Saves.delete_account_save()
	quit(0)
