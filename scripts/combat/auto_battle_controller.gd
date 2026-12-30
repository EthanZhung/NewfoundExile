extends Node

## AUTO-001..004: player auto-battle ("掛機"), separate from the AI adventurer bots.
##
## Lives as a child of the player and only issues the same commands a human would:
## command_attack_target() for the basic attack, try_cast_engine_slot() for Q/W/E/R (after
## SkillCaster.check_cast says the skill is ready, so cooldowns / unlocks / weapon checks are
## never bypassed), use_slot_item() for potions, and command_move_to() to walk onto loot that
## the normal pickup magnet then collects. Movement still goes through the player's own
## move_and_slide, so collisions apply.
##
## Rules (GAME_SPEC_FINAL 7.2, DEC-109):
## - Off by default; turned off on scene change, death, and when the player opens a modal UI
##   only pauses it. The enabled flag is never restored from a save.
## - An anchor is recorded when it is switched on. Only enemies within auto_target_radius_px
##   of the anchor are attacked; nothing in range means the player stands still.
## - Any manual move / attack input pauses auto-battle for manual_override_pause_sec, and the
##   anchor then moves to where the player let go (so walking somewhere re-homes the farm spot).
## - Potions: HP below the threshold drinks one legal healing item from the inventory, at most
##   once per auto_potion_interval_sec. No potion = no heal.
## - Pickup: walks only to drops inside the anchor area that pass the rarity / non-equipment
##   filters; a drop that still has not been collected after pickup_give_up_sec (bag full) is
##   skipped for pickup_retry_sec, so there is no endless loop.
## - Walls (AUTO-005, DEC-419): targets and drops are chosen by walking distance and reached along
##   the tile grid. The player only strikes, shoots or casts with a clear line to the target.
##   A target that brings no progress is skipped for a while. Numbers: loot_config `auto_battle_pathing`.
## - Seeking (AUTO-006, DEC-419): in the scenes listed there, with nothing to do nearby, the player
##   walks to the next monster and the anchor goes along. It never seeks bosses, and a boss it
##   happens to pass is only fought when it attacks first.

const EquipmentInstance = preload("res://scripts/equipment/equipment_instance.gd")
const SkillDataScript = preload("res://scripts/skills/skill_data.gd")
const SkillMotionScript = preload("res://scripts/skills/skill_motion.gd")
const JobSystemScript = preload("res://scripts/core/job_system.gd")
const AutoPath = preload("res://scripts/combat/auto_path.gd")

signal enabled_changed(enabled: bool)
signal settings_changed(settings: Dictionary)

const SETTINGS_VERSION := 2 # 2: the warrior skills on Q and W changed places (DEC-335)
const SLOTS: Array[String] = ["Q", "W", "E", "R"]
const NON_EQUIPMENT_KEYS: Array[String] = ["gold", "potion", "enhancement_stone", "reforge_stone", "magnifier", "atlas", "other"]

const FALLBACK_DEFAULTS := {
	"enabled": false,
	"disable_on_scene_change": true,
	"manual_override": true,
	"manual_override_pause_sec": 2.0,
	"auto_potion_enabled": true,
	"auto_potion_hp_threshold": 0.40,
	"auto_potion_interval_sec": 1.0,
	"auto_target_enabled": true,
	"auto_target_radius_px": 260.0,
	"target_leash_margin_px": 40.0,
	"auto_skill_enabled": true,
	"skill_priority": ["R", "E", "W", "Q"],
	"skill_slots": {"Q": true, "W": true, "E": true, "R": true},
	"channel_max_sec": 3.0,
	"auto_pickup_enabled": true,
	"auto_pickup_radius_px": 180.0,
	"pickup_give_up_sec": 4.0,
	"pickup_retry_sec": 6.0,
	"rarity_filters": {"common": true, "uncommon": true, "rare": true, "epic": true, "unique": true, "legendary": true, "ancient": true},
	"non_equipment_filters": {"gold": true, "potion": true, "enhancement_stone": true, "reforge_stone": true, "magnifier": true, "atlas": true, "other": true},
}

