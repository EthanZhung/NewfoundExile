extends SceneTree
## Wild maps (PR-19): data, the portals both ways, walls, monsters per zone, respawn and saving.
## Optional pictures (real renderer): -- --out=C:/tmp/wild_maps [--region=wild_shadow]

const Registry = preload("res://scripts/world_registry.gd")
const EnemyDataScript = preload("res://scripts/enemies/enemy_data.gd")
const Saves = preload("res://scripts/save_manager.gd")
const SWITCH_LIMIT_MS := 600.0
## The agreed list for the nine maps of DEC-337: levels, number of monsters, and who lives there.
const AGREED := {
	"wild_shadow_1": [60, 95, 12, ["moving_statue", "blade_statue"]],
	"wild_shadow_2": [96, 125, 16, ["moving_statue", "blade_statue"]],
	"wild_shadow_boss": [126, 150, 0, ["boss_cursed_samurai"]],
	"wild_azure_1": [45, 75, 12, ["masked_assassin", "masked_swordsman"]],
	"wild_azure_2": [76, 105, 16, ["masked_assassin", "masked_swordsman"]],
	"wild_azure_boss": [106, 125, 0, ["boss_bandit_chief"]],
	"wild_gear_1": [30, 55, 12, ["rogue_robot"]],
	"wild_gear_2": [56, 85, 16, ["rogue_robot"]],
	"wild_gear_boss": [86, 105, 0, ["boss_mech_titan"]],
}

var _checks := 0
var _failures := 0
var _out := ""
var _region := ""
var game: Node2D
var world: Node2D
var player: CharacterBody2D
var hud: CanvasLayer

func _initialize() -> void:
	create_timer(420.0).timeout.connect(func():
		printerr("[FAIL] verify_wild_maps timed out")
		quit(1))
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--out="):
			_out = arg.substr(6)
			DirAccess.make_dir_recursive_absolute(_out)
		if arg.begins_with("--region="):
			_region = arg.substr(9)
	_run.call_deferred()

func _check(ok: bool, context: String) -> void:
	_checks += 1
	if not ok:
		_failures += 1
		printerr("[FAIL] %s" % context)

func _run() -> void:
	Saves.save_path = "user://verify_wild_maps_%d.json" % Time.get_ticks_usec()
	game = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	root.add_child(game)
	world = game.get_node("World")
	player = game.get_node("Player")
	hud = game.get_node("HUD")
	await process_frame
	hud.close_panels()
	var maps := Registry.WILD_MAPS.filter(func(m: Dictionary) -> bool: return str(m.scene_id).begins_with(_region))
	_check(not maps.is_empty(), "There are maps to check")
	for meta: Dictionary in maps:
		_check_data(meta)
		await _check_portals(meta)
		await _check_walls(meta)
		await _check_monsters(meta)
		await _check_fight_and_death(meta)
		_check_save_and_map(meta)
		await _pictures(meta)
	for meta: Dictionary in maps:
		if meta.has("gate") and Registry.is_valid_scene(meta.next):
			await _check_walk_to_boss(meta)
	game.free()
	Saves.delete_save()
	print("VERIFY_WILD_MAPS %d checks, %d failures" % [_checks, _failures])
	quit(0 if _failures == 0 else 1)

func _cell(key: String) -> Vector2i:
	return world.get_scene_landmark_cell(key)

func _reachable(from: Vector2i) -> Dictionary:
	var seen := {from: true}
	var todo: Array[Vector2i] = [from]
	while not todo.is_empty():
		var cell: Vector2i = todo.pop_back()
		for step: Vector2i in [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]:
			var next := cell + step
			if not seen.has(next) and world.get_floor_type(next) != -1 and not world.has_wall(next) \
					and not world.has_barrier(next) and not world.placed_props.has(next):
				seen[next] = true
				todo.append(next)
	return seen

func _next_to(seen: Dictionary, cell: Vector2i) -> bool:
	return [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN].any(func(d: Vector2i) -> bool: return seen.has(cell + d))

