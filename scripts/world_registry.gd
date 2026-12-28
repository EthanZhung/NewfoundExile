class_name WorldRegistry
extends RefCounted

const SCENE_TUTORIAL := "star_ring_origin"
const SCENE_DUNGEON := "dungeon"
const SCENE_SKY_CITY := "sky_city"
const SCENE_SKY_RING := "sky_city_2"
const SCENE_HUB := "star_ring_city"
## DUN-004: the random dungeon opened with an atlas. Exists only while World holds an instance.
const SCENE_ATLAS := "atlas_dungeon"

enum OnboardingPhase {
	TUTORIAL_MOVE,
	GUIDE_TO_NPC,
	IN_DIALOGUE,
	SELECT_VILLAGE,
	TELEPORTING,
	COMPLETED,
}

const ORIGIN_THEME: Dictionary = {
	"scene_id": SCENE_TUTORIAL,
	"floor_key": "origin_floor",
	"wall_key": "origin_wall",
	"edge_prefix": "origin",
	"bridge_prefix": "",
	"lantern_key": "origin_lantern",
	"accent": Color("#8ab9fa"),
}

const VILLAGES: Array[Dictionary] = [
	{"scene_id": "village_warrior", "village_name": "鐵誓營地", "region_name": "赤岩高原",
		"job_id": "warrior", "instructor_name": "劍士教官", "job_theme": "劍士", "accent": Color("#fb927d"),
		"summary": "在赤岩防線練習近身作戰，學習擋在同伴前方。",
		"floor_key": "village_warrior_floor", "wall_key": "village_warrior_wall", "prop_key": "instructor_warrior",
		"edge_prefix": "village_warrior", "bridge_prefix": "",
		"lantern_key": "village_warrior_lantern", "altar_key": "village_warrior_altar",
		"merchant_key": "village_warrior_merchant", "landmark_key": "village_warrior_landmark",
		"return_portal_key": "village_warrior_return_portal", "dungeon_portal_key": "village_warrior_dungeon_portal"},
	{"scene_id": "village_ninja", "village_name": "暮影聚落", "region_name": "幽影林地",
		"job_id": "ninja", "instructor_name": "忍者教官", "job_theme": "忍者", "accent": Color("#a7a2fa"),
		"summary": "在林間暗徑觀察敵情，練習靈活走位與短兵器。",
		"floor_key": "village_ninja_floor", "wall_key": "village_ninja_wall", "prop_key": "instructor_ninja",
		"edge_prefix": "village_ninja", "bridge_prefix": "",
		"lantern_key": "village_ninja_lantern", "altar_key": "village_ninja_altar",
		"merchant_key": "village_ninja_merchant", "landmark_key": "village_ninja_landmark",
		"return_portal_key": "village_ninja_return_portal", "dungeon_portal_key": "village_ninja_dungeon_portal"},
	{"scene_id": "village_lancer", "village_name": "風矛前哨", "region_name": "蒼風草原",
		"job_id": "lancer", "instructor_name": "槍騎兵教官", "job_theme": "槍騎兵", "accent": Color("#e1d580"),
		"summary": "在開闊草原掌握出手距離，練習突刺與牽制。",
		"floor_key": "village_lancer_floor", "wall_key": "village_lancer_wall", "prop_key": "instructor_lancer",
		"edge_prefix": "village_lancer", "bridge_prefix": "",
		"lantern_key": "village_lancer_lantern", "altar_key": "village_lancer_altar",
		"merchant_key": "village_lancer_merchant", "landmark_key": "village_lancer_landmark",
		"return_portal_key": "village_lancer_return_portal", "dungeon_portal_key": "village_lancer_dungeon_portal"},
	{"scene_id": "village_mechanist", "village_name": "銅輪工坊", "region_name": "齒輪荒原",
		"job_id": "mechanist", "instructor_name": "機械師教官", "job_theme": "機械師", "accent": Color("#f0ba72"),
		"summary": "在工坊研究機巧，從工具與裝備找出開路的方法。",
		"floor_key": "village_mechanist_floor", "wall_key": "village_mechanist_wall", "prop_key": "instructor_mechanist",
		"edge_prefix": "village_mechanist", "bridge_prefix": "",
		"lantern_key": "village_mechanist_lantern", "altar_key": "village_mechanist_altar",
		"merchant_key": "village_mechanist_merchant", "landmark_key": "village_mechanist_landmark",
		"return_portal_key": "village_mechanist_return_portal", "dungeon_portal_key": "village_mechanist_dungeon_portal"},
	{"scene_id": "village_druid", "village_name": "古木庇護所", "region_name": "翡翠森境",
		"job_id": "druid", "instructor_name": "德魯伊教官", "job_theme": "德魯伊", "accent": Color("#8be6a2"),
		"summary": "在古木之下聽懂森林的變化，學習以自然之力守護據點。",
		"floor_key": "village_druid_floor", "wall_key": "village_druid_wall", "prop_key": "instructor_druid",
		"edge_prefix": "village_druid", "bridge_prefix": "",
		"lantern_key": "village_druid_lantern", "altar_key": "village_druid_altar",
		"merchant_key": "village_druid_merchant", "landmark_key": "village_druid_landmark",
		"return_portal_key": "village_druid_return_portal", "dungeon_portal_key": "village_druid_dungeon_portal"},
	{"scene_id": "village_mage", "village_name": "星塔村", "region_name": "星輝群峰",
		"job_id": "mage", "instructor_name": "魔法師教官", "job_theme": "魔法師", "accent": Color("#d6a3fb"),
		"summary": "登上星塔研讀符文，理解如何凝聚並控制法術。",
		"floor_key": "village_mage_floor", "wall_key": "village_mage_wall", "prop_key": "instructor_mage",
		"edge_prefix": "village_mage", "bridge_prefix": "village_mage",
		"lantern_key": "village_mage_lantern", "altar_key": "village_mage_altar",
		"merchant_key": "village_mage_merchant", "landmark_key": "village_mage_landmark",
		"return_portal_key": "village_mage_return_portal", "dungeon_portal_key": "village_mage_dungeon_portal"},
]

