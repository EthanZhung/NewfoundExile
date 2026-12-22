extends RefCounted

## MOTION-1 (DEC-348): how the body moves while a skill plays, from `mechanics.motion`, on the
## skill's own clock. Every track waits for a cast phase that the executor emits:
##   cast (the cast went through), charge (charging started), release (the charge fires),
##   hit (each blow lands), stab (each stab of a held skill), end (the motion of the skill is over)
## and starts `t` seconds after it. Track types (checked by SkillData.validate_motion()):
##   dash        dist_px, dur, ease, dir (aim/back/side_alt), stop_before_enemy, min_px
##               moves the player itself through move_and_slide(), planned by executor.plan_dash()
##   lift        height_px, dur, curve (arc/hold/rise/fall): raises BodyRoot, the shadow shrinks.
##               Only a picture: hitbox and hurtbox stay on the ground, no invincibility.
##   squash      sx, sy, dur, ease: BodyRoot scale around the feet
##   lean        deg, dur, ease, alt: BodyRoot tilt toward the facing (alt flips it every time)
##   spin_facing turns, dur, dirs (4/8): steps the 8-direction facing round, the art never rotates
##   shake       amp_px, dur, hz: camera shake, times runtime.motion.shake_scale
##   afterimage  count, interval, tint: fading copies of the body
## `ease` of squash/lean is how the pose returns: out = snaps in and settles back, in = holds then
## lets go, in_out = rises and falls, linear = fades evenly. `ease` of a dash is its speed curve.
## Any track may set `every` = n: it plays only on every n-th time its phase fires.
## Top level: move ("lock" / "free" / "slow:<0..1>") is how walking behaves while a dash, lift
## or spin_facing runs or until lock_sec after the cast.

const SkillDataScript = preload("res://scripts/skills/skill_data.gd")
const DIRS8: Array[String] = ["e", "se", "s", "sw", "w", "nw", "n", "ne"]
const TIME_EPS := 0.0001
## Tracks that move the body; only these keep `move` in force after lock_sec (and the step in
## which a dash moves for the last time).
const BODY_TRACKS: Array[String] = ["dash", "lift", "spin_facing"]

var player: Node2D
## The executor owns this motion; a weak link back, so the two are freed with the player.
var _executor: WeakRef
var clock := 0.0
var _cfg: Dictionary = {}
var _dir := Vector2.RIGHT
var _tint := Color.WHITE
var _cast_at := 0.0
var _live: Array[Dictionary] = []
var _fired: Dictionary = {}
var _alt_sign: Dictionary = {}
var _at_rest := true
## A dash moved the body in this step: walking stays locked until the step has been played.
var _stepping := false
## Dash pixels this cast may still plan (runtime.motion.max_dash_px for every cast together).
var _dash_budget := 0.0
## Plan of the last dash that started (read by tests): {"dist", "stop"}.
var last_plan: Dictionary = {}

func _init(p_player: Node2D, p_executor: RefCounted) -> void:
	player = p_player
	_executor = weakref(p_executor)

## Behaviours that pick their target within range_px before any dash: a dash does not lengthen
## how far they can be cast from (SkillExecutor.pick_target callers).
const TARGET_FIRST: Array[String] = [
	"single_target", "projectile_chain", "chain_lightning", "leap_slam", "blink_strike",
	"charged_single_target", "ranged_projectile", "single_target_tri_element",
]

## Extra reach a forward dash gives `skill` in auto-battle: none for skills that pick the target first.
static func reach_bonus_px(skill: Dictionary) -> float:
	return 0.0 if SkillDataScript.get_behaviour(skill) in TARGET_FIRST else forward_dash_px(skill)

## Forward distance (px) the dashes of `skill` cover.
static func forward_dash_px(skill: Dictionary) -> float:
	var total := 0.0
	for tr: Variant in (SkillDataScript.get_mech(skill, "motion", {}) as Dictionary).get("tracks", []):
		if tr is Dictionary and str(tr.get("type", "")) == "dash" and str(tr.get("dir", "aim")) == "aim":
			total += float(tr.get("dist_px", 0.0))
	return total