func _wait_transition() -> void:
	while game._is_transitioning:
		await process_frame
	await physics_frame

## True when the player's body fits at this place without touching a wall, portal or monster.
func _clear_of_walls(pos: Vector2) -> bool:
	return not player.test_move(Transform2D(0.0, pos), Vector2.ZERO)

## Shortest way over open cells, from `from` to `to` or (portals are solid) to the cell next to it.
func _way(from: Vector2i, to: Vector2i) -> Array[Vector2i]:
	var came := {from: from}
	var todo: Array[Vector2i] = [from]
	while not todo.is_empty():
		var cell: Vector2i = todo.pop_front()
		if cell == to or (world.placed_props.has(to) and (cell - to).length_squared() == 1):
			var way: Array[Vector2i] = [cell]
			while cell != from:
				cell = came[cell]
				way.push_front(cell)
			return way
		for step: Vector2i in [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]:
			var next := cell + step
			if not came.has(next) and world.get_floor_type(next) != -1 and not world.has_wall(next) \
					and not world.has_barrier(next) and not world.placed_props.has(next):
				came[next] = cell
				todo.append(next)
	return []

## Moves the player's body cell by cell, colliding with walls. Monsters are removed first.
func _walk(to: Vector2i, context: String) -> void:
	for enemy: Node in world.enemy_container.get_children() + world.boss_container.get_children():
		enemy.free()
	await physics_frame
	var way := _way(world.world_to_tile(player.global_position), to)
	var blocked := way.is_empty()
	for cell: Vector2i in way:
		var motion: Vector2 = world.tile_to_world(cell) - player.global_position
		blocked = blocked or player.move_and_collide(motion) != null
	_check(not blocked, "The player walks %s" % context)

func _walk_through(portal: Vector2i, target: String) -> void:
	var from: String = world.current_scene
	await _walk(portal, "in %s to the portal to %s" % [from, target])
	_check(world.find_interact_target(player.global_position).get("cell", Vector2i.ZERO) == portal and world.interact_nearest(player),
		"F at the portal to %s uses it" % target)
	await _wait_transition()
	for i in range(30):
		await physics_frame
	_check(world.current_scene == target and not game._is_transitioning, "%s leads to %s, which does not teleport again by itself" % [from, target])

## The whole route of a region on foot: village, map I, map II, boss landmark and all the way back.
func _check_walk_to_boss(first: Dictionary) -> void:
	game._change_scene(Registry.SCENE_HUB)
	game._change_scene(first.previous)
	player.level = 100
	player.set_physics_process(false)
	await _walk_through(world.CORE_TILE + (first.gate as Vector2i), first.scene_id)
	var meta := first
	while meta.has("next"):
		await _walk_through(_cell("next"), meta.next)
		meta = Registry.wild(meta.next)
	await _walk(_cell("boss"), "to the boss ground of " + str(meta.scene_id))
	while not Registry.wild(world.current_scene).is_empty():
		await _walk_through(_cell("return"), Registry.wild(world.current_scene).previous)
	_check(world.current_scene == first.previous, "The way back ends in " + str(first.previous))
	player.set_physics_process(true)

func _check_data(meta: Dictionary) -> void:
	var id: String = meta.scene_id
	var planned := {}
	var region_monsters: Array = []
	for region: Dictionary in root.get_node("GameConfig").get_section("world")["regions"]:
		for entry: Dictionary in region["wild_maps"]:
			if entry["scene_id"] == id:
				planned = entry
				region_monsters = region["normal_monsters"]
				_check(region["village_scene_id"] == meta.village, "Map belongs to the region's village: " + id)
			if entry["scene_id"] == meta.get("next", ""):
				_check(entry["name"] == meta.next_name, "Next map has the planned name: " + id)
	_check(planned.get("name", "") == meta.name, "Map has the planned name: " + id)
	var enc := EnemyDataScript.encounter(id)
	_check(int(enc.get("level_min", 0)) == int(planned.get("recommended_level_min", -1))
		and int(enc.get("level_max", 0)) == int(planned.get("recommended_level_max", -1)), "Monster levels match the plan: " + id)
	for monster: String in enc.get("monsters", []):
		_check(region_monsters.has(EnemyDataScript.definition(monster)["name"]), "%s belongs to %s" % [monster, id])
	if AGREED.has(id):
		var count: int = Registry.get_map_layout(id)["monster_spawns"].size() * int(enc.get("count_per_zone", 0))
		var found := [int(enc.get("level_min", 0)), int(enc.get("level_max", 0)), count, enc.get("monsters", []) + enc.get("bosses", [])]
		_check(found == AGREED[id], "Monsters follow the agreed list: %s %s" % [id, found])
	_check(planned.get("is_boss_map", false) != meta.has("next"), "Only boss maps are the end of the road: " + id)
	_check(not Registry.is_safe_scene(id), "Wild map is not a safe scene: " + id)

