extends Node

var _cache: Dictionary = {}
var _sharp_cache: Dictionary = {} # 2x pictures by key, null where there is none
var _light_tex: Texture2D = null
var _shadow_tex: Texture2D = null
var _char_frames_cache: Dictionary = {}
var _summon_frames_cache: Dictionary = {}
var _torch_frames: SpriteFrames = null
var _swing_poses: Dictionary = {}
var _swing_poses_loaded: bool = false
var _weapon_grips: Dictionary = {}
var _weapon_grips_loaded: bool = false
var _hd_set_keys: Array[String] = []
var _motion_dup_seq: int = 0
var hd_art: Dictionary = {} # data/config/hd_art.json once it is read

const HdArt = preload("res://scripts/core/hd_art.gd")
const CHARACTERS_DIR := "res://assets/characters/v2/"
const HD_CHARACTERS_DIR := "res://assets/characters/v2_hd/"
const HD_SETS_KEPT := 8
const HD_ART_CONFIG := "res://data/config/hd_art.json"

const DIRS8: Array[String] = ["s", "sw", "w", "nw", "n", "ne", "e", "se"]
const DIRS4: Array[String] = ["s", "e", "n", "w"]

const SUMMON_ASSET_DIRS: Dictionary = {
	"mechanist_bot": "res://assets/characters/summons/mechanist_bot",
	"druid_archangel": "res://assets/characters/summons/druid_archangel",
	"druid_wolf": "res://assets/characters/summons/druid_wolf",
}

const V2_PORTRAIT_DIR_MAP: Dictionary = {
	"swordsman": "warrior",
	"novice": "novice",
	"scout": "scout",
	"wind_mage": "wind_mage",
	"warrior": "warrior",
	"ninja": "ninja",
	"lancer": "lancer",
	"mechanist": "mechanist",
	"druid": "druid",
	"mage": "mage",
}

const CHARACTER_JOB_ORDER: Array[String] = [
	"warrior", "ninja", "lancer", "mechanist", "druid", "mage",
	"novice", "swordsman", "scout", "wind_mage",
]

const CHARACTER_JOBS: Dictionary = {
	"swordsman": {
		"name": "劍士",
		"dir": "res://assets/characters/swordsman",
		"unarmed_dir": "res://assets/characters/swordsman_unarmed",
		"has_gender": false,
		"supports_gender": false,
		"default_gender": "male",
		"canvas_size": Vector2i(110, 99),
		"anchor": Vector2i(55, 88),
		"sprite_offset": Vector2(0, -25),
		"sprite_scale": Vector2(0.84, 0.84),
		"has_attack": true,
		"in_sprite_weapon": true,
		"idle_source": "attack",
		"jump_fps": 11.5,
		"attack_fps": 13.0,
		"portrait": "res://assets/characters/swordsman/portrait.png",
	},
	"scout": {
		"name": "斥候",
		"dir": "res://assets/characters/scout",
		"unarmed_dir": "res://assets/characters/scout_unarmed",
		"has_gender": false,
		"supports_gender": false,
		"default_gender": "female",
		"canvas_size": Vector2i(110, 99),
		"anchor": Vector2i(55, 88),
		"sprite_offset": Vector2(0, -25),
		"sprite_scale": Vector2(0.84, 0.84),
		"has_attack": true,
		"in_sprite_weapon": true,
		"idle_source": "attack",
		"jump_fps": 11.5,
		"attack_fps": 13.0,
		"portrait": "res://assets/characters/scout/portrait.png",
	},
	"wind_mage": {
		"name": "風術師",
		"dir": "res://assets/characters/wind_mage",
		"unarmed_dir": "res://assets/characters/wind_mage_unarmed",
		"has_gender": false,
		"supports_gender": false,
		"default_gender": "female",
		"canvas_size": Vector2i(110, 99),
		"anchor": Vector2i(55, 88),
		"sprite_offset": Vector2(0, -25),
		"sprite_scale": Vector2(0.84, 0.84),
		"has_attack": true,
		"in_sprite_weapon": true,
		"idle_source": "attack",
		"jump_fps": 11.5,
		"attack_fps": 13.0,
		"portrait": "res://assets/characters/wind_mage/portrait.png",
	},
	"novice": {
		"name": "初心者",
		"dir": "res://assets/characters/novice",
		"unarmed_dir": "res://assets/characters/novice",
		"sprite_frames_path": "res://assets/characters/v2/novice/%s/sprite_frames.tres",
		"has_gender": true,
		"supports_gender": true,
		"default_gender": "male",
		"canvas_size": Vector2i(110, 99),
		"anchor": Vector2i(55, 88),
		"sprite_offset": Vector2(0, -25),
		"sprite_scale": Vector2(0.84, 0.84),
		"has_attack": true,
		"in_sprite_weapon": false,
		"idle_source": "jump",
		"jump_fps": 11.5,
		"attack_fps": 11.0,
		"portrait": "res://assets/characters/v2/portraits/novice/male.png",
	},
	"warrior": {
		"name": "劍士",
		"dir": "res://assets/characters/v2/warrior/male",
		"unarmed_dir": "res://assets/characters/v2/warrior/male",
		"sprite_frames_path": "res://assets/characters/v2/warrior/%s/sprite_frames.tres",
		"motion_frames_path": "res://assets/characters/v2/warrior/%s_sword_motions/sprite_frames.tres", # WAR-WALK-01: only the clips below; the others have the sword drawn in the hand
		"motion_clips": "die_",
		"has_gender": true,
		"supports_gender": true,
		"default_gender": "male",
		"canvas_size": Vector2i(110, 99),
		"anchor": Vector2i(55, 88),
		"sprite_offset": Vector2(0, -25),
		"sprite_scale": Vector2(0.84, 0.84),
		"has_attack": true,
		"in_sprite_weapon": false,
		"idle_source": "jump",
		"jump_fps": 11.5,
		"attack_fps": 12.0,
		"portrait": "res://assets/characters/v2/portraits/warrior/male.png",
	},
	"ninja": {
		"name": "忍者",
		"dir": "res://assets/characters/v2/ninja/male",
		"unarmed_dir": "res://assets/characters/v2/ninja/male",
		"sprite_frames_path": "res://assets/characters/v2/ninja/%s/sprite_frames.tres",
		"has_gender": true,
		"supports_gender": true,
		"default_gender": "male",
		"canvas_size": Vector2i(110, 99),
		"anchor": Vector2i(55, 88),
		"sprite_offset": Vector2(0, -25),
		"sprite_scale": Vector2(0.84, 0.84),
		"has_attack": true,
		"in_sprite_weapon": false,
		"idle_source": "jump",
		"jump_fps": 11.5,
		"attack_fps": 13.0,
		"portrait": "res://assets/characters/v2/portraits/ninja/male.png",
	},
	"lancer": {
		"name": "槍騎兵",
		"dir": "res://assets/characters/v2/lancer/male",
		"unarmed_dir": "res://assets/characters/v2/lancer/male",
		"sprite_frames_path": "res://assets/characters/v2/lancer/%s/sprite_frames.tres",
		"has_gender": true,
		"supports_gender": true,
		"default_gender": "male",
		"canvas_size": Vector2i(110, 99),
		"anchor": Vector2i(55, 88),
		"sprite_offset": Vector2(0, -25),
		"sprite_scale": Vector2(0.84, 0.84),
		"has_attack": true,
		"in_sprite_weapon": false,
		"idle_source": "jump",
		"jump_fps": 11.5,
		"attack_fps": 12.5,
		"portrait": "res://assets/characters/v2/portraits/lancer/male.png",
	},
	"mechanist": {
		"name": "機械師",
		"dir": "res://assets/characters/v2/mechanist/male",
		"unarmed_dir": "res://assets/characters/v2/mechanist/male",
		"sprite_frames_path": "res://assets/characters/v2/mechanist/%s/sprite_frames.tres",
		"has_gender": true,
		"supports_gender": true,
		"default_gender": "male",
		"canvas_size": Vector2i(110, 99),
		"anchor": Vector2i(55, 88),
		"sprite_offset": Vector2(0, -25),
		"sprite_scale": Vector2(0.84, 0.84),
		"has_attack": true,
		"in_sprite_weapon": false,
		"idle_source": "jump",
		"jump_fps": 11.5,
		"attack_fps": 12.5,
		"portrait": "res://assets/characters/v2/portraits/mechanist/male.png",
	},
	"druid": {
		"name": "德魯伊",
		"dir": "res://assets/characters/v2/druid/male",
		"unarmed_dir": "res://assets/characters/v2/druid/male",
		"sprite_frames_path": "res://assets/characters/v2/druid/%s/sprite_frames.tres",
		"skill_frames_path": "res://assets/characters/v2/druid/%s_skills/sprite_frames.tres", # DRU-SK-01
		"motion_frames_path": "res://assets/characters/v2/druid/%s_motions/sprite_frames.tres", # DRU-WALK-01: these clips replace the 6-frame ones
		"has_gender": true,
		"supports_gender": true,
		"default_gender": "female",
		"canvas_size": Vector2i(110, 99),
		"anchor": Vector2i(55, 88),
		"sprite_offset": Vector2(0, -25),
		"sprite_scale": Vector2(0.84, 0.84),
		"has_attack": true,
		"in_sprite_weapon": true, # WP-005: 法杖／魔導書畫在角色美術內
		"idle_source": "jump",
		"jump_fps": 11.5,
		"attack_fps": 11.5,
		"portrait": "res://assets/characters/v2/portraits/druid/female.png",
	},
	"mage": {
		"name": "魔法師",
		"dir": "res://assets/characters/v2/mage/male",
		"unarmed_dir": "res://assets/characters/v2/mage/male",
		"sprite_frames_path": "res://assets/characters/v2/mage/%s/sprite_frames.tres",
		"has_gender": true,
		"supports_gender": true,
		"default_gender": "male",
		"canvas_size": Vector2i(110, 99),
		"anchor": Vector2i(55, 88),
		"sprite_offset": Vector2(0, -25),
		"sprite_scale": Vector2(0.84, 0.84),
		"has_attack": true,
		"in_sprite_weapon": true, # WP-005: 法杖／魔導書畫在角色美術內
		"idle_source": "jump",
		"jump_fps": 11.5,
		"attack_fps": 11.5,
		"portrait": "res://assets/characters/v2/portraits/mage/male.png",
	},
}

