extends SceneTree
## Item 42 (Option C + NPC 1.2x player height): camera zoom (2.4 -> 2.8), portal scale / top clearance /
## inside+outside click_area boundaries, and all station NPCs scaled to ~1.2x player opaque height (~72 px).
## Merchants (DEC-351) are the exception: 1.0x, same 60 px opaque height as the player, feet on the player feet line.

const Registry = preload("res://scripts/world_registry.gd")
const Saves = preload("res://scripts/save_manager.gd")

const EXPECTED_ZOOM := 2.8
const EXPECTED_THEMED_SCALE := 1.30
const EXPECTED_CRYSTAL_SCALE := 1.35
const EXPECTED_PURPLE_CRYSTAL_SCALE := 1.45
const EXPECTED_TAG_SCALE := 0.60
const EXPECTED_PLAYER_SCALE := 0.84
const PLAYER_REF_HEIGHT_PX := 60.0
const PLAYER_FEET_Y := 7.0

var _checks := 0
var _failures := 0

func _initialize() -> void:
	create_timer(90.0).timeout.connect(func():
		printerr("[FAIL] verify_camera_portal_scale timed out")
		quit(1))
	_run.call_deferred()

func _check(ok: bool, context: String) -> void:
	_checks += 1
	if not ok:
		_failures += 1
		printerr("[FAIL] %s" % context)

func _approx(a: float, b: float, eps: float = 0.001) -> bool:
	return absf(a - b) <= eps

func _find_tag_pill(prop_node: Node) -> PanelContainer:
	for child: Node in prop_node.get_children():
		if child is PanelContainer:
			return child as PanelContainer
	return null

func _tex_used_rect(tex: Texture2D) -> Rect2i:
	var img := tex.get_image()
	if img.is_compressed():
		img = img.duplicate()
		img.decompress()
	return img.get_used_rect()

func _sprite_vertical_span(spr: Sprite2D, scale_y: float) -> Vector2:
	var tex := spr.texture
	var used := _tex_used_rect(tex)
	var half_h := float(tex.get_height()) * 0.5
	var top_y := spr.position.y + (float(used.position.y) - half_h) * scale_y
	var bot_y := spr.position.y + (float(used.end.y) - half_h) * scale_y
	return Vector2(top_y, bot_y)

func _pill_bottom_y(pill: PanelContainer) -> float:
	var raw_h := maxf(pill.custom_minimum_size.y, pill.get_combined_minimum_size().y)
	return pill.position.y + raw_h * pill.scale.y

