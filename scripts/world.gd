extends Node2D

const HdArt = preload("res://scripts/core/hd_art.gd")
const SmoothPixels = preload("res://scripts/core/smooth_pixels.gd")
const LootDropScript = preload("res://scripts/loot_drop.gd")
const Registry = preload("res://scripts/world_registry.gd")
const InputCfg = preload("res://scripts/core/input_config.gd")

const FloatingText = preload("res://scripts/floating_text.gd")
const PixelCamera = preload("res://scripts/core/pixel_camera.gd")
const AtlasInstance = preload("res://scripts/dungeon/atlas_instance.gd")
const RETURN_PORTAL_OFFSET := Vector2i(3, 2)
const TRAVEL_NPC_OFFSET := Vector2i(-4, 0)
const SkyLayout = preload("res://scripts/sky_layout.gd")
const SkyGarden = preload("res://scripts/sky_garden.gd")
var garden: SkyGarden
const SkyOrnaments = preload("res://scripts/sky_ornaments.gd")
const SKY_TRAVEL_NPC_OFFSET := Vector2i(8, 0)
const SKY_SHOP_OFFSET := Vector2i(-8, 0)
const SKY_RETURN_OFFSET := Vector2i(0, 8)
const SKY_RESPAWN_OFFSET := Vector2i(0, -3)
const SHRINE_OFFSET := Vector2i(3, 2)
const SHOP_OFFSET := Vector2i(-3, 2)
const LEGACY_SKY_CHEST_OFFSETS := [Vector2i(4, -1), Vector2i(15, 0), Vector2i(-15, 0), Vector2i(0, -14), Vector2i(0, 11)]

const TILE_SIZE := 32
const MAP_W := 121
const MAP_H := 121
const GRID_W := 40
const GRID_H := 40
const CORE_TILE := Vector2i(60, 60)
const INVALID_BOT_CELL := Vector2i(-1, -1)

const SCENE_DUNGEON := Registry.SCENE_DUNGEON
const SCENE_SKY_CITY := Registry.SCENE_SKY_CITY
const SCENE_TUTORIAL := Registry.SCENE_TUTORIAL
const SCENE_HUB := Registry.SCENE_HUB
const CORE_ALTAR_KIND := "core_altar"
## DEC-349: when two targets are about as close, an NPC wins over an object, an object over a portal.
enum InteractGroup { NPC, OBJECT, PORTAL }
const GATE_PREFIX := "gate_"
const PORTAL_THEMED_SCALE := 1.30
## [energy, texture scale]. Low enough that the white stone and the props keep their shading.
const GARDEN_LIGHTS := {"core": [0.18, 2.4], "core_awake": [0.28, 3.0], "shop": [0.2, 1.5], "travel": [0.16, 1.7], "portal": [0.24, 1.7]}
const PORTAL_SKY_CRYSTAL_SCALE := 1.35
const PORTAL_PURPLE_CRYSTAL_SCALE := 1.45
const PORTAL_TAG_SCALE := 0.60
const INTERACT_FOCUS_TINT := Color("#fde68a")
const INTERACT_BUBBLE_WIDTH := 160.0
const NPC_HUMANOID_SCALE := 1.45
const NPC_DRUID_INSTRUCTOR_SCALE := 1.60
# Merchant v2 sprites are 64x72 at 1.0x; texture anchor (32, 66) sits on the player's feet line (y = 7).
const MERCHANT_SPRITE_POS := Vector2(0, -23)
const MERCHANT_TAG_POS := Vector2(-46, -72)
const SCENE_MERCHANT_KEYS := {
	SCENE_HUB: "star_ring_supply_merchant",
	SCENE_DUNGEON: "dungeon_supply_merchant",
	SCENE_SKY_CITY: "sky_city_supply_merchant",
	Registry.SCENE_SKY_RING: "sky_city_supply_merchant",
}

enum TileIdx {
	FLOOR_DIRT = 0,
	FLOOR_STONE = 1,
	FLOOR_GRASS = 2,
	FLOOR_WOOD = 3,
	WALL_DIRT = 4,
	WALL_CLAY = 5,
	WALL_STONE = 6,
	WALL_COPPER = 7,
	WALL_IRON = 8,
	WALL_WOOD = 9,
	WALL_CORE_RUIN = 10,
	FLOOR_STONE_1 = 11,
	FLOOR_STONE_2 = 12,
	FLOOR_STONE_3 = 13,
	FLOOR_STONE_RUNE = 14,
	FLOOR_DIRT_1 = 15,
	FLOOR_DIRT_2 = 16,
	FLOOR_GRASS_1 = 17,
	WALL_STONE_1 = 18,
	WALL_STONE_2 = 19,
	WALL_STONE_3 = 20,
	FLOOR_WATER = 21,
	WATER_SHORE_N = 22,
	WATER_SHORE_NE = 23,
	WATER_SHORE_SE = 24,
	WATER_WATERFALL = 25,
	SKY_FLOOR_WHITE = 26,
	SKY_FLOOR_WIND = 27,
	SKY_FLOOR_FLOWER = 28,
	SKY_FLOOR_GOLD = 29,
	SKY_WALL_RAIL = 30,
	SKY_WALL_STONE = 31,
	SKY_BARRIER = 32,
	ORIGIN_FLOOR,
	ORIGIN_WALL,
	VILLAGE_WARRIOR_FLOOR,
	VILLAGE_WARRIOR_WALL,
	VILLAGE_NINJA_FLOOR,
	VILLAGE_NINJA_WALL,
	VILLAGE_LANCER_FLOOR,
	VILLAGE_LANCER_WALL,
	VILLAGE_MECHANIST_FLOOR,
	VILLAGE_MECHANIST_WALL,
	VILLAGE_DRUID_FLOOR,
	VILLAGE_DRUID_WALL,
	VILLAGE_MAGE_FLOOR,
	VILLAGE_MAGE_WALL,
}

signal job_shrine_interacted
signal sky_progress_requested
signal shop_npc_interacted
signal star_guide_interacted
signal instructor_interacted(village_meta: Dictionary)
signal travel_npc_interacted
signal stash_npc_interacted
signal return_portal_interacted
signal atlas_portal_interacted
signal atlas_exit_interacted(from_boss_room: bool)
signal progress_committed
signal core_activated
signal status_message(text: String)
signal map_revealed
signal scene_change_requested(target_scene: String)
signal scene_loaded(scene_id: String)
signal navigation_changed

var opened_landmark_chests: Dictionary = {}
var pending_chest_loot: Dictionary = {}

var current_scene: String = SCENE_DUNGEON
## The open atlas dungeon; set by main before load_scene(SCENE_ATLAS), dropped by any other scene.
var atlas_instance: AtlasInstance = null
var _safe_zone_radius: float = 0.0
var tutorial_completed := false

## Tall parts of a painted scene; each is shown only while the player stands behind it.
var _tall_parts: Array[Dictionary] = []
## Bounded LRU caches for painted scene textures and recent monster sheets so stepping
## back and forth across village/wild portals avoids re-decoding 4K WebP / HD .res sheets
## from disk on every scene transition. Cleared in _exit_tree() to avoid exit leaks.
const _PAINTING_CACHE_MAX := 4
const _SHEET_CACHE_MAX := 4
var _painting_cache: Dictionary = {} # resolved path -> Texture2D
var _painting_cache_order: Array[String] = []
var _sheet_cache: Dictionary = {} # resource_path -> Texture2D
var _sheet_cache_order: Array[String] = []

var backdrop_container: Node2D
var barrier_layer: TileMapLayer
var floor_layer: TileMapLayer
var wall_layer: TileMapLayer
var props_container: Node2D
var loot_container: Node2D
var enemy_container: Node2D
var boss_container: Node2D
var bot_container: Node2D
var projectile_container: Node2D

var indestructible_walls: Dictionary = {} # Vector2i -> bool
var placed_props: Dictionary = {} # Vector2i -> Dictionary
var water_cells: Dictionary = {} # Vector2i -> bool
var sky_regions: Dictionary = {}
var _sky_chest_keys: Dictionary = {}
var sky_walkable_cells: Dictionary = {} # Vector2i -> bool
var sky_bridge_cells: Dictionary = {} # Vector2i -> bool
var portal_cells: Dictionary = {} # Vector2i -> String (target scene)
var explored: PackedByteArray = PackedByteArray()

var _flicker_lights: Array[Dictionary] = []
var _interact_tag_labels: Array[Dictionary] = []
var _interact_focus: Dictionary = {}
var _interact_focus_key: String = ""
var _interact_bubble: Label = null
var _animated_decor: Array[Dictionary] = []
var _anim_time: float = 0.0

var core_node: Node2D
var core_light: PointLight2D
var core_is_active: bool = false
var core_shards_inserted: int = 0
const CORE_SHARDS_REQUIRED := 3

var _tileset_built: bool = false
var _onboarding_tile_ids: Dictionary = {}
var _bridge_tile_ids: Dictionary = {}
var _nav_grid := AStarGrid2D.new()

static var _shared_tileset: TileSet = null
static var _shared_onboarding_tile_ids: Dictionary = {}
static var _shared_bridge_tile_ids: Dictionary = {}

static func prewarm_tileset(pixel_art: Node) -> void:
	if _shared_tileset != null or not is_instance_valid(pixel_art):
		return
	_build_shared_tileset(pixel_art)

static func _is_dungeon_wall_idx_static(idx: int) -> bool:
	return (idx >= TileIdx.WALL_DIRT and idx <= TileIdx.WALL_CORE_RUIN) \
		or idx == TileIdx.WALL_STONE_1 \
		or idx == TileIdx.WALL_STONE_2 \
		or idx == TileIdx.WALL_STONE_3

static func _build_shared_tileset(pixel_art: Node) -> TileSet:
	var onboarding_ids: Dictionary = {}
	var collision_only_ids: Dictionary = {}
	var bridge_ids: Dictionary = {}
	var keys: Array[String] = [
		"floor_dirt", "floor_stone", "floor_grass", "floor_wood",
		"wall_dirt", "wall_clay", "wall_stone", "wall_copper",
		"wall_iron", "wall_wood", "wall_core_ruin",
		"floor_stone_1", "floor_stone_2", "floor_stone_3", "floor_stone_rune",
		"floor_dirt_1", "floor_dirt_2", "floor_grass_1",
		"wall_stone_1", "wall_stone_2", "wall_stone_3",
		"floor_water", "water_shore_n", "water_shore_ne", "water_shore_se", "water_waterfall",
		"sky_floor_white", "sky_floor_wind", "sky_floor_flower", "sky_floor_gold",
		"sky_wall_rail", "sky_wall_stone", "sky_void",
		"origin_floor", "origin_wall",
	]
	collision_only_ids[TileIdx.SKY_WALL_RAIL] = true
	collision_only_ids[TileIdx.SKY_WALL_STONE] = true
	collision_only_ids[TileIdx.SKY_BARRIER] = true
	collision_only_ids[TileIdx.ORIGIN_WALL] = true
	onboarding_ids["origin_floor"] = TileIdx.ORIGIN_FLOOR
	onboarding_ids["origin_wall"] = TileIdx.ORIGIN_WALL

	for meta: Dictionary in Registry.VILLAGES:
		onboarding_ids[meta.floor_key] = keys.size()
		keys.append(meta.floor_key)
		var wall_id := keys.size()
		onboarding_ids[meta.wall_key] = wall_id
		collision_only_ids[wall_id] = true
		keys.append(meta.wall_key)

	var layout_themes: Array[Dictionary] = [Registry.ORIGIN_THEME]
	layout_themes.append_array(Registry.VILLAGES)
	for theme: Dictionary in layout_themes:
		var edge_prefix: String = str(theme.get("edge_prefix", ""))
		if edge_prefix != "":
			for dir: String in pixel_art.DIRS8:
				var edge_key := "%s_edge_%s" % [edge_prefix, dir]
				var edge_id := keys.size()
				onboarding_ids[edge_key] = edge_id
				collision_only_ids[edge_id] = true
				keys.append(edge_key)
		var bridge_prefix: String = str(theme.get("bridge_prefix", ""))
		if bridge_prefix != "":
			for part: String in ["bridge_start", "bridge_middle", "bridge_end"]:
				var bridge_key := "%s_%s" % [bridge_prefix, part]
				var bridge_id := keys.size()
				onboarding_ids[bridge_key] = bridge_id
				bridge_ids[bridge_id] = true
				keys.append(bridge_key)

	# HD-ART-01 (DEC-386): 2x tiles, each with a one-pixel copy of its rim around it, because they are
	# drawn smoothly and would otherwise show the neighbour's colour at the seams.
	var sharp := HdArt.enabled("maps")
	var px := TILE_SIZE * 2 if sharp else TILE_SIZE
	var rim := 2 if sharp else 0
	var step := px + rim * 2
	var atlas_img := Image.create_empty(keys.size() * step, step, false, Image.FORMAT_RGBA8)
	atlas_img.fill(Color(0, 0, 0, 0))
	for i in range(keys.size()):
		var tex: Texture2D = pixel_art.call("get_tex", keys[i])
		var sub: Image = tex.get_image()
		if sub == null:
			continue
		if sub.is_compressed():
			sub = sub.duplicate()
			sub.decompress()
		if sub.get_format() != Image.FORMAT_RGBA8:
			sub = sub.duplicate()
			sub.convert(Image.FORMAT_RGBA8)
		if sub.get_width() != px or sub.get_height() != px:
			sub = sub.duplicate()
			# A tile without a 2x picture keeps its pixels.
			sub.resize(px, px, Image.INTERPOLATE_NEAREST if sub.get_width() * 2 == px else Image.INTERPOLATE_LANCZOS)
		var at := Vector2i(i * step + rim, rim)
		if rim > 0:
			for y in range(-rim, px + rim):
				for x in range(-rim, px + rim):
					if x < 0 or y < 0 or x >= px or y >= px:
						atlas_img.set_pixelv(at + Vector2i(x, y), sub.get_pixel(clampi(x, 0, px - 1), clampi(y, 0, px - 1)))
		atlas_img.blit_rect(sub, Rect2i(0, 0, px, px), at)

	var atlas_tex := ImageTexture.create_from_image(atlas_img)
	var ts := TileSet.new()
	ts.tile_size = Vector2i(TILE_SIZE, TILE_SIZE)
	ts.add_physics_layer()
	ts.set_physics_layer_collision_layer(0, 1)
	ts.set_physics_layer_collision_mask(0, 0)
	ts.add_occlusion_layer()

	var source := TileSetAtlasSource.new()
	if sharp:
		atlas_tex.set_size_override(atlas_img.get_size() / 2)
		source.use_texture_padding = false # the engine's own padding ignores the size override
		source.margins = Vector2i(rim, rim) / 2
		source.separation = Vector2i(rim, 0)
	source.texture = atlas_tex
	source.texture_region_size = Vector2i(TILE_SIZE, TILE_SIZE)
	ts.add_source(source, 0)

	var half := float(TILE_SIZE) * 0.5
	var sq := PackedVector2Array([
		Vector2(-half, -half), Vector2(half, -half), Vector2(half, half), Vector2(-half, half)
	])
	for i in range(keys.size()):
		var coord := Vector2i(i, 0)
		source.create_tile(coord)
		if _is_dungeon_wall_idx_static(i):
			var td := source.get_tile_data(coord, 0)
			td.add_collision_polygon(0)
			td.set_collision_polygon_points(0, 0, sq)
			var occ := OccluderPolygon2D.new()
			occ.polygon = sq
			td.add_occluder_polygon(0)
			td.set_occluder_polygon(0, 0, occ)
		elif collision_only_ids.has(i):
			var td := source.get_tile_data(coord, 0)
			td.add_collision_polygon(0)
			td.set_collision_polygon_points(0, 0, sq)

	_shared_onboarding_tile_ids = onboarding_ids
	_shared_bridge_tile_ids = bridge_ids
	_shared_tileset = ts
	return ts