const TILE_ASSET_MAP: Dictionary = {
	"origin_floor": "res://assets/onboarding/origin_floor.png",
	"origin_wall": "res://assets/onboarding/origin_wall.png",
	"origin_edge_e": "res://assets/onboarding/origin_edge_e.png",
	"origin_edge_n": "res://assets/onboarding/origin_edge_n.png",
	"origin_edge_ne": "res://assets/onboarding/origin_edge_ne.png",
	"origin_edge_nw": "res://assets/onboarding/origin_edge_nw.png",
	"origin_edge_s": "res://assets/onboarding/origin_edge_s.png",
	"origin_edge_se": "res://assets/onboarding/origin_edge_se.png",
	"origin_edge_sw": "res://assets/onboarding/origin_edge_sw.png",
	"origin_edge_w": "res://assets/onboarding/origin_edge_w.png",
	"village_warrior_floor": "res://assets/villages/tiles/village_warrior_floor.png",
	"village_warrior_wall": "res://assets/villages/tiles/village_warrior_wall.png",
	"village_warrior_edge_e": "res://assets/villages/tiles/village_warrior_edge_e.png",
	"village_warrior_edge_n": "res://assets/villages/tiles/village_warrior_edge_n.png",
	"village_warrior_edge_ne": "res://assets/villages/tiles/village_warrior_edge_ne.png",
	"village_warrior_edge_nw": "res://assets/villages/tiles/village_warrior_edge_nw.png",
	"village_warrior_edge_s": "res://assets/villages/tiles/village_warrior_edge_s.png",
	"village_warrior_edge_se": "res://assets/villages/tiles/village_warrior_edge_se.png",
	"village_warrior_edge_sw": "res://assets/villages/tiles/village_warrior_edge_sw.png",
	"village_warrior_edge_w": "res://assets/villages/tiles/village_warrior_edge_w.png",
	"village_ninja_floor": "res://assets/villages/tiles/village_ninja_floor.png",
	"village_ninja_wall": "res://assets/villages/tiles/village_ninja_wall.png",
	"village_ninja_edge_e": "res://assets/villages/tiles/village_ninja_edge_e.png",
	"village_ninja_edge_n": "res://assets/villages/tiles/village_ninja_edge_n.png",
	"village_ninja_edge_ne": "res://assets/villages/tiles/village_ninja_edge_ne.png",
	"village_ninja_edge_nw": "res://assets/villages/tiles/village_ninja_edge_nw.png",
	"village_ninja_edge_s": "res://assets/villages/tiles/village_ninja_edge_s.png",
	"village_ninja_edge_se": "res://assets/villages/tiles/village_ninja_edge_se.png",
	"village_ninja_edge_sw": "res://assets/villages/tiles/village_ninja_edge_sw.png",
	"village_ninja_edge_w": "res://assets/villages/tiles/village_ninja_edge_w.png",
	"village_lancer_floor": "res://assets/villages/tiles/village_lancer_floor.png",
	"village_lancer_wall": "res://assets/villages/tiles/village_lancer_wall.png",
	"village_lancer_edge_e": "res://assets/villages/tiles/village_lancer_edge_e.png",
	"village_lancer_edge_n": "res://assets/villages/tiles/village_lancer_edge_n.png",
	"village_lancer_edge_ne": "res://assets/villages/tiles/village_lancer_edge_ne.png",
	"village_lancer_edge_nw": "res://assets/villages/tiles/village_lancer_edge_nw.png",
	"village_lancer_edge_s": "res://assets/villages/tiles/village_lancer_edge_s.png",
	"village_lancer_edge_se": "res://assets/villages/tiles/village_lancer_edge_se.png",
	"village_lancer_edge_sw": "res://assets/villages/tiles/village_lancer_edge_sw.png",
	"village_lancer_edge_w": "res://assets/villages/tiles/village_lancer_edge_w.png",
	"village_mechanist_floor": "res://assets/villages/tiles/village_mechanist_floor.png",
	"village_mechanist_wall": "res://assets/villages/tiles/village_mechanist_wall.png",
	"village_mechanist_edge_e": "res://assets/villages/tiles/village_mechanist_edge_e.png",
	"village_mechanist_edge_n": "res://assets/villages/tiles/village_mechanist_edge_n.png",
	"village_mechanist_edge_ne": "res://assets/villages/tiles/village_mechanist_edge_ne.png",
	"village_mechanist_edge_nw": "res://assets/villages/tiles/village_mechanist_edge_nw.png",
	"village_mechanist_edge_s": "res://assets/villages/tiles/village_mechanist_edge_s.png",
	"village_mechanist_edge_se": "res://assets/villages/tiles/village_mechanist_edge_se.png",
	"village_mechanist_edge_sw": "res://assets/villages/tiles/village_mechanist_edge_sw.png",
	"village_mechanist_edge_w": "res://assets/villages/tiles/village_mechanist_edge_w.png",
	"village_druid_floor": "res://assets/villages/tiles/village_druid_floor.png",
	"village_druid_wall": "res://assets/villages/tiles/village_druid_wall.png",
	"village_druid_edge_e": "res://assets/villages/tiles/village_druid_edge_e.png",
	"village_druid_edge_n": "res://assets/villages/tiles/village_druid_edge_n.png",
	"village_druid_edge_ne": "res://assets/villages/tiles/village_druid_edge_ne.png",
	"village_druid_edge_nw": "res://assets/villages/tiles/village_druid_edge_nw.png",
	"village_druid_edge_s": "res://assets/villages/tiles/village_druid_edge_s.png",
	"village_druid_edge_se": "res://assets/villages/tiles/village_druid_edge_se.png",
	"village_druid_edge_sw": "res://assets/villages/tiles/village_druid_edge_sw.png",
	"village_druid_edge_w": "res://assets/villages/tiles/village_druid_edge_w.png",
	"village_mage_floor": "res://assets/villages/tiles/village_mage_floor.png",
	"village_mage_wall": "res://assets/villages/tiles/village_mage_wall.png",
	"village_mage_edge_e": "res://assets/villages/tiles/village_mage_edge_e.png",
	"village_mage_edge_n": "res://assets/villages/tiles/village_mage_edge_n.png",
	"village_mage_edge_ne": "res://assets/villages/tiles/village_mage_edge_ne.png",
	"village_mage_edge_nw": "res://assets/villages/tiles/village_mage_edge_nw.png",
	"village_mage_edge_s": "res://assets/villages/tiles/village_mage_edge_s.png",
	"village_mage_edge_se": "res://assets/villages/tiles/village_mage_edge_se.png",
	"village_mage_edge_sw": "res://assets/villages/tiles/village_mage_edge_sw.png",
	"village_mage_edge_w": "res://assets/villages/tiles/village_mage_edge_w.png",
	"village_mage_bridge_start": "res://assets/villages/tiles/village_mage_bridge_start.png",
	"village_mage_bridge_middle": "res://assets/villages/tiles/village_mage_bridge_middle.png",
	"village_mage_bridge_end": "res://assets/villages/tiles/village_mage_bridge_end.png",
	# Dungeon floor tiles (32x32 seamless opaque)
	"floor_stone": "res://assets/tiles/floor_stone_0.png",
	"floor_stone_1": "res://assets/tiles/floor_stone_1.png",
	"floor_stone_2": "res://assets/tiles/floor_stone_2.png",
	"floor_stone_3": "res://assets/tiles/floor_stone_3.png",
	"floor_stone_rune": "res://assets/tiles/floor_stone_rune.png",
	"floor_dirt": "res://assets/tiles/floor_dirt_0.png",
	"floor_dirt_1": "res://assets/tiles/floor_dirt_1.png",
	"floor_dirt_2": "res://assets/tiles/floor_dirt_2.png",
	"floor_grass": "res://assets/tiles/floor_grass_0.png",
	"floor_grass_1": "res://assets/tiles/floor_grass_1.png",
	"floor_wood": "res://assets/tiles/floor_wood.png",
	"floor_water": "res://assets/tiles/floor_water.png",
	"water_shore_n": "res://assets/tiles/water_shore_n.png",
	"water_shore_ne": "res://assets/tiles/water_shore_ne.png",
	"water_shore_se": "res://assets/tiles/water_shore_se.png",
	"water_waterfall": "res://assets/tiles/water_waterfall.png",
	# Dungeon wall tiles (32x32)
	"wall_stone": "res://assets/tiles/wall_stone_0.png",
	"wall_stone_1": "res://assets/tiles/wall_stone_1.png",
	"wall_stone_2": "res://assets/tiles/wall_stone_2.png",
	"wall_stone_3": "res://assets/tiles/wall_stone_3.png",
	# Sky City tiles (32x32)
	"sky_floor_white": "res://assets/sky_city/tiles/sky_floor_white.png",
	"sky_floor_wind": "res://assets/sky_city/tiles/sky_floor_wind.png",
	"sky_floor_flower": "res://assets/sky_city/tiles/sky_floor_flower.png",
	"sky_floor_gold": "res://assets/sky_city/tiles/sky_floor_gold.png",
	"sky_wall_rail": "res://assets/sky_city/tiles/sky_wall_rail.png",
	"sky_wall_stone": "res://assets/sky_city/tiles/sky_wall_stone.png",
}

