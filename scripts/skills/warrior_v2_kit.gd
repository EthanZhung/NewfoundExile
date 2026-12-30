class_name WarriorV2Kit
extends RefCounted

## WAR-SK-V2 (DEC-426): New 4-skill kit for the Royal Swordsman:
##   Q (SK-WAR-02) 炎龍斬: Q1 270-deg flame sweep (1.8x) -> 2 s recast -> Q2 piercing Flame Dragon (2.8x)
##   W (SK-WAR-01) 次元裂斬: wall-safe 210 px dash (1.5x) + 3 delayed world-space slashes (3 x 0.8x)
##   E (SK-WAR-03) 聖劍裁決: ground 112 px sword array (6 x 0.7x + 3.0x giant sword + 40% slow)
##   R (SK-WAR-04) 雷神劍: tap, or hold to charge blue (x1.5) / yellow (x2) / red (x3); an upward slash (2.0x) and
##     then a giant thunderbolt (4.0x). Red held for 2 s goes off by itself.
## Cross-skill combos:
##   E -> Q1 (聖炎裁決 +0.6x), E -> Q1 -> Q2 (聖焰炎龍 width 76->100), W -> Q1 (裂空炎斬). R takes no part in them.
## All damage flows through SkillExecutor.hit() so CombatResolver, crit, defense, shield & lifesteal match.

const SkillDataScript = preload("res://scripts/skills/skill_data.gd")
const EnemyStatusScript = preload("res://scripts/skills/enemy_skill_status.gd")
const EquipmentInstanceScript = preload("res://scripts/equipment/equipment_instance.gd")
const DelayedHit = preload("res://scripts/combat/delayed_hit.gd")
const Vfx = preload("res://scripts/skills/warrior_v2_vfx.gd")

const TIME_EPS := 0.0001
const DEFAULT_SHAKING_ENABLED := true

var _executor_ref: WeakRef
var player: Node2D
var caster: RefCounted

## Active cast occupying the warrior's body ("q1", "q2", "w", "e", "r", or "").
var _active: Dictionary = {}
## Remaining combo chain window after W stops (0.30 s for W->Q1).
var _w_combo_window: float = 0.0
## World-space independent actors that outlive the body cast (cleared on death/scene_change/reset).
var _dragons: Array[Dictionary] = []
var _rifts: Array[Dictionary] = []
var _arrays: Array[Dictionary] = []
## Only the newest records are kept.
const LOG_MAX := 64
## Recorded SFX events for automated tests and future AudioStreamPlayer hookup.
var sfx_log: Array[Dictionary] = []
## Recorded combo trigger names for HUD feedback and automated tests.
var combo_log: Array[String] = []
## Independent readability toggles (PDF page 7).
var shake_enabled: bool = DEFAULT_SHAKING_ENABLED
var flash_enabled: bool = true
## Clock of the skill's own body pictures (null while the borrowed slashes show).
var _body_clock: DelayedHit = null
## The player's swing this skill started; any later swing belongs to something else.
var _body_swing := -1
## True once the skill itself is over and only its last body pictures still play.
var _body_tail := false

func _init(p_executor: RefCounted) -> void:
	_executor_ref = weakref(p_executor)
	player = p_executor.player
	caster = p_executor.caster

func _exec() -> RefCounted:
	return _executor_ref.get_ref() as RefCounted if _executor_ref != null else null

# ---------------------------------------------------------------------------------------------
# Queries
# ---------------------------------------------------------------------------------------------

func is_active() -> bool:
	return not _active.is_empty()

## From the key press until the thunderbolt lands: hits still hurt, but do not push or slow.
func is_super_armor() -> bool:
	return is_thunder_blade() and not bool(_active["thunder_done"])

func is_thunder_blade() -> bool:
	return str(_active.get("kind", "")) == "r"

func is_charging_by_key() -> bool:
	return is_thunder_blade() and float(_active["release_at"]) < 0.0 and not bool(_active["automatic"])

func locks_movement() -> bool:
	if _active.is_empty():
		return false
	return float(_active.get("t", 0.0)) < float(_active.get("unlock_sec", 0.0)) - TIME_EPS

func locks_actions() -> bool:
	return locks_movement()

func is_dashing() -> bool:
	return not _active.is_empty() and str(_active.get("kind", "")) == "w"

func get_active_arrays() -> Array[Dictionary]:
	return _arrays

func has_q2_recast() -> bool:
	return caster != null and bool(caster.call("has_recast", "SK-WAR-02"))

func _emit_sfx(event_id: String, world_pos: Vector2) -> void:
	sfx_log.append({"id": event_id, "pos": world_pos, "t": Time.get_ticks_msec() / 1000.0})
	if sfx_log.size() > LOG_MAX:
		sfx_log.pop_front()
	if is_instance_valid(player) and player.has_signal("skill_sfx_event"):
		player.emit_signal("skill_sfx_event", event_id, world_pos)

func _record_combo(label: String, col: Color) -> void:
	combo_log.append(label)
	if combo_log.size() > LOG_MAX:
		combo_log.pop_front()
	if is_instance_valid(player) and player.has_method("_float_message"):
		player.call("_float_message", label, col, 17)

func _reduced_vfx() -> bool:
	return EquipmentInstanceScript.reduced_ancient_vfx

func _trigger_shake(amp: float, dur: float, hz: float = 28.0) -> void:
	if not shake_enabled or _reduced_vfx():
		return
	if is_instance_valid(player) and player.has_method("shake_camera"):
		player.call("shake_camera", minf(3.0, amp), dur, hz)

func _snap_attack() -> Dictionary:
	return player.call("snapshot_attack") if is_instance_valid(player) and player.has_method("snapshot_attack") else {}

func _begin_body_pose(dir: Vector2, clip: String, dur: float, hit_sec: float, hit_frame: int, four_dir: bool = true) -> void:
	if not is_instance_valid(player):
		return
	if player.has_method("_face_dir"):
		player.call("_face_dir", dir)
	if player.has_method("play_skill_swing"):
		var cur_facing := str(player.get("_facing"))
		var dir_key := str(player.call("vec_to_dir4", dir, cur_facing)) if four_dir and player.has_method("vec_to_dir4") else ""
		var use_clip := clip if clip != "" and bool(player.call("has_skill_clip", clip, dir_key)) else ""
		var hf := hit_frame
		if dir_key in ["s", "n"]:
			if use_clip == "combo1":
				hf = 9
			elif use_clip == "combo2":
				hf = 7
			elif use_clip == "combo3":
				hf = 5
		player.call("play_skill_swing", dir, hit_sec, dur, 3, use_clip, hf, 0.0, null, four_dir)
		_body_swing = int(player.get("_swing_serial"))

## Times and sizes of the skill pictures (data/config/warrior_v2_art.json).
static func art_config() -> Dictionary:
	return Vfx.tuning()

static func _picture_keys(part: String, first: int = 0) -> Array:
	var keys: Array = []
	for at: Variant in (art_config().get("body", {}) as Dictionary).get(part, []) as Array:
		keys.append([float(at), first + keys.size()])
	return keys

## Feet of the body picture, from the player's position.
func _feet_offset() -> Vector2:
	var spr: Variant = player.get("_sprite")
	if not spr is Node2D:
		return Vector2.ZERO
	return Vector2(0.0, (spr as Node2D).position.y + float(art_config().get("feet_below_centre_px", 38.5)) * _body_scale())

func _body_scale() -> float:
	var spr: Variant = player.get("_sprite")
	return absf((spr as Node2D).scale.y) if spr is Node2D else 1.0

func _effects(skill: String, ref: String, color: String = "") -> Array:
	return Vfx.effects_for(skill, ref, color, str(player.get("gender")))

