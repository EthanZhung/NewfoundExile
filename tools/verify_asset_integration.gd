extends SceneTree

const Registry = preload("res://scripts/world_registry.gd")
const Saves = preload("res://scripts/save_manager.gd")

const DIRS8: Array[String] = ["s", "sw", "w", "nw", "n", "ne", "e", "se"]
const VILLAGE_KEYS: Array[String] = ["warrior", "ninja", "lancer", "mechanist", "druid", "mage"]
const PORTRAIT_KEYS: Array[String] = [
	"novice", "swordsman", "scout", "wind_mage",
	"warrior", "ninja", "lancer", "mechanist", "druid", "mage",
]
const SWORDSMAN_WEAPONS: Array[String] = [
	"class_sword", "copper_sword", "iron_sword", "scimitar", "battle_axe", "round_shield",
]

var checks := 0
var failures := 0

func _initialize() -> void:
	_run.call_deferred()

func _check(ok: bool, msg: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		printerr("[FAIL] ", msg)

func _has_visible_pixels(img: Image) -> bool:
	if img == null or img.get_width() <= 0 or img.get_height() <= 0:
		return false
	var step_x := maxi(1, img.get_width() / 32)
	var step_y := maxi(1, img.get_height() / 32)
	for y in range(0, img.get_height(), step_y):
		for x in range(0, img.get_width(), step_x):
			if img.get_pixel(x, y).a > 0.2:
				return true
	return false

func _expected_assets() -> Dictionary:
	var assets := {
		"origin_floor": Vector2i(32, 32),
		"origin_wall": Vector2i(32, 32),
		"origin_lantern": Vector2i(48, 56),
		"star_guide_npc": Vector2i(48, 56),
		"star_guide_portrait": Vector2i(96, 96),
		"star_ring_circle": Vector2i(96, 96),
		"tutorial_move_up": Vector2i(32, 32),
		"tutorial_move_left": Vector2i(32, 32),
		"tutorial_move_down": Vector2i(32, 32),
		"tutorial_move_right": Vector2i(32, 32),
		"village_mage_bridge_start": Vector2i(32, 32),
		"village_mage_bridge_middle": Vector2i(32, 32),
		"village_mage_bridge_end": Vector2i(32, 32),
		"class_sword": Vector2i(256, 256),
		"copper_sword": Vector2i(256, 256),
		"iron_sword": Vector2i(256, 256),
		"scimitar": Vector2i(256, 256),
		"battle_axe": Vector2i(256, 256),
		"round_shield": Vector2i(256, 256),
		"item_enhancement_stone": Vector2i(256, 256),
		"item_appraisal_magnifier": Vector2i(256, 256),
		"item_dungeon_atlas": Vector2i(256, 256),
	}
	for d: String in DIRS8:
		assets["origin_edge_" + d] = Vector2i(32, 32)
	for vk: String in VILLAGE_KEYS:
		assets["village_%s_floor" % vk] = Vector2i(32, 32)
		assets["village_%s_wall" % vk] = Vector2i(32, 32)
		for d: String in DIRS8:
			assets["village_%s_edge_%s" % [vk, d]] = Vector2i(32, 32)
		assets["instructor_%s" % vk] = Vector2i(48, 56)
		assets["village_%s_lantern" % vk] = Vector2i(48, 56)
		assets["village_%s_altar" % vk] = Vector2i(64, 64)
		assets["village_%s_merchant" % vk] = Vector2i(72, 72)
		assets["village_%s_landmark" % vk] = Vector2i(72, 88)
		assets["village_%s_return_portal" % vk] = Vector2i(64, 72)
		assets["village_%s_dungeon_portal" % vk] = Vector2i(64, 72)
	return assets

func _run() -> void:
	await process_frame
	Saves.save_path = "user://verify_asset_integration_%d.json" % Time.get_ticks_usec()
	var pixel_art := root.get_node_or_null("PixelArt")
	if pixel_art == null:
		printerr("[FAIL] PixelArt autoload missing")
		quit(1)
		return

	_verify_static_assets(pixel_art)
	_verify_novice_and_portraits(pixel_art)
	_verify_weapon_grips_and_combat(pixel_art)
	_verify_layouts_and_scenes()

	Saves.delete_save()
	print("VERIFY_ASSET_INTEGRATION %d checks, %d failures" % [checks, failures])
	quit(0 if failures == 0 else 1)

func _verify_static_assets(pixel_art: Node) -> void:
	var assets := _expected_assets()
	_check(assets.size() == 132, "Expected 129 map/tutorial/weapon + 3 V2 icon assets (got %d)" % assets.size())
	for key: String in assets:
		var expected_size: Vector2i = assets[key]
		var has_key: bool = pixel_art.call("has_asset_key", key)
		var tex := pixel_art.call("get_tex", key) as Texture2D
		var img := tex.get_image() if tex != null else null
		_check(has_key and tex != null and img != null and img.get_size() == expected_size and _has_visible_pixels(img),
			"Asset %s loads with size %s and visible pixels" % [key, expected_size])

func _verify_novice_and_portraits(pixel_art: Node) -> void:
	var male_sf := pixel_art.call("get_character_sprite_frames", "novice", "male", false) as SpriteFrames
	var female_sf := pixel_art.call("get_character_sprite_frames", "novice", "female", false) as SpriteFrames
	_check(male_sf != null and female_sf != null and male_sf != female_sf, "Novice male & female SpriteFrames load distinctly")
	var expected_anims: Array[String] = []
	for action: String in ["idle", "walk", "jump", "attack", "die"]:
		for d: String in DIRS8:
			expected_anims.append("%s_%s" % [action, d])
	var male_ok := male_sf != null and male_sf.get_animation_names().size() >= 40
	var female_ok := female_sf != null and female_sf.get_animation_names().size() >= 40
	for anim: String in expected_anims:
		male_ok = male_ok and male_sf.has_animation(anim) and male_sf.get_frame_count(anim) > 0
		female_ok = female_ok and female_sf.has_animation(anim) and female_sf.get_frame_count(anim) > 0
	_check(male_ok and female_ok, "Novice male & female SpriteFrames contain all 40 animations across 8 directions")

	for key: String in PORTRAIT_KEYS:
		var pm := pixel_art.call("get_character_portrait", key, "male") as Texture2D
		var pf := pixel_art.call("get_character_portrait", key, "female") as Texture2D
		_check(pm != null and pf != null and pm != pf
			and _has_visible_pixels(pm.get_image()) and _has_visible_pixels(pf.get_image()),
			"Gender-aware V2 portraits load for " + key)
	_check(pixel_art.call("get_character_portrait", "swordsman", "male") == pixel_art.call("get_character_portrait", "warrior", "male"),
		"Swordsman portrait maps to warrior V2 portrait")

func _verify_weapon_grips_and_combat(pixel_art: Node) -> void:
	for key: String in SWORDSMAN_WEAPONS:
		var grip: Dictionary = pixel_art.call("get_weapon_grip", key)
		_check(not grip.is_empty() and grip.has("grip_px") and grip.has("world_size_px"), "Weapon grip loaded for " + key)

	var game := (load("res://scenes/main.tscn") as PackedScene).instantiate()
	root.add_child(game)
	var player := game.get_node("Player")
	var hud := game.get_node("HUD")

	var before_sf: SpriteFrames = player._sprite.sprite_frames
	var before_portrait: Texture2D = hud._portrait_rect.texture
	player.toggle_gender()
	_check(player.gender == "female" and player._sprite.sprite_frames != before_sf and hud._portrait_rect.texture != before_portrait,
		"Novice toggle_gender() switches gender, SpriteFrames, and HUD portrait")

	for wid: String in ["copper_sword", "iron_sword", "scimitar", "battle_axe"]:
		player.slots[2] = {"id": wid, "count": 1}
		player.select_slot(2)
		var ts: Sprite2D = player._tool_sprite
		_check(ts.visible and ts.scale.x > 0.01 and ts.scale.x < 0.25
			and ts.offset != Vector2.ZERO and ts.position == Vector2.ZERO,
			"Held weapon %s scales via weapon_grips (<0.25) with non-zero grip offset" % wid)

	_check(not player.has_round_shield() and player.get_equipment_defense_bonus() == 0 and not player._offhand_sprite.visible,
		"Without round_shield: no offhand sprite and 0 equipment defense")
	_check(player.pickup_item("round_shield", 1), "Player can pick up round_shield")
	_check(player.has_round_shield() and player.get_equipment_defense_bonus() == 4
		and player._offhand_sprite.visible and player._offhand_sprite.scale.x < 0.25,
		"With round_shield: offhand sprite visible and +4 defense bonus")
	player.hp = 100
	player._invuln_timer = 0.0
	player.take_damage(10, Vector2.ZERO)
	_check(player.hp == 94, "round_shield mitigates 10 incoming damage to 6 (HP 100 -> 94)")
	player._invuln_timer = 0.0
	player.take_damage(2, Vector2.ZERO)
	_check(player.hp == 93, "round_shield damage mitigation enforces minimum 1 damage (HP 94 -> 93)")

	game.free()

func _verify_layouts_and_scenes() -> void:
	var game := (load("res://scenes/main.tscn") as PackedScene).instantiate()
	root.add_child(game)
	var world := game.get_node("World")
	var pixel_art := root.get_node("PixelArt")

	var layout_scenes: Array[String] = [Registry.SCENE_TUTORIAL]
	for v: Dictionary in Registry.VILLAGES:
		layout_scenes.append(str(v.scene_id))

	for scene_id: String in layout_scenes:
		var layout := Registry.get_map_layout(scene_id)
		_check(not layout.is_empty() and layout.walkable.size() > 0 and layout.boundary_tiles.size() > 0,
			"Layout JSON loaded for " + scene_id)
		_check(world.load_scene(scene_id), "World loads layout scene " + scene_id)
		_check(world.floor_layer.get_used_cells().size() == layout.walkable.size(),
			"Floor cell count matches layout.walkable for " + scene_id)
		_check(world.wall_layer.get_used_cells().size() == layout.boundary_tiles.size(),
			"Wall cell count matches layout.boundary_tiles for " + scene_id)

	# Verify Dungeon & Sky City keep legacy non-village sprites unchanged
	world.load_scene(Registry.SCENE_DUNGEON)
	var d_shop: Sprite2D = world.placed_props[world.CORE_TILE + world.SHOP_OFFSET].sprite
	var d_shrine: Sprite2D = world.placed_props[world.CORE_TILE + world.SHRINE_OFFSET].sprite
	_check(d_shop.texture == pixel_art.call("get_tex", "shop_npc") and d_shrine.texture == pixel_art.call("get_tex", "job_shrine"),
		"Dungeon keeps legacy shop_npc and job_shrine sprites")

	world.load_scene(Registry.SCENE_SKY_CITY)
	var s_shop: Sprite2D = world.placed_props[world.CORE_TILE + world.SHOP_OFFSET].sprite
	var s_shrine: Sprite2D = world.placed_props[world.CORE_TILE + world.SHRINE_OFFSET].sprite
	_check(s_shop.texture == pixel_art.call("get_tex", "shop_npc") and s_shrine.texture == pixel_art.call("get_tex", "job_shrine"),
		"Sky City keeps legacy shop_npc and job_shrine sprites")

	game.free()