## Wild maps that can be entered. "previous" is where the return portal leads; when that is a
## village, "gate" is the cell (from CORE_TILE) of the portal in it. "next" may still be unbuilt
## and is missing on boss maps.
## Pictures and grid come from tools/import_wild_maps.py, monsters from enemies_config.json.
const WILD_MAPS: Array[Dictionary] = [
	{"scene_id": "wild_red_rock_1", "name": "赤岩峽谷 I", "village": "village_warrior",
		"previous": "village_warrior", "gate": Vector2i(15, -1),
		"next": "wild_red_rock_2", "next_name": "赤岩部落外圍 II"},
	{"scene_id": "wild_starlight_1", "name": "星霧林徑 I", "village": "village_mage",
		"previous": "village_mage", "gate": Vector2i(-11, 0),
		"next": "wild_starlight_2", "next_name": "浮空學院外廊 II"},
	{"scene_id": "wild_starlight_2", "name": "浮空學院外廊 II", "village": "village_mage",
		"previous": "wild_starlight_1", "next": "wild_starlight_boss", "next_name": "不死法師聖壇"},
	{"scene_id": "wild_starlight_boss", "name": "不死法師聖壇", "village": "village_mage",
		"previous": "wild_starlight_2"},
	{"scene_id": "wild_emerald_1", "name": "翡翠草原 I", "village": "village_druid",
		"previous": "village_druid", "gate": Vector2i(9, 3),
		"next": "wild_emerald_2", "next_name": "暗蝕古林 II"},
	{"scene_id": "wild_emerald_2", "name": "暗蝕古林 II", "village": "village_druid",
		"previous": "wild_emerald_1", "next": "wild_emerald_boss", "next_name": "狂暴巨熊秘境"},
	{"scene_id": "wild_emerald_boss", "name": "狂暴巨熊秘境", "village": "village_druid",
		"previous": "wild_emerald_2"},
	{"scene_id": "wild_shadow_1", "name": "漆黑密林 I", "village": "village_ninja",
		"previous": "village_ninja", "gate": Vector2i(6, -5),
		"next": "wild_shadow_2", "next_name": "詭譎石像道 II"},
	{"scene_id": "wild_shadow_2", "name": "詭譎石像道 II", "village": "village_ninja",
		"previous": "wild_shadow_1", "next": "wild_shadow_boss", "next_name": "妖刀幽谷"},
	{"scene_id": "wild_shadow_boss", "name": "妖刀幽谷", "village": "village_ninja",
		"previous": "wild_shadow_2"},
	{"scene_id": "wild_azure_1", "name": "深山竹林 I", "village": "village_lancer",
		"previous": "village_lancer", "gate": Vector2i(-6, 0),
		"next": "wild_azure_2", "next_name": "武道高地 II"},
	{"scene_id": "wild_azure_2", "name": "武道高地 II", "village": "village_lancer",
		"previous": "wild_azure_1", "next": "wild_azure_boss", "next_name": "山賊頭目營寨"},
	{"scene_id": "wild_azure_boss", "name": "山賊頭目營寨", "village": "village_lancer",
		"previous": "wild_azure_2"},
	{"scene_id": "wild_gear_1", "name": "蒸汽外區 I", "village": "village_mechanist",
		"previous": "village_mechanist", "gate": Vector2i(6, 5),
		"next": "wild_gear_2", "next_name": "鋼鐵廢廠 II"},
	{"scene_id": "wild_gear_2", "name": "鋼鐵廢廠 II", "village": "village_mechanist",
		"previous": "wild_gear_1", "next": "wild_gear_boss", "next_name": "機樞反應廣場"},
	{"scene_id": "wild_gear_boss", "name": "機樞反應廣場", "village": "village_mechanist",
		"previous": "wild_gear_2"},
]