func _ready() -> void:
	_build_layers()

func _process(delta: float) -> void:
	_anim_time += delta
	if not _tall_parts.is_empty():
		_update_tall_parts()
	_update_interact_focus()

	for i in range(_flicker_lights.size() - 1, -1, -1):
		var entry: Dictionary = _flicker_lights[i]
		var raw_light: Variant = entry.get("light", null)
		if not is_instance_valid(raw_light):
			_flicker_lights.remove_at(i)
			continue
		var l: PointLight2D = raw_light as PointLight2D
		var phase: float = float(entry.get("phase", 0.0))
		var base_e: float = float(entry.get("base_energy", 0.45))
		var amp: float = float(entry.get("amp", 0.09))
		var freq: float = float(entry.get("freq", 7.5))
		l.energy = base_e + sin(_anim_time * freq + phase) * amp + sin(_anim_time * (freq * 2.2) + phase * 1.7) * (amp * 0.4)

	for i in range(_animated_decor.size() - 1, -1, -1):
		var item: Dictionary = _animated_decor[i]
		var raw_node: Variant = item.get("node", null)
		if not is_instance_valid(raw_node):
			_animated_decor.remove_at(i)
			continue
		var n: Node2D = raw_node as Node2D
		# Decor is animated in _process, so it must not be physics-interpolated (would step at 60 Hz)
		if n.physics_interpolation_mode != Node.PHYSICS_INTERPOLATION_MODE_OFF:
			n.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
		var mode: String = str(item.get("mode", "bob"))
		if mode == "drift":
			var speed: float = float(item.get("speed", 12.0))
			var min_x: float = float(item.get("min_x", 0.0))
			var max_x: float = float(item.get("max_x", 3800.0))
			var base_y: float = float(item.get("base_y", n.position.y))
			var phase: float = float(item.get("phase", 0.0))
			n.position.x += speed * delta
			if speed > 0.0 and n.position.x > max_x:
				n.position.x = min_x
			elif speed < 0.0 and n.position.x < min_x:
				n.position.x = max_x
			n.position.y = base_y + sin(_anim_time * 0.65 + phase) * 3.0
		elif mode == "bob":
			var base_pos: Vector2 = item.get("base_pos", n.position)
			var amp_y: float = float(item.get("amp", 4.0))
			var freq_y: float = float(item.get("freq", 1.2))
			var phase_y: float = float(item.get("phase", 0.0))
			n.position = base_pos + Vector2(0.0, sin(_anim_time * freq_y + phase_y) * amp_y)
		elif mode == "pulse":
			var base_s: Vector2 = item.get("base_scale", Vector2.ONE)
			var phase_p: float = float(item.get("phase", 0.0))
			var factor := 1.0 + sin(_anim_time * 3.0 + phase_p) * 0.06
			n.scale = base_s * factor

func _ensure_node(node_name: String, node_cls: Variant, z_val: int) -> Node:
	if has_node(node_name):
		var existing := get_node(node_name)
		if existing is CanvasItem:
			existing.z_index = z_val
		return existing
	var n: Node = node_cls.new()
	n.name = node_name
	if n is CanvasItem:
		n.z_index = z_val
	add_child(n)
	return n

func _build_layers() -> void:
	if _tileset_built:
		return
	var ts := _create_tileset()
	backdrop_container = _ensure_node("BackdropProps", Node2D, -5) as Node2D
	barrier_layer = _ensure_node("BarrierLayer", TileMapLayer, -3) as TileMapLayer
	barrier_layer.tile_set = ts

	floor_layer = _ensure_node("FloorLayer", TileMapLayer, -2) as TileMapLayer
	floor_layer.tile_set = ts

	wall_layer = _ensure_node("WallLayer", TileMapLayer, 0) as TileMapLayer
	wall_layer.tile_set = ts

	props_container = _ensure_node("Props", Node2D, 1) as Node2D
	loot_container = _ensure_node("Loot", Node2D, 2) as Node2D
	enemy_container = _ensure_node("Enemies", Node2D, 3) as Node2D
	boss_container = _ensure_node("Bosses", Node2D, 3) as Node2D
	bot_container = _ensure_node("Bots", Node2D, 0) as Node2D
	projectile_container = _ensure_node("Projectiles", Node2D, 6) as Node2D
	for drawn: CanvasItem in [floor_layer, wall_layer, props_container]:
		HdArt.smooth(drawn, "maps")
	for drawn: CanvasItem in [enemy_container, boss_container]:
		HdArt.smooth(drawn, "monsters")
	_tileset_built = true

func _create_tileset() -> TileSet:
	if _shared_tileset == null:
		_build_shared_tileset(PixelArt)
	_onboarding_tile_ids = _shared_onboarding_tile_ids.duplicate()
	_bridge_tile_ids = _shared_bridge_tile_ids.duplicate()
	return _shared_tileset

func _clear_container(container: Node) -> void:
	if not is_instance_valid(container):
		return
	var children := container.get_children()
	for child in children:
		if is_instance_valid(child):
			container.remove_child(child)
			child.queue_free()

func clear_scene() -> void:
	_nav_grid.clear()
	_flicker_lights.clear()
	_animated_decor.clear()
	_tall_parts.clear()
	_interact_tag_labels.clear()
	_interact_focus = {}
	_interact_focus_key = ""
	_interact_bubble = null
	indestructible_walls.clear()
	placed_props.clear()
	water_cells.clear()
	garden = null
	sky_regions.clear()
	_sky_chest_keys.clear()
	sky_walkable_cells.clear()
	sky_bridge_cells.clear()
	portal_cells.clear()
	core_node = null
	core_light = null

	if is_instance_valid(floor_layer):
		floor_layer.clear()
	if is_instance_valid(wall_layer):
		wall_layer.clear()
	if is_instance_valid(barrier_layer):
		barrier_layer.clear()

	_clear_container(backdrop_container)
	_clear_container(props_container)
	_clear_container(loot_container)
	_clear_container(enemy_container)
	_clear_container(boss_container)
	_clear_container(bot_container)
	_clear_container(projectile_container)
	for projectile in get_tree().get_nodes_in_group("projectiles"):
		if projectile.world_ref == self:
			projectile.get_parent().remove_child(projectile)
			projectile.queue_free()

func get_scene_display_name(scene_id: String = "") -> String:
	var sid := current_scene if scene_id == "" else scene_id
	return str(Registry.scene(sid).get("display_name", sid))

## Registry.scene() of the current map, with the look of the open atlas dungeon filled in.
func get_scene_meta() -> Dictionary:
	var meta := Registry.scene(current_scene)
	if current_scene != Registry.SCENE_ATLAS:
		return meta
	var theme: Dictionary = atlas_instance.plan["theme"]
	meta = meta.duplicate()
	meta["light_color"] = Color(str(theme.get("light", "#ffffff")))
	meta["lantern_energy"] = float(theme.get("lantern_energy", 0.25))
	return meta

func get_spawn_tile() -> Vector2i:
	if current_scene == Registry.SCENE_ATLAS:
		return atlas_instance.plan["spawn"]
	var offset: Vector2i = Registry.scene(current_scene).spawn_offset
	return CORE_TILE + offset

func get_spawn_world_pos() -> Vector2:
	return tile_to_world(get_spawn_tile())

## Where the player appears after leaving `from_scene`: coming back from a wild map means next to
## the portal that leads there, everything else is the normal spawn.
func get_arrival_world_pos(from_scene: String) -> Vector2:
	if Registry.wild(from_scene).get("previous", "") == current_scene:
		for portal: Vector2i in portal_cells:
			if portal_cells[portal] != from_scene:
				continue
			for step: Vector2i in [Vector2i(0, 2), Vector2i(-2, 0), Vector2i(2, 0), Vector2i(0, -2)]:
				var cell := portal + step
				if get_floor_type(cell) != -1 and not has_wall(cell) and not has_barrier(cell) and not placed_props.has(cell):
					return tile_to_world(cell)
	return get_spawn_world_pos()

func load_scene(scene_id: String) -> bool:
	if not Registry.is_valid_scene(scene_id):
		return false
	if scene_id == Registry.SCENE_ATLAS:
		if atlas_instance == null:
			return false
	else:
		atlas_instance = null
	_build_layers()
	current_scene = scene_id
	_safe_zone_radius = get_safe_zone_radius(scene_id)
	clear_scene()

	explored.resize(MAP_W * MAP_H)
	explored.fill(0)

	match current_scene:
		SCENE_SKY_CITY, Registry.SCENE_SKY_RING:
			_generate_sky_city()
		SCENE_DUNGEON:
			_generate_dungeon()
		SCENE_TUTORIAL:
			_build_layout_scene(SCENE_TUTORIAL, Registry.ORIGIN_THEME)
		SCENE_HUB:
			_build_hub_scene()
		Registry.SCENE_ATLAS:
			_build_atlas_scene()
		_:
			if Registry.wild(current_scene).is_empty():
				_build_layout_scene(current_scene, Registry.village(current_scene))
			else:
				_build_wild_scene()

	rebuild_navigation()
	scene_loaded.emit(current_scene)
	map_revealed.emit()
	return true

func get_scene_landmark_cell(landmark_key: String) -> Vector2i:
	var layout := Registry.get_map_layout(current_scene)
	var landmarks: Dictionary = layout.get("landmarks", {})
	if landmarks.has(landmark_key) and landmarks[landmark_key] is Vector2i:
		return CORE_TILE + (landmarks[landmark_key] as Vector2i)
	match landmark_key:
		"spawn":
			return get_spawn_tile()
		"altar", "shrine":
			return CORE_TILE + SHRINE_OFFSET
		"merchant", "shop":
			return CORE_TILE + (SKY_SHOP_OFFSET if not sky_regions.is_empty() else SHOP_OFFSET)
		"core":
			return CORE_TILE
	return CORE_TILE

func is_bridge_cell(cell: Vector2i) -> bool:
	if sky_bridge_cells.has(cell):
		return true
	var ft := get_floor_type(cell)
	return ft >= 0 and _bridge_tile_ids.has(ft)

func _build_layout_scene(scene_id: String, theme: Dictionary) -> void:
	var layout := Registry.get_map_layout(scene_id)
	_add_scene_backdrop(scene_id, layout)
	var floor_idx: int = int(_onboarding_tile_ids.get(str(theme.get("floor_key", "origin_floor")), TileIdx.ORIGIN_FLOOR))
	var fallback_wall_idx: int = int(_onboarding_tile_ids.get(str(theme.get("wall_key", "origin_wall")), TileIdx.ORIGIN_WALL))
	var edge_prefix: String = str(theme.get("edge_prefix", ""))
	var bridge_prefix: String = str(theme.get("bridge_prefix", ""))

	for offset: Vector2i in layout.get("walkable", []):
		floor_layer.set_cell(CORE_TILE + offset, 0, Vector2i(floor_idx, 0))

	if bridge_prefix != "":
		for entry: Dictionary in layout.get("bridge", []):
			var bkey := "%s_%s" % [bridge_prefix, str(entry.get("part", ""))]
			if _onboarding_tile_ids.has(bkey):
				floor_layer.set_cell(CORE_TILE + (entry["offset"] as Vector2i), 0, Vector2i(int(_onboarding_tile_ids[bkey]), 0))

	for entry: Dictionary in layout.get("boundary_tiles", []):
		var cell: Vector2i = CORE_TILE + (entry["offset"] as Vector2i)
		var edge_key := "%s_edge_%s" % [edge_prefix, str(entry.get("dir", ""))]
		var wall_idx: int = int(_onboarding_tile_ids.get(edge_key, fallback_wall_idx))
		_set_indestructible_wall(cell, wall_idx)

	for offset: Vector2i in layout.get("outer_barriers", []):
		barrier_layer.set_cell(CORE_TILE + offset, 0, Vector2i(TileIdx.SKY_BARRIER, 0))

	var landmarks: Dictionary = layout.get("landmarks", {})
	if scene_id == SCENE_TUTORIAL:
		if landmarks.has("rune"):
			_spawn_floor_decor("star_ring_circle", tile_to_world(CORE_TILE + (landmarks["rune"] as Vector2i)))
		if landmarks.has("guide"):
			_place_prop(CORE_TILE + (landmarks["guide"] as Vector2i), "star_guide_npc")
	else:
		if landmarks.has("instructor"):
			_place_prop(CORE_TILE + (landmarks["instructor"] as Vector2i), str(theme.get("prop_key", "")))
		if landmarks.has("merchant"):
			_place_prop(CORE_TILE + (landmarks["merchant"] as Vector2i), "shop_npc")
		if landmarks.has("return"):
			_place_prop(CORE_TILE + (landmarks["return"] as Vector2i), "portal_to_origin")
		if landmarks.has("dungeon"):
			_place_prop(CORE_TILE + (landmarks["dungeon"] as Vector2i), "portal_to_dungeon")
		var landmark_key: String = str(theme.get("landmark_key", ""))
		if landmarks.has("landmark") and landmark_key != "":
			_place_prop(CORE_TILE + (landmarks["landmark"] as Vector2i), landmark_key)
	if landmarks.has("city"):
		_place_prop(CORE_TILE + (landmarks["city"] as Vector2i), "portal_to_city")
	for meta: Dictionary in Registry.WILD_MAPS:
		if meta.previous == scene_id: # wild maps lead on through their "next" landmark instead
			_place_prop(CORE_TILE + (meta.gate as Vector2i), GATE_PREFIX + str(meta.scene_id))

	var lantern_key: String = str(theme.get("lantern_key", "sky_lantern"))
	for offset: Vector2i in layout.get("lights", []):
		_place_prop(CORE_TILE + offset, lantern_key)

	reveal_around(CORE_TILE, 24)
	reveal_around(get_spawn_tile(), 24)

## One painted ground with a walk grid from the layout: the city and the wild maps.
func _build_painted_scene(layout: Dictionary, ground_tex: Texture2D, tall_tex: Texture2D) -> void:
	var floor_idx: int = int(_onboarding_tile_ids.get("village_mage_floor", TileIdx.ORIGIN_FLOOR))
	for offset: Vector2i in layout.get("walkable", []):
		floor_layer.set_cell(CORE_TILE + offset, 0, Vector2i(floor_idx, 0))
	for offset: Vector2i in layout.get("outer_barriers", []):
		barrier_layer.set_cell(CORE_TILE + offset, 0, Vector2i(TileIdx.SKY_BARRIER, 0))

	var ground_spr := _add_painting(props_container, "PaintedGround", ground_tex)
	ground_spr.z_index = -2 # above the floor tiles, below every other prop
	_add_tall_parts(layout, tall_tex)
	reveal_around(CORE_TILE, 30)