func _verify_portal(world: Node2D, cell: Vector2i, expected_base_scale: float, label: String, check_pulse: bool = true, check_outside: bool = false) -> void:
	_check(world.placed_props.has(cell), "%s exists in placed_props" % label)
	if not world.placed_props.has(cell):
		return
	var data: Dictionary = world.placed_props[cell]
	var spr: Sprite2D = data.get("sprite", null) as Sprite2D
	_check(spr != null, "%s has Sprite2D" % label)
	if spr != null:
		_check(_approx(spr.scale.x, expected_base_scale) and _approx(spr.scale.y, expected_base_scale),
			"%s base scale is %.2f (got %s)" % [label, expected_base_scale, str(spr.scale)])
	var col: CollisionShape2D = data.get("collider", null) as CollisionShape2D
	_check(col != null and col.shape is RectangleShape2D, "%s has RectangleShape2D collider" % label)
	if col != null and col.shape is RectangleShape2D:
		var rsize: Vector2 = (col.shape as RectangleShape2D).size
		_check(rsize == Vector2(24, 20), "%s collider stays 24x20 (got %s)" % [label, str(rsize)])

	var prop_node: Node2D = data.get("node", null) as Node2D
	var pill := _find_tag_pill(prop_node) if prop_node != null else null
	_check(pill != null, "%s has tag_pill PanelContainer" % label)
	if pill != null:
		_check(_approx(pill.scale.x, EXPECTED_TAG_SCALE) and _approx(pill.scale.y, EXPECTED_TAG_SCALE),
			"%s tag_pill scale is %.2f (got %s)" % [label, EXPECTED_TAG_SCALE, str(pill.scale)])
		_check(_approx(pill.position.x, -60.0),
			"%s tag_pill centered at x=-60 (got %.2f)" % [label, pill.position.x])

	# Verify tag_pill stays strictly above sprite opaque top even at +6% peak pulse
	if spr != null and pill != null:
		var peak_span := _sprite_vertical_span(spr, expected_base_scale * 1.06)
		var pill_bot := _pill_bottom_y(pill)
		_check(pill_bot <= peak_span.x,
			"%s tag_pill bottom (%.1f) clears peak-pulse top (%.1f)" % [label, pill_bot, peak_span.x])

	_check(data.has("click_area") and (data["click_area"] as Rect2).has_area(), "%s has non-empty click_area" % label)
	if spr != null:
		var hit_spr: Dictionary = world.find_clickable_npc_at(spr.global_position)
		_check(hit_spr.get("cell", Vector2i(-999, -999)) == cell,
			"%s clicking sprite center hits portal (got %s)" % [label, str(hit_spr)])
	if pill != null and prop_node != null:
		var pill_center := prop_node.global_position + pill.position + Vector2(60.0, 9.0)
		var hit_tag: Dictionary = world.find_clickable_npc_at(pill_center)
		_check(hit_tag.get("cell", Vector2i(-999, -999)) == cell,
			"%s clicking tag_pill center hits portal (got %s)" % [label, str(hit_tag)])

	# Inside / outside click_area boundary verification (open ground around portal)
	if check_outside and data.has("click_area"):
		var area: Rect2 = data["click_area"]
		var in_top_left := area.position + Vector2(2.0, 2.0)
		var in_bot_right := area.end - Vector2(2.0, 2.0)
		_check(world.find_clickable_npc_at(in_top_left).get("cell", Vector2i(-999, -999)) == cell,
			"%s inside click_area top-left hits portal" % label)
		_check(world.find_clickable_npc_at(in_bot_right).get("cell", Vector2i(-999, -999)) == cell,
			"%s inside click_area bottom-right hits portal" % label)
		# Points safely outside click_area and >34px click_radius from cell/sprite center
		var out_pts: Array[Vector2] = [
			Vector2(area.position.x - 10.0, area.get_center().y),
			Vector2(area.end.x + 10.0, area.get_center().y),
			Vector2(area.get_center().x, area.position.y - 10.0),
			Vector2(area.get_center().x, area.end.y + 24.0),
		]
		for pt: Vector2 in out_pts:
			var miss: Dictionary = world.find_clickable_npc_at(pt)
			_check(miss.is_empty(), "%s outside click_area %s returns empty (got %s)" % [label, str(pt), str(miss)])

	# Step pulse animation across multiple phases to verify it oscillates around expected_base_scale
	if check_pulse and spr != null:
		var min_s := expected_base_scale * 0.94 - 0.002
		var max_s := expected_base_scale * 1.06 + 0.002
		var all_in_band := true
		for step in range(8):
			world._process(0.25)
			if spr.scale.x < min_s or spr.scale.x > max_s or spr.scale.y < min_s or spr.scale.y > max_s:
				all_in_band = false
				break
		_check(all_in_band, "%s pulse stays within %.2f +-6%% (last=%s)" % [label, expected_base_scale, str(spr.scale)])

