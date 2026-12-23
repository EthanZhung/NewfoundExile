extends SceneTree
## Walks the player through both royal gardens with real key presses: out and back over all eight
## bridges, once around the fountain, and up to both service NPCs. Time runs 4x with the same physics step.

const Saves = preload("res://scripts/save_manager.gd")
const SPEEDUP := 4
var player: CharacterBody2D
var world: Node2D
var center: Vector2
var checks := 0
var failures := 0


func _initialize() -> void:
	var prefix := "user://verify_sky_walk_%d_" % Time.get_ticks_usec()
	Saves.save_path = prefix + "legacy.json"
	Saves.account_path = prefix + "account.json"
	create_timer(85.0, true, false, true).timeout.connect(func() -> void:
		printerr("[FAIL] Sky walk timed out")
		quit(1))
	_run.call_deferred()


func _check(ok: bool, detail: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		printerr("[FAIL] ", world.current_scene, ": ", detail)


func _run() -> void:
	var game := (load("res://scenes/main.tscn") as PackedScene).instantiate()
	root.add_child(game)
	current_scene = game
	world = game.get_node("World")
	player = game.get_node("Player")
	await process_frame
	Engine.physics_ticks_per_second *= SPEEDUP
	Engine.max_physics_steps_per_frame *= SPEEDUP
	Engine.time_scale = SPEEDUP
	for city in ["sky_city", "sky_city_2"]:
		game.switch_scene(city)
		await create_timer(1.5).timeout
		world.enemy_container.process_mode = Node.PROCESS_MODE_DISABLED
		center = world.tile_to_world(world.CORE_TILE)
		for corner in [Vector2(-1, -1), Vector2(1, -1), Vector2(-1, 1), Vector2(1, 1)]:
			player.teleport_to(center + corner * 120)
			_check(await _walk(corner * 470), "bridge %s out" % corner)
			_check(int(world.sky_regions.get(world.world_to_tile(player.global_position), -1)) >= 5, "arena reached %s" % corner)
			_check(await _walk(corner * 120), "bridge %s back" % corner)
		player.teleport_to(center + Vector2(0, 150))
		for step in range(1, 17):
			_check(await _walk(Vector2(0, 150).rotated(TAU * step / 16)), "around the fountain %d" % step)
		for spot: Array in [[Vector2(-222, 0), "shop_npc"], [Vector2(222, 0), "travel_npc"]]:
			player.teleport_to(center + Vector2(signf(spot[0].x) * 130, 0))
			_check(await _walk(spot[0]), "walk to " + spot[1])
			_check(world.find_interact_target(player.global_position).get("kind") == spot[1], "reach " + spot[1])
	game.free()
	Saves.delete_save()
	Saves.delete_account_save()
	print("VERIFY_SKY_WALK %d checks, %d failures" % [checks, failures])
	quit(1 if failures else 0)


func _walk(offset: Vector2) -> bool:
	var goal := center + offset
	var budget := int(player.global_position.distance_to(goal) / 50.0 * Engine.physics_ticks_per_second / SPEEDUP) + 60
	var arrived := false
	for i in budget:
		var gap := goal - player.global_position
		if gap.length() < 10.0:
			arrived = true
			break
		_press("move_left", gap.x < -5)
		_press("move_right", gap.x > 5)
		_press("move_up", gap.y < -5)
		_press("move_down", gap.y > 5)
		await physics_frame
	for action in ["move_left", "move_right", "move_up", "move_down"]:
		_press(action, false)
	return arrived


func _press(action: String, down: bool) -> void:
	if down:
		Input.action_press(action)
	else:
		Input.action_release(action)