## Wild map: the way back, the way on, and monsters (placed by main through WildSpawner).
func _build_wild_scene() -> void:
	var layout := Registry.get_map_layout(current_scene)
	var picture := "res://assets/maps/wild/%s_%%s.webp" % current_scene
	var hd_picture := "res://assets/maps/wild_hd/%s_%%s.webp" % current_scene
	_build_painted_scene(layout, _painting(picture % "ground", hd_picture % "ground"), _painting(picture % "tall", hd_picture % "tall"))
	var meta := Registry.wild(current_scene)
	var landmarks: Dictionary = layout.get("landmarks", {})
	_place_prop(CORE_TILE + (landmarks["return"] as Vector2i), GATE_PREFIX + str(meta.previous))
	if not landmarks.has("next"):
		return
	var next_cell: Vector2i = CORE_TILE + (landmarks["next"] as Vector2i)
	if Registry.is_valid_scene(str(meta.next)):
		_place_prop(next_cell, GATE_PREFIX + str(meta.next))
	else:
		_place_hub_spot(next_cell, "wild_locked", "尚未開放", "查看", Color("#94a3b8"), Vector2(0, -24))

func _build_hub_scene() -> void:
	var layout := Registry.get_map_layout(SCENE_HUB)
	_build_painted_scene(layout, _painting("res://assets/star_ring_city/ground.png", "res://assets/maps/scenes_hd/star_ring_city_ground.webp"),
		_painting("res://assets/star_ring_city/tall.png", "res://assets/maps/scenes_hd/star_ring_city_tall.webp"))
	var landmarks: Dictionary = layout.get("landmarks", {})
	for key: String in landmarks:
		var cell: Vector2i = CORE_TILE + (landmarks[key] as Vector2i)
		match key:
			"atlas":
				_place_hub_spot(cell, "atlas_portal", "輿圖傳送門", "開啟", Color("#67e8f9"), Vector2(0, -206))
			"stash":
				_place_hub_npc(cell, "stash_npc", "star_ring_stash_keeper", "倉庫管理員", Color("#38bdf8"))
			"merchant":
				_place_prop(cell, "shop_npc")
			"origin":
				_place_prop(cell, "portal_to_origin")
			_:
				if key.begins_with(GATE_PREFIX):
					var meta := Registry.village(key.trim_prefix(GATE_PREFIX))
					_place_hub_spot(cell, key, "前往" + str(meta.village_name), "傳送", meta.accent, Vector2(0, -72))
					portal_cells[cell] = str(meta.scene_id)

## DUN-002: draws the plan of the open atlas dungeon with the tiles its theme names.
func _build_atlas_scene() -> void:
	var plan := atlas_instance.plan
	var theme: Dictionary = plan["theme"]
	var floors := _tile_ids(theme["floor"])
	var walls := _tile_ids(theme["wall"])
	for cell: Vector2i in plan["floor"]:
		floor_layer.set_cell(cell, 0, Vector2i(floors[(cell.x * 37 + cell.y * 91) % floors.size()], 0))
	for cell: Vector2i in plan["walls"]:
		floor_layer.set_cell(cell, 0, Vector2i(floors[0], 0))
		_set_indestructible_wall(cell, walls[(cell.x * 19 + cell.y * 43) % walls.size()])
	for row: Dictionary in plan["decor"]:
		_place_prop(row["cell"], str(row["kind"]))
	_place_prop(plan["entrance"], "portal_to_city")
	_place_prop(plan["exit"], "portal_to_city")
	refresh_atlas_exit()
	reveal_around(plan["spawn"], 9)

func _tile_ids(keys: Array) -> Array[int]:
	var ids: Array[int] = []
	for key: String in keys:
		ids.append(int(_onboarding_tile_ids.get(key, TileIdx.get(key.to_upper(), TileIdx.FLOOR_STONE))))
	return ids

## The portal in the boss room stays dark until the boss is beaten.
func refresh_atlas_exit() -> void:
	if atlas_instance != null and placed_props.has(atlas_instance.plan["exit"]):
		(placed_props[atlas_instance.plan["exit"]].node as Node2D).modulate = Color.WHITE if atlas_instance.cleared else Color(0.45, 0.45, 0.55)

## ART-BG-01: painted surroundings of a tiled scene. The three layers share one canvas whose
## place is "ground" in the layout; tools/import_scene_backdrops.py makes them.
func _add_scene_backdrop(scene_id: String, layout: Dictionary) -> void:
	if (layout.get("ground", {}) as Dictionary).is_empty():
		return
	var textures := {}
	for part: String in ["back", "trim", "front"]:
		var path := "res://assets/villages/backdrops/%s_%s.webp" % [scene_id, part]
		if not ResourceLoader.exists(path):
			push_warning("Scene backdrop is missing: %s" % path)
			return
		textures[part] = _painting(path, "res://assets/maps/scenes_hd/%s_%s.webp" % [scene_id, part])
	_add_painting(backdrop_container, "SceneBackdrop", textures["back"])
	_add_painting(props_container, "SceneTrim", textures["trim"]) # first prop: above tiles and edges, below the rest
	_add_tall_parts(layout, textures["front"])

func _exit_tree() -> void:
	_painting_cache.clear()
	_painting_cache_order.clear()
	_sheet_cache.clear()
	_sheet_cache_order.clear()

func cache_recent_texture(tex: Texture2D) -> void:
	if tex == null or tex.resource_path.is_empty():
		return
	var key := tex.resource_path
	if _sheet_cache.has(key):
		_sheet_cache_order.erase(key)
		_sheet_cache_order.append(key)
		return
	_sheet_cache[key] = tex
	_sheet_cache_order.append(key)
	while _sheet_cache_order.size() > _SHEET_CACHE_MAX:
		var evicted: String = _sheet_cache_order.pop_front()
		_sheet_cache.erase(evicted)

## The 2x painting where there is one (DEC-387), else the normal one.
func _painting(path: String, hd_path: String) -> Texture2D:
	var chosen := hd_path if HdArt.enabled("maps") and ResourceLoader.exists(hd_path) else path
	if _painting_cache.has(chosen):
		_painting_cache_order.erase(chosen)
		_painting_cache_order.append(chosen)
		return _painting_cache[chosen] as Texture2D
	var tex: Texture2D = load(chosen)
	if tex != null:
		_painting_cache[chosen] = tex
		_painting_cache_order.append(chosen)
		while _painting_cache_order.size() > _PAINTING_CACHE_MAX:
			var evicted: String = _painting_cache_order.pop_front()
			_painting_cache.erase(evicted)
	return tex

func _add_painting(parent: Node2D, node_name: String, tex: Texture2D) -> Sprite2D:
	var spr := Sprite2D.new()
	spr.name = node_name
	spr.texture = tex
	spr.centered = false
	spr.position = get_ground_rect().position
	spr.scale = Vector2.ONE / _painting_density(tex)
	if spr.scale.x < 1.0:
		spr.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR # smooth art, not whole pixels
	parent.add_child(spr)
	return spr

## Picture pixels per world pixel: 1, or 2 for an HD map (DEC-387).
func _painting_density(tex: Texture2D) -> float:
	return tex.get_width() / get_ground_rect().size.x

## Pieces of the painting that cover a player who stands behind them.
func _add_tall_parts(layout: Dictionary, tall_tex: Texture2D) -> void:
	var ground := get_ground_rect()
	var density := _painting_density(tall_tex)
	for entry: Dictionary in layout.get("overlays", []):
		var r: Array = entry["rect"]
		var region := Rect2(float(r[0]), float(r[1]), float(r[2]), float(r[3]))
		var part := Sprite2D.new()
		part.texture = tall_tex
		part.region_enabled = true
		part.region_rect = Rect2(region.position * density, region.size * density)
		part.scale = Vector2.ONE / density
		if density > 1.0:
			part.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
		part.centered = false
		part.position = ground.position + region.position
		part.z_index = 5 # with the container's z this covers the player and the held weapon
		part.visible = false
		props_container.add_child(part)
		_tall_parts.append({"node": part, "foot_y": ground.position.y + float(entry["foot_y"])})

## World rectangle covered by the painting of the current scene; empty for scenes without one.
func get_ground_rect() -> Rect2:
	var ground: Dictionary = Registry.get_map_layout(current_scene).get("ground", {})
	if ground.is_empty():
		return Rect2()
	var origin := Vector2(float(ground["origin"][0]), float(ground["origin"][1]))
	return Rect2(tile_to_world(CORE_TILE) - origin, Vector2(float(ground["size"][0]), float(ground["size"][1])))

func _update_tall_parts() -> void:
	var player := get_tree().get_first_node_in_group("player") as Node2D
	if not is_instance_valid(player):
		return
	for part: Dictionary in _tall_parts:
		(part.node as Sprite2D).visible = player.global_position.y < float(part.foot_y)

## An interaction point for something that is already painted on the ground (gate, atlas portal).
func _place_hub_spot(cell: Vector2i, kind: String, tag_name: String, verb: String, accent: Color, tag_offset: Vector2) -> void:
	var node := Node2D.new()
	node.position = tile_to_world(cell)
	props_container.add_child(node)
	_add_hub_tag(node, tag_name, verb, accent, tag_offset)
	placed_props[cell] = {"kind": kind, "node": node, "sprite": null, "collider": null, "opened": false}

func _place_hub_npc(cell: Vector2i, kind: String, tex_key: String, tag_name: String, accent: Color) -> void:
	var node := Node2D.new()
	node.position = tile_to_world(cell)
	props_container.add_child(node)
	var spr := Sprite2D.new()
	SmoothPixels.apply(spr)
	spr.texture = PixelArt.get_tex(tex_key)
	spr.position = Vector2(0, -32)
	spr.scale = Vector2(NPC_HUMANOID_SCALE, NPC_HUMANOID_SCALE)
	node.add_child(spr)
	_add_hub_tag(node, tag_name, "對話", accent, Vector2(0, -82), 0.52)
	var body := StaticBody2D.new()
	body.collision_layer = 16
	var shape := CollisionShape2D.new()
	var rect := RectangleShape2D.new()
	rect.size = Vector2(24, 17)
	shape.shape = rect
	body.add_child(shape)
	node.add_child(body)
	placed_props[cell] = {"kind": kind, "node": node, "sprite": spr, "collider": shape, "opened": false}
	update_nav_cell(cell)

func _add_hub_tag(node: Node2D, tag_name: String, verb: String, accent: Color, center: Vector2, tag_scale: float = PORTAL_TAG_SCALE) -> void:
	var unshaded := CanvasItemMaterial.new()
	unshaded.light_mode = CanvasItemMaterial.LIGHT_MODE_UNSHADED
	var pill := PanelContainer.new()
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.05, 0.08, 0.16, 0.90)
	style.border_color = accent
	style.set_border_width_all(2)
	style.set_corner_radius_all(8)
	style.content_margin_left = 10
	style.content_margin_right = 10
	style.content_margin_top = 3
	style.content_margin_bottom = 3
	pill.add_theme_stylebox_override("panel", style)
	pill.material = unshaded
	pill.scale = Vector2(tag_scale, tag_scale)
	pill.custom_minimum_size = Vector2(200, 30)
	pill.position = center - Vector2(100.0 * tag_scale, 15.0 * tag_scale)
	pill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pill.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	pill.z_index = 6
	var tag := Label.new()
	_register_interact_tag(tag, tag_name, verb)
	tag.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	tag.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tag.use_parent_material = true
	tag.add_theme_font_size_override("font_size", 18)
	tag.add_theme_color_override("font_color", Color("#e0f2fe"))
	tag.add_theme_color_override("font_outline_color", Color(0.02, 0.04, 0.09, 0.95))
	tag.add_theme_constant_override("outline_size", 3)
	pill.add_child(tag)
	PixelCamera.sharpen_control(pill, tag_scale, PixelCamera.zoom_for(self))
	node.add_child(pill)

# ==============================================================================
# SCENE 1: 地下城 (Dungeon) — Subterranean Cavern Maze + Handcrafted Sanctuary
# ==============================================================================
func _pick_stone_floor(cell: Vector2i) -> int:
	var h := (cell.x * 37 + cell.y * 91) & 15
	if h < 8:
		return TileIdx.FLOOR_STONE
	elif h < 11:
		return TileIdx.FLOOR_STONE_1
	elif h < 14:
		return TileIdx.FLOOR_STONE_2
	return TileIdx.FLOOR_STONE_3

func _pick_dirt_floor(cell: Vector2i) -> int:
	var h := (cell.x * 29 + cell.y * 53) & 7
	if h < 4:
		return TileIdx.FLOOR_DIRT
	elif h < 6:
		return TileIdx.FLOOR_DIRT_1
	return TileIdx.FLOOR_DIRT_2

func _pick_grass_floor(cell: Vector2i) -> int:
	return TileIdx.FLOOR_GRASS if ((cell.x + cell.y * 3) & 1) == 0 else TileIdx.FLOOR_GRASS_1

func _pick_stone_wall(cell: Vector2i) -> int:
	var h := (cell.x * 19 + cell.y * 43) & 3
	match h:
		0: return TileIdx.WALL_STONE
		1: return TileIdx.WALL_STONE_1
		2: return TileIdx.WALL_STONE_2
		_: return TileIdx.WALL_STONE_3

func _generate_dungeon() -> void:
	var ore_noise := FastNoiseLite.new()
	ore_noise.seed = randi() + 777
	ore_noise.frequency = 0.14

	var biome_noise := FastNoiseLite.new()
	biome_noise.seed = randi() + 333
	biome_noise.frequency = 0.065

	# 1) Fill entire map with biome walls + varied floors
	for y in range(MAP_H):
		for x in range(MAP_W):
			var cell := Vector2i(x, y)
			var dist := Vector2(cell - CORE_TILE).length()
			var bn := biome_noise.get_noise_2d(float(x), float(y))

			if x == 0 or y == 0 or x == MAP_W - 1 or y == MAP_H - 1:
				floor_layer.set_cell(cell, 0, Vector2i(_pick_stone_floor(cell), 0))
				_set_wall(cell, TileIdx.WALL_CORE_RUIN)
				indestructible_walls[cell] = true
				continue

			if dist < 13.0:
				floor_layer.set_cell(cell, 0, Vector2i(_pick_stone_floor(cell), 0))
			elif dist < 34.0:
				var fidx := _pick_grass_floor(cell) if bn > 0.22 else _pick_dirt_floor(cell)
				floor_layer.set_cell(cell, 0, Vector2i(fidx, 0))
			else:
				floor_layer.set_cell(cell, 0, Vector2i(_pick_stone_floor(cell), 0))

			var on := ore_noise.get_noise_2d(float(x), float(y))
			if dist < 34.0:
				if on > 0.31:
					_set_wall(cell, TileIdx.WALL_COPPER)
				elif bn < -0.22:
					_set_wall(cell, TileIdx.WALL_CLAY)
				else:
					_set_wall(cell, TileIdx.WALL_DIRT)
			else:
				if on > 0.42 and dist > 38.0:
					_set_wall(cell, TileIdx.WALL_CORE_RUIN)
				elif on > 0.27:
					_set_wall(cell, TileIdx.WALL_IRON)
				elif on < -0.34:
					_set_wall(cell, TileIdx.WALL_COPPER)
				else:
					_set_wall(cell, _pick_stone_wall(cell))

	# 2) Carve procedural cavern maze corridors
	_carve_maze_corridors()

	# 3) Carve dungeon chambers & crystal/water/treasure rooms
	_carve_dungeon_rooms()

	# 4) Carve handcrafted Ancient Core Sanctuary (inspired by 地下城_場景.png)
	_carve_dungeon_sanctuary()
	_spawn_core_altar()
	_decorate_dungeon_sanctuary()

	reveal_around(CORE_TILE, 12)