## DEC-349: some reachable tile lets F pick exactly this target.
func _f_reaches(seen: Dictionary, target: Vector2i) -> bool:
	for cell: Vector2i in seen:
		if world.find_interact_target(world.tile_to_world(cell)).get("cell", Vector2i.ZERO) == target:
			return true
	return false

func _check_portals(meta: Dictionary) -> void:
	var id: String = meta.scene_id
	game._change_scene(Registry.SCENE_HUB)
	game._change_scene(meta.previous)
	var in_village := meta.has("gate")
	var gate: Vector2i = world.CORE_TILE + (meta.gate as Vector2i) if in_village else _cell("next")
	var seen := _reachable(world.get_spawn_tile())
	_check(world.portal_cells.get(gate, "") == id and _next_to(seen, gate), "Gate can be reached in the village: " + id)
	_check(_f_reaches(seen, gate), "F reaches the gate from a walkable tile: " + id)
	for key: String in ["instructor", "merchant", "return", "dungeon", "city"] if in_village else []:
		_check(_next_to(seen, _cell(key)), "The gate does not block %s" % key)
	await _picture("%s_gate" % id, gate)
	_check(world.try_interact_prop(gate, player) and game._is_transitioning, "Gate starts the fade: " + id)
	await _wait_transition()
	_check(world.current_scene == id and not player.transition_locked, "Gate leads to " + id)
	_check(world.world_to_tile(player.global_position) == _cell("spawn"), "Player arrives at the spawn")
	var cam := player.get_node("Camera2D") as Camera2D
	var ground: Rect2 = world.get_ground_rect()
	_check(cam.limit_left == int(ground.position.x) and cam.limit_bottom == int(ground.end.y), "Camera stays inside the picture")
	_check(_clear_of_walls(world.get_spawn_world_pos()), "The spawn is not inside a wall: " + id)
	for key: String in ["return", "next"] if meta.has("next") else ["return"]:
		_check(world.get_floor_type(_cell(key)) != -1 and not world.has_wall(_cell(key)) and not world.has_barrier(_cell(key)), "The portal %s is not inside a wall: %s" % [key, id])
	seen = _reachable(world.get_spawn_tile())
	_check(_next_to(seen, _cell("return")) and _f_reaches(seen, _cell("return")), "Return portal can be reached and used with F: " + id)
	_check(not meta.has("next") or (_next_to(seen, _cell("next")) and _f_reaches(seen, _cell("next"))), "The way on can be reached and used with F: " + id)
	if meta.has("next") and not Registry.is_valid_scene(meta.next):
		_check(world.placed_props[_cell("next")].kind == "wild_locked", "The closed way on is marked as locked")
		_check(world.try_interact_prop(_cell("next"), player) and not game._is_transitioning, "The closed way on does not teleport")
	_check(world.try_interact_prop(_cell("return"), player), "Return portal reacts")
	await _wait_transition()
	_check(world.current_scene == meta.previous, "Return portal leads back")
	var gap := Vector2(world.world_to_tile(player.global_position) - gate).length()
	_check(gap <= 2.0 and gap > 0.0 and not player.test_move(player.global_transform, Vector2.ZERO), "Player comes back next to the gate (%.1f tiles)" % gap)
	var t0 := Time.get_ticks_usec()
	game._change_scene(id)
	var ms := float(Time.get_ticks_usec() - t0) / 1000.0
	print("VERIFY_WILD_MAPS_PERF %s switch_ms=%.1f" % [id, ms])
	_check(ms <= SWITCH_LIMIT_MS, "Scene switch within %.0f ms (%.1f)" % [SWITCH_LIMIT_MS, ms])