## Kept out of `settings`, because those are written into saves and would freeze old numbers there.
const FALLBACK_PATHING := {
	"max_walk_ratio": 2.0, # walking distance allowed, as a multiple of the search radius
	"scan_interval_sec": 0.25,
	"repath_sec": 0.3,
	"stuck_sec": 2.0,
	"progress_px": 14.0,
	"no_hit_sec": 8.0,
	"target_retry_sec": 6.0,
	"seek_scenes": ["dungeon", "atlas_dungeon"],
	"seek_delay_sec": 0.5,
	"seek_max_level_above": 5,
	"seek_boss_gap_px": 340.0,
}
const SEEK_CANDIDATES := 8 # monsters whose route is measured per scan

var player: Node2D = null
var settings: Dictionary = {}
var enabled: bool = false
var anchor: Vector2 = Vector2.ZERO

var _target: WeakRef = null
var _pickup_target: WeakRef = null
var _pickup_time: float = 0.0
var _pickup_skip: Dictionary = {} # drop instance id -> time left to skip
var _potion_cd: float = 0.0
var _manual_pause: float = 0.0
var _channel_time: float = 0.0
var _holding_channel: bool = false

var _pathing: Dictionary = {}
var _path := AutoPath.new()
var _target_skip: Dictionary = {} # enemy instance id -> time left to skip
var _scan_left: float = 0.0
var _pickup_scan_left: float = 0.0
var _progress_pos: Vector2 = Vector2.INF
var _still_time: float = 0.0
var _no_hit_time: float = 0.0
var _target_hp: float = 0.0
var _seek_target: WeakRef = null
var _idle_time: float = 0.0
var _seek_moved: bool = false # the anchor is where seeking led, not where the player chose

func _init() -> void:
	settings = default_settings()
	_pathing = FALLBACK_PATHING.duplicate(true)

func _ready() -> void:
	name = "AutoBattle"
	if player == null and get_parent() is Node2D:
		player = get_parent() as Node2D
	# Run before the player each physics frame so commands take effect in the same step.
	process_physics_priority = -10
	var cfg := get_node_or_null("/root/GameConfig")
	var raw: Variant = cfg.call("get_value", "loot", "auto_battle_pathing", {}) if cfg != null else {}
	if raw is Dictionary:
		_pathing.merge(raw as Dictionary, true)

# ---------------------------------------------------------------------------------------------
# Settings
# ---------------------------------------------------------------------------------------------

static func default_settings() -> Dictionary:
	var out: Dictionary = FALLBACK_DEFAULTS.duplicate(true)
	var loop := Engine.get_main_loop()
	var cfg: Node = null
	if loop is SceneTree:
		cfg = (loop as SceneTree).root.get_node_or_null("GameConfig")
	if cfg != null and cfg.has_method("get_value"):
		var raw: Variant = cfg.call("get_value", "loot", "auto_battle_defaults", {})
		if raw is Dictionary:
			out = merge_settings(out, raw as Dictionary)
	out["enabled"] = false
	return out

## Overlay `src` onto `base`, keeping only known keys with values of the right type.
static func merge_settings(base: Dictionary, src: Dictionary) -> Dictionary:
	var out: Dictionary = base.duplicate(true)
	for key: String in base.keys():
		if not src.has(key):
			continue
		var cur: Variant = base[key]
		var val: Variant = src[key]
		if cur is bool and val is bool:
			out[key] = val
		elif (cur is float or cur is int) and (val is float or val is int) and is_finite(float(val)):
			out[key] = float(val)
		elif cur is Dictionary and val is Dictionary:
			var sub: Dictionary = (cur as Dictionary).duplicate(true)
			for sk: Variant in (val as Dictionary).keys():
				if sub.has(sk) and (val as Dictionary)[sk] is bool:
					sub[sk] = (val as Dictionary)[sk]
			out[key] = sub
		elif cur is Array and val is Array:
			var arr: Array = []
			for v: Variant in val:
				var sv := str(v).to_upper()
				if sv in SLOTS and not arr.has(sv):
					arr.append(sv)
			for s: String in SLOTS:
				if not arr.has(s):
					arr.append(s)
			out[key] = arr
	out["auto_potion_hp_threshold"] = clampf(float(out.get("auto_potion_hp_threshold", 0.4)), 0.05, 1.0)
	out["auto_target_radius_px"] = clampf(float(out.get("auto_target_radius_px", 260.0)), 60.0, 900.0)
	out["auto_pickup_radius_px"] = clampf(float(out.get("auto_pickup_radius_px", 180.0)), 40.0, 900.0)
	return out

