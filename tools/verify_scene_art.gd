extends SceneTree
## ART-BG-01 / ART-UI-01: painted surroundings of the star ring field and the six villages, and
## the quality frames and badges on equipment icons.
##   godot --headless --path . --script res://tools/verify_scene_art.gd

const Saves = preload("res://scripts/save_manager.gd")
const Registry = preload("res://scripts/world_registry.gd")
const EquipmentInstance = preload("res://scripts/equipment/equipment_instance.gd")
const CANVAS := Vector2(2304, 1408)
const RARITIES: Array[String] = ["common", "uncommon", "rare", "epic", "unique", "legendary", "ancient"]

var _checks := 0
var _failures := 0
var world: Node2D
var player: CharacterBody2D
var hud: CanvasLayer

func _initialize() -> void:
	_run.call_deferred()
	create_timer(120.0).timeout.connect(func():
		printerr("[FAIL] scene art verification timed out")
		quit(1)
	)

func _check(ok: bool, context: String) -> void:
	_checks += 1
	if ok:
		print("  ok  %s" % context)
	else:
		_failures += 1
		printerr("[FAIL] %s" % context)

func _run() -> void:
	# This check measures the normal pictures; verify_hd_character compares the 2x ones with them (DEC-392).
	root.get_node("PixelArt").hd_art = {"characters": false, "monsters": false, "maps": false, "effects": false}
	Saves.save_path = "user://verify_scene_art_%d.json" % Time.get_ticks_usec()
	var game := (load("res://scenes/main.tscn") as PackedScene).instantiate()
	root.add_child(game)
	world = game.get_node("World")
	player = game.get_node("Player")
	hud = game.get_node("HUD")
	await create_timer(0.3).timeout
	var scenes: Array[String] = [Registry.SCENE_TUTORIAL]
	for meta: Dictionary in Registry.VILLAGES:
		scenes.append(str(meta.scene_id))
	for scene_id in scenes:
		game.call("switch_scene", scene_id)
		await _check_scene(scene_id)
	game.call("switch_scene", Registry.SCENE_DUNGEON)
	await process_frame
	_check(world.backdrop_container.get_node_or_null("SceneBackdrop") == null and world.props_container.get_node_or_null("SceneTrim") == null
		and world._tall_parts.is_empty(), "the painting is removed when leaving for the dungeon")
	_check_rarity_art()
	game.free()
	Saves.delete_save()
	print("VERIFY_SCENE_ART %d checks, %d failures" % [_checks, _failures])
	quit(0 if _failures == 0 else 1)

func _check_scene(scene_id: String) -> void:
	var ground: Rect2 = world.get_ground_rect()
	var back := world.backdrop_container.get_node_or_null("SceneBackdrop") as Sprite2D
	var trim := world.props_container.get_node_or_null("SceneTrim") as Sprite2D
	_check(back != null and trim != null, "%s has its painting" % scene_id)
	if back == null or trim == null:
		return
	_check(ground.size == CANVAS and ground.position == world.tile_to_world(world.CORE_TILE) - Vector2(1168, 688), "%s canvas placement" % scene_id)
	for spr: Sprite2D in [back, trim]:
		_check(spr.texture.get_size() == CANVAS and spr.global_position == ground.position and spr.scale == Vector2.ONE,
			"%s %s 1:1 on the canvas" % [scene_id, spr.name])
	_check(world.backdrop_container.z_index < world.floor_layer.z_index and world.props_container.z_index > world.wall_layer.z_index
		and trim.get_index() == 0, "%s layer order: painting, tiles, trim, props" % scene_id)
	# The trim softens the rim; cells with open floor all around them stay free.
	var trim_img := trim.texture.get_image()
	if trim_img.is_compressed():
		trim_img.decompress()
	var covered := 0
	var walkable: Array = Registry.get_map_layout(scene_id).get("walkable", [])
	for offset: Vector2i in walkable:
		var inner := true
		for y in range(-1, 2):
			for x in range(-1, 2):
				inner = inner and offset + Vector2i(x, y) in walkable
		if not inner:
			continue
		var px := Vector2i(world.tile_to_world(world.CORE_TILE + offset) - ground.position)
		if trim_img.get_pixelv(px).a > 0.5:
			covered += 1
	_check(covered == 0, "%s trim leaves the inner walkable cells free (%d covered)" % [scene_id, covered])
	var view := Vector2(root.get_visible_rect().size) / (player.get_node("Camera2D") as Camera2D).zoom
	_check(ground.size.x > view.x and ground.size.y > view.y and (player.get_node("Camera2D") as Camera2D).limit_left == int(ground.position.x),
		"%s camera stays inside the painting" % scene_id)
	_check(world._tall_parts.size() == (Registry.get_map_layout(scene_id).get("overlays", []) as Array).size() and not world._tall_parts.is_empty(),
		"%s foreground pieces" % scene_id)
	for part: Dictionary in world._tall_parts:
		var spr := part.node as Sprite2D
		player.global_position = Vector2(spr.position.x + 8, float(part.foot_y) - 4.0)
		world._update_tall_parts()
		var shown := spr.visible
		player.global_position.y = float(part.foot_y) + 4.0
		world._update_tall_parts()
		_check(shown and not spr.visible, "%s foreground covers only a player behind it" % scene_id)
	player.teleport_to(world.get_spawn_world_pos())
	await physics_frame

func _check_rarity_art() -> void:
	var icon: TextureRect = hud._bag_icons[9]
	var pixel_art := root.get_node("PixelArt")
	var frames := {}
	for rarity in RARITIES:
		player.slots[9] = {"id": "weapon_warrior_greatsword", "count": 1, "instance_id": "t", "slot": "weapon", "rarity": rarity, "level": 1}
		hud.call("_refresh_all")
		var frame := icon.get_node_or_null("Rarity_frame") as TextureRect
		var badge := icon.get_node_or_null("Rarity_badge") as TextureRect
		_check(frame != null and badge != null and frame.visible and badge.visible
			and frame.texture == pixel_art.get_tex("rarity_frame_" + rarity) and badge.texture == pixel_art.get_tex("rarity_badge_" + rarity)
			and frame.texture.get_width() == 64 and badge.texture.get_width() == 32,
			"%s equipment shows its quality frame and badge" % rarity)
		if frame != null:
			frames[frame.texture] = true
	_check(frames.size() == RARITIES.size(), "seven different frames")
	player.slots[9] = {"id": "hp_potion", "count": 3}
	hud.call("_refresh_all")
	_check(not (icon.get_node("Rarity_frame") as TextureRect).visible, "a potion has no quality frame")
	player.slots[9] = {}
	hud.call("_refresh_all")
	_check(not (icon.get_node("Rarity_badge") as TextureRect).visible, "an empty slot has no quality badge")
