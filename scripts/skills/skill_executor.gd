class_name SkillExecutor
extends RefCounted

## Runs the job skills on behalf of one Player. Every number comes from skills_config.json
## (per-skill entries plus the `runtime` block); damage always goes through
## Player.resolve_attack_against() / apply_attack_result(), so hit, crit, defence, invincibility,
## lifesteal and floating text stay identical to normal attacks.
##
## execute() returns {"ok": bool, "reason": String, "message": String, ...}. When ok is false
## nothing was spent: the caller must not start a cooldown (invalid target, no landing spot...).
## Multi-frame skills (leap, charge, channel) are advanced by physics_tick() and can be cancelled
## by interrupt() on death, scene change or an opened UI.

const NinjaDashFx = preload("res://scripts/skills/ninja_dash_fx.gd")
const HitFeedbackScript = preload("res://scripts/combat/hit_feedback.gd")
const SkillDataScript = preload("res://scripts/skills/skill_data.gd")
const SkillEffectScript = preload("res://scripts/skills/skill_effect.gd")
const SkillVfxScript = preload("res://scripts/skills/skill_vfx.gd")
const SkillSummonScript = preload("res://scripts/skills/skill_summon.gd")
const EnemyStatusScript = preload("res://scripts/skills/enemy_skill_status.gd")
const SkillMotionScript = preload("res://scripts/skills/skill_motion.gd")
const WarriorV2KitScript = preload("res://scripts/skills/warrior_v2_kit.gd")

const ENEMY_BODY_RADIUS := 12.0
## An enemy this close to the centre of an arc is hit whatever its side (skills may override it
## with mechanics.point_blank_px).
const ARC_POINT_BLANK_PX := 6.0
const DelayedHit = preload("res://scripts/combat/delayed_hit.gd")
const TIME_EPS := 0.0001
## Turning order of a timed spin, as drawn: clockwise on screen.
const SPIN_DIRS: Array[String] = ["s", "sw", "w", "nw", "n", "ne", "e", "se"]
## First frames of the parts of a spin clip (tools/import_layered_vfx.py); start and tail hold two
## frames per direction.
const SPIN_ART_START := 0
const SPIN_ART_LOOP := 16
const SPIN_ART_TAIL := 24
const SPIN_TAIL_FRAME_SEC := 0.06
const SUMMON_KINDS := {"SK-MEC-03": "mechanist_bot", "SK-DRU-03": "druid_wolf"}
const SUMMON_SCRIPTS := {"druid_wolf": preload("res://scripts/skills/skill_summon_wolf.gd")}

var player: Node2D
var caster: RefCounted
## Body motion of the current skill (MOTION-1).
var motion: RefCounted
## WAR-SK-V2 (DEC-422): new 4-skill warrior kit runtime.
var warrior_v2: RefCounted

## Multi-frame actions. Empty dictionary = inactive.
var _leap: Dictionary = {}
var _charge: Dictionary = {}
var _channel: Dictionary = {}
## Recovery after a timed spin: {"t", "dur", "dir", "skill", "arts"} ({} = none).
var _spin_end: Dictionary = {}
var _spin_overshoot: float = 0.0
## Melee area skill between its cast and the end of its recovery, see _begin_strike().
var _strike: Dictionary = {}
## Basic melee attack that has not landed yet. Separate from `_strike`: a skill cast right after the
## swing must not swallow it.
var _basic_hit: DelayedHit = null
## Clock of the lancer's own body clip (DEC-347). It runs past the hit, so it keeps its own clock
## instead of the combo, charge or channel that started it.
var _body_clock: DelayedHit = null
## `_body_clock` of the druid cast shown last, and when walking may end that clip.
var _cast_clip_clock: DelayedHit = null
var _cast_clip_free_sec := 0.0
## Length of the physics step being run.
var _step_delta: float = 0.0
## Ninja skill between its cast and the end of its recovery, see _begin_combo().
var _combo: Dictionary = {}
## Interrupting a strike also cancels any pending shadow blows.
var _shadow_hits: Array[DelayedHit] = []
## Lancer tornadoes still up: they belong to the caster and end with its death (DEC-347).
var _tornadoes: Array = []
## skill_id -> Array of summon nodes (WeakRef)
var _summons: Dictionary = {}
## Ring under the player while the shadow buff is up (respawned after a scene change).
var _shadow_fx: Node2D = null
var shadow_left: float = 0.0
var shadow_ratio: float = 0.5
## Seconds since the shadow appeared (a refresh does not restart it).
var shadow_age: float = 0.0
var shadow_skill_id: String = ""
## Slots the shadow echoes (mechanics.sync_slots of the shadow skill), upper case.
var shadow_sync_slots: Array[String] = ["BASIC", "Q"]
## The shadow's own leap (mechanics.shadow_clip*): body clip, [sec, frame] pairs and length.
var shadow_clip: String = ""
var shadow_clip_frames: Array = []
var shadow_clip_sec: float = 0.0
## Test hook: when >= 0, used instead of randf() for on-hit status rolls (freeze chance).
var roll_override: float = -1.0

func _init(p_player: Node2D, p_caster: RefCounted) -> void:
	player = p_player
	caster = p_caster
	motion = SkillMotionScript.new(p_player, self)
	warrior_v2 = WarriorV2KitScript.new(self)

# ---------------------------------------------------------------------------------------------
# Queries
# ---------------------------------------------------------------------------------------------

func is_valid_enemy(e: Variant) -> bool:
	return e is Node2D and is_instance_valid(e) and (e as Node).is_inside_tree() \
		and not (e as Node).is_queued_for_deletion() and int((e as Node).get("hp")) > 0

func get_enemies() -> Array[Node2D]:
	var out: Array[Node2D] = []
	if not is_instance_valid(player) or not player.is_inside_tree():
		return out
	for e in player.get_tree().get_nodes_in_group("enemies"):
		if is_valid_enemy(e):
			out.append(e as Node2D)
	return out

func aim_direction(aim_world: Vector2) -> Vector2:
	var v := aim_world - player.global_position
	if v.length() < 1.0:
		return player.call("_facing_vector")
	return v.normalized()

## Clamp a ground-targeted point to the skill range. Aiming at the character itself drops the
## point in front of it instead of on top of it.
func clamp_point(aim_world: Vector2, max_range: float) -> Vector2:
	var v := aim_world - player.global_position
	if v.length() < 8.0:
		v = (player.call("_facing_vector") as Vector2) * maxf(0.0, max_range) * 0.6
	return player.global_position + v.limit_length(maxf(0.0, max_range))

## Target choice for single-target skills, in order: enemy under the cursor, the locked
## click-target, then the enemy closest to the aim line. Only enemies within `max_range`.
func pick_target(aim_world: Vector2, max_range: float, exclude: Array = []) -> Node2D:
	var origin := player.global_position
	var reach := max_range + ENEMY_BODY_RADIUS
	var cands: Array[Node2D] = []
	for e: Node2D in get_enemies():
		if e in exclude:
			continue
		if origin.distance_to(e.global_position) <= reach:
			cands.append(e)
	if cands.is_empty():
		return null
	var pick_r := SkillDataScript.rt_float("target_pick_radius_px", 44.0)
	var best: Node2D = null
	var best_d := pick_r
	for e: Node2D in cands:
		var d := e.global_position.distance_to(aim_world)
		if d <= best_d:
			best_d = d
			best = e
	if best != null:
		return best
	var locked: Variant = player.get("_locked_target")
	if locked is WeakRef:
		var lt: Variant = (locked as WeakRef).get_ref()
		if lt is Node2D and lt in cands:
			return lt as Node2D
	var dir := aim_direction(aim_world)
	var best_score := INF
	for e: Node2D in cands:
		var to_e := e.global_position - origin
		var dist := to_e.length()
		var dot := 1.0 if dist < 1.0 else to_e.normalized().dot(dir)
		var score := dist * (2.0 - dot)
		if score < best_score:
			best_score = score
			best = e
	return best

func enemies_in_circle(center: Vector2, radius: float) -> Array[Node2D]:
	var out: Array[Node2D] = []
	for e: Node2D in get_enemies():
		if center.distance_to(e.global_position) <= radius + ENEMY_BODY_RADIUS:
			out.append(e)
	return out

func enemies_in_arc(center: Vector2, dir: Vector2, radius: float, arc_deg: float, point_blank_px: float = ARC_POINT_BLANK_PX) -> Array[Node2D]:
	var out: Array[Node2D] = []
	var cos_half := cos(deg_to_rad(clampf(arc_deg, 0.0, 360.0) * 0.5))
	for e: Node2D in get_enemies():
		var to_e := e.global_position - center
		var dist := to_e.length()
		if dist > radius + ENEMY_BODY_RADIUS + 0.001:
			continue
		if dist < point_blank_px or to_e.normalized().dot(dir) >= cos_half - 0.0001:
			out.append(e)
	return out

func enemies_in_line(origin: Vector2, dir: Vector2, length: float, width: float) -> Array[Node2D]:
	var out: Array[Node2D] = []
	for e: Node2D in get_enemies():
		var to_e := e.global_position - origin
		var along := to_e.dot(dir)
		if along < -ENEMY_BODY_RADIUS or along > length + ENEMY_BODY_RADIUS:
			continue
		var side := absf(to_e.cross(dir))
		if side <= width * 0.5 + ENEMY_BODY_RADIUS:
			out.append(e)
	return out

func get_party_allies(radius: float) -> Array[Node]:
	var out: Array[Node] = [player]
	if not player.is_inside_tree():
		return out
	for bot in player.get_tree().get_nodes_in_group("bots"):
		if not is_instance_valid(bot) or not bool(bot.get("in_party")):
			continue
		if bot.has_method("is_downed") and bot.is_downed():
			continue
		if (bot as Node2D).global_position.distance_to(player.global_position) <= radius:
			out.append(bot)
	return out

func is_walkable_point(p: Vector2) -> bool:
	var w: Variant = player.get("world_ref")
	if not (w is Node) or not is_instance_valid(w) or not (w as Node).has_method("is_cell_walkable_for_bot"):
		return true
	var world := w as Node
	return bool(world.call("is_cell_walkable_for_bot", world.call("world_to_tile", p)))

## True when the whole body circle (radius less 1 px, so touching a wall is fine) stands on cells the
## player can stand on: centre and 8 points of the rim.
func body_fits(p: Vector2) -> bool:
	if not is_walkable_point(p):
		return false
	var r := maxf(0.0, _body_radius() - 1.0)
	for k in range(8):
		if not is_walkable_point(p + Vector2.RIGHT.rotated(TAU * float(k) / 8.0) * r):
			return false
	return true

func _body_radius() -> float:
	var body := player.get_node_or_null("CollisionShape2D") as CollisionShape2D
	return (body.shape as CircleShape2D).radius if body != null and body.shape is CircleShape2D else 10.0

## Velocity of one physics step with a skill dash in it, cut down to what plan_dash() allows from
## where the player stands now (walking and knock-back included).
func clamp_motion_velocity(vel: Vector2) -> Vector2:
	var dt := player.get_physics_process_delta_time()
	var dist := vel.length() * dt
	if dist <= 0.0:
		return vel
	return vel * (float(plan_dash(vel, dist)["dist"]) / dist)

## How far a skill dash of `dist` px in `dir` may really go: 2 px (runtime.motion.dash_wall_margin_px)
## short of a wall or prop the body would hit, before the body circle reaches a cell nobody can stand
## on (off a sky bridge, water, the map edge; these may have no collider) and, with
## `stop_before_enemy`, in front of the first enemy on the way. Shorter than `min_px` means no dash.
## Returns {"dist": px, "stop": "" / "wall" / "cell" / "enemy" / "short"}.
func plan_dash(dir: Vector2, dist: float, stop_before_enemy: bool = false, min_px: float = 0.0) -> Dictionary:
	var out := {"dist": 0.0, "stop": ""}
	if dist <= 0.0 or dir.length() < 0.01 or not player.is_inside_tree():
		return out
	dir = dir.normalized()
	var origin := player.global_position
	var reach := dist
	var radius := _body_radius()
	var body := player.get_node_or_null("CollisionShape2D") as CollisionShape2D
	if body != null and body.shape != null:
		var q := PhysicsShapeQueryParameters2D.new()
		q.shape = body.shape
		q.transform = body.global_transform
		q.motion = dir * dist
		q.collision_mask = (player as CollisionObject2D).collision_mask
		q.exclude = [(player as CollisionObject2D).get_rid()]
		var safe := player.get_world_2d().direct_space_state.cast_motion(q)
		if safe.size() == 2 and safe[0] < 1.0:
			reach = maxf(0.0, dist * safe[0] - SkillDataScript.rt_float("motion.dash_wall_margin_px", 2.0))
			out["stop"] = "wall"
	# The whole body must stay on cells the player can stand on, at every probe along the way.
	var step := maxf(0.5, SkillDataScript.rt_float("motion.dash_probe_step_px", 2.0))
	var ok := 0.0
	var s := minf(step, reach)
	while s > 0.0:
		if not body_fits(origin + dir * s):
			reach = ok
			out["stop"] = "cell"
			break
		ok = s
		if s >= reach:
			break
		s = minf(s + step, reach)
	if stop_before_enemy:
		var gap := ENEMY_BODY_RADIUS + radius
		for e: Node2D in get_enemies():
			var rel := e.global_position - origin
			var along := rel.dot(dir)
			if along > 0.0 and absf(rel.cross(dir)) <= gap and along - gap < reach:
				reach = maxf(0.0, along - gap)
				out["stop"] = "enemy"
	if reach < min_px:
		reach = 0.0
		out["stop"] = "short"
	out["dist"] = reach
	return out

## Nearest walkable spot between `target_pos` and the player, at least `offset` px away from the
## target. Returns Vector2.INF when every sample is inside a wall / off the map.
## `max_dist` limits how far from the target the spot may be.
func find_landing(target_pos: Vector2, offset: float, max_dist: float = INF) -> Vector2:
	var back := player.global_position - target_pos
	var dir := back.normalized() if back.length() > 1.0 else -(player.call("_facing_vector") as Vector2)
	var span := minf(maxf(offset, back.length()), max_dist)
	var d := offset
	while d <= span + 0.01:
		var p := target_pos + dir * d
		if is_walkable_point(p):
			return p
		d += 8.0
	for k in range(8):
		var p2 := target_pos + Vector2.RIGHT.rotated(TAU * float(k) / 8.0) * offset
		if is_walkable_point(p2):
			return p2
	return Vector2.INF

func count_live_summons(skill_id: String) -> int:
	var n := 0
	var arr: Variant = _summons.get(skill_id, [])
	for ref: Variant in (arr as Array):
		var s: Variant = (ref as WeakRef).get_ref()
		if s is Node and is_instance_valid(s) and not (s as Node).is_queued_for_deletion() and not bool((s as Node).call("is_dead")):
			n += 1
	return n

