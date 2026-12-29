extends SceneTree

const Registry = preload("res://scripts/world_registry.gd")
const Saves = preload("res://scripts/save_manager.gd")
const WeaponHoldStylesScript = preload("res://scripts/equipment/weapon_hold_styles.gd")

const DIRS8: Array[String] = ["s", "sw", "w", "nw", "n", "ne", "e", "se"]
const VILLAGE_KEYS: Array[String] = ["warrior", "ninja", "lancer", "mechanist", "druid", "mage"]
const PORTRAIT_KEYS: Array[String] = [
	"novice", "swordsman", "scout", "wind_mage",
	"warrior", "ninja", "lancer", "mechanist", "druid", "mage",
]
const SWORDSMAN_WEAPONS: Array[String] = [
	"class_sword", "copper_sword", "iron_sword", "scimitar", "battle_axe", "round_shield",
]
const V2_WEAPONS: Array[String] = [
	"weapon_warrior_greatsword", "weapon_warrior_greataxe", "weapon_warrior_warhammer",
	"weapon_ninja_dagger", "weapon_ninja_shuriken",
	"weapon_lancer_lance", "weapon_lancer_spear",
	"weapon_mechanist_pistol", "weapon_mechanist_cannon", "weapon_mechanist_smg",
	"weapon_druid_wand", "weapon_druid_staff",
	"weapon_mage_grimoire", "weapon_mage_orb",
]
const V2_EQUIP_SLOT_ICONS: Array[String] = [
	"equip_slot_armor", "equip_slot_pants", "equip_slot_boots",
	"equip_slot_gloves", "equip_slot_earring", "equip_slot_ring",
]
const V2_BASE_ITEM_ICONS: Array[String] = [
	"item_gold_coin", "item_hp_potion", "item_high_potion", "item_berry",
	"item_reforge_stone", "item_slime_gel", "item_slime_core", "item_core_shard",
]
const V2_SKILL_IDS: Array[String] = [
	"SK-WAR-01", "SK-WAR-02", "SK-WAR-03", "SK-WAR-04",
	"SK-NIN-01", "SK-NIN-02", "SK-NIN-03", "SK-NIN-04",
	"SK-LAN-01", "SK-LAN-02", "SK-LAN-03", "SK-LAN-04",
	"SK-MEC-01", "SK-MEC-02", "SK-MEC-03", "SK-MEC-04",
	"SK-DRU-01", "SK-DRU-02", "SK-DRU-03", "SK-DRU-04", "SK-DRU-05",
	"SK-MAG-01", "SK-MAG-02", "SK-MAG-03", "SK-MAG-04", "SK-MAG-05",
]
const V2_SUMMON_IDS: Array[String] = ["mechanist_bot", "druid_archangel"]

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
	for wk: String in V2_WEAPONS:
		assets[wk] = Vector2i(256, 256)
	for ek: String in V2_EQUIP_SLOT_ICONS:
		assets[ek] = Vector2i(256, 256)
	for ik: String in V2_BASE_ITEM_ICONS:
		assets[ik] = Vector2i(256, 256)
	for sid: String in V2_SKILL_IDS:
		assets["skill_" + sid.to_lower().replace("-", "_")] = Vector2i(256, 256)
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
		assets["village_%s_merchant" % vk] = Vector2i(64, 72)
		assets["village_%s_landmark" % vk] = Vector2i(72, 88)
		assets["village_%s_return_portal" % vk] = Vector2i(64, 72)
		assets["village_%s_dungeon_portal" % vk] = Vector2i(64, 72)
	return assets

func _run() -> void:
	# This check measures the normal pictures; verify_hd_character compares the 2x ones with them (DEC-392).
	root.get_node("PixelArt").hd_art = {"characters": false, "monsters": false, "maps": false, "effects": false}
	await process_frame
	Saves.save_path = "user://verify_asset_integration_%d.json" % Time.get_ticks_usec()
	var pixel_art := root.get_node_or_null("PixelArt")
	if pixel_art == null:
		printerr("[FAIL] PixelArt autoload missing")
		quit(1)
		return

	_verify_static_assets(pixel_art)
	_verify_hd_item_icons(pixel_art)
	_verify_instructor_alpha()
	_verify_novice_and_portraits(pixel_art)
	_verify_skills_and_summons(pixel_art)
	_verify_weapon_grips_and_combat(pixel_art)
	_verify_layouts_and_scenes()

	Saves.delete_save()
	print("VERIFY_ASSET_INTEGRATION %d checks, %d failures" % [checks, failures])
	quit(0 if failures == 0 else 1)