## Saved character data -> settings. Saves written before AUTO existed carry the old all-off
## placeholder without settings_version; those fall back to the config defaults.
## In a version 1 warrior save the Q / W checkboxes move along with their skills, once.
func load_from_save(raw: Variant, job_id: String = "") -> void:
	var base := default_settings()
	var version := int((raw as Dictionary).get("settings_version", 0)) if raw is Dictionary else 0
	if version >= 1:
		settings = merge_settings(base, raw as Dictionary)
		if version < 2 and job_id == "warrior":
			var flags: Dictionary = settings["skill_slots"]
			var old_q: bool = flags["Q"]
			flags["Q"] = flags["W"]
			flags["W"] = old_q
	else:
		settings = base
	settings["enabled"] = false
	set_enabled(false)
	settings_changed.emit(settings.duplicate(true))

func export_for_save() -> Dictionary:
	var out: Dictionary = settings.duplicate(true)
	out["enabled"] = false # auto-battle always starts off after loading
	out["settings_version"] = SETTINGS_VERSION
	return out

func set_setting(key: String, value: Variant) -> void:
	if not settings.has(key):
		return
	settings = merge_settings(settings, {key: value})
	settings_changed.emit(settings.duplicate(true))

func set_filter(group_key: String, item_key: String, value: bool) -> void:
	if not (settings.get(group_key, null) is Dictionary):
		return
	var sub: Dictionary = (settings[group_key] as Dictionary).duplicate()
	if not sub.has(item_key):
		return
	sub[item_key] = value
	settings[group_key] = sub
	settings_changed.emit(settings.duplicate(true))

func get_setting(key: String, default_val: Variant = null) -> Variant:
	return settings.get(key, default_val)

# ---------------------------------------------------------------------------------------------
# On / off
# ---------------------------------------------------------------------------------------------

func set_enabled(on: bool, reason: String = "") -> void:
	if on and (player == null or _player_dead()):
		on = false
	if on == enabled:
		return
	enabled = on
	settings["enabled"] = on
	_clear_runtime()
	if on:
		anchor = player.global_position
		_say("自動戰鬥：開啟（以目前位置為中心，半徑 %d）" % int(float(settings.get("auto_target_radius_px", 260.0))))
	else:
		var why: String = str({"scene_change": "（切換地圖）", "death": "（角色倒下）"}.get(reason, ""))
		_say("自動戰鬥：關閉%s" % why)
	enabled_changed.emit(enabled)

func toggle() -> void:
	set_enabled(not enabled)

func on_scene_changing() -> void:
	if bool(settings.get("disable_on_scene_change", true)):
		set_enabled(false, "scene_change")
	else:
		_clear_runtime()

## Called by the player for any manual move / attack / skill input.
func notify_manual_input() -> void:
	if not enabled or not bool(settings.get("manual_override", true)):
		return
	_manual_pause = float(settings.get("manual_override_pause_sec", 2.0))
	# Drop our own targets only: the player's fresh manual move/attack command must survive.
	_target = null
	_pickup_target = null
	_reset_walk()
	_seek_moved = false
	_stop_channel_hold()

func is_paused_by_manual() -> bool:
	return _manual_pause > 0.0

func get_current_target() -> Node2D:
	var t: Variant = _target.get_ref() if _target != null else null
	return t as Node2D if t is Node2D and is_instance_valid(t) else null

func get_pickup_target() -> Node2D:
	var t: Variant = _pickup_target.get_ref() if _pickup_target != null else null
	return t as Node2D if t is Node2D and is_instance_valid(t) else null

func _clear_runtime() -> void:
	_release_target()
	_pickup_target = null
	_pickup_time = 0.0
	_pickup_skip.clear()
	_target_skip.clear()
	_seek_moved = false
	_manual_pause = 0.0
	_stop_channel_hold()

func _release_target() -> void:
	var had := _target != null or _pickup_target != null or _seek_target != null
	_target = null
	_pickup_target = null
	_reset_walk()
	_stop_channel_hold()
	if had and player != null and player.has_method("clear_mouse_move_target"):
		player.call("clear_mouse_move_target")