## Starts the effect pictures of `parts` toward `dir`, on the player's feet. Null without the art:
## the caller then draws the plain shapes. The node plays on by itself and frees itself.
func _play_fx(parts: Array, dir: Vector2, start_ms: float = 0.0, props: Dictionary = {}) -> Vfx:
	var parent := _vfx_parent()
	if parent == null or parts.is_empty() or not Vfx.is_available():
		return null
	var fx := Vfx.new()
	var d := _dir4(dir)
	fx.setup(parts, dir, d, start_ms)
	fx.body_scale = _body_scale()
	fx.show_body_sized = bool(player.call("has_skill_clip", "art_q1", d))
	fx.strength = float(art_config().get("reduced_strength", 0.6)) if _reduced_vfx() else 1.0
	fx.follow(player, _feet_offset())
	for key: String in props:
		fx.set(key, props[key])
	parent.add_child(fx)
	return fx

## A spark on an enemy that was just hit.
func _play_hit_fx(skill: String, enemy: Node2D, color: String = "") -> void:
	var fx := _play_fx(_effects(skill, "hit", color), Vector2.RIGHT, 0.0, {"spot": enemy.global_position})
	if fx != null:
		fx.pin()

## The cast is over: its pictures finish where they are. Before its blow landed they go at once.
func _leave_fx(fx: Variant, landed: bool) -> void:
	if not is_instance_valid(fx):
		return
	if landed:
		(fx as Vfx).pin()
	else:
		(fx as Node).queue_free()

func _dir4(dir: Vector2) -> String:
	return str(player.call("vec_to_dir4", dir, str(player.get("_facing"))))

## Shows the skill's own body clip `art_<clip>` toward `dir`, `from` seconds in, until `end_sec`.
## False when this body has no such pictures (the female warrior): the caller then borrows a slash.
func _begin_art_pose(clip: String, dir: Vector2, keys: Array, end_sec: float, hit_sec: float, from: float = 0.0) -> bool:
	_body_clock = null
	_body_tail = false
	if not is_instance_valid(player) or not player.has_method("play_skill_frames") or keys.is_empty():
		return false
	if not bool(player.call("has_skill_clip", "art_" + clip, _dir4(dir))):
		return false
	_body_clock = DelayedHit.start(hit_sec, Callable())
	_body_clock.t = from
	player.call("play_skill_frames", dir, end_sec, keys, _body_clock, "art_" + clip, keys, true)
	_body_swing = int(player.get("_swing_serial"))
	player.set("_swing_timer", end_sec + 1.0) # the clock ends the clip, not the player's own timer
	return true

func _tick_body_clock(delta: float, move_pressed: bool) -> void:
	if _body_clock == null:
		return
	if not is_instance_valid(player) or player.get("_swing_blow") != _body_clock:
		_body_clock = null # another motion took the body over
		_body_tail = false
		return
	_body_clock.t += delta
	if _body_tail and move_pressed:
		_end_body_pose()

## The skill is over, but its last pictures play on until the player does something else.
func _let_body_finish(at: float) -> void:
	if _body_clock == null:
		_end_body_pose()
		return
	_body_clock.t = at
	_body_tail = true

func _end_body_pose() -> void:
	_body_clock = null
	_body_tail = false
	if is_instance_valid(player) and int(player.get("_swing_serial")) == _body_swing:
		player.call("stop_skill_swing")
	_body_swing = -1

# ---------------------------------------------------------------------------------------------
# Dispatch
# ---------------------------------------------------------------------------------------------

func execute(skill: Dictionary, aim_world: Vector2, automatic: bool = false) -> Dictionary:
	var behaviour := SkillDataScript.get_behaviour(skill)
	match behaviour:
		"warrior_v2_flame_dragon":
			return _cast_q(skill, aim_world)
		"warrior_v2_dim_slash":
			return _cast_w(skill, aim_world)
		"warrior_v2_holy_array":
			return _cast_e(skill, aim_world)
		"warrior_v2_thunder_blade":
			return _cast_r(skill, aim_world, automatic)
	return {"ok": false, "reason": "unsupported", "message": ""}

# ---------------------------------------------------------------------------------------------
# Q: 炎龍斬 (Q1 270-deg flame sweep -> 2 s recast -> Q2 piercing flame dragon)
# ---------------------------------------------------------------------------------------------

func _cast_q(skill: Dictionary, aim_world: Vector2) -> Dictionary:
	var sid := str(skill.get("id", "SK-WAR-02"))
	var dir: Vector2 = _exec().aim_direction(aim_world)
	var col := Color("#f97316")
	if caster.call("has_recast", sid):
		return _cast_q2(skill, dir, col)
	_clear_active()
	var combo_w_q1 := _w_combo_window > 0.0
	if combo_w_q1:
		_w_combo_window = 0.0
		_record_combo("裂空炎斬！", Color("#fb7185"))
		_exec().flash_line(player.global_position + Vector2(0, -14), player.global_position + dir * 95.0 + Vector2(0, -14), Color("#f43f5e"), 14.0, 0.22)
	var hit_sec := SkillDataScript.get_mech_float(skill, "q1_hit_sec", 0.36)
	var unlock_sec := SkillDataScript.get_mech_float(skill, "q1_unlock_sec", 0.52)
	var dur_sec := SkillDataScript.get_mech_float(skill, "q1_dur_sec", 0.80)
	var recast_win := SkillDataScript.get_mech_float(skill, "recast_window_sec", 2.0)
	_active = {
		"kind": "q1",
		"skill": skill,
		"dir": dir,
		"t": 0.0,
		"hit_sec": hit_sec,
		"unlock_sec": unlock_sec,
		"dur_sec": dur_sec,
		"hit_done": false,
		"combo_w_q1": combo_w_q1,
		"attack": _snap_attack(),
		"col": col,
	}
	caster.call("open_recast", sid, recast_win, "炎龍追擊", "SK-WAR-02-Q2")
	if not _begin_art_pose("q1", dir, _picture_keys("q1"), dur_sec, hit_sec):
		_begin_body_pose(dir, "combo3", dur_sec, hit_sec, 2, true)
	_active["fx"] = _play_fx(_effects("q1", "press"), dir)
	_emit_sfx("war_v2_q1_windup", player.global_position)
	return {"ok": true, "is_recast": false, "message": _exec()._announce(skill, col, "火焰橫掃！")}

func _cast_q2(skill: Dictionary, dir: Vector2, col: Color) -> Dictionary:
	_clear_active()
	var hit_sec := SkillDataScript.get_mech_float(skill, "q2_hit_sec", 0.14)
	var unlock_sec := SkillDataScript.get_mech_float(skill, "q2_unlock_sec", 0.24)
	var dur_sec := SkillDataScript.get_mech_float(skill, "q2_dur_sec", 0.44)
	_active = {
		"kind": "q2",
		"skill": skill,
		"dir": dir,
		"t": 0.0,
		"hit_sec": hit_sec,
		"unlock_sec": unlock_sec,
		"dur_sec": dur_sec,
		"hit_done": false,
		"attack": _snap_attack(),
		"col": Color("#fb923c"),
	}
	if not _begin_art_pose("q2", dir, _picture_keys("q2"), dur_sec, hit_sec):
		_begin_body_pose(dir, "combo1", dur_sec, hit_sec, 5, true)
	_active["fx"] = _play_fx(_effects("q2", "press"), dir, 0.0, {"flight_ms": _q2_flight_px(skill) / maxf(1.0, SkillDataScript.get_mech_float(skill, "q2_speed_px_s", 800.0)) * 1000.0})
	_emit_sfx("war_v2_q2_windup", player.global_position)
	return {"ok": true, "is_recast": true, "message": _exec()._announce(skill, col, "炎龍竄出！")}

