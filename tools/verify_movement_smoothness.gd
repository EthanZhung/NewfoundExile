extends SceneTree

## SMOOTH-01: player movement & animation smoothness checks
## (physics interpolation, accel/decel, arrival easing, facing hysteresis, walk phase continuity).

var game: Node2D
var player: CharacterBody2D
var _checks := 0
var _failures := 0

func _initialize() -> void:
	_run.call_deferred()
	create_timer(60.0).timeout.connect(func():
		printerr("[FAIL] Movement smoothness verification timed out")
		quit(1)
	)

func _check(cond: bool, label: String) -> void:
	_checks += 1
	if cond:
		print("  ok  %s" % label)
	else:
		_failures += 1
		printerr("[FAIL] %s" % label)

func _run() -> void:
	await process_frame
	var saves: GDScript = load("res://scripts/save_manager.gd")
	saves.save_path = "user://verify_movement_smoothness_%d.json" % Time.get_ticks_usec()
	saves.delete_save()

	# 1. Project settings
	_check(bool(ProjectSettings.get_setting("physics/common/physics_interpolation", false)), "physics interpolation enabled")
	_check(is_zero_approx(float(ProjectSettings.get_setting("physics/common/physics_jitter_fix", 0.5))), "physics jitter fix disabled (recommended with interpolation)")

	# 2. Config
	var cfg: Node = root.get_node("GameConfig")
	var mv: Variant = cfg.get_value("world", "player_movement", null)
	_check(mv is Dictionary and float((mv as Dictionary).get("acceleration_px_s2", 0.0)) > 0.0, "world_config.player_movement present with acceleration")
	_check(not cfg.is_using_fallback("world"), "world config still validates (no fallback)")

	game = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	root.add_child(game)
	player = game.get_node("Player")
	for i in range(3):
		await physics_frame
	player.ui_modal_open = false
	player.transition_locked = false
	player.collision_mask = 0 # isolate movement math from map layout
	player.collision_layer = 0
	player.set("_await_world_release", false)

	# 3. Facing hysteresis
	_check(player._vec_to_dir8_sticky(Vector2.RIGHT.rotated(deg_to_rad(30.0)), "e") == "e", "30 deg keeps 'e' (inside hysteresis band)")
	_check(player._vec_to_dir8_sticky(Vector2.RIGHT.rotated(deg_to_rad(40.0)), "e") == "se", "40 deg switches to 'se'")
	_check(player._vec_to_dir8_sticky(Vector2.RIGHT.rotated(deg_to_rad(-30.0)), "e") == "e", "-30 deg keeps 'e'")
	_check(player._vec_to_dir8_sticky(Vector2.LEFT, "e") == "w", "opposite direction switches immediately")
	_check(player._vec_to_dir8_sticky(Vector2.ZERO, "nw") == "nw", "zero vector keeps current facing")

	# 4. Walk phase continuity across direction changes
	var spr: AnimatedSprite2D = player.get("_sprite")
	if spr != null and spr.sprite_frames != null and spr.sprite_frames.get_frame_count("walk_s") > 3:
		spr.play("walk_s")
		spr.set_frame_and_progress(3, 0.5)
		player._play_anim("walk_se", 1.0)
		_check(spr.animation == &"walk_se" and spr.frame == 3, "walk_s -> walk_se keeps stride frame (got %d)" % spr.frame)
		player._play_anim("idle_se", 1.0)
		player._play_anim("walk_s", 1.0)
		_check(spr.frame == 0, "idle -> walk still starts from frame 0")
	else:
		_check(false, "player walk_s animation has >3 frames")

	# 5. Acceleration ramp and arrival without overshoot
	var start: Vector2 = player.global_position
	var goal := start + Vector2(160.0, 0.0)
	player.teleport_to(start)
	player.command_move_to(goal)
	await physics_frame
	var v1: float = (player.get("_move_vel") as Vector2).length()
	_check(v1 > 0.0 and v1 < 180.0 * 0.5, "first tick is accelerating, not instant (v=%.1f)" % v1)
	var max_x := start.x
	var reached := false
	for i in range(180):
		await physics_frame
		max_x = maxf(max_x, player.global_position.x)
		if not bool(player.get("_has_move_target")):
			reached = true
			break
	_check(reached, "click-move reaches destination")
	_check(player.global_position.distance_to(goal) <= 6.0, "stops within arrival tolerance (d=%.2f)" % player.global_position.distance_to(goal))
	_check(max_x <= goal.x + 1.0, "no overshoot past destination (max_x-goal=%.2f)" % (max_x - goal.x))
	for i in range(30):
		await physics_frame
	_check((player.get("_move_vel") as Vector2).length() < 1.0, "velocity settles to zero after arrival")
	var drift := player.global_position.distance_to(goal)
	_check(drift <= 6.0, "no drift after arrival (d=%.2f)" % drift)

	# 6. Teleport clears momentum
	player.set("_move_vel", Vector2(150, 0))
	player.teleport_to(start)
	_check((player.get("_move_vel") as Vector2) == Vector2.ZERO and player.global_position == start, "teleport_to resets momentum and position")

	# 7. Modal UI stops momentum immediately
	player.set("_move_vel", Vector2(150, 0))
	player.ui_modal_open = true
	_check((player.get("_move_vel") as Vector2) == Vector2.ZERO, "opening modal UI clears momentum")
	player.ui_modal_open = false

	game.free()
	saves.delete_save()
	print("VERIFY_MOVEMENT_SMOOTHNESS %d checks, %d failures" % [_checks, _failures])
	quit(0 if _failures == 0 else 1)
