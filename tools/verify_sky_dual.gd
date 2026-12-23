extends SceneTree

const EvidencePaths = preload("res://tools/evidence_paths.gd")
const Saves = preload("res://scripts/save_manager.gd")
const DIRECTIONS := [Vector2i(-1, -1), Vector2i(1, -1), Vector2i(-1, 1), Vector2i(1, 1)]
var game: Node2D
var world: Node2D
var player: CharacterBody2D
var output := ""
var failures := 0
var checks := 0

func _initialize() -> void:
	var prefix := "user://verify_sky_dual_%d_" % Time.get_ticks_usec()
	Saves.save_path = prefix + "legacy.json"
	Saves.account_path = prefix + "account.json"
	create_timer(90.0).timeout.connect(func() -> void:
		printerr("[FAIL] Sky verification timed out")
		quit(1))
	_run.call_deferred()

func _check(ok: bool, detail: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		if failures <= 20:
			printerr("[FAIL] ", world.current_scene, ": ", detail)

func _run() -> void:
	if OS.get_environment("SKY_DUAL_CAPTURE") == "1":
		output = EvidencePaths.new_run_dir("sky_dual_03")
		print("VERIFY_SKY_EVIDENCE ", output)
	game = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	if not game.get_node("World").has_method("load_scene"):
		quit(1)
		return
	root.add_child(game)
	current_scene = game
	world = game.get_node("World")
	player = game.get_node("Player")
	await process_frame
	for city in ["sky_city", "sky_city_2"]:
		game.switch_scene(city)
		await physics_frame
		await physics_frame
		_check(world.current_scene == city, "scene switch to " + city)
		_check_map(city == "sky_city_2")
		if not output.is_empty():
			await _capture(city)
	game.switch_scene("sky_city")
	_check(world.current_scene == "sky_city", "return to first city")
	game.switch_scene("dungeon")
	_check(world.sky_regions.is_empty(), "sky regions cleared on exit")
	game.free()
	Saves.delete_save()
	Saves.delete_account_save()
	print("VERIFY_SKY_DUAL %d checks, %d failures" % [checks, failures])
	quit(1 if failures else 0)

func _check_map(second: bool) -> void:
	var zones: Dictionary = world.sky_regions
	var core: Vector2i = world.CORE_TILE
	var counts := [0, 0, 0, 0, 0, 0, 0, 0, 0]
	var free := {}
	for cell: Vector2i in zones:
		var zone: int = zones[cell]
		_check(world.is_safe_cell(cell) == (zone <= 4), "safe boundary %s" % cell)
		if world.is_cell_walkable_for_bot(cell):
			counts[zone] += 1
			free[cell] = true
		for step in [Vector2i.UP, Vector2i.RIGHT, Vector2i.DOWN, Vector2i.LEFT]:
			var next: Vector2i = cell + step
			if not zones.has(next):
				_check(world.has_barrier(next) or world.has_wall(next), "unsealed edge %s" % next)
			elif zone >= 5 and zones[next] != zone:
				_check(zones[next] == zone - 4, "unexpected arena link %s" % cell)
	print("VERIFY_SKY_GRID ", world.current_scene, " ", counts)
	var plaza_and_landings := 221 + 4 * (3 * 6 + 3 * 7)
	var pool_and_beds := 21 + 4 * 3
	var solid_props := 6 if second else 7
	_check(counts[0] == plaza_and_landings - pool_and_beds - solid_props, "walkable plaza and landings")
	_check((world.enemy_container.get_child_count() == 0) == second and world.boss_container.get_child_count() == 0, "only first city has training enemies")
	for index in 4:
		_check(counts[index + 5] == (624 if second else 416), "arena area %d" % index)
		_check_bridge(index, 20 if second else 24)
	for y in [-3, 3]:
		_check(free.has(core + Vector2i(0, y)), "clear landing %d" % y)
	var start: Vector2i = world.world_to_tile(player.global_position)
	_check(free.has(start) and zones.get(start) == 0, "arrival on plaza")
	var pending: Array[Vector2i] = [start]
	free.erase(start)
	while not pending.is_empty():
		var at: Vector2i = pending.pop_back()
		for delta in [Vector2i.UP, Vector2i.RIGHT, Vector2i.DOWN, Vector2i.LEFT]:
			if free.erase(at + delta):
				pending.append(at + delta)
	_check(free.is_empty(), "%d unreachable cells" % free.size())

func _check_bridge(index: int, last: int) -> void:
	var sign_xy: Vector2i = DIRECTIONS[index]
	var core: Vector2i = world.CORE_TILE
	# Projection along/across a diagonal is (x+y)/sqrt(2), (x-y)/sqrt(2).
	# Include the extra step of tiles on the bridge to cover stair-step edges.
	var first := 17
	var landing_depth := ceili(6 * sqrt(2.0))
	for along in range(first - landing_depth, last + landing_depth + 1):
		var bridge := along >= first and along <= last
		var width := 6 if along >= 11 and along <= last else 5
		for across in range(-width, width + 1):
			if (along + across) % 2 != 0:
				continue
			var cell := core + sign_xy * (Vector2i(along + across, along - across) / 2)
			_check(world.is_cell_walkable_for_bot(cell), "obstruction %s" % cell)
			var expected := index + 1 if bridge else (0 if along < first else index + 5)
			_check(world.sky_regions.get(cell) == expected, "bridge or landing region %s" % cell)
	var arena: Vector2 = world.tile_to_world(core + sign_xy * 18)
	var safe: Vector2 = world.tile_to_world(core + sign_xy * 8)
	_check(not world.allows_sky_combat(arena, safe) and not world.allows_sky_combat(safe, arena), "block attacks across boundary")
	_check(world.allows_sky_combat(arena, arena + Vector2(12, 0)), "same arena allows combat")
	_check(not world.allows_sky_combat(arena, world.tile_to_world(core - sign_xy * 18)), "different arenas isolated")
	var actor := Node2D.new()
	world.add_child(actor)
	actor.global_position = arena
	var original := player.global_position
	var hp_before: int = player.hp
	player.global_position = safe
	player.take_damage(10000, Vector2.ZERO, actor)
	_check(player.hp == hp_before, "player protected on bridge")
	player.global_position = original
	actor.free()
	var direction := Vector2(sign_xy).normalized()
	var origin: Vector2 = world.tile_to_world(core)
	var end_distance: float = (last + 0.5) * world.TILE_SIZE / sqrt(2.0)
	for lane in [-3.5, -2.5, -1.5, -0.5, 0.0, 0.5, 1.5, 2.5, 3.5]:
		var offset: Vector2 = direction.orthogonal() * float(lane) * world.TILE_SIZE
		var start: Vector2 = origin + direction * ((first - 0.5) / sqrt(2.0) - 6.0) * world.TILE_SIZE + offset
		var finish: Vector2 = origin + direction * (end_distance + 6.0 * world.TILE_SIZE) + offset
		for pair in [[start, finish], [finish, start]]:
			var hit := player.test_move(Transform2D(0.0, pair[0]), pair[1] - pair[0])
			_check(not hit, "player collision bridge %d lane %.1f" % [index, lane])

func _capture(city: String) -> void:
	game.get_node("HUD").hide()
	var camera := Camera2D.new()
	game.add_child(camera)
	camera.position = world.tile_to_world(world.CORE_TILE)
	camera.make_current()
	var bounds := Rect2i(world.CORE_TILE, Vector2i.ONE)
	for cell: Vector2i in world.sky_regions:
		bounds = bounds.merge(Rect2i(cell, Vector2i.ONE))
	var viewport_size := root.get_visible_rect().size
	var overview: float = minf(viewport_size.x, viewport_size.y) / ((maxi(bounds.size.x, bounds.size.y) + 18) * world.TILE_SIZE)
	for label in ["overview", "plaza"]:
		var scale_factor: float = overview if label == "overview" else minf(viewport_size.x, viewport_size.y) / (32 * world.TILE_SIZE)
		camera.zoom = Vector2.ONE * scale_factor
		camera.force_update_scroll()
		await process_frame
		await RenderingServer.frame_post_draw
		var image := root.get_texture().get_image()
		_check(image.save_png(output.path_join(city + "_" + label + ".png")) == OK, "save " + label)
	camera.free()
	player.get_node("Camera2D").make_current()