func _verify_npc(world: Node2D, cell: Vector2i, expected_collider: Vector2, min_h: float, max_h: float, label: String) -> void:
	_check(world.placed_props.has(cell), "%s exists in placed_props" % label)
	if not world.placed_props.has(cell):
		return
	var data: Dictionary = world.placed_props[cell]
	var spr: Sprite2D = data.get("sprite", null) as Sprite2D
	var prop_node: Node2D = data.get("node", null) as Node2D
	var pill := _find_tag_pill(prop_node) if prop_node != null else null
	_check(spr != null and pill != null, "%s has sprite and tag_pill" % label)
	if spr == null or pill == null:
		return

	var span := _sprite_vertical_span(spr, spr.scale.y)
	var world_h := span.y - span.x
	_check(world_h >= min_h and world_h <= max_h,
		"%s opaque height %.1f px (~%.2fx player) in [%.1f, %.1f]" % [label, world_h, world_h / PLAYER_REF_HEIGHT_PX, min_h, max_h])
	_check(span.y >= 3.0 and span.y <= 16.0,
		"%s feet grounded at y=%.1f in [3, 16]" % [label, span.y])

	var pill_bot := _pill_bottom_y(pill)
	_check(pill_bot <= span.x - 1.0,
		"%s tag_pill bottom (%.1f) strictly above sprite top (%.1f)" % [label, pill_bot, span.x])

	var col: CollisionShape2D = data.get("collider", null) as CollisionShape2D
	_check(col != null and col.shape is RectangleShape2D and (col.shape as RectangleShape2D).size == expected_collider,
		"%s collider stays %s" % [label, str(expected_collider)])

	_check(data.has("click_area") and (data["click_area"] as Rect2).has_area(), "%s has click_area" % label)
	var hit_spr: Dictionary = world.find_clickable_npc_at(spr.global_position)
	_check(hit_spr.get("cell", Vector2i(-999, -999)) == cell,
		"%s clicking sprite center hits NPC (got %s)" % [label, str(hit_spr)])
	var pill_w := maxf(pill.custom_minimum_size.x, pill.get_combined_minimum_size().x) * pill.scale.x
	var pill_h := maxf(pill.custom_minimum_size.y, pill.get_combined_minimum_size().y) * pill.scale.y
	var pill_center := prop_node.global_position + pill.position + Vector2(pill_w * 0.5, pill_h * 0.5)
	var hit_tag: Dictionary = world.find_clickable_npc_at(pill_center)
	_check(hit_tag.get("cell", Vector2i(-999, -999)) == cell,
		"%s clicking tag center hits NPC (got %s)" % [label, str(hit_tag)])

func _verify_merchant(world: Node2D, cell: Vector2i, label: String) -> void:
	_verify_npc(world, cell, Vector2(24, 20), PLAYER_REF_HEIGHT_PX, PLAYER_REF_HEIGHT_PX, label)
	var spr := (world.placed_props.get(cell, {}) as Dictionary).get("sprite", null) as Sprite2D
	if spr == null:
		return
	_check(_approx(spr.scale.x, 1.0) and _approx(spr.scale.y, 1.0), "%s sprite scale is 1.0 (got %s)" % [label, str(spr.scale)])
	_check(spr.texture.get_size() == Vector2(64, 72), "%s texture is 64x72 (got %s)" % [label, str(spr.texture.get_size())])
	_check(_approx(_sprite_vertical_span(spr, 1.0).y, PLAYER_FEET_Y), "%s anchor (32, 66) sits on the player feet line" % label)