func _carve_maze_corridors() -> void:
	var visited := PackedByteArray()
	visited.resize(GRID_W * GRID_H)
	visited.fill(0)

	var stack: Array[Vector2i] = []
	var start := Vector2i(GRID_W / 2, GRID_H / 2)
	visited[start.y * GRID_W + start.x] = 1
	_clear_macro_cell(start)
	stack.append(start)

	var dirs: Array[Vector2i] = [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]
	while stack.size() > 0:
		var cur: Vector2i = stack[stack.size() - 1]
		var neighbors: Array[Vector2i] = []
		for d: Vector2i in dirs:
			var nx: int = cur.x + d.x
			var ny: int = cur.y + d.y
			if nx >= 0 and ny >= 0 and nx < GRID_W and ny < GRID_H:
				if visited[ny * GRID_W + nx] == 0:
					neighbors.append(Vector2i(nx, ny))
		if neighbors.is_empty():
			stack.pop_back()
		else:
			var nxt: Vector2i = neighbors[randi() % neighbors.size()]
			visited[nxt.y * GRID_W + nxt.x] = 1
			_clear_macro_cell(nxt)
			_clear_macro_bridge(cur, nxt)
			stack.append(nxt)

	for gy in range(1, GRID_H - 1):
		for gx in range(1, GRID_W - 1):
			if randf() < 0.14:
				var d: Vector2i = dirs[randi() % dirs.size()]
				_clear_macro_bridge(Vector2i(gx, gy), Vector2i(gx + d.x, gy + d.y))

func _clear_macro_cell(g: Vector2i) -> void:
	var ox := 1 + g.x * 3
	var oy := 1 + g.y * 3
	for dy in range(2):
		for dx in range(2):
			_erase_wall_safe(Vector2i(ox + dx, oy + dy))

func _clear_macro_bridge(a: Vector2i, b: Vector2i) -> void:
	var ax := 1 + a.x * 3
	var ay := 1 + a.y * 3
	if b.x > a.x:
		_erase_wall_safe(Vector2i(ax + 2, ay))
		_erase_wall_safe(Vector2i(ax + 2, ay + 1))
	elif b.x < a.x:
		_erase_wall_safe(Vector2i(ax - 1, ay))
		_erase_wall_safe(Vector2i(ax - 1, ay + 1))
	elif b.y > a.y:
		_erase_wall_safe(Vector2i(ax, ay + 2))
		_erase_wall_safe(Vector2i(ax + 1, ay + 2))
	elif b.y < a.y:
		_erase_wall_safe(Vector2i(ax, ay - 1))
		_erase_wall_safe(Vector2i(ax + 1, ay - 1))

func _carve_dungeon_rooms() -> void:
	for _i in range(24):
		var rx := randi_range(7, MAP_W - 12)
		var ry := randi_range(7, MAP_H - 12)
		var center := Vector2i(rx, ry)
		var dist := Vector2(center - CORE_TILE).length()
		if dist < 16.0:
			continue
		var half := randi_range(2, 3)
		var is_ruin := dist > 32.0 and randf() < 0.55
		var has_pond := (not is_ruin) and half >= 3 and randf() < 0.32
		for dy in range(-half, half + 1):
			for dx in range(-half, half + 1):
				var c := center + Vector2i(dx, dy)
				_erase_wall_safe(c)
				if is_ruin:
					var fidx := TileIdx.FLOOR_STONE_RUNE if (dx == 0 and dy == 0) else _pick_stone_floor(c)
					floor_layer.set_cell(c, 0, Vector2i(fidx, 0))
				else:
					floor_layer.set_cell(c, 0, Vector2i(_pick_grass_floor(c) if randf() < 0.4 else _pick_stone_floor(c), 0))

		if has_pond:
			# Small subterranean water pocket with horizontal wooden plank bridge
			for px in range(-1, 2):
				var wc := center + Vector2i(px, -1)
				if px == 0:
					floor_layer.set_cell(wc, 0, Vector2i(TileIdx.FLOOR_WOOD, 0))
					_spawn_floor_decor("bridge_v", tile_to_world(wc))
				else:
					_set_water_cell(wc, TileIdx.WATER_SHORE_N if px < 0 else TileIdx.WATER_SHORE_NE)
			_place_prop(center + Vector2i(-half, -half), "crystal_blue_md")
			_place_prop(center + Vector2i(half, -half), "torch")
			if randf() < 0.65:
				_place_prop(center + Vector2i(0, 1), "chest")
		elif is_ruin:
			if randf() < 0.6:
				_place_prop(center, "chest")
			else:
				_set_wall(center, TileIdx.WALL_CORE_RUIN)
			_place_prop(center + Vector2i(-half, -half), "crystal_purple_lg")
			_place_prop(center + Vector2i(half, -half), "torch")
			_place_prop(center + Vector2i(-half, half), "pillar_broken")
			_place_prop(center + Vector2i(half, half), "crate")
			_spawn_floor_decor("rock_cluster", tile_to_world(center + Vector2i(-1, half)))
		else:
			if randf() < 0.55:
				_place_prop(center, "chest")
				_place_prop(center + Vector2i(-1, -1), "torch")
			elif randf() < 0.75:
				_place_prop(center, "torch")
			if randf() < 0.7:
				_place_prop(center + Vector2i(half, -half), "crystal_blue_md")
			if randf() < 0.65:
				_place_prop(center + Vector2i(-half, half), "pot")
			if randf() < 0.55:
				_place_prop(center + Vector2i(half, half), "crate")
			if randf() < 0.5:
				_spawn_floor_decor("moss_0" if randf() < 0.5 else "moss_2", tile_to_world(center + Vector2i(1, 1)))

func _set_water_cell(cell: Vector2i, tile_idx: int = TileIdx.FLOOR_WATER) -> void:
	_erase_wall_safe(cell)
	floor_layer.set_cell(cell, 0, Vector2i(tile_idx, 0))
	barrier_layer.set_cell(cell, 0, Vector2i(TileIdx.SKY_BARRIER, 0))
	water_cells[cell] = true

func _clear_water_barrier(cell: Vector2i) -> void:
	barrier_layer.erase_cell(cell)
	water_cells.erase(cell)

func _carve_dungeon_sanctuary() -> void:
	# First frame the sanctuary exterior in clean dressed dungeon stone walls
	for dy in range(-7, 7):
		for dx in range(-11, 12):
			var c := CORE_TILE + Vector2i(dx, dy)
			floor_layer.set_cell(c, 0, Vector2i(_pick_stone_floor(c), 0))
			if abs(dx) >= 6 or dy <= -5 or dy >= 5:
				_set_wall(c, _pick_stone_wall(c))

	# 1) Central Sanctuary Plaza (dx = -5..5, dy = -2..4)
	for dy in range(-2, 5):
		for dx in range(-5, 6):
			var c := CORE_TILE + Vector2i(dx, dy)
			_erase_wall_safe(c)
			if abs(dx) <= 1 and abs(dy) <= 1:
				floor_layer.set_cell(c, 0, Vector2i(TileIdx.FLOOR_STONE_RUNE, 0))
			elif (dx == 0 or dy == 0) and abs(dx) <= 4 and abs(dy) <= 3:
				floor_layer.set_cell(c, 0, Vector2i(TileIdx.FLOOR_STONE, 0))
			elif abs(dx) == 2 and (dy == -1 or dy == 2):
				floor_layer.set_cell(c, 0, Vector2i(TileIdx.FLOOR_STONE_RUNE, 0))
			else:
				floor_layer.set_cell(c, 0, Vector2i(_pick_stone_floor(c), 0))

	# 2) Northern Subterranean Water Moat (dy = -4..-3, dx = -5..5) + Center Wooden Bridge (dx = 0)
	for dy in range(-4, -2):
		for dx in range(-5, 6):
			var c := CORE_TILE + Vector2i(dx, dy)
			if dx == 0:
				_erase_wall_safe(c)
				_clear_water_barrier(c)
				floor_layer.set_cell(c, 0, Vector2i(TileIdx.FLOOR_WOOD, 0))
			else:
				var wtile := TileIdx.FLOOR_WATER
				if dy == -4 and dx == 5:
					wtile = TileIdx.WATER_SHORE_NE
				elif dy == -3 and dx == 5:
					wtile = TileIdx.WATER_SHORE_SE
				elif dy == -4:
					wtile = TileIdx.WATER_SHORE_N
				_set_water_cell(c, wtile)

	# Northern Landing & Sapphire Archway Exit (dy = -7..-5, dx = -2..2)
	for dy in range(-9, -4):
		for dx in range(-1, 2):
			var c := CORE_TILE + Vector2i(dx, dy)
			_erase_wall_safe(c)
			floor_layer.set_cell(c, 0, Vector2i(_pick_stone_floor(c), 0))
	# Widen archway vestibule slightly at dy = -5
	for dx in [-2, 2]:
		_erase_wall_safe(CORE_TILE + Vector2i(dx, -5))
		floor_layer.set_cell(CORE_TILE + Vector2i(dx, -5), 0, Vector2i(_pick_stone_floor(CORE_TILE + Vector2i(dx, -5)), 0))

	# 3) Western Crystal Waterfall Cove (dx = -10..-6, dy = -2..3)
	for dy in range(-2, 4):
		for dx in range(-10, -5):
			var c := CORE_TILE + Vector2i(dx, dy)
			_erase_wall_safe(c)
			floor_layer.set_cell(c, 0, Vector2i(_pick_dirt_floor(c) if dx <= -8 else _pick_stone_floor(c), 0))
	# Cascading waterfall & lower crystal pool on far left
	_set_water_cell(CORE_TILE + Vector2i(-9, -1), TileIdx.WATER_WATERFALL)
	_set_water_cell(CORE_TILE + Vector2i(-9, 0), TileIdx.FLOOR_WATER)
	_set_water_cell(CORE_TILE + Vector2i(-8, 0), TileIdx.WATER_SHORE_NE)
	_set_water_cell(CORE_TILE + Vector2i(-9, 1), TileIdx.FLOOR_WATER)
	_set_water_cell(CORE_TILE + Vector2i(-8, 1), TileIdx.WATER_SHORE_SE)
	# Connect west cove cleanly to outer maze
	for step in range(10, 14):
		for offset in [-1, 0, 1]:
			_erase_wall_safe(CORE_TILE + Vector2i(-step, offset + 2))

	for dy in range(-2, 4):
		for dx in range(6, 11):
			var c := CORE_TILE + Vector2i(dx, dy)
			_erase_wall_safe(c)
			if dx == 8 and dy == 1:
				floor_layer.set_cell(c, 0, Vector2i(TileIdx.FLOOR_STONE_RUNE, 0))
			else:
				floor_layer.set_cell(c, 0, Vector2i(_pick_stone_floor(c), 0))
	# Partition wall between plaza and east treasure room with doorway at (6, 1) & open passage at (6, 3)
	_set_wall(CORE_TILE + Vector2i(6, -2), TileIdx.WALL_STONE)
	_set_wall(CORE_TILE + Vector2i(6, -1), TileIdx.WALL_STONE_1)
	_set_wall(CORE_TILE + Vector2i(6, 2), TileIdx.WALL_STONE_2)
	# Connect east chamber cleanly to outer maze
	for step in range(10, 14):
		for offset in [0, 1]:
			_erase_wall_safe(CORE_TILE + Vector2i(step, offset))

	# 5) Southern Grand Exit Corridor into Dungeon Maze
	for step in range(5, 11):
		for offset in [-1, 0, 1]:
			_erase_wall_safe(CORE_TILE + Vector2i(offset, step))

func _decorate_dungeon_sanctuary() -> void:
	# Wooden plank bridge sprites over the northern water moat (below player, above floor)
	for dy in [-4, -3]:
		_spawn_floor_decor("bridge_v", tile_to_world(CORE_TILE + Vector2i(0, dy)))

	# 4 stone pillars framing the central Ancient Core rune circle
	_place_prop(CORE_TILE + Vector2i(-2, -1), "pillar_intact")
	_place_prop(CORE_TILE + Vector2i(2, -1), "pillar_intact")
	_place_prop(CORE_TILE + Vector2i(-2, 2), "pillar_intact")
	_place_prop(CORE_TILE + Vector2i(2, 2), "pillar_intact")

	# Flickering 3-frame torches lighting the bridgeheads, plaza, and treasure room
	_place_prop(CORE_TILE + Vector2i(-1, -2), "torch")
	_place_prop(CORE_TILE + Vector2i(1, -2), "torch")
	_place_prop(CORE_TILE + Vector2i(-4, 3), "torch")
	_place_prop(CORE_TILE + Vector2i(4, 3), "torch")
	_place_prop(CORE_TILE + Vector2i(7, -1), "torch")
	_place_prop(CORE_TILE + Vector2i(10, -1), "torch")
	_place_prop(CORE_TILE + Vector2i(-7, -2), "torch")

	# Travel NPC (replaces Sky City portal) & Return Portal (to Star Ring Origin / 6 Villages)
	_place_prop(CORE_TILE + TRAVEL_NPC_OFFSET, "travel_npc")
	_place_prop(CORE_TILE + RETURN_PORTAL_OFFSET, "portal_to_hub")
	_place_prop(CORE_TILE + SHOP_OFFSET, "shop_npc")
	_place_prop(CORE_TILE + Vector2i(6, 0), "door")

	# Eastern Treasure Chamber props (starter chest on rune pedestal, crates, pots)
	_place_prop(CORE_TILE + Vector2i(8, 1), "chest")
	_place_prop(CORE_TILE + Vector2i(10, 2), "crate")
	_place_prop(CORE_TILE + Vector2i(10, 3), "crate")
	_place_prop(CORE_TILE + Vector2i(7, 0), "pot")
	_place_prop(CORE_TILE + Vector2i(9, 3), "pot")

	# Western Crystal Waterfall Cove props (luminous blue & purple crystal clusters!)
	_place_prop(CORE_TILE + Vector2i(-8, -2), "crystal_blue_lg")
	_place_prop(CORE_TILE + Vector2i(-10, -2), "crystal_purple_md")
	_place_prop(CORE_TILE + Vector2i(-10, 2), "crystal_purple_lg")
	_place_prop(CORE_TILE + Vector2i(-7, 2), "pillar_broken")
	_place_prop(CORE_TILE + Vector2i(-6, -2), "crystal_purple_sm")
	_place_prop(CORE_TILE + Vector2i(4, -2), "crystal_blue_md")

	# Grand Sapphire Stone Archway over the northern gateway (renders overhead!)
	var arch := Sprite2D.new()
	arch.texture = PixelArt.get_tex("archway")
	arch.position = tile_to_world(CORE_TILE + Vector2i(0, -5)) + Vector2(0, -24)
	arch.z_index = 5 # World z = 6 (above player at 4!)
	props_container.add_child(arch)

	# Hanging dungeon banners & wall sconces framing the northern gateway & walls
	for bx in [-2, 2]:
		var ban := Sprite2D.new()
		ban.texture = PixelArt.get_tex("banner_intact" if bx > 0 else "banner_torn")
		ban.position = tile_to_world(CORE_TILE + Vector2i(bx, -5)) + Vector2(0, -6)
		ban.z_index = 1
		props_container.add_child(ban)

	for sx in [-4, 4]:
		var sc := Sprite2D.new()
		sc.texture = PixelArt.get_tex("wall_sconce")
		sc.position = tile_to_world(CORE_TILE + Vector2i(sx, -5)) + Vector2(0, 4)
		sc.z_index = 1
		props_container.add_child(sc)

	# Wall vines & moss accents + pebble clusters (mounted strictly on real wall tiles!)
	var vine_spots: Array = [
		[Vector2i(-5, -5), "vine_long"],
		[Vector2i(5, -5), "vine_branch"],
		[Vector2i(6, -2), "vine_short"],
		[Vector2i(-7, -3), "vine_single"],
	]
	for vs in vine_spots:
		var v := Sprite2D.new()
		v.texture = PixelArt.get_tex(vs[1])
		v.position = tile_to_world(CORE_TILE + vs[0]) + Vector2(0, 6)
		v.z_index = 1
		props_container.add_child(v)

	var floor_accents: Array = [
		[Vector2i(-3, 1), "moss_0"],
		[Vector2i(3, -1), "moss_1"],
		[Vector2i(-1, 4), "moss_2"],
		[Vector2i(2, 4), "rock_sm"],
		[Vector2i(-5, -2), "rock_pile"],
		[Vector2i(5, 3), "rock_0"],
		[Vector2i(-7, 0), "rock_cluster"],
		[Vector2i(9, 0), "rock_sm"],
	]
	for fa in floor_accents:
		_spawn_floor_decor(fa[1], tile_to_world(CORE_TILE + fa[0]))