## Forget the current walk; the next target starts with fresh timers.
func _reset_walk() -> void:
	_seek_target = null
	_path.reset()
	_scan_left = 0.0
	_pickup_scan_left = 0.0
	_idle_time = 0.0
	_still_time = 0.0
	_no_hit_time = 0.0
	_progress_pos = Vector2.INF

func _stop_channel_hold() -> void:
	_holding_channel = false
	_channel_time = 0.0
	if player != null:
		if "skill_hold_override" in player:
			player.set("skill_hold_override", false)
		if "skill_aim_override" in player:
			player.set("skill_aim_override", Vector2.INF)

func _say(msg: String) -> void:
	if player != null and player.has_signal("status_message"):
		player.emit_signal("status_message", msg)

# ---------------------------------------------------------------------------------------------
# Tick
# ---------------------------------------------------------------------------------------------

func _physics_process(delta: float) -> void:
	tick(delta)

func tick(delta: float) -> void:
	if _potion_cd > 0.0:
		_potion_cd = maxf(0.0, _potion_cd - delta)
	_count_down(_pickup_skip, delta)
	_count_down(_target_skip, delta)
	if not enabled or player == null or not is_instance_valid(player):
		return
	if _player_dead():
		set_enabled(false, "death")
		return
	if bool(player.get("transition_locked")):
		return
	if bool(settings.get("auto_potion_enabled", true)):
		_tick_potion()
	if bool(player.get("ui_modal_open")):
		_stop_channel_hold()
		return
	if _manual_pause > 0.0:
		_manual_pause = maxf(0.0, _manual_pause - delta)
		if _manual_pause <= 0.0:
			anchor = player.global_position
		return
	_bind_path()
	_path.tick(delta)
	_scan_left -= delta
	_pickup_scan_left -= delta
	if bool(settings.get("auto_target_enabled", true)):
		_tick_combat(delta)
	else:
		_target = null
		_stop_channel_hold()
	if get_current_target() == null and bool(settings.get("auto_pickup_enabled", true)):
		_tick_pickup(delta)
	elif _pickup_target != null:
		_pickup_target = null
	if get_current_target() == null and get_pickup_target() == null:
		_tick_seek(delta)
	else:
		_seek_target = null
		_idle_time = 0.0

static func _count_down(timers: Dictionary, delta: float) -> void:
	for k: Variant in timers.keys():
		timers[k] = float(timers[k]) - delta
		if float(timers[k]) <= 0.0:
			timers.erase(k)

func _player_dead() -> bool:
	return player.has_method("is_dead") and bool(player.call("is_dead"))

# --- potions ---------------------------------------------------------------------------------

func _tick_potion() -> void:
	if _potion_cd > 0.0:
		return
	var mhp := maxi(1, int(player.get("max_hp")))
	var cur := int(player.get("hp"))
	if float(cur) / float(mhp) >= float(settings.get("auto_potion_hp_threshold", 0.4)):
		return
	var idx := find_potion_slot()
	_potion_cd = float(settings.get("auto_potion_interval_sec", 1.0))
	if idx < 0:
		return
	player.call("use_slot_item", idx)

## Picks the healing item whose heal best fits the missing HP (smallest that covers it, else
## the strongest). Returns -1 when the inventory has none.
func find_potion_slot() -> int:
	var slots: Variant = player.get("slots")
	if not (slots is Array):
		return -1
	var missing := int(player.get("max_hp")) - int(player.get("hp"))
	var best := -1
	var best_heal := 0
	var best_covers := false
	for i in range((slots as Array).size()):
		var entry: Variant = slots[i]
		if not (entry is Dictionary) or (entry as Dictionary).is_empty():
			continue
		if player.has_method("is_locked_slot") and bool(player.call("is_locked_slot", i)):
			continue
		var heal := int(ItemDB.get_item(str((entry as Dictionary).get("id", ""))).get("heal", 0))
		if heal <= 0:
			continue
		var covers := heal >= missing
		if best < 0 or (covers and (not best_covers or heal < best_heal)) or (not covers and not best_covers and heal > best_heal):
			best = i
			best_heal = heal
			best_covers = covers
	return best

# --- combat ----------------------------------------------------------------------------------