const STAR_GUIDE_PAGES: Array[Dictionary] = [
	{"chapter": "一、星環大陸", "text": "很久以前，星光落在大陸中央，刻出一道環形印記。旅人循著那圈光找到彼此，在它周圍修路、築屋，給這片土地取名為星環大陸。"},
	{"chapter": "二、暗潮降臨", "text": "後來，地底裂縫湧出暗潮。沿路的燈塔先後熄滅，村落之間的道路也被切斷。人們帶著能帶走的物資，退往仍看得見星光的地方。"},
	{"chapter": "三、六位教官", "text": "六位教官分赴防線：劍士守住赤岩山口，忍者巡查林徑，槍騎兵護送草原車隊。機械師修起工事，德魯伊照護林地的傷者，魔法師則讓群峰的星塔重新亮起。"},
	{"chapter": "四、六座庇護村莊", "text": "撤離的人在防線後紮營。赤岩的鐵誓營地、林中的暮影聚落、草原的風矛前哨，加上銅輪工坊、古木庇護所和星塔村，逐漸成為旅人可以補給、練習與休息的地方。"},
	{"chapter": "五、選擇啟程", "text": "六座村莊都願意接待你。挑一位你想拜訪的教官，我會啟動星環，把你送到當地。抵達後可以補給、向教官請教，也可以從村裡的傳送門前往地下城。"},
]

static var _layout_cache: Dictionary = {}
static var SCENES: Dictionary = _build_scenes()

static func is_valid_scene(scene_id: String) -> bool:
	return SCENES.has(scene_id)

static func scene(scene_id: String) -> Dictionary:
	return SCENES.get(scene_id, {})

## What a save may name: an atlas dungeon is gone once the game closes, so it counts as the city.
static func save_scene_id(scene_id: String) -> String:
	return SCENE_HUB if scene_id == SCENE_ATLAS else scene_id

## Scenes without monsters: the tutorial field, the hub city and the six villages.
static func is_safe_scene(scene_id: String) -> bool:
	return scene_id == SCENE_TUTORIAL or scene_id == SCENE_HUB or not village(scene_id).is_empty()

static func village(scene_id: String) -> Dictionary:
	return scene(scene_id).get("village", {})