# ==============================================================================
# SCENE 2: 天空之城 (Sky City) — Sunlit Floating Citadel & Archipelago
# ==============================================================================
func _generate_sky_city() -> void:
	var second := current_scene == Registry.SCENE_SKY_RING
	var cells := SkyLayout.build(second)
	_spawn_sky_backdrop_scenery()
	for offset: Vector2i in cells:
		var cell := CORE_TILE + offset
		var region: int = cells[offset]
		sky_regions[cell] = region
		sky_walkable_cells[cell] = true
		if region >= SkyLayout.FIRST_BRIDGE and region < SkyLayout.FIRST_ARENA:
			sky_bridge_cells[cell] = true
		var tile := TileIdx.SKY_FLOOR_WHITE
		if not second and region >= SkyLayout.FIRST_ARENA:
			var local := offset - SkyLayout.center(false, region - SkyLayout.FIRST_ARENA)
			if local.length_squared() > 108 and posmod(offset.x * 7 + offset.y * 3, 5) == 0:
				tile = TileIdx.SKY_FLOOR_FLOWER
		floor_layer.set_cell(cell, 0, Vector2i(tile, 0))
	_seal_sky_void_barriers()
	var art := SkyOrnaments.new()
	art.position = tile_to_world(CORE_TILE)
	art.z_index = -2
	props_container.add_child(art)
	art.setup(cells, second)
	_spawn_sky_crystal_monument()
	_place_prop(CORE_TILE + SKY_SHOP_OFFSET, "shop_npc")
	_place_prop(CORE_TILE + SKY_TRAVEL_NPC_OFFSET, "travel_npc")
	_place_prop(CORE_TILE + SKY_RETURN_OFFSET, "sky_lantern" if second else "portal_to_hub")
	for axis: Vector2i in [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.DOWN]:
		_place_prop(CORE_TILE + axis * 10, "sky_lantern")
	if not second:
		_place_sky_chest(Vector2i(0, -8), 0)
		for index in range(4):
			_place_sky_chest(SkyLayout.center(false, index) + SkyLayout.QUADRANTS[index] * 6, index + 1)
	reveal_around(CORE_TILE, 48)

func _place_sky_chest(offset: Vector2i, index: int) -> void:
	# Landmark rewards are keyed by their original world coordinates in v3 saves.
	_sky_chest_keys[CORE_TILE + offset] = CORE_TILE + LEGACY_SKY_CHEST_OFFSETS[index]
	_place_prop(CORE_TILE + offset, "chest")

func _set_indestructible_wall(cell: Vector2i, tile_idx: int) -> void:
	wall_layer.set_cell(cell, 0, Vector2i(tile_idx, 0))
	indestructible_walls[cell] = true

func _seal_sky_void_barriers() -> void:
	var dirs: Array[Vector2i] = [
		Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1),
		Vector2i(1, 1), Vector2i(-1, 1), Vector2i(1, -1), Vector2i(-1, -1),
	]
	for cell: Vector2i in sky_walkable_cells.keys():
		for d: Vector2i in dirs:
			var nb := cell + d
			if sky_walkable_cells.has(nb):
				continue
			if has_wall(nb):
				continue
			barrier_layer.set_cell(nb, 0, Vector2i(TileIdx.SKY_BARRIER, 0))

func _spawn_sky_backdrop_scenery() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 20260418
	var center_px := tile_to_world(CORE_TILE)
	var min_x := center_px.x - 1650.0
	var max_x := center_px.x + 1650.0

	# Layered drifting cumulus cloud sea across the entire viewport & archipelago
	for i in range(35):
		var cl := Sprite2D.new()
		cl.texture = PixelArt.get_tex("sky_cloud")
		var cx := rng.randf_range(min_x, max_x)
		var cy := center_px.y + rng.randf_range(-1480.0, 1480.0)
		var sc := rng.randf_range(1.15, 3.45)
		cl.position = Vector2(cx, cy)
		cl.scale = Vector2(sc, sc * rng.randf_range(0.88, 1.08))
		cl.flip_h = rng.randf() < 0.5
		cl.modulate = Color(1.0, 1.0, 1.0, rng.randf_range(0.12, 0.27))
		cl.z_index = -2 if sc > 1.4 else -1
		backdrop_container.add_child(cl)
		_animated_decor.append({
			"node": cl,
			"mode": "drift",
			"speed": rng.randf_range(6.0, 18.0) * (0.7 if sc > 1.4 else 1.1),
			"min_x": min_x - 160.0,
			"max_x": max_x + 160.0,
			"base_y": cy,
			"phase": rng.randf() * TAU,
		})

	# Picturesque distant floating garden islands framing the citadel in the sky void
	var island_spots: Array = [
		[Vector2i(-10, -7), 0.92],
		[Vector2i(10, -7), 1.0],
		[Vector2i(-9, 7), 0.95],
		[Vector2i(9, 7), 1.05],
		[Vector2i(-14, -9), 0.78],
		[Vector2i(15, -9), 0.85],
		[Vector2i(-20, -2), 0.95],
		[Vector2i(21, -2), 0.9],
		[Vector2i(-20, 6), 0.8],
		[Vector2i(20, 7), 0.88],
		[Vector2i(-9, -14), 0.82],
		[Vector2i(10, -14), 0.86],
		[Vector2i(-9, 13), 0.76],
		[Vector2i(10, 13), 0.84],
	]
	for isp in island_spots:
		var isl := Sprite2D.new()
		isl.texture = PixelArt.get_tex("sky_island")
		var pos := tile_to_world(CORE_TILE + isp[0] * 2)
		var sc: float = float(isp[1])
		isl.position = pos
		isl.scale = Vector2(sc, sc)
		isl.z_index = 0
		backdrop_container.add_child(isl)
		_animated_decor.append({
			"node": isl,
			"mode": "bob",
			"base_pos": pos,
			"amp": rng.randf_range(3.0, 5.5),
			"freq": rng.randf_range(0.7, 1.15),
			"phase": rng.randf() * TAU,
		})

	# Hovering ivory cliff boulders near island edges for vertical floating depth
	var rock_spots: Array = [
		[Vector2i(-8, -4), 0.72],
		[Vector2i(8, -4), 0.75],
		[Vector2i(-7, 5), 0.85],
		[Vector2i(7, 5), 0.82],
		[Vector2i(-8, 3), 0.65],
		[Vector2i(8, 3), 0.68],
		[Vector2i(-4, -7), 0.70],
		[Vector2i(4, -7), 0.74],
		[Vector2i(-12, 6), 0.80],
		[Vector2i(13, 6), 0.78],
		[Vector2i(-15, -7), 0.72],
		[Vector2i(16, -7), 0.76],
		[Vector2i(-4, 7), 0.68],
		[Vector2i(4, 7), 0.70],
	]
	for rsp in rock_spots:
		var rk := Sprite2D.new()
		rk.texture = PixelArt.get_tex("sky_rock")
		var pos := tile_to_world(CORE_TILE + rsp[0])
		var sc: float = float(rsp[1])
		rk.position = pos
		rk.scale = Vector2(sc, sc)
		rk.flip_h = rng.randf() < 0.5
		rk.z_index = 1
		backdrop_container.add_child(rk)
		_animated_decor.append({
			"node": rk,
			"mode": "bob",
			"base_pos": pos,
			"amp": rng.randf_range(3.5, 6.5),
			"freq": rng.randf_range(1.0, 1.6),
			"phase": rng.randf() * TAU,
		})

func _spawn_sky_crystal_monument() -> void:
	core_node = Node2D.new()
	core_node.name = "SkyWindMonument"
	core_node.position = tile_to_world(CORE_TILE)
	props_container.add_child(core_node)

	garden = SkyGarden.new()
	core_node.add_child(garden)
	garden.setup(current_scene == Registry.SCENE_SKY_RING)

	core_light = PointLight2D.new()
	core_light.texture = PixelArt.get_light_texture()
	core_light.color = Color("#7ef9ff")
	core_light.energy = 0.55 if core_is_active else 0.28
	core_light.texture_scale = 4.0 if core_is_active else 2.6
	_dim_garden_light(core_light, "core_awake" if core_is_active else "core")
	core_node.add_child(core_light)
	_flicker_lights.append({
		"light": core_light,
		"phase": 0.0,
		"base_energy": core_light.energy,
		"amp": 0.05,
		"freq": 3.2,
	})

func _spawn_floor_decor(tex_key: String, world_pos: Vector2) -> void:
	var s := Sprite2D.new()
	s.texture = PixelArt.get_tex(tex_key)
	s.position = world_pos
	s.z_index = -2 # Relative to Props(1) -> world z = -1 (above FloorLayer -2, below player 3/4)
	props_container.add_child(s)

func _erase_wall_safe(cell: Vector2i) -> void:
	if cell.x <= 0 or cell.y <= 0 or cell.x >= MAP_W - 1 or cell.y >= MAP_H - 1:
		return
	if indestructible_walls.get(cell, false):
		return
	wall_layer.erase_cell(cell)

func _set_wall(cell: Vector2i, wall_type: int) -> void:
	wall_layer.set_cell(cell, 0, Vector2i(wall_type, 0))

func _spawn_core_altar() -> void:
	core_node = Node2D.new()
	core_node.name = "AncientCore"
	core_node.position = tile_to_world(CORE_TILE)
	props_container.add_child(core_node)

	var spr := Sprite2D.new()
	spr.texture = PixelArt.get_tex("core_altar")
	spr.position = Vector2(0, -8)
	core_node.add_child(spr)

	core_light = PointLight2D.new()
	core_light.texture = PixelArt.get_light_texture()
	core_light.color = Color("#48e5c2")
	core_light.energy = 1.05 if core_is_active else 0.56
	core_light.texture_scale = 5.5 if core_is_active else 3.4
	core_light.shadow_enabled = true
	core_light.shadow_filter = PointLight2D.SHADOW_FILTER_PCF5
	core_light.shadow_filter_smooth = 2.0
	core_node.add_child(core_light)

	var sb := StaticBody2D.new()
	sb.collision_layer = 16
	var col := CollisionShape2D.new()
	var rect := RectangleShape2D.new()
	rect.size = Vector2(44, 30)
	col.shape = rect
	sb.add_child(col)
	core_node.add_child(sb)

func reveal_around(center_cell: Vector2i, radius: int) -> void:
	var changed := false
	var r2 := radius * radius
	for dy in range(-radius, radius + 1):
		var y := center_cell.y + dy
		if y < 0 or y >= MAP_H:
			continue
		for dx in range(-radius, radius + 1):
			if dx * dx + dy * dy > r2:
				continue
			var x := center_cell.x + dx
			if x < 0 or x >= MAP_W:
				continue
			var idx := y * MAP_W + x
			if explored[idx] == 0:
				explored[idx] = 1
				changed = true
	if changed:
		map_revealed.emit()

func is_explored(cell: Vector2i) -> bool:
	if cell.x < 0 or cell.y < 0 or cell.x >= MAP_W or cell.y >= MAP_H:
		return false
	return explored[cell.y * MAP_W + cell.x] == 1

func world_to_tile(world_pos: Vector2) -> Vector2i:
	return Vector2i(floori(world_pos.x / float(TILE_SIZE)), floori(world_pos.y / float(TILE_SIZE)))

func tile_to_world(cell: Vector2i) -> Vector2:
	return Vector2(cell.x * TILE_SIZE + TILE_SIZE * 0.5, cell.y * TILE_SIZE + TILE_SIZE * 0.5)

func has_wall(cell: Vector2i) -> bool:
	return wall_layer.get_cell_source_id(cell) != -1

func has_barrier(cell: Vector2i) -> bool:
	return barrier_layer.get_cell_source_id(cell) != -1

func get_wall_type(cell: Vector2i) -> int:
	if not has_wall(cell):
		return -1
	return wall_layer.get_cell_atlas_coords(cell).x

func get_floor_type(cell: Vector2i) -> int:
	if floor_layer.get_cell_source_id(cell) == -1:
		return -1
	return floor_layer.get_cell_atlas_coords(cell).x

func rebuild_navigation() -> void:
	_nav_grid.region = Rect2i(0, 0, MAP_W, MAP_H)
	_nav_grid.cell_size = Vector2(TILE_SIZE, TILE_SIZE)
	_nav_grid.offset = _nav_grid.cell_size * 0.5
	_nav_grid.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
	_nav_grid.update()
	_nav_grid.fill_solid_region(_nav_grid.region, true)
	if not _tileset_built:
		return
	if not sky_regions.is_empty():
		for cell: Vector2i in sky_walkable_cells.keys():
			if is_cell_walkable_for_bot(cell):
				_nav_grid.set_point_solid(cell, false)
	else:
		for cell: Vector2i in floor_layer.get_used_cells():
			if is_cell_walkable_for_bot(cell):
				_nav_grid.set_point_solid(cell, false)

