extends SceneTree
## Records basic attacks against real monsters, one picture per drawn frame, so the moment of contact
## can be read frame by frame. tools/frame_sheet.py joins the pictures into a labelled sheet.
##
## Needs a real renderer (not --headless). --fixed-fps makes every picture exactly 1/30 s apart:
##   godot --path . --fixed-fps 30 --script res://tools/capture_hit_feedback.gd -- --out=C:/tmp/hit
## Options: --job=warrior --gender=male --scene=<id> --monster=<id> --boss --count=1 --crit
##          --slimes --pin (no knockback) --hp=<low: they die> --frames=32 --reduced --zoom=1.0 --perf
##          --cast=<q|w|e|r> (a skill instead of the basic attack) --hold=<sec until the key is pressed again> --fps=<same as --fixed-fps>
##          --face=<s|se|e|...> --ring (monsters all around) --wide (the whole screen) --bare (no monsters)
## --perf with --cast: real frame times for `hold` seconds, without pictures (leave out --fixed-fps).

const JobSystem = preload("res://scripts/core/job_system.gd")
const Saves = preload("res://scripts/save_manager.gd")
const CROP := Vector2(216, 190) # world pixels
const CELL := Vector2i(260, 229)

var opt := {"job": "warrior", "gender": "male", "scene": "wild_red_rock_1", "monster": "fierce_monkey",
	"count": "1", "frames": "32", "out": "", "zoom": "1.0", "fps": "30"}

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	for arg in OS.get_cmdline_user_args():
		var parts := arg.trim_prefix("--").split("=")
		opt[parts[0]] = parts[1] if parts.size() > 1 else "1"
	DirAccess.make_dir_recursive_absolute(opt["out"])
	var stamp := Time.get_ticks_usec()
	Saves.save_path = "user://capture_hit_%d.json" % stamp
	Saves.account_path = "user://capture_hit_account_%d.json" % stamp
	var game: Node = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	root.add_child(game)
	var world: Node2D = game.get_node("World")
	var player: CharacterBody2D = game.get_node("Player")
	await _frames(10)
	(game.get("_respawn_timer") as Timer).stop()
	game.call("switch_scene", opt["scene"])
	await _frames(45)
	(game.get_node("HUD") as CanvasLayer).visible = false
	for e in get_nodes_in_group("enemies") + get_nodes_in_group("bots"):
		e.free()
	player.call("set_character", opt["job"], opt["gender"])
	player.level = 60
	player.job_tier = (4 if opt.has("cast") else 3) if opt["job"] != "novice" else 0
	player.unlocked_skill_ids = JobSystem.expected_unlocked_skills(opt["job"], player.job_tier)
	player.call("recalculate_stats")
	player.computed_stats["hit"] = 1000000
	player.computed_stats["crit_rate"] = 0.0
	player.computed_stats["attack"] = 137
	player.call("teleport_to", _open_spot(world))
	await _frames(30)
	for e in get_nodes_in_group("enemies"):
		e.free()
	if opt.has("crit"):
		player.set("guaranteed_crit_timer", 999.0)
	(load("res://scripts/equipment/equipment_instance.gd") as GDScript).set("reduced_ancient_vfx", opt.has("reduced"))
	var monsters: Array[Node2D] = []
	var count := 0 if opt.has("bare") else int(opt["count"])
	for i in range(count):
		var m: Node2D
		var at := player.global_position + Vector2(50, 0).rotated(0.0 if count == 1 else lerpf(-1.1, 1.1, float(i) / (count - 1)))
		if opt.has("ring"):
			at = player.global_position + Vector2(90.0 if i % 2 else 60.0, 0).rotated(TAU * i / count)
		if opt.has("slimes"):
			m = (load("res://scripts/slime.gd") as GDScript).new()
			m.call("setup", ["green", "orange", "purple"][i % 3], at, world)
		elif opt.has("boss"):
			m = (load("res://scripts/enemies/wild_boss.gd") as GDScript).new()
			m.call("setup_boss", opt["monster"], 60, at, world)
		else:
			m = (load("res://scripts/enemies/wild_enemy.gd") as GDScript).new()
			m.call("setup_wild", opt["monster"], 25, "normal", at, world)
		(world.get("enemy_container") as Node).add_child(m)
		m.set("hp", int(opt.get("hp", "1000000")))
		m.set("max_hp", 1000000)
		if not opt.has("ring"): # a ring may walk back after a push
			m.set("move_speed", 0.0)
		m.set("_atk_cd", 999.0)
		monsters.append(m)
	await _frames(12)
	var centre := player.global_position + (Vector2(0, -30) if opt.has("cast") else Vector2(34, -58))
	if opt.has("face"):
		player.set("_facing", opt["face"])
		player.get("_sprite").play("idle_" + opt["face"])
	var hold := float(opt.get("hold", "0"))
	if opt.has("perf") and opt.has("cast"):
		await _cast_perf(player, hold)
		opt["frames"] = "0"
	elif opt.has("perf"):
		await _perf(player, monsters)
	if opt["frames"] == "0":
		pass
	elif opt.has("cast"):
		player.skill_aim_override = player.global_position + player.call("_facing_vector") * 60.0
		player.call("try_use_skill_slot", opt["cast"])
	else:
		player.call("command_attack_target", monsters[count / 2])
	var pressed_again := false
	for f in range(int(opt["frames"])):
		if opt.has("cast") and not pressed_again and f / float(opt["fps"]) >= hold:
			pressed_again = true
			_press_again(player, opt["cast"])
		if opt.has("pin"):
			for m: Variant in monsters:
				if is_instance_valid(m):
					(m as Node2D).set("_knock_vel", Vector2.ZERO)
		await process_frame
		await RenderingServer.frame_post_draw
		var img := root.get_texture().get_image()
		img.convert(Image.FORMAT_RGBA8)
		var view: Transform2D = root.get_final_transform() * root.get_canvas_transform()
		var side := Vector2i(CROP / float(opt["zoom"]) * view.get_scale())
		var cell := img if opt.has("wide") else img.get_region(Rect2i(Vector2i(view * centre) - side / 2, side))
		if opt.has("wide"):
			cell.resize(640, 640 * img.get_height() / img.get_width(), Image.INTERPOLATE_LANCZOS)
		else:
			cell.resize(CELL.x, CELL.y, Image.INTERPOLATE_LANCZOS)
		cell.save_png("%s/f_%03d.png" % [opt["out"], f])
	print("saved %s frames" % opt["frames"])
	game.free()
	Saves.delete_save()
	Saves.delete_account_save()
	quit(0)