static func is_valid_enemy(node: Variant) -> bool:
	if not (node is Node2D) or not is_instance_valid(node):
		return false
	var e := node as Node2D
	if e.is_queued_for_deletion() or not e.is_inside_tree() or not e.is_in_group("enemies"):
		return false
	if "hp" in e and int(e.get("hp")) <= 0:
		return false
	if "_is_dead" in e and bool(e.get("_is_dead")):
		return false
	return true

## Closest enemy of the anchor area by walking distance; null when none can be walked to.
func find_target() -> Node2D:
	_bind_path()
	var radius := float(settings.get("auto_target_radius_px", 260.0))
	var near: Array[Node2D] = []
	for node in player.get_tree().get_nodes_in_group("enemies"):
		if not is_valid_enemy(node) or _target_skip.has(node.get_instance_id()):
			continue
		var e := node as Node2D
		if e.global_position.distance_to(anchor) > radius:
			continue
		if _seek_moved and e.is_in_group("bosses") and not _is_attacked_by(e):
			continue
		near.append(e)
	return _closest_by_walk(near, radius * float(_pathing["max_walk_ratio"]))

func _bind_path() -> void:
	_path.player = player as CharacterBody2D
	_path.world = player.get("world_ref") as Node2D

## Monsters notice the player through walls, so a boss counts only once it is also in sight.
func _is_attacked_by(e: Node2D) -> bool:
	return _path.sees(player.global_position, e.global_position) and e.has_method("is_targeting") and bool(e.call("is_targeting", player))

func _closest_by_walk(nodes: Array[Node2D], max_walk: float) -> Node2D:
	var here := player.global_position
	nodes.sort_custom(func(a: Node2D, b: Node2D) -> bool:
		return a.global_position.distance_squared_to(here) < b.global_position.distance_squared_to(here))
	var best: Node2D = null
	var best_d := INF
	for e in nodes:
		if e.global_position.distance_to(here) >= best_d:
			break # no walk is shorter than the straight line
		var d := _path.walk_distance(e.global_position)
		if d < best_d and d <= max_walk:
			best_d = d
			best = e
	return best

func _set_target(tgt: Node2D) -> void:
	_target = weakref(tgt)
	_pickup_target = null
	_seek_target = null
	_path.reset()
	_still_time = 0.0
	_no_hit_time = 0.0
	_progress_pos = Vector2.INF
	_target_hp = float(tgt.get("hp")) if "hp" in tgt else 0.0

func _tick_combat(delta: float) -> void:
	var tgt := get_current_target()
	var leash := float(settings.get("auto_target_radius_px", 260.0)) + float(settings.get("target_leash_margin_px", 40.0))
	if tgt != null and (not is_valid_enemy(tgt) or tgt.global_position.distance_to(anchor) > leash):
		_release_target()
		tgt = null
	if tgt == null:
		_target = null
		if _scan_left <= 0.0:
			_scan_left = float(_pathing["scan_interval_sec"])
			tgt = find_target()
		if tgt == null:
			_stop_channel_hold()
			return
		_set_target(tgt)
	var here := player.global_position
	var in_range := here.distance_to(tgt.global_position) <= float(player.call("get_primary_attack_range")) * 0.88
	var sees := _path.sees(here, tgt.global_position)
	var direct := sees if in_range else _path.can_walk_straight(here, tgt.global_position)
	if not direct and _scan_left <= 0.0:
		# On a detour: something closer may have come up meanwhile.
		_scan_left = float(_pathing["scan_interval_sec"])
		var other := find_target()
		if other != null and other != tgt:
			_set_target(other)
			return
	if direct:
		# Basic attack: the player's own locked-target logic walks into range and swings.
		var locked: Variant = player.get("_locked_target")
		if not (locked is WeakRef and (locked as WeakRef).get_ref() == tgt):
			player.call("command_attack_target", tgt)
	elif not _path.walk_to(tgt.global_position, float(_pathing["repath_sec"])):
		_skip_target(tgt)
		return
	if _no_progress(tgt, in_range and sees, delta):
		return
	var executor: Variant = player.get("skill_executor")
	var casting := executor != null and str(executor.call("get_channel_slot")) != ""
	if bool(settings.get("auto_skill_enabled", true)) and (sees or casting):
		_tick_skills(tgt, delta)
	else:
		_stop_channel_hold() # switched off or out of sight during a held skill: let go of it