func _fire_q1_hit(st: Dictionary) -> void:
	var skill: Dictionary = st["skill"]
	var dir: Vector2 = st["dir"]
	var origin: Vector2 = player.global_position
	var radius := float(skill.get("radius_px", 145.0))
	var arc_deg := SkillDataScript.get_mech_float(skill, "arc_degrees", 270.0)
	var mult := SkillDataScript.get_mech_float(skill, "q1_damage_mult", 1.8)
	var extra: Dictionary = st["attack"]
	var victims: Array[Node2D] = _exec().enemies_in_arc(origin, dir, radius, arc_deg, 12.0)
	for e: Node2D in victims:
		var away := e.global_position - origin
		_exec().hit(e, mult, extra, away.normalized() if away.length() > 1.0 else dir, 220.0)
	_emit_sfx("war_v2_q1_slash", origin)
	if st["fx"] == null:
		_spawn_v2_arc_vfx(origin, dir, radius, arc_deg, Color("#f97316"), Color("#fef08a"), 0.28)
	# Combo E -> Q1: 聖炎裁決 (ignite any own active sword array overlapping Q1 sweep)
	var cos_half := cos(deg_to_rad(arc_deg * 0.5))
	for arr: Dictionary in _arrays:
		if bool(arr.get("ignited", false)):
			continue
		var to_arr: Vector2 = (arr["center"] as Vector2) - origin
		var dist := to_arr.length()
		var max_touch := radius + float(arr["radius"])
		var angle_ok := dist <= float(arr["radius"]) + 12.0 or to_arr.normalized().dot(dir) >= cos_half - 0.15
		if dist <= max_touch and angle_ok:
			arr["ignited"] = true
			arr["fire_burst_pending"] = true
			_record_combo("聖炎裁決！", Color("#fb923c"))
			_emit_sfx("war_v2_combo_e_q1", arr["center"] as Vector2)
			if bool(arr.get("giant_landed", false)):
				_detonate_array_fire_burst(arr)

## The blow runs ahead of the dragon's middle and ends where the drawn nose ends, at the same full
## range as `q2_range_px` from the sword.
static func _q2_flight_px(skill: Dictionary) -> float:
	return maxf(1.0, SkillDataScript.get_mech_float(skill, "q2_range_px", 320.0) - SkillDataScript.get_mech_float(skill, "q2_lead_px", 47.0))

func _spawn_q2_dragon(st: Dictionary) -> void:
	var skill: Dictionary = st["skill"]
	var dir: Vector2 = st["dir"]
	var origin: Vector2 = player.global_position + dir * 18.0
	var ahead := origin + dir * SkillDataScript.get_mech_float(skill, "q2_lead_px", 47.0)
	var speed := SkillDataScript.get_mech_float(skill, "q2_speed_px_s", 800.0)
	var max_dist := _q2_flight_px(skill)
	var width := SkillDataScript.get_mech_float(skill, "q2_width_px", 76.0)
	var emp_width := SkillDataScript.get_mech_float(skill, "q2_empowered_width_px", 100.0)
	var mult := SkillDataScript.get_mech_float(skill, "q2_damage_mult", 2.8)
	var dragon := {
		"pos": ahead,
		"swept_to": origin, # the blow has passed everything up to here
		"dir": dir,
		"speed": speed,
		"traveled": 0.0,
		"max_dist": max_dist,
		"width": width,
		"empowered_width": emp_width,
		"empowered": false,
		"mult": mult,
		"attack": st["attack"],
		"hit_ids": {},
		"fx": st["fx"],
		"visual": _make_dragon_visual(ahead, dir, width) if st["fx"] == null else null,
	}
	if st["fx"] != null:
		(st["fx"] as Vfx).pin() # the dragon left the sword
	st["fx"] = null
	_dragons.append(dragon)
	_emit_sfx("war_v2_q2_roar", origin)

# ---------------------------------------------------------------------------------------------
# W: 次元裂斬 (210 px wall-safe dash + 3 delayed world-space slashes)
# ---------------------------------------------------------------------------------------------

func _cast_w(skill: Dictionary, aim_world: Vector2) -> Dictionary:
	var dir: Vector2 = _exec().aim_direction(aim_world)
	var max_dist := SkillDataScript.get_mech_float(skill, "dash_dist_px", 210.0)
	var min_dist := SkillDataScript.get_mech_float(skill, "min_dash_px", 16.0)
	var plan: Dictionary = _exec().plan_dash(dir, max_dist, false, min_dist)
	var dist := float(plan.get("dist", 0.0))
	if dist < min_dist:
		return {"ok": false, "reason": "blocked", "message": "【次元裂斬】前方沒有足夠的突進空間"}
	_clear_active()
	var origin := player.global_position
	var dest := origin + dir * dist
	var windup := SkillDataScript.get_mech_float(skill, "windup_sec", 0.06)
	var full_dash_dur := SkillDataScript.get_mech_float(skill, "dash_dur_sec", 0.14)
	var dash_dur := clampf(full_dash_dur * (dist / maxf(1.0, max_dist)), 0.04, full_dash_dur)
	var col := Color("#a855f7")
	_active = {
		"kind": "w",
		"skill": skill,
		"dir": dir,
		"from": origin,
		"to": dest,
		"actual_to": origin,
		"t": 0.0,
		"windup_sec": windup,
		"dash_end_sec": windup + dash_dur,
		"unlock_sec": windup + dash_dur,
		"dur_sec": windup + dash_dur,
		"dash_started": false,
		"mid_ghost": false,
		"width": SkillDataScript.get_mech_float(skill, "path_width_px", 54.0),
		"dash_mult": SkillDataScript.get_mech_float(skill, "dash_damage_mult", 1.5),
		"slash_mult": SkillDataScript.get_mech_float(skill, "slash_damage_mult", 0.8),
		"hit_ids": {},
		"attack": _snap_attack(),
		"col": col,
	}
	if player.has_method("clear_mouse_move_target"):
		player.call("clear_mouse_move_target")
	if not _begin_art_pose("w", dir, _picture_keys("w"), float(art_config().get("w_end_sec", 0.38)), windup):
		_begin_body_pose(dir, "combo2", windup + dash_dur, windup, 2, true)
	_active["fx"] = _play_fx(_effects("w", "press").filter(func(e: Dictionary) -> bool: return not _is_after_stop(e)), dir, 0.0, {"path_px": dist})
	if _active["fx"] != null:
		(_active["fx"] as Vfx).pin()
	_emit_sfx("war_v2_w_windup", origin)
	return {"ok": true, "is_recast": false, "message": _exec()._announce(skill, col, "次元裂斬！")}

## W pictures that belong to the place where the dash ended.
static func _is_after_stop(e: Dictionary) -> bool:
	return str(e["id"]).begins_with("w_rift") or str(e["id"]).begins_with("w_stop")

func _finish_w_dash(st: Dictionary) -> void:
	var from: Vector2 = st["from"]
	var actual_to: Vector2 = player.global_position
	var skill: Dictionary = st["skill"]
	var delays: Array = SkillDataScript.get_mech(skill, "slash_delays_sec", [0.06, 0.14, 0.22]) as Array
	var clean_delays: Array[float] = []
	for d: Variant in delays:
		clean_delays.append(maxf(0.01, float(d)))
	var glow_sec := SkillDataScript.get_mech_float(skill, "glow_clear_after_stop_sec", 0.38)
	var fx: Vfx = null
	if from.distance_to(actual_to) > 0.1:
		fx = _play_fx(_effects("w", "press").filter(_is_after_stop), st["dir"], float(art_config().get("w_stop_sec", 0.2)) * 1000.0, {"path_px": from.distance_to(actual_to)})
	if fx != null:
		fx.pin()
		fx.feet = from + _feet_offset()
	var rift := {
		"from": from,
		"to": actual_to,
		"width": float(st["width"]),
		"mult": float(st["slash_mult"]),
		"attack": st["attack"],
		"t": 0.0,
		"delays": clean_delays,
		"next_idx": 0,
		"dur_sec": maxf(glow_sec, clean_delays.back() + 0.14 if not clean_delays.is_empty() else 0.38),
		"fx": fx,
		"visual": _make_rift_visual(from, actual_to, float(st["width"])) if fx == null else null,
	}
	_rifts.append(rift)
	_w_combo_window = SkillDataScript.get_mech_float(skill, "combo_window_sec", 0.30)
	_emit_sfx("war_v2_w_stop", actual_to)

