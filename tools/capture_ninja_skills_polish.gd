extends SceneTree
## Screenshots of the polished ninja skills (DEC-345) next to a real wild monster, male and female,
## one key moment each: Q stab (east, and 45 deg at the 72 px reach: blade and hit flash on the monster), W shadow
## blow 100 ms after the body's stab, E release, R kneeling landing frame.
## Saves <out>/<gender>_<shot>.png and sheet.png (genders in rows).
##
## Needs a real renderer (not --headless):
##   godot --path . --script res://tools/capture_ninja_skills_polish.gd -- --out=C:/tmp/ninja_polish

const JobSystem = preload("res://scripts/core/job_system.gd")
const Saves = preload("res://scripts/save_manager.gd")

const SLOW := 0.05
## name -> [slot, aim degrees, monster distance px, moment in sec, cast W first]
const SHOTS := {
	"q_e_stab1": ["q", 0.0, 52.0, 0.085, false],
	"q_diag45_72px_hit": ["q", 45.0, 72.0, 0.085, false],
	"w_s_shadow_blow": ["q", 90.0, 52.0, 0.175, true],
	"e_n_release": ["e", 270.0, 120.0, 0.1, false],
	"r_w_landing": ["r", 180.0, 150.0, 0.14, false],
}
const CROP_PX := 170.0 # world pixels
const CELL := Vector2i(320, 320)

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	var out := ""
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--out="):
			out = arg.substr(6)
	if out == "":
		printerr("capture_ninja_skills_polish: pass --out=<absolute folder>")
		quit(1)
		return
	DirAccess.make_dir_recursive_absolute(out)
	var stamp := Time.get_ticks_usec()
	Saves.save_path = "user://playtest_capture_ninja_polish_%d.json" % stamp
	Saves.account_path = "user://playtest_capture_ninja_polish_account_%d.json" % stamp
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
	var sheet := Image.create(CELL.x * SHOTS.size(), CELL.y * 2, false, Image.FORMAT_RGBA8)
	for row in range(2):
		var gender: String = ["male", "female"][row]
		var col := 0
		for shot: String in SHOTS:
			var spec: Array = SHOTS[shot]
			var want: String = {"q": "doublestrike_", "e": "shuriken_", "r": "blink_"}[spec[0]]
			var cell: Image = null
			# Stray input can end the body swing early: shoot again until the body is on its clip.
			for _attempt in range(3):
				for e in (world.get("enemy_container") as Node).get_children():
					e.free()
				player.call("set_character", "ninja", gender)
				player.level = 100
				player.job_tier = 4
				player.unlocked_skill_ids = JobSystem.expected_unlocked_skills("ninja", 4)
				player.call("recalculate_stats")
				player.hp = player.max_hp
				player.skill_executor.shadow_left = 0.0
				player.call("teleport_to", spot)
				var aim := Vector2.RIGHT.rotated(deg_to_rad(float(spec[1])))
				var m := (load("res://scripts/enemies/wild_enemy.gd") as GDScript).new() as Node2D
				m.call("setup_wild", "masked_swordsman", 25, "normal", spot + aim * float(spec[2]), world)
				(world.get("enemy_container") as Node).add_child(m)
				m.set("max_hp", 100000)
				m.set("hp", 100000)
				(m.get("_base_combat_stats") as Dictionary)["evasion"] = 0 # the shots show hits, not a rolled MISS
				m.set_physics_process(false)
				await create_timer(0.4).timeout
				if bool(spec[4]):
					player.skill_caster.reset_all()
					player.skill_aim_override = m.global_position
					player.call("try_use_skill_slot", "w")
					await create_timer(0.6).timeout
				player.skill_caster.reset_all()
				player.skill_aim_override = m.global_position
				Engine.time_scale = SLOW
				if not bool(player.call("try_use_skill_slot", str(spec[0]))):
					printerr("[FAIL] %s %s: cast refused" % [gender, shot])
					Engine.time_scale = 1.0
					quit(1)
					return
				# Game time, not wall time: a loading hitch must not push the shot past its moment.
				var game_t := 0.0
				while game_t < float(spec[3]) - 0.0001:
					await physics_frame
					game_t += player.get_physics_process_delta_time()
				await RenderingServer.frame_post_draw
				var img := root.get_texture().get_image()
				img.convert(Image.FORMAT_RGBA8)
				var xf := root.get_final_transform() * root.get_canvas_transform()
				var at: Vector2 = xf * (player.global_position + Vector2(0, -15))
				var side := int(CROP_PX * xf.get_scale().x)
				cell = img.get_region(Rect2i(Vector2i(at) - Vector2i(side, side) / 2, Vector2i(side, side)))
				cell.resize(CELL.x, CELL.y, Image.INTERPOLATE_NEAREST)
				var sprite: AnimatedSprite2D = player.get("_sprite")
				var shadow: AnimatedSprite2D = player.get("_shadow_clone")
				print("%s %s: body %s/%d shadow %s/%d" % [gender, shot, String(sprite.animation), sprite.frame, String(shadow.animation) if shadow.visible else "-", shadow.frame])
				Engine.time_scale = 1.0
				if String(sprite.animation).begins_with(want):
					break
				await create_timer(0.5).timeout
			cell.save_png("%s/%s_%s.png" % [out, gender, shot])
			sheet.blit_rect(cell, Rect2i(Vector2i.ZERO, CELL), Vector2i(col * CELL.x, row * CELL.y))
			col += 1
			await create_timer(0.5).timeout
	sheet.save_png("%s/sheet.png" % out)
	print("saved %d shots + sheet.png in %s" % [SHOTS.size() * 2, out])
	game.free()
	Saves.delete_save()
	Saves.delete_account_save()
	quit(0)