func get_summons(skill_id: String) -> Array[Node]:
	var out: Array[Node] = []
	for ref: Variant in (_summons.get(skill_id, []) as Array):
		var s: Variant = (ref as WeakRef).get_ref()
		if s is Node and is_instance_valid(s) and not (s as Node).is_queued_for_deletion():
			out.append(s as Node)
	return out

func is_charging() -> bool:
	return not _charge.is_empty()

func is_channeling() -> bool:
	return not _channel.is_empty()

func is_leaping() -> bool:
	return not _leap.is_empty()

func is_super_armor() -> bool:
	return warrior_v2 != null and bool(warrior_v2.call("is_super_armor"))

## 破軍反斬 is running (stance or slash): it locks the body and is cancelled by an opened UI.
func is_v2_countering() -> bool:
	return warrior_v2 != null and bool(warrior_v2.call("is_countering"))

## Share of a direct hit that still reaches the player after the 破軍反斬 stance (1 = not caught).
func intercept_hit(knockback: Vector2, source_enemy: Node) -> float:
	return float(warrior_v2.call("intercept_hit", knockback, source_enemy)) if warrior_v2 != null else 1.0

func is_v2_dashing() -> bool:
	return warrior_v2 != null and bool(warrior_v2.call("is_dashing"))

func locks_movement() -> bool:
	return is_charging() or (is_channeling() and not _channel.has("spin")) or is_leaping() \
		or is_strike_rooting() or is_combo_rooting() or motion.locks_movement() \
		or (warrior_v2 != null and bool(warrior_v2.call("locks_movement")))

## True from the cast until the damage of a wind-up strike lands.
func is_strike_pending() -> bool:
	return not _strike.is_empty() and (_strike["blow"] as DelayedHit).is_pending()

## True from the cast of a timed spin to the end of its recovery. The player can walk meanwhile.
func is_spinning() -> bool:
	return _channel.has("spin") or not _spin_end.is_empty()

## True while a strike or spin does not allow the next basic attack or skill yet.
func strike_locks_actions() -> bool:
	return is_spinning() or is_combo_active() or (not _strike.is_empty() and not _strike_unlocked()) \
		or (warrior_v2 != null and bool(warrior_v2.call("locks_actions")))

## True from the cast of a ninja skill to the end of its recovery.
func is_combo_active() -> bool:
	return not _combo.is_empty()

func is_combo_rooting() -> bool:
	return is_combo_active() and not (_combo["clock"] as DelayedHit).reached(float(_combo["root_sec"]))

func _strike_unlocked() -> bool:
	return (_strike["blow"] as DelayedHit).reached(float(_strike["unlock_sec"]))

## True from the cast of a rooting strike until its unlock time.
func is_strike_rooting() -> bool:
	return not _strike.is_empty() and bool(_strike["root"]) and not _strike_unlocked()

## True while a rooting strike only gets back up: walking away may cut the rest of the swing short.
func is_strike_recovering() -> bool:
	return not _strike.is_empty() and bool(_strike["root"]) and _strike_unlocked()

# ---------------------------------------------------------------------------------------------
# Damage helpers
# ---------------------------------------------------------------------------------------------

func hit(enemy: Node2D, mult: float, extra: Dictionary = {}, kb_dir: Vector2 = Vector2.ZERO, kb_force: float = -1.0) -> Dictionary:
	if not is_valid_enemy(enemy):
		return {"hit": false, "skipped": true}
	var force := SkillDataScript.rt_float("default_knockback_px", 220.0) if kb_force < 0.0 else kb_force
	var dir := kb_dir
	if dir.length() < 0.01:
		var away := enemy.global_position - player.global_position
		dir = away.normalized() if away.length() > 1.0 else Vector2.ZERO
	var res: Dictionary = player.call("resolve_attack_against", enemy, mult, extra)
	player.call("apply_attack_result", enemy, res, dir * force)
	return res

static func _landed(res: Dictionary) -> bool:
	return bool(res.get("hit", false)) and not bool(res.get("invincible_blocked", false))

func hit_all(targets: Array[Node2D], mult: float, hits: int, extra: Dictionary, origin: Vector2, kb_force: float = -1.0) -> int:
	var landed := 0
	for e: Node2D in targets:
		for _i in range(maxi(1, hits)):
			if not is_valid_enemy(e):
				break
			var away := e.global_position - origin
			if _landed(hit(e, mult, extra, away.normalized() if away.length() > 1.0 else Vector2.ZERO, kb_force)):
				landed += 1
	return landed

## DoT tick: always lands (no evasion roll) and never crits unless runtime.status.dot_can_crit.
func tick_damage(enemy: Node2D, mult: float) -> void:
	if not is_valid_enemy(enemy):
		return
	var rolls := {} if SkillDataScript.rt_bool("status.dot_can_crit", false) else {"crit_roll": 1.0}
	var res: Dictionary = player.call("resolve_attack_against", enemy, mult, {"cannot_miss": true}, rolls)
	player.call("apply_attack_result", enemy, res, Vector2.ZERO)

# ---------------------------------------------------------------------------------------------
# Effects
# ---------------------------------------------------------------------------------------------

func _effect_parent() -> Node:
	var w: Variant = player.get("world_ref")
	if w is Node and is_instance_valid(w):
		var pc: Variant = (w as Node).get("projectile_container")
		if pc is Node and is_instance_valid(pc):
			return pc as Node
	return player.get_parent()

func spawn_effect(mode: String, pos: Vector2, props: Dictionary) -> Node2D:
	var fx := Node2D.new()
	fx.set_script(SkillEffectScript)
	fx.set("mode", mode)
	for k: String in props.keys():
		fx.set(k, props[k])
	fx.position = pos
	var parent := _effect_parent()
	if is_instance_valid(parent):
		parent.add_child(fx)
	return fx

## Sprite art of a skill (SkillVfx), or null when that clip is not available; callers then draw the
## vector effect at full strength. Area skills keep a faint outline so the true hit range stays readable.
func play_art(skill_id: String, entry: String, pos: Vector2, opts: Dictionary = {}) -> Node2D:
	return SkillVfxScript.play(_effect_parent(), skill_id, entry, pos, opts)

## Ninja art drawn on the body sprite (DEC-346): `clip` is one drawing of a 4-direction set, e.g.
## back_e. Null when that art is missing.
func play_body_art(skill_id: String, entry: String, clip: String, pos: Vector2, opts: Dictionary = {}) -> Node2D:
	return play_art(skill_id, entry, pos, opts.merged({"clip": clip, "scale_mul": _body_scale()}, true))

func _body_scale() -> float:
	var spr: Variant = player.get("_sprite")
	return (spr as Node2D).scale.x if spr is Node2D else 1.0

## True when one cast of the polished art (DEC-346) toward e/w/n/s `dir` has everything it draws:
## the body clip `<body_clip>_<dir>` and each layer in `layers` (back / ghost / flight / hit;
## back, ghost and flight in that direction, flight in all four as it bounces). A cast decides this
## once and then plays either only the new layers or only the old ones.
func has_polish(skill_id: String, body_clip: String, dir: String, layers: Array) -> bool:
	if not bool(player.call("has_skill_clip", body_clip, dir)):
		return false
	for layer: String in layers:
		var clips: Array = [layer]
		match layer:
			"back":
				clips = ["back_" + dir]
			"ghost":
				clips = ["ghost_%s_%s" % [str(player.get("gender")), dir]]
			"flight":
				clips = ["flight_e", "flight_w", "flight_n", "flight_s"]
		for clip: String in clips:
			if not SkillVfxScript.has_entry(skill_id, layer, clip):
				return false
	return true

## Direction the body clip of a 4-direction skill will face for `dir` (see Player._begin_timed_swing).
func _clip_dir(dir: Vector2) -> String:
	return str(player.call("vec_to_dir4", dir, player.get("_facing")))

## Background (and afterimages) of the polished art in direction `d`, centred on the body.
func _play_clip_art(skill_id: String, d: String, follow: bool, with_ghost: bool) -> Node2D:
	return _play_clip_layers(skill_id, d, follow, with_ghost).back()

## [afterimages,] background of the polished art in direction `d`, on the body, `from` seconds
## into their clips. They follow the body art itself, so they move with BodyRoot (lift, lean) as
## well as the feet.
func _play_clip_layers(skill_id: String, d: String, follow: bool, with_ghost: bool, from: float = 0.0) -> Array:
	var body: Node2D = player.get("_sprite")
	var opts := {"follow": body, "offset": Vector2.ZERO} if follow else {}
	var out: Array = []
	if with_ghost:
		out.append(_play_ghost(skill_id, d, follow))
	out.append(play_body_art(skill_id, "back", "back_" + d, body.global_position, opts))
	if from > 0.0:
		for art: Variant in out:
			if is_instance_valid(art):
				art.call("play_from", from)
	return out

## Afterimages of the polished art in direction `d`, on the body.
func _play_ghost(skill_id: String, d: String, follow: bool = true) -> Node2D:
	var body: Node2D = player.get("_sprite")
	var opts := {"follow": body, "offset": Vector2.ZERO} if follow else {}
	return play_body_art(skill_id, "ghost", "ghost_%s_%s" % [str(player.get("gender")), d], body.global_position, opts)

## Hit flash of the polished art on an enemy standing at `feet` (DEC-346). Null when missing.
func _play_hit_art(skill_id: String, feet: Vector2) -> Node2D:
	return play_body_art(skill_id, "hit", "hit", feet + Vector2(0, -12))

## Moves the strike layer `art` of a polished cast onto the enemy at `feet`: the art centre on its chest.
static func _pin_on(art: Variant, feet: Vector2) -> void:
	if is_instance_valid(art):
		art.call("pin", feet + Vector2(0, -12) - art.call("art_centre"))

## The lancer's own 4-direction body clip toward `dir` (DEC-347), on a fresh clock `from` seconds in,
## timed by the mechanics key `keys_key` (body_clip_frames, or body_clip_frames_alt for R's other stab).
func _play_body_clip(skill: Dictionary, dir: Vector2, from: float = 0.0, keys_key: String = "body_clip_frames") -> void:
	var keys: Array = SkillDataScript.get_mech(skill, keys_key, [])
	var sec := SkillDataScript.get_mech_float(skill, "body_clip_sec", 0.0)
	_body_clock = DelayedHit.start(0.0, Callable())
	_body_clock.t = from
	player.call("play_skill_frames", dir, sec, keys, _body_clock, str(SkillDataScript.get_mech(skill, "body_clip", "")), keys, true)
	# The clock ends the clip. The player's own swing timer also counts this step down, so it gets
	# that step back and never ends a clip started mid-step early.
	player.set("_swing_timer", sec + _step_delta)

## Body of a druid cast (DRU-SK-01): its own 4-direction clip when the body has that art, else the
## attack swing. Only a picture: it never locks the player, see is_cast_clip_walkable().
func _play_cast_clip(skill: Dictionary, dir: Vector2) -> void:
	var clip := str(SkillDataScript.get_mech(skill, "body_clip", ""))
	if not bool(player.call("has_skill_clip", clip, _clip_dir(dir))):
		_pose(dir, 1.1)
		return
	_play_body_clip(skill, dir)
	_cast_clip_clock = _body_clock
	_cast_clip_free_sec = SkillDataScript.get_mech_float(skill, "body_clip_free_sec", 0.25)

## True once the cast clip shown now has made its point, so that walking off may cut it short.
func is_cast_clip_walkable() -> bool:
	return _cast_clip_clock != null and _cast_clip_clock == _body_clock and _cast_clip_clock == player.get("_swing_blow") \
		and _body_clock.reached(_cast_clip_free_sec)

## Ends the body clip of a charge or hold that stopped early, with its layers.
func _stop_body_clip(layers: Array) -> void:
	for art: Variant in layers:
		if is_instance_valid(art):
			(art as Node).queue_free()
	_body_clock = null
	player.call("stop_skill_swing")

## True when the lancer's polished art (DEC-347) has the body clip, background, afterimages and hit
## flash of `skill` in every direction of `dirs`.
## Keys may take a frame from another clip (DEC-361: [sec, frame, clip]); those clips are needed too.
func _lancer_polish(skill: Dictionary, dirs: Array) -> bool:
	var extra: Array[String] = []
	for keys_key: String in ["body_clip_frames", "body_clip_frames_alt"]:
		for key: Variant in SkillDataScript.get_mech(skill, keys_key, []):
			if key is Array and (key as Array).size() > 2 and not extra.has(str(key[2])):
				extra.append(str(key[2]))
	for d: String in dirs:
		if not has_polish(str(skill["id"]), str(SkillDataScript.get_mech(skill, "body_clip", "")), d, ["back", "ghost", "hit"]):
			return false
		for clip: String in extra:
			if not bool(player.call("has_skill_clip", clip, d)):
				return false
	return true

## Hits every enemy on the line once. With the polished art the strike layer `art` moves onto the
## nearest enemy the hit landed on (diagonal aims too) and each of them gets its own hit flash; a
## miss leaves `art` on the body, along the facing. Returns the number of landed hits.
func _strike_line(skill: Dictionary, origin: Vector2, dir: Vector2, length: float, width: float, kb_force: float, extra: Dictionary, polished: bool, art: Variant) -> int:
	var landed: Array[Vector2] = []
	for e: Node2D in enemies_in_line(origin, dir, length, width):
		var away := e.global_position - origin
		if _landed(hit(e, float(skill["damage_mult"]), extra, away.normalized() if away.length() > 1.0 else Vector2.ZERO, kb_force)):
			landed.append(e.global_position)
	if polished and not landed.is_empty():
		landed.sort_custom(func(a: Vector2, b: Vector2) -> bool: return a.distance_squared_to(origin) < b.distance_squared_to(origin))
		_pin_on(art, landed[0])
		for feet: Vector2 in landed:
			_play_hit_art(str(skill["id"]), feet)
	return landed.size()

## Art stretched from one fighter to another, at chest height.
func _span_art(skill_id: String, entry: String, from: Vector2, to: Vector2) -> Node2D:
	return play_art(skill_id, entry, from + Vector2(0, -12), {"dir": to - from, "size": maxf(40.0, from.distance_to(to))})

func _strength(art: Node2D) -> float:
	return 1.0 if art == null else SkillVfxScript.range_hint_alpha()

func flash_ring(pos: Vector2, radius: float, col: Color, dur: float = 0.3, strength: float = 1.0) -> void:
	spawn_effect("flash", pos, {"radius": radius, "color": col, "duration": dur, "flash_shape": "ring", "strength": strength})

func flash_line(from: Vector2, to: Vector2, col: Color, width: float = 10.0, dur: float = 0.18) -> void:
	spawn_effect("flash", from, {"color": col, "duration": dur, "flash_shape": "line", "line_to": to - from, "line_width": width})

