extends SceneTree
## tools/run_all_checks.ps1 -Only capture_ninja_skills_polish
## Physics advances on the battle clock. Each sample reads the actual main viewport after draw.
const JobSystem = preload("res://scripts/core/job_system.gd")
const Saves = preload("res://scripts/save_manager.gd")
const EvidencePaths = preload("res://tools/evidence_paths.gd")
## Loaded at run time: wild_enemy.gd needs the PixelArt autoload, absent while this script compiles.
var Monster: GDScript
const DIRECTIONS := ["e", "se", "s", "sw", "w", "nw", "n", "ne"]
const SCENES := {
	"01_basic": ["basic", false, [0, 220, 460, 700, 850, 1030]],
	"02_basic_w": ["basic", true, [220, 320, 460, 560, 700, 800, 910]],
	"03_q": ["q", false, [0, 90, 160, 330, 410, 550]],
	"04_q_w": ["q", true, [40, 90, 210, 330, 450, 560]],
	"05_w": ["w", false, [30, 170, 440, 740, 910, 1130, 1420, 1720]],
	"06_w_q_expiry": ["q", true, [90, 210, 250, 330, 450, 540, 720]],
	"07_e": ["e", false, [30, 130, 240, 300, 410, 420, 460, 620]],
	"08_w_e": ["e", true, [20, 70, 200, 310, 420, 460, 630]],
	"09_r": ["r", false, [50, 220, 470, 930, 1080, 1160, 1260, 1600]],
	"10_r_transfer": ["r", false, [220, 380, 470, 500, 530, 930, 1160, 1260]],
	"11_w_r": ["r", true, [220, 310, 380, 470, 930, 1080, 1160, 1260]],
}
const CELL := Vector2i(320, 210)
var out := ""
var player: CharacterBody2D
var world: Node2D
var camera: Camera2D
var origin: Vector2
var failed := false
var records: Array[Dictionary] = []
var shots := 0

func _initialize() -> void:
	create_timer(180.0).timeout.connect(func() -> void: quit(1))
	_run.call_deferred()

func _run() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--out="):
			out = arg.substr(6)
	if out == "":
		out = EvidencePaths.new_run_dir("ninja_v78")
	DirAccess.make_dir_recursive_absolute(out)
	Monster = load("res://scripts/enemies/wild_enemy.gd")
	var stamp := Time.get_ticks_usec()
	Saves.save_path = "user://playtest_capture_ninja_polish_%d.json" % stamp
	Saves.account_path = "user://playtest_capture_ninja_polish_account_%d.json" % stamp
	var game := (load("res://scenes/main.tscn") as PackedScene).instantiate()
	root.add_child(game)
	current_scene = game
	world = game.get_node("World")
	player = game.get_node("Player")
	await process_frame
	player.call("debug_max_out", "ninja")
	game.call("switch_scene", "wild_red_rock_1")
	await create_timer(1.6).timeout
	game.get_node("HUD").hide()
	game.get_node("Player").set_physics_process(false)
	(game.get("_respawn_timer") as Timer).stop()
	for bot in get_nodes_in_group("bots"):
		bot.set_physics_process(false)
	camera = player.get_node("Camera2D")
	camera.position_smoothing_enabled = false
	camera.zoom = Vector2(2, 2)
	_clear_enemies()
	await physics_frame
	origin = _choose_origin()
	for name: String in SCENES:
		var spec: Array = SCENES[name]
		var sheet := _sheet(spec[2].size())
		for row in 2:
			await _sequence(name, spec, row, 0, sheet)
		_save(sheet, name)
	for skill: String in ["basic", "q", "e", "r"]:
		var moment: int = {"basic": 700, "q": 330, "e": 420, "r": 1160}[skill]
		var sheet := _sheet(8)
		for row in 2:
			for i in 8:
				await _sequence("directions_" + skill, [skill, true, [moment]], row, i, sheet)
		_save(sheet, "directions_" + skill)
	var log_file := FileAccess.open(out.path_join("combat.json"), FileAccess.WRITE)
	if log_file:
		log_file.store_string(JSON.stringify({"renderer": RenderingServer.get_video_adapter_name(),
			"directions": DIRECTIONS, "samples": records}, "\t"))
		log_file.close()
	else:
		failed = true
	print("VERIFY_NINJA_RENDER ", RenderingServer.get_video_adapter_name(), " ", shots, " samples in ", out)
	game.free()
	Saves.delete_save()
	Saves.delete_account_save()
	quit(1 if failed else 0)

func _choose_origin() -> Vector2:
	var spawn := player.global_position
	for y in range(-4, 5):
		for x in range(0, 10):
			var center := spawn + Vector2(x, y) * 48.0
			if not player.skill_executor.is_walkable_point(center):
				continue
			player.call("teleport_to", center)
			var clear := true
			for i in 8:
				if player.skill_executor.plan_dash(Vector2.RIGHT.rotated(i * PI / 4.0), 220.0)["dist"] < 219.9:
					clear = false
					break
			if clear:
				return center
	return spawn + Vector2(176, 0)

func _clear_enemies() -> void:
	# Damage labels and sparks are detached from their targets and can outlive a previous shot.
	for node: Node in world.props_container.get_children():
		if node.is_in_group("hit_numbers") or node.get_script() == preload("res://scripts/combat/hit_spark.gd") or node.get_script() == preload("res://scripts/floating_text.gd"):
			node.free()
	for e in world.enemy_container.get_children():
		e.free()