const PROP_ASSET_MAP: Dictionary = {
	"origin_lantern": "res://assets/onboarding/origin_lantern.png",
	"star_guide_npc": "res://assets/onboarding/star_guide_npc.png",
	"star_guide_portrait": "res://assets/onboarding/star_guide_portrait.png",
	"star_ring_circle": "res://assets/onboarding/star_ring_circle.png",
	"tutorial_move_up": "res://assets/onboarding/tutorial_move_up.png",
	"tutorial_move_left": "res://assets/onboarding/tutorial_move_left.png",
	"tutorial_move_down": "res://assets/onboarding/tutorial_move_down.png",
	"tutorial_move_right": "res://assets/onboarding/tutorial_move_right.png",
	"instructor_warrior": "res://assets/villages/props/instructor_warrior.png",
	"instructor_ninja": "res://assets/villages/props/instructor_ninja.png",
	"instructor_lancer": "res://assets/villages/props/instructor_lancer.png",
	"instructor_mechanist": "res://assets/villages/props/instructor_mechanist.png",
	"instructor_druid": "res://assets/villages/props/instructor_druid.png",
	"instructor_mage": "res://assets/villages/props/instructor_mage.png",
	"village_warrior_altar": "res://assets/villages/props/village_warrior_altar.png",
	"village_warrior_landmark": "res://assets/villages/props/village_warrior_landmark.png",
	"village_warrior_lantern": "res://assets/villages/props/village_warrior_lantern.png",
	"village_warrior_merchant": "res://assets/npc_merchants/merchant_v2_village_warrior.png",
	"village_warrior_return_portal": "res://assets/villages/props/village_warrior_return_portal.png",
	"village_warrior_dungeon_portal": "res://assets/villages/props/village_warrior_dungeon_portal.png",
	"village_ninja_altar": "res://assets/villages/props/village_ninja_altar.png",
	"village_ninja_landmark": "res://assets/villages/props/village_ninja_landmark.png",
	"village_ninja_lantern": "res://assets/villages/props/village_ninja_lantern.png",
	"village_ninja_merchant": "res://assets/npc_merchants/merchant_v2_village_ninja.png",
	"village_ninja_return_portal": "res://assets/villages/props/village_ninja_return_portal.png",
	"village_ninja_dungeon_portal": "res://assets/villages/props/village_ninja_dungeon_portal.png",
	"village_lancer_altar": "res://assets/villages/props/village_lancer_altar.png",
	"village_lancer_landmark": "res://assets/villages/props/village_lancer_landmark.png",
	"village_lancer_lantern": "res://assets/villages/props/village_lancer_lantern.png",
	"village_lancer_merchant": "res://assets/npc_merchants/merchant_v2_village_lancer.png",
	"village_lancer_return_portal": "res://assets/villages/props/village_lancer_return_portal.png",
	"village_lancer_dungeon_portal": "res://assets/villages/props/village_lancer_dungeon_portal.png",
	"village_mechanist_altar": "res://assets/villages/props/village_mechanist_altar.png",
	"village_mechanist_landmark": "res://assets/villages/props/village_mechanist_landmark.png",
	"village_mechanist_lantern": "res://assets/villages/props/village_mechanist_lantern.png",
	"village_mechanist_merchant": "res://assets/npc_merchants/merchant_v2_village_mechanist.png",
	"village_mechanist_return_portal": "res://assets/villages/props/village_mechanist_return_portal.png",
	"village_mechanist_dungeon_portal": "res://assets/villages/props/village_mechanist_dungeon_portal.png",
	"village_druid_altar": "res://assets/villages/props/village_druid_altar.png",
	"village_druid_landmark": "res://assets/villages/props/village_druid_landmark.png",
	"village_druid_lantern": "res://assets/villages/props/village_druid_lantern.png",
	"village_druid_merchant": "res://assets/npc_merchants/merchant_v2_village_druid.png",
	"village_druid_return_portal": "res://assets/villages/props/village_druid_return_portal.png",
	"village_druid_dungeon_portal": "res://assets/villages/props/village_druid_dungeon_portal.png",
	"village_mage_altar": "res://assets/villages/props/village_mage_altar.png",
	"village_mage_landmark": "res://assets/villages/props/village_mage_landmark.png",
	"village_mage_lantern": "res://assets/villages/props/village_mage_lantern.png",
	"village_mage_merchant": "res://assets/npc_merchants/merchant_v2_village_mage.png",
	"star_ring_city_ground": "res://assets/star_ring_city/ground.png",
	"star_ring_city_tall": "res://assets/star_ring_city/tall.png",
	"star_ring_stash_keeper": "res://assets/star_ring_city/stash_keeper.png",
	"star_ring_supply_merchant": "res://assets/npc_merchants/merchant_v2_star_ring_city.png",
	"dungeon_supply_merchant": "res://assets/npc_merchants/merchant_v2_dungeon.png",
	"sky_city_supply_merchant": "res://assets/npc_merchants/merchant_v2_sky_city.png",
	"village_mage_return_portal": "res://assets/villages/props/village_mage_return_portal.png",
	"village_mage_dungeon_portal": "res://assets/villages/props/village_mage_dungeon_portal.png",
	# Dungeon props
	"torch": "res://assets/props/torch_1.png",
	"torch_0": "res://assets/props/torch_0.png",
	"torch_1": "res://assets/props/torch_1.png",
	"torch_2": "res://assets/props/torch_2.png",
	"wall_sconce": "res://assets/props/wall_sconce.png",
	"chest_closed": "res://assets/props/chest_closed.png",
	"chest_open": "res://assets/props/chest_open.png",
	"crystal_blue_lg": "res://assets/props/crystal_blue_lg.png",
	"crystal_blue_md": "res://assets/props/crystal_blue_md.png",
	"crystal_blue_sm": "res://assets/props/crystal_blue_sm.png",
	"crystal_purple_lg": "res://assets/props/crystal_purple_lg.png",
	"crystal_purple_md": "res://assets/props/crystal_purple_md.png",
	"crystal_purple_sm": "res://assets/props/crystal_purple_sm.png",
	"pillar_intact": "res://assets/props/pillar_intact.png",
	"pillar_broken": "res://assets/props/pillar_broken.png",
	"pillar_fallen": "res://assets/props/pillar_fallen.png",
	"rock_0": "res://assets/props/rock_0.png",
	"rock_1": "res://assets/props/rock_1.png",
	"rock_lg": "res://assets/props/rock_lg.png",
	"rock_sm": "res://assets/props/rock_sm.png",
	"rock_cluster": "res://assets/props/rock_cluster.png",
	"rock_pile": "res://assets/props/rock_pile.png",
	"moss_0": "res://assets/props/moss_0.png",
	"moss_1": "res://assets/props/moss_1.png",
	"moss_2": "res://assets/props/moss_2.png",
	"vine_branch": "res://assets/props/vine_branch.png",
	"vine_short": "res://assets/props/vine_short.png",
	"vine_single": "res://assets/props/vine_single.png",
	"vine_long": "res://assets/props/vine_long.png",
	"pot_lg": "res://assets/props/pot_lg.png",
	"pot_sm": "res://assets/props/pot_sm.png",
	"crate_single": "res://assets/props/crate_single.png",
	"crate_stack": "res://assets/props/crate_stack.png",
	"banner_intact": "res://assets/props/banner_intact.png",
	"banner_torn": "res://assets/props/banner_torn.png",
	"archway": "res://assets/props/archway.png",
	"door_closed": "res://assets/props/door_closed.png",
	"door_open": "res://assets/props/door_open.png",
	"bridge_h": "res://assets/props/bridge_h.png",
	"bridge_v": "res://assets/props/bridge_v.png",
	"bridge_narrow": "res://assets/props/bridge_narrow.png",
	# Sky City props
	"sky_railing": "res://assets/sky_city/props/sky_railing.png",
	"sky_pillar": "res://assets/sky_city/props/sky_pillar.png",
	"sky_pillar_broken": "res://assets/sky_city/props/sky_pillar_broken.png",
	"sky_archway": "res://assets/sky_city/props/sky_archway.png",
	"sky_island": "res://assets/sky_city/props/sky_island.png",
	"sky_bridge": "res://assets/sky_city/props/sky_bridge.png",
	"sky_rock": "res://assets/sky_city/props/sky_rock.png",
	"sky_waterfall": "res://assets/sky_city/props/sky_waterfall.png",
	"sky_crystal": "res://assets/sky_city/props/sky_crystal.png",
	"sky_cloud": "res://assets/sky_city/props/sky_cloud.png",
	"sky_banner": "res://assets/sky_city/props/sky_banner.png",
	"sky_lantern": "res://assets/sky_city/props/sky_lantern.png",
	"class_sword": "res://assets/weapons/swordsman/long_sword.png",
	"copper_sword": "res://assets/weapons/swordsman/copper_sword.png",
	"iron_sword": "res://assets/weapons/swordsman/iron_sword.png",
	"scimitar": "res://assets/weapons/swordsman/scimitar.png",
	"battle_axe": "res://assets/weapons/swordsman/battle_axe.png",
	"round_shield": "res://assets/weapons/swordsman/round_shield.png",
	"class_daggers": "res://assets/icons/class_daggers.png",
	"class_staff": "res://assets/icons/class_staff.png",
	"class_unarmed": "res://assets/icons/class_unarmed.png",
	"item_enhancement_stone": "res://assets/icons/v2/enhancement_stone.png",
	"item_reforge_stone": "res://assets/icons/v2/reforge_stone.png",
	"rarity_frame_common": "res://assets/icons/quality/frame_common.png",
	"rarity_frame_uncommon": "res://assets/icons/quality/frame_uncommon.png",
	"rarity_frame_rare": "res://assets/icons/quality/frame_rare.png",
	"rarity_frame_epic": "res://assets/icons/quality/frame_epic.png",
	"rarity_frame_unique": "res://assets/icons/quality/frame_unique.png",
	"rarity_frame_legendary": "res://assets/icons/quality/frame_legendary.png",
	"rarity_frame_ancient": "res://assets/icons/quality/frame_ancient.png",
	"rarity_badge_common": "res://assets/icons/quality/badge_common.png",
	"rarity_badge_uncommon": "res://assets/icons/quality/badge_uncommon.png",
	"rarity_badge_rare": "res://assets/icons/quality/badge_rare.png",
	"rarity_badge_epic": "res://assets/icons/quality/badge_epic.png",
	"rarity_badge_unique": "res://assets/icons/quality/badge_unique.png",
	"rarity_badge_legendary": "res://assets/icons/quality/badge_legendary.png",
	"rarity_badge_ancient": "res://assets/icons/quality/badge_ancient.png",
	"item_appraisal_magnifier": "res://assets/icons/v2/appraisal_magnifier.png",
	"item_dungeon_atlas": "res://assets/icons/v2/dungeon_atlas.png",
	"item_gold_coin": "res://assets/icons/v2/gold_coin.png",
	"item_hp_potion": "res://assets/icons/v2/hp_potion.png",
	"item_high_potion": "res://assets/icons/v2/high_potion.png",
	"item_berry": "res://assets/icons/v2/berry.png",
	"item_slime_gel": "res://assets/icons/v2/slime_gel.png",
	"item_slime_core": "res://assets/icons/v2/slime_core.png",
	"item_core_shard": "res://assets/icons/v2/core_shard.png",
	"weapon_warrior_greatsword": "res://assets/weapons/v2/warrior_greatsword.png",
	"weapon_warrior_greataxe": "res://assets/weapons/v2/warrior_greataxe.png",
	"weapon_warrior_warhammer": "res://assets/weapons/v2/warrior_warhammer.png",
	"weapon_ninja_dagger": "res://assets/weapons/v2/ninja_dagger.png",
	"weapon_ninja_shuriken": "res://assets/weapons/v2/ninja_shuriken.png",
	"weapon_lancer_lance": "res://assets/weapons/v2/lancer_lance.png",
	"weapon_lancer_spear": "res://assets/weapons/v2/lancer_spear.png",
	"weapon_mechanist_pistol": "res://assets/weapons/v2/mechanist_pistol.png",
	"weapon_mechanist_cannon": "res://assets/weapons/v2/mechanist_cannon.png",
	"weapon_mechanist_smg": "res://assets/weapons/v2/mechanist_smg.png",
	"weapon_druid_wand": "res://assets/weapons/v2/druid_wand.png",
	"weapon_druid_staff": "res://assets/weapons/v2/druid_staff.png",
	"weapon_mage_grimoire": "res://assets/weapons/v2/mage_grimoire.png",
	"weapon_mage_orb": "res://assets/weapons/v2/mage_orb.png",
	"equip_slot_armor": "res://assets/icons/equipment/slot_armor.png",
	"equip_slot_pants": "res://assets/icons/equipment/slot_pants.png",
	"equip_slot_boots": "res://assets/icons/equipment/slot_boots.png",
	"equip_slot_gloves": "res://assets/icons/equipment/slot_gloves.png",
	"equip_slot_earring": "res://assets/icons/equipment/slot_earring.png",
	"equip_slot_ring": "res://assets/icons/equipment/slot_ring.png",
	"skill_sk_war_01": "res://assets/icons/skills/sk_war_01.png",
	"skill_sk_war_02": "res://assets/icons/skills/sk_war_02.png",
	"skill_sk_war_03": "res://assets/icons/skills/sk_war_03.png",
	"skill_sk_war_04": "res://assets/icons/skills/sk_war_04.png",
	"skill_sk_nin_01": "res://assets/icons/skills/sk_nin_01.png",
	"skill_sk_nin_02": "res://assets/icons/skills/sk_nin_02.png",
	"skill_sk_nin_03": "res://assets/icons/skills/sk_nin_03.png",
	"skill_sk_nin_04": "res://assets/icons/skills/sk_nin_04.png",
	"skill_sk_lan_01": "res://assets/icons/skills/sk_lan_01.png",
	"skill_sk_lan_02": "res://assets/icons/skills/sk_lan_02.png",
	"skill_sk_lan_03": "res://assets/icons/skills/sk_lan_03.png",
	"skill_sk_lan_04": "res://assets/icons/skills/sk_lan_04.png",
	"skill_sk_mec_01": "res://assets/icons/skills/sk_mec_01.png",
	"skill_sk_mec_02": "res://assets/icons/skills/sk_mec_02.png",
	"skill_sk_mec_03": "res://assets/icons/skills/sk_mec_03.png",
	"skill_sk_mec_04": "res://assets/icons/skills/sk_mec_04.png",
	"skill_sk_dru_01": "res://assets/icons/skills/sk_dru_01.png",
	"skill_sk_dru_02": "res://assets/icons/skills/sk_dru_02.png",
	"skill_sk_dru_03": "res://assets/icons/skills/sk_dru_wolf.png",
	"skill_sk_dru_04": "res://assets/icons/skills/sk_dru_03.png",
	"skill_sk_dru_05": "res://assets/icons/skills/sk_dru_05.png",
	"skill_sk_mag_01": "res://assets/icons/skills/sk_mag_01.png",
	"skill_sk_mag_02": "res://assets/icons/skills/sk_mag_02.png",
	"skill_sk_mag_03": "res://assets/icons/skills/sk_mag_03.png",
	"skill_sk_mag_04": "res://assets/icons/skills/sk_mag_04.png",
	"skill_sk_mag_05": "res://assets/icons/skills/sk_mag_05.png",
	"portrait_swordsman": "res://assets/characters/swordsman/portrait.png",
	"portrait_scout": "res://assets/characters/scout/portrait.png",
	"portrait_wind_mage": "res://assets/characters/wind_mage/portrait.png",
	"portrait_novice": "res://assets/characters/novice/portrait.png",
	"portrait_novice_male": "res://assets/characters/novice/portrait.png",
	"portrait_novice_female": "res://assets/characters/novice/portrait.png",
}