func _check_walls(meta: Dictionary) -> void:
	for enemy: Node in world.enemy_container.get_children():
		enemy.free()
	await physics_frame
	var layout := Registry.get_map_layout(meta.scene_id)
	var start: Vector2 = world.get_spawn_world_pos()
	var zones: Array = layout["monster_spawns"]
	if zones.is_empty():
		zones = [{"center": [0, 0]}]
	for zone: Dictionary in zones:
		start = world.tile_to_world(world.CORE_TILE + Vector2i(int(zone["center"][0]), int(zone["center"][1])))
		for i in range(16):
			player.teleport_to(start)
			for step in range(400):
				if player.move_and_collide(Vector2.RIGHT.rotated(TAU * i / 16.0) * 6.0) != null:
					break
			_check(world.get_floor_type(world.world_to_tile(player.global_position)) != -1, "Walls stop the player (direction %d)" % i)
	player.teleport_to(world.get_spawn_world_pos())

func _check_monsters(meta: Dictionary) -> void:
	var id: String = meta.scene_id
	var enc := EnemyDataScript.encounter(id)
	var in_village := meta.has("gate")
	var zones: int = Registry.get_map_layout(id)["monster_spawns"].size()
	if not (enc.get("bosses", []) as Array).is_empty():
		await _check_boss_territory(meta, enc)
		return
	if (enc["monsters"] as Array).is_empty():
		player.level = 60
		game._change_scene(meta.previous)
		game._change_scene(id)
		game._replenish_enemies()
		_check(world.enemy_container.get_child_count() == 0 and world.boss_container.get_child_count() == 0, "Nothing spawns before the boss is ready: " + id)
		_check(hud._goal_lbl.text.contains("尚未登場"), "The HUD says the boss is not ready")
		return
	var want := zones * int(enc["count_per_zone"])
	for level: int in [5, 18, 100]:
		player.level = level
		game._change_scene(meta.previous)
		_check(not in_village or world.enemy_container.get_child_count() == 0, "No monsters in the village")
		game._change_scene(id)
		var enemies: Array = world.enemy_container.get_children()
		_check(enemies.size() == want, "Lv.%d: %d monsters (%d)" % [level, want, enemies.size()])
		_check(world.boss_container.get_child_count() == 0, "No boss in a field map")
		var expected := clampi(level, int(enc["level_min"]), int(enc["level_max"]))
		var ok := true
		for enemy: Node2D in enemies:
			ok = ok and absi(int(enemy.level) - expected) <= 1 and int(enemy.level) >= int(enc["level_min"]) and int(enemy.level) <= int(enc["level_max"])
			ok = ok and enemy.global_position.distance_to(player.global_position) >= 7.0 * 32.0
		_check(ok, "Lv.%d: monster levels and distance from the entrance" % level)
		await physics_frame
		var stuck: Array = enemies.filter(func(e: CharacterBody2D) -> bool: return e.test_move(e.global_transform, Vector2.ZERO))
		_check(stuck.is_empty(), "Lv.%d: no monster spawns inside something solid (%d)" % [level, stuck.size()])
	var gone: Node = world.enemy_container.get_child(0)
	var zone: int = gone.get_meta("zone")
	gone.free()
	game._replenish_enemies()
	var in_zone: int = world.enemy_container.get_children().filter(func(e: Node) -> bool: return e.get_meta("zone") == zone).size()
	_check(world.enemy_container.get_child_count() == want and in_zone == int(enc["count_per_zone"]), "A killed monster comes back in its zone")
	game._replenish_enemies()
	_check(world.enemy_container.get_child_count() == want, "A full map gets no extra monsters")