func _skip_target(tgt: Node2D) -> void:
	_target_skip[tgt.get_instance_id()] = float(_pathing["target_retry_sec"])
	_release_target()

## Gives up on a target the player neither gets closer to nor hurts. True when it was dropped.
func _no_progress(tgt: Node2D, attacking: bool, delta: float) -> bool:
	var hp := float(tgt.get("hp")) if "hp" in tgt else 0.0
	if hp < _target_hp:
		_still_time = 0.0
		_no_hit_time = 0.0
	_target_hp = hp
	if _movement_locked():
		return false
	_no_hit_time += delta
	if attacking or _has_moved():
		_still_time = 0.0
	else:
		_still_time += delta
	if _still_time >= float(_pathing["stuck_sec"]):
		_skip_target(tgt)
		return true
	if _no_hit_time >= float(_pathing["no_hit_sec"]):
		_no_hit_time = 0.0
		# Misses happen: change only when there is another target to go for.
		_target_skip[tgt.get_instance_id()] = float(_pathing["target_retry_sec"])
		var other := find_target()
		if other != null:
			_set_target(other)
			return true
		_target_skip.erase(tgt.get_instance_id())
	return false

func _movement_locked() -> bool:
	var executor: Variant = player.get("skill_executor")
	return executor != null and bool(executor.call("locks_movement"))

func _has_moved() -> bool:
	if player.global_position.distance_to(_progress_pos) < float(_pathing["progress_px"]):
		return false
	_progress_pos = player.global_position
	return true

# --- seeking ---------------------------------------------------------------------------------

## Nothing to fight or pick up here: walk to the next monster of the map, taking the anchor along.
func _tick_seek(delta: float) -> void:
	var world := player.get("world_ref") as Node2D
	if world == null or not bool(settings.get("auto_target_enabled", true)) or not (str(world.get("current_scene")) in (_pathing["seek_scenes"] as Array)):
		return
	_idle_time += delta
	if _idle_time < float(_pathing["seek_delay_sec"]):
		return
	var goal: Variant = _seek_target.get_ref() if _seek_target != null else null
	if not is_valid_enemy(goal):
		_seek_target = null
		_idle_time = float(_pathing["seek_delay_sec"]) - float(_pathing["scan_interval_sec"])
		goal = find_seek_target()
		if goal == null:
			return
		_seek_target = weakref(goal)
		_path.reset()
		_still_time = 0.0
		_progress_pos = Vector2.INF
	var walking := _path.walk_to((goal as Node2D).global_position, float(_pathing["repath_sec"]))
	_still_time = 0.0 if _has_moved() or _movement_locked() else _still_time + delta
	if not walking or _still_time >= float(_pathing["stuck_sec"]):
		_target_skip[(goal as Node2D).get_instance_id()] = float(_pathing["target_retry_sec"])
		_seek_target = null
		player.call("clear_mouse_move_target")
		return
	anchor = player.global_position
	_seek_moved = true

func find_seek_target() -> Node2D:
	_bind_path()
	var top_level := int(player.get("level")) + int(_pathing["seek_max_level_above"])
	var gap := float(_pathing["seek_boss_gap_px"])
	var here := player.global_position
	var bosses := player.get_tree().get_nodes_in_group("bosses").filter(is_valid_enemy)
	var found: Array[Node2D] = []
	for node in player.get_tree().get_nodes_in_group("enemies"):
		if not is_valid_enemy(node) or node.is_in_group("bosses") or _target_skip.has(node.get_instance_id()):
			continue
		var e := node as Node2D
		if e.has_method("get_combat_stats") and int((e.call("get_combat_stats") as Dictionary).get("level", 1)) > top_level:
			continue
		if bosses.any(func(b: Node2D) -> bool: return b.global_position.distance_to(e.global_position) < gap):
			continue
		found.append(e)
	found.sort_custom(func(a: Node2D, b: Node2D) -> bool:
		return a.global_position.distance_squared_to(here) < b.global_position.distance_squared_to(here))
	found = found.slice(0, SEEK_CANDIDATES)
	var best := _closest_by_walk(found, INF)
	if best == null:
		for e in found: # none has a way there: let the next scan look further out
			_target_skip[e.get_instance_id()] = float(_pathing["target_retry_sec"])
	return best

