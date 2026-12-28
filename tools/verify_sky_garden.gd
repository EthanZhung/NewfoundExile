extends SceneTree

const EvidencePaths = preload("res://tools/evidence_paths.gd")
const Saves = preload("res://scripts/save_manager.gd")
const APPROACHES := {
	Vector2(-224, 0): "shop_npc", Vector2(224, 0): "travel_npc",
	Vector2(0, -224): "chest", Vector2(0, 224): "portal_to_hub",
}
var game: Node2D
var world: Node2D
var player: CharacterBody2D
var center: Vector2
var output := ""
var checks := 0
var failures := 0


func _initialize() -> void:
	var prefix := "user://verify_sky_garden_%d_" % Time.get_ticks_usec()
	Saves.save_path = prefix + "legacy.json"
	Saves.account_path = prefix + "account.json"
	create_timer(90.0).timeout.connect(func() -> void:
		printerr("[FAIL] Sky garden timed out")
		quit(1))
	_run.call_deferred()


func _check(ok: bool, detail: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		printerr("[FAIL] ", world.current_scene, ": ", detail)


func _run() -> void:
	# This check measures the normal pictures; verify_hd_character compares the 2x ones with them (DEC-392).
	root.get_node("PixelArt").hd_art = {"characters": false, "monsters": false, "maps": false, "effects": false}
	if OS.get_environment("SKY_DUAL_CAPTURE") == "1" and DisplayServer.get_name() != "headless":
		output = EvidencePaths.new_run_dir("sky_garden")
		print("VERIFY_SKY_EVIDENCE ", output)
	game = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	root.add_child(game)
	current_scene = game
	world = game.get_node("World")
	player = game.get_node("Player")
	await process_frame
	for city in ["sky_city", "sky_city_2"]:
		game.switch_scene(city)
		await physics_frame
		await physics_frame
		_check(world.current_scene == city and not player.is_garden_seated(), "enter standing")
		center = world.tile_to_world(world.CORE_TILE)
		_check_plaza(city == "sky_city")
		_check_lanes_clear()
		_check_terrace()
		_check_troughs()
		_check_service_panels(city == "sky_city")
		_check_effects()
		await _check_arrival_and_respawn()
		for bot in game.active_bots:
			var offset: Vector2 = bot.global_position - center
			_check(absf(offset.x) > 16 and absf(offset.y) > 16, "clear central approaches")
		for job in ["novice", "warrior", "ninja", "lancer", "mage", "druid", "mechanist"]:
			for gender in ["male", "female"]:
				player.set_character(job, gender)
				player.teleport_to(center + Vector2(-64, -256))
				_check(world.interact_nearest(player) and player.is_garden_seated(), "sit %s %s" % [job, gender])
				var pose := player.get_node_or_null("GardenSeated") as Sprite2D
				_check(pose != null and pose.texture.resource_path.ends_with("/%s_%s_sit.png" % [job, gender]), "pose %s %s" % [job, gender])
				player.leave_garden_bench()
		player.set_character("warrior", "male")
		_check(world.garden.BENCHES.size() == 2, "two benches")
		for side in [-1, 1]:
			player.teleport_to(center + Vector2(64 * side, -256))
			_check(world.interact_nearest(player) and player.is_garden_seated(), "sit side %d" % side)
			if side < 0:
				await _check_rest_gives_nothing()
				Input.action_press("move_down")
				await physics_frame
				await physics_frame
				Input.action_release("move_down")
				_check(not player.is_garden_seated(), "stand on movement")
			elif not output.is_empty():
				await _capture(city)
		_check(player.is_garden_seated(), "stay seated until scene switch")
	game.switch_scene("dungeon")
	_check(not player.is_garden_seated(), "leave garden standing")
	game.free()
	Saves.delete_save()
	Saves.delete_account_save()
	print("VERIFY_SKY_GARDEN %d checks, %d failures" % [checks, failures])
	quit(1 if failures else 0)


## Arriving and reviving both put the player on open floor, away from the pool, able to walk off.
func _check_arrival_and_respawn() -> void:
	var spawn: Vector2 = world.get_spawn_world_pos()
	for label in ["arrival", "respawn"]:
		if label == "respawn":
			player.sit_on_garden_bench(center + world.garden.BENCHES[0])
			player._respawn_at_core()
			_check(not player.is_garden_seated(), "respawn standing")
		else:
			player.teleport_to(spawn)
		await physics_frame
		_check(player.global_position.distance_to(spawn) < 1.0, label + " at the spawn point")
		_check(world.is_cell_walkable_for_bot(world.world_to_tile(spawn)), label + " on open floor")
		_check(spawn.distance_to(center) > world.garden.POOL_RADIUS + 10.0, label + " clear of the wind crystal")
		var ways := 0
		for axis in [Vector2.LEFT, Vector2.RIGHT, Vector2.UP, Vector2.DOWN]:
			if not player.test_move(Transform2D(0.0, spawn), axis * 32):
				ways += 1
		_check(ways >= 2, label + " can walk away (%d ways)" % ways)


## A second on the bench: no regeneration above the standing rate, no stat change, no chest opened.
func _check_rest_gives_nothing() -> void:
	var bench_spot: Vector2 = player.global_position
	var stats: Dictionary = player.computed_stats.duplicate(true)
	var gains: Array[int] = []
	for seated in [true, false]:
		if not seated:
			player.leave_garden_bench()
		player.hp = maxi(1, player.max_hp / 2)
		var before: int = player.hp
		for i in 60:
			await physics_frame
		gains.append(player.hp - before)
	_check(gains[0] <= gains[1], "no extra regeneration %s" % str(gains))
	stats.erase("hp")
	var after: Dictionary = player.computed_stats.duplicate(true)
	after.erase("hp")
	_check(stats == after, "no stat bonus")
	_check(player.global_position.distance_to(bench_spot) < 1.0, "stays put")
	for cell: Vector2i in world.placed_props:
		if world.placed_props[cell].kind == "chest":
			_check(not bool(world.placed_props[cell].get("opened", false)), "chest untouched")
	player.hp = player.max_hp
	_check(world.interact_nearest(player) and player.is_garden_seated(), "sit again")


func _blocked(offset: Vector2) -> bool:
	var query := PhysicsPointQueryParameters2D.new()
	query.position = center + offset
	query.collision_mask = player.collision_mask
	return not world.get_world_2d().direct_space_state.intersect_point(query, 1).is_empty()


func _check_plaza(first: bool) -> void:
	for offset: Vector2 in APPROACHES:
		if not first and offset.y != 0:
			continue
		var target: Dictionary = world.find_interact_target(center + offset)
		_check(target.get("kind") == APPROACHES[offset], "approach " + APPROACHES[offset])
	for y in [-3, 3]:
		_check(world.is_cell_walkable_for_bot(world.CORE_TILE + Vector2i(0, y)), "landing %d" % y)
	for axis in [Vector2.LEFT, Vector2.RIGHT, Vector2.UP, Vector2.DOWN]:
		var at: Vector2 = center + axis * 80
		_check(world.find_interact_target(at).get("kind") == "core_altar", "wind crystal %s" % axis)
		_check(player.test_move(Transform2D(0.0, at), center - at), "pool stops player %s" % axis)
	_check(_blocked(Vector2.ZERO), "solid pool center")
	for i in 32:
		var ray := Vector2.from_angle(TAU * i / 32)
		_check(_blocked(ray * 63.9) and not _blocked(ray * 64.1), "pool radius %d" % i)
	for x in [-78, 78]:
		for y in [-78, 78]:
			var bed := Vector2(x, y)
			var tangent := bed.normalized().orthogonal()
			for distance in [-36, -16, 0, 16, 36]:
				var point: Vector2 = bed + tangent * distance
				_check(_blocked(point), "stone trough %s" % point)
			for signum in [-1, 1]:
				_check(not _blocked(bed + bed.normalized() * (13 * signum)), "clear beside trough %s" % bed)
				_check(not _blocked(bed + tangent * (41 * signum)), "clear beyond trough %s" % bed)


## No opaque pixel of the stonework, flowers, wings or lamps may lie in the strip 8 tiles wide and
## 6 deep in front of a bridge. Along and across are measured on the diagonal of that bridge.
func _check_lanes_clear() -> void:
	var near := 17 * 32 / sqrt(2.0) - 6 * 32
	var pieces: Array[Sprite2D] = []
	for node in world.garden.find_children("*", "Sprite2D", true, false):
		if not world.garden._shade.is_ancestor_of(node) and node.is_visible_in_tree():
			pieces.append(node)
	for cell: Vector2i in world.placed_props:
		if world.placed_props[cell].kind == "sky_lantern":
			pieces.append(world.placed_props[cell].sprite)
	_check(pieces.size() > 40, "garden pieces found")
	var images := {}
	for piece in pieces:
		if piece.texture is GradientTexture2D: # the glow behind the pavilion door
			continue
		if not images.has(piece.texture):
			images[piece.texture] = piece.texture.get_image()
		var image: Image = images[piece.texture]
		var region := Rect2i(piece.region_rect) if piece.region_enabled else Rect2i(Vector2i.ZERO, image.get_size())
		var to_garden: Transform2D = Transform2D(0.0, -center) * piece.global_transform
		var origin := piece.get_rect().position
		var middle := to_garden * (origin + region.size / 2.0)
		if middle.length() + region.size.length() * maxf(piece.global_scale.x, piece.global_scale.y) / 2 < near:
			continue # wholly inside the ring, cannot reach a lane
		var hits := 0
		for y in region.size.y:
			for x in region.size.x:
				var at := to_garden * (origin + Vector2(x + 0.5, y + 0.5))
				at = at.abs()
				if (at.x + at.y) / sqrt(2.0) < near or absf(at.x - at.y) / sqrt(2.0) >= 128.0:
					continue
				var from_x := region.size.x - 1 - x if piece.flip_h else x
				if image.get_pixel(region.position.x + from_x, region.position.y + y).a > 0.5:
					hits += 1
		_check(hits == 0, "%s at %s covers %d px of a bridge lane" % [piece.texture.resource_path.get_file(), to_garden.origin.round(), hits])


## The drawn foot of every trough follows the lower edge of its collision capsule.
func _check_troughs() -> void:
	var garden: Node2D = world.garden
	var reach: float = garden.STONE_RADIUS * sqrt(2.0)
	for i in range(0, garden._flowers.size(), 3): # the first picture of each bed is its stone base
		var base: Sprite2D = garden._flowers[i]
		var image := base.texture.get_image()
		var pose: Transform2D = Transform2D(0.0, -center) * base.global_transform
		var foot := {}
		for y in image.get_height():
			for x in image.get_width():
				if image.get_pixel(x, y).a > 0.5:
					var at := pose * (base.get_rect().position + Vector2(x + 0.5, y + 0.5))
					var column := roundi(at.x)
					foot[column] = maxf(foot.get(column, -INF), at.y)
		var side: Vector2 = (base.get_parent().position + Vector2(0, 17)).sign()
		for step in [-16, 0, 16]:
			var x: float = 78 * side.x + step
			var edge: float = side.y * (156 - absf(x)) + reach
			_check(absf(foot[roundi(x)] - edge) <= 10, "trough foot %s at x %d: drawn %.0f, solid %.0f" % [side, x, foot[roundi(x)], edge])


## The added stone is scenery: never walkable, always behind a barrier.
func _check_terrace() -> void:
	for offset: Vector2i in world.SkyLayout.terrace():
		var cell: Vector2i = world.CORE_TILE + offset
		_check(not world.sky_regions.has(cell) and not world.is_cell_walkable_for_bot(cell), "terrace %s stays closed" % offset)
	for from: Vector2 in [Vector2(0, -304), Vector2(0, 288), Vector2(288, 0), Vector2(-288, 0)]:
		_check(player.test_move(Transform2D(0.0, center + from), from.normalized() * 120), "no way out at %s" % from)


## Really opens and closes trade and travel, without buying or leaving.
## The guide of the second city only points back to the wind crystal (existing rule), without a panel.
func _check_service_panels(first: bool) -> void:
	var hud: Node = game.get_node("HUD")
	for spot: Array in [[Vector2(-224, 0), "_shop_panel"], [Vector2(224, 0), "_travel_panel"]]:
		player.teleport_to(center + spot[0])
		_check(world.interact_nearest(player), "use " + spot[1])
		var opens: bool = first or spot[1] == "_shop_panel"
		_check(hud.get(spot[1]).visible == opens, "%s opens: %s" % [spot[1], opens])
		hud.close_panels()
		_check(not hud.get(spot[1]).visible, spot[1] + " closes")


## Steps the garden clock through 12 s and looks at where each moving part really goes.
func _check_effects() -> void:
	var garden: Node2D = world.garden
	garden.set_process(false)
	var seen := {"streams": {}, "gem": {}, "sway": {}}
	var glinted := [false, false]
	for step in 240:
		garden._process(0.05)
		seen.streams[garden._streams[0].texture] = true
		seen.gem[roundi(garden._gem.position.y)] = true
		seen.sway[roundi(garden._flowers[0].skew * 100)] = true
		for i in 2:
			var bed: Vector2 = garden.BED_CENTER * (-1 if i == 0 else 1)
			_check(garden._butterflies[i].position.distance_to(bed) < 62, "butterfly %d stays at its bed" % i)
			glinted[i] = glinted[i] or garden._glints[i].modulate.a > 0.9
		for petal: Sprite2D in garden._petals:
			_check(absf(petal.position.x) < 60 and petal.position.y > -360 and petal.position.y < -230, "petal falls at the arch")
	_check(seen.streams.size() == 4 and garden._streams.size() == 4, "four animated streams")
	_check(seen.gem.size() >= 6 and seen.sway.size() >= 4, "gem floats and flowers sway")
	_check(glinted == [true, true], "both wings glint")
	garden.set_process(true)


func _capture(city: String) -> void:
	game.get_node("HUD").hide()
	var camera := Camera2D.new()
	game.add_child(camera)
	camera.make_current()
	var size := root.get_visible_rect().size
	for label in ["plaza", "seated"]:
		camera.position = center if label == "plaza" else center + Vector2(0, -270)
		camera.zoom = Vector2.ONE * minf(size.x, size.y) / (970.0 if label == "plaza" else 240.0)
		# Without this the physics-interpolated camera is still gliding here when the shot is taken.
		camera.reset_physics_interpolation()
		camera.force_update_scroll()
		for i in 3:
			await physics_frame
		await process_frame
		await RenderingServer.frame_post_draw
		var image := root.get_texture().get_image()
		_check(image.save_png(output.path_join(city + "_" + label + ".png")) == OK, "save " + label)
		if label == "plaza":
			for enabled in [false, true, true, false]:
				world.garden.set_effects_enabled(enabled)
				for i in 8:
					await process_frame
				var start := Time.get_ticks_usec()
				for i in 30:
					await process_frame
				print("VERIFY_SKY_GARDEN_FRAME ", city, " effects=", enabled, " ms/frame=", (Time.get_ticks_usec() - start) / 30000.0)
			world.garden.set_effects_enabled(true)
	camera.free()
	player.get_node("Camera2D").make_current()