func _check_boss_territory(meta: Dictionary, enc: Dictionary) -> void:
	var id: String = meta.scene_id
	var bosses := func() -> Array: return world.boss_container.get_children().filter(func(b: Node) -> bool: return not b.is_queued_for_deletion())
	for level: int in [5, 70, 100]:
		player.level = level
		game._change_scene(meta.previous)
		_check(bosses.call().is_empty(), "The boss stays in its own map")
		game._change_scene(id)
		_check(bosses.call().size() == 1 and world.enemy_container.get_child_count() == 0, "Lv.%d: exactly one boss in %s" % [level, id])
		var boss: Node2D = bosses.call()[0]
		_check((enc["bosses"] as Array).has(boss.boss_id) and boss.level == clampi(level, int(enc["level_min"]), int(enc["level_max"])), "Lv.%d: boss and its level" % level)
		_check_boss_place(boss, float(enc["spawn_min_tiles_from_player"]))
		_check(boss.global_position.distance_to(player.global_position) > boss.aggro_range, "The boss does not attack at the entrance")
	_check(hud._goal_lbl.text.contains("討伐"), "The HUD names the goal")
	game._replenish_enemies()
	_check(bosses.call().size() == 1, "No second boss")
	var old: Node2D = bosses.call()[0]
	player.teleport_to(old.global_position + Vector2(0, 45))
	player.hp = player.max_hp
	var anims := {}
	for i in range(480):
		player._invuln_timer = 1.0 # one hit of this boss kills the test player
		await physics_frame
		anims[old._sprite.frame / old._sprite.hframes] = true
	_check(anims.has(int(old._clip["anims"]["attack"]["row"])) and anims.has(int(old._clip["anims"]["ultimate"]["row"])), "The boss attacks and uses its ultimate")
	old.take_damage(old.max_hp * 10, Vector2.ZERO, false, player)
	_check(not is_instance_valid(old) or old.is_queued_for_deletion(), "The boss can be defeated")
	await process_frame
	game._replenish_enemies()
	_check(bosses.call().is_empty(), "A defeated boss does not come back at once")
	game._change_scene(meta.previous)
	game._change_scene(id)
	_check(bosses.call().is_empty(), "Leaving and coming back does not bring the boss back early")
	var left: int = int(game._boss_back_at_ms[id]) - Time.get_ticks_msec()
	_check(left > 0 and left <= int(enc["boss_respawn_sec"]) * 1000, "Waiting time comes from the config")
	player.teleport_to(world.tile_to_world(_cell("boss")))
	game._boss_back_at_ms[id] = 0
	game._replenish_enemies()
	_check(bosses.call().size() == 1 and (bosses.call()[0] as Node2D).global_position.distance_to(player.global_position) >= 10.0 * 32.0, "The boss returns, but not on top of the player")

## On the landmark, or as close to it as the safe distance from the entrance allows.
func _check_boss_place(boss: CharacterBody2D, min_tiles: float) -> void:
	var entrance := _cell("spawn")
	var home := _cell("boss")
	var cell: Vector2i = world.world_to_tile(boss.global_position)
	var off := Vector2(cell - home).length()
	var missing := maxf(0.0, min_tiles - Vector2(home - entrance).length())
	_check(Vector2(cell - entrance).length() >= min_tiles and off <= ceilf(missing), "The boss keeps its distance and stands %.1f tiles from its landmark" % off)
	_check(not boss.test_move(boss.global_transform, Vector2.ZERO), "The boss does not spawn inside something solid")

func _check_fight_and_death(meta: Dictionary) -> void:
	if world.enemy_container.get_child_count() > 0:
		var enemy: CharacterBody2D = world.enemy_container.get_child(0)
		var start: Vector2 = enemy.global_position
		player.teleport_to(start + Vector2(120, 0))
		# A ranged monster stands still and may miss every shot, so look at what it does, not at the HP.
		var went := false
		for i in range(150):
			await physics_frame
			went = went or (enemy.is_targeting(player) and (enemy._attack_time >= 0.0 or enemy.global_position.distance_to(start) > 8.0))
		_check(went, "Monsters go for the player")
	player._invuln_timer = 0.0
	player._is_dead = false
	player.call("_respawn_at_core")
	_check(world.current_scene == meta.scene_id and world.world_to_tile(player.global_position) == _cell("spawn"), "After death the player is back at the entrance")