# ---------------------------------------------------------------------------------------------
# E: 聖劍裁決 (ground 112 px sword array, 6 waves + giant sword + 40% slow + combos)
# ---------------------------------------------------------------------------------------------

func _cast_e(skill: Dictionary, aim_world: Vector2) -> Dictionary:
	var max_range := float(skill.get("range_px", 280.0))
	var point: Vector2 = _exec().clamp_point(aim_world, max_range)
	if not _exec().is_walkable_point(point):
		return {"ok": false, "reason": "invalid_point", "message": "【聖劍裁決】選定位置無法建立劍陣"}
	_clear_active()
	var dir: Vector2 = _exec().aim_direction(point)
	var establish_sec := SkillDataScript.get_mech_float(skill, "establish_sec", 0.18)
	var unlock_sec := SkillDataScript.get_mech_float(skill, "unlock_sec", 0.26)
	var col := Color("#facc15")
	_active = {
		"kind": "e",
		"skill": skill,
		"dir": dir,
		"point": point,
		"t": 0.0,
		"establish_sec": establish_sec,
		"unlock_sec": unlock_sec,
		"dur_sec": unlock_sec,
		"established": false,
		"attack": _snap_attack(),
		"col": col,
		"line_done": false,
		"fx": _play_fx(_effects("e", "press"), dir, 0.0, {"spot": point}),
	}
	_active["preview"] = _make_e_preview(point, float(skill.get("radius_px", 112.0))) if _active["fx"] == null else null
	if not _begin_art_pose("e", dir, _picture_keys("e"), float(art_config().get("e_end_sec", 0.32)), establish_sec):
		_begin_body_pose(dir, "combo1", unlock_sec, establish_sec, 5, true)
	_emit_sfx("war_v2_e_cast", player.global_position)
	return {"ok": true, "is_recast": false, "point": point, "message": _exec()._announce(skill, col, "聖劍裁決！")}

func _establish_e_array(st: Dictionary) -> void:
	var skill: Dictionary = st["skill"]
	var point: Vector2 = st["point"]
	var radius := float(skill.get("radius_px", 112.0))
	var active_dur := float(skill.get("duration_sec", 3.0))
	var wave_count := maxi(1, int(SkillDataScript.get_mech_float(skill, "wave_count", 6.0)))
	var first_wave := SkillDataScript.get_mech_float(skill, "first_wave_after_establish_sec", 0.30)
	var wave_interval := SkillDataScript.get_mech_float(skill, "wave_interval_sec", 0.30)
	var giant_at := SkillDataScript.get_mech_float(skill, "giant_sword_after_establish_sec", 2.22)
	var wave_times: Array[float] = []
	for i in range(wave_count):
		wave_times.append(first_wave + wave_interval * float(i))
	var arr := {
		"center": point,
		"radius": radius,
		"t": 0.0,
		"dur_sec": active_dur,
		"wave_times": wave_times,
		"next_wave": 0,
		"wave_mult": SkillDataScript.get_mech_float(skill, "wave_damage_mult", 0.7),
		"giant_at": giant_at,
		"giant_mult": SkillDataScript.get_mech_float(skill, "giant_damage_mult", 3.0),
		"giant_landed": false,
		"slow_ratio": SkillDataScript.get_mech_float(skill, "slow_ratio", 0.40),
		"fire_burst_mult": SkillDataScript.get_mech_float(skill, "fire_burst_mult", 0.60),
		"ignited": false,
		"fire_burst_pending": false,
		"slowed_enemies": {},
		"attack": st["attack"],
		"visual": st["fx"] if st["fx"] != null else _make_array_visual(point, radius),
	}
	st["fx"] = null # the array owns the pictures now
	_arrays.append(arr)
	_emit_sfx("war_v2_e_establish", point)

func _detonate_array_fire_burst(arr: Dictionary) -> void:
	arr["fire_burst_pending"] = false
	var center: Vector2 = arr["center"]
	var radius := float(arr["radius"])
	var mult := float(arr["fire_burst_mult"])
	var extra: Dictionary = arr["attack"]
	for e: Node2D in _exec().enemies_in_circle(center, radius):
		_exec().hit(e, mult, extra, (e.global_position - center).normalized(), 120.0)
	_exec().flash_ring(center, radius, Color("#f97316"), 0.30)
	_emit_sfx("war_v2_e_fire_burst", center)

# ---------------------------------------------------------------------------------------------
# R: 雷神劍 (draw, hold to charge three colours, upward slash, giant thunderbolt)
# ---------------------------------------------------------------------------------------------

func _cast_r(skill: Dictionary, aim_world: Vector2, automatic: bool) -> Dictionary:
	_clear_active()
	caster.call("close_recast", "SK-WAR-02")
	var levels: Array = SkillDataScript.get_mech(skill, "charge_levels", []) as Array
	var top := float((levels.back() as Dictionary)["at_sec"]) if not levels.is_empty() else 0.0
	_active = {
		"kind": "r",
		"skill": skill,
		"dir": _exec().aim_direction(aim_world),
		"t": 0.0,
		"levels": levels,
		"level": 0, # 0 = not charged, 1..n = charge_levels
		"auto_release": top + SkillDataScript.get_mech_float(skill, "auto_release_after_max_sec", 2.0),
		"release_at": -1.0, # when the slash starts
		"slash_done": false,
		"thunder_done": false,
		"auto_target": null,
		"auto_hold": 0.0,
		"unlock_sec": INF, # set by the release
		"dur_sec": INF,
		"attack": _snap_attack(),
		"col": Color("#e0f2fe"),
		"preview": null,
	}
	if automatic: # auto-battle taps on normal monsters and charges to the top on a boss
		var target: Node2D = _exec().pick_target(aim_world, float(skill.get("range_px", 175.0)) + 60.0)
		if target != null:
			_active["auto_target"] = weakref(target)
			_active["auto_hold"] = top if target.is_in_group("bosses") else 0.0
	_active["automatic"] = automatic
	if player.has_method("clear_mouse_move_target"):
		player.call("clear_mouse_move_target")
	caster.call("begin_busy", str(skill.get("id", "")), "charging")
	_show_r_charge_pose()
	var charge_parts: Array = []
	for info: Dictionary in levels:
		charge_parts.append_array(_effects("r", "press", str(info["art"])))
	_active["fx"] = _play_fx(charge_parts, _active["dir"])
	_emit_sfx("war_v2_r_draw", player.global_position)
	return {"ok": true, "is_recast": false, "message": _exec()._announce(skill, _active["col"], "蓄力！")}

func _r_mech(key: String, fallback: float) -> float:
	return SkillDataScript.get_mech_float(_active["skill"], key, fallback)

func _r_color() -> String:
	var level := int(_active["level"])
	return "none" if level == 0 else str((_active["levels"][level - 1] as Dictionary)["art"])

func _r_mult() -> float:
	var level := int(_active["level"])
	return 1.0 if level == 0 else float((_active["levels"][level - 1] as Dictionary)["mult"])

func _show_r_charge_pose() -> void:
	var art := art_config()
	var keys := _picture_keys("r_draw")
	var hold_from := float(art.get("r_hold_from_sec", 0.16))
	var step := maxf(0.02, float(art.get("r_hold_step_sec", 0.12)))
	var first := keys.size()
	var hold_frames := maxi(1, int(art.get("r_hold_frames", 4)))
	for i in range(int(ceilf((float(_active["auto_release"]) - hold_from) / step)) + 1):
		keys.append([hold_from + step * i, first + i % hold_frames])
	if first > 0 and _begin_art_pose("r", _active["dir"], keys, 60.0, 59.0, float(_active["t"])):
		return
	_begin_body_pose(_active["dir"], "combo2", 60.0, 59.0, 5, true)