func get_tex(key: String) -> Texture2D:
	var slime := key.begins_with("slime_") # drawn by code below, or its 2x picture
	if hd_enabled("monsters" if slime else "maps"):
		if not _sharp_cache.has(key):
			var path := "res://assets/generated/%s.png" % key if slime else str(PROP_ASSET_MAP.get(key, TILE_ASSET_MAP.get(key, "")))
			_sharp_cache[key] = HdArt.find(path, "monsters" if slime else "maps") if path != "" else null
		if _sharp_cache[key] != null:
			return _sharp_cache[key]
	if _cache.has(key):
		return _cache[key]
	var tex := _build_tex(key)
	_cache[key] = tex
	return tex

func has_asset_key(key: String) -> bool:
	return TILE_ASSET_MAP.has(key) or PROP_ASSET_MAP.has(key)

func get_skill_icon(skill_id: String) -> Texture2D:
	var key := "skill_" + skill_id.to_lower().replace("-", "_")
	return get_tex(key)

func get_summon_sprite_frames(summon_id: String) -> SpriteFrames:
	if _summon_frames_cache.has(summon_id):
		return _summon_frames_cache[summon_id]
	var base_dir: String = str(SUMMON_ASSET_DIRS.get(summon_id, ""))
	if base_dir == "":
		return null
	var own_frames := base_dir + "/sprite_frames.tres" # animated summons (druid_wolf) bring their own set
	if ResourceLoader.exists(own_frames):
		_summon_frames_cache[summon_id] = _sharp_sheet_frames(load(own_frames) as SpriteFrames, "characters")
		return _summon_frames_cache[summon_id]
	var sf := SpriteFrames.new()
	if sf.has_animation("default"):
		sf.remove_animation("default")
	var fallback_tex := get_tex("player")
	for action: String in ["idle", "attack"]:
		for dir: String in DIRS4:
			var anim := "%s_%s" % [action, dir]
			sf.add_animation(anim)
			sf.set_animation_speed(anim, 6.0 if action == "attack" else 4.0)
			sf.set_animation_loop(anim, action == "idle")
			var tex := HdArt.sharp("%s/%s_%s.png" % [base_dir, action, dir], "characters")
			sf.add_frame(anim, tex if tex != null else fallback_tex)
	_summon_frames_cache[summon_id] = sf
	return sf

## The same clips cut from the 2x sheets, where those exist.
func _sharp_sheet_frames(frames: SpriteFrames, kind: String) -> SpriteFrames:
	if not hd_enabled(kind):
		return frames
	var out := frames.duplicate() as SpriteFrames
	for anim: StringName in out.get_animation_names():
		for i in range(out.get_frame_count(anim)):
			var cut := out.get_frame_texture(anim, i) as AtlasTexture
			var sheet: Texture2D = HdArt.find(cut.atlas.resource_path, kind) if cut != null else null
			if sheet != null:
				var sharp := cut.duplicate() as AtlasTexture
				sharp.atlas = sheet
				out.set_frame(anim, i, sharp, out.get_frame_duration(anim, i))
	return out

func get_character_jobs() -> Array[String]:
	return CHARACTER_JOB_ORDER.duplicate()

func get_character_meta(job_id: String) -> Dictionary:
	if CHARACTER_JOBS.has(job_id):
		return CHARACTER_JOBS[job_id]
	return CHARACTER_JOBS["novice"]

func get_character_display_name(job_id: String, gender: String = "male") -> String:
	var meta: Dictionary = get_character_meta(job_id)
	var base_name: String = str(meta.get("name", job_id))
	if bool(meta.get("supports_gender", false)):
		var g_label := "女" if gender == "female" else "男"
		return "%s（%s）" % [base_name, g_label]
	return base_name

func _crop_bust_portrait(tex: Texture2D) -> Texture2D:
	var img := tex.get_image()
	if img == null or img.is_empty():
		return tex
	if img.is_compressed():
		img = img.duplicate()
		img.decompress()
	var used := img.get_used_rect()
	if used.size.x <= 0 or used.size.y <= 0:
		return tex
	var crop_size := clampi(int(round(float(used.size.y) * 0.54)), 32, mini(img.get_width(), img.get_height()))
	var cx := used.position.x + used.size.x / 2
	var rx := clampi(cx - crop_size / 2, 0, img.get_width() - crop_size)
	var ry := clampi(used.position.y - int(round(float(crop_size) * 0.06)), 0, img.get_height() - crop_size)
	var atlas := AtlasTexture.new()
	atlas.atlas = tex
	atlas.region = Rect2(rx, ry, crop_size, crop_size)
	return atlas

func get_character_portrait(job_id: String, gender: String = "male") -> Texture2D:
	var norm_gender := "female" if gender == "female" else "male"
	if V2_PORTRAIT_DIR_MAP.has(job_id):
		var dir_name: String = str(V2_PORTRAIT_DIR_MAP[job_id])
		var cache_key := "v2_portrait_%s_%s" % [dir_name, norm_gender]
		if _cache.has(cache_key):
			return _cache[cache_key]
		var res_path := "res://assets/characters/v2/portraits/%s/%s.png" % [dir_name, norm_gender]
		var tex := _load_external_tex(res_path)
		if tex != null:
			var framed := _crop_bust_portrait(tex)
			_cache[cache_key] = framed
			return framed
	var jid := job_id if CHARACTER_JOBS.has(job_id) else "novice"
	return get_tex("portrait_" + jid)

func get_character_sprite_frames(job_id: String = "swordsman", gender: String = "male", unarmed: bool = false) -> SpriteFrames:
	var jid := job_id if CHARACTER_JOBS.has(job_id) else "novice"
	var meta: Dictionary = CHARACTER_JOBS[jid]
	var norm_gender := "female" if gender == "female" else "male"
	if meta.has("sprite_frames_path"):
		var sf_cache_key := _sharpest_frames_path(str(meta["sprite_frames_path"]) % norm_gender)
		if _char_frames_cache.has(sf_cache_key):
			return _char_frames_cache[sf_cache_key]
		if ResourceLoader.exists(sf_cache_key):
			var loaded_sf := _load_frames(sf_cache_key)
			if loaded_sf != null:
				var skill_path := _sharpest_frames_path(str(meta.get("skill_frames_path", "")).replace("%s", norm_gender))
				if skill_path != "" and ResourceLoader.exists(skill_path):
					_add_sprite_clips(loaded_sf, _load_frames(skill_path))
				var motion_path := _sharpest_frames_path(str(meta.get("motion_frames_path", "")).replace("%s", norm_gender))
				if motion_path != "" and ResourceLoader.exists(motion_path):
					_add_sprite_clips(loaded_sf, _load_frames(motion_path), true, str(meta.get("motion_clips", "")))
				_char_frames_cache[sf_cache_key] = loaded_sf
				_forget_old_hd_sets(sf_cache_key)
				return loaded_sf
	var use_unarmed_set := unarmed and (str(meta.get("unarmed_dir", "")) != str(meta.get("dir", "")))
	var cache_key := "%s_unarmed" % jid if use_unarmed_set else jid

	if _char_frames_cache.has(cache_key):
		return _char_frames_cache[cache_key]

	var base_dir: String = str(meta.get("unarmed_dir", "")) if use_unarmed_set else str(meta.get("dir", ""))
	var has_attack: bool = bool(meta.get("has_attack", false))
	var idle_source: String = "idle" if use_unarmed_set else str(meta.get("idle_source", "jump"))
	var jump_fps: float = float(meta.get("jump_fps", 11.5))
	var attack_fps: float = float(meta.get("attack_fps", 13.0))

	var sf := SpriteFrames.new()
	if sf.has_animation("default"):
		sf.remove_animation("default")
	var fallback_tex := get_tex("player")

	for dir: String in DIRS8:
		# Idle: neutral stance (idle_<dir>_0 for *_unarmed, jump_<dir>_0 for novice, attack_<dir>_0 for armed RPG classes)
		var idle_name := "idle_" + dir
		sf.add_animation(idle_name)
		sf.set_animation_speed(idle_name, 4.0)
		sf.set_animation_loop(idle_name, true)
		var idle_tex := _load_sprite_tex("%s/%s_%s_0.png" % [base_dir, idle_source, dir])
		if idle_tex == null and idle_source != "jump":
			idle_tex = _load_sprite_tex("%s/jump_%s_0.png" % [base_dir, dir])
		if idle_tex == null:
			idle_tex = _load_sprite_tex("%s/walk_%s_0.png" % [base_dir, dir])
		sf.add_frame(idle_name, idle_tex if idle_tex != null else fallback_tex)

		var walk_name := "walk_" + dir
		sf.add_animation(walk_name)
		sf.set_animation_speed(walk_name, 10.0)
		sf.set_animation_loop(walk_name, true)
		var wc := 0
		for i in range(6):
			var wtex := _load_sprite_tex("%s/walk_%s_%d.png" % [base_dir, dir, i])
			if wtex != null:
				sf.add_frame(walk_name, wtex)
				wc += 1
		if wc == 0:
			sf.add_frame(walk_name, fallback_tex)

		var jump_name := "jump_" + dir
		sf.add_animation(jump_name)
		sf.set_animation_speed(jump_name, jump_fps)
		sf.set_animation_loop(jump_name, false)
		var jc := 0
		for i in range(6):
			var jtex := _load_sprite_tex("%s/jump_%s_%d.png" % [base_dir, dir, i])
			if jtex != null:
				sf.add_frame(jump_name, jtex)
				jc += 1
		if jc == 0:
			sf.add_frame(jump_name, fallback_tex)

		var die_name := "die_" + dir
		sf.add_animation(die_name)
		sf.set_animation_speed(die_name, 8.0)
		sf.set_animation_loop(die_name, false)
		var dc := 0
		for i in range(6):
			var dtex := _load_sprite_tex("%s/die_%s_%d.png" % [base_dir, dir, i])
			if dtex != null:
				sf.add_frame(die_name, dtex)
				dc += 1
		if dc == 0:
			sf.add_frame(die_name, fallback_tex)

		if has_attack:
			var atk_name := "attack_" + dir
			sf.add_animation(atk_name)
			sf.set_animation_speed(atk_name, attack_fps)
			sf.set_animation_loop(atk_name, false)
			var ac := 0
			for i in range(6):
				var atex := _load_sprite_tex("%s/attack_%s_%d.png" % [base_dir, dir, i])
				if atex != null:
					sf.add_frame(atk_name, atex)
					ac += 1
			if ac == 0:
				sf.add_frame(atk_name, idle_tex if idle_tex != null else fallback_tex)

	_char_frames_cache[cache_key] = sf
	return sf