func _check_save_and_map(meta: Dictionary) -> void:
	_check(Saves.save_game(player, world, game.bot_roster), "Saves in the wild map")
	_check(Saves.has_save() and Saves._read(Saves.save_path).get("current_scene", "") == meta.scene_id, "Save keeps the wild map")
	game._change_scene(meta.previous)
	_check(Saves.load_game(player, world, game.bot_roster) and world.current_scene == meta.scene_id, "Loading returns to the wild map")
	hud.open_world_map()
	_check(hud._world_map_panel.get_marked_scene() == meta.scene_id, "World map marks the player's place")
	hud.close_panels()

func _pictures(meta: Dictionary) -> void:
	if _out == "":
		return
	game._change_scene(meta.previous)
	game._change_scene(meta.scene_id)
	await _picture(meta.scene_id + "_spawn", world.get_spawn_tile())
	var layout := Registry.get_map_layout(meta.scene_id)
	if not layout["monster_spawns"].is_empty():
		var zone: Dictionary = layout["monster_spawns"][0]
		await _picture(meta.scene_id + "_zone", world.CORE_TILE + Vector2i(int(zone["center"][0]), int(zone["center"][1])))
	if meta.has("next"):
		await _picture(meta.scene_id + "_next", _cell("next") + Vector2i(-2, 1))
	if meta.scene_id == "wild_red_rock_1":
		await _picture("wild_red_rock_1_tree", world.CORE_TILE + Vector2i(-15, 9))
	if world.boss_container.get_child_count() > 0:
		await _picture(meta.scene_id + "_boss", _cell("boss") + Vector2i(4, 1))
	if meta.scene_id == "wild_azure_1":
		await _groups_picture()
	if meta.scene_id == "wild_emerald_1":
		await _picture("wild_emerald_1_tree", world.CORE_TILE + Vector2i(-11, 9))
	if meta.scene_id == "wild_starlight_1":
		await _picture("wild_starlight_1_tree", world.CORE_TILE + Vector2i(0, -5))
	var cam := player.get_node("Camera2D") as Camera2D
	var zoom := cam.zoom
	hud.visible = false
	cam.zoom = Vector2.ONE * (root.get_visible_rect().size.x / world.get_ground_rect().size.x)
	await _picture(meta.scene_id + "_overview", world.CORE_TILE + Vector2i(0, 7))
	cam.zoom = zoom
	hud.visible = true

## The masked assassin in all five groups next to each other, at the game's own zoom.
func _groups_picture() -> void:
	var spot: Vector2i = world.CORE_TILE + Vector2i(0, 5)
	for enemy: Node in world.enemy_container.get_children():
		enemy.free()
	for i in range(5):
		var e: CharacterBody2D = load("res://scripts/enemies/wild_spawner.gd").spawn_monster(world, "masked_assassin", 75, "normal", world.tile_to_world(spot + Vector2i(i * 3 - 6, 0)))
		e.set_physics_process(false)
		if i == 4:
			e.take_damage(e.max_hp * 10, Vector2.ZERO, false, player)
		else:
			e._set_frame(["idle", "move", "attack", "hit"][i], 2 if i == 2 else 1)
	await _picture("wild_azure_1_assassin", spot + Vector2i(0, 3))

func _picture(name: String, cell: Vector2i) -> void:
	if _out == "":
		return
	player.teleport_to(world.tile_to_world(cell + (Vector2i(0, 2) if name.ends_with("_gate") else Vector2i.ZERO)))
	player.hp = player.max_hp
	(player.get_node("Camera2D") as Camera2D).reset_smoothing()
	await create_timer(0.8).timeout
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("%s/%s.png" % [_out, name])
