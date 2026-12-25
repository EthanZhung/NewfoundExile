extends SceneTree
## DEC-350: the camera shows art at a whole-number scale (1280x720 -> 2x, 1920x1080 -> 3x, zoom 3.0
## in both), 2D pixel snap is on, the smoothed camera keeps the player on whole screen pixels while
## walking, and world text (names, damage numbers, tag plates) is drawn at the real camera zoom.

const SmoothPixels = preload("res://scripts/core/smooth_pixels.gd")
const Saves = preload("res://scripts/save_manager.gd")
const PixelCamera = preload("res://scripts/core/pixel_camera.gd")
const HitNumbers = preload("res://scripts/combat/hit_numbers.gd")

var _checks := 0
var _failures := 0

func _initialize() -> void:
	create_timer(90.0).timeout.connect(func():
		printerr("[FAIL] verify_pixel_sharp timed out")
		quit(1))
	_run.call_deferred()

func _check(ok: bool, context: String) -> void:
	_checks += 1
	if not ok:
		_failures += 1
		printerr("[FAIL] %s" % context)

func _approx(a: float, b: float, eps: float = 0.001) -> bool:
	return absf(a - b) <= eps

func _is_whole(v: float) -> bool:
	return absf(v - roundf(v)) <= 0.001

## Borders, margins and corner radii of a stylebox, to see that nobody resized it.
func _stylebox_sizes(box: StyleBox) -> Array:
	var out := []
	for side in 4:
		out.append(box.get_content_margin(side))
		if box is StyleBoxFlat:
			out.append((box as StyleBoxFlat).get_border_width(side))
			out.append((box as StyleBoxFlat).get_corner_radius(side))
	return out

func _tag_plates(world: Node) -> Array[PanelContainer]:
	var out: Array[PanelContainer] = []
	for cell: Vector2i in world.placed_props:
		var node: Node = world.placed_props[cell].get("node")
		if is_instance_valid(node):
			for c: Node in node.get_children():
				if c is PanelContainer:
					out.append(c)
	return out

func _resize(size: Vector2i) -> void:
	root.size = size
	await process_frame
	await process_frame