func _skill_reach(skill: Dictionary) -> float:
	# A slow skill may ask for close targets, so that none can walk out of its radius in time.
	var near := SkillDataScript.get_mech_float(skill, "auto_range_px", 0.0)
	if near > 0.0:
		return near / 0.95 # the caller keeps a 5 % margin
	var rng := float(skill.get("range_px", 0.0))
	if rng <= 0.0:
		rng = float(skill.get("radius_px", 0.0))
	# A skill that dashes forward before it hits reaches that much further (MOTION-1).
	rng += SkillMotionScript.reach_bonus_px(skill)
	var basic := float(player.call("get_primary_attack_range")) if player.has_method("get_primary_attack_range") else 70.0
	return maxf(rng, basic)

func _tick_skills(tgt: Node2D, delta: float) -> void:
	var executor: Variant = player.get("skill_executor")
	if executor != null and bool(executor.call("is_spinning")):
		return
	# Hold a channelled skill (lancer R) while the target lives, then let go.
	if executor != null and str(executor.call("get_channel_slot")) != "":
		_channel_time += delta
		player.set("skill_aim_override", tgt.global_position)
		var keep := _channel_time < float(settings.get("channel_max_sec", 3.0))
		player.set("skill_hold_override", keep)
		_holding_channel = keep
		return
	if _holding_channel:
		_stop_channel_hold()
	var dist := player.global_position.distance_to(tgt.global_position)
	var caster: Variant = player.get("skill_caster")
	if caster == null:
		return
	# A job may set its own order: the warrior's spin blocks the rest, so it comes last.
	var order: Array = settings.get("skill_priority", SLOTS)
	var job_order: Variant = JobSystemScript.get_job_data(str(player.get("job_id"))).get("auto_skill_priority", null)
	if job_order is Array and not (job_order as Array).is_empty():
		order = job_order
	for slot_v: Variant in order:
		var slot := str(slot_v)
		var skill := _usable_skill(slot, dist)
		if skill.is_empty():
			continue
		if _skip_warrior_v2_auto_cast(skill, tgt):
			continue
		var chk: Dictionary = caster.call("check_cast", skill, player.call("get_skill_cast_context", skill))
		if not bool(chk.get("ok", false)):
			continue
		player.set("skill_aim_override", tgt.global_position)
		var ok := bool(player.call("try_cast_engine_slot", slot, true))
		if ok and executor != null and str(executor.call("get_channel_slot")) != "" and not bool(executor.call("is_spinning")):
			_channel_time = 0.0
			_holding_channel = true
			player.set("skill_hold_override", true)
		else:
			player.set("skill_aim_override", Vector2.INF)
		if ok:
			return # one skill per frame; the shared cast lock spaces the rest

## Skill of `slot` if it is ticked in the settings and reaches a target at `dist`, else {}.
func _usable_skill(slot: String, dist: float) -> Dictionary:
	if not bool((settings.get("skill_slots", {}) as Dictionary).get(slot, true)):
		return {}
	if slot == "Q" and player.has_method("uses_engine_q") and not bool(player.call("uses_engine_q")):
		return {}
	var sid := str(player.call("get_engine_skill_id", slot))
	if sid.is_empty():
		return {}
	var skill := SkillDataScript.get_skill(sid)
	if skill.is_empty():
		return {}
	if SkillDataScript.is_warrior_v2_active() and sid == "SK-WAR-02":
		var caster: Variant = player.get("skill_caster")
		if caster != null and bool(caster.call("has_recast", sid)):
			var q2_reach := SkillDataScript.get_mech_float(skill, "q2_range_px", 320.0)
			return skill if dist <= q2_reach * 0.95 else {}
	return {} if dist > _skill_reach(skill) * 0.95 else skill

## WAR-SK-V2 (DEC-425): keep auto-battle anchored when using W dash, and never waste Q2 into air.
func _skip_warrior_v2_auto_cast(skill: Dictionary, tgt: Node2D) -> bool:
	if not SkillDataScript.is_warrior_v2_active():
		return false
	var behaviour := SkillDataScript.get_behaviour(skill)
	if behaviour == "warrior_v2_dim_slash":
		var to_tgt := tgt.global_position - player.global_position
		if to_tgt.length() < 1.0:
			return false
		var dash_dist := SkillDataScript.get_mech_float(skill, "dash_dist_px", 210.0)
		var dest := player.global_position + to_tgt.normalized() * dash_dist
		var max_r := float(settings.get("auto_target_radius_px", 260.0)) + float(settings.get("target_leash_margin_px", 40.0))
		if dest.distance_to(anchor) > max_r:
			return true
	return false