static func _dash_progress(ease_name: String, k: float) -> float:
	match ease_name:
		"out":
			return 1.0 - (1.0 - k) * (1.0 - k)
		"in":
			return k * k
		"in_out":
			return k * k * (3.0 - 2.0 * k)
	return k

## Weight of a squash / lean pose at progress k (1 = the full pose, 0 = at rest).
static func _envelope(ease_name: String, k: float) -> float:
	match ease_name:
		"out":
			return (1.0 - k) * (1.0 - k)
		"in":
			return 1.0 - k * k
		"in_out":
			return sin(k * PI)
	return 1.0 - k

static func _lift_curve(curve: String, k: float) -> float:
	match curve:
		"hold":
			return 1.0
		"rise":
			return k
		"fall":
			return 1.0 - k
	return sin(k * PI)

## A new cast: forgets the motion of the previous skill and emits "cast".
func start(skill: Dictionary, dir: Vector2) -> void:
	cancel()
	var cfg: Variant = SkillDataScript.get_mech(skill, "motion", {})
	if not (cfg is Dictionary) or (cfg as Dictionary).is_empty():
		return
	_cfg = cfg
	_dir = dir.normalized() if dir.length() > 0.01 else Vector2.RIGHT
	_tint = SkillDataScript.get_vfx_color(str(skill.get("id", "")), Color.WHITE)
	_cast_at = clock
	_dash_budget = SkillDataScript.rt_float("motion.max_dash_px", 96.0)
	emit("cast")

func emit(phase: String) -> void:
	if _cfg.is_empty():
		return
	var n := int(_fired.get(phase, 0)) + 1
	_fired[phase] = n
	var tracks: Array = _cfg.get("tracks", [])
	for i in range(tracks.size()):
		var tr: Dictionary = tracks[i]
		if str(tr.get("on", "")) != phase or (n - 1) % maxi(1, int(tr.get("every", 1))) != 0:
			continue
		var sign := 1.0
		if bool(tr.get("alt", false)):
			sign = -float(_alt_sign.get(i, -1.0))
			_alt_sign[i] = sign
		_live.append({"tr": tr, "start": clock + float(tr.get("t", 0.0)), "sign": sign, "k": 0.0, "done": 0})

## True while a body track runs or lock_sec has not passed since the cast.
func is_moving_body() -> bool:
	if _cfg.is_empty():
		return false
	if _stepping or clock - _cast_at < float(_cfg.get("lock_sec", 0.0)) - TIME_EPS:
		return true
	for live: Dictionary in _live:
		if str((live["tr"] as Dictionary).get("type", "")) in BODY_TRACKS:
			return true
	return false

func locks_movement() -> bool:
	return str(_cfg.get("move", "free")) == "lock" and is_moving_body()

func move_speed_mult() -> float:
	var move := str(_cfg.get("move", "free"))
	if not move.begins_with("slow:") or not is_moving_body():
		return 1.0
	return clampf(float(move.substr(5)), 0.0, 1.0)

func is_idle() -> bool:
	return _live.is_empty()