func _pose(dir: Vector2, speed: float = 1.3) -> void:
	if player.has_method("play_skill_pose"):
		player.call("play_skill_pose", dir, speed)

func _announce(skill: Dictionary, col: Color, detail: String) -> String:
	var name := str(skill.get("name", ""))
	if player.has_method("_float_message"):
		player.call("_float_message", "%s!" % name, col, 18)
	return "施放【%s】%s" % [name, detail]

# ---------------------------------------------------------------------------------------------
# Entry point
# ---------------------------------------------------------------------------------------------

func execute(skill: Dictionary, aim_world: Vector2, automatic := false) -> Dictionary:
	if not is_instance_valid(player) or not player.is_inside_tree():
		return {"ok": false, "reason": "no_player", "message": ""}
	var res := _run_behaviour(skill, aim_world, automatic)
	if bool(res.get("ok", false)):
		var target: Variant = res.get("target")
		var to := (target as Node2D).global_position if target is Node2D and is_instance_valid(target) else aim_world
		motion.start(skill, aim_direction(to))
		if is_charging():
			motion.emit("charge")
	return res

func _run_behaviour(skill: Dictionary, aim_world: Vector2, automatic: bool) -> Dictionary:
	var behaviour := SkillDataScript.get_behaviour(skill)
	var col := SkillDataScript.get_vfx_color(str(skill.get("id", "")))
	match behaviour:
		"circle_self":
			return _cast_circle_self(skill, col)
		"arc_front":
			return _cast_arc_front(skill, aim_world, col)
		"leap_slam":
			return _cast_leap(skill, aim_world, col)
		"single_target":
			if SkillDataScript.get_mech(skill, "hit_times_sec", null) is Array:
				return _cast_stabs(skill, aim_world, col)
			return _cast_single_target(skill, aim_world, col)
		"shadow_buff":
			return _cast_shadow(skill, col)
		"shadow_dash":
			return _cast_shadow_dash(skill, aim_world, col, automatic)
		"projectile_chain", "chain_lightning":
			return _cast_chain(skill, aim_world, col, behaviour == "chain_lightning")
		"blink_strike":
			return _cast_blink(skill, aim_world, col)
		"line_pierce":
			return _cast_line(skill, aim_world, col)
		"charged_single_target":
			return _cast_charge(skill, aim_world, col)
		"homing_tornado":
			return _cast_tornado(skill, aim_world, col)
		"hold_channel_line":
			return _cast_channel(skill, aim_world, col, automatic)
		"hold_spin":
			return _cast_spin(skill, col, automatic)
		"ranged_projectile":
			return _cast_ranged(skill, aim_world, col)
		"lob_aoe":
			return _cast_lob(skill, aim_world, col)
		"summon":
			return _cast_summon(skill, col)
		"telegraph_barrage":
			return _cast_barrage(skill, aim_world, col)
		"party_heal":
			return _cast_party_heal(skill, col)
		"party_invincible":
			return _cast_party_invincible(skill, col)
		"aoe_blast", "meteor_aoe":
			return _cast_blast(skill, aim_world, col, behaviour == "meteor_aoe")
		"root_dot_aoe":
			return _cast_root_zone(skill, aim_world, col)
		"single_target_tri_element":
			return _cast_tri_element(skill, aim_world, col)
		"warrior_v2_flame_dragon", "warrior_v2_dim_slash", "warrior_v2_holy_array", "warrior_v2_guard_counter":
			return warrior_v2.call("execute", skill, aim_world, automatic)
	return {"ok": false, "reason": "unsupported", "message": "【%s】尚未支援" % str(skill.get("name", ""))}

static func _no_target(skill: Dictionary) -> Dictionary:
	return {"ok": false, "reason": "no_target", "message": "【%s】射程內沒有可攻擊的目標" % str(skill.get("name", ""))}

# ---------------------------------------------------------------------------------------------
# Instant area / melee skills
# ---------------------------------------------------------------------------------------------

func _cast_circle_self(skill: Dictionary, col: Color) -> Dictionary:
	return _begin_strike(skill, player.call("_facing_vector"), 360.0, 320.0, col)

func _cast_arc_front(skill: Dictionary, aim_world: Vector2, col: Color) -> Dictionary:
	var arc := SkillDataScript.get_mech_float(skill, "arc_degrees", 180.0)
	return _begin_strike(skill, aim_direction(aim_world), arc, 300.0, col)

## Melee area skill whose damage lands at mechanics.hit_sec after the cast (0 = at once). The aim
## is locked here; the centre is wherever the player stands when it lands. Other mechanics keys:
## recover_sec (end of the swing), action_unlock_sec (next attack / skill allowed), root_until_unlock
## (no walking before that either), quiet_windup (no range hint before the hit),
## anim_hit_frame (frame of the normal attack swing shown at the hit), body_clip and
## body_clip_hit_frame (the skill's own body animation, used when the character art has it),
## body_clip_hit_hold_sec (how long that hit frame stays, taken from the rest of the swing).
func _begin_strike(skill: Dictionary, dir: Vector2, arc: float, kb_force: float, col: Color) -> Dictionary:
	var root := bool(SkillDataScript.get_mech(skill, "root_until_unlock", false))
	if root and is_leaping(): # the leap would carry the rooted player along
		return {"ok": false, "reason": "leaping", "message": "【%s】落地後才能施放" % str(skill.get("name", ""))}
	_drop_strike()
	var hit_sec := SkillDataScript.get_mech_float(skill, "hit_sec", 0.0)
	var recover := maxf(hit_sec, SkillDataScript.get_mech_float(skill, "recover_sec", hit_sec))
	var r := float(skill.get("radius_px", 100.0))
	var origin := player.global_position
	var sid := str(skill["id"])
	var body_offset: Vector2 = (player.get("_sprite") as Node2D).position if player.get("_sprite") is Node2D else Vector2.ZERO
	var art: Node2D = null
	var sync_art := false
	var art_pin_offset := Vector2.ZERO
	if sid == "SK-WAR-02":
		var d4 := _clip_dir(dir)
		var sweep_entry := "sweep_back" if d4 == "n" else "sweep_front"
		var sweep_clip := "%s_%s" % [sweep_entry, d4]
		if bool(player.call("has_skill_clip", "sweep", d4)) and SkillVfxScript.has_entry(sid, sweep_entry, sweep_clip):
			art = play_body_art(sid, sweep_entry, sweep_clip, origin + body_offset, {"follow": player, "offset": body_offset})
			sync_art = art != null
			art_pin_offset = body_offset
	if art == null:
		art = play_art(sid, "once", origin, {"size": r, "dir": dir, "follow": player, "hit_times": [hit_sec], "clip_arc_deg": arc})
		var once_clip := SkillVfxScript.get_clip(sid, SkillVfxScript.clip_name("once", SkillVfxScript.get_layout(sid, "once")))
		sync_art = art != null and not (once_clip.get("starts_ms", []) as Array).is_empty()
	var slam: Array[Node2D] = []
	for layer: String in ["slam_back", "slam_front"]:
		var part := play_art(sid, layer, origin, {"follow": player})
		if part != null:
			slam.append(part)
	var hint := spawn_effect("strike", origin, {
		"color": col,
		"radius": r,
		"delay": hit_sec,
		"duration": maxf(0.24, recover - hit_sec),
		"flash_shape": "cone" if arc < 360.0 else "ring",
		"cone_dir": dir,
		"cone_half_angle": deg_to_rad(arc * 0.5),
		"follow_ref": weakref(player),
		"strength": _strength(art if slam.is_empty() else slam[0]),
		"quiet": bool(SkillDataScript.get_mech(skill, "quiet_windup", false)),
	})
	var blow: DelayedHit = DelayedHit.start(hit_sec, _land_strike)
	_strike = {
		"attack": player.call("snapshot_attack"), # the hit uses the stats of the key press
		"skill": skill, "dir": dir, "arc": arc, "kb": kb_force, "art": art, "sync_art": sync_art, "art_pin_offset": art_pin_offset, "slam": slam, "hint": hint, "fist": {},
		"blow": blow, "recover_sec": recover,
		"unlock_sec": clampf(SkillDataScript.get_mech_float(skill, "action_unlock_sec", recover), hit_sec, recover),
		"root": root,
	}
	if player.has_method("play_skill_swing"):
		player.call("play_skill_swing", dir, hit_sec, recover, int(SkillDataScript.get_mech_float(skill, "anim_hit_frame", 3.0)), \
			str(SkillDataScript.get_mech(skill, "body_clip", "")), int(SkillDataScript.get_mech_float(skill, "body_clip_hit_frame", 0.0)), \
			SkillDataScript.get_mech_float(skill, "body_clip_hit_hold_sec", 0.0), blow, \
			bool(SkillDataScript.get_mech(skill, "body_clip_4dir", false)))
	if not slam.is_empty():
		_strike["fist"] = player.call("get_slam_fist", sid) if player.has_method("get_slam_fist") else {}
		_show_slam()
	if sync_art:
		_show_strike_art()
	var msg := _announce(skill, col, "！")
	if hit_sec <= 0.0:
		blow.settle()
	return {"ok": true, "message": msg}

func _tick_strike(delta: float) -> void:
	var st := _strike
	var blow: DelayedHit = st["blow"]
	var pending := blow.is_pending()
	blow.tick(delta)
	# The hit itself may end the strike (a kill that changes scene or resets the player).
	if not is_same(_strike, st):
		return
	if pending and not blow.is_pending():
		motion.emit("hit")
	if blow.reached(float(st["recover_sec"])):
		if bool(st.get("sync_art", false)):
			for node: Variant in [st["art"], st["hint"]]:
				if is_instance_valid(node):
					(node as Node).queue_free()
		_strike = {}
		motion.emit("end")
		return
	if is_strike_pending():
		_show_slam()
	if bool(st.get("sync_art", false)):
		_show_strike_art()

func _show_strike_art() -> void:
	var art: Variant = _strike.get("art")
	if not is_instance_valid(art):
		return
	if is_strike_pending():
		art.call("_follow_target")
	var f := int(art.call("frame_at", (_strike["blow"] as DelayedHit).t))
	art.call("show_frame", f)

## The two layers of a ground slam run on the clock of the strike while it charges, with the sparks
## on the fist. At the hit _land_strike() pins them to the ground and they play on by themselves.
func _show_slam() -> void:
	var charge: Array = (_strike["fist"] as Dictionary).get("charge", [])
	for art: Variant in _strike["slam"]:
		if not is_instance_valid(art):
			continue
		var f := int(art.call("frame_at", (_strike["blow"] as DelayedHit).t))
		art.set("follow_offset", SkillVfxScript._vec(charge[f]) if f < charge.size() else Vector2.ZERO)
		art.call("_follow_target")
		art.call("show_frame", f)

func _land_strike() -> void:
	var st := _strike
	var skill: Dictionary = st["skill"]
	var origin := player.global_position
	if is_instance_valid(st["hint"]):
		st["hint"].call("strike", origin)
	if is_instance_valid(st["art"]):
		st["art"].call("pin", origin + (st.get("art_pin_offset", Vector2.ZERO) as Vector2))
	for art: Variant in st["slam"]:
		if is_instance_valid(art):
			art.call("pin", origin + SkillVfxScript._vec((st["fist"] as Dictionary).get("hit", [0, 0])))
			art.call("play_from", (st["blow"] as DelayedHit).hit_sec)
	var r := float(skill.get("radius_px", 100.0))
	var targets: Array[Node2D]
	if float(st["arc"]) < 360.0:
		targets = enemies_in_arc(origin, st["dir"], r, float(st["arc"]), SkillDataScript.get_mech_float(skill, "point_blank_px", ARC_POINT_BLANK_PX))
	else:
		targets = enemies_in_circle(origin, r)
	var landed := hit_all(targets, float(skill["damage_mult"]), int(skill.get("hits", 1)), st["attack"], origin, float(st["kb"]))
	player.emit_signal("status_message", "【%s】命中 %d 次！" % [str(skill.get("name", "")), landed])

## Forgets the current strike. Damage that has not landed yet is lost together with its ground hint
## and art (the cooldown stays). When `clear_lingering` is true (interrupts), residual hint and art
## from a strike that already landed are also cleared. Returns true when pending damage was cancelled.
func _drop_strike(clear_lingering: bool = false) -> bool:
	var st := _strike
	_strike = {}
	if st.is_empty():
		return false
	var cancelled := (st["blow"] as DelayedHit).cancel()
	if not cancelled and not clear_lingering:
		return false
	for node: Variant in [st["hint"], st["art"]] + (st["slam"] as Array):
		if is_instance_valid(node):
			(node as Node).queue_free()
	return cancelled

## Basic melee attack: `land` deals the damage `hit_sec` after the swing started. A swing that starts
## while the previous one is still in the air settles that one first, so none is lost.
func begin_basic_hit(hit_sec: float, land: Callable) -> DelayedHit:
	if _basic_hit != null:
		_basic_hit.settle()
	var blow: DelayedHit = DelayedHit.start(hit_sec, land)
	_basic_hit = blow
	if hit_sec <= 0.0:
		blow.settle()
	return blow

func is_basic_hit_pending() -> bool:
	return _combo.get("kind") == "basic" or (_basic_hit != null and _basic_hit.is_pending())

func interrupt_strike() -> void:
	if is_instance_valid(ninja_fx):
		ninja_fx.cancel()
	if _basic_hit != null:
		_basic_hit.cancel()
	_shadow_hits.clear()
	var combo := _combo
	if _drop_combo() and is_instance_valid(player):
		player.emit_signal("status_message", "【%s】被中斷" % str((combo["skill"] as Dictionary).get("name", "")))
	var st := _strike
	if _drop_strike(true) and is_instance_valid(player):
		player.emit_signal("status_message", "【%s】被中斷" % str((st["skill"] as Dictionary).get("name", "")))
	motion.cancel()

# ---------------------------------------------------------------------------------------------
# Ninja: skills whose hits land at fixed moments of the motion (DEC-338). mechanics keys:
#   hit_times_sec (moments of the hits), recover_sec (end of the motion: no jump, slot
#   change, attack or skill before it), root_sec (no walking before it), body_frames ([sec, frame of
#   the attack animation] pairs), strike_range_px (reach checked at the hit; default range_px),
#   body_clip (the skill's own body animation), body_clip_4dir (that clip only has e/w/n/s),
#   body_clip_frames ([sec, frame] pairs of body_clip; body_frames is then only the fallback)
# ---------------------------------------------------------------------------------------------