func _verify_static_assets(pixel_art: Node) -> void:
	var assets := _expected_assets()
	_check(assets.size() == 186, "Expected 186 static assets including V2 Batch 1 & 2 and HD item icons (got %d)" % assets.size())
	for key: String in assets:
		var expected_size: Vector2i = assets[key]
		var has_key: bool = pixel_art.call("has_asset_key", key)
		var tex := pixel_art.call("get_tex", key) as Texture2D
		var img := tex.get_image() if tex != null else null
		_check(has_key and tex != null and img != null and img.get_size() == expected_size and _has_visible_pixels(img),
			"Asset %s loads with size %s and visible pixels" % [key, expected_size])

## ART-ITEM-HD-01 (DEC-422, A-272): all 11 small item icons ship 2x 512x512 HD textures in
## assets/hd/icons/v2/*.res that report 256x256 logical size when hd_art.maps is on.
func _verify_hd_item_icons(pixel_art: Node) -> void:
	var prev_hd: Dictionary = pixel_art.hd_art.duplicate()
	pixel_art.hd_art = {"characters": false, "monsters": false, "maps": true, "effects": false}
	pixel_art._sharp_cache.clear()
	var hd_keys: Array[String] = [
		"item_enhancement_stone", "item_reforge_stone", "item_appraisal_magnifier",
		"item_dungeon_atlas", "item_gold_coin", "item_hp_potion", "item_high_potion",
		"item_berry", "item_slime_gel", "item_slime_core", "item_core_shard",
	]
	for key: String in hd_keys:
		var tex := pixel_art.call("get_tex", key) as Texture2D
		var img := tex.get_image() if tex != null else null
		_check(tex != null and img != null and tex.get_size() == Vector2(256, 256)
			and img.get_size() == Vector2i(512, 512) and _has_visible_pixels(img),
			"HD item icon %s loads 512x512 pixels at 256x256 logical size" % key)
	pixel_art.hd_art = prev_hd
	pixel_art._sharp_cache.clear()

# DEC-352: instructors are hard-edged (alpha 0 or 255 only) and stand on the same foot line (bottom edge y=54).
func _verify_instructor_alpha() -> void:
	for vk: String in VILLAGE_KEYS:
		var path := "res://assets/villages/props/instructor_%s.png" % vk
		var img := Image.load_from_file(ProjectSettings.globalize_path(path))
		if img == null:
			_check(false, "Instructor %s source PNG loads" % vk)
			continue
		img.convert(Image.FORMAT_RGBA8)
		var semi := 0
		var bottom_edge := 0
		for y in img.get_height():
			for x in img.get_width():
				var a8 := img.get_pixel(x, y).a8
				if a8 > 0 and a8 < 255:
					semi += 1
				if a8 > 0:
					bottom_edge = y + 1
		_check(img.get_size() == Vector2i(48, 56), "Instructor %s is 48x56 (got %s)" % [vk, img.get_size()])
		_check(semi == 0, "Instructor %s has no semi-transparent pixels (got %d)" % [vk, semi])
		_check(bottom_edge == 54, "Instructor %s foot bottom edge is y=54 (got %d)" % [vk, bottom_edge])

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

func _verify_skills_and_summons(pixel_art: Node) -> void:
	for sid: String in V2_SKILL_IDS:
		var tex := pixel_art.call("get_skill_icon", sid) as Texture2D
		var img := tex.get_image() if tex != null else null
		_check(tex != null and img != null and img.get_size() == Vector2i(256, 256) and _has_visible_pixels(img),
			"Skill icon loads for " + sid)
	for summon_id: String in V2_SUMMON_IDS:
		var sf := pixel_art.call("get_summon_sprite_frames", summon_id) as SpriteFrames
		var ok := sf != null and sf.get_animation_names().size() == 8
		for act: String in ["idle", "attack"]:
			for d: String in ["s", "e", "n", "w"]:
				var anim := "%s_%s" % [act, d]
				if not (ok and sf.has_animation(anim) and sf.get_frame_count(anim) == 1):
					ok = false
					continue
				var ft: Texture2D = sf.get_frame_texture(anim, 0)
				var fimg := ft.get_image() if ft != null else null
				if fimg == null or fimg.get_size() != Vector2i(64, 64) or not _has_visible_pixels(fimg):
					ok = false
		_check(ok, "Summon SpriteFrames load 8 directional animations (64x64) for " + summon_id)