func _r_held(t: float) -> bool:
	if bool(_active["automatic"]):
		return t < float(_active["auto_hold"]) - TIME_EPS and _r_auto_target() != null
	return bool(player.call("is_skill_slot_held", "r"))

func _r_auto_target() -> Node2D:
	var ref: Variant = _active["auto_target"]
	var target: Variant = (ref as WeakRef).get_ref() if ref is WeakRef else null
	return target as Node2D if _exec().is_valid_enemy(target) else null

func _tick_r(t: float) -> void:
	if float(_active["release_at"]) < 0.0:
		_tick_r_charge(t)
	var at := float(_active["release_at"])
	if at < 0.0:
		return
	if not bool(_active["slash_done"]) and t >= at + _r_mech("slash_hit_sec", 0.14) - TIME_EPS:
		_active["slash_done"] = true
		_fire_r_slash()
	if not bool(_active["thunder_done"]) and t >= at + _r_mech("thunder_hit_sec", 0.26) - TIME_EPS:
		_active["thunder_done"] = true
		_fire_r_thunder()
	if t >= float(_active["dur_sec"]) - TIME_EPS:
		_clear_active()

## The body stays where it is but keeps turning to the cursor until the release.
func _tick_r_charge(t: float) -> void:
	var auto_release := float(_active["auto_release"])
	var charged := minf(t, auto_release)
	var levels: Array = _active["levels"]
	while int(_active["level"]) < levels.size() and charged >= float((levels[int(_active["level"])] as Dictionary)["at_sec"]) - TIME_EPS:
		var info: Dictionary = levels[int(_active["level"])]
		_active["level"] = int(_active["level"]) + 1
		_active["col"] = Color(str(info["color"]))
		var drawn: bool = _active["fx"] != null and (_active["fx"] as Vfx).show_body_sized
		if drawn:
			(_active["fx"] as Vfx).charge_color = str(info["art"])
		else:
			_exec().flash_ring(player.global_position + Vector2(0, -20), 26.0 + 10.0 * int(_active["level"]), _active["col"], 0.22)
		_record_combo("雷神劍・%s" % info["name"], _active["col"])
		_emit_sfx("war_v2_r_charge_%d" % int(_active["level"]), player.global_position)
		_free_node(_active["preview"])
		_active["preview"] = null if drawn else _make_charge_visual(int(_active["level"]), _active["col"])
	var target := _r_auto_target()
	var aim: Vector2 = target.global_position if target != null else player.call("get_skill_aim_point")
	if aim != Vector2.INF and aim.distance_to(player.global_position) >= 1.0:
		var before := str(player.call("vec_to_dir4", _active["dir"]))
		_active["dir"] = _exec().aim_direction(aim)
		if str(player.call("vec_to_dir4", _active["dir"])) != before:
			_show_r_charge_pose()
			if _active["fx"] != null:
				(_active["fx"] as Vfx).dir4 = _dir4(_active["dir"])
	var release := -1.0
	if t >= auto_release - TIME_EPS:
		release = auto_release
	elif not _r_held(t):
		release = t
	# A tap still finishes drawing the sword first.
	if release < 0.0 or t < _r_mech("draw_sec", 0.16) - TIME_EPS:
		return
	_active["release_at"] = release
	_active["unlock_sec"] = release + _r_mech("unlock_sec", 0.48)
	_active["dur_sec"] = release + _r_mech("end_sec", 0.64)
	caster.call("end_busy")
	caster.call("resolve_pending", _active["skill"], "release")
	_free_node(_active["preview"])
	_active["preview"] = null
	_leave_fx(_active["fx"], false)
	_active["bolt_at"] = _r_bolt_centre()
	var to_bolt: Vector2 = (_active["bolt_at"] as Vector2) - player.global_position
	_active["fx"] = _play_fx(_effects("r", "release", _r_color()), _active["dir"], (t - release) * 1000.0, {
		"spot": _active["bolt_at"],
		"bolt_dir4": _bolt_dir4(to_bolt),
		"screen_flash": flash_enabled and not _reduced_vfx(),
	})
	var art := art_config()
	var first := _picture_keys("r_draw").size() + int(art.get("r_hold_frames", 4))
	if not _begin_art_pose("r", _active["dir"], _picture_keys("r_release", first), _r_mech("end_sec", 0.64), _r_mech("slash_hit_sec", 0.14), t - release):
		_begin_body_pose(_active["dir"], "combo1", _r_mech("end_sec", 0.64), _r_mech("slash_hit_sec", 0.14), 5, true)
	_emit_sfx("war_v2_r_slash", player.global_position)

func _fire_r_slash() -> void:
	var dir: Vector2 = _active["dir"]
	var origin: Vector2 = player.global_position
	var radius := _r_mech("slash_range_px", 100.0) # matches the arc drawn on the sword tip
	var arc := _r_mech("slash_arc_degrees", 120.0)
	for e: Node2D in _exec().enemies_in_arc(origin, dir, radius, arc, 12.0):
		if _line_clear_of_walls(origin, e.global_position):
			var away := e.global_position - origin
			var res: Dictionary = _exec().hit(e, _r_mech("slash_damage_mult", 2.0) * _r_mult(), _active["attack"], away.normalized() if away.length() > 1.0 else dir, _r_mech("slash_knockback_px", 160.0))
			if bool(res.get("hit", false)):
				_play_hit_fx("r", e, _r_color())
	if _active["fx"] == null or not (_active["fx"] as Vfx).show_body_sized:
		_spawn_v2_arc_vfx(origin, dir, radius, arc, _active["col"], Color("#ffffff"), 0.24)

## The south pictures thin out where the character stands; a bolt well to the side needs no such gap.
func _bolt_dir4(to_bolt: Vector2) -> String:
	var d := _dir4(to_bolt if to_bolt.length() > 1.0 else _active["dir"])
	return "e" if d == "s" and absf(to_bolt.x) > float(art_config().get("r_south_bolt_side_px", 40.0)) else d

func _r_bolt_centre() -> Vector2:
	var origin: Vector2 = player.global_position
	var center := origin + (_active["dir"] as Vector2) * _r_mech("thunder_offset_px", 150.0)
	while center.distance_to(origin) > 8.0 and not (_exec().is_walkable_point(center) and _line_clear_of_walls(origin, center)):
		center = center.move_toward(origin, 8.0) # never strikes behind a wall
	return center

func _fire_r_thunder() -> void:
	var center: Vector2 = _active["bolt_at"] # fixed at the release, where its first sparks already show
	var radius := float((_active["skill"] as Dictionary).get("radius_px", 120.0))
	var landed := false
	for e: Node2D in _exec().enemies_in_circle(center, radius):
		if _line_clear_of_walls(center, e.global_position):
			var res: Dictionary = _exec().hit(e, _r_mech("thunder_damage_mult", 4.0) * _r_mult(), _active["attack"], (e.global_position - center).normalized(), _r_mech("thunder_knockback_px", 260.0))
			landed = bool(res.get("hit", false)) or landed
	if _active["fx"] == null:
		_spawn_thunder_vfx(center, radius, _active["col"], int(_active["level"]))
	_emit_sfx("war_v2_r_thunder", center)
	if landed:
		_trigger_shake(1.5 + 0.5 * int(_active["level"]), 0.12, 30.0)

# ---------------------------------------------------------------------------------------------
# Physics tick (deterministic across 30 / 60 / 120 FPS via while loops)
# ---------------------------------------------------------------------------------------------