func is_cell_walkable_for_bot(cell: Vector2i) -> bool:
	if not _tileset_built or not Rect2i(0, 0, MAP_W, MAP_H).has_point(cell):
		return false
	if (cell == CORE_TILE and is_instance_valid(core_node)) or has_wall(cell) or has_barrier(cell) or water_cells.has(cell):
		return false
	# The floating bridge has no floor tile so the clouds are visible beneath it.
	if not sky_regions.is_empty():
		if not sky_walkable_cells.has(cell) or (garden and garden.blocks_walk(Vector2(cell - CORE_TILE) * TILE_SIZE, 10.0)):
			return false
	elif get_floor_type(cell) == -1:
		return false
	var prop: Dictionary = placed_props.get(cell, {})
	if prop.get("kind") == "door":
		return bool(prop.get("opened", false))
	return not is_instance_valid(prop.get("collider"))

func update_nav_cell(cell: Vector2i) -> void:
	if not _nav_grid.region.has_point(cell):
		return
	_nav_grid.set_point_solid(cell, not is_cell_walkable_for_bot(cell))
	navigation_changed.emit()

func find_bot_path(from_world: Vector2, to_world: Vector2) -> PackedVector2Array:
	var from_cell := world_to_tile(from_world)
	var to_cell := world_to_tile(to_world)
	var starts: Array[Vector2i] = [from_cell]
	var targets: Array[Vector2i] = [to_cell]
	if not _nav_can_enter(from_cell):
		starts = _nearby_nav_cells(from_cell, 2)
	if not _nav_can_enter(to_cell):
		targets = _nearby_nav_cells(to_cell, 2)
	for start in starts:
		for target in targets:
			var path := _nav_grid.get_point_path(start, target)
			if not path.is_empty():
				return path
	return PackedVector2Array()

## Safe zone (DEC-345): no monster spawns, walks or chases inside the central plaza
## of a scene that has both monsters and NPCs. Radius comes from world_config.json.
func get_safe_zone_radius(scene_id: String = current_scene) -> float:
	var zones: Variant = GameConfig.get_section("world").get("safe_zones", {})
	if not (zones is Dictionary) or not (zones as Dictionary).has(scene_id):
		return 0.0
	return float(((zones as Dictionary)[scene_id] as Dictionary).get("radius_tiles", 0.0))

func allows_sky_hit(attacker: Node, target: Node2D) -> bool:
	if sky_regions.is_empty():
		return true
	if not attacker is Node2D or not allows_sky_combat(attacker.global_position, target.global_position):
		return false
	if attacker.has_method("get_summon_owner"):
		var caster: Node2D = attacker.get_summon_owner()
		return is_instance_valid(caster) and allows_sky_combat(caster.global_position, target.global_position)
	return true

func allows_sky_combat(source: Vector2, target: Vector2) -> bool:
	if sky_regions.is_empty():
		return true
	var zone: int = sky_regions.get(world_to_tile(source), -1)
	return zone >= SkyLayout.FIRST_ARENA and sky_regions.get(world_to_tile(target), -1) == zone

func is_safe_cell(cell: Vector2i) -> bool:
	if not sky_regions.is_empty():
		return int(sky_regions.get(cell, SkyLayout.FIRST_ARENA)) < SkyLayout.FIRST_ARENA
	return _safe_zone_radius > 0.0 and float(cell.distance_squared_to(CORE_TILE)) < _safe_zone_radius * _safe_zone_radius

func get_bot_spawn_cells(count: int, safe_only: bool = false) -> Array[Vector2i]:
	var result: Array[Vector2i] = []
	if count <= 0:
		return result
	var spawn := get_spawn_tile()
	var anchors := _nearby_nav_cells(spawn, 4)
	if anchors.is_empty():
		return result
	var anchor := anchors[0]
	var nearby: Array[Vector2i] = []
	var sky_plaza := not sky_regions.is_empty()
	for cell in _nearby_nav_cells(CORE_TILE if sky_plaza else spawn, 8 if sky_plaza or not safe_only else 4):
		if sky_plaza:
			var local := (cell - CORE_TILE).abs()
			if not is_safe_cell(cell) or local.x + local.y > SkyLayout.PLAZA_RADIUS:
				continue
			if mini(local.x, local.y) != 1 or maxi(local.x, local.y) not in [5, 6]:
				continue
		if cell.distance_squared_to(spawn) <= 1 or not _can_place_bot_at(cell):
			continue
		if _nav_grid.get_id_path(anchor, cell).is_empty():
			continue
		if result.any(func(other: Vector2i) -> bool: return other.distance_squared_to(cell) < 4):
			nearby.append(cell)
		else:
			result.append(cell)
			if result.size() == count:
				return result
	result.append_array(nearby.slice(0, count - result.size()))
	return result

func find_safe_bot_cell(near_world: Vector2, max_tiles: int = 2) -> Vector2i:
	var center := world_to_tile(near_world)
	var candidates := _nearby_nav_cells(center, max_tiles)
	if candidates.is_empty():
		return INVALID_BOT_CELL
	var anchor := candidates[0]
	for cell in candidates:
		if _can_place_bot_at(cell) and not _nav_grid.get_id_path(anchor, cell).is_empty():
			return cell
	return INVALID_BOT_CELL

func _nav_can_enter(cell: Vector2i) -> bool:
	return _nav_grid.region.has_point(cell) and not _nav_grid.is_point_solid(cell)

func _nearby_nav_cells(center: Vector2i, radius: int) -> Array[Vector2i]:
	var result: Array[Vector2i] = []
	for y in range(-radius, radius + 1):
		for x in range(-radius, radius + 1):
			var cell := center + Vector2i(x, y)
			if x * x + y * y <= radius * radius and _nav_can_enter(cell):
				result.append(cell)
	result.sort_custom(func(a: Vector2i, b: Vector2i) -> bool:
		return a.distance_squared_to(center) < b.distance_squared_to(center)
	)
	return result

func _can_place_bot_at(cell: Vector2i) -> bool:
	if sky_bridge_cells.has(cell) or placed_props.has(cell):
		return false
	for portal: Vector2i in portal_cells:
		if cell.distance_squared_to(portal) <= 1:
			return false
	var player := get_tree().get_first_node_in_group("player") as Node2D
	if is_instance_valid(player) and world_to_tile(player.global_position) == cell:
		return false
	for container: Node2D in [bot_container, enemy_container]:
		for actor: Node2D in container.get_children():
			if not actor.is_queued_for_deletion() and world_to_tile(actor.global_position) == cell:
				return false
	return true

## DEC-349: the interact key uses the closest target around the player; the mouse never picks one.
func find_interact_target(from: Vector2) -> Dictionary:
	var cfg: Dictionary = GameConfig.get_section("world").get("interaction", {})
	var radius := {
		InteractGroup.NPC: float(cfg.get("npc_radius", 64.0)),
		InteractGroup.OBJECT: float(cfg.get("object_radius", 56.0)),
		InteractGroup.PORTAL: float(cfg.get("portal_radius", 72.0)),
	}
	var candidates: Array[Dictionary] = []
	var reach := ceili(float(radius.values().max()) / TILE_SIZE) + 1
	var center := world_to_tile(from)
	for dy in range(-reach, reach + 1):
		for dx in range(-reach, reach + 1):
			var cell := center + Vector2i(dx, dy)
			if not placed_props.has(cell):
				continue
			var data: Dictionary = placed_props[cell]
			var kind := str(data.get("kind", ""))
			var group := _interact_group(kind, data)
			var anchor := tile_to_world(cell)
			var distance := anchor.distance_to(from)
			if group >= 0 and distance <= float(radius[group]):
				candidates.append({"cell": cell, "kind": kind, "position": anchor, "group": group,
					"distance": distance, "verb": _interact_verb(kind, data)})
	if is_instance_valid(core_node):
		var core_pos := tile_to_world(CORE_TILE)
		if garden:
			for offset: Vector2 in SkyGarden.BENCHES:
				var seat := core_pos + offset
				var reach_from := (seat + SkyGarden.BENCH_FRONT).distance_to(from)
				if reach_from <= float(radius[InteractGroup.OBJECT]):
					candidates.append({"cell": world_to_tile(seat), "kind": "garden_bench", "position": seat,
						"group": InteractGroup.OBJECT, "distance": reach_from, "verb": "坐下休息"})
		if core_pos.distance_to(from) <= float(cfg.get("core_radius", 92.0)):
			candidates.append({"cell": CORE_TILE, "kind": CORE_ALTAR_KIND, "position": core_pos,
				"group": InteractGroup.OBJECT, "distance": core_pos.distance_to(from), "verb": "查看討伐" if current_scene == SCENE_SKY_CITY else "嵌入碎片"})
	var closest := INF
	for c: Dictionary in candidates:
		closest = minf(closest, float(c.distance))
	var margin := float(cfg.get("npc_priority_margin", 8.0))
	var best: Dictionary = {}
	for c: Dictionary in candidates:
		if float(c.distance) >= closest + margin:
			continue
		if best.is_empty() or int(c.group) < int(best.group) or (c.group == best.group and float(c.distance) < float(best.distance)):
			best = c
	return best

## Use the closest target; with nothing in reach only say so (DEC-349: no potion fallback).
func interact_nearest(player: Node2D) -> bool:
	var target := find_interact_target(player.global_position)
	if target.is_empty():
		status_message.emit("附近沒有可互動對象")
		return false
	if target.kind == "garden_bench":
		return player.sit_on_garden_bench(target.position)
	if target.kind == CORE_ALTAR_KIND:
		return interact_core(player)
	return try_interact_prop(target.cell, player)

## -1 when the prop is not something the interact key uses.
func _interact_group(kind: String, data: Dictionary) -> int:
	if _is_story_npc(kind) or kind in ["shop_npc", "travel_npc", "stash_npc"]:
		return InteractGroup.NPC
	if kind in ["atlas_portal", "wild_locked", "portal_to_hub"] or _portal_destination(kind) != "":
		return InteractGroup.PORTAL
	if kind == "job_shrine" or kind == "door" or (kind == "chest" and not bool(data.get("opened", false))):
		return InteractGroup.OBJECT
	return -1

## Action word for targets without a name tag; tagged targets carry their own.
func _interact_verb(kind: String, data: Dictionary) -> String:
	match kind:
		"door":
			return "關門" if bool(data.get("opened", false)) else "開門"
		"chest":
			return "開啟"
	return ""

func _interact_key_label() -> String:
	InputCfg.ensure_actions_registered()
	return InputCfg.get_action_key_label("secondary_action")

func _register_interact_tag(label: Label, tag_name: String, verb: String) -> void:
	label.text = tag_name
	_interact_tag_labels.append({"label": label, "name": tag_name, "verb": verb})

func _update_interact_focus() -> void:
	var player := get_tree().get_first_node_in_group("player") as Node2D
	var target := find_interact_target(player.global_position) if is_instance_valid(player) else {}
	if garden and is_instance_valid(player) and player.is_garden_seated():
		target = {}
	var key := "" if target.is_empty() else "%s|%s|%s" % [target.kind, str(target.cell), target.verb]
	if key == _interact_focus_key:
		return
	_interact_focus_key = key
	_interact_focus = target
	refresh_interact_labels()

## Only the focused target shows the key and its action; every other tag shows just its name.
func refresh_interact_labels() -> void:
	var key_lbl := _interact_key_label()
	var focus_node: Node = null
	if not _interact_focus.is_empty() and placed_props.has(_interact_focus.cell) and _interact_focus.kind != CORE_ALTAR_KIND:
		focus_node = placed_props[_interact_focus.cell].get("node", null)
	var tagged := false
	for i in range(_interact_tag_labels.size() - 1, -1, -1):
		var entry: Dictionary = _interact_tag_labels[i]
		var lbl: Variant = entry.get("label", null)
		if not is_instance_valid(lbl):
			_interact_tag_labels.remove_at(i)
			continue
		var focused := is_instance_valid(focus_node) and focus_node.is_ancestor_of(lbl as Node)
		tagged = tagged or focused
		(lbl as Label).text = "%s [%s] %s" % [entry.name, key_lbl, entry.verb] if focused else str(entry.name)
		(lbl as Label).modulate = INTERACT_FOCUS_TINT if focused else Color.WHITE
	_show_interact_bubble("" if _interact_focus.is_empty() or tagged else "[%s] %s" % [key_lbl, _interact_focus.verb])

## Floating hint above a focused target that has no name tag (door, chest, core altar).
func _show_interact_bubble(text: String) -> void:
	if not is_instance_valid(_interact_bubble):
		if text.is_empty():
			return
		_interact_bubble = Label.new()
		_interact_bubble.name = "InteractBubble"
		var unshaded := CanvasItemMaterial.new()
		unshaded.light_mode = CanvasItemMaterial.LIGHT_MODE_UNSHADED
		_interact_bubble.material = unshaded
		_interact_bubble.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		_interact_bubble.custom_minimum_size = Vector2(INTERACT_BUBBLE_WIDTH, 0)
		_interact_bubble.scale = Vector2(PORTAL_TAG_SCALE, PORTAL_TAG_SCALE)
		_interact_bubble.z_index = 6
		_interact_bubble.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_interact_bubble.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
		_interact_bubble.add_theme_font_size_override("font_size", 18)
		_interact_bubble.add_theme_color_override("font_color", INTERACT_FOCUS_TINT)
		_interact_bubble.add_theme_color_override("font_outline_color", Color(0.02, 0.04, 0.09, 0.95))
		_interact_bubble.add_theme_constant_override("outline_size", 4)
		PixelCamera.sharpen_control(_interact_bubble, PORTAL_TAG_SCALE, PixelCamera.zoom_for(self))
		props_container.add_child(_interact_bubble)
	_interact_bubble.visible = not text.is_empty()
	if text.is_empty():
		return
	_interact_bubble.text = text
	_interact_bubble.position = (_interact_focus.position as Vector2) + Vector2(-INTERACT_BUBBLE_WIDTH * 0.5 * PORTAL_TAG_SCALE, -52.0)
	if garden and _interact_focus.kind == CORE_ALTAR_KIND:
		_interact_bubble.position.y -= 72

func _is_story_npc(kind: String) -> bool:
	return kind == "star_guide_npc" or kind.begins_with("instructor_")

func _is_themed_lantern(kind: String) -> bool:
	return kind == "origin_lantern" or (kind.begins_with("village_") and kind.ends_with("_lantern"))

func _is_themed_landmark(kind: String) -> bool:
	return kind.begins_with("village_") and kind.ends_with("_landmark")

func _portal_destination(kind: String) -> String:
	match kind:
		"portal_to_sky":
			return SCENE_SKY_CITY
		"portal_to_dungeon":
			return SCENE_DUNGEON
		"portal_to_origin":
			return SCENE_TUTORIAL
		"portal_to_city":
			return SCENE_HUB
	if kind.begins_with(GATE_PREFIX):
		return kind.trim_prefix(GATE_PREFIX)
	return ""

