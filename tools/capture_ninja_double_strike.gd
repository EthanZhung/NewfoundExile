extends SceneTree
## Casts 雙重打擊 (SK-NIN-01) for both genders towards e/w/n/s and one diagonal, next to a real wild
## monster, and saves the screen around the ninja on the two stab frames (frame 3 at 0.06 s, frame 6
## at 0.22 s): <out>/<gender>_<dir>_stab1.png / _stab2.png, plus sheet.png with all of them.
##
## Needs a real renderer (not --headless):
##   godot --path . --script res://tools/capture_ninja_double_strike.gd -- --out=C:/tmp/double_strike

const JobSystem = preload("res://scripts/core/job_system.gd")
const Saves = preload("res://scripts/save_manager.gd")

const SLOW := 0.05
## Middle of frame 3 (60-110 ms) and of frame 6 (220-260 ms).
const SHOTS := {"stab1": 0.085, "stab2": 0.24}
const AIMS := {"e": 0.0, "s": 90.0, "w": 180.0, "n": 270.0, "se30": 30.0}
const CROP_PX := 150.0 # world pixels
const CELL := Vector2i(300, 300)

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	var out := ""
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--out="):
			out = arg.substr(6)
	if out == "":
		printerr("capture_ninja_double_strike: pass --out=<absolute folder>")
		quit(1)
		return
	DirAccess.make_dir_recursive_absolute(out)
	var stamp := Time.get_ticks_usec()
	Saves.save_path = "user://playtest_capture_double_strike_%d.json" % stamp
	Saves.account_path = "user://playtest_capture_double_strike_account_%d.json" % stamp
	var game: Node = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	root.add_child(game)
	current_scene = game
	var world: Node2D = game.get_node("World")
	var player: CharacterBody2D = game.get_node("Player")
	for i in range(5):
		await process_frame
	player.call("debug_max_out", "ninja")
	game.call("switch_scene", "wild_red_rock_1")
	await create_timer(1.6).timeout
	(game.get_node("HUD") as CanvasLayer).visible = false
	var spot: Vector2 = player.global_position + Vector2(176, 0)
	var cols := AIMS.size() * SHOTS.size()
	var sheet := Image.create(CELL.x * cols, CELL.y * 2, false, Image.FORMAT_RGBA8)
	var saved := 0
	for row in range(2):
		var gender: String = ["male", "female"][row]
		var col := 0
		for aim_name: String in AIMS:
			for e in (world.get("enemy_container") as Node).get_children():
				e.free()
			player.call("set_character", "ninja", gender)
			player.level = 100
			player.job_tier = 4
			player.unlocked_skill_ids = JobSystem.expected_unlocked_skills("ninja", 4)
			player.call("recalculate_stats")
			player.hp = player.max_hp
			player.call("teleport_to", spot)
			var aim := Vector2.RIGHT.rotated(deg_to_rad(float(AIMS[aim_name])))
			var m := (load("res://scripts/enemies/wild_enemy.gd") as GDScript).new() as Node2D
			m.call("setup_wild", "masked_swordsman", 25, "normal", spot + aim * 52.0, world)
			(world.get("enemy_container") as Node).add_child(m)
			m.set("max_hp", 100000)
			m.set("hp", 100000)
			m.set_physics_process(false)
			await create_timer(0.5).timeout
			player.skill_caster.reset_all()
			player.skill_aim_override = m.global_position
			Engine.time_scale = SLOW
			var t0 := Time.get_ticks_msec()
			if not bool(player.call("try_use_skill_slot", "q")):
				printerr("[FAIL] %s %s: cast refused" % [gender, aim_name])
				Engine.time_scale = 1.0
				quit(1)
				return
			for shot: String in SHOTS:
				while Time.get_ticks_msec() - t0 < int(float(SHOTS[shot]) * 1000.0 / SLOW):
					await process_frame
				await RenderingServer.frame_post_draw
				var img := root.get_texture().get_image()
				img.convert(Image.FORMAT_RGBA8)
				var xf := root.get_final_transform() * root.get_canvas_transform()
				var at: Vector2 = xf * (player.global_position + Vector2(0, -15))
				var side := int(CROP_PX * xf.get_scale().x)
				var cell := img.get_region(Rect2i(Vector2i(at) - Vector2i(side, side) / 2, Vector2i(side, side)))
				cell.resize(CELL.x, CELL.y, Image.INTERPOLATE_NEAREST)
				var sprite: AnimatedSprite2D = player.get("_sprite")
				print("%s %s %s: %s frame %d" % [gender, aim_name, shot, String(sprite.animation), sprite.frame])
				cell.save_png("%s/%s_%s_%s.png" % [out, gender, aim_name, shot])
				sheet.blit_rect(cell, Rect2i(Vector2i.ZERO, CELL), Vector2i(col * CELL.x, row * CELL.y))
				col += 1
				saved += 1
			Engine.time_scale = 1.0
			await create_timer(0.4).timeout
	sheet.save_png("%s/sheet.png" % out)
	print("saved %d shots + sheet.png in %s" % [saved, out])
	game.free()
	Saves.delete_save()
	Saves.delete_account_save()
	quit(0)