func physics_tick(delta: float, move_pressed: bool = false) -> void:
	if delta <= 0.0 or not is_finite(delta):
		return
	if _w_combo_window > 0.0:
		_w_combo_window = maxf(0.0, _w_combo_window - delta)
	_tick_body_clock(delta, move_pressed)
	_tick_active(delta, move_pressed)
	_tick_dragons(delta)
	_tick_rifts(delta)
	_tick_arrays(delta)

func _tick_active(delta: float, move_pressed: bool) -> void:
	if _active.is_empty():
		return
	var kind := str(_active["kind"])
	var prev_t := float(_active["t"])
	var t := prev_t + delta
	_active["t"] = t
	match kind:
		"q1":
			if not bool(_active["hit_done"]) and t >= float(_active["hit_sec"]) - TIME_EPS:
				_active["hit_done"] = true
				_fire_q1_hit(_active)
			if t >= float(_active["unlock_sec"]) - TIME_EPS and move_pressed:
				_clear_active()
				return
			if t >= float(_active["dur_sec"]) - TIME_EPS:
				_clear_active()
		"q2":
			if not bool(_active["hit_done"]) and t >= float(_active["hit_sec"]) - TIME_EPS:
				_active["hit_done"] = true
				_spawn_q2_dragon(_active)
			if t >= float(_active["unlock_sec"]) - TIME_EPS and move_pressed:
				_clear_active()
				return
			if t >= float(_active["dur_sec"]) - TIME_EPS:
				_clear_active()
		"w":
			var windup := float(_active["windup_sec"])
			var end_t := float(_active["dash_end_sec"])
			if t >= windup - TIME_EPS:
				if not bool(_active["dash_started"]):
					_active["dash_started"] = true
					if not _has_ghost_art():
						_spawn_afterimage(player.global_position, Color("#c084fc", 0.55))
					_emit_sfx("war_v2_w_dash", player.global_position)
				var span := maxf(0.001, end_t - windup)
				var frac := clampf((t - windup) / span, 0.0, 1.0)
				if frac >= 0.5 and not bool(_active["mid_ghost"]):
					_active["mid_ghost"] = true
					if not _has_ghost_art():
						_spawn_afterimage(player.global_position, Color("#a855f7", 0.45))
				var prev_pos := player.global_position
				var target_pos := (_active["from"] as Vector2).lerp(_active["to"] as Vector2, frac)
				var safe_pos := _step_walkable_along(prev_pos, target_pos)
				player.global_position = safe_pos
				_active["actual_to"] = safe_pos
				_sweep_segment_damage(prev_pos, safe_pos, float(_active["width"]), float(_active["dash_mult"]), _active["attack"], _active["hit_ids"], _active["dir"], 110.0, true)
				var blocked_early := safe_pos.distance_to(target_pos) > 3.0
				if frac >= 1.0 - TIME_EPS or blocked_early:
					var finished := _active
					_active = {}
					_let_body_finish(float(art_config().get("w_stop_sec", 0.2)))
					_finish_w_dash(finished)
		"e":
			var line: Dictionary = art_config().get("e_aim_line", {})
			if not bool(_active["line_done"]) and _active["fx"] != null and t >= float(line.get("at_sec", 0.12)) - TIME_EPS:
				_active["line_done"] = true
				_exec().flash_line(player.global_position + Vector2(0, -24), _active["point"], Color(str(line.get("color", "#ffe58a"))), float(line.get("width_px", 4.0)), float(line.get("sec", 0.1)))
			if not bool(_active["established"]) and t >= float(_active["establish_sec"]) - TIME_EPS:
				_active["established"] = true
				_free_node(_active.get("preview"))
				_active["preview"] = null
				_establish_e_array(_active)
			if t >= float(_active["unlock_sec"]) - TIME_EPS:
				_free_node(_active.get("preview"))
				_leave_fx(_active.get("fx"), false)
				_active = {}
				_let_body_finish(t)
		"r":
			_tick_r(t)

func _tick_dragons(delta: float) -> void:
	var i := 0
	while i < _dragons.size():
		var d: Dictionary = _dragons[i]
		var step := float(d["speed"]) * delta
		var remain := float(d["max_dist"]) - float(d["traveled"])
		var move_dist := minf(step, maxf(0.0, remain))
		var prev_pos: Vector2 = d["swept_to"]
		var next_pos := (d["pos"] as Vector2) + (d["dir"] as Vector2) * move_dist
		d["swept_to"] = next_pos
		d["pos"] = next_pos
		d["traveled"] = float(d["traveled"]) + move_dist
		# Combo E -> Q1 -> Q2: 聖焰炎龍 (enters an ignited sword array -> width 76 -> 100 px & golden)
		if not bool(d["empowered"]):
			for arr: Dictionary in _arrays:
				if bool(arr.get("ignited", false)) and _segment_touches_circle(prev_pos, next_pos, arr["center"] as Vector2, float(arr["radius"])):
					d["empowered"] = true
					var before := float(d["width"])
					d["width"] = float(d["empowered_width"])
					if is_instance_valid(d["fx"]):
						(d["fx"] as Vfx).dragon_size = float(d["width"]) / maxf(1.0, before)
						(d["fx"] as Vfx).tint = Color(str(art_config().get("holy_dragon_tint", "#ffe89a")))
					_record_combo("聖焰炎龍！", Color("#fde047"))
					_emit_sfx("war_v2_combo_e_q1_q2", next_pos)
					break
		_sweep_segment_damage(prev_pos, next_pos, float(d["width"]), float(d["mult"]), d["attack"], d["hit_ids"], d["dir"], 180.0, false, "q2")
		_update_dragon_visual(d)
		if float(d["traveled"]) >= float(d["max_dist"]) - TIME_EPS:
			_free_node(d.get("visual"))
			_dragons.remove_at(i)
		else:
			i += 1

func _tick_rifts(delta: float) -> void:
	var i := 0
	while i < _rifts.size():
		var r: Dictionary = _rifts[i]
		var t := float(r["t"]) + delta
		r["t"] = t
		var delays: Array = r["delays"]
		var idx := int(r["next_idx"])
		while idx < delays.size() and t >= float(delays[idx]) - TIME_EPS:
			var from: Vector2 = r["from"]
			var to: Vector2 = r["to"]
			var dir := (to - from).normalized() if to.distance_to(from) > 0.1 else Vector2.RIGHT
			var hit_ids := {}
			_sweep_segment_damage(from, to, float(r["width"]), float(r["mult"]), r["attack"], hit_ids, dir, 60.0, true)
			if r["fx"] == null:
				_exec().flash_line(from + Vector2(0, -14 + float(idx - 1) * 7.0), to + Vector2(0, -14 + float(idx - 1) * 7.0), Color("#e879f9") if idx < 2 else Color("#f0abfc"), 9.0 if idx < 2 else 14.0, 0.16)
			_emit_sfx("war_v2_w_shatter" if idx == delays.size() - 1 else "war_v2_w_cut", from.lerp(to, 0.5))
			idx += 1
			r["next_idx"] = idx
		if t >= float(r["dur_sec"]) - TIME_EPS:
			_free_node(r.get("visual"))
			_rifts.remove_at(i)
		else:
			i += 1