## WP-004: armed animation set (weapon drawn into the body art). path_fmt takes
## the gender via %s. Returns null when the resource is missing. WP-008: the clips of
## skill_fmt (one skill's own body animation) are added when that art exists.
## WAR-WALK-01: motion_fmt replaces matching walk/idle clips on a duplicate without mutating the base resource.
func get_armed_sprite_frames(path_fmt: String, gender: String = "male", skill_fmts: Variant = "", motion_fmt: String = "") -> SpriteFrames:
	var norm_gender := "female" if gender == "female" else "male"
	var path := _sharpest_frames_path(path_fmt % norm_gender if path_fmt.contains("%s") else path_fmt)
	var skill_paths := PackedStringArray()
	for fmt: Variant in (skill_fmts if skill_fmts is Array else [skill_fmts]):
		skill_paths.append(_sharpest_frames_path(str(fmt) % norm_gender if str(fmt).contains("%s") else str(fmt)))
	var raw_motion_path := motion_fmt % norm_gender if motion_fmt.contains("%s") else motion_fmt
	var motion_path := _sharpest_frames_path(raw_motion_path) if raw_motion_path != "" else ""
	var key := "armed|%s|%s|%s" % [path, ",".join(skill_paths), motion_path]
	if _char_frames_cache.has(key):
		return _char_frames_cache[key]
	if not ResourceLoader.exists(path):
		return null
	var loaded := _load_frames(path)
	if loaded == null:
		return null
	var out: SpriteFrames = (loaded.duplicate() as SpriteFrames) if motion_path != "" and ResourceLoader.exists(motion_path) else loaded
	if out != loaded:
		_motion_dup_seq += 1
		out.resource_path = "%s#motion_%d" % [path, _motion_dup_seq]
	for skill_path: String in skill_paths:
		if skill_path != "" and ResourceLoader.exists(skill_path):
			var extra := _load_frames(skill_path)
			if extra != null:
				_add_sprite_clips(out, extra)
	if motion_path != "" and ResourceLoader.exists(motion_path):
		var motion_sf := _load_frames(motion_path)
		if motion_sf != null:
			_add_sprite_clips(out, motion_sf, true)
	_char_frames_cache[key] = out
	_forget_old_hd_sets(key)
	return out

## The 2x sets are large: only the HD_SETS_KEPT newest stay loaded. An older one is freed once nobody
## shows it any more, and loaded again when it is needed.
func _forget_old_hd_sets(key: String) -> void:
	if not key.contains(HD_CHARACTERS_DIR):
		return
	_hd_set_keys.append(key)
	while _hd_set_keys.size() > HD_SETS_KEPT:
		_char_frames_cache.erase(_hd_set_keys.pop_front())

## Switch for one kind of sharper pictures ("characters", "monsters", "maps") in data/config/hd_art.json.
func hd_enabled(kind: String) -> bool:
	if hd_art.is_empty():
		var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(HD_ART_CONFIG))
		hd_art = parsed if parsed is Dictionary else {"characters": false}
	return bool(hd_art.get(kind, false))

## HD-CHAR-01 (DEC-386): the 2x pictures of a frame set (tools/pack_hd_character.gd) when they exist
## and are switched on, else the normal path.
func _sharpest_frames_path(path: String) -> String:
	if not hd_enabled("characters") or not path.begins_with(CHARACTERS_DIR):
		return path
	var hd_path := HD_CHARACTERS_DIR + path.trim_prefix(CHARACTERS_DIR).get_basename() + ".res"
	return hd_path if ResourceLoader.exists(hd_path) else path

## A 2x picture reports half its pixel size, so it covers the same place in the world as the normal
## one. The file cannot store that; the mark stops a set that is asked for again from halving twice. Each
## picture has its own mark too: a set that was dropped and loaded again gets the pictures still on screen back.
## A picture is cut to the figure and an AtlasTexture around it gives back the empty margin.
func _load_frames(path: String) -> SpriteFrames:
	var frames := load(path) as SpriteFrames
	if frames == null or not path.begins_with(HD_CHARACTERS_DIR) or frames.has_meta("world_size"):
		return frames
	frames.set_meta("world_size", true)
	for anim: StringName in frames.get_animation_names():
		for i in range(frames.get_frame_count(anim)):
			var framed := frames.get_frame_texture(anim, i) as AtlasTexture
			var tex: ImageTexture = framed.atlas if framed != null else null
			if tex != null and not tex.has_meta("world_size"):
				tex.set_meta("world_size", true)
				tex.set_size_override(Vector2i(tex.get_size() / 2.0))
	return frames

## Adds every animation of `extra` that `out` does not have yet, or all of them with `replace` (in memory only).
## `prefix`: only clips whose name begins with it.
func _add_sprite_clips(out: SpriteFrames, extra: SpriteFrames, replace: bool = false, prefix: String = "") -> void:
	for anim: StringName in extra.get_animation_names():
		if not String(anim).begins_with(prefix):
			continue
		if out.has_animation(anim):
			if not replace:
				continue
			out.remove_animation(anim)
		out.add_animation(anim)
		out.set_animation_loop(anim, extra.get_animation_loop(anim))
		out.set_animation_speed(anim, extra.get_animation_speed(anim))
		for i in range(extra.get_frame_count(anim)):
			out.add_frame(anim, extra.get_frame_texture(anim, i), extra.get_frame_duration(anim, i))

func _ensure_swing_poses_loaded() -> void:
	if _swing_poses_loaded:
		return
	_swing_poses_loaded = true
	var res_path := "res://assets/characters/tool_swing_poses.json"
	var abs_path := ProjectSettings.globalize_path(res_path)
	var txt := ""
	if FileAccess.file_exists(res_path):
		txt = FileAccess.get_file_as_string(res_path)
	elif FileAccess.file_exists(abs_path):
		txt = FileAccess.get_file_as_string(abs_path)
	if txt == "":
		return
	var parsed: Variant = JSON.parse_string(txt)
	if parsed is Dictionary:
		_swing_poses = parsed

func _ensure_weapon_grips_loaded() -> void:
	if _weapon_grips_loaded:
		return
	_weapon_grips_loaded = true
	for res_path: String in [
		"res://assets/weapons/swordsman/weapon_grips.json",
		"res://assets/weapons/v2/weapon_grips.json",
	]:
		var abs_path := ProjectSettings.globalize_path(res_path)
		var txt := ""
		if FileAccess.file_exists(res_path):
			txt = FileAccess.get_file_as_string(res_path)
		elif FileAccess.file_exists(abs_path):
			txt = FileAccess.get_file_as_string(abs_path)
		if txt == "":
			continue
		var parsed: Variant = JSON.parse_string(txt)
		if parsed is Dictionary and parsed.get("weapons") is Dictionary:
			var weapons_dict: Dictionary = parsed["weapons"]
			for key: String in weapons_dict.keys():
				_weapon_grips[key] = weapons_dict[key]

func get_weapon_grip(icon_key: String) -> Dictionary:
	_ensure_weapon_grips_loaded()
	return _weapon_grips.get(icon_key, {})

func get_tool_swing_pose(job_id: String, dir: String, frame_idx: int) -> Dictionary:
	_ensure_swing_poses_loaded()
	var jid := job_id if _swing_poses.has(job_id) else "novice"
	if not _swing_poses.has(jid):
		return {}
	var job_dict: Dictionary = _swing_poses[jid]
	if not job_dict.has(dir):
		return {}
	var frames: Array = job_dict[dir]
	if frames.is_empty():
		return {}
	var idx := clampi(frame_idx, 0, frames.size() - 1)
	var raw: Dictionary = frames[idx]
	return {
		"pos": Vector2(float(raw.get("x", 0.0)), float(raw.get("y", -18.0))),
		"rot": float(raw.get("rot", 0.0)),
		"flip_x": bool(raw.get("flip_x", false)),
		"z": int(raw.get("z", 5)),
	}

func get_light_texture() -> Texture2D:
	if _light_tex != null:
		return _light_tex
	var grad := Gradient.new()
	grad.colors = PackedColorArray([
		Color(1.0, 1.0, 1.0, 1.0),
		Color(1.0, 0.96, 0.88, 0.55),
		Color(1.0, 0.9, 0.75, 0.0)
	])
	grad.offsets = PackedFloat32Array([0.0, 0.42, 1.0])
	var gtex := GradientTexture2D.new()
	gtex.gradient = grad
	gtex.width = 128
	gtex.height = 128
	gtex.fill = GradientTexture2D.FILL_RADIAL
	gtex.fill_from = Vector2(0.5, 0.5)
	gtex.fill_to = Vector2(0.5, 0.0)
	_light_tex = gtex
	return _light_tex

