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

const EquipmentInstance = preload("res://scripts/equipment/equipment_instance.gd")
const SkillDataScript = preload("res://scripts/skills/skill_data.gd")
const SkillMotionScript = preload("res://scripts/skills/skill_motion.gd")
const JobSystemScript = preload("res://scripts/core/job_system.gd")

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

func _init() -> void:
	settings = default_settings()

func _ready() -> void:
	name = "AutoBattle"
	if player == null and get_parent() is Node2D:
		player = get_parent() as Node2D
	# Run before the player each physics frame so commands take effect in the same step.
	process_physics_priority = -10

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
	_manual_pause = 0.0
	_stop_channel_hold()

func _release_target() -> void:
	var had := _target != null or _pickup_target != null
	_target = null
	_pickup_target = null
	_stop_channel_hold()
	if had and player != null and player.has_method("clear_mouse_move_target"):
		player.call("clear_mouse_move_target")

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
	for k: Variant in _pickup_skip.keys():
		_pickup_skip[k] = float(_pickup_skip[k]) - delta
		if float(_pickup_skip[k]) <= 0.0:
			_pickup_skip.erase(k)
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
	if bool(settings.get("auto_target_enabled", true)):
		_tick_combat(delta)
	else:
		_target = null
		_stop_channel_hold()
	if get_current_target() == null and bool(settings.get("auto_pickup_enabled", true)):
		_tick_pickup(delta)
	elif _pickup_target != null:
		_pickup_target = null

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

func find_target() -> Node2D:
	var radius := float(settings.get("auto_target_radius_px", 260.0))
	var best: Node2D = null
	var best_d := INF
	for node in player.get_tree().get_nodes_in_group("enemies"):
		if not is_valid_enemy(node):
			continue
		var e := node as Node2D
		if e.global_position.distance_to(anchor) > radius:
			continue
		var d := e.global_position.distance_to(player.global_position)
		if d < best_d:
			best_d = d
			best = e
	return best

func _tick_combat(delta: float) -> void:
	var tgt := get_current_target()
	var leash := float(settings.get("auto_target_radius_px", 260.0)) + float(settings.get("target_leash_margin_px", 40.0))
	if tgt != null and (not is_valid_enemy(tgt) or tgt.global_position.distance_to(anchor) > leash):
		_release_target()
		tgt = null
	if tgt == null:
		tgt = find_target()
		if tgt == null:
			_stop_channel_hold()
			return
		_target = weakref(tgt)
	_pickup_target = null
	# Basic attack: the player's own locked-target logic walks into range and swings.
	if player.has_method("command_attack_target"):
		var locked: Variant = player.get("_locked_target")
		var same: bool = locked is WeakRef and (locked as WeakRef).get_ref() == tgt
		if not same:
			player.call("command_attack_target", tgt)
	if bool(settings.get("auto_skill_enabled", true)):
		_tick_skills(tgt, delta)
	else:
		_stop_channel_hold() # switched off during a held skill: let go of it

func _skill_reach(skill: Dictionary) -> float:
	# A slow skill may ask for close targets, so that none can walk out of its radius in time.
	var near := SkillDataScript.get_mech_float(skill, "auto_range_px", 0.0)
	if near > 0.0:
		return near / 0.95 # the caller keeps a 5 % margin
	var rng := float(skill.get("range_px", 0.0))
	if rng <= 0.0:
		rng = float(skill.get("radius_px", 0.0))
	# A skill that dashes forward first reaches that much further (MOTION-1). One that must pick its
	# target within range_px sets auto_range_px instead.
	rng += SkillMotionScript.forward_dash_px(skill)
	var basic := float(player.call("get_primary_attack_range")) if player.has_method("get_primary_attack_range") else 70.0
	return maxf(rng, basic)

