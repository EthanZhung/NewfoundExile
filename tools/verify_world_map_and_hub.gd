extends SceneTree
## PR-18: Star Ring City, its six gates and facilities, and the `M` world map.

const Registry = preload("res://scripts/world_registry.gd")
const Saves = preload("res://scripts/save_manager.gd")

const MAP_OPEN_LIMIT_MS := 16.0

var game: Node2D
var world: Node2D
var player: CharacterBody2D
var hud: CanvasLayer
var checks := 0
var failures := 0
var toasts: Array[String] = []

func _initialize() -> void:
	_run.call_deferred()
	create_timer(110.0).timeout.connect(func():
		printerr("[FAIL] World map and hub verification timed out")
		quit(1))

func _check(ok: bool, context: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		printerr("[FAIL] ", context)

func _run() -> void:
	await process_frame
	Saves.save_path = "user://verify_hub_%d.json" % Time.get_ticks_usec()
	game = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	root.add_child(game)
	world = game.get_node("World")
	player = game.get_node("Player")
	hud = game.get_node("HUD")
	world.status_message.connect(func(message: String): toasts.append(message))
	await _check_before_tutorial()
	game.switch_scene("village_warrior")
	await physics_frame
	await _check_city()
	await _check_walls()
	await _check_gates_and_back()
	await _check_world_map()
	_check_save()
	game.free()
	Saves.delete_save()
	print("VERIFY_WORLD_MAP_AND_HUB %d checks, %d failures" % [checks, failures])
	quit(0 if failures == 0 else 1)

func _press_key(key: int) -> void:
	for pressed: bool in [true, false]:
		var event := InputEventKey.new()
		event.keycode = key
		event.physical_keycode = key
		event.pressed = pressed
		Input.parse_input_event(event)
		Input.flush_buffered_events()

func _wait_transition() -> void:
	for i in range(400):
		if not game._is_transitioning:
			break
		await process_frame
	await physics_frame
	await physics_frame

func _map_panel() -> Control:
	return hud.find_child("WorldMapPanel", true, false) as Control

func _cell(key: String) -> Vector2i:
	return world.get_scene_landmark_cell(key)

func _reachable(from: Vector2i) -> Dictionary:
	var seen := {from: true}
	var queue: Array[Vector2i] = [from]
	while not queue.is_empty():
		var cur: Vector2i = queue.pop_back()
		for d: Vector2i in [Vector2i.RIGHT, Vector2i.LEFT, Vector2i.DOWN, Vector2i.UP]:
			if not seen.has(cur + d) and world.is_cell_walkable_for_bot(cur + d):
				seen[cur + d] = true
				queue.append(cur + d)
	return seen

func _next_to(seen: Dictionary, cell: Vector2i) -> bool:
	for dy in range(-1, 2):
		for dx in range(-1, 2):
			if seen.has(cell + Vector2i(dx, dy)):
				return true
	return false

## DEC-349: some reachable tile lets F pick exactly this target.
func _f_reaches(seen: Dictionary, target: Vector2i) -> bool:
	for cell: Vector2i in seen:
		if world.find_interact_target(world.tile_to_world(cell)).get("cell", Vector2i.ZERO) == target:
			return true
	return false

func _check_before_tutorial() -> void:
	_check(world.current_scene == Registry.SCENE_TUTORIAL and not world.tutorial_completed, "Starts in the tutorial")
	_press_key(KEY_M)
	_check(not _map_panel().visible and not player.ui_modal_open, "M does not open the map before the tutorial is done")
	var portal := _cell("city")
	_check(world.portal_cells.get(portal, "") == Registry.SCENE_HUB, "Star Ring Origin has a portal to the city")
	toasts.clear()
	_check(world.try_interact_prop(portal, player) and not game._is_transitioning and toasts.size() == 1,
		"The city portal cannot skip the tutorial")

func _check_city() -> void:
	_check(world.portal_cells.get(_cell("city"), "") == Registry.SCENE_HUB, "Village portal leads to the city")
	_check(world.try_interact_prop(_cell("city"), player) and game._is_transitioning, "Village portal starts the fade")
	await _wait_transition()
	_check(world.current_scene == Registry.SCENE_HUB, "Arrives in Star Ring City")
	var layout := Registry.get_map_layout(Registry.SCENE_HUB)
	_check(world.floor_layer.get_used_cells().size() == layout.walkable.size() and layout.walkable.size() > 300,
		"City floor matches the walk grid")
	_check(world.enemy_container.get_child_count() == 0 and world.boss_container.get_child_count() == 0
		and world.bot_container.get_child_count() == 0, "City is a safe scene")
	_check(world.world_to_tile(player.global_position) == _cell("spawn") and world.is_cell_walkable_for_bot(_cell("spawn")),
		"Player stands on a free spawn tile")

	var seen := _reachable(_cell("spawn"))
	for key: String in ["atlas", "stash", "merchant", "origin"]:
		_check(_next_to(seen, _cell(key)), "Reachable from the square: " + key)
		_check(_f_reaches(seen, _cell(key)), "F reaches it from a walkable tile: " + key)
	var free_cells := 0
	for offset: Vector2i in layout.walkable:
		if world.is_cell_walkable_for_bot(world.CORE_TILE + offset):
			free_cells += 1
	_check(seen.size() == free_cells, "Every walkable city tile is connected (%d / %d)" % [seen.size(), free_cells])

	_check(world.try_interact_prop(_cell("stash"), player) and hud._stash_panel.visible, "Storage keeper opens the shared stash")
	hud.close_panels()
	_check(world.try_interact_prop(_cell("merchant"), player) and hud._shop_panel.visible, "Supply merchant opens the shop")
	hud.close_panels()
	toasts.clear()
	_check(world.try_interact_prop(_cell("atlas"), player) and hud._travel_panel.visible and not game._is_transitioning,
		"Atlas portal opens its menu")
	hud.close_panels()

	var cam := player.get_node("Camera2D") as Camera2D
	var ground: Rect2 = world.get_ground_rect()
	_check(cam.limit_left == int(ground.position.x) and cam.limit_bottom == int(ground.end.y), "Camera stays inside the painting")
	var tall: Dictionary = {}
	for part: Dictionary in world._tall_parts:
		tall[part.foot_y] = part.node
	player.teleport_to(world.tile_to_world(world.CORE_TILE + Vector2i(0, -4)))
	await process_frame
	await process_frame
	var portal_foot: float = ground.position.y + 520.0
	_check((tall[portal_foot] as Sprite2D).visible, "Atlas portal covers a player who stands behind it")
	player.teleport_to(world.get_spawn_world_pos())
	await process_frame
	await process_frame
	_check(not (tall[portal_foot] as Sprite2D).visible, "Atlas portal stays behind a player who stands in front")

func _check_walls() -> void:
	var start: Vector2 = world.get_spawn_world_pos()
	for dir: Vector2 in [Vector2.LEFT, Vector2.RIGHT, Vector2(-1, -1), Vector2(1, -1), Vector2(-1, 1), Vector2(1, 1), Vector2.DOWN]:
		player.teleport_to(start)
		for i in range(500):
			if player.move_and_collide(dir.normalized() * 8.0) != null:
				break
		var cell: Vector2i = world.world_to_tile(player.global_position)
		_check(world.get_floor_type(cell) != -1, "Walls stop the player towards %s (cell %s)" % [dir, cell])
	player.teleport_to(start)
	await physics_frame

func _check_gates_and_back() -> void:
	var slowest := 0.0
	for meta: Dictionary in Registry.VILLAGES:
		var gate := _cell("gate_" + str(meta.scene_id))
		var seen := _reachable(_cell("spawn"))
		_check(seen.has(gate) and world.portal_cells.get(gate, "") == meta.scene_id, "Gate is reachable: " + meta.scene_id)
		_check(_f_reaches(seen, gate), "F at the foot of the arch picks the gate: " + meta.scene_id)
		_check(world.try_interact_prop(gate, player) and game._is_transitioning, "Gate starts the fade: " + meta.scene_id)
		await _wait_transition()
		_check(world.current_scene == meta.scene_id, "Gate leads to " + meta.scene_id)
		var cam := player.get_node("Camera2D") as Camera2D
		var ground: Rect2 = world.get_ground_rect()
		_check(ground.has_area() and cam.limit_left == int(ground.position.x) and cam.limit_right == int(ground.end.x),
			"Camera limits are the village's own in " + meta.scene_id)
		var portal := _cell("city")
		_check(_next_to(_reachable(_cell("spawn")), portal) and world.portal_cells.get(portal, "") == Registry.SCENE_HUB,
			"City portal is reachable in " + meta.scene_id)
		var village_seen := _reachable(_cell("spawn"))
		_check(_f_reaches(village_seen, portal), "F reaches the city portal in " + meta.scene_id)
		for key: String in ["instructor", "merchant", "return", "dungeon"]:
			_check(_next_to(village_seen, _cell(key)), "City portal does not block %s in %s" % [key, meta.scene_id])
			_check(_f_reaches(village_seen, _cell(key)), "F reaches %s in %s" % [key, meta.scene_id])
		world.try_interact_prop(portal, player)
		await _wait_transition()
		_check(world.current_scene == Registry.SCENE_HUB, "Back in the city from " + meta.scene_id)
		var t0 := Time.get_ticks_usec()
		game._change_scene(meta.scene_id)
		slowest = maxf(slowest, float(Time.get_ticks_usec() - t0) / 1000.0)
		game._change_scene(Registry.SCENE_HUB)
	print("VERIFY_WORLD_MAP_AND_HUB_PERF scene_switch_ms_max=%.2f" % slowest)
	game._change_scene(Registry.SCENE_DUNGEON)
	_check((player.get_node("Camera2D") as Camera2D).limit_right >= 10000000, "Camera limits are gone in the dungeon")
	game._change_scene(Registry.SCENE_HUB)
	world.try_interact_prop(_cell("origin"), player)
	await _wait_transition()
	_check(world.current_scene == Registry.SCENE_TUTORIAL and world.tutorial_completed, "City connects to Star Ring Origin")
	world.try_interact_prop(_cell("city"), player)
	await _wait_transition()
	_check(world.current_scene == Registry.SCENE_HUB, "Star Ring Origin connects to the city after the tutorial")

func _check_world_map() -> void:
	var minimap_visible: bool = hud._map_panel.visible
	_press_key(KEY_M)
	var panel := _map_panel()
	_check(panel.visible and player.ui_modal_open, "M opens the world map")
	_check(hud._map_panel.visible == minimap_visible, "World map does not change the minimap")
	_check(world.current_scene == Registry.SCENE_HUB and not game._is_transitioning, "World map does not teleport")
	var pins: Array = panel.get_pin_ids()
	_check(pins.size() == 26 and pins.has(Registry.SCENE_HUB) and pins.has(Registry.SCENE_TUTORIAL),
		"Map shows the city, the origin, 6 villages and 18 field maps (%d)" % pins.size())
	for meta: Dictionary in Registry.VILLAGES:
		_check(pins.has(meta.scene_id), "Map shows " + meta.scene_id)
	_check(panel.get_marked_scene() == Registry.SCENE_HUB, "Map marks the current scene")
	var view := panel.find_child("WorldMapView", true, false) as Control
	for pin: Node in view.get_children():
		if pin.name.begins_with("Pin_"):
			_check(Rect2(Vector2.ZERO, view.custom_minimum_size).encloses(Rect2((pin as Control).position, (pin as Control).size)),
				"Pin is inside the map: " + pin.name)
	var before: Vector2 = panel.get_marker_position()
	player.teleport_to(world.tile_to_world(_cell("gate_village_warrior")))
	await process_frame
	await process_frame
	_check(panel.get_marker_position().x > before.x, "Marker follows the player")
	_press_key(KEY_M)
	_check(not panel.visible and not player.ui_modal_open, "M closes the world map")
	_press_key(KEY_M)
	_press_key(KEY_ESCAPE)
	_check(not panel.visible and not hud._pause_panel.visible, "Esc closes the world map")

	var times: Array[float] = []
	for i in range(15):
		var t0 := Time.get_ticks_usec()
		hud.open_world_map()
		times.append(float(Time.get_ticks_usec() - t0) / 1000.0)
		hud.close_panels()
	times.sort()
	print("VERIFY_WORLD_MAP_AND_HUB_PERF world_map_open_ms_p50=%.2f max=%.2f" % [times[7], times[14]])
	_check(times[7] <= MAP_OPEN_LIMIT_MS, "World map opens within %.0f ms" % MAP_OPEN_LIMIT_MS)

	game.switch_scene(Registry.SCENE_DUNGEON)
	await physics_frame
	hud.open_world_map()
	_check(panel.visible and panel.get_marked_scene() == "", "In the dungeon the map opens without a marker")
	hud.close_panels()
	hud.open_return_portal_menu()
	_check(hud.find_child("TravelTo_star_ring_city", true, false) != null, "Return portal offers the city")
	hud.close_panels()

func _check_save() -> void:
	game._change_scene(Registry.SCENE_HUB)
	_check(Saves.save_game(player, world, game.bot_roster), "Saves in the city")
	_check(str(Saves._read(Saves.save_path).get("current_scene", "")) == Registry.SCENE_HUB, "Save keeps the city as the current scene")