func _verify_weapon_grips_and_combat(pixel_art: Node) -> void:
	for key: String in SWORDSMAN_WEAPONS + V2_WEAPONS:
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

	for wid: String in ["copper_sword", "iron_sword", "scimitar", "battle_axe",
			"starter_warrior", "starter_ninja", "starter_lancer", "starter_mechanist", "starter_druid", "starter_mage"]:
		player.slots[2] = {"id": wid, "count": 1}
		player.select_slot(2)
		var ts: Sprite2D = player._tool_sprite
		_check(not ts.visible and not player._should_show_held_tool(),
			"Held weapon %s is not drawn as a floating sprite (WP-005)" % wid)
		# The overlay can still be switched on; it must then scale through weapon_grips.
		WeaponHoldStylesScript.set_held_overlay_override(1)
		player._refresh_held_tool()
		_check(ts.visible and ts.scale.x > 0.01 and ts.scale.x < 0.25
			and ts.position == Vector2.ZERO,
			"Held weapon %s scales via weapon_grips (<0.25) when the overlay is on" % wid)
		WeaponHoldStylesScript.set_held_overlay_override(-1)
		player._refresh_held_tool()

	player.slots[2] = {"id": "hp_potion", "count": 1}
	player.select_slot(2)
	_check(player._tool_sprite.visible and player._tool_sprite.scale.x < 0.15,
		"Held 256x256 hp_potion scales down cleanly (<0.15)")

	_check(not player.has_round_shield() and player.get_equipment_defense_bonus() == 0 and not player._offhand_sprite.visible,
		"Without round_shield: no offhand sprite and 0 equipment defense")
	_check(player.pickup_item("round_shield", 1), "Player can pick up round_shield")
	_check(player.has_round_shield() and player.get_equipment_defense_bonus() == 4
		and player._offhand_sprite.visible and player._offhand_sprite.scale.x < 0.25,
		"With round_shield: offhand sprite visible and +4 defense bonus")
	player.hp = 100
	player._invuln_timer = 0.0
	player.base_shield.drain() # SHIELD-001: measure HP mitigation, not the base shield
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

	world.load_scene(Registry.SCENE_DUNGEON)
	var d_shop: Sprite2D = world.placed_props[world.CORE_TILE + world.SHOP_OFFSET].sprite
	var d_travel_kind: String = str(world.placed_props.get(world.CORE_TILE + world.TRAVEL_NPC_OFFSET, {}).get("kind", ""))
	var d_hub_kind: String = str(world.placed_props.get(world.CORE_TILE + world.RETURN_PORTAL_OFFSET, {}).get("kind", ""))
	var d_has_shrine := false
	for pdata: Dictionary in world.placed_props.values():
		if str(pdata.get("kind", "")) == "job_shrine":
			d_has_shrine = true
	_check(d_shop.texture == pixel_art.call("get_tex", "dungeon_supply_merchant") and d_travel_kind == "travel_npc"
		and d_hub_kind == "portal_to_hub" and not d_has_shrine,
		"Dungeon has shop_npc, travel_npc, return portal, and no job_shrine")

	world.load_scene(Registry.SCENE_SKY_CITY)
	var s_shop: Sprite2D = world.placed_props[world.CORE_TILE + world.SKY_SHOP_OFFSET].sprite
	var s_travel_kind: String = str(world.placed_props.get(world.CORE_TILE + world.SKY_TRAVEL_NPC_OFFSET, {}).get("kind", ""))
	var s_hub_kind: String = str(world.placed_props.get(world.CORE_TILE + world.SKY_RETURN_OFFSET, {}).get("kind", ""))
	var s_has_shrine := false
	for pdata: Dictionary in world.placed_props.values():
		if str(pdata.get("kind", "")) == "job_shrine":
			s_has_shrine = true
	_check(s_shop.texture == pixel_art.call("get_tex", "sky_city_supply_merchant") and s_travel_kind == "travel_npc"
		and s_hub_kind == "portal_to_hub" and not s_has_shrine,
		"Sky City has shop_npc, travel_npc, return portal, and no job_shrine")

	var novice_m := pixel_art.call("get_character_sprite_frames", "novice", "male", false) as SpriteFrames
	var novice_f := pixel_art.call("get_character_sprite_frames", "novice", "female", false) as SpriteFrames
	for jid: String in ["warrior", "ninja", "lancer", "mechanist", "druid", "mage"]:
		var sf_m := pixel_art.call("get_character_sprite_frames", jid, "male", false) as SpriteFrames
		var sf_f := pixel_art.call("get_character_sprite_frames", jid, "female", false) as SpriteFrames
		_check(sf_m != null and sf_f != null and sf_m != sf_f and sf_m != novice_m and sf_f != novice_f,
			"V2 job male/female SpriteFrames are distinct and non-fallback: %s" % jid)
		for gen: String in ["male", "female"]:
			var sf: SpriteFrames = sf_m if gen == "male" else sf_f
			var ok_all := sf != null and sf.get_animation_names().size() >= 40
			for action: String in ["idle", "walk", "jump", "attack", "die"]:
				for d: String in DIRS8:
					var anim := "%s_%s" % [action, d]
					if not (ok_all and sf.has_animation(anim) and sf.get_frame_count(anim) > 0):
						ok_all = false
			_check(ok_all, "V2 job SpriteFrames loaded with all 40 8-dir animations: %s/%s" % [jid, gen])

	game.free()