func tick(delta: float) -> void:
	clock += delta
	_stepping = false
	if _live.is_empty():
		if not _at_rest:
			_rest()
		return
	var lift := 0.0
	var squash := Vector2.ONE
	var lean := 0.0
	var step := Vector2.ZERO
	var keep: Array[Dictionary] = []
	for live: Dictionary in _live:
		var el := clock - float(live["start"])
		if el < -TIME_EPS:
			keep.append(live)
			continue
		var tr: Dictionary = live["tr"]
		var dur := maxf(0.001, float(tr.get("dur", 0.0)))
		var k := clampf(el / dur, 0.0, 1.0)
		var finished := k >= 1.0
		match str(tr.get("type", "")):
			"dash":
				step += _dash_step(live, k)
			"lift":
				lift += float(tr.get("height_px", 0.0)) * _lift_curve(str(tr.get("curve", "arc")), k)
			"squash":
				var w := _envelope(str(tr.get("ease", "out")), k)
				squash *= Vector2(lerpf(1.0, float(tr.get("sx", 1.0)), w), lerpf(1.0, float(tr.get("sy", 1.0)), w))
			"lean":
				lean += deg_to_rad(float(tr.get("deg", 0.0))) * float(live["sign"]) * _lean_side() * _envelope(str(tr.get("ease", "in_out")), k)
			"spin_facing":
				_spin_facing(tr, k, finished)
			"shake":
				player.call("shake_camera", float(tr.get("amp_px", 0.0)) * SkillDataScript.rt_float("motion.shake_scale", 1.0), dur, float(tr.get("hz", 24.0)))
				finished = true
			"afterimage":
				var interval := float(tr.get("interval", 0.0))
				var count := int(tr.get("count", 1))
				while int(live["done"]) < count and el >= interval * float(live["done"]) - TIME_EPS:
					player.call("leave_afterimage", Color(str(tr["tint"])) if tr.has("tint") else _tint)
					live["done"] = int(live["done"]) + 1
				finished = int(live["done"]) >= count
		if not finished:
			keep.append(live)
	_live = keep
	_stepping = step != Vector2.ZERO
	var lim_min := SkillDataScript.rt_float("motion.squash_min", 0.85)
	var lim_max := SkillDataScript.rt_float("motion.squash_max", 1.2)
	var max_lean := deg_to_rad(SkillDataScript.rt_float("motion.max_lean_deg", 12.0))
	squash = Vector2(clampf(squash.x, lim_min, lim_max), clampf(squash.y, lim_min, lim_max))
	lift = minf(lift, SkillDataScript.rt_float("motion.max_lift_px", 32.0))
	var dt := player.get_physics_process_delta_time()
	player.call("apply_skill_motion", lift, squash, clampf(lean, -max_lean, max_lean), step / dt if dt > 0.0 else Vector2.ZERO)
	_at_rest = false

## Pixels this dash moves in this step. Planned when it starts (within the dash budget of the
## cast), so it does not run into a wall, off a bridge or (with stop_before_enemy) through the first
## enemy; the player checks every step again from where it stands (Player._physics_process).
func _dash_step(live: Dictionary, k: float) -> Vector2:
	var tr: Dictionary = live["tr"]
	if not live.has("vec"):
		var dir := _dir
		match str(tr.get("dir", "aim")):
			"back":
				dir = -_dir
			"side_alt":
				dir = _dir.orthogonal() * float(live["sign"])
		var executor: RefCounted = _executor.get_ref()
		var plan: Dictionary = {"dist": 0.0, "stop": ""}
		if executor != null:
			plan = executor.call("plan_dash", dir, minf(float(tr.get("dist_px", 0.0)), _dash_budget), bool(tr.get("stop_before_enemy", false)), float(tr.get("min_px", 0.0)))
		_dash_budget -= float(plan["dist"])
		live["vec"] = dir * float(plan["dist"])
		last_plan = plan
	var p := _dash_progress(str(tr.get("ease", "linear")), k)
	var step: Vector2 = (live["vec"] as Vector2) * (p - float(live["k"]))
	live["k"] = p
	return step

func _lean_side() -> float:
	return -1.0 if _dir.x < -0.1 else 1.0

func _spin_facing(tr: Dictionary, k: float, finished: bool) -> void:
	var start := DIRS8.find(str(player.call("_vec_to_dir8", _dir)))
	if finished:
		player.call("set_skill_facing", DIRS8[start])
		return
	var dirs := int(tr.get("dirs", 8))
	var steps := int(floor(k * float(tr.get("turns", 1.0)) * dirs))
	player.call("set_skill_facing", DIRS8[(start + steps * (8 / dirs)) % 8])

func _rest() -> void:
	_at_rest = true
	if is_instance_valid(player):
		player.call("reset_skill_motion")

## Interrupt, death, scene change, the next cast: the body is put back at once.
func cancel() -> void:
	_cfg = {}
	_stepping = false
	_live.clear()
	_fired.clear()
	_alt_sign.clear()
	_rest()
	if is_instance_valid(player):
		player.call("stop_camera_shake")