func get_shadow_texture() -> Texture2D:
	if _shadow_tex != null:
		return _shadow_tex
	var img := _new_img(32, 16)
	for y in range(16):
		for x in range(32):
			var dx := (float(x) - 15.5) / 13.0
			var dy := (float(y) - 7.5) / 6.0
			var d := dx * dx + dy * dy
			if d <= 1.0:
				var a := (1.0 - d) * 0.42
				img.set_pixel(x, y, Color(0.02, 0.03, 0.06, a))
	_shadow_tex = ImageTexture.create_from_image(img)
	return _shadow_tex

func get_torch_frames() -> SpriteFrames:
	if _torch_frames != null:
		return _torch_frames
	var sf := SpriteFrames.new()
	sf.add_animation("burn")
	sf.set_animation_speed("burn", 7.5)
	sf.set_animation_loop("burn", true)
	var paths: Array[String] = [
		"res://assets/props/torch_0.png",
		"res://assets/props/torch_1.png",
		"res://assets/props/torch_2.png",
		"res://assets/props/torch_1.png",
	]
	var loaded_any := false
	for p: String in paths:
		var tex := HdArt.sharp(p, "maps")
		if tex != null:
			sf.add_frame("burn", tex)
			loaded_any = true
	if not loaded_any:
		sf.add_frame("burn", get_tex("torch"))
	_torch_frames = sf
	return _torch_frames

func _load_sprite_tex(res_path: String) -> Texture2D:
	if ResourceLoader.exists(res_path):
		var res := load(res_path)
		if res is Texture2D:
			return res
	var abs_path := ProjectSettings.globalize_path(res_path)
	if FileAccess.file_exists(abs_path):
		var im := Image.load_from_file(abs_path)
		if im != null:
			if im.get_format() != Image.FORMAT_RGBA8:
				im.convert(Image.FORMAT_RGBA8)
			return ImageTexture.create_from_image(im)
	return null

func _load_external_tex(res_path: String, flip_h: bool = false) -> Texture2D:
	var img := _load_external_img(res_path)
	if img == null:
		return null
	if flip_h:
		img.flip_x()
	return ImageTexture.create_from_image(img)

func _load_external_img(res_path: String) -> Image:
	if ResourceLoader.exists(res_path):
		var res := load(res_path)
		if res is Texture2D:
			var im: Image = res.get_image()
			if im != null:
				var dup: Image = im.duplicate()
				if dup.is_compressed():
					dup.decompress()
				if dup.get_format() != Image.FORMAT_RGBA8:
					dup.convert(Image.FORMAT_RGBA8)
				return dup
	var abs_path := ProjectSettings.globalize_path(res_path)
	if FileAccess.file_exists(abs_path):
		var im := Image.load_from_file(abs_path)
		if im != null:
			if im.get_format() != Image.FORMAT_RGBA8:
				im.convert(Image.FORMAT_RGBA8)
			return im
	return null