## The WILD_MAPS row of a wild map, or {} for every other scene.
static func wild(scene_id: String) -> Dictionary:
	return scene(scene_id).get("wild", {})

static func village_for_job(job_id: String) -> Dictionary:
	for meta: Dictionary in VILLAGES:
		if str(meta.get("job_id", "")) == job_id:
			return meta
	return {}

static func get_map_layout(scene_id: String) -> Dictionary:
	if _layout_cache.has(scene_id):
		return _layout_cache[scene_id]
	var res_path := "res://assets/maps/layouts/%s.json" % scene_id
	var abs_path := ProjectSettings.globalize_path(res_path)
	var txt := ""
	if FileAccess.file_exists(res_path):
		txt = FileAccess.get_file_as_string(res_path)
	elif FileAccess.file_exists(abs_path):
		txt = FileAccess.get_file_as_string(abs_path)
	if txt == "":
		_layout_cache[scene_id] = {}
		return {}
	var parsed: Variant = JSON.parse_string(txt)
	if not (parsed is Dictionary):
		_layout_cache[scene_id] = {}
		return {}
	var raw: Dictionary = parsed
	var walkable: Array[Vector2i] = []
	for pt in raw.get("walkable", []):
		if pt is Array and pt.size() >= 2:
			walkable.append(Vector2i(int(pt[0]), int(pt[1])))
	var boundary_tiles: Array[Dictionary] = []
	for b in raw.get("boundary_tiles", []):
		if b is Array and b.size() >= 3:
			boundary_tiles.append({"offset": Vector2i(int(b[0]), int(b[1])), "dir": str(b[2])})
	var outer_barriers: Array[Vector2i] = []
	for ob in raw.get("outer_barriers", []):
		if ob is Array and ob.size() >= 2:
			outer_barriers.append(Vector2i(int(ob[0]), int(ob[1])))
	var lights: Array[Vector2i] = []
	for lt in raw.get("lights", []):
		if lt is Array and lt.size() >= 2:
			lights.append(Vector2i(int(lt[0]), int(lt[1])))
	var bridge: Array[Dictionary] = []
	for br in raw.get("bridge", []):
		if br is Array and br.size() >= 3:
			bridge.append({"offset": Vector2i(int(br[0]), int(br[1])), "part": str(br[2])})
	var landmarks: Dictionary = {}
	var raw_lm: Variant = raw.get("landmarks_and_interactions", {})
	if raw_lm is Dictionary:
		for key: String in raw_lm.keys():
			var val: Variant = raw_lm[key]
			if val is Array and val.size() >= 2:
				landmarks[key] = Vector2i(int(val[0]), int(val[1]))
	var layout := {
		"scene_id": str(raw.get("scene_id", scene_id)),
		"walkable": walkable,
		"boundary_tiles": boundary_tiles,
		"outer_barriers": outer_barriers,
		"lights": lights,
		"bridge": bridge,
		"landmarks": landmarks,
		"ground": raw.get("ground", {}),
		"overlays": raw.get("overlays", []),
		"monster_spawns": raw.get("monster_spawns", []),
	}
	_layout_cache[scene_id] = layout
	return layout

static func _layout_spawn_offset(scene_id: String, fallback: Vector2i) -> Vector2i:
	var layout := get_map_layout(scene_id)
	var landmarks: Dictionary = layout.get("landmarks", {})
	if landmarks.has("spawn") and landmarks["spawn"] is Vector2i:
		return landmarks["spawn"]
	return fallback