## Nearest spot outside the arrival area with free ground all around.
func _open_spot(world: Node2D) -> Vector2:
	var from: Vector2i = world.call("world_to_tile", world.call("get_spawn_world_pos"))
	for ring in range(9, 60):
		for k in range(32):
			var cell := from + Vector2i(Vector2(ring, 0).rotated(TAU * k / 32.0))
			var free := true
			for x in range(-2, 5):
				for y in range(-2, 2):
					free = free and bool(world.call("is_cell_walkable_for_bot", cell + Vector2i(x, y)))
			if free:
				return world.call("tile_to_world", cell)
	printerr("no open spot found, using the arrival point")
	return world.call("get_spawn_world_pos")

func _frames(n: int) -> void:
	for i in range(n):
		await process_frame

func _cast_perf(player: Node, hold: float) -> void:
	for round: String in ["standing", "skill"]:
		if round == "skill":
			player.call("try_use_skill_slot", opt["cast"])
		var times: Array[float] = []
		var lines := 0
		var end := Time.get_ticks_usec() + int(hold * 1000000.0)
		while Time.get_ticks_usec() < end:
			var t0 := Time.get_ticks_usec()
			await process_frame
			times.append((Time.get_ticks_usec() - t0) / 1000.0)
			var n := 0
			for s in get_nodes_in_group("hit_numbers"):
				n += (s.get("_lines") as Array).size()
			lines = maxi(lines, n)
		times.sort()
		print("PERF %s: %d frames, median %.1f ms, 99%% under %.1f ms, slowest %.1f ms, over 25 ms: %d, most numbers %d" % [round, times.size(),
			times[times.size() / 2], times[int(times.size() * 0.99)], times[-1], times.filter(func(t: float) -> bool: return t > 25.0).size(), lines])
	_press_again(player, opt["cast"])

## Cost of one step in which every monster is hit, and wall time per frame before and after it.
func _perf(player: Node, monsters: Array[Node2D]) -> void:
	print("PERF %d monsters, no hits: %s" % [monsters.size(), await _frame_times()])
	for crit: bool in [false, true, false]:
		var t0 := Time.get_ticks_usec()
		for m: Node2D in monsters:
			m.call("take_damage", 100, Vector2.ZERO, crit, player)
		print("PERF all hit at once: %.2f ms" % ((Time.get_ticks_usec() - t0) / 1000.0))
		print("PERF frames with numbers and sparks: %s" % await _frame_times())
	await _frames(40)

func _frame_times() -> String:
	var sum := 0.0
	var worst := 0.0
	for i in range(12):
		var t0 := Time.get_ticks_usec()
		await process_frame
		var ms := (Time.get_ticks_usec() - t0) / 1000.0
		sum += ms
		worst = maxf(worst, ms)
	return "average %.1f ms, slowest %.1f ms" % [sum / 12.0, worst]

## A second press of `slot` stops its toggled skill (lancer R, warrior W) if it is still running.
func _press_again(player: Node, slot: String) -> void:
	if str((player.get("skill_executor") as Object).call("get_channel_slot")) == slot.to_upper():
		player.call("try_use_skill_slot", slot)