func _spawn(at: Vector2) -> Node2D:
	var enemy: Variant = Monster.new()
	enemy.setup_wild("masked_swordsman", 25, "normal", at, world)
	world.enemy_container.add_child(enemy)
	enemy.max_hp = 1000000
	enemy.hp = enemy.max_hp
	enemy._base_combat_stats["evasion"] = 0
	enemy.set_physics_process(false)
	return enemy

func _cast(slot: String, aim: Vector2) -> void:
	player.skill_caster.reset_all()
	player.skill_aim_override = aim
	if not player.call("try_use_skill_slot", slot):
		printerr("[FAIL] cast refused ", slot, " ", aim, " at ", player.global_position)
		failed = true

func _advance(ms: int) -> void:
	while ms > 0:
		var step := mini(10, ms)
		player.skill_executor.physics_tick(step * 0.001, false)
		ms -= step

func _sequence(label: String, spec: Array, row: int, i: int, sheet: Image) -> void:
	var gender: String = ["male", "female"][row]
	var slot: String = spec[0]
	var aim := Vector2.RIGHT.rotated(i * PI / 4.0)
	var ex: RefCounted = player.skill_executor
	ex.reset()
	_clear_enemies()
	player.call("set_character", "ninja", gender)
	player.level = 100
	player.job_tier = 4
	player.unlocked_skill_ids = JobSystem.expected_unlocked_skills("ninja", 4)
	player.call("recalculate_stats")
	player.hp = player.max_hp
	player.call("teleport_to", origin)
	player.velocity = Vector2.ZERO
	player.call("set_skill_facing", DIRECTIONS[i])
	player.call("_play_anim", "idle_" + DIRECTIONS[i])
	ex.ninja_log.clear()
	var distance := 110.0 if slot == "r" else 46.0
	var target_pos := origin + aim * distance
	var victim: Node2D
	if slot != "w":
		victim = _spawn(target_pos)
	if slot == "e":
		_spawn(origin + aim * 108)
		_spawn(origin + aim * 175)
	if label == "10_r_transfer":
		_spawn(target_pos + aim * 100)
	if spec[1]:
		_cast("w", target_pos)
		_advance(650)
	if label == "06_w_q_expiry":
		ex.shadow_left = 0.25
	if slot == "basic":
		ex.begin_ninja_basic(aim, 64.0, 0.15, 1.0)
	else:
		_cast(slot, target_pos)
	if slot == "w":
		ex.shadow_left = 1.25
	var timeline: Array = spec[2]
	var moments := []
	var last := 0
	for k in timeline.size():
		var ms: int = timeline[k]
		if label == "10_r_transfer" and ms == 470:
			victim.hp = 1
		if slot == "w":
			if ms == 440 or ms == 910:
				var facing := "e" if ms == 440 else "w"
				player.call("set_skill_facing", facing)
				player.call("_play_anim", "walk_" + facing)
				player.velocity = Vector2(75 if ms == 440 else -75, 0)
			if ms == 1420:
				player.velocity = Vector2.ZERO
				player.call("_play_anim", "idle_w")
			player.global_position += player.velocity * (ms - last) * 0.001
		_advance(ms - last)
		last = ms
		var at := player.global_position + Vector2(0, -27)
		var width := 175.0
		if slot == "e" or label == "10_r_transfer":
			at = origin + aim * 110 + Vector2(0, -20)
			width = 310.0 if absf(aim.y) < 0.2 else 440.0
		var image := await _grab(at, width)
		var col := i if label.begins_with("directions") else k
		sheet.blit_rect(image, Rect2i(Vector2i.ZERO, CELL), Vector2i(col * CELL.x, row * CELL.y))
		moments.append({"ms": ms, "player": str(player.global_position), "invincible": player.has_skill_invincibility(),
			"locked": ex.strike_locks_actions(), "w": ex.shadow_left})
	records.append({"scene": label, "gender": gender, "direction": DIRECTIONS[i], "frames": moments,
		"events": ex.ninja_log.duplicate(true)})
	if slot != "w" and ex.ninja_log.is_empty():
		failed = true
		printerr("[FAIL] No combat events ", label, " ", gender, " ", DIRECTIONS[i])

func _grab(at: Vector2, width: float) -> Image:
	player.reset_physics_interpolation()
	camera.force_update_scroll()
	await RenderingServer.frame_post_draw
	var img := root.get_texture().get_image()
	img.convert(Image.FORMAT_RGBA8)
	var xf := root.get_final_transform() * root.get_canvas_transform()
	var size := Vector2i(Vector2(CELL) * (width * xf.get_scale().x / CELL.x))
	var cell := img.get_region(Rect2i(Vector2i(xf * at) - size / 2, size))
	cell.resize(CELL.x, CELL.y, Image.INTERPOLATE_NEAREST)
	shots += 1
	return cell

func _sheet(columns: int) -> Image:
	return Image.create(CELL.x * columns, CELL.y * 2, false, Image.FORMAT_RGBA8)

func _save(sheet: Image, label: String) -> void:
	if sheet.save_png(out.path_join(label + ".png")) != OK:
		printerr("[FAIL] Cannot save ", label)
		failed = true