## Starts the motion. `land` is called with the index of each entry of hit_times_sec.
func _begin_combo(skill: Dictionary, target: Node2D, dir: Vector2, land: Callable) -> void:
	_drop_combo()
	var times: Array = SkillDataScript.get_mech(skill, "hit_times_sec", [])
	var blows: Array[DelayedHit] = []
	for i in range(times.size()):
		blows.append(DelayedHit.start(float(times[i]), land.bind(i)))
	var recover := SkillDataScript.get_mech_float(skill, "recover_sec", 0.0)
	var clock: DelayedHit = DelayedHit.start(float(times[0]) if not times.is_empty() else 0.0, Callable())
	_combo = {
		"skill": skill, "target": weakref(target), "dir": dir, "clock": clock, "blows": blows,
		"attack": player.call("snapshot_attack"), # the hits use the stats of the key press
		"recover_sec": recover, "root_sec": SkillDataScript.get_mech_float(skill, "root_sec", 0.0),
	}
	var frames: Array = SkillDataScript.get_mech(skill, "body_frames", [])
	if not frames.is_empty() and player.has_method("play_skill_frames"):
		var clip := str(SkillDataScript.get_mech(skill, "body_clip", ""))
		player.call("play_skill_frames", dir, recover, frames, clock, clip, \
			SkillDataScript.get_mech(skill, "body_clip_frames", []), bool(SkillDataScript.get_mech(skill, "body_clip_4dir", false)))

func _tick_combo(delta: float) -> void:
	if _combo.has("kind"):
		_tick_ninja(delta)
		return
	var cb := _combo
	(cb["clock"] as DelayedHit).tick(delta)
	if cb.has("dash_distance"):
		_advance_shadow_dash(cb)
	for blow: DelayedHit in cb["blows"]:
		var pending := blow.is_pending()
		blow.tick(delta)
		if not is_same(_combo, cb): # the hit interrupted it (a kill that changes scene)
			return
		if pending and not blow.is_pending():
			motion.emit("hit")
	if (cb["clock"] as DelayedHit).reached(float(cb["recover_sec"])):
		_combo = {}
		motion.emit("end")

## Returns true when hits that had not landed yet were dropped.
func _drop_combo() -> bool:
	var dropped: bool = int(_combo.get("next", 0)) < _combo.get("events", []).size()
	for blow: DelayedHit in _combo.get("blows", []):
		dropped = blow.cancel() or dropped
	_combo = {}
	return dropped

## The enemy this motion was started on, or null once it is dead. It never switches to another one.
func _combo_target() -> Node2D:
	var t: Variant = (_combo["target"] as WeakRef).get_ref()
	return t as Node2D if is_valid_enemy(t) else null

func _in_reach(target: Node2D, reach: float) -> bool:
	return player.global_position.distance_to(target.global_position) <= reach + ENEMY_BODY_RADIUS

func _miss(skill: Dictionary) -> void:
	player.emit_signal("status_message", "【%s】落空！" % str(skill.get("name", "")))

func _strike_range(skill: Dictionary) -> float:
	return SkillDataScript.get_mech_float(skill, "strike_range_px", float(skill.get("range_px", 72.0)))

var ninja_fx: NinjaDashFx
var ninja_log: Array[Dictionary] = []
var _ninja_cast_id := 0

func ninja_guarded() -> bool:
	return _combo.get("kind", "") in ["E", "R"]

func _ninja_frame(delta: float) -> void:
	if not is_instance_valid(ninja_fx):
		if not _combo.has("kind") and shadow_left <= 0.0:
			return
		ninja_fx = NinjaDashFx.new()
		player.add_child(ninja_fx)
	ninja_fx.advance(delta, _combo if _combo.has("kind") else {}, shadow_left, shadow_age)

func _start_ninja(skill: Dictionary, target: Node2D, dir: Vector2) -> void:
	_drop_combo()
	_ninja_cast_id += 1
	var kind: String = skill.slot
	var m: Dictionary = skill.mechanics
	var delay := float(m.get("echo_delay_sec", SkillDataScript.rt_float("shadow.hit_delay_sec", 0.1)))
	var echo := shadow_echoes(kind)
	var events: Array[Dictionary] = []
	var times: Array = m.get("hit_times_sec", [])
	for i in times.size():
		events.append({"t": float(times[i]), "index": i, "echo": false})
		if echo:
			events.append({"t": float(times[i]) + delay, "index": i, "echo": true})
	events.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a.t < b.t)
	_combo = {
		"cast_id": _ninja_cast_id, "kind": kind, "start": player.global_position,
		"skill": skill, "target": weakref(target), "dir": dir, "clock": DelayedHit.start(0, Callable()),
		"times": times, "delay": delay, "echo": echo, "events": events, "next": 0,
		"results": {}, "crossed": {}, "attack": player.call("snapshot_attack"),
		"recover_sec": m.recover_sec, "root_sec": m.get("root_sec", 0.0),
		"appear": 0.0, "landing": 0.0,
	}
	if dir != Vector2.ZERO:
		player.set("_facing", player.call("_vec_to_dir8", dir))

func begin_ninja_basic(dir: Vector2, reach: float, threshold: float, cycle: float) -> void:
	var m: Dictionary = SkillDataScript.get_runtime()["ninja_basic"].duplicate(true)
	var delay := SkillDataScript.rt_float("shadow.hit_delay_sec", 0.1)
	var times: Array = m.hit_times_sec
	var factor := clampf((cycle - delay) / float(times.back()), TIME_EPS, 1.0)
	for i in times.size():
		times[i] = float(times[i]) * factor
	m.recover_sec = maxf(cycle, float(times.back()) + delay)
	var target: Node2D
	var best := INF
	for enemy in get_enemies():
		var offset := enemy.global_position - player.global_position
		if offset.length() > reach or (offset.length() >= 24.0 and offset.normalized().dot(dir) <= threshold):
			continue
		if not _attackable(enemy):
			continue
		var score := offset.distance_squared_to(dir * reach)
		var lock := player.get("_locked_target") as WeakRef
		if lock != null and enemy == lock.get_ref():
			score = -1.0
		if score < best:
			best = score
			target = enemy
	_start_ninja({"slot": "basic", "name": "忍刀三連斬", "range_px": reach, "mechanics": m}, target, dir)
	_ninja_frame(0.0)

func _attackable(enemy: Node2D) -> bool:
	return is_valid_enemy(enemy) and (not enemy.has_method("get_combat_stats") or not bool(enemy.call("get_combat_stats", player.get("level")).get("invincible", false)))

func _tick_ninja(delta: float) -> void:
	var cb := _combo
	var clock: DelayedHit = cb.clock
	clock.tick(delta)
	if cb.kind == "E" and cb.has("dash_distance"):
		_advance_shadow_dash(cb)
	if cb.kind == "R" and not cb.has("landed"):
		_follow_blink(cb)
	_ninja_frame(delta)
	while cb.next < cb.events.size() and clock.reached(cb.events[cb.next].t):
		var event: Dictionary = cb.events[cb.next]
		cb.next += 1
		match cb.kind:
			"E":
				_land_shadow_dash(event)
			"R":
				_land_blink(event)
			_:
				_land_blade(event)
		if not is_same(cb, _combo):
			return
		motion.emit("hit")
	if clock.reached(cb.recover_sec):
		_combo = {}
		motion.emit("end")
		_ninja_frame(0.0)

func _land_blade(event: Dictionary) -> void:
	var cb := _combo
	var skill: Dictionary = cb.skill
	var target := _combo_target()
	if not _attackable(target):
		return
	var basic: bool = cb.kind == "basic"
	if (not basic or skill.mechanics.recheck_range) and player.global_position.distance_to(target.global_position) > float(skill.range_px) + TIME_EPS:
		return
	var i: int = event.index
	if event.echo:
		if not cb.results.has(i):
			return
		var original: Dictionary = cb.results[i]
		_deal_ninja(target, event, 0.0, original)
	else:
		var ratio: float = skill.mechanics.ratios[i] if basic else skill.damage_mult
		var result := _deal_ninja(target, event, ratio)
		if bool(result.get("landed", false)):
			cb.results[i] = result

func _deal_ninja(enemy: Node2D, event: Dictionary, ratio: float, original: Dictionary = {}) -> Dictionary:
	var cb := _combo
	var attack: Dictionary = cb.attack.duplicate()
	var drain := float(attack.attacker_stats.get("lifesteal", 0.0))
	var result: Dictionary
	if event.echo:
		drain = minf(drain, SkillDataScript.rt_float("shadow.lifesteal_cap", 0.01))
		result = {"hit": true, "is_crit": original.is_crit, "total_damage": maxi(1, floori(original.total_damage * shadow_ratio))}
	else:
		if cb.kind == "R" and event.index == cb.times.size() - 1:
			attack.guaranteed_crit = cb.skill.mechanics.finisher_crit
		result = player.call("resolve_attack_against", enemy, ratio, attack)
	result.ninja_drain = drain
	result.ninja_drain_carry = float(cb.get("drain_rest", 0.0))
	var pos := enemy.global_position
	var id := enemy.get_instance_id()
	var before := int(player.get("hp"))
	HitFeedbackScript.own_spark = true
	HitFeedbackScript.echo_look = bool(event.echo)
	player.call("apply_attack_result", enemy, result, Vector2.ZERO)
	HitFeedbackScript.own_spark = false
	HitFeedbackScript.echo_look = false
	cb.drain_rest = float(result.get("ninja_drain_rest", cb.get("drain_rest", 0.0)))
	var damage := int(result.get("effective", 0))
	# Landed = the blade connected (no MISS, no invincible block). Sparks and shadow echoes follow
	# that; the drain only counts the life really taken (`effective`).
	result.landed = bool(result.get("hit", false)) and not bool(result.get("invincible_blocked", false)) and result.has("effective")
	if result.landed and is_same(cb, _combo) and cb.kind != "R":
		ninja_fx.impact(cb.kind, pos, event.echo, enemy if is_instance_valid(enemy) else null)
	ninja_log.append({"cast_id": cb.cast_id, "kind": cb.kind, "index": event.index, "echo": event.echo,
		"t": event.t, "target": id, "damage": damage, "crit": result.get("is_crit", false),
		"heal": int(player.get("hp")) - before, "invincible": cb.kind in ["E", "R"]})
	if ninja_log.size() > 128:
		ninja_log.pop_front()
	return result

func _cast_stabs(skill: Dictionary, aim_world: Vector2, col: Color) -> Dictionary:
	var target := pick_target(aim_world, float(skill.range_px) - ENEMY_BODY_RADIUS)
	if not _attackable(target):
		return _no_target(skill)
	_start_ninja(skill, target, aim_direction(target.global_position))
	_ninja_frame(0.0)
	return {"ok": true, "target": target, "message": _announce(skill, col, "！")}

func queue_shadow_hit(delay: float, land: Callable) -> void:
	_shadow_hits.append(DelayedHit.start(delay, land))

func _tick_shadow_hits(delta: float) -> void:
	for blow: DelayedHit in _shadow_hits.duplicate():
		if _shadow_hits.has(blow): # an earlier one may have interrupted the rest
			blow.tick(delta)
	_shadow_hits = _shadow_hits.filter(func(b: DelayedHit) -> bool: return b.is_pending())

## E travels its own attack range, not a short additive motion track. Use the same
## swept body and floor checks as plan_dash, including if a wall appears mid-cast.
func _cast_shadow_dash(skill: Dictionary, aim_world: Vector2, col: Color, automatic: bool) -> Dictionary:
	var dir := aim_direction(aim_world)
	var dist := float(plan_dash(dir, float(skill["range_px"]))["dist"])
	if dist <= TIME_EPS:
		return {"ok": false, "reason": "blocked", "message": "【影刃突襲】前方無法通行"}
	if automatic and _dash_targets(player.global_position, dir, dist, float(skill["radius_px"])).is_empty():
		return _no_target(skill)
	_start_ninja(skill, null, dir)
	_combo.dash_distance = dist
	_combo.travelled = 0.0
	_dash_timing(_combo, dist)
	_ninja_frame(0.0)
	return {"ok": true, "message": _announce(skill, col, "！")}

## Use the actual swept segment, without extending either endpoint through a wall.
func _dash_targets(origin: Vector2, dir: Vector2, dist: float, half_width: float) -> Array[Node2D]:
	var targets: Array[Node2D] = []
	for enemy: Node2D in get_enemies():
		var offset := enemy.global_position - origin
		var along := offset.dot(dir)
		if along >= -TIME_EPS and along <= dist + TIME_EPS and absf(offset.cross(dir)) <= half_width:
			targets.append(enemy)
	return targets

func _dash_timing(cb: Dictionary, distance: float) -> void:
	var m: Dictionary = cb.skill.mechanics
	cb.appear = m.windup_sec + distance / m.speed_px_sec
	cb.recover_sec = cb.appear + m.sheathe_sec
	cb.root_sec = cb.recover_sec
	cb.events[0].t = cb.recover_sec
	cb.times = [cb.recover_sec]

func _advance_shadow_dash(cb: Dictionary) -> void:
	var clock := cb["clock"] as DelayedHit
	var dir: Vector2 = cb["dir"]
	var m: Dictionary = cb.skill.mechanics
	var step := minf(cb.dash_distance, (clock.t - m.windup_sec) * m.speed_px_sec) - float(cb.travelled)
	if step <= TIME_EPS:
		return
	var origin := player.global_position
	var safe := float(plan_dash(dir, step)["dist"])
	var blocked := safe < step - TIME_EPS
	if safe > TIME_EPS:
		var collision := (player as CharacterBody2D).move_and_collide(dir * safe)
		blocked = blocked or collision != null
	var moved := maxf(0.0, (player.global_position - origin).dot(dir))
	cb["travelled"] = float(cb["travelled"]) + moved
	if blocked:
		_dash_timing(cb, cb.travelled)
		cb.erase("dash_distance")
	if moved > TIME_EPS:
		for enemy: Node2D in _dash_targets(origin, dir, moved, float(cb["skill"]["radius_px"])):
			cb["crossed"][enemy.get_instance_id()] = weakref(enemy)

func _land_shadow_dash(event: Dictionary) -> void:
	var cb := _combo
	ninja_fx.burst(cb.start, player.global_position)
	for ref: WeakRef in cb.crossed.values():
		var enemy := ref.get_ref() as Node2D
		if _attackable(enemy):
			_deal_ninja(enemy, event, cb.skill.damage_mult)
		if not is_same(cb, _combo):
			return

func _cast_single_target(skill: Dictionary, aim_world: Vector2, col: Color) -> Dictionary:
	var target := pick_target(aim_world, float(skill.get("range_px", 72.0)))
	if target == null:
		return _no_target(skill)
	var dir := (target.global_position - player.global_position).normalized()
	var single: Array[Node2D] = [target]
	var hit_pos := target.global_position + Vector2(0, -12)
	var landed := hit_all(single, float(skill["damage_mult"]), int(skill.get("hits", 1)), {}, player.global_position, 160.0)
	play_art(str(skill["id"]), "once", hit_pos, {"dir": dir})
	_pose(dir, 1.4)
	return {"ok": true, "hits": landed, "target": target, "message": _announce(skill, col, "造成 %d 段命中！" % landed)}