static func _build_scenes() -> Dictionary:
	var scenes := {
		SCENE_DUNGEON: {
			"display_name": "地下城", "accent": Color("#5eead4"),
			"light_color": Color(0.24, 0.27, 0.36, 1.0),
			"sky_gradient": PackedColorArray([Color("#090d16"), Color("#111827"), Color("#0b101c")]),
			"sky_gradient_offsets": PackedFloat32Array([0.0, 0.5, 1.0]),
			"lantern_energy": 0.56, "lantern_color": Color("#ffd699"), "lantern_shadows": true,
			"reveal_radius": 10, "has_enemies": true, "has_boss": true, "has_bots": true,
			"minimap_zoomed": false, "spawn_offset": Vector2i(0, 2),
		},
		SCENE_SKY_CITY: {
			"display_name": "天空之城 1", "accent": Color("#7dd3fc"),
			"light_color": Color(0.88, 0.93, 1.0, 1.0),
			"sky_gradient": PackedColorArray([Color("#4fa3f7"), Color("#86cbfc"), Color("#c7e9ff"), Color("#eef8ff")]),
			"sky_gradient_offsets": PackedFloat32Array([0.0, 0.42, 0.78, 1.0]),
			"lantern_energy": 0.12, "lantern_color": Color("#dff6ff"), "lantern_shadows": false,
			"reveal_radius": 48, "has_enemies": true, "has_boss": false, "has_bots": true,
			"minimap_zoomed": true, "spawn_offset": Vector2i(0, 3),
		},
		SCENE_TUTORIAL: _safe_scene("星環原野", Color("#8ab9fa"), _layout_spawn_offset(SCENE_TUTORIAL, Vector2i(-6, 1))),
	}
	var ring: Dictionary = scenes[SCENE_SKY_CITY].duplicate(true)
	ring["display_name"] = "天空之城 2"
	ring["has_bots"] = false
	ring["has_enemies"] = false
	ring["accent"] = Color("#ffcd8d")
	ring["sky_gradient"] = PackedColorArray([Color("#946baf"), Color("#fba08b"), Color("#ffc59d"), Color("#ad91cd")])
	scenes[SCENE_SKY_RING] = ring
	scenes[SCENE_TUTORIAL]["fit_camera_to_ground"] = true
	var hub := _safe_scene("星環城", Color("#7dd3fc"), _layout_spawn_offset(SCENE_HUB, Vector2i(0, 3)))
	# The city is one painting that already has its own light and shadow.
	hub["light_color"] = Color.WHITE
	hub["lantern_energy"] = 0.0
	hub["fit_camera_to_ground"] = true
	scenes[SCENE_HUB] = hub
	var atlas := _safe_scene("輿圖副本", Color("#67e8f9"), Vector2i.ZERO) # spawn comes from the instance
	atlas["has_enemies"] = true
	atlas["minimap_zoomed"] = false
	atlas["reveal_radius"] = 9
	scenes[SCENE_ATLAS] = atlas
	for meta: Dictionary in VILLAGES:
		var entry := _safe_scene(meta.village_name, meta.accent, _layout_spawn_offset(meta.scene_id, Vector2i(0, 2)))
		entry["village"] = meta
		entry["fit_camera_to_ground"] = true
		scenes[meta.scene_id] = entry
	for meta: Dictionary in WILD_MAPS:
		var accent: Color = (scenes[meta.village]["village"] as Dictionary).accent
		var entry := _safe_scene(meta.name, accent, _layout_spawn_offset(meta.scene_id, Vector2i.ZERO))
		entry["wild"] = meta
		entry["has_enemies"] = true
		entry["fit_camera_to_ground"] = true
		entry["light_color"] = Color.WHITE # painted with its own light, like the city
		entry["lantern_energy"] = 0.0
		scenes[meta.scene_id] = entry
	return scenes

static func _safe_scene(display_name: String, accent: Color, spawn_offset: Vector2i) -> Dictionary:
	return {
		"display_name": display_name, "accent": accent,
		"light_color": Color("#d7e0ef").lerp(accent, 0.10),
		"sky_gradient": PackedColorArray([Color("#0b1224"), accent.darkened(0.70), accent.darkened(0.84)]),
		"sky_gradient_offsets": PackedFloat32Array([0.0, 0.52, 1.0]),
		"lantern_energy": 0.22, "lantern_color": accent.lightened(0.30), "lantern_shadows": false,
		"reveal_radius": 24, "has_enemies": false, "has_boss": false, "has_bots": false,
		"minimap_zoomed": true, "spawn_offset": spawn_offset,
	}