# --- pickup ----------------------------------------------------------------------------------

## Filter key for a ground drop: a rarity id for equipment, else one of NON_EQUIPMENT_KEYS.
static func classify_drop(item_id: String, item_instance: Dictionary) -> String:
	if not item_instance.is_empty() and EquipmentInstance.is_equipment_entry(item_instance):
		return "rarity:" + EquipmentInstance.normalize_rarity_id(str(item_instance.get("rarity", "common")))
	var info := ItemDB.get_item(item_id)
	var cat := str(info.get("category", ""))
	if item_id == "gold_coin" or cat == "currency":
		return "gold"
	if int(info.get("heal", 0)) > 0:
		return "potion"
	var lid := item_id.to_lower()
	if lid.contains("reforge") or lid.contains("potential"):
		return "reforge_stone"
	if lid.contains("enhance") or lid.contains("forge_stone"):
		return "enhancement_stone"
	if lid.contains("magnif") or lid.contains("appraise"):
		return "magnifier"
	if lid.contains("atlas"):
		return "atlas"
	if cat in ["weapon", "class_weapon", "equipment"]:
		return "rarity:common"
	return "other"

func passes_filter(item_id: String, item_instance: Dictionary) -> bool:
	var key := classify_drop(item_id, item_instance)
	if key.begins_with("rarity:"):
		var rf: Dictionary = settings.get("rarity_filters", {}) as Dictionary
		return bool(rf.get(key.substr(7), true))
	var nf: Dictionary = settings.get("non_equipment_filters", {}) as Dictionary
	return bool(nf.get(key, true))

func drop_passes_filter(drop: Node) -> bool:
	if drop == null or not ("item_id" in drop):
		return true
	var inst: Variant = drop.get("item_instance")
	return passes_filter(str(drop.get("item_id")), inst as Dictionary if inst is Dictionary else {})

## While auto-pickup is on, filtered-out drops are not pulled in by the pickup magnet either.
func allows_magnet(drop: Node) -> bool:
	if not enabled or not bool(settings.get("auto_pickup_enabled", true)):
		return true
	return drop_passes_filter(drop)

func _drop_usable(d: Variant) -> bool:
	if not (d is Node2D) or not is_instance_valid(d) or (d as Node).is_queued_for_deletion():
		return false
	if d.has_method("is_available") and not bool(d.call("is_available")):
		return false
	return true

func find_pickup() -> Node2D:
	var pr := float(settings.get("auto_pickup_radius_px", 180.0))
	var ar := float(settings.get("auto_target_radius_px", 260.0))
	_bind_path()
	var near: Array[Node2D] = []
	for d in player.get_tree().get_nodes_in_group("loot_drops"):
		if not _drop_usable(d) or _pickup_skip.has(d.get_instance_id()):
			continue
		var n := d as Node2D
		if n.global_position.distance_to(player.global_position) > pr or n.global_position.distance_to(anchor) > ar:
			continue
		if drop_passes_filter(n):
			near.append(n)
	return _closest_by_walk(near, pr * float(_pathing["max_walk_ratio"]))

func _tick_pickup(delta: float) -> void:
	var cur := get_pickup_target()
	if cur != null and not _drop_usable(cur):
		cur = null
		_pickup_target = null
	if cur == null:
		if _pickup_scan_left > 0.0:
			return
		_pickup_scan_left = float(_pathing["scan_interval_sec"])
		cur = find_pickup()
		if cur == null:
			return
		_path.reset()
		_pickup_target = weakref(cur)
		_pickup_time = 0.0
	_pickup_time += delta
	if _pickup_time > float(settings.get("pickup_give_up_sec", 4.0)):
		# Still on the ground after walking to it (bag full, blocked): skip it for a while.
		_pickup_skip[cur.get_instance_id()] = float(settings.get("pickup_retry_sec", 6.0))
		_pickup_target = null
		player.call("clear_mouse_move_target")
		return
	_path.walk_to(cur.global_position, float(_pathing["repath_sec"]))