## Lancer Q 突刺: the line pierces at mechanics.hit_times_sec[0] (DEC-347). The polished look
## (body clip, streamlines, afterimages, hit flashes) or the old one is chosen once at the cast.
func _cast_line(skill: Dictionary, aim_world: Vector2, col: Color) -> Dictionary:
	var dir := aim_direction(aim_world)
	var polished := _lancer_polish(skill, [_clip_dir(dir)])
	_begin_combo(skill, null, dir, _land_line)
	_combo["origin"] = player.global_position # the lunge of its motion (DEC-361) does not lengthen the thrust
	_combo["art"] = polished
	_combo["col"] = col
	if polished:
		_combo["slash"] = _play_clip_art(str(skill["id"]), _clip_dir(dir), true, true)
		_play_body_clip(skill, dir)
	else:
		_pose(dir, 1.3)
	return {"ok": true, "message": _announce(skill, col, "！")}

func _land_line(_index: int) -> void:
	var skill: Dictionary = _combo["skill"]
	var length := SkillDataScript.get_mech_float(skill, "length_px", float(skill.get("range_px", 120.0)))
	var width := SkillDataScript.get_mech_float(skill, "width_px", float(skill.get("radius_px", 22.0)) * 2.0)
	var dir: Vector2 = _combo["dir"]
	var origin: Vector2 = _combo["origin"]
	var polished := bool(_combo["art"])
	var landed := _strike_line(skill, origin, dir, length, width, 260.0, _combo["attack"], polished, _combo.get("slash"))
	if not polished and play_art(str(skill["id"]), "once", origin + Vector2(0, -12), {"size": length, "dir": dir}) == null:
		flash_line(origin + Vector2(0, -12), origin + Vector2(0, -12) + dir * length, _combo["col"], width * 0.5)
	player.emit_signal("status_message", "【%s】貫穿命中 %d 次！" % [str(skill.get("name", "")), landed])

# ---------------------------------------------------------------------------------------------
# Warrior E: leap slam
# ---------------------------------------------------------------------------------------------

func _cast_leap(skill: Dictionary, aim_world: Vector2, col: Color) -> Dictionary:
	var target := pick_target(aim_world, float(skill.get("range_px", 220.0)))
	if target == null:
		return _no_target(skill)
	var landing := find_landing(target.global_position, SkillDataScript.rt_float("leap_landing_offset_px", 24.0))
	if landing == Vector2.INF:
		return {"ok": false, "reason": "no_landing", "message": "【%s】目標附近沒有可落地的位置" % str(skill.get("name", ""))}
	var dir := (target.global_position - player.global_position).normalized()
	_leap = {
		"skill": skill,
		"from": player.global_position,
		"to": landing,
		"t": 0.0,
		"dur": maxf(0.05, SkillDataScript.rt_float("leap_duration_sec", 0.38)),
		"col": col,
		"dir": dir,
	}
	if player.has_method("begin_skill_leap"):
		player.call("begin_skill_leap", dir, float(_leap["dur"]))
	return {"ok": true, "target": target, "landing": landing, "message": _announce(skill, col, "躍向目標！")}

func _finish_leap() -> void:
	var lp := _leap
	_leap = {}
	var skill: Dictionary = lp["skill"]
	player.call("teleport_to", lp["to"])
	var r := float(skill.get("radius_px", 84.0))
	var landed := hit_all(enemies_in_circle(player.global_position, r), float(skill["damage_mult"]), int(skill.get("hits", 1)), {}, player.global_position, 300.0)
	var art := play_art(str(skill["id"]), "once", player.global_position, {"size": r})
	flash_ring(player.global_position, r, lp["col"], 0.35, _strength(art))
	_pose(lp["dir"], 1.4)
	if player.has_method("end_skill_leap"):
		player.call("end_skill_leap")
	motion.emit("hit")
	motion.emit("end")
	player.emit_signal("status_message", "【%s】重擊命中 %d 次！" % [str(skill.get("name", "")), landed])

# ---------------------------------------------------------------------------------------------
# Ninja W: shadow partner buff
# ---------------------------------------------------------------------------------------------

func _cast_shadow(skill: Dictionary, col: Color) -> Dictionary:
	var dur := float(skill.get("duration_sec", 300.0))
	var refreshed := shadow_left > 0.0
	shadow_left = dur
	if not refreshed:
		shadow_age = 0.0
	shadow_ratio = SkillDataScript.get_mech_float(skill, "shadow_damage_ratio", 0.5)
	shadow_skill_id = str(skill.get("id", ""))
	var raw_sync: Variant = SkillDataScript.get_mech(skill, "sync_slots", ["basic", "Q"])
	shadow_sync_slots.clear()
	if raw_sync is Array:
		for v: Variant in (raw_sync as Array):
			shadow_sync_slots.append(str(v).to_upper())
	shadow_clip = str(SkillDataScript.get_mech(skill, "shadow_clip", ""))
	shadow_clip_frames = SkillDataScript.get_mech(skill, "shadow_clip_frames", [])
	shadow_clip_sec = SkillDataScript.get_mech_float(skill, "shadow_clip_sec", 0.0)
	_start_ninja(skill, null, player.call("_facing_vector"))
	_ninja_frame(0.0)
	var verb := "重新整理" if refreshed else "召喚"
	return {"ok": true, "message": _announce(skill, col, "%s影子分身（%d 秒，%d%% 傷害協同普攻與 Q）" % [verb, int(dur), int(round(shadow_ratio * 100.0))])}

# ---------------------------------------------------------------------------------------------
# Ninja E / Mage Q: one-bounce chains
# ---------------------------------------------------------------------------------------------

func _cast_chain(skill: Dictionary, aim_world: Vector2, col: Color, instant: bool) -> Dictionary:
	var first := pick_target(aim_world, float(skill.get("range_px", 260.0)))
	if first == null:
		return _no_target(skill)
	var dir := (first.global_position - player.global_position).normalized()
	_pose(dir, 1.3)
	var state := {"hit_ids": [], "bounces_left": int(skill.get("chain_max_bounces", 1))}
	if instant:
		_chain_hit(first, first.global_position, skill, col, state, player.global_position, true)
	else:
		spawn_effect("projectile", player.global_position + Vector2(0, -14), {
			"color": col,
			"speed": SkillDataScript.rt_float("projectile_speed_px_s", 560.0),
			"target_ref": weakref(first),
			"target_point": first.global_position,
			"vfx_id": str(skill["id"]),
			"on_arrive": _chain_hit.bind(skill, col, state, player.global_position, false),
		})
	return {"ok": true, "target": first, "chain_state": state, "message": _announce(skill, col, "出手！")}

func _chain_hit(target: Node2D, pos: Vector2, skill: Dictionary, col: Color, state: Dictionary, from: Vector2, instant: bool) -> void:
	if not is_instance_valid(player):
		return
	var ids: Array = state["hit_ids"]
	var src := pos
	if is_valid_enemy(target) and not ids.has(target.get_instance_id()):
		ids.append(target.get_instance_id())
		src = target.global_position
		if instant:
			if _span_art(str(skill["id"]), "once", from, src) == null:
				flash_line(from + Vector2(0, -12), src + Vector2(0, -12), col, 6.0)
		hit(target, float(skill["damage_mult"]), {}, (src - from).normalized(), 160.0)
	var max_targets := int(SkillDataScript.get_mech_float(skill, "max_distinct_targets", 2.0))
	if int(state["bounces_left"]) <= 0 or ids.size() >= max_targets or ids.is_empty():
		return
	state["bounces_left"] = int(state["bounces_left"]) - 1
	var radius := float(skill.get("chain_radius_px", 150.0))
	var next: Node2D = null
	var best := radius + ENEMY_BODY_RADIUS
	for e: Node2D in get_enemies():
		if ids.has(e.get_instance_id()):
			continue
		var d := src.distance_to(e.global_position)
		if d <= best:
			best = d
			next = e
	if next == null:
		return
	if instant:
		_chain_hit(next, next.global_position, skill, col, state, src, true)
	else:
		spawn_effect("projectile", src + Vector2(0, -14), {
			"color": col,
			"speed": SkillDataScript.rt_float("projectile_speed_px_s", 560.0),
			"target_ref": weakref(next),
			"target_point": next.global_position,
			"vfx_id": str(skill["id"]),
			"on_arrive": _chain_hit.bind(skill, col, state, src, false),
		})

# ---------------------------------------------------------------------------------------------
# Ninja R: blink strike (always crits). The blink is instant, the hit follows at hit_times_sec[0].
# ---------------------------------------------------------------------------------------------

func _cast_blink(skill: Dictionary, aim_world: Vector2, col: Color) -> Dictionary:
	var target := pick_target(aim_world, float(skill.range_px) - ENEMY_BODY_RADIUS)
	if not _attackable(target):
		return _no_target(skill)
	var landing := _blink_spot(target)
	if landing == Vector2.INF:
		return {"ok": false, "reason": "no_landing", "message": "【閃現打擊】目標附近無法站立"}
	_start_ninja(skill, target, aim_direction(target.global_position))
	_combo.landing = _combo.times.back()
	_combo.last_pos = target.global_position
	player.call("teleport_to", landing)
	_ninja_frame(0.0)
	return {"ok": true, "target": target, "message": _announce(skill, col, "！")}

func _blink_spot(target: Node2D) -> Vector2:
	var offset := SkillDataScript.rt_float("blink_offset_px", 26.0)
	var back := -aim_direction(target.global_position)
	for i in 8:
		var pos := target.global_position + back.rotated(i * PI / 4) * offset
		if body_fits(pos):
			return pos
	return Vector2.INF

func _follow_blink(cb: Dictionary) -> void:
	var target := _combo_target()
	if target == null:
		_finish_blink(cb, minf(cb.clock.t, cb.landing))
		return
	cb.last_pos = target.global_position
	var spot := _blink_spot(target)
	if spot != Vector2.INF:
		player.global_position = spot
		cb.dir = aim_direction(target.global_position)

func _finish_blink(cb: Dictionary, at: float) -> void:
	cb.landed = true
	cb.next = cb.events.size()
	cb.landing = at
	cb.recover_sec = at + float(cb.skill.mechanics.brace_sec)
	cb.root_sec = cb.recover_sec

func _clear_transfer(from: Vector2, to: Vector2) -> bool:
	var query := PhysicsRayQueryParameters2D.create(from, to, (player as CollisionObject2D).collision_mask, [(player as CollisionObject2D).get_rid()])
	if not player.get_world_2d().direct_space_state.intersect_ray(query).is_empty():
		return false
	var steps := ceili(from.distance_to(to) / maxf(0.5, SkillDataScript.rt_float("motion.dash_probe_step_px", 2.0)))
	for i in range(1, steps):
		if not is_walkable_point(from.lerp(to, float(i) / steps)):
			return false
	return true

func _transfer_target(from: Vector2, radius: float) -> Node2D:
	var best: Node2D
	var lowest := INF
	var nearest := INF
	for enemy in get_enemies():
		var distance := from.distance_to(enemy.global_position)
		if distance > radius or not _attackable(enemy):
			continue
		var hp_ratio := float(enemy.get("hp")) / maxf(1, float(enemy.get("max_hp"))) if "max_hp" in enemy else 1.0
		if hp_ratio > lowest or (hp_ratio == lowest and distance >= nearest):
			continue
		if _clear_transfer(from, enemy.global_position) and _blink_spot(enemy) != Vector2.INF:
			best = enemy
			lowest = hp_ratio
			nearest = distance
	return best

func _land_blink(event: Dictionary) -> void:
	var cb := _combo
	var target := _combo_target()
	var final: bool = event.index == cb.times.size() - 1
	if target == null:
		_finish_blink(cb, event.t)
		return
	var pos := target.global_position
	_deal_ninja(target, event, cb.skill.mechanics.finisher_mult if final else cb.skill.damage_mult)
	if not is_same(cb, _combo):
		return
	if final:
		_finish_blink(cb, event.t)
	elif not is_instance_valid(target) or not is_valid_enemy(target):
		var next := _transfer_target(pos, cb.skill.mechanics.transfer_radius_px)
		if next == null:
			_finish_blink(cb, event.t)
			return
		cb.target = weakref(next)
		ninja_fx.transfer(pos, next.global_position)
		_follow_blink(cb)

# ---------------------------------------------------------------------------------------------
# Lancer W: auto-charged single strike (always crits, interrupt refunds)
# ---------------------------------------------------------------------------------------------

func _cast_charge(skill: Dictionary, aim_world: Vector2, col: Color) -> Dictionary:
	var target := pick_target(aim_world, float(skill.get("range_px", 150.0)))
	if target == null:
		return _no_target(skill)
	var dir := (target.global_position - player.global_position).normalized()
	var polished := _lancer_polish(skill, [_clip_dir(dir)])
	_charge = {"skill": skill, "target": weakref(target), "dir": dir, "t": 0.0, "col": col, "polished": polished}
	caster.call("begin_busy", str(skill["id"]), "charging")
	if player.has_method("_face_dir"):
		player.call("_face_dir", dir)
	var charge_sec := maxf(0.1, float(skill.get("charge_sec", 1.0)))
	if polished:
		# DEC-347: the gold glow gathers on the body for the charge, then bursts toward the target.
		_charge["layers"] = _play_clip_layers(str(skill["id"]), _clip_dir(dir), true, true)
		_play_body_clip(skill, dir)
	else:
		var art := play_art(str(skill["id"]), "charge", player.global_position + Vector2(0, -18), {"fit": charge_sec})
		_charge["layers"] = [art]
		if art == null:
			flash_ring(player.global_position, 30.0, col, charge_sec)
	player.call("_float_message", "%s 集氣…" % str(skill.get("name", "")), col, 16)
	return {"ok": true, "deferred_commit": true, "target": target, "message": "【%s】集氣中（%.1f 秒，期間無法移動）" % [str(skill.get("name", "")), float(skill.get("charge_sec", 1.0))]}

func _release_charge() -> void:
	var ch := _charge
	_charge = {}
	caster.call("end_busy")
	var skill: Dictionary = ch["skill"]
	caster.call("commit_cast", skill)
	var rng := float(skill.get("range_px", 150.0))
	var tgt: Variant = (ch["target"] as WeakRef).get_ref()
	var target: Node2D = tgt as Node2D if is_valid_enemy(tgt) and player.global_position.distance_to((tgt as Node2D).global_position) <= rng + ENEMY_BODY_RADIUS else null
	if target == null:
		target = pick_target(player.global_position + (ch["dir"] as Vector2) * rng, rng)
	var col: Color = ch["col"]
	var polished := bool(ch["polished"])
	if target == null:
		player.emit_signal("status_message", "【%s】揮空了！" % str(skill.get("name", "")))
		if not polished:
			_pose(ch["dir"], 1.3)
		return
	var dir := (target.global_position - player.global_position).normalized()
	var hit_pos := target.global_position
	var res := hit(target, float(skill["damage_mult"]), {"guaranteed_crit": bool(skill.get("guaranteed_crit", true))}, dir, 300.0)
	var landed := _landed(res)
	if landed:
		motion.emit("hit")
	if polished:
		if landed:
			_pin_on((ch["layers"] as Array).back(), hit_pos)
			_play_hit_art(str(skill["id"]), hit_pos)
	else:
		if _span_art(str(skill["id"]), "strike", player.global_position, hit_pos) == null:
			flash_line(player.global_position + Vector2(0, -12), hit_pos + Vector2(0, -12), col, 12.0, 0.22)
		_pose(dir, 1.4)
	player.call("_float_message", "%s!" % str(skill.get("name", "")), col, 18)
	player.emit_signal("status_message", "【%s】造成 %d 點傷害！" % [str(skill.get("name", "")), int(res.get("total_damage", 0))])

