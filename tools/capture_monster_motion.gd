extends SceneTree

const IDS := ["smiling_monkey", "fierce_monkey", "wild_spellbook", "angry_sprite",
	"masked_assassin", "apprentice_skeleton", "rogue_robot"]
var actors: Array[CharacterBody2D] = []
var output := ProjectSettings.globalize_path("res://../evidence/monster_motion_%d" % int(Time.get_unix_time_from_system()))
var failed := false
var samples: Array[Image] = []

func _initialize() -> void:
	create_timer(90.0).timeout.connect(func() -> void: quit(1))
	_run.call_deferred()

func _snap(label: String) -> void:
	await RenderingServer.frame_post_draw
	var image := root.get_texture().get_image()
	if image.save_png(output.path_join(label + ".png")) != OK:
		failed = true

func _run() -> void:
	DirAccess.make_dir_recursive_absolute(output)
	var game := (load("res://scenes/main.tscn") as PackedScene).instantiate()
	root.add_child(game)
	current_scene = game
	await process_frame
	var player: CharacterBody2D = game.get_node("Player")
	var world: Node2D = game.get_node("World")
	player.call("debug_max_out", "warrior")
	player.call("set_character", "warrior", "male")
	game.call("switch_scene", "wild_red_rock_1")
	await create_timer(1.5).timeout
	game.get_node("HUD").hide()
	for enemy in world.enemy_container.get_children():
		enemy.free()
	var spawn := load("res://scripts/enemies/wild_spawner.gd") as GDScript
	var cam := player.get_node("Camera2D") as Camera2D
	var center := cam.get_screen_center_position()
	for i in IDS.size():
		var pos := center + Vector2((i % 4 - 1.5) * 130, -116 if i < 4 else 96)
		var actor: CharacterBody2D = spawn.spawn_monster(world, IDS[i], 40, "normal", pos)
		actor.set_physics_process(false)
		actors.append(actor)
	await create_timer(0.3).timeout
	print("VERIFY_RENDER ", RenderingServer.get_video_adapter_name(), " ", root.size, " ", output)
	for action: String in ["idle", "move"]:
		await _loop(action)
	for actor in actors:
		actor.velocity = Vector2.ZERO
		actor._attack_time = actor._windup
		actor._animate(0.0)
	await _snap("attack")
	for actor in actors:
		actor._attack_time = -1.0
		actor._hit_pose = actor._hit_pose_sec() * 0.55
		actor._animate(0.0)
	await _snap("hit")
	for i in samples.size():
		if samples[i].save_png(output.path_join("walk_%02d.png" % i)) != OK:
			failed = true
	game.free()
	quit(1 if failed else 0)

func _loop(action: String) -> void:
	for actor in actors:
		actor._anim_time = 0.0
		actor._walk_time = 0.0
		actor.velocity = Vector2(actor.move_speed, 0) if action == "move" else Vector2.ZERO
	var seen := {}
	var gaps: Array[float] = []
	var start := Time.get_ticks_usec()
	var last := start
	while true:
		var now := Time.get_ticks_usec()
		var elapsed := (now - start) / 1000000.0
		if elapsed >= 3.2:
			break
		var dt := (now - last) / 1000000.0
		if last != start:
			gaps.append(dt * 1000.0)
		last = now
		for actor in actors:
			actor._animate(dt)
			var frame: Vector2i = actor._sprite.frame_coords
			if frame.y != int(actor._clip["anims"][action]["row"]):
				failed = true
			seen[actor.monster_id + str(frame.x)] = true
		await RenderingServer.frame_post_draw
		if action == "move" and samples.size() < 30 and samples.size() <= int(elapsed * 10.0):
			samples.append(root.get_texture().get_image())
	if gaps.is_empty():
		failed = true
		return
	gaps.sort()
	print("VERIFY_MOTION ", action, " frames=", seen.size(), "/210 draws=", gaps.size() + 1,
		" p95_ms=", gaps[int(gaps.size() * 0.95)], " max_ms=", gaps.back())
	if seen.size() != 210 or gaps.back() >= 100.0:
		failed = true
	await _snap(action)