func try_interact_prop(cell: Vector2i, player: Node) -> bool:
	if not placed_props.has(cell):
		return false
	var data: Dictionary = placed_props[cell]
	var kind: String = str(data.get("kind", ""))

	if kind == "job_shrine":
		job_shrine_interacted.emit()
		return true

	if kind == "shop_npc":
		shop_npc_interacted.emit()
		return true

	if kind == "travel_npc":
		if current_scene == Registry.SCENE_SKY_RING:
			status_message.emit("離城請經中央風晶返回天空之城 1。")
			return true
		travel_npc_interacted.emit()
		return true

	if kind == "stash_npc":
		stash_npc_interacted.emit()
		return true

	if kind == "atlas_portal":
		atlas_portal_interacted.emit()
		return true

	if kind == "wild_locked":
		status_message.emit("前方是【%s】，地圖尚未開放。" % Registry.wild(current_scene).next_name)
		return true

	if atlas_instance != null and kind == "portal_to_city":
		atlas_exit_interacted.emit(cell == atlas_instance.plan["exit"])
		return true

	if kind == "portal_to_hub":
		_spawn_hit_particles(tile_to_world(cell), Color("#8ab9fa"))
		return_portal_interacted.emit()
		return true

	if kind == "star_guide_npc":
		star_guide_interacted.emit()
		return true
	if _is_story_npc(kind):
		instructor_interacted.emit(Registry.village(current_scene))
		return true

	var destination := _portal_destination(kind)
	if destination == SCENE_HUB and current_scene == SCENE_TUTORIAL and not tutorial_completed:
		status_message.emit("請先與星環引導者對話，選擇一座村莊出發。")
		return true
	if destination != "":
		var portal_color := Color("#c084fc") if destination == SCENE_DUNGEON else Color("#7ef9ff")
		_spawn_hit_particles(tile_to_world(cell), portal_color)
		scene_change_requested.emit(destination)
		return true

	# Interactive Dungeon Wooden Door (open / close!)
	if kind == "door":
		var is_open: bool = not bool(data.get("opened", false))
		data["opened"] = is_open
		var raw_dspr: Variant = data.get("sprite", null)
		if is_instance_valid(raw_dspr) and raw_dspr is Sprite2D:
			(raw_dspr as Sprite2D).texture = PixelArt.get_tex("door_open" if is_open else "door_closed")
		var raw_col: Variant = data.get("collider", null)
		if is_instance_valid(raw_col) and raw_col is CollisionShape2D:
			(raw_col as CollisionShape2D).disabled = is_open
		update_nav_cell(cell)
		status_message.emit("已開啟木門！" if is_open else "已關閉木門。")
		return true

	if kind != "chest":
		return false
	if data.get("opened", false):
		return true

	var key := _landmark_chest_key(cell)
	if not key.is_empty() and opened_landmark_chests.has(key):
		return true
	data["opened"] = true
	(data.sprite as Sprite2D).texture = PixelArt.get_tex("chest_open")
	var dist := Vector2(cell - CORE_TILE).length()
	var reward: Dictionary
	var experience: int
	var chest_name: String
	if current_scene == SCENE_SKY_CITY and dist > 10.0:
		chest_name = "天空聖殿寶箱"
		experience = 120
		reward = {"core_shard": 1, "slime_core": 3, "high_potion": 1, "gold_coin": randi_range(25, 40)}
	elif dist < 12.0:
		chest_name = "補給寶箱"
		experience = 45
		reward = {"berry": 3, "hp_potion": 1, "novice_club": 1, "gold_coin": randi_range(5, 10)}
	elif dist > 32.0:
		chest_name = "深層遺跡寶箱"
		experience = 100
		reward = {"slime_core": randi_range(2, 3), "novice_dagger": 1, "high_potion": 1, "gold_coin": randi_range(15, 30)}
		if randf() < 0.5:
			reward["core_shard"] = 1
	else:
		chest_name = "洞穴寶箱"
		experience = 75
		reward = {"slime_gel": randi_range(3, 5), "hp_potion": 1, "gold_coin": randi_range(10, 18)}
		if randf() < 0.35:
			reward["novice_dagger"] = 1
	if not key.is_empty():
		opened_landmark_chests[key] = true
		pending_chest_loot[key] = reward.duplicate()
	var pos := tile_to_world(cell)
	_spawn_chest_rewards(pos, key, reward)
	_spawn_hit_particles(pos, Color("#facc15"))
	player.gain_exp(experience)
	spawn_floating_text(pos + Vector2(0, -12), "+%d EXP" % experience, Color("#84efd1"))
	status_message.emit("開啟%s！" % chest_name)
	map_revealed.emit()
	progress_committed.emit()
	return true

func _landmark_chest_key(cell: Vector2i) -> String:
	var offset := cell - CORE_TILE
	if _sky_chest_keys.has(cell):
		cell = _sky_chest_keys[cell]
	elif current_scene != SCENE_DUNGEON or offset != Vector2i(8, 1):
		return ""
	return "%s:%d,%d" % [current_scene, cell.x, cell.y]

func _spawn_chest_rewards(pos: Vector2, key: String, reward: Dictionary) -> void:
	for id: String in reward:
		var drop := spawn_loot(id, int(reward[id]), pos)
		if drop != null and not key.is_empty():
			drop.connect("collected", _on_chest_item_collected.bind(key, id), CONNECT_ONE_SHOT)

func _on_chest_item_collected(key: String, id: String) -> void:
	if pending_chest_loot.has(key):
		pending_chest_loot[key].erase(id)
		if pending_chest_loot[key].is_empty():
			pending_chest_loot.erase(key)
		progress_committed.emit()

func _place_prop(cell: Vector2i, kind: String) -> void:
	if placed_props.has(cell) or has_wall(cell):
		return
	var node := Node2D.new()
	node.position = tile_to_world(cell)
	props_container.add_child(node)

	var main_spr: Node = null
	var collider_shape: CollisionShape2D = null

	if kind == "torch":
		var anim := AnimatedSprite2D.new()
		anim.sprite_frames = PixelArt.get_torch_frames()
		anim.play("burn")
		anim.position = Vector2(0, -6)
		node.add_child(anim)
		main_spr = anim

		var light := PointLight2D.new()
		light.texture = PixelArt.get_light_texture()
		light.color = Color("#ffae42")
		light.energy = 0.22 if not sky_regions.is_empty() else 0.50
		light.texture_scale = 1.9 if not sky_regions.is_empty() else 2.4
		light.shadow_enabled = (current_scene == SCENE_DUNGEON)
		light.shadow_filter = PointLight2D.SHADOW_FILTER_PCF5
		light.shadow_filter_smooth = 2.0
		node.add_child(light)
		_flicker_lights.append({
			"light": light,
			"phase": randf() * TAU,
			"base_energy": light.energy,
			"amp": 0.05 if not sky_regions.is_empty() else 0.08,
			"freq": 7.5,
		})
	elif _portal_destination(kind) != "" or kind == "portal_to_hub":
		var is_hub_portal := kind == "portal_to_hub"
		var destination := "hub_menu" if is_hub_portal else _portal_destination(kind)
		var is_to_sky := destination == SCENE_SKY_CITY or destination == SCENE_HUB or current_scene == SCENE_HUB or is_hub_portal
		var village_theme := Registry.village(current_scene)
		var themed_portal_key := ""
		if not village_theme.is_empty():
			if kind == "portal_to_origin":
				themed_portal_key = str(village_theme.get("return_portal_key", ""))
			elif kind == "portal_to_dungeon":
				themed_portal_key = str(village_theme.get("dungeon_portal_key", ""))
		if kind.begins_with(GATE_PREFIX): # between a village and its wild maps
			var wild_meta := Registry.wild(current_scene if village_theme.is_empty() else destination)
			themed_portal_key = str(Registry.village(wild_meta.village).get("dungeon_portal_key", ""))
		if destination == SCENE_HUB or current_scene == SCENE_HUB:
			themed_portal_key = "village_mage_return_portal"
		var spr := Sprite2D.new()
		if themed_portal_key != "":
			spr.texture = PixelArt.get_tex(themed_portal_key)
			spr.position = Vector2(0, -28)
			spr.scale = Vector2(PORTAL_THEMED_SCALE, PORTAL_THEMED_SCALE)
		else:
			spr.texture = PixelArt.get_tex("sky_crystal" if is_to_sky else "crystal_purple_lg")
			spr.position = Vector2(0, -20)
			var crystal_scale := PORTAL_SKY_CRYSTAL_SCALE if is_to_sky else PORTAL_PURPLE_CRYSTAL_SCALE
			spr.scale = Vector2(crystal_scale, crystal_scale)
		node.add_child(spr)
		main_spr = spr
		_animated_decor.append({
			"node": spr,
			"mode": "pulse",
			"base_scale": spr.scale,
			"phase": randf() * TAU,
		})

		var pl := PointLight2D.new()
		pl.texture = PixelArt.get_light_texture()
		pl.color = Color("#67e8f9") if is_to_sky else Color("#c084fc")
		pl.energy = 0.62 if is_to_sky else 0.34
		if current_scene == SCENE_HUB or not Registry.wild(current_scene).is_empty():
			pl.energy = 0.10 # these paintings are already fully lit
		pl.texture_scale = 2.4 if is_to_sky else 2.0
		if garden:
			_dim_garden_light(pl, "portal")
		node.add_child(pl)
		_flicker_lights.append({
			"light": pl,
			"phase": randf() * TAU,
			"base_energy": pl.energy,
			"amp": 0.08,
			"freq": 4.2,
		})

		var unshaded_mat := CanvasItemMaterial.new()
		unshaded_mat.light_mode = CanvasItemMaterial.LIGHT_MODE_UNSHADED

		var tag_pill := PanelContainer.new()
		var pill_sb := StyleBoxFlat.new()
		pill_sb.bg_color = Color(0.05, 0.08, 0.16, 0.90)
		pill_sb.border_color = Color("#67e8f9") if is_to_sky else Color("#d8b4fe")
		pill_sb.set_border_width_all(2)
		pill_sb.set_corner_radius_all(8)
		pill_sb.content_margin_left = 10
		pill_sb.content_margin_right = 10
		pill_sb.content_margin_top = 3
		pill_sb.content_margin_bottom = 3
		tag_pill.add_theme_stylebox_override("panel", pill_sb)
		tag_pill.material = unshaded_mat
		tag_pill.scale = Vector2(PORTAL_TAG_SCALE, PORTAL_TAG_SCALE)
		tag_pill.position = Vector2(-100.0 * PORTAL_TAG_SCALE, -92.0 if themed_portal_key != "" else -86.0)
		tag_pill.custom_minimum_size = Vector2(200, 30)
		tag_pill.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
		tag_pill.z_index = 6

		var tag := Label.new()
		var tag_name := "返回轉職區"
		if not is_hub_portal:
			var going_back: bool = destination == Registry.wild(current_scene).get("previous", "")
			tag_name = {
				SCENE_SKY_CITY: "天空之城",
				SCENE_DUNGEON: "返回地下城" if not sky_regions.is_empty() else "前往地下城",
				SCENE_TUTORIAL: "前往星環原野" if current_scene == SCENE_HUB else "返回星環原野",
				SCENE_HUB: "返回星環城" if atlas_instance != null else "前往星環城",
			}.get(destination, ("返回%s" if going_back else "前往%s") % get_scene_display_name(destination))
		_register_interact_tag(tag, tag_name, "傳送")
		tag.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		tag.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		tag.material = unshaded_mat
		tag.add_theme_font_size_override("font_size", 18)
		tag.add_theme_color_override("font_color", Color("#e0f2fe") if is_to_sky else Color("#f3e8ff"))
		tag.add_theme_color_override("font_outline_color", Color(0.02, 0.04, 0.09, 0.95))
		tag.add_theme_constant_override("outline_size", 3)
		tag.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
		tag_pill.add_child(tag)
		PixelCamera.sharpen_control(tag_pill, PORTAL_TAG_SCALE, PixelCamera.zoom_for(self))
		node.add_child(tag_pill)

		var sb := StaticBody2D.new()
		sb.collision_layer = 16
		var col := CollisionShape2D.new()
		var rect := RectangleShape2D.new()
		rect.size = Vector2(24, 20)
		col.shape = rect
		sb.add_child(col)
		node.add_child(sb)
		collider_shape = col
		portal_cells[cell] = destination
	elif _is_story_npc(kind) or kind == "travel_npc":
		main_spr = _add_story_npc(node, kind)
		var npc_body := StaticBody2D.new()
		npc_body.collision_layer = 16
		var npc_collision := CollisionShape2D.new()
		var npc_rect := RectangleShape2D.new()
		npc_rect.size = Vector2(24, 17)
		npc_collision.shape = npc_rect
		npc_body.add_child(npc_collision)
		node.add_child(npc_body)
		collider_shape = npc_collision
	elif kind == "door":
		var spr := Sprite2D.new()
		spr.texture = PixelArt.get_tex("door_closed")
		spr.scale = Vector2(0.54, 0.54)
		spr.position = Vector2(0, -6)
		node.add_child(spr)
		main_spr = spr

		var sb := StaticBody2D.new()
		sb.collision_layer = 16
		var col := CollisionShape2D.new()
		var rect := RectangleShape2D.new()
		rect.size = Vector2(28, 24)
		col.shape = rect
		sb.add_child(col)
		node.add_child(sb)
		collider_shape = col
	else:
		var spr := Sprite2D.new()
		var village_theme := Registry.village(current_scene)
		var tex_key := kind
		if kind == "chest":
			tex_key = "chest_closed"
		elif kind == "pot":
			tex_key = "pot_lg" if randf() < 0.55 else "pot_sm"
		elif kind == "crate":
			tex_key = "crate_stack" if randf() < 0.45 else "crate_single"
		elif kind == "job_shrine" and not village_theme.is_empty() and str(village_theme.get("altar_key", "")) != "":
			tex_key = str(village_theme["altar_key"])
		elif kind == "shop_npc" and not village_theme.is_empty() and str(village_theme.get("merchant_key", "")) != "":
			tex_key = str(village_theme["merchant_key"])
		elif kind == "shop_npc" and SCENE_MERCHANT_KEYS.has(current_scene):
			tex_key = SCENE_MERCHANT_KEYS[current_scene]
		spr.texture = PixelArt.get_tex(tex_key)

		if kind == "job_shrine":
			var is_themed_altar := tex_key != "job_shrine"
			spr.position = Vector2(0, -16 if is_themed_altar else -14)
			var rune_light := PointLight2D.new()
			rune_light.texture = PixelArt.get_light_texture()
			rune_light.color = Color("#c4a4ff")
			rune_light.energy = 0.45
			rune_light.texture_scale = 1.8
			spr.add_child(rune_light)
			_flicker_lights.append({
				"light": rune_light,
				"phase": randf() * TAU,
				"base_energy": rune_light.energy,
				"amp": 0.08,
				"freq": 3.8,
			})
			var unshaded_mat := CanvasItemMaterial.new()
			unshaded_mat.light_mode = CanvasItemMaterial.LIGHT_MODE_UNSHADED
			var tag_pill := PanelContainer.new()
			var pill_sb := StyleBoxFlat.new()
			pill_sb.bg_color = Color(0.08, 0.06, 0.16, 0.90)
			pill_sb.border_color = Color("#facc15")
			pill_sb.set_border_width_all(2)
			pill_sb.set_corner_radius_all(8)
			pill_sb.content_margin_left = 10
			pill_sb.content_margin_right = 10
			pill_sb.content_margin_top = 3
			pill_sb.content_margin_bottom = 3
			tag_pill.add_theme_stylebox_override("panel", pill_sb)
			tag_pill.material = unshaded_mat
			tag_pill.scale = Vector2(0.50, 0.50)
			tag_pill.position = Vector2(-46, -58 if is_themed_altar else -54)
			tag_pill.custom_minimum_size = Vector2(180, 30)
			tag_pill.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
			tag_pill.z_index = 6
			var tag := Label.new()
			_register_interact_tag(tag, "轉職祭壇", "轉職")
			tag.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			tag.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
			tag.material = unshaded_mat
			tag.add_theme_font_size_override("font_size", 18)
			tag.add_theme_color_override("font_color", Color("#fef08a"))
			tag.add_theme_color_override("font_outline_color", Color(0.02, 0.04, 0.09, 0.95))
			tag.add_theme_constant_override("outline_size", 3)
			tag.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
			tag_pill.add_child(tag)
			PixelCamera.sharpen_control(tag_pill, 0.50, PixelCamera.zoom_for(self))
			node.add_child(tag_pill)
		elif kind == "shop_npc":
			spr.position = MERCHANT_SPRITE_POS
			var shop_light := PointLight2D.new()
			shop_light.texture = PixelArt.get_light_texture()
			shop_light.color = Color("#fde047")
			shop_light.energy = 0.36 if not sky_regions.is_empty() else 0.52
			if current_scene == SCENE_HUB:
				shop_light.energy = 0.07
			shop_light.texture_scale = 1.9
			if garden:
				_dim_garden_light(shop_light, "shop")
			spr.add_child(shop_light)
			_flicker_lights.append({
				"light": shop_light,
				"phase": randf() * TAU,
				"base_energy": shop_light.energy,
				"amp": 0.06,
				"freq": 4.4,
			})
			var unshaded_mat := CanvasItemMaterial.new()
			unshaded_mat.light_mode = CanvasItemMaterial.LIGHT_MODE_UNSHADED
			var tag_pill := PanelContainer.new()
			var pill_sb := StyleBoxFlat.new()
			pill_sb.bg_color = Color(0.06, 0.13, 0.12, 0.92)
			pill_sb.border_color = Color("#f59e0b")
			pill_sb.set_border_width_all(2)
			pill_sb.set_corner_radius_all(8)
			pill_sb.content_margin_left = 10
			pill_sb.content_margin_right = 10
			pill_sb.content_margin_top = 3
			pill_sb.content_margin_bottom = 3
			tag_pill.add_theme_stylebox_override("panel", pill_sb)
			tag_pill.material = unshaded_mat
			tag_pill.scale = Vector2(0.50, 0.50)
			tag_pill.position = MERCHANT_TAG_POS
			tag_pill.custom_minimum_size = Vector2(180, 30)
			tag_pill.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
			tag_pill.z_index = 6
			var tag := Label.new()
			_register_interact_tag(tag, "補給商人", "交易")
			tag.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			tag.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
			tag.material = unshaded_mat
			tag.add_theme_font_size_override("font_size", 18)
			tag.add_theme_color_override("font_color", Color("#fef08a"))
			tag.add_theme_color_override("font_outline_color", Color(0.02, 0.04, 0.09, 0.95))
			tag.add_theme_constant_override("outline_size", 3)
			tag.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
			tag_pill.add_child(tag)
			PixelCamera.sharpen_control(tag_pill, 0.50, PixelCamera.zoom_for(self))
			node.add_child(tag_pill)
		elif kind == "pillar_intact" or kind == "pillar_broken":
			spr.position = Vector2(0, -8)
		elif kind == "crate" and tex_key == "crate_stack":
			spr.position = Vector2(0, -6)
		elif kind == "chest":
			spr.position = Vector2(0, -4)
		elif kind == "sky_pillar":
			spr.position = Vector2(0, -18)
		elif kind == "sky_pillar_broken":
			spr.position = Vector2(0, -14)
		elif kind == "sky_crystal":
			spr.position = Vector2(0, -12)
		elif kind == "sky_lantern":
			spr.position = Vector2(0, -8)
			if garden:
				var side := signi(cell.x - CORE_TILE.x)
				spr.position = SkyGarden.SIDE_LAMP * Vector2(side, 1) if side else SkyGarden.SOUTH_LAMP
		elif _is_themed_lantern(kind):
			spr.position = Vector2(0, -14)
		elif _is_themed_landmark(kind):
			spr.position = Vector2(0, -28)

		node.add_child(spr)
		main_spr = spr

		if kind == "crystal_blue_lg" or kind == "crystal_blue_md":
			var cl := PointLight2D.new()
			cl.texture = PixelArt.get_light_texture()
			cl.color = Color("#4dabf7")
			cl.energy = 0.36 if kind == "crystal_blue_lg" else 0.25
			cl.texture_scale = 1.8 if kind == "crystal_blue_lg" else 1.3
			node.add_child(cl)
		elif kind == "crystal_purple_lg" or kind == "crystal_purple_md":
			var pl := PointLight2D.new()
			pl.texture = PixelArt.get_light_texture()
			pl.color = Color("#b197fc")
			pl.energy = 0.36 if kind == "crystal_purple_lg" else 0.25
			pl.texture_scale = 1.8 if kind == "crystal_purple_lg" else 1.3
			node.add_child(pl)
		elif kind == "sky_lantern":
			var sl := PointLight2D.new()
			sl.texture = PixelArt.get_light_texture()
			sl.color = Color("#ffbc55") if current_scene == Registry.SCENE_SKY_RING else Color("#7ef9ff")
			if garden:
				sl.position = spr.position
				spr.modulate = Color("#ffe4ad") if current_scene == Registry.SCENE_SKY_RING else Color("#b3efff")
			sl.energy = 0.22
			sl.texture_scale = 1.7
			node.add_child(sl)
			_flicker_lights.append({
				"light": sl,
				"phase": randf() * TAU,
				"base_energy": 0.22,
				"amp": 0.04,
				"freq": 1.6 if current_scene == Registry.SCENE_SKY_RING else 4.5,
			})
		elif _is_themed_lantern(kind):
			var accent: Color = village_theme.get("accent", Registry.ORIGIN_THEME.accent)
			var tl := PointLight2D.new()
			tl.texture = PixelArt.get_light_texture()
			tl.color = accent.lerp(Color("#fff2cc"), 0.55)
			tl.energy = 0.28
			tl.texture_scale = 2.0
			node.add_child(tl)
			_flicker_lights.append({
				"light": tl,
				"phase": randf() * TAU,
				"base_energy": 0.28,
				"amp": 0.04,
				"freq": 4.2,
			})
		elif kind == "sky_crystal":
			var scl := PointLight2D.new()
			scl.texture = PixelArt.get_light_texture()
			scl.color = Color("#67e8f9")
			scl.energy = 0.26
			scl.texture_scale = 2.0
			node.add_child(scl)

		if kind in [
			"pillar_intact", "pillar_broken", "chest", "job_shrine", "shop_npc",
			"sky_pillar", "sky_pillar_broken", "sky_crystal", "sky_lantern"
		]:
			var sb := StaticBody2D.new()
			sb.collision_layer = 16
			var col := CollisionShape2D.new()
			var rect := RectangleShape2D.new()
			rect.size = Vector2(20, 16) if kind == "sky_lantern" else Vector2(24, 20)
			col.shape = rect
			sb.add_child(col)
			node.add_child(sb)
			collider_shape = col

	var prop_entry := {
		"kind": kind,
		"node": node,
		"sprite": main_spr,
		"collider": collider_shape,
		"opened": false,
	}
	placed_props[cell] = prop_entry
	update_nav_cell(cell)

	if kind == "chest":
		var key := _landmark_chest_key(cell)
		if not key.is_empty() and opened_landmark_chests.has(key):
			placed_props[cell]["opened"] = true
			(main_spr as Sprite2D).texture = PixelArt.get_tex("chest_open")
			if pending_chest_loot.has(key):
				_spawn_chest_rewards(tile_to_world(cell), key, pending_chest_loot[key])