func _tick_arrays(delta: float) -> void:
	var i := 0
	while i < _arrays.size():
		var arr: Dictionary = _arrays[i]
		var t := float(arr["t"]) + delta
		arr["t"] = t
		var center: Vector2 = arr["center"]
		var radius := float(arr["radius"])
		var extra: Dictionary = arr["attack"]
		# Refresh 40% slow on enemies inside; clear immediately for enemies that left
		var inside_now := {}
		for e: Node2D in _exec().enemies_in_circle(center, radius):
			var eid := e.get_instance_id()
			inside_now[eid] = e
			var st := EnemyStatusScript.get_or_create(e)
			if st != null:
				st.call("add_slow", float(arr["slow_ratio"]), maxf(0.08, delta * 2.0), true)
		var prev_slowed: Dictionary = arr["slowed_enemies"]
		for eid: Variant in prev_slowed.keys():
			if not inside_now.has(eid):
				var ref: Variant = prev_slowed[eid]
				if ref is WeakRef:
					var left_e: Variant = (ref as WeakRef).get_ref()
					var st2 := EnemyStatusScript.get_status(left_e)
					if st2 != null:
						st2.call("clear_slow")
		prev_slowed.clear()
		for eid: Variant in inside_now.keys():
			prev_slowed[eid] = weakref(inside_now[eid])

		var wave_times: Array = arr["wave_times"]
		var widx := int(arr["next_wave"])
		while widx < wave_times.size() and t >= float(wave_times[widx]) - TIME_EPS:
			var wmult := float(arr["wave_mult"])
			for e: Node2D in _exec().enemies_in_circle(center, radius):
				_exec().hit(e, wmult, extra, Vector2.ZERO, 0.0)
			if not arr["visual"] is Vfx:
				_exec().flash_ring(center, radius, Color("#fb923c") if bool(arr["ignited"]) else Color("#fde047"), 0.22)
			_emit_sfx("war_v2_e_sword_drop", center)
			if bool(arr["fire_burst_pending"]):
				_detonate_array_fire_burst(arr)
			widx += 1
			arr["next_wave"] = widx

		if not bool(arr["giant_landed"]) and t >= float(arr["giant_at"]) - TIME_EPS:
			arr["giant_landed"] = true
			var gmult := float(arr["giant_mult"])
			for e: Node2D in _exec().enemies_in_circle(center, radius):
				_exec().hit(e, gmult, extra, (e.global_position - center).normalized(), 180.0)
			if not arr["visual"] is Vfx:
				_exec().flash_ring(center, radius * 1.08, Color("#facc15"), 0.35)
			_emit_sfx("war_v2_e_giant_bell", center)
			if bool(arr["fire_burst_pending"]):
				_detonate_array_fire_burst(arr)

		_update_array_visual(arr)
		if t >= float(arr["dur_sec"]) - TIME_EPS:
			_clear_array_slows(arr)
			_free_node(arr.get("visual"))
			_arrays.remove_at(i)
		else:
			i += 1

func _clear_array_slows(arr: Dictionary) -> void:
	var slowed: Dictionary = arr.get("slowed_enemies", {})
	for ref: Variant in slowed.values():
		if ref is WeakRef:
			var e: Variant = (ref as WeakRef).get_ref()
			var st := EnemyStatusScript.get_status(e)
			if st != null:
				st.call("clear_slow")
	slowed.clear()

# ---------------------------------------------------------------------------------------------
# Geometry helpers
# ---------------------------------------------------------------------------------------------

func _step_walkable_along(from: Vector2, to: Vector2) -> Vector2:
	var delta := to - from
	var dist := delta.length()
	if dist <= 0.5:
		return to if _exec().body_fits(to) else from
	var steps := maxi(1, int(ceil(dist / 4.0)))
	var last_ok := from
	for s in range(1, steps + 1):
		var p := from.lerp(to, float(s) / float(steps))
		if _exec().body_fits(p):
			last_ok = p
		else:
			break
	return last_ok

func _sweep_segment_damage(a: Vector2, b: Vector2, width: float, mult: float, extra: Dictionary, hit_ids: Dictionary, kb_dir: Vector2, kb_force: float, check_wall: bool = false, spark: String = "") -> void:
	var half_w := width * 0.5 + 12.0
	for e: Node2D in _exec().get_enemies():
		var eid := e.get_instance_id()
		if hit_ids.has(eid):
			continue
		var closest := _closest_point_on_segment(e.global_position, a, b)
		if e.global_position.distance_to(closest) <= half_w:
			if check_wall and not _line_clear_of_walls(closest, e.global_position):
				continue
			hit_ids[eid] = true
			var res: Dictionary = _exec().hit(e, mult, extra, kb_dir, kb_force)
			if spark != "" and bool(res.get("hit", false)):
				_play_hit_fx(spark, e)

func _line_clear_of_walls(from: Vector2, to: Vector2) -> bool:
	var dist := from.distance_to(to)
	if dist <= 4.0:
		return true
	var steps := maxi(2, int(ceil(dist / 8.0)))
	for s in range(1, steps):
		var p := from.lerp(to, float(s) / float(steps))
		if not _exec().is_walkable_point(p):
			return false
	return true

static func _closest_point_on_segment(p: Vector2, a: Vector2, b: Vector2) -> Vector2:
	var ab := b - a
	var len_sq := ab.length_squared()
	if len_sq < 0.0001:
		return a
	var t := clampf((p - a).dot(ab) / len_sq, 0.0, 1.0)
	return a + ab * t

static func _point_to_segment_dist(p: Vector2, a: Vector2, b: Vector2) -> float:
	return p.distance_to(_closest_point_on_segment(p, a, b))

static func _segment_touches_circle(a: Vector2, b: Vector2, center: Vector2, radius: float) -> bool:
	return _point_to_segment_dist(center, a, b) <= radius

# ---------------------------------------------------------------------------------------------
# Interruption & cleanup
# ---------------------------------------------------------------------------------------------

func _blow_landed() -> bool:
	return bool(_active.get("hit_done", _active.get("thunder_done", _active.get("dash_started", false))))

func _clear_active() -> void:
	if not _active.is_empty():
		_free_node(_active.get("preview"))
		_leave_fx(_active.get("fx"), _blow_landed())
	_active = {}
	_end_body_pose()

## Chaining into a new skill keeps independent dragons, rifts, and sword arrays alive;
## death / scene_change / reset wipes everything including pending waves and recast windows.
func interrupt(reason: String) -> void:
	if not _active.is_empty():
		if is_thunder_blade() and float(_active["release_at"]) < 0.0:
			caster.call("cancel_charge", _active["skill"]) # like every charge: not fired, not spent
		if str(_active["kind"]) == "q1" and not bool(_active["hit_done"]):
			caster.call("close_recast", str((_active["skill"] as Dictionary)["id"])) # no first blow, no second
		_free_node(_active.get("preview"))
		_leave_fx(_active.get("fx"), _blow_landed() and not reason in ["death", "scene_change", "reset"])
		_active = {}
		_end_body_pose()
	if reason in ["death", "scene_change", "reset"]:
		_w_combo_window = 0.0
		if caster != null:
			caster.call("clear_all_recasts")
		for d: Dictionary in _dragons:
			_free_node(d.get("visual"))
			_free_node(d.get("fx"))
		_dragons.clear()
		for r: Dictionary in _rifts:
			_free_node(r.get("visual"))
			_free_node(r.get("fx"))
		_rifts.clear()
		for arr: Dictionary in _arrays:
			_clear_array_slows(arr)
			_free_node(arr.get("visual"))
		_arrays.clear()

func reset() -> void:
	interrupt("reset")
	sfx_log.clear()
	combo_log.clear()

# ---------------------------------------------------------------------------------------------
# Plain shapes, drawn only where the effect pictures (WarriorV2Vfx) are missing
# ---------------------------------------------------------------------------------------------

func _vfx_parent() -> Node:
	var w: Variant = player.get("world_ref") if is_instance_valid(player) else null
	if w is Node and is_instance_valid(w):
		var c: Variant = (w as Node).get("projectile_container")
		if c is Node and is_instance_valid(c):
			return c as Node
	return player.get_parent() if is_instance_valid(player) else null

func _free_node(n: Variant) -> void:
	if n is Node and is_instance_valid(n):
		(n as Node).queue_free()

func _spawn_v2_arc_vfx(origin: Vector2, dir: Vector2, radius: float, arc_deg: float, outer_col: Color, core_col: Color, dur: float) -> void:
	_exec().spawn_effect("flash", origin, {
		"radius": radius,
		"color": outer_col,
		"duration": dur,
		"flash_shape": "arc",
		"dir": dir,
		"arc_degrees": arc_deg,
		"strength": 0.9,
	})
	if flash_enabled:
		_exec().flash_line(origin + Vector2(0, -12), origin + dir * (radius * 0.85) + Vector2(0, -12), core_col, 4.0, 0.10)

