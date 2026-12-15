extends SceneTree
## Item 42 (Option C): camera zoom (2.4 -> 2.8) and portal scale / centered tag / click_area checks.

const Registry = preload("res://scripts/world_registry.gd")
const Saves = preload("res://scripts/save_manager.gd")

const EXPECTED_ZOOM := 2.8
const EXPECTED_THEMED_SCALE := 1.30
const EXPECTED_CRYSTAL_SCALE := 1.35
const EXPECTED_PURPLE_CRYSTAL_SCALE := 1.45
const EXPECTED_TAG_SCALE := 0.60
const EXPECTED_PLAYER_SCALE := 0.84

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

func _verify_portal(world: Node2D, cell: Vector2i, expected_base_scale: float, label: String, check_pulse: bool = true) -> void:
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

	# Dynamic fallback Camera2D when instantiated via script without Camera2D child
	var fallback_player: CharacterBody2D = player_script.new()
	root.add_child(fallback_player)
	var fb_cam: Camera2D = fallback_player.get_node_or_null("Camera2D") as Camera2D
	_check(fb_cam != null and _approx(fb_cam.zoom.x, EXPECTED_ZOOM) and _approx(fb_cam.zoom.y, EXPECTED_ZOOM),
		"Player fallback Camera2D.zoom is 2.8 (got %s)" % str(fb_cam.zoom if fb_cam != null else Vector2.ZERO))
	fallback_player.free()

	# 2. Themed portal in village_warrior + NPC untouched
	world.load_scene("village_warrior")
	var v_dungeon: Vector2i = world.get_scene_landmark_cell("dungeon")
	var v_return: Vector2i = world.get_scene_landmark_cell("return")
	_verify_portal(world, v_dungeon, EXPECTED_THEMED_SCALE, "village_warrior dungeon portal", false)
	_verify_portal(world, v_return, EXPECTED_THEMED_SCALE, "village_warrior return portal", true)
	var instr_cell: Vector2i = world.get_scene_landmark_cell("instructor")
	var instr_spr: Sprite2D = world.placed_props[instr_cell].sprite as Sprite2D
	_check(instr_spr != null and instr_spr.scale == Vector2.ONE, "Village instructor NPC scale stays 1.0")

	# 3. Themed portal in wild map
	world.load_scene("wild_red_rock_1")
	_verify_portal(world, world.get_scene_landmark_cell("return"), EXPECTED_THEMED_SCALE, "wild_red_rock_1 return portal")

	# 4. Star Ring City hub portal tags + origin sprite portal + stash NPC tag stays 0.52
	world.load_scene(Registry.SCENE_HUB)
	_verify_portal(world, world.get_scene_landmark_cell("origin"), EXPECTED_THEMED_SCALE, "star_ring_city origin portal")
	var atlas_cell: Vector2i = world.get_scene_landmark_cell("atlas")
	var atlas_pill := _find_tag_pill(world.placed_props[atlas_cell].node as Node)
	_check(atlas_pill != null and _approx(atlas_pill.scale.x, EXPECTED_TAG_SCALE) and _approx(atlas_pill.position.x, -60.0),
		"Star Ring City atlas_portal tag uses scale 0.60 and x=-60")
	var stash_cell: Vector2i = world.get_scene_landmark_cell("stash")
	var stash_pill := _find_tag_pill(world.placed_props[stash_cell].node as Node)
	_check(stash_pill != null and _approx(stash_pill.scale.x, 0.52),
		"Star Ring City stash_npc tag stays 0.52")

	# 5. Crystal return portals in Dungeon and Sky City
	_check(_approx(float(world.PORTAL_PURPLE_CRYSTAL_SCALE), EXPECTED_PURPLE_CRYSTAL_SCALE),
		"world.PORTAL_PURPLE_CRYSTAL_SCALE == 1.45")
	world.load_scene(Registry.SCENE_DUNGEON)
	_verify_portal(world, world.CORE_TILE + world.RETURN_PORTAL_OFFSET, EXPECTED_CRYSTAL_SCALE, "dungeon return portal")
	world.load_scene(Registry.SCENE_SKY_CITY)
	_verify_portal(world, world.CORE_TILE + world.RETURN_PORTAL_OFFSET, EXPECTED_CRYSTAL_SCALE, "sky_city return portal")

	# 6. Non-regression: player sprite_scale, enemy sprite_scale, skill radius untouched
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
	_check(all_jobs_084, "All PixelArt.CHARACTER_JOBS sprite_scale stay 0.84")
	enemy_data_script.call("clip", "masked_swordsman")
	_check(_approx(float(enemy_data_script.call("sprite_scale")), EXPECTED_PLAYER_SCALE), "EnemyData.sprite_scale() stays 0.84")
	_check(_approx(float((skill_data_script.call("get_skill", "SK-WAR-02") as Dictionary).get("radius_px", 0.0)), 145.0),
		"SK-WAR-02 sweep radius_px stays 145.0")

	game.free()
	Saves.delete_save()
	Saves.delete_account_save()
	print("VERIFY_CAMERA_PORTAL_SCALE %d checks, %d failures" % [_checks, _failures])
	quit(0 if _failures == 0 else 1)