func _tick_skills(tgt: Node2D, delta: float) -> void:
	var executor: Variant = player.get("skill_executor")
	# Hold a channelled skill (lancer R) while the target lives, then let go.
	if executor != null and str(executor.call("get_channel_slot")) != "":
		_channel_time += delta
		player.set("skill_aim_override", tgt.global_position)
		var keep := _keep_spinning(executor, tgt) if bool(executor.call("is_spinning")) else _channel_time < float(settings.get("channel_max_sec", 3.0))
		player.set("skill_hold_override", keep)
		_holding_channel = keep
		return
	if _holding_channel:
		_stop_channel_hold()
	var dist := player.global_position.distance_to(tgt.global_position)
	var caster: Variant = player.get("skill_caster")
	if caster == null:
		return
	# A job may set its own order: the warrior's held spin blocks the rest, so it comes last.
	var order: Array = settings.get("skill_priority", SLOTS)
	var job_order: Variant = JobSystemScript.get_job_data(str(player.get("job_id"))).get("auto_skill_priority", null)
	if job_order is Array and not (job_order as Array).is_empty():
		order = job_order
	for slot_v: Variant in order:
		var slot := str(slot_v)
		var skill := _usable_skill(slot, dist)
		if skill.is_empty():
			continue
		var chk: Dictionary = caster.call("check_cast", skill, player.call("get_skill_cast_context", skill))
		if not bool(chk.get("ok", false)):
			continue
		player.set("skill_aim_override", tgt.global_position)
		var ok := bool(player.call("try_cast_engine_slot", slot))
		if ok and executor != null and str(executor.call("get_channel_slot")) != "":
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
	return {} if skill.is_empty() or dist > _skill_reach(skill) * 0.95 else skill

## Turning on costs all other attacks, so the key is held only against a group of normal monsters and
## until a stronger skill is ready. Letting go during the first lap still finishes that lap.
func _keep_spinning(executor: Object, tgt: Node2D) -> bool:
	var spin: Dictionary = executor.call("get_channel_skill")
	if spin.is_empty() or tgt.is_in_group("bosses"):
		return false
	if int(executor.call("count_spin_targets")) < int(SkillDataScript.get_mech_float(spin, "auto_hold_min_targets", 3.0)):
		return false
	var caster: Object = player.get("skill_caster")
	var own_slot := str(executor.call("get_channel_slot"))
	var dist := player.global_position.distance_to(tgt.global_position)
	for slot: String in SLOTS:
		var skill := _usable_skill(slot, dist)
		if slot == own_slot:
			if skill.is_empty(): # unticked meanwhile
				return false
			continue
		if skill.is_empty() or float(caster.call("get_cooldown_remaining", str(skill["id"]))) > 0.0:
			continue
		# "busy" is the spin itself; unlock and weapon were checked before it.
		var chk: Dictionary = caster.call("check_cast", skill, player.call("get_skill_cast_context", skill))
		if bool(chk.get("ok", false)) or str(chk.get("reason", "")) == "busy":
			return false
	return true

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
	var best: Node2D = null
	var best_d := INF
	for d in player.get_tree().get_nodes_in_group("loot_drops"):
		if not _drop_usable(d) or _pickup_skip.has(d.get_instance_id()):
			continue
		var n := d as Node2D
		var dist := n.global_position.distance_to(player.global_position)
		if dist > pr or n.global_position.distance_to(anchor) > ar:
			continue
		if not drop_passes_filter(n):
			continue
		if dist < best_d:
			best_d = dist
			best = n
	return best

func _tick_pickup(delta: float) -> void:
	var cur := get_pickup_target()
	if cur != null and not _drop_usable(cur):
		cur = null
		_pickup_target = null
	if cur == null:
		cur = find_pickup()
		if cur == null:
			return
		_pickup_target = weakref(cur)
		_pickup_time = 0.0
	_pickup_time += delta
	if _pickup_time > float(settings.get("pickup_give_up_sec", 4.0)):
		# Still on the ground after walking to it (bag full, blocked): skip it for a while.
		_pickup_skip[cur.get_instance_id()] = float(settings.get("pickup_retry_sec", 6.0))
		_pickup_target = null
		player.call("clear_mouse_move_target")
		return
	player.call("command_move_to", cur.global_position)