func _has_ghost_art() -> bool:
	return is_instance_valid(_active.get("fx")) and (_active["fx"] as Vfx).show_body_sized

func _spawn_afterimage(pos: Vector2, tint: Color) -> void:
	if _reduced_vfx():
		return
	var parent := _vfx_parent()
	if parent == null or not is_instance_valid(player):
		return
	var spr: Variant = player.get("_sprite")
	if not (spr is AnimatedSprite2D):
		return
	var aspr := spr as AnimatedSprite2D
	if aspr.sprite_frames == null or not aspr.sprite_frames.has_animation(aspr.animation):
		return
	var tex := aspr.sprite_frames.get_frame_texture(aspr.animation, aspr.frame)
	if tex == null:
		return
	var g := Sprite2D.new()
	g.texture = tex
	g.global_position = pos + aspr.position
	g.scale = aspr.scale
	g.z_index = 3
	g.modulate = tint
	g.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	parent.add_child(g)
	var tw := g.create_tween()
	tw.tween_property(g, "modulate:a", 0.0, 0.22)
	tw.tween_callback(g.queue_free)

func _make_dragon_visual(pos: Vector2, dir: Vector2, width: float) -> Node2D:
	var parent := _vfx_parent()
	if parent == null:
		return null
	var n := Node2D.new()
	n.global_position = pos + Vector2(0, -14)
	n.rotation = dir.angle()
	n.z_index = 7
	n.set_meta("width", width)
	n.set_meta("empowered", false)
	var head := Polygon2D.new()
	head.name = "Head"
	var hw := width * 0.42
	head.polygon = PackedVector2Array([Vector2(28, 0), Vector2(-12, -hw), Vector2(-4, 0), Vector2(-12, hw)])
	head.color = Color("#fb923c", 0.88)
	n.add_child(head)
	var tail := Polygon2D.new()
	tail.name = "Tail"
	tail.polygon = PackedVector2Array([Vector2(-8, -hw * 0.55), Vector2(-62, 0), Vector2(-8, hw * 0.55)])
	tail.color = Color("#ef4444", 0.50)
	n.add_child(tail)
	parent.add_child(n)
	return n

func _update_dragon_visual(d: Dictionary) -> void:
	var n: Variant = d.get("visual")
	if not (n is Node2D) or not is_instance_valid(n):
		return
	var node := n as Node2D
	node.global_position = (d["pos"] as Vector2) + Vector2(0, -14)
	if bool(d["empowered"]) and not bool(node.get_meta("empowered", false)):
		node.set_meta("empowered", true)
		var head := node.get_node_or_null("Head") as Polygon2D
		var tail := node.get_node_or_null("Tail") as Polygon2D
		var hw := float(d["width"]) * 0.44
		if head != null:
			head.polygon = PackedVector2Array([Vector2(34, 0), Vector2(-14, -hw), Vector2(-4, 0), Vector2(-14, hw)])
			head.color = Color("#fde047", 0.94)
		if tail != null:
			tail.polygon = PackedVector2Array([Vector2(-8, -hw * 0.6), Vector2(-74, 0), Vector2(-8, hw * 0.6)])
			tail.color = Color("#f97316", 0.62)

func _make_rift_visual(from: Vector2, to: Vector2, width: float) -> Node2D:
	var parent := _vfx_parent()
	if parent == null:
		return null
	var line := Line2D.new()
	line.z_index = 2
	line.width = width * 0.28
	line.default_color = Color("#a855f7", 0.65)
	line.points = PackedVector2Array([from + Vector2(0, -8), to + Vector2(0, -8)])
	parent.add_child(line)
	return line

func _make_e_preview(center: Vector2, radius: float) -> Node2D:
	var parent := _vfx_parent()
	if parent == null:
		return null
	var ring := Line2D.new()
	ring.z_index = 1
	ring.width = 2.0
	ring.default_color = Color("#fde047", 0.55)
	ring.closed = true
	var pts := PackedVector2Array()
	for k in range(28):
		var a := TAU * float(k) / 28.0
		pts.append(center + Vector2(cos(a) * radius, sin(a) * radius * 0.72))
	ring.points = pts
	parent.add_child(ring)
	return ring

func _make_array_visual(center: Vector2, radius: float) -> Node2D:
	var parent := _vfx_parent()
	if parent == null:
		return null
	var root := Node2D.new()
	root.global_position = center
	root.z_index = 1
	var fill := Polygon2D.new()
	fill.name = "Fill"
	fill.color = Color("#facc15", 0.14)
	var ring := Line2D.new()
	ring.name = "Ring"
	ring.width = 3.0
	ring.default_color = Color("#facc15", 0.88)
	ring.closed = true
	var pts := PackedVector2Array()
	for k in range(36):
		var a := TAU * float(k) / 36.0
		pts.append(Vector2(cos(a) * radius, sin(a) * radius * 0.72))
	ring.points = pts
	fill.polygon = pts
	root.add_child(fill)
	root.add_child(ring)
	# 6 perimeter floating sword silhouettes for immediate readability
	for k in range(6):
		var ang := TAU * float(k) / 6.0
		var sp := Vector2(cos(ang) * radius * 0.72, sin(ang) * radius * 0.52)
		var sword := Polygon2D.new()
		sword.name = "Sword_%d" % k
		sword.position = sp
		sword.z_index = 4
		sword.polygon = PackedVector2Array([Vector2(0, 6), Vector2(-4, -22), Vector2(0, -30), Vector2(4, -22)])
		sword.color = Color("#fef08a", 0.90)
		root.add_child(sword)
	parent.add_child(root)
	return root

func _update_array_visual(arr: Dictionary) -> void:
	var n: Variant = arr.get("visual")
	if not is_instance_valid(n) or not (n is Node2D):
		return
	var ignited := bool(arr["ignited"])
	if n is Vfx:
		(n as Vfx).tint = Color(str(art_config().get("ignited_tint", "#ff9a5c"))) if ignited else Color.WHITE
		return
	var ring := (n as Node2D).get_node_or_null("Ring") as Line2D
	if ring != null:
		ring.default_color = Color("#f97316", 0.95) if ignited else Color("#facc15", 0.88)
	var fill := (n as Node2D).get_node_or_null("Fill") as Polygon2D
	if fill != null:
		fill.color = Color("#f97316", 0.22) if ignited else Color("#facc15", 0.14)

## Placeholder for the sword aura: grows and changes colour with each charge level.
func _make_charge_visual(level: int, col: Color) -> Node2D:
	var root := Node2D.new()
	root.z_index = 7
	root.position = Vector2(0, -18)
	var r := 14.0 + 7.0 * level
	for k in range(3 + level):
		var bolt := Line2D.new()
		bolt.width = 1.5 + 0.8 * level
		bolt.default_color = Color(col, 0.9)
		var d := Vector2.RIGHT.rotated(TAU * float(k) / float(3 + level) + 0.4)
		bolt.points = PackedVector2Array([d * r * 0.5, d * r * 0.8 + d.orthogonal() * 5.0, d * r, d * (r + 6.0) - d.orthogonal() * 4.0])
		root.add_child(bolt)
	player.add_child(root)
	return root

func _spawn_thunder_vfx(center: Vector2, radius: float, col: Color, level: int) -> void:
	_exec().flash_ring(center, radius, col, 0.34)
	if flash_enabled:
		var w := (18.0 + 6.0 * level) * (0.55 if _reduced_vfx() else 1.0)
		_exec().flash_line(center + Vector2(0, -260), center, col, w * 1.6, 0.24)
		_exec().flash_line(center + Vector2(0, -260), center, Color("#ffffff"), w, 0.14)