func _dim_garden_light(light: PointLight2D, source: String) -> void:
	light.energy = GARDEN_LIGHTS[source][0]
	light.texture_scale = GARDEN_LIGHTS[source][1]

func _add_story_npc(node: Node2D, kind: String) -> Sprite2D:
	var guide := kind == "star_guide_npc"
	var travel := kind == "travel_npc"
	var meta := Registry.village(current_scene)
	var accent: Color = Color("#67e8f9") if travel else (Color("#8ab9fa") if guide else meta.accent)
	var sprite := Sprite2D.new()
	SmoothPixels.apply(sprite)
	sprite.texture = PixelArt.get_tex("star_guide_npc" if travel else kind)
	var npc_scale := NPC_DRUID_INSTRUCTOR_SCALE if kind == "instructor_druid" else NPC_HUMANOID_SCALE
	sprite.scale = Vector2(npc_scale, npc_scale)
	sprite.position.y = -36.0 if kind == "instructor_druid" else -32.0
	node.add_child(sprite)

	var light := PointLight2D.new()
	light.texture = PixelArt.get_light_texture()
	light.color = accent
	light.energy = 0.56 if (guide or travel) else 0.30
	light.texture_scale = 3.2 if (guide or travel) else 2.4
	if garden:
		_dim_garden_light(light, "travel")
	node.add_child(light)

	var plate := PanelContainer.new()
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.04, 0.07, 0.13, 0.92)
	style.border_color = accent
	style.set_border_width_all(2)
	style.set_corner_radius_all(8)
	style.content_margin_left = 10
	style.content_margin_right = 10
	style.content_margin_top = 4
	style.content_margin_bottom = 4
	plate.add_theme_stylebox_override("panel", style)
	plate.scale = Vector2(0.52, 0.52)
	plate.custom_minimum_size = Vector2(236, 32)
	plate.position = Vector2(-61, -94)
	plate.z_index = 6
	plate.mouse_filter = Control.MOUSE_FILTER_IGNORE
	plate.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	var unshaded := CanvasItemMaterial.new()
	unshaded.light_mode = CanvasItemMaterial.LIGHT_MODE_UNSHADED
	plate.material = unshaded

	var label := Label.new()
	var tag_name := str(meta.get("instructor_name", "教官"))
	if guide:
		tag_name = "星環引導者"
	elif travel:
		tag_name = "領域傳送師"
	_register_interact_tag(label, tag_name, "傳送" if travel else "對話")
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.add_theme_font_size_override("font_size", 17)
	label.add_theme_color_override("font_color", Color("#f0f6ff"))
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.use_parent_material = true
	plate.add_child(label)
	PixelCamera.sharpen_control(plate, 0.52, PixelCamera.zoom_for(self))
	node.add_child(plate)
	return sprite

func interact_core(player: Node) -> bool:
	if not is_instance_valid(core_node):
		return false
	if current_scene == SCENE_SKY_CITY:
		sky_progress_requested.emit()
		return true
	if core_is_active:
		if not sky_regions.is_empty():
			status_message.emit("天空風晶紀念碑與遠古核心共鳴中！風之庇護正守護著空島。")
		else:
			status_message.emit("遠古核心已完全覺醒！地心之力正在守護基地。")
		return true
	if player.consume_item("core_shard", 1):
		core_shards_inserted += 1
		_spawn_hit_particles(tile_to_world(CORE_TILE), Color("#38d9a9"))
		if core_shards_inserted >= CORE_SHARDS_REQUIRED:
			core_is_active = true
			if is_instance_valid(core_light):
				core_light.energy = 0.55 if not sky_regions.is_empty() else 1.05
				core_light.texture_scale = 4.0 if not sky_regions.is_empty() else 5.5
				if garden:
					_dim_garden_light(core_light, "core_awake")
			status_message.emit("遠古核心已覺醒！你成功點亮了地心與天空之光！")
			core_activated.emit()
		else:
			status_message.emit("已嵌入遠古核心碎片 (%d/%d)" % [core_shards_inserted, CORE_SHARDS_REQUIRED])
		player.gain_exp(100)
		spawn_floating_text(tile_to_world(CORE_TILE), "+100 EXP", Color("#84efd1"))
		progress_committed.emit()
		return true
	else:
		status_message.emit("核心祭壇需要 %d 個「遠古核心碎片」啟動（目前 %d/%d）。請探索地下迷宮或天空外島寶箱！" % [CORE_SHARDS_REQUIRED, core_shards_inserted, CORE_SHARDS_REQUIRED])
		return false

## Moves out of the way of damage numbers: upwards, or downwards with `yield_down`.
func spawn_floating_text(pos: Vector2, text: String, col: Color, font_size: int = 16, yield_down: bool = false) -> void:
	if not is_instance_valid(props_container):
		return
	var floating := FloatingText.new()
	props_container.add_child(floating)
	floating.global_position = pos
	floating.show_message(text, col, font_size, yield_down)

func spawn_loot(item_id: String, amount: int, pos: Vector2, pickup_delay: float = 0.25, item_instance: Dictionary = {}) -> Area2D:
	if not is_instance_valid(loot_container):
		return null
	var drop := Area2D.new()
	drop.set_script(LootDropScript)
	drop.setup(item_id, amount, pos, pickup_delay, item_instance)
	loot_container.add_child(drop)
	return drop

func spawn_equipment_loot(item_instance: Dictionary, pos: Vector2, pickup_delay: float = 0.25) -> Area2D:
	if item_instance.is_empty():
		return null
	return spawn_loot(str(item_instance.get("id", "")), 1, pos, pickup_delay, item_instance)

func _spawn_hit_particles(pos: Vector2, col: Color) -> void:
	if not is_instance_valid(props_container):
		return
	var p := CPUParticles2D.new()
	p.position = pos
	p.emitting = true
	p.one_shot = true
	p.explosiveness = 0.9
	p.amount = 10
	p.lifetime = 0.35
	p.direction = Vector2(0, -1)
	p.spread = 180.0
	p.initial_velocity_min = 42.0
	p.initial_velocity_max = 115.0
	p.scale_amount_min = 3.0
	p.scale_amount_max = 5.5
	p.color = col
	p.finished.connect(p.queue_free)
	props_container.add_child(p)

func get_open_spawn_cells(min_dist: float, max_dist: float) -> Array[Vector2i]:
	var result: Array[Vector2i] = []
	if not sky_regions.is_empty():
		for cell: Vector2i in sky_walkable_cells.keys():
			if is_safe_cell(cell) or not is_cell_walkable_for_bot(cell):
				continue
			var d := Vector2(cell - CORE_TILE).length()
			if d >= min_dist and d <= max_dist:
				result.append(cell)
		return result

	for y in range(2, MAP_H - 2):
		for x in range(2, MAP_W - 2):
			var cell := Vector2i(x, y)
			if has_wall(cell) or has_barrier(cell) or placed_props.has(cell) or water_cells.has(cell):
				continue
			var d := Vector2(cell - CORE_TILE).length()
			if d >= min_dist and d <= max_dist:
				result.append(cell)
	return result