# ---------------------------------------------------------------------------------------------
# Lancer E: homing tornado
# ---------------------------------------------------------------------------------------------

## The tornado rises at mechanics.hit_times_sec[0] of the cast (DEC-347). The polished look (body
## clip, afterimages, wind column, a hit flash per enemy and tick) or the old one is chosen once at
## the cast and kept by every tick.
func _cast_tornado(skill: Dictionary, aim_world: Vector2, col: Color) -> Dictionary:
	var dir := aim_direction(aim_world)
	var polished := _lancer_polish(skill, [_clip_dir(dir)])
	_begin_combo(skill, null, dir, _raise_tornado)
	_combo["art"] = polished
	_combo["col"] = col
	if polished:
		_play_ghost(str(skill["id"]), _clip_dir(dir))
		_play_body_clip(skill, dir)
	else:
		_pose(dir, 1.2)
	var interval := float(skill.get("tick_interval_sec", 0.5))
	return {"ok": true, "message": _announce(skill, col, "（%d 秒、每 %.1f 秒結算一次）" % [int(round(_tornado_ticks(skill) * interval)), interval])}

static func _tornado_ticks(skill: Dictionary) -> int:
	var ticks := int(SkillDataScript.get_mech_float(skill, "total_ticks", 0.0))
	return ticks if ticks > 0 else maxi(1, int(round(float(skill.get("duration_sec", 10.0)) / float(skill.get("tick_interval_sec", 0.5)))))

func _raise_tornado(_index: int) -> void:
	var skill: Dictionary = _combo["skill"]
	var sid := str(skill["id"])
	var dir: Vector2 = _combo["dir"]
	var polished := bool(_combo["art"])
	var fx := spawn_effect("tornado", player.global_position + dir * 36.0, {
		"color": _combo["col"],
		"radius": SkillDataScript.get_mech_float(skill, "damage_radius_px", float(skill.get("radius_px", 64.0))),
		"seek_radius": SkillDataScript.get_mech_float(skill, "seek_radius_px", float(skill.get("range_px", 300.0))),
		"speed": SkillDataScript.rt_float("tornado_move_speed_px_s", 150.0),
		"interval": float(skill.get("tick_interval_sec", 0.5)),
		"ticks": _tornado_ticks(skill),
		"on_tick": _tornado_tick.bind(skill, polished),
	})
	var r := float(fx.get("radius"))
	var arts: Array = []
	if polished:
		# The column is drawn like a body standing in it, so it is centred where a body centre would be.
		var centre := (player.get("_sprite") as Node2D).position
		arts.append(play_body_art(sid, "back", "back_" + _clip_dir(dir), fx.position + centre, {"follow": fx, "offset": centre, "loop": true}))
	else:
		arts.append(play_art(sid, "once", fx.position, {"size": r, "follow": fx}))
		arts.append(play_art(sid, "loop", fx.position, {"size": r, "follow": fx, "loop": true}))
	fx.set("strength", _strength(arts.back()))
	_tornadoes = _tornadoes.filter(func(t: Array) -> bool: return is_instance_valid(t[0]))
	_tornadoes.append([fx] + arts)

## Ends every tornado of this caster now, with its art: no more seeking, hits or hit flashes.
func _stop_tornadoes() -> void:
	for t: Array in _tornadoes:
		if is_instance_valid(t[0]):
			t[0].call("_finish")
		for art: Variant in t.slice(1):
			if is_instance_valid(art):
				(art as Node).queue_free()
	_tornadoes.clear()

func _tornado_tick(pos: Vector2, skill: Dictionary, polished: bool) -> void:
	if not is_instance_valid(player):
		return
	var r := SkillDataScript.get_mech_float(skill, "damage_radius_px", float(skill.get("radius_px", 64.0)))
	var mult := float(skill.get("dot_mult_per_tick", 0.0))
	if mult <= 0.0:
		mult = float(skill.get("damage_mult", 0.5))
	for e: Node2D in enemies_in_circle(pos, r):
		var away := e.global_position - pos
		if _landed(hit(e, mult, {}, away.normalized() if away.length() > 1.0 else Vector2.ZERO, 90.0)) and polished:
			_play_hit_art(str(skill["id"]), e.global_position)

# ---------------------------------------------------------------------------------------------
# Lancer R: toggled thrusts (cooldown starts when they stop)
# ---------------------------------------------------------------------------------------------

## One press starts the rounds and a second press of the key stops them (DEC-347). Auto-battle
## casts with `automatic` and keeps the old hold: the rounds stop when it lets go of the key.
## Either way the first stab always lands before a stop.
## Every round of tick_interval_sec stabs once, mechanics.hit_times_sec[0] into the round (DEC-347).
## The aim may turn between rounds, so the polished look needs its art in all four directions; it
## is chosen once at the cast and kept by every round.
func _cast_channel(skill: Dictionary, aim_world: Vector2, col: Color, automatic: bool) -> Dictionary:
	var dir := aim_direction(aim_world)
	_channel = {"skill": skill, "dir": dir, "t": 0.0, "timer": 0.0, "struck": false, "col": col, "stabs": 0, "rounds": 0,
		"polished": _lancer_polish(skill, ["e", "w", "n", "s"]), "layers": [], "automatic": automatic}
	caster.call("begin_busy", str(skill["id"]), "channeling")
	_begin_round()
	var detail := "自動刺擊" if automatic else "再次按 %s 停止" % str(skill.get("slot", "R"))
	return {"ok": true, "message": _announce(skill, col, detail)}

## A second press of the key that started the toggled thrusts stops them.
func request_channel_stop(slot: String) -> bool:
	if _channel.is_empty() or _channel.has("spin") or bool(_channel["automatic"]) or get_channel_slot() != slot:
		return false
	_channel["released"] = true
	return true

static func _round_hit_sec(skill: Dictionary) -> float:
	var times: Array = SkillDataScript.get_mech(skill, "hit_times_sec", [0.0])
	return clampf(float(times[0]) if not times.is_empty() else 0.0, 0.0, float(skill.get("tick_interval_sec", 0.18)))

func _begin_round() -> void:
	var skill: Dictionary = _channel["skill"]
	if player.has_method("get_skill_aim_point"):
		var aim: Vector2 = player.call("get_skill_aim_point")
		if aim != Vector2.INF:
			_channel["dir"] = aim_direction(aim)
	_channel["rounds"] = int(_channel["rounds"]) + 1
	if bool(_channel["polished"]):
		var dir: Vector2 = _channel["dir"]
		var into := float(_channel["timer"])
		_channel["layers"] = _play_clip_layers(str(skill["id"]), _clip_dir(dir), true, true, into)
		# DEC-361: every second round stabs with the other pose, when the skill has one.
		var alt := int(_channel["rounds"]) % 2 == 0 and not (SkillDataScript.get_mech(skill, "body_clip_frames_alt", []) as Array).is_empty()
		_play_body_clip(skill, dir, into, "body_clip_frames_alt" if alt else "body_clip_frames")

func _channel_stab() -> void:
	var skill: Dictionary = _channel["skill"]
	var dir: Vector2 = _channel["dir"]
	var length := SkillDataScript.get_mech_float(skill, "length_px", float(skill.get("range_px", 120.0)))
	var width := float(skill.get("radius_px", 24.0)) * 2.0
	var origin := player.global_position
	var polished := bool(_channel["polished"])
	_strike_line(skill, origin, dir, length, width, 120.0, {}, polished, (_channel["layers"] as Array).back() if polished else null)
	if _channel.is_empty(): # a kill that changed the scene ended the hold
		return
	if not polished:
		if play_art(str(skill["id"]), "loop", origin + Vector2(0, -12), {"size": length, "dir": dir}) == null:
			flash_line(origin + Vector2(0, -12), origin + Vector2(0, -12) + dir * length, _channel["col"], 7.0, 0.12)
		_pose(dir, 2.0)
	_channel["stabs"] = int(_channel["stabs"]) + 1

func stop_channel(reason: String = "release") -> void:
	if _channel.is_empty():
		return
	var skill: Dictionary = _channel["skill"]
	if _channel.has("spin"):
		_stop_spin(reason)
		return
	var stabs := int(_channel["stabs"])
	if bool(_channel["polished"]):
		_stop_body_clip(_channel["layers"]) # the streaks and the body stop with the key
	_channel = {}
	motion.emit("end")
	caster.call("end_busy")
	caster.call("resolve_pending", skill, "release")
	if reason == "release" or reason == "max":
		player.emit_signal("status_message", "【%s】結束，共刺擊 %d 次" % [str(skill.get("name", "")), stabs])

# ---------------------------------------------------------------------------------------------
# Warrior W: max_channel_sec counts only the active spin, after wind-up.
# ---------------------------------------------------------------------------------------------

func request_spin_stop() -> bool:
	if not _channel.has("spin") or _channel["automatic"]:
		return false
	_channel["released"] = true
	return true

func _cast_spin(skill: Dictionary, col: Color, automatic: bool) -> Dictionary:
	if is_leaping(): # the leap moves the player and ends in its own hit
		return {"ok": false, "reason": "leaping", "message": "【%s】落地後才能施放" % str(skill.get("name", ""))}
	var v: Vector2 = player.call("_facing_vector")
	var sid := str(skill["id"])
	var r := float(skill.get("radius_px", 108.0))
	var lap := maxf(0.08, float(skill.get("tick_interval_sec", 0.48)))
	var body_offset: Vector2 = (player.get("_sprite") as Node2D).position if player.get("_sprite") is Node2D else Vector2.ZERO
	var gold_spin := SkillVfxScript.has_entry(sid, "gold_back") and SkillVfxScript.has_entry(sid, "gold_front") and bool(player.call("has_skill_clip", "whirl12", "0"))
	var spin_arts: Array[Node2D] = []
	for layer: String in ["spin_back", "spin_front"]:
		var art := play_art(sid, layer, player.global_position, {"follow": player, "loop": true})
		if art != null:
			art.call("show_frame", -1)
			spin_arts.append(art)
	var gold_arts: Array[Node2D] = []
	if gold_spin:
		for layer: String in ["gold_back", "gold_front"]:
			var art := play_body_art(sid, layer, layer, player.global_position + body_offset, {"follow": player, "offset": body_offset, "loop": true})
			if art != null:
				art.call("show_frame", -1)
				gold_arts.append(art)
	var hint := spawn_effect("strike", player.global_position, {
		"color": col, "radius": r, "delay": SkillDataScript.get_mech_float(skill, "windup_sec", 0.18), "flash_shape": "ring", "follow_ref": weakref(player),
		"strength": _strength(null if spin_arts.is_empty() and gold_arts.is_empty() else (spin_arts[0] if not spin_arts.is_empty() else gold_arts[0])),
	})
	_drop_spin_end()
	_channel = {
		"skill": skill, "spin": true, "gold_spin": gold_spin, "automatic": automatic, "t": 0.0, "end": -1.0, "released": false,
		"windup": SkillDataScript.get_mech_float(skill, "windup_sec", 0.18), "lap_sec": lap,
		"start": posmod(roundi((rad_to_deg(v.angle()) - 90.0) / 45.0), 8), # clockwise index in SPIN_DIRS
		"start12": posmod(roundi((rad_to_deg(v.angle()) - 90.0) / 30.0), 12),
		"last_gold_frame": 0,
		"attack": player.call("snapshot_attack"), # the whole spin uses the stats of the key press
		"lap": 0, "lap_hits": {}, "landed": 0, "spin_arts": spin_arts, "gold_arts": gold_arts, "hint": hint,
	}
	caster.call("begin_busy", sid, "channeling")
	if player.has_method("begin_skill_spin"):
		player.call("begin_skill_spin")
	var detail := "自動旋轉" if automatic else "再次按 W 可提前停止"
	return {"ok": true, "message": _announce(skill, col, detail)}

func _tick_spin(delta: float) -> void:
	var ch := _channel
	var windup := float(ch["windup"])
	var lap_sec := float(ch["lap_sec"])
	var longest := windup + float(ch["skill"]["max_channel_sec"])
	var from := float(ch["t"])
	if bool(ch["released"]) and float(ch["end"]) < 0.0:
		# Finish the turn to the next of the 8 directions, but at least one full lap.
		var step := lap_sec / SPIN_DIRS.size()
		ch["end"] = windup + maxf(lap_sec, ceilf((from - windup) / step - TIME_EPS) * step)
	var end := minf(float(ch["end"]), longest) if float(ch["end"]) >= 0.0 else longest
	var to := minf(from + delta, end)
	ch["t"] = to
	var s := maxf(0.0, from - windup)
	var s_end := to - windup
	while s < s_end - 0.000001:
		if s >= (int(ch["lap"]) + 1) * lap_sec - 0.000001:
			ch["lap"] = int(ch["lap"]) + 1
			(ch["lap_hits"] as Dictionary).clear()
		var lap_start := int(ch["lap"]) * lap_sec
		var upto := minf(s_end, lap_start + lap_sec)
		_spin_hits(ch, (s - lap_start) / lap_sec * 360.0, (upto - lap_start) / lap_sec * 360.0)
		if _channel != ch: # a hit ended the spin (a kill that changed scene or reset the player)
			return
		s = upto
	if s_end > -TIME_EPS:
		var step := int(maxf(0.0, s_end) / lap_sec * SPIN_DIRS.size() + 0.001)
		var dir := (int(ch["start"]) + step) % SPIN_DIRS.size()
		_show_spin_art(ch["spin_arts"], SPIN_ART_START + dir * 2 + step if step < 2 else SPIN_ART_LOOP + dir)
		if bool(ch.get("gold_spin", false)):
			var step12 := int(maxf(0.0, s_end) / lap_sec * 12.0 + 0.001)
			var gframe := (int(ch["start12"]) + step12) % 24
			ch["last_gold_frame"] = gframe
			_show_spin_art(ch["gold_arts"], gframe)
	if from + delta >= end - TIME_EPS:
		_spin_overshoot = maxf(0.0, from + delta - end)
		stop_channel("release" if bool(ch["released"]) else "max")