func _run() -> void:
	Saves.save_path = "user://verify_camera_portal_scale_%d.json" % Time.get_ticks_usec()
	Saves.account_path = "user://verify_camera_portal_scale_acc_%d.json" % Time.get_ticks_usec()

	# 1. Camera zoom constants and scene/fallback setup
	var hit_numbers_script: GDScript = load("res://scripts/combat/hit_numbers.gd")
	var wild_enemy_script: GDScript = load("res://scripts/enemies/wild_enemy.gd")
	var enemy_data_script: GDScript = load("res://scripts/enemies/enemy_data.gd")
	var skill_data_script: GDScript = load("res://scripts/skills/skill_data.gd")
	var player_script: GDScript = load("res://scripts/player.gd")
	_check(_approx(float(hit_numbers_script.get_script_constant_map().get("DRAW_ZOOM", 0.0)), EXPECTED_ZOOM), "HitNumbers.DRAW_ZOOM == 2.8")
	_check(_approx(float(wild_enemy_script.get_script_constant_map().get("LABEL_ZOOM", 0.0)), EXPECTED_ZOOM), "WildEnemy.LABEL_ZOOM == 2.8")

	var game: Node2D = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	root.add_child(game)
	var world: Node2D = game.get_node("World")
	var player: CharacterBody2D = game.get_node("Player")
	await process_frame

	var cam: Camera2D = player.get_node_or_null("Camera2D") as Camera2D
	_check(cam != null and _approx(cam.zoom.x, EXPECTED_ZOOM) and _approx(cam.zoom.y, EXPECTED_ZOOM),
		"Player scene Camera2D.zoom is 2.8 (got %s)" % str(cam.zoom if cam != null else Vector2.ZERO))

	var fallback_player: CharacterBody2D = player_script.new()
	root.add_child(fallback_player)
	var fb_cam: Camera2D = fallback_player.get_node_or_null("Camera2D") as Camera2D
	_check(fb_cam != null and _approx(fb_cam.zoom.x, EXPECTED_ZOOM) and _approx(fb_cam.zoom.y, EXPECTED_ZOOM),
		"Player fallback Camera2D.zoom is 2.8 (got %s)" % str(fb_cam.zoom if fb_cam != null else Vector2.ZERO))
	fallback_player.free()

	# 2. Star Ring Origin: guide NPC + city portal
	world.load_scene(Registry.SCENE_TUTORIAL)
	_verify_npc(world, world.get_scene_landmark_cell("guide"), Vector2(24, 17), 70.0, 77.0, "star_ring_origin guide NPC")
	_verify_portal(world, world.get_scene_landmark_cell("city"), EXPECTED_THEMED_SCALE, "star_ring_origin city portal", true, true)

	# 3. All 6 villages: every instructor + merchant + themed portals (incl. peak-pulse top clearance)
	for vmeta: Dictionary in Registry.VILLAGES:
		var sid: String = str(vmeta.scene_id)
		world.load_scene(sid)
		_verify_npc(world, world.get_scene_landmark_cell("instructor"), Vector2(24, 17), 70.0, 77.0, "%s instructor NPC" % sid)
		_verify_merchant(world, world.get_scene_landmark_cell("merchant"), "%s merchant" % sid)
		_verify_portal(world, world.get_scene_landmark_cell("dungeon"), EXPECTED_THEMED_SCALE, "%s dungeon portal" % sid, false, false)
		_verify_portal(world, world.get_scene_landmark_cell("return"), EXPECTED_THEMED_SCALE, "%s return portal" % sid, false, false)
		_verify_portal(world, world.get_scene_landmark_cell("city"), EXPECTED_THEMED_SCALE, "%s city portal" % sid, sid == "village_warrior", false)

	# 4. Wild map portal + inside/outside click_area boundary test in open space
	world.load_scene("wild_red_rock_1")
	_verify_portal(world, world.get_scene_landmark_cell("return"), EXPECTED_THEMED_SCALE, "wild_red_rock_1 return portal", true, true)

	# 5. Star Ring City: hub portal tags + origin portal + stash & supply merchant NPCs
	world.load_scene(Registry.SCENE_HUB)
	_verify_portal(world, world.get_scene_landmark_cell("origin"), EXPECTED_THEMED_SCALE, "star_ring_city origin portal", true, false)
	var atlas_cell: Vector2i = world.get_scene_landmark_cell("atlas")
	var atlas_pill := _find_tag_pill(world.placed_props[atlas_cell].node as Node)
	_check(atlas_pill != null and _approx(atlas_pill.scale.x, EXPECTED_TAG_SCALE) and _approx(atlas_pill.position.x, -60.0),
		"Star Ring City atlas_portal tag uses scale 0.60 and x=-60")
	_verify_npc(world, world.get_scene_landmark_cell("stash"), Vector2(24, 17), 70.0, 77.0, "star_ring_city stash NPC")
	_verify_merchant(world, world.get_scene_landmark_cell("merchant"), "star_ring_city supply merchant NPC")
	var stash_pill := _find_tag_pill(world.placed_props[world.get_scene_landmark_cell("stash")].node as Node)
	_check(stash_pill != null and _approx(stash_pill.scale.x, 0.52), "Star Ring City stash_npc tag scale stays 0.52")

	# 6. Dungeon & Sky City: crystal return portals + travel_npc + procedural shop_npc
	_check(_approx(float(world.PORTAL_PURPLE_CRYSTAL_SCALE), EXPECTED_PURPLE_CRYSTAL_SCALE),
		"world.PORTAL_PURPLE_CRYSTAL_SCALE == 1.45")
	world.load_scene(Registry.SCENE_DUNGEON)
	_verify_portal(world, world.CORE_TILE + world.RETURN_PORTAL_OFFSET, EXPECTED_CRYSTAL_SCALE, "dungeon return portal", true, false)
	_verify_npc(world, world.CORE_TILE + world.TRAVEL_NPC_OFFSET, Vector2(24, 17), 70.0, 77.0, "dungeon travel_npc")
	_verify_merchant(world, world.CORE_TILE + world.SHOP_OFFSET, "dungeon shop_npc")

	world.load_scene(Registry.SCENE_SKY_CITY)
	_verify_portal(world, world.CORE_TILE + world.RETURN_PORTAL_OFFSET, EXPECTED_CRYSTAL_SCALE, "sky_city return portal", true, false)
	_verify_npc(world, world.CORE_TILE + world.SKY_TRAVEL_NPC_OFFSET, Vector2(24, 17), 70.0, 77.0, "sky_city travel_npc")
	_verify_merchant(world, world.CORE_TILE + world.SHOP_OFFSET, "sky_city shop_npc")

	# 7. Non-regression: player sprite_scale, bot companions, enemy sprite_scale, skill radius untouched
	var player_spr: AnimatedSprite2D = player.get_node_or_null("Sprite") as AnimatedSprite2D
	_check(player_spr != null and _approx(player_spr.scale.x, EXPECTED_PLAYER_SCALE) and _approx(player_spr.scale.y, EXPECTED_PLAYER_SCALE),
		"Player Sprite scale stays 0.84")
	var pixel_art: Node = root.get_node("PixelArt")
	var all_jobs_084 := true
	for job_id: String in pixel_art.get_character_jobs():
		var s: Vector2 = pixel_art.get_character_meta(job_id).get("sprite_scale", Vector2.ZERO)
		if not (_approx(s.x, EXPECTED_PLAYER_SCALE) and _approx(s.y, EXPECTED_PLAYER_SCALE)):
			all_jobs_084 = false
			break
	_check(all_jobs_084, "All PixelArt.CHARACTER_JOBS sprite_scale stay 0.84 (player & bot companions untouched)")
	enemy_data_script.call("clip", "masked_swordsman")
	_check(_approx(float(enemy_data_script.call("sprite_scale")), EXPECTED_PLAYER_SCALE), "EnemyData.sprite_scale() stays 0.84")
	_check(_approx(float((skill_data_script.call("get_skill", "SK-WAR-02") as Dictionary).get("radius_px", 0.0)), 145.0),
		"SK-WAR-02 sweep radius_px stays 145.0")

	game.free()
	Saves.delete_save()
	Saves.delete_account_save()
	print("VERIFY_CAMERA_PORTAL_SCALE %d checks, %d failures" % [_checks, _failures])
	quit(0 if _failures == 0 else 1)