func _new_img(w: int = 16, h: int = 16) -> Image:
	var img := Image.create_empty(w, h, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	return img

func _rect(img: Image, x: int, y: int, w: int, h: int, col: Color) -> void:
	for py in range(y, y + h):
		for px in range(x, x + w):
			if px >= 0 and py >= 0 and px < img.get_width() and py < img.get_height():
				img.set_pixel(px, py, col)

func _px(img: Image, x: int, y: int, col: Color) -> void:
	if x >= 0 and y >= 0 and x < img.get_width() and y < img.get_height():
		img.set_pixel(x, y, col)

func _tint_wall_from_asset(asset_path: String, tint: Color, bright: float = 1.0) -> Image:
	var base := _load_external_img(asset_path)
	if base == null:
		return null
	if base.get_width() != 32 or base.get_height() != 32:
		base.resize(32, 32, Image.INTERPOLATE_LANCZOS)
	for y in range(32):
		for x in range(32):
			var c := base.get_pixel(x, y)
			var lum := c.r * 0.3 + c.g * 0.59 + c.b * 0.11
			var r := clampf(lerpf(c.r, lum * tint.r * 1.65, 0.72) * bright, 0.0, 1.0)
			var g := clampf(lerpf(c.g, lum * tint.g * 1.65, 0.72) * bright, 0.0, 1.0)
			var b := clampf(lerpf(c.b, lum * tint.b * 1.65, 0.72) * bright, 0.0, 1.0)
			base.set_pixel(x, y, Color(r, g, b, 1.0))
	return base

func _stamp_ore_veins(img: Image, main_col: Color, hi_col: Color, dark_col: Color, spots: Array) -> void:
	for s in spots:
		var sx: int = s.x
		var sy: int = s.y
		_rect(img, sx - 1, sy, 4, 3, dark_col)
		_rect(img, sx, sy, 3, 2, main_col)
		_px(img, sx, sy, hi_col)
		_px(img, sx + 1, sy, hi_col)

func _draw_wall_base_32(img: Image, top_col: Color, hi_col: Color, front_col: Color, dark_col: Color, seed_val: int) -> void:
	_rect(img, 0, 0, 32, 22, top_col)
	_rect(img, 0, 0, 32, 3, hi_col)
	_rect(img, 0, 21, 32, 2, dark_col)
	_rect(img, 0, 23, 32, 9, front_col)
	_rect(img, 0, 30, 32, 2, dark_col)
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_val
	for _i in range(42):
		var rx := rng.randi_range(1, 30)
		var ry := rng.randi_range(3, 19)
		_rect(img, rx, ry, 2, 1, hi_col if rng.randf() > 0.5 else dark_col)
	for _i in range(14):
		var fx := rng.randi_range(1, 30)
		var fy := rng.randi_range(24, 29)
		_rect(img, fx, fy, 2, 1, dark_col)

func _draw_floor_base_32(img: Image, base_col: Color, speckle_a: Color, speckle_b: Color, seed_val: int) -> void:
	_rect(img, 0, 0, 32, 32, base_col)
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_val
	for _i in range(48):
		var rx := rng.randi_range(0, 30)
		var ry := rng.randi_range(0, 30)
		_rect(img, rx, ry, 2, 2, speckle_a if rng.randf() > 0.45 else speckle_b)

func _build_tex(key: String) -> Texture2D:
	if TILE_ASSET_MAP.has(key):
		var ext_t := _load_external_tex(str(TILE_ASSET_MAP[key]))
		if ext_t != null:
			return ext_t
	if PROP_ASSET_MAP.has(key):
		var ext_p := _load_external_tex(str(PROP_ASSET_MAP[key]))
		if ext_p != null:
			return ext_p

	match key:
		"sky_void":
			var img := _new_img(32, 32)
			return ImageTexture.create_from_image(img)
		"floor_dirt", "floor_dirt_1", "floor_dirt_2":
			var img := _new_img(32, 32)
			_draw_floor_base_32(img, Color("#3b2820"), Color("#4b342a"), Color("#2c1d17"), 101)
			return ImageTexture.create_from_image(img)
		"floor_stone", "floor_stone_1", "floor_stone_2", "floor_stone_3", "floor_stone_rune":
			var img := _new_img(32, 32)
			_draw_floor_base_32(img, Color("#2b313d"), Color("#373f4e"), Color("#1f242d"), 102)
			return ImageTexture.create_from_image(img)
		"floor_grass", "floor_grass_1":
			var img := _new_img(32, 32)
			_draw_floor_base_32(img, Color("#2f6e49"), Color("#44945e"), Color("#215134"), 103)
			return ImageTexture.create_from_image(img)
		"floor_water", "water_shore_n", "water_shore_ne", "water_shore_se", "water_waterfall":
			var img := _new_img(32, 32)
			_draw_floor_base_32(img, Color("#1b4d72"), Color("#266796"), Color("#123652"), 104)
			return ImageTexture.create_from_image(img)
		"floor_wood":
			var img := _new_img(32, 32)
			_rect(img, 0, 0, 32, 32, Color("#7c5132"))
			for y in [0, 8, 16, 24]:
				_rect(img, 0, y, 32, 2, Color("#56351e"))
				_rect(img, 0, y + 2, 32, 1, Color("#956642"))
			return ImageTexture.create_from_image(img)

		"wall_dirt":
			var w_img := _tint_wall_from_asset("res://assets/tiles/wall_stone_2.png", Color("#9a6544"), 0.98)
			if w_img == null:
				w_img = _new_img(32, 32)
				_draw_wall_base_32(w_img, Color("#6b4735"), Color("#845944"), Color("#4b3023"), Color("#2e1c14"), 201)
			return ImageTexture.create_from_image(w_img)

		"wall_clay":
			var w_img := _tint_wall_from_asset("res://assets/tiles/wall_stone_3.png", Color("#c26a43"), 1.0)
			if w_img == null:
				w_img = _new_img(32, 32)
				_draw_wall_base_32(w_img, Color("#965336"), Color("#b36846"), Color("#6d3a24"), Color("#472314"), 202)
			return ImageTexture.create_from_image(w_img)

		"wall_stone", "wall_stone_1", "wall_stone_2", "wall_stone_3":
			var w_img := _new_img(32, 32)
			_draw_wall_base_32(w_img, Color("#5c6473"), Color("#778294"), Color("#3e4552"), Color("#252a33"), 203)
			return ImageTexture.create_from_image(w_img)

		"wall_wood":
			var w_img := _tint_wall_from_asset("res://assets/tiles/floor_wood.png", Color("#9e653d"), 0.94)
			if w_img != null:
				_rect(w_img, 0, 0, 32, 2, Color(0.76, 0.54, 0.35, 0.55))
				_rect(w_img, 0, 21, 32, 2, Color(0.22, 0.13, 0.07, 0.85))
				for y in range(23, 32):
					for x in range(32):
						var c := w_img.get_pixel(x, y)
						w_img.set_pixel(x, y, Color(c.r * 0.65, c.g * 0.62, c.b * 0.58, 1.0))
				_rect(w_img, 0, 30, 32, 2, Color(0.18, 0.10, 0.05, 0.92))
			else:
				w_img = _new_img(32, 32)
				_draw_wall_base_32(w_img, Color("#8f5d38"), Color("#b07a4e"), Color("#663f24"), Color("#3f2614"), 204)
				for x in [7, 15, 23]:
					_rect(w_img, x, 0, 1, 32, Color("#4a2d18"))
			return ImageTexture.create_from_image(w_img)

		"wall_copper":
			var w_img := _tint_wall_from_asset("res://assets/tiles/wall_stone_0.png", Color("#8a6450"), 0.96)
			if w_img == null:
				w_img = _new_img(32, 32)
				_draw_wall_base_32(w_img, Color("#6e4b3a"), Color("#865c47"), Color("#4b3226"), Color("#2b1c15"), 205)
			_stamp_ore_veins(w_img, Color("#f08c3a"), Color("#ffd89b"), Color("#7c3513"), [
				Vector2i(5, 6), Vector2i(19, 8), Vector2i(11, 15), Vector2i(23, 22), Vector2i(7, 25)
			])
			return ImageTexture.create_from_image(w_img)

		"wall_iron":
			var w_img := _tint_wall_from_asset("res://assets/tiles/wall_stone_1.png", Color("#6c7a94"), 0.95)
			if w_img == null:
				w_img = _new_img(32, 32)
				_draw_wall_base_32(w_img, Color("#535b6b"), Color("#6a7487"), Color("#373d4a"), Color("#21252e"), 206)
			_stamp_ore_veins(w_img, Color("#74b9ff"), Color("#e8fbff"), Color("#274060"), [
				Vector2i(6, 5), Vector2i(21, 9), Vector2i(13, 16), Vector2i(8, 24), Vector2i(24, 24)
			])
			return ImageTexture.create_from_image(w_img)

		"wall_core_ruin":
			var w_img := _tint_wall_from_asset("res://assets/tiles/wall_stone_2.png", Color("#325872"), 0.92)
			if w_img == null:
				w_img = _new_img(32, 32)
				_draw_wall_base_32(w_img, Color("#243b4a"), Color("#385d73"), Color("#162630"), Color("#0d171d"), 207)
			_stamp_ore_veins(w_img, Color("#38d9a9"), Color("#c3fae8"), Color("#0b4f4a"), [
				Vector2i(13, 7), Vector2i(6, 15), Vector2i(22, 14), Vector2i(14, 24)
			])
			return ImageTexture.create_from_image(w_img)

		"crack_1":
			var c_img := _new_img(32, 32)
			for p in [
				Vector2i(12, 6), Vector2i(13, 7), Vector2i(14, 8), Vector2i(14, 9),
				Vector2i(15, 10), Vector2i(16, 11), Vector2i(16, 12), Vector2i(13, 13),
				Vector2i(12, 14), Vector2i(17, 13)
			]:
				_rect(c_img, p.x, p.y, 2, 2, Color(0.06, 0.05, 0.07, 0.78))
			return ImageTexture.create_from_image(c_img)

		"crack_2":
			var c_img := _new_img(32, 32)
			for p in [
				Vector2i(9, 4), Vector2i(11, 6), Vector2i(13, 8), Vector2i(15, 10),
				Vector2i(17, 12), Vector2i(19, 14), Vector2i(21, 16), Vector2i(13, 14),
				Vector2i(11, 16), Vector2i(9, 18), Vector2i(21, 8), Vector2i(19, 10),
				Vector2i(15, 22), Vector2i(16, 24), Vector2i(17, 26), Vector2i(12, 24)
			]:
				_rect(c_img, p.x, p.y, 2, 2, Color(0.04, 0.03, 0.05, 0.92))
			return ImageTexture.create_from_image(c_img)

		"core_altar":
			var img := _new_img(64, 64)
			var rune_base := _load_external_img("res://assets/tiles/floor_stone_rune.png")
			if rune_base != null:
				rune_base.resize(48, 36, Image.INTERPOLATE_LANCZOS)
				_rect(img, 7, 25, 50, 38, Color(0.08, 0.11, 0.17, 0.92))
				img.blend_rect(rune_base, Rect2i(0, 0, 48, 36), Vector2i(8, 24))
				_rect(img, 14, 54, 6, 3, Color("#38d9a9"))
				_rect(img, 44, 54, 6, 3, Color("#38d9a9"))
				_rect(img, 28, 56, 8, 3, Color("#7ef9ff"))
			else:
				_rect(img, 8, 36, 48, 22, Color("#243342"))
				_rect(img, 12, 32, 40, 18, Color("#3b4d63"))
			var cry := _load_external_img("res://assets/props/crystal_blue_lg.png")
			if cry != null:
				var dx := (64 - cry.get_width()) / 2
				var dy := maxi(2, 42 - cry.get_height())
				img.blend_rect(cry, Rect2i(0, 0, cry.get_width(), cry.get_height()), Vector2i(dx, dy))
			else:
				_rect(img, 24, 8, 16, 30, Color("#0fb9b1"))
				_rect(img, 28, 4, 8, 34, Color("#38d9a9"))
			return ImageTexture.create_from_image(img)

		"job_shrine":
			var img := _new_img(48, 56)
			# Golden-trimmed rune pedestal + radiant violet-gold obelisk
			_rect(img, 8, 38, 32, 14, Color("#1e293b"))
			_rect(img, 10, 36, 28, 12, Color("#334155"))
			_rect(img, 12, 36, 24, 3, Color("#facc15"))
			_rect(img, 14, 46, 20, 3, Color("#a855f7"))
			# Stele body
			_rect(img, 16, 12, 16, 25, Color("#475569"))
			_rect(img, 18, 8, 12, 29, Color("#64748b"))
			_rect(img, 20, 5, 8, 4, Color("#facc15"))
			_rect(img, 22, 3, 4, 3, Color("#fef08a"))
			# Glowing class emblem runes (sword/dagger/wind)
			_rect(img, 22, 13, 4, 16, Color("#c084fc"))
			_rect(img, 19, 18, 10, 3, Color("#fde047"))
			_rect(img, 23, 14, 2, 14, Color("#f5f3ff"))
			_add_outline(img, Color("#0f172a"))
			return ImageTexture.create_from_image(img)

		"shop_npc":
			var img := _new_img(48, 56)
			# Wooden supply counter with emerald-gold awning & hooded merchant
			# Merchant hood & cloak behind counter
			_rect(img, 18, 9, 12, 11, Color("#0f766e"))
			_rect(img, 20, 7, 8, 4, Color("#14b8a6"))
			_rect(img, 20, 12, 8, 6, Color("#f7d7b5"))
			_px(img, 22, 14, Color("#1e293b"))
			_px(img, 25, 14, Color("#1e293b"))
			_rect(img, 16, 20, 16, 12, Color("#115e59"))
			_rect(img, 19, 21, 10, 10, Color("#14b8a6"))
			_rect(img, 22, 21, 4, 10, Color("#facc15"))
			# Striped merchant canopy
			_rect(img, 6, 4, 36, 5, Color("#b45309"))
			for sx in range(8, 38, 6):
				_rect(img, sx, 4, 3, 5, Color("#f59e0b"))
			_rect(img, 8, 9, 2, 23, Color("#78350f"))
			_rect(img, 38, 9, 2, 23, Color("#78350f"))
			# Supply counter & goods (potions + gold coins)
			_rect(img, 7, 30, 34, 6, Color("#92400e"))
			_rect(img, 8, 31, 32, 3, Color("#b45309"))
			_rect(img, 9, 36, 30, 15, Color("#5c3a21"))
			_rect(img, 11, 38, 26, 11, Color("#78350f"))
			# Gold coin emblem on counter front
			_rect(img, 21, 40, 6, 6, Color("#facc15"))
			_rect(img, 22, 41, 4, 4, Color("#fef08a"))
			# Tiny red potion & lantern on table
			_rect(img, 12, 26, 4, 4, Color("#ef4444"))
			_rect(img, 13, 25, 2, 1, Color("#e2e8f0"))
			_rect(img, 32, 25, 4, 5, Color("#f59e0b"))
			_rect(img, 33, 26, 2, 3, Color("#fef08a"))
			_add_outline(img, Color("#0f172a"))
			return ImageTexture.create_from_image(img)

		"slime_king_dungeon":
			var img := _new_img(32, 32)
			# Giant royal crimson-emerald boss slime with jeweled gold crown
			_rect(img, 5, 11, 22, 16, Color("#15803d"))
			_rect(img, 7, 8, 18, 17, Color("#22c55e"))
			_rect(img, 3, 18, 26, 10, Color("#166534"))
			_rect(img, 8, 10, 14, 7, Color("#4ade80"))
			# Golden crown with ruby gem
			_rect(img, 9, 5, 14, 4, Color("#f59e0b"))
			_rect(img, 9, 2, 3, 4, Color("#facc15"))
			_rect(img, 14, 1, 4, 5, Color("#facc15"))
			_rect(img, 20, 2, 3, 4, Color("#facc15"))
			_rect(img, 15, 5, 2, 2, Color("#ef4444"))
			# Fierce glowing eyes & brow
			_rect(img, 9, 14, 4, 4, Color("#fef08a"))
			_rect(img, 19, 14, 4, 4, Color("#fef08a"))
			_rect(img, 11, 15, 2, 3, Color("#991b1b"))
			_rect(img, 20, 15, 2, 3, Color("#991b1b"))
			_rect(img, 13, 21, 6, 2, Color("#14532d"))
			_add_outline(img, Color("#052e16"))
			return ImageTexture.create_from_image(img)

		"slime_king_sky":
			var img := _new_img(32, 32)
			# Giant radiant azure-violet Wind Crystal Slime King with golden-cyan crown
			_rect(img, 5, 11, 22, 16, Color("#2563eb"))
			_rect(img, 7, 8, 18, 17, Color("#38bdf8"))
			_rect(img, 3, 18, 26, 10, Color("#1d4ed8"))
			_rect(img, 8, 10, 14, 7, Color("#7dd3fc"))
			# Radiant golden-crystal crown
			_rect(img, 9, 5, 14, 4, Color("#eab308"))
			_rect(img, 9, 2, 3, 4, Color("#fef08a"))
			_rect(img, 14, 1, 4, 5, Color("#fef08a"))
			_rect(img, 20, 2, 3, 4, Color("#fef08a"))
			_rect(img, 15, 5, 2, 2, Color("#a855f7"))
			# Glowing violet-gold eyes
			_rect(img, 9, 14, 4, 4, Color("#fef9c3"))
			_rect(img, 19, 14, 4, 4, Color("#fef9c3"))
			_rect(img, 11, 15, 2, 3, Color("#3b0764"))
			_rect(img, 20, 15, 2, 3, Color("#3b0764"))
			_rect(img, 13, 21, 6, 2, Color("#1e3a8a"))
			_add_outline(img, Color("#0f172a"))
			return ImageTexture.create_from_image(img)

		"wind_bolt":
			var w_img := _new_img(24, 24)
			for y in range(24):
				for x in range(24):
					var dx := float(x) - 11.5
					var dy := float(y) - 11.5
					var r := sqrt(dx * dx + dy * dy)
					if r <= 10.5:
						var ang := atan2(dy, dx)
						var swirl := 0.5 + 0.5 * sin(ang * 3.0 + r * 0.65)
						var falloff := clampf(1.0 - r / 10.5, 0.0, 1.0)
						var a := clampf(falloff * (0.55 + 0.45 * swirl) * 1.25, 0.0, 1.0)
						if r < 4.0:
							w_img.set_pixel(x, y, Color(0.92, 0.99, 1.0, clampf(a * 1.2, 0.0, 1.0)))
						else:
							w_img.set_pixel(x, y, Color(0.32, 0.88, 1.0, a))
			return ImageTexture.create_from_image(w_img)

		"swing_arc":
			var arc_img := _new_img(48, 48)
			var span := 1.28
			for y in range(48):
				for x in range(48):
					var dx := float(x) - 23.5
					var dy := float(y) - 23.5
					var r := sqrt(dx * dx + dy * dy)
					var ang := atan2(dy, dx)
					if absf(ang) <= span:
						var t := absf(ang) / span
						var outer_r := 22.0 - t * t * 3.8
						var inner_r := 11.5 + t * t * 6.8
						if r >= inner_r and r <= outer_r:
							var radial := (r - inner_r) / maxf(0.1, outer_r - inner_r)
							var alpha := pow(1.0 - t * t, 0.72) * clampf(radial * 1.45, 0.0, 1.0) * 0.90
							var core := clampf((radial - 0.50) / 0.50, 0.0, 1.0) * (1.0 - t * 0.52)
							arc_img.set_pixel(x, y, Color(lerpf(0.86, 1.0, core), lerpf(0.91, 1.0, core), 1.0, alpha))
			return ImageTexture.create_from_image(arc_img)

	# 16x16 procedural items, tools, slimes, workbench (crisp nearest-scaled in world/HUD)
	var img := _new_img(16, 16)
	match key:
		"player":
			_rect(img, 5, 2, 6, 5, Color("#d9822b"))
			_rect(img, 6, 3, 4, 3, Color("#f7d7b5"))
			_px(img, 6, 4, Color("#1f2430"))
			_px(img, 9, 4, Color("#1f2430"))
			_rect(img, 4, 7, 8, 5, Color("#3b82f6"))
			_rect(img, 5, 8, 6, 3, Color("#60a5fa"))
			_rect(img, 5, 12, 2, 3, Color("#4b3527"))
			_rect(img, 9, 12, 2, 3, Color("#4b3527"))
			_rect(img, 6, 1, 4, 1, Color("#f59e0b"))

		"workbench":
			_rect(img, 2, 4, 12, 4, Color("#9c6644"))
			_rect(img, 3, 5, 10, 2, Color("#b08968"))
			_rect(img, 2, 8, 12, 6, Color("#6b4423"))
			_rect(img, 3, 9, 2, 5, Color("#4a2e16"))
			_rect(img, 11, 9, 2, 5, Color("#4a2e16"))
			_rect(img, 4, 2, 4, 2, Color("#94a3b8"))
			_rect(img, 10, 2, 3, 2, Color("#f59e0b"))

		"torch":
			_rect(img, 7, 7, 2, 8, Color("#6b4423"))
			_rect(img, 6, 6, 4, 2, Color("#4a2e16"))
			_rect(img, 6, 3, 4, 3, Color("#ff7f11"))
			_rect(img, 7, 2, 2, 3, Color("#ffd166"))
			_px(img, 7, 2, Color("#ffffff"))

		"slime_green":
			_rect(img, 3, 6, 10, 8, Color("#2ecc71"))
			_rect(img, 4, 4, 8, 9, Color("#55efc4"))
			_rect(img, 2, 9, 12, 5, Color("#27ae60"))
			_rect(img, 5, 6, 2, 2, Color("#ffffff"))
			_rect(img, 9, 6, 2, 2, Color("#ffffff"))
			_px(img, 6, 7, Color("#1e272e"))
			_px(img, 10, 7, Color("#1e272e"))
			_px(img, 5, 5, Color("#a3ffde"))

		"slime_orange":
			_rect(img, 3, 6, 10, 8, Color("#e67e22"))
			_rect(img, 4, 4, 8, 9, Color("#f39c12"))
			_rect(img, 2, 9, 12, 5, Color("#d35400"))
			_rect(img, 5, 6, 2, 2, Color("#fff5cc"))
			_rect(img, 9, 6, 2, 2, Color("#fff5cc"))
			_px(img, 6, 7, Color("#2c1608"))
			_px(img, 10, 7, Color("#2c1608"))

		"slime_purple":
			_rect(img, 3, 6, 10, 8, Color("#8b5cf6"))
			_rect(img, 4, 4, 8, 9, Color("#a855f7"))
			_rect(img, 2, 9, 12, 5, Color("#6d28d9"))
			# Golden elite crystal crown
			_rect(img, 5, 2, 6, 2, Color("#facc15"))
			_px(img, 5, 1, Color("#fef08a"))
			_px(img, 8, 1, Color("#fef08a"))
			_px(img, 10, 1, Color("#fef08a"))
			_rect(img, 5, 6, 2, 2, Color("#fef08a"))
			_rect(img, 9, 6, 2, 2, Color("#fef08a"))
			_px(img, 6, 7, Color("#1e1b4b"))
			_px(img, 10, 7, Color("#1e1b4b"))
			_px(img, 4, 5, Color("#e9d5ff"))

		"wood_pickaxe":
			_draw_pickaxe(img, Color("#b08968"), Color("#7f5539"))
		"copper_pickaxe":
			_draw_pickaxe(img, Color("#e87c3e"), Color("#ffbe76"))
		"iron_pickaxe":
			_draw_pickaxe(img, Color("#74b9ff"), Color("#dff9fb"))

		"copper_sword":
			_draw_sword(img, Color("#e87c3e"), Color("#ffbe76"))
		"iron_sword":
			_draw_sword(img, Color("#74b9ff"), Color("#dff9fb"))
		"novice_club":
			for i in range(3, 12):
				_px(img, i, 15 - i, Color("#8d5e3c"))
				_px(img, i + 1, 15 - i, Color("#5c3a21"))
			_rect(img, 9, 2, 5, 4, Color("#a47148"))
			_rect(img, 10, 3, 3, 2, Color("#c69c6d"))
			_px(img, 11, 2, Color("#ddb892"))
			_add_outline(img, Color("#241710"))
		"novice_dagger":
			for i in range(6, 12):
				_px(img, i, 14 - i, Color("#cbd5e1"))
				_px(img, i - 1, 14 - i, Color("#f8fafc"))
			_rect(img, 4, 9, 4, 2, Color("#d97706"))
			_rect(img, 3, 11, 2, 2, Color("#78350f"))
			_add_outline(img, Color("#1e293b"))

		"item_dirt":
			_rect(img, 4, 4, 8, 8, Color("#7a503b"))
			_rect(img, 5, 5, 6, 3, Color("#96654d"))
		"item_stone":
			_rect(img, 4, 5, 8, 7, Color("#636e7b"))
			_rect(img, 5, 4, 6, 5, Color("#8395a7"))
		"item_copper_ore":
			_rect(img, 4, 4, 8, 8, Color("#c45b28"))
			_rect(img, 5, 5, 5, 5, Color("#f0932b"))
			_rect(img, 6, 6, 2, 2, Color("#ffbe76"))
		"item_iron_ore":
			_rect(img, 4, 4, 8, 8, Color("#487eb0"))
			_rect(img, 5, 5, 5, 5, Color("#74b9ff"))
			_rect(img, 6, 6, 2, 2, Color("#dff9fb"))
		"item_slime_gel":
			_rect(img, 4, 6, 8, 6, Color("#2ecc71"))
			_rect(img, 5, 5, 6, 5, Color("#55efc4"))
			_px(img, 6, 6, Color("#ffffff"))
		"item_berry":
			_rect(img, 5, 5, 6, 6, Color("#e84393"))
			_rect(img, 6, 6, 3, 3, Color("#fd79a8"))
			_rect(img, 7, 3, 3, 2, Color("#2ecc71"))
		"item_hp_potion":
			_rect(img, 6, 2, 4, 2, Color("#d97706"))
			_rect(img, 6, 4, 4, 2, Color("#cbd5e1"))
			_rect(img, 4, 6, 8, 7, Color("#ef4444"))
			_rect(img, 5, 7, 6, 5, Color("#f87171"))
			_rect(img, 5, 7, 2, 2, Color("#fecaca"))
			_add_outline(img, Color("#1e293b"))
		"item_high_potion":
			_rect(img, 6, 2, 4, 2, Color("#facc15"))
			_rect(img, 6, 4, 4, 2, Color("#e2e8f0"))
			_rect(img, 3, 6, 10, 7, Color("#dc2626"))
			_rect(img, 4, 7, 8, 5, Color("#fb7185"))
			_rect(img, 4, 10, 8, 2, Color("#facc15"))
			_rect(img, 5, 7, 2, 2, Color("#fff1f2"))
			_add_outline(img, Color("#1e1b4b"))
		"item_slime_core":
			_rect(img, 5, 3, 6, 10, Color("#7c3aed"))
			_rect(img, 3, 5, 10, 6, Color("#a855f7"))
			_rect(img, 6, 5, 4, 6, Color("#38bdf8"))
			_rect(img, 7, 6, 2, 3, Color("#e0f2fe"))
			_add_outline(img, Color("#1e1b4b"))
		"item_gold_coin":
			_rect(img, 4, 3, 8, 10, Color("#d97706"))
			_rect(img, 3, 4, 10, 8, Color("#f59e0b"))
			_rect(img, 5, 4, 6, 8, Color("#facc15"))
			_rect(img, 7, 5, 2, 6, Color("#fef08a"))
			_add_outline(img, Color("#451a03"))
		"item_core_shard":
			_rect(img, 6, 2, 4, 12, Color("#00cec9"))
			_rect(img, 5, 4, 6, 8, Color("#38d9a9"))
			_rect(img, 7, 5, 2, 6, Color("#e0ffff"))
		"item_reforge_stone": # only if the picture is missing
			_rect(img, 5, 3, 6, 10, Color("#7c3aed"))
			_rect(img, 3, 5, 10, 6, Color("#8b5cf6"))
			_rect(img, 6, 5, 3, 4, Color("#ddd6fe"))
			_add_outline(img, Color("#2e1065"))
		_:
			_rect(img, 2, 2, 12, 12, Color("#ff00ff"))

	return ImageTexture.create_from_image(img)

func _add_outline(img: Image, outline_col: Color) -> void:
	var w := img.get_width()
	var h := img.get_height()
	var copy := img.duplicate()
	var dirs: Array[Vector2i] = [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]
	for y in range(h):
		for x in range(w):
			if copy.get_pixel(x, y).a > 0.1:
				continue
			for d: Vector2i in dirs:
				var nx: int = x + d.x
				var ny: int = y + d.y
				if nx >= 0 and ny >= 0 and nx < w and ny < h and copy.get_pixel(nx, ny).a > 0.5:
					img.set_pixel(x, y, outline_col)
					break

func _draw_pickaxe(img: Image, head: Color, hi: Color) -> void:
	for i in range(4, 13):
		_px(img, i, 15 - i, Color("#8d5e3c"))
		_px(img, i + 1, 15 - i, Color("#5c3a21"))
	_rect(img, 4, 2, 6, 2, head)
	_rect(img, 9, 3, 3, 2, head)
	_rect(img, 11, 5, 2, 4, head)
	_px(img, 5, 2, hi)
	_px(img, 10, 3, hi)
	_add_outline(img, Color("#241710"))

func _draw_sword(img: Image, blade: Color, hi: Color) -> void:
	for i in range(5, 13):
		_px(img, i, 15 - i, blade)
		_px(img, i - 1, 15 - i, hi)
	_rect(img, 3, 10, 4, 2, Color("#f59e0b"))
	_rect(img, 2, 12, 2, 2, Color("#7f5539"))
	_add_outline(img, Color("#241710"))