static func _show_spin_art(arts: Array, frame: int) -> void:
	for art: Variant in arts:
		if is_instance_valid(art):
			art.call("show_frame", frame)

static func _free_spin_art(arts: Array) -> void:
	for art: Variant in arts:
		if is_instance_valid(art):
			(art as Node).queue_free()
	arts.clear()

func _tick_spin_end(delta: float) -> void:
	_spin_end["t"] = float(_spin_end["t"]) + delta
	if float(_spin_end["t"]) >= float(_spin_end["dur"]) - TIME_EPS:
		_drop_spin_end()
	else:
		_show_spin_tail()

## The whirlwind VFX dies down at the end of recovery.
func _show_spin_tail() -> void:
	var k := int(float(_spin_end["t"]) / SPIN_TAIL_FRAME_SEC + 0.001)
	_show_spin_art(_spin_end["spin_arts"], SPIN_ART_TAIL + SPIN_DIRS.find(str(_spin_end["dir"])) * 2 + k if k < 2 else -1)
	if bool(_spin_end.get("gold_spin", false)):
		_show_spin_art(_spin_end["gold_arts"], int(_spin_end.get("last_gold_frame", 0)) if k < 1 else -1)

func _drop_spin_end() -> void:
	if not _spin_end.is_empty():
		_free_spin_art(_spin_end["spin_arts"])
		_free_spin_art(_spin_end["gold_arts"])
	_spin_end = {}

## Hits every enemy the sword passed while turning from `a0` to `a1` degrees of this lap. The drawn
## frame covers 22.5 degrees on both sides of its direction, so the lap starts half a frame early.
func _spin_hits(ch: Dictionary, a0: float, a1: float) -> void:
	var skill: Dictionary = ch["skill"]
	var first := int(ch["lap"]) == 0
	var mult := float(skill["damage_mult"])
	var force := SkillDataScript.get_mech_float(skill, "knockback_px", 320.0)
	if not first:
		mult = SkillDataScript.get_mech_float(skill, "repeat_damage_mult", mult)
		force = SkillDataScript.get_mech_float(skill, "repeat_knockback_px", force)
	var done: Dictionary = ch["lap_hits"]
	var origin := player.global_position
	for e: Node2D in enemies_in_circle(origin, float(skill.get("radius_px", 108.0))):
		var id := e.get_instance_id()
		if done.has(id) or not is_valid_enemy(e):
			continue
		var to_e := e.global_position - origin
		var at := fposmod(rad_to_deg(to_e.angle()) - 90.0 - int(ch["start"]) * 45.0 + 22.5, 360.0) if to_e.length() > 1.0 else 0.0
		# One drawn frame of slack catches an enemy that slipped past the sword between two steps.
		if at > a1 or at < a0 - 45.0:
			continue
		done[id] = true # before the damage, so one lap can never count twice
		if _landed(hit(e, mult, ch["attack"], to_e.normalized() if to_e.length() > 1.0 else Vector2.ZERO, force)):
			ch["landed"] = int(ch["landed"]) + 1
		if _channel != ch:
			return

func _stop_spin(reason: String) -> void:
	var ch := _channel
	var skill: Dictionary = ch["skill"]
	_channel = {}
	if is_instance_valid(ch["hint"]):
		(ch["hint"] as Node).queue_free()
	caster.call("end_busy")
	caster.call("resolve_pending", skill, "release")
	if reason == "release" or reason == "max":
		_spin_end = {
			"t": _spin_overshoot,
			"dur": SkillDataScript.get_mech_float(skill, "recover_sec", 0.22),
			"dir": _spin_dir(ch),
			"skill": skill,
			"spin_arts": ch["spin_arts"],
			"gold_arts": ch["gold_arts"],
			"gold_spin": bool(ch.get("gold_spin", false)),
			"last_gold_frame": int(ch.get("last_gold_frame", 0)),
		}
		_show_spin_tail()
		player.emit_signal("status_message", "【%s】結束，命中 %d 次" % [str(skill.get("name", "")), int(ch["landed"])])
		return
	_free_spin_art(ch["spin_arts"])
	_free_spin_art(ch["gold_arts"])
	if is_instance_valid(player):
		player.emit_signal("status_message", "【%s】被中斷" % str(skill.get("name", "")))

static func _spin_dir(ch: Dictionary) -> String:
	var turned := maxf(0.0, float(ch["t"]) - float(ch["windup"])) / float(ch["lap_sec"]) * SPIN_DIRS.size()
	return SPIN_DIRS[(int(ch["start"]) + int(turned + 0.001)) % SPIN_DIRS.size()]

## What the body shows during a spin ({} = no spin): phase "ready" | "spin" | "end", the direction,
## progress 0..1 of the phase and the skill's body clip.
func get_spin_pose() -> Dictionary:
	if _channel.has("spin"):
		var t := float(_channel["t"])
		var windup := float(_channel["windup"])
		var clip := str(SkillDataScript.get_mech(_channel["skill"], "body_clip", ""))
		if t < windup - TIME_EPS:
			return {"phase": "ready", "dir": _spin_dir(_channel), "k": t / windup, "clip": clip}
		var out := {"phase": "spin", "dir": _spin_dir(_channel), "k": 0.0, "clip": clip}
		if bool(_channel.get("gold_spin", false)):
			var step12 := int(maxf(0.0, t - windup) / float(_channel["lap_sec"]) * 12.0 + 0.001)
			out["idx12"] = (int(_channel["start12"]) + step12) % 12
		return out
	if not _spin_end.is_empty():
		return {"phase": "end", "dir": _spin_end["dir"], "k": clampf(float(_spin_end["t"]) / maxf(0.01, float(_spin_end["dur"])), 0.0, 1.0),
			"clip": str(SkillDataScript.get_mech(_spin_end["skill"], "body_clip", ""))}
	return {}

## Skill of the running hold ({} = none).
func get_channel_skill() -> Dictionary:
	return _channel.get("skill", {})

# ---------------------------------------------------------------------------------------------
# Mechanist: ranged shots, grenade, summons, barrage
# ---------------------------------------------------------------------------------------------

func _cast_ranged(skill: Dictionary, aim_world: Vector2, col: Color) -> Dictionary:
	var target := pick_target(aim_world, float(skill.get("range_px", 280.0)))
	if target == null:
		return _no_target(skill)
	var dir := (target.global_position - player.global_position).normalized()
	var shots := maxi(1, int(skill.get("hits", 1)))
	for i in range(shots):
		var side := dir.orthogonal() * (float(i) - float(shots - 1) * 0.5) * 10.0
		spawn_effect("projectile", player.global_position + Vector2(0, -14) + side, {
			"vfx_id": str(skill["id"]),
			"color": col,
			"speed": SkillDataScript.rt_float("projectile_speed_px_s", 560.0),
			"target_ref": weakref(target),
			"target_point": target.global_position,
			"on_arrive": _projectile_hit.bind(float(skill["damage_mult"])),
		})
	_pose(dir, 1.25)
	return {"ok": true, "target": target, "message": _announce(skill, col, "射擊！")}

func _projectile_hit(target: Node2D, _pos: Vector2, mult: float) -> void:
	if is_instance_valid(player) and is_valid_enemy(target):
		hit(target, mult, {}, Vector2.ZERO, 160.0)

func _cast_lob(skill: Dictionary, aim_world: Vector2, col: Color) -> Dictionary:
	var point := clamp_point(aim_world, float(skill.get("range_px", 240.0)))
	var radius := SkillDataScript.get_mech_float(skill, "explosion_radius_px", float(skill.get("radius_px", 88.0)))
	spawn_effect("projectile", player.global_position + Vector2(0, -14), {
		"color": col,
		"radius": radius,
		"vfx_id": str(skill["id"]),
		"lob_time": maxf(0.05, SkillDataScript.rt_float("lob_flight_sec", 0.45)),
		"target_point": point,
		"on_arrive": _explode.bind(skill, radius, float(skill["damage_mult"]), col),
	})
	_pose(aim_direction(point), 1.25)
	return {"ok": true, "point": point, "message": _announce(skill, col, "投擲！")}

func _explode(_tgt: Node2D, pos: Vector2, skill: Dictionary, radius: float, mult: float, col: Color) -> void:
	if not is_instance_valid(player):
		return
	hit_all(enemies_in_circle(pos, radius), mult, int(skill.get("hits", 1)), {}, pos, 280.0)
	var art := play_art(str(skill["id"]), "impact", pos, {"size": radius})
	flash_ring(pos, radius, col, 0.3, _strength(art))

func _cast_summon(skill: Dictionary, col: Color) -> Dictionary:
	var sid := str(skill["id"])
	var kind := str(SUMMON_KINDS.get(sid, "mechanist_bot"))
	var count := maxi(1, int(skill.get("summon_count", 1)))
	var stats: Dictionary = (player.call("get_combat_stats") as Dictionary).duplicate()
	var atk_ratio := float(skill.get("summon_atk_ratio", 0.5))
	var hp_ratio := float(skill.get("summon_hp_ratio", 0.5))
	var owner_max_hp := int(stats.get("max_hp", player.get("max_hp")))
	stats["attack"] = maxi(1, int(floor(float(stats.get("attack", 1)) * atk_ratio)))
	stats["max_hp"] = maxi(1, int(floor(float(owner_max_hp) * hp_ratio)))
	var parent := _effect_parent()
	if not is_instance_valid(parent):
		return {"ok": false, "reason": "no_world", "message": "目前無法召喚"}
	var facing: Vector2 = player.call("_facing_vector")
	var ahead := SkillDataScript.get_mech_float(skill, "summon_offset_px", 0.0)
	var refs: Array = []
	var taken: Array[int] = []
	var cap := int(SkillDataScript.get_mech_float(skill, "max_alive", 0.0))
	if cap > 0: # the pack grows cast by cast: keep the living ones, fill up to the cap
		for s: Node in get_summons(sid):
			if not bool(s.call("is_dead")):
				refs.append(weakref(s))
				taken.append(int(s.get("pack_slot")))
		count = mini(count, cap - refs.size())
		if count <= 0:
			return {"ok": false, "reason": "summon_cap", "message": "【%s】已達上限 %d 隻" % [str(skill.get("name", "")), cap]}
	for i in range(count):
		var ang := PI * 0.5 + (float(i) - float(count - 1) * 0.5) * 1.3 + PI
		var pos := player.global_position + Vector2.RIGHT.rotated(ang) * 40.0
		if ahead > 0.0: # beside the caster, the way it faces
			ang = facing.angle() + (float(i) - float(count - 1) * 0.5) * 1.3
			pos = player.global_position + Vector2.RIGHT.rotated(ang) * ahead
		if not is_walkable_point(pos):
			pos = player.global_position
		var s := Node2D.new()
		s.set_script(SUMMON_SCRIPTS.get(kind, SkillSummonScript))
		s.call("setup", player, kind, sid, stats, int(player.get("level")), pos, ang)
		if cap > 0:
			var slot := 0
			while taken.has(slot):
				slot += 1
			taken.append(slot)
			s.set("pack_slot", slot)
		parent.add_child(s)
		s.tree_exited.connect(_on_summon_exited.bind(sid))
		refs.append(weakref(s))
		if play_art(sid, "once", pos) == null:
			flash_ring(pos, 26.0, col, 0.35)
		play_art(sid, "loop", pos, {"follow": s, "loop": true})
	_summons[sid] = refs
	_play_cast_clip(skill, facing)
	return {"ok": true, "summons": count, "message": _announce(skill, col, "召喚 %d 隻（攻擊 %d、HP %d）" % [count, int(stats["attack"]), int(stats["max_hp"])] + (("，場上 %d／%d" % [refs.size(), cap]) if cap > 0 else ""))}

func _on_summon_exited(skill_id: String) -> void:
	if not is_instance_valid(player):
		return
	if count_live_summons(skill_id) > 0:
		return
	_summons.erase(skill_id)
	var skill := SkillDataScript.get_skill(skill_id)
	if caster.call("resolve_pending", skill, "summons"):
		player.emit_signal("status_message", "【%s】的召喚物全數離場，開始冷卻 %s 秒" % [str(skill.get("name", "")), String.num(float(skill.get("cooldown_sec", 0.0)), 2).trim_suffix(".0")])

func dismiss_all_summons() -> void:
	for sid: Variant in _summons.keys():
		for s: Node in get_summons(str(sid)):
			if s.has_method("die"):
				s.call("die")

func _cast_barrage(skill: Dictionary, aim_world: Vector2, col: Color) -> Dictionary:
	var point := clamp_point(aim_world, float(skill.get("range_px", 260.0)))
	var waves := maxi(1, int(SkillDataScript.get_mech_float(skill, "barrage_waves", float(skill.get("hits", 3)))))
	var per_wave := float(skill["damage_mult"])
	var total := SkillDataScript.get_mech_float(skill, "total_damage_mult", 0.0)
	if total > 0.0:
		per_wave = total / float(waves)
	var radius := float(skill.get("radius_px", 180.0))
	var fx := spawn_effect("delayed", point, {
		"color": col,
		"radius": radius,
		"delay": SkillDataScript.get_mech_float(skill, "telegraph_sec", 0.5),
		"waves": waves,
		"wave_interval": SkillDataScript.rt_float("barrage_wave_interval_sec", 0.25),
		"on_wave": _area_wave.bind(radius, per_wave, col, SkillVfxScript.has_entry(str(skill["id"]), "once")),
	})
	_attach_area_art(skill, fx)
	_pose(aim_direction(point), 1.1)
	return {"ok": true, "point": point, "effect": fx, "message": _announce(skill, col, "%.1f 秒後 %d 段轟炸！" % [float(fx.get("delay")), waves])}

## Telegraphed area art: its impact frames are pinned to the damage waves of `fx`.
func _attach_area_art(skill: Dictionary, fx: Node2D) -> void:
	var times: Array = []
	for i in range(int(fx.get("waves"))):
		times.append(float(fx.get("delay")) + float(fx.get("wave_interval")) * float(i))
	fx.set("strength", _strength(play_art(str(skill["id"]), "once", fx.position, {"size": float(fx.get("radius")), "hit_times": times})))

func _area_wave(pos: Vector2, _idx: int, radius: float, mult: float, col: Color, has_art: bool) -> void:
	if not is_instance_valid(player):
		return
	hit_all(enemies_in_circle(pos, radius), mult, 1, {}, pos, 240.0)
	if not has_art:
		flash_ring(pos, radius * 0.6, col, 0.2)

# ---------------------------------------------------------------------------------------------
# Druid: heal, invincibility, holy light
# ---------------------------------------------------------------------------------------------