func _run() -> void:
	Saves.save_path = "user://verify_pixel_sharp_%d.json" % Time.get_ticks_usec()
	Saves.account_path = "user://verify_pixel_sharp_acc_%d.json" % Time.get_ticks_usec()

	# 1. Project settings
	_check(ProjectSettings.get_setting("rendering/2d/snap/snap_2d_transforms_to_pixel", false) == true, "snap_2d_transforms_to_pixel is on")
	_check(ProjectSettings.get_setting("rendering/2d/snap/snap_2d_vertices_to_pixel", false) == true, "snap_2d_vertices_to_pixel is on")
	_check(int(ProjectSettings.get_setting("display/window/size/window_width_override")) == 1280
		and int(ProjectSettings.get_setting("display/window/size/window_height_override")) == 720, "default window stays 1280x720")

	# 2. Zoom math
	for row: Array in [[2.0 / 3.0, 3.0, 2.0], [1.0, 3.0, 3.0], [1600.0 / 1920.0, 2.4, 2.0], [2.0, 3.0, 6.0], [0.25, 4.0, 1.0], [0.1, 4.0, 0.4]]:
		var z := PixelCamera.integer_zoom(PixelCamera.BASE_ZOOM, float(row[0]))
		_check(_approx(z, float(row[1])) and _approx(z * float(row[0]), float(row[2])),
			"stretch %.3f -> zoom %.3f (on screen %.3f), want %.1f / %.0f" % [float(row[0]), z, z * float(row[0]), float(row[1]), float(row[2])])

	var game: Node2D = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	root.add_child(game)
	var world: Node2D = game.get_node("World")
	var player: CharacterBody2D = game.get_node("Player")
	await process_frame
	var cam := player.get_node("Camera2D") as Camera2D
	_check(cam.get_script() == PixelCamera, "player camera uses pixel_camera.gd")
	_check(not cam.position_smoothing_enabled, "built-in smoothing is off (done in whole pixels instead)")

	# 3. Real window sizes, including resizing back and forth
	for row: Array in [[Vector2i(1280, 720), 3.0, 2.0], [Vector2i(1920, 1080), 3.0, 3.0], [Vector2i(1600, 900), 2.4, 2.0], [Vector2i(2560, 1440), 3.0, 4.0], [Vector2i(1280, 720), 3.0, 2.0]]:
		await _resize(row[0])
		var on_screen: float = cam.screen_scale()
		_check(_approx(cam.zoom.x, float(row[1])) and _approx(cam.zoom.y, float(row[1])),
			"%s: camera zoom %s, want %.2f" % [str(row[0]), str(cam.zoom), float(row[1])])
		_check(_is_whole(on_screen) and _approx(on_screen, float(row[2])),
			"%s: art shown at %.3fx, want whole %.0fx" % [str(row[0]), on_screen, float(row[2])])

	# 4. Fallback camera built by player.gd when the scene has none
	var fallback: CharacterBody2D = (load("res://scripts/player.gd") as GDScript).new()
	root.add_child(fallback)
	var fb_cam := fallback.get_node_or_null("Camera2D") as Camera2D
	_check(fb_cam != null and fb_cam.get_script() == PixelCamera and _approx(fb_cam.zoom.x, 3.0), "fallback camera is a pixel camera at zoom 3")
	fallback.free()

	# 5. Walking: the player stays on whole screen pixels and never moves back against the walk
	world.load_scene("star_ring_city")
	cam.limit_left = -10000000
	cam.limit_top = -10000000
	cam.limit_right = 10000000
	cam.limit_bottom = 10000000
	player.set_physics_process(false)
	player.global_position = Vector2(1000, 1000)
	await physics_frame
	await physics_frame
	var k: float = cam.screen_scale()
	var prev_x := INF
	var whole := true
	var steady := true
	var max_lag := 0.0
	for i in range(90):
		player.global_position += Vector2(1.37, 0.41) # fractional steps, like real walking
		await physics_frame
		var lag_px: Vector2 = (cam.get("_lag") as Vector2) * k
		var at := cam.global_position * k
		whole = whole and _is_whole(at.x) and _is_whole(at.y)
		max_lag = maxf(max_lag, absf(roundf(lag_px.x)))
		# While the lag builds up it only grows; a step back would be a visible 1 px shake.
		if prev_x != INF and roundf(lag_px.x) > prev_x + 0.001:
			steady = false
		prev_x = roundf(lag_px.x)
	_check(whole, "camera sits on whole screen pixels every tick")
	_check(max_lag >= 2.0, "camera still trails the player while walking (lag %.1f px)" % max_lag)
	_check(steady, "the whole-pixel lag only grows while walking at a steady speed")
	for i in range(120):
		await physics_frame
	_check((cam.get("_lag") as Vector2).length() * k < 0.5 and (cam.global_position - player.global_position).length() * k <= 1.0,
		"camera settles on the player after stopping")
	player.global_position += Vector2(-40, 0)
	await physics_frame
	var trailing: float = (cam.get("_lag") as Vector2).length()
	player.global_position += Vector2(900, 0)
	await physics_frame
	_check(trailing > 0.0 and (cam.get("_lag") as Vector2).length() < 0.01 and (cam.global_position - player.global_position).length() * k <= 1.0,
		"a teleport snaps the camera at once")
	player.global_position += Vector2(-30, 0)
	await physics_frame
	player.call("teleport_to", player.global_position + Vector2(40, 0)) # short hop, like a scene arrival
	_check((cam.get("_lag") as Vector2).length() < 0.01 and (cam.global_position - player.global_position).length() < 1.0,
		"Player.teleport_to() snaps the camera even for a short hop")

	# Near a map edge the trailing view stays inside the camera limits
	var half_w: float = cam.get_viewport_rect().size.x / cam.zoom.x * 0.5
	cam.limit_left = int(player.global_position.x - half_w - 1.0)
	for i in range(8): # walking away from the edge: the view trails back towards it
		player.global_position += Vector2(2.5, 0)
		await physics_frame
	var left_edge: float = cam.get_screen_center_position().x - half_w
	_check(left_edge >= cam.limit_left - 0.5, "trailing view does not show past the left limit (edge %.1f, limit %d)" % [left_edge, cam.limit_left])
	player.set_physics_process(true)

	# 6. World text follows the real zoom: 1600x900 picks zoom 2.4
	await _resize(Vector2i(1600, 900))
	var z := cam.zoom.x
	_check(_approx(PixelCamera.zoom_for(world), z), "zoom_for() reads the active camera")
	var dummy := Node2D.new()
	world.add_child(dummy)
	var stack: Node2D = HitNumbers.of(world, dummy)
	stack.call("add_line", "123", Color.WHITE, false, true)
	var num_label: Label = null
	for holder: Node in stack.get_children():
		for c: Node in holder.get_children():
			if c is Label:
				num_label = c
	_check(num_label != null and _approx(num_label.scale.x, 1.0 / z), "damage number drawn at zoom %.2f (scale %s)" % [z, str(num_label.scale if num_label else Vector2.ZERO)])

	world.spawn_floating_text(Vector2(1000, 1000), "橫掃！", Color.ORANGE, 16)
	var floating_label: Label = null
	for c: Node in world.props_container.get_children():
		if c.get("label") is Label:
			floating_label = c.get("label")
	_check(floating_label != null and _approx(floating_label.scale.x, 1.0 / z)
		and floating_label.get_theme_font_size("font_size") == roundi(16 * z), "overhead text drawn at zoom %.2f" % z)

	world.load_scene("star_ring_city")
	var plates := _tag_plates(world)
	var shown_widths: Array[float] = []
	var plates_ok := 0
	for plate: PanelContainer in plates:
		shown_widths.append(plate.custom_minimum_size.x * plate.scale.x)
		if _approx(plate.scale.x, 1.0 / z):
			plates_ok += 1
	_check(not plates.is_empty() and plates_ok == plates.size(), "tag plates drawn at zoom %.2f (%d / %d)" % [z, plates_ok, plates.size()])

	var enemy: Node2D = (load("res://scripts/enemies/wild_enemy.gd") as GDScript).new()
	var monster_ids: Array = (load("res://scripts/enemies/enemy_data.gd") as GDScript).call("monsters").keys()
	if not monster_ids.is_empty():
		enemy.call("setup_wild", str(monster_ids[0]), 1, "normal", Vector2(1000, 1000), world)
		world.enemy_container.add_child(enemy)
		await process_frame
		var title := enemy.get_node_or_null("Title") as Label
		_check(title != null and _approx(title.scale.x, 1.0 / z), "monster name drawn at zoom %.2f" % z)
	else:
		_check(false, "could not build a wild monster to check its name label")
		enemy.free()

	var boss: Node2D = (load("res://scripts/enemies/wild_boss.gd") as GDScript).new()
	var boss_ids: Array = (load("res://scripts/enemies/enemy_data.gd") as GDScript).call("bosses").keys()
	boss.call("setup_boss", str(boss_ids[0]), 30, Vector2(1100, 1000), world)
	world.enemy_container.add_child(boss)
	await process_frame
	var boss_title := boss.get_node_or_null("Title") as Label
	_check(boss_title != null and _approx(boss_title.scale.x, 1.0 / z), "boss name drawn at zoom %.2f" % z)

	# F-key hint bubble over an untagged target (door, chest, core altar)
	var shared := ThemeDB.fallback_stylebox
	var shared_before := _stylebox_sizes(shared)
	world.set("_interact_focus", {"position": Vector2(1000, 1000)})
	world.call("_show_interact_bubble", "[F] 開門")
	var bubble := world.get("_interact_bubble") as Label
	var bubble_width := bubble.custom_minimum_size.x * bubble.scale.x if bubble != null else 0.0
	_check(bubble != null and _approx(bubble.scale.x, 1.0 / z), "F bubble drawn at zoom %.2f" % z)

	# 7. Text already on the map is redrawn when the window changes (1600x900 -> 1920x1080)
	await _resize(Vector2i(1920, 1080))
	var z2 := cam.zoom.x
	_check(_approx(z2, 3.0), "zoom is 3.0 after growing the window (got %.2f)" % z2)
	var refit := 0
	for i in range(plates.size()):
		var plate: PanelContainer = plates[i]
		if _approx(plate.scale.x, 1.0 / z2) and absf(plate.custom_minimum_size.x * plate.scale.x - shown_widths[i]) < 0.5:
			refit += 1
	_check(refit == plates.size(), "existing tag plates redrawn at zoom %.2f, same size on the map (%d / %d)" % [z2, refit, plates.size()])
	if is_instance_valid(enemy) and enemy.is_inside_tree():
		var title2 := enemy.get_node_or_null("Title") as Label
		_check(title2 != null and _approx(title2.scale.x, 1.0 / z2) and title2.get_theme_font_size("font_size") == roundi(10.0 * z2),
			"existing monster name redrawn at zoom %.2f" % z2)
	_check(boss_title != null and _approx(boss_title.scale.x, 1.0 / z2) and boss_title.get_theme_font_size("font_size") == roundi(13.0 * z2),
		"existing boss name redrawn at zoom %.2f" % z2)
	_check(bubble != null and _approx(bubble.scale.x, 1.0 / z2) and absf(bubble.custom_minimum_size.x * bubble.scale.x - bubble_width) < 0.5
		and bubble.get_theme_font_size("font_size") == roundi(18.0 * 0.6 * z2), "existing F bubble redrawn at zoom %.2f, same width on the map" % z2)
	_check(_stylebox_sizes(shared) == shared_before,
		"the shared theme stylebox keeps its borders and margins (%s, was %s)" % [str(_stylebox_sizes(shared)), str(shared_before)])

	# 8. Pictures and UI text at sizes that are not whole pixels (DEC-385)
	var smooth: ShaderMaterial = SmoothPixels.material()
	var shooter := game.get_node("Player")
	for part: String in ["_sprite", "_tool_sprite", "_offhand_sprite", "_fist_sprite"]:
		var picture := shooter.get(part) as CanvasItem
		_check(picture.material == smooth and picture.texture_filter == CanvasItem.TEXTURE_FILTER_LINEAR, "player %s has even pixel edges" % part)
	if is_instance_valid(enemy) and enemy.is_inside_tree():
		_check((enemy.get("_sprite") as CanvasItem).material == smooth, "monster has even pixel edges")
	var hud_root := game.get_node("HUD").get_child(0) as Control
	_check(hud_root.texture_filter == CanvasItem.TEXTURE_FILTER_LINEAR, "HUD text is smoothed, no lost strokes")

	await _resize(Vector2i(1280, 720))
	game.queue_free()
	await process_frame
	Saves.delete_save()
	print("verify_pixel_sharp: %d checks, %d failures" % [_checks, _failures])
	quit(1 if _failures > 0 else 0)
