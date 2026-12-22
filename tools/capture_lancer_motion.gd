extends SceneTree
## Screenshots of the lancer motion timeline (DEC-361) next to real wild monsters, male and female:
## Q lunge (stretch pose) and thrust, W first and second crouch and the release lunge, E raising the
## spear and floating, R the other stab of the second round.
## Saves <out>/<gender>_<shot>.png and sheet.png (genders in rows).
##
## Needs a real renderer (not --headless):
##   godot --path . --script res://tools/capture_lancer_motion.gd -- --out=C:/tmp/lancer_motion

const JobSystem = preload("res://scripts/core/job_system.gd")
const Saves = preload("res://scripts/save_manager.gd")

const SLOW := 0.05
## name -> [slot, aim degrees, monster distances px, moment in sec, body clip]
const SHOTS := {
	"q_e_lunge": ["q", 0.0, [110.0], 0.1, "piercestretch_e"],
	"q_e_thrust": ["q", 0.0, [110.0], 0.125, "pierce_e"],
	"w_w_crouch1": ["w", 180.0, [100.0], 0.4, "overlordcharge_w"],
	"w_w_crouch2": ["w", 180.0, [100.0], 0.8, "overlordcharge_w"],
	"w_w_release": ["w", 180.0, [100.0], 1.04, "overlord_w"],
	"e_s_summon": ["e", 90.0, [90.0], 0.07, "tornadosummon_s"],
	"e_s_float": ["e", 90.0, [90.0], 0.19, "tornadofloat_s"],
	"r_n_alt_stab": ["r", 270.0, [80.0], 0.245, "rushalt_n"],
}
const CROP_PX := 220.0 # world pixels
const CELL := Vector2i(320, 320)

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	var out := ""
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--out="):
			out = arg.substr(6)
	if out == "":
		printerr("capture_lancer_motion: pass --out=<absolute folder>")
		quit(1)
		return
	DirAccess.make_dir_recursive_absolute(out)
	var stamp := Time.get_ticks_usec()
	Saves.save_path = "user://playtest_capture_lancer_motion_%d.json" % stamp
	Saves.account_path = "user://playtest_capture_lancer_motion_account_%d.json" % stamp
	var game: Node = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	root.add_child(game)
	current_scene = game
	var world: Node2D = game.get_node("World")
	var player: CharacterBody2D = game.get_node("Player")
	for i in range(5):
		await process_frame
	player.call("debug_max_out", "lancer")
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
			var cell: Image = null
			# Stray input can end the body swing early: shoot again until the body is on its clip.
			for _attempt in range(3):
				for e in (world.get("enemy_container") as Node).get_children():
					e.free()
				for c in (world.get("projectile_container") as Node).get_children():
					c.free()
				player.call("set_character", "lancer", gender)
				player.level = 100
				player.job_tier = 4
				player.unlocked_skill_ids = JobSystem.expected_unlocked_skills("lancer", 4)
				player.call("recalculate_stats")
				player.hp = player.max_hp
				player.call("teleport_to", spot)
				var aim := Vector2.RIGHT.rotated(deg_to_rad(float(spec[1])))
				var first: Node2D = null
				for dist: float in spec[2]:
					var m := (load("res://scripts/enemies/wild_enemy.gd") as GDScript).new() as Node2D
					m.call("setup_wild", "masked_swordsman", 25, "normal", spot + aim * dist, world)
					(world.get("enemy_container") as Node).add_child(m)
					m.set("max_hp", 100000)
					m.set("hp", 100000)
					(m.get("_base_combat_stats") as Dictionary)["evasion"] = 0 # the shots show hits, not a rolled MISS
					m.set_physics_process(false)
					if first == null:
						first = m
				await create_timer(0.4).timeout
				player.skill_caster.reset_all()
				player.skill_aim_override = first.global_position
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
				var at: Vector2 = xf * (player.global_position + aim * float((spec[2] as Array).back()) * 0.45 + Vector2(0, -15))
				var side := int(CROP_PX * xf.get_scale().x)
				cell = img.get_region(Rect2i(Vector2i(at) - Vector2i(side, side) / 2, Vector2i(side, side)))
				cell.resize(CELL.x, CELL.y, Image.INTERPOLATE_NEAREST)
				var sprite: AnimatedSprite2D = player.get("_sprite")
				print("%s %s: body %s/%d" % [gender, shot, String(sprite.animation), sprite.frame])
				Engine.time_scale = 1.0
				if spec[0] == "r":
					player.call("try_use_skill_slot", "r") # the second press stops the toggled thrusts
				if spec[4] == "" or String(sprite.animation) == spec[4]:
					break
				await create_timer(0.5).timeout
			cell.save_png("%s/%s_%s.png" % [out, gender, shot])
			sheet.blit_rect(cell, Rect2i(Vector2i.ZERO, CELL), Vector2i(col * CELL.x, row * CELL.y))
			col += 1
			await create_timer(0.8).timeout
	sheet.save_png("%s/sheet.png" % out)
	print("saved %d shots + sheet.png in %s" % [SHOTS.size() * 2, out])
	game.free()
	Saves.delete_save()
	Saves.delete_account_save()
	quit(0)