func _cast_party_heal(skill: Dictionary, col: Color) -> Dictionary:
	var amount := maxi(1, int(round(float((player.call("get_combat_stats") as Dictionary).get("attack", 1)) * SkillDataScript.get_mech_float(skill, "heal_atk_ratio", 1.0))))
	var healed := 0
	var art: Node2D = null
	for ally: Node in get_party_allies(float(skill.get("radius_px", 220.0))):
		play_art(str(skill["id"]), "back", (ally as Node2D).global_position, {"follow": ally})
		art = play_art(str(skill["id"]), "once", (ally as Node2D).global_position, {"follow": ally})
		if ally.has_method("receive_skill_heal"):
			healed += int(ally.call("receive_skill_heal", amount))
		elif "hp" in ally and "max_hp" in ally:
			var before := int(ally.get("hp"))
			ally.set("hp", mini(int(ally.get("max_hp")), before + amount))
			healed += int(ally.get("hp")) - before
	flash_ring(player.global_position, float(skill.get("radius_px", 220.0)), col, 0.4, _strength(art))
	_play_cast_clip(skill, player.call("_facing_vector"))
	return {"ok": true, "healed": healed, "message": _announce(skill, col, "共回復 %d HP" % healed)}

func _cast_party_invincible(skill: Dictionary, col: Color) -> Dictionary:
	var dur := SkillDataScript.get_mech_float(skill, "invincible_sec", float(skill.get("duration_sec", 3.0)))
	var count := 0
	var art: Node2D = null
	for ally: Node in get_party_allies(float(skill.get("radius_px", 220.0))):
		if ally.has_method("grant_skill_invincible"):
			ally.call("grant_skill_invincible", dur)
			art = play_art(str(skill["id"]), "once", (ally as Node2D).global_position, {"follow": ally})
			play_art(str(skill["id"]), "loop", (ally as Node2D).global_position, {"follow": ally, "duration": dur})
			count += 1
	flash_ring(player.global_position, float(skill.get("radius_px", 220.0)), col, 0.45, _strength(art))
	if player.has_method("_celebrate"):
		player.call("_celebrate", col)
	_play_cast_clip(skill, player.call("_facing_vector"))
	return {"ok": true, "allies": count, "message": _announce(skill, col, "%d 名友軍無敵 %.0f 秒" % [count, dur])}

func _cast_blast(skill: Dictionary, aim_world: Vector2, col: Color, meteor: bool) -> Dictionary:
	var point := clamp_point(aim_world, float(skill.get("range_px", 240.0)))
	var radius := float(skill.get("radius_px", 160.0))
	var delay := SkillDataScript.rt_float("meteor_fall_sec", 0.6) if meteor else SkillDataScript.rt_float("aoe_blast_delay_sec", 0.2)
	var fx := spawn_effect("delayed", point, {
		"color": col,
		"radius": radius,
		"delay": delay,
		"waves": maxi(1, int(skill.get("hits", 1))),
		"wave_interval": 0.2,
		"on_wave": _area_wave.bind(radius, float(skill["damage_mult"]), col, SkillVfxScript.has_entry(str(skill["id"]), "once")),
	})
	_attach_area_art(skill, fx)
	play_art(str(skill["id"]), "beam", point, {"hit_times": [delay]})
	_play_cast_clip(skill, aim_direction(point))
	return {"ok": true, "point": point, "effect": fx, "message": _announce(skill, col, "降下！")}

# ---------------------------------------------------------------------------------------------
# Mage: vine hell (root + DoT on enemies inside at cast time), tri-element strike
# ---------------------------------------------------------------------------------------------

func _cast_root_zone(skill: Dictionary, aim_world: Vector2, col: Color) -> Dictionary:
	var point := clamp_point(aim_world, float(skill.get("range_px", 240.0)))
	var radius := float(skill.get("radius_px", 120.0))
	var root_sec := SkillDataScript.get_mech_float(skill, "root_sec", float(skill.get("duration_sec", 10.0)))
	# Bosses are held for a shorter time per cast (DEC-370), so recasting never keeps one rooted for good.
	var boss_root_sec := minf(root_sec, SkillDataScript.get_mech_float(skill, "boss_root_sec", root_sec))
	var boss_hit := false
	var interval := float(skill.get("tick_interval_sec", 1.0))
	var ticks := int(SkillDataScript.get_mech_float(skill, "total_ticks", float(skill.get("hits", 10))))
	var mult := float(skill.get("dot_mult_per_tick", 0.5))
	var victims := enemies_in_circle(point, radius)
	for e: Node2D in victims:
		var st := EnemyStatusScript.get_or_create(e)
		if st == null:
			continue
		var is_boss := e.is_in_group("bosses")
		boss_hit = boss_hit or is_boss
		st.call("add_root", boss_root_sec if is_boss else root_sec)
		st.call("add_dot", "vine", ticks, interval, mult, player, str(skill["id"]))
	play_art(str(skill["id"]), "once", point, {"size": radius})
	var art := play_art(str(skill["id"]), "loop", point, {"size": radius, "duration": root_sec})
	spawn_effect("zone", point, {"color": col, "radius": radius, "duration": root_sec, "strength": _strength(art)})
	flash_ring(point, radius, col, 0.35, _strength(art))
	_pose(aim_direction(point), 1.1)
	return {"ok": true, "point": point, "victims": victims, "message": _announce(skill, col, "束縛 %d 個敵人 %.0f 秒%s" % [victims.size(), root_sec, "（BOSS %.0f 秒）" % boss_root_sec if boss_hit else ""])}

func _cast_tri_element(skill: Dictionary, aim_world: Vector2, col: Color) -> Dictionary:
	var target := pick_target(aim_world, float(skill.get("range_px", 260.0)))
	if target == null:
		return _no_target(skill)
	var dir := (target.global_position - player.global_position).normalized()
	var hits := maxi(1, int(skill.get("hits", 3)))
	# damage_mult is the total opening damage, split evenly over the fire / ice / leaf strikes.
	var per_hit := float(skill["damage_mult"]) / float(hits)
	var art := _span_art(str(skill["id"]), "once", player.global_position, target.global_position)
	for i in range(hits):
		var elem_cols := [Color("#f97316"), Color("#7dd3fc"), Color("#4ade80")]
		hit(target, per_hit, {}, dir, 80.0)
		if art == null:
			flash_line(player.global_position + Vector2(0, -14), target.global_position + Vector2(0, -14), elem_cols[i % 3], 5.0, 0.16 + 0.05 * i)
		if not is_valid_enemy(target):
			break
	if is_valid_enemy(target):
		var st := EnemyStatusScript.get_or_create(target)
		if st != null:
			var mech_burn := SkillDataScript.get_mech_float(skill, "burn_sec", 5.0)
			var mech_poison := SkillDataScript.get_mech_float(skill, "poison_sec", 5.0)
			var interval := maxf(0.05, float(skill.get("tick_interval_sec", 1.0)))
			st.call("add_dot", "burn", int(round(mech_burn / interval)), interval, SkillDataScript.get_mech_float(skill, "burn_atk_ratio_per_sec", 0.5) * interval, player, str(skill["id"]))
			st.call("add_dot", "poison", int(round(mech_poison / interval)), interval, SkillDataScript.get_mech_float(skill, "poison_atk_ratio_per_sec", 0.5) * interval, player, str(skill["id"]))
			var freeze := SkillDataScript.get_mech_float(skill, "freeze_sec", 5.0)
			if target.is_in_group("bosses"):
				freeze *= SkillDataScript.rt_float("status.boss_freeze_mult", 0.5)
			st.call("add_freeze", freeze)
			_frozen_art(target, freeze)
	_pose(dir, 1.3)
	return {"ok": true, "target": target, "message": _announce(skill, col, "火・冰・葉三連擊！")}

# ---------------------------------------------------------------------------------------------
# Frame update / interruption
# ---------------------------------------------------------------------------------------------

func _update_shadow_art() -> void:
	if shadow_left > 0.0:
		if not is_instance_valid(_shadow_fx) or _shadow_fx.is_queued_for_deletion():
			_shadow_fx = play_art(shadow_skill_id, "loop", player.global_position, {"follow": player, "loop": true})
	elif is_instance_valid(_shadow_fx):
		_shadow_fx.call("release")
		_shadow_fx = null

func physics_tick(delta: float, hold_pressed: bool, move_pressed: bool = false) -> void:
	_tick_skills(delta, hold_pressed, move_pressed)
	motion.tick(delta)

func _tick_skills(delta: float, hold_pressed: bool, move_pressed: bool = false) -> void:
	_step_delta = delta
	if warrior_v2 != null:
		warrior_v2.call("physics_tick", delta, move_pressed)
	if shadow_left > 0.0:
		shadow_left = maxf(0.0, shadow_left - delta)
		shadow_age += delta
	if player.get("job_id") == "ninja":
		if not _combo.has("kind"):
			_ninja_frame(delta)
	else:
		_update_shadow_art()
	_tick_shadow_hits(delta) # first, so a blow queued in this step waits its full delay
	if _basic_hit != null:
		_basic_hit.tick(delta) # keeps counting after the hit: the body swing follows this clock
	if _body_clock != null:
		_body_clock.tick(delta)
	if not _strike.is_empty():
		_tick_strike(delta)
	if not _combo.is_empty():
		_tick_combo(delta)
	if not _leap.is_empty():
		_leap["t"] = float(_leap["t"]) + delta
		var k := clampf(float(_leap["t"]) / float(_leap["dur"]), 0.0, 1.0)
		var pos := (_leap["from"] as Vector2).lerp(_leap["to"] as Vector2, k)
		player.global_position = pos
		if k >= 1.0:
			_finish_leap()
	if not _charge.is_empty():
		_charge["t"] = float(_charge["t"]) + delta
		var sk: Dictionary = _charge["skill"]
		if float(_charge["t"]) >= float(sk.get("charge_sec", 1.0)):
			motion.emit("release")
			_release_charge()
	if not _spin_end.is_empty():
		_tick_spin_end(delta)
	if _channel.has("spin"):
		_tick_spin(delta)
		return
	if not _channel.is_empty():
		var sk2: Dictionary = _channel["skill"]
		_channel["t"] = float(_channel["t"]) + delta
		var let_go := bool(_channel.get("released", false)) or (bool(_channel["automatic"]) and not hold_pressed)
		if let_go and int(_channel["stabs"]) > 0:
			stop_channel("release")
			return
		if float(_channel["t"]) >= float(sk2.get("max_channel_sec", 5.0)):
			stop_channel("max")
			return
		_channel["timer"] = float(_channel["timer"]) + delta
		var interval := maxf(0.02, float(sk2.get("tick_interval_sec", 0.18)))
		var hit_at := _round_hit_sec(sk2)
		while not _channel.is_empty():
			if not bool(_channel["struck"]) and float(_channel["timer"]) >= hit_at - TIME_EPS:
				_channel["struck"] = true
				_channel_stab()
				if not _channel.is_empty(): # a kill that changed the scene ended it
					motion.emit("stab")
			elif float(_channel["timer"]) >= interval - TIME_EPS:
				_channel["timer"] = float(_channel["timer"]) - interval
				_channel["struck"] = false
				_begin_round() # body and art start at the round's own time, the step's overshoot included
			else:
				break

## True while the shadow buff is up and it echoes `slot` ("basic", "Q", ...).
func shadow_echoes(slot: String) -> bool:
	return shadow_left > 0.0 and shadow_sync_slots.has(slot.to_upper())

# ---------------------------------------------------------------------------------------------
# Basic-attack skills (SK-DRU-01 魔法彈 / SK-MAG-01 冰霜彈)
# ---------------------------------------------------------------------------------------------

## On-hit side effects of a basic-attack skill, called by the projectile after a landed hit.
## Returns {"frozen": bool, "freeze_sec": float}.
func apply_basic_on_hit(skill: Dictionary, enemy: Node2D) -> Dictionary:
	var out := {"frozen": false, "freeze_sec": 0.0}
	if not is_valid_enemy(enemy):
		return out
	var chance := SkillDataScript.get_mech_float(skill, "freeze_chance", 0.0)
	if chance <= 0.0:
		return out
	var roll := roll_override if roll_override >= 0.0 else randf()
	if roll >= chance:
		return out
	var sec := SkillDataScript.get_mech_float(skill, "freeze_sec", 2.0)
	if enemy.is_in_group("bosses"):
		sec *= SkillDataScript.get_mech_float(skill, "boss_freeze_mult", SkillDataScript.rt_float("status.boss_freeze_mult", 0.5))
	var st := EnemyStatusScript.get_or_create(enemy)
	if st == null or sec <= 0.0:
		return out
	st.call("add_freeze", sec)
	_frozen_art(enemy, sec)
	var w: Variant = player.get("world_ref")
	if w is Node and is_instance_valid(w) and (w as Node).has_method("spawn_floating_text"):
		(w as Node).call("spawn_floating_text", enemy.global_position + Vector2(0, -40), "冰凍", SkillDataScript.get_vfx_color(str(skill.get("id", ""))), 14)
	out["frozen"] = true
	out["freeze_sec"] = sec
	return out

## Ice ring around a frozen enemy, shared by 冰霜彈 and 三重攻擊.
func _frozen_art(enemy: Node2D, sec: float) -> void:
	play_art("SK-MAG-01", "frozen", enemy.global_position, {"follow": enemy, "duration": sec})

func get_channel_slot() -> String:
	return str((_channel.get("skill", {}) as Dictionary).get("slot", "")) if not _channel.is_empty() else ""

## Death, scene change, opened UI: charge is refunded, channel ends (its cooldown starts),
## an unfinished leap is dropped where the player stands, a strike that has not landed deals no
## damage (its cooldown keeps running). Summons are dismissed only on death /
## scene change (they count as dead, so the summon cooldown starts).
func interrupt(reason: String) -> void:
	interrupt_strike()
	_drop_spin_end()
	if warrior_v2 != null:
		warrior_v2.call("interrupt", reason)
	if not _charge.is_empty():
		var sk: Dictionary = _charge["skill"]
		if bool(_charge["polished"]):
			_stop_body_clip(_charge["layers"])
		else:
			for art: Variant in _charge["layers"]:
				if is_instance_valid(art):
					(art as Node).queue_free()
		_charge = {}
		caster.call("cancel_charge", sk)
		if is_instance_valid(player):
			player.emit_signal("status_message", "【%s】集氣被中斷（不進入冷卻）" % str(sk.get("name", "")))
	if not _channel.is_empty():
		stop_channel(reason)
	if not _leap.is_empty():
		_leap = {}
		if is_instance_valid(player) and player.has_method("end_skill_leap"):
			player.call("end_skill_leap")
	if reason in ["death", "scene_change", "reset"]:
		dismiss_all_summons()
	if reason in ["death", "reset"]:
		shadow_left = 0.0
		_stop_tornadoes()

func reset() -> void:
	interrupt("reset")
	if warrior_v2 != null:
		warrior_v2.call("reset")
	_summons.clear()
	shadow_left = 0.0
