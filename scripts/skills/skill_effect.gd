extends Node2D

## Generic, data-light skill effect node (lives in World/Projectiles, so a scene change frees it).
## It only handles timing, movement and drawing; all damage goes back to the caster through
## Callables, so combat rules stay in one place (SkillExecutor / Player).
##
## Modes:
##   "flash"      - visual only: expanding ring / cone / line, then frees itself.
##   "projectile" - travels to a target node (homing) or a point, then calls on_arrive(target, pos).
##   "delayed"    - telegraph circle for `delay`, then calls on_wave(pos, wave_index) `waves` times.
##   "tornado"    - seeks the nearest enemy, calls on_tick(pos) every `interval`, `ticks` times.
##   "strike"     - visual only: hit area of a wind-up skill (ring or cone). Sticks to `follow_ref`
##                  until strike(pos) is called at the damage moment, then flashes there and fades.
##   "zone"       - visual only: a persistent area marker for `duration` seconds.
##
## SK-VFX-01: when the skill has sprite art, the art is drawn by SkillVfx nodes and this node only
## keeps the logic plus a faint outline of the real hit area (`strength` < 1).

const SkillVfxScript = preload("res://scripts/skills/skill_vfx.gd")

var mode: String = "flash"
var color: Color = Color("#38bdf8")
var radius: float = 40.0
var duration: float = 0.3
## Opacity multiplier of the vector drawing.
var strength: float = 1.0
## Skill whose "missile" / "impact" art a projectile uses ("" = vector dot).
var vfx_id: String = ""
## Entry drawn in flight and its extra SkillVfx opts; falls back to "missile" when that art is missing.
var missile_entry: String = "missile"
var missile_opts: Dictionary = {}
var _missile: Node2D = null
## flash
var flash_shape: String = "ring" # ring | cone | line
var cone_dir: Vector2 = Vector2.RIGHT
var cone_half_angle: float = PI * 0.5
var line_to: Vector2 = Vector2.ZERO
var line_width: float = 10.0
## strike
var follow_ref: WeakRef = null
## Nothing shows before strike().
var quiet: bool = false
var _struck_at: float = -1.0
## projectile
var target_ref: WeakRef = null
var target_point: Vector2 = Vector2.ZERO
var speed: float = 560.0
var lob_time: float = 0.0
## The shot vanishes in flight when its target dies, and on_arrive draws the impact itself.
var needs_live_target: bool = false
var on_arrive: Callable
## delayed
var delay: float = 0.5
var waves: int = 1
var wave_interval: float = 0.25
var on_wave: Callable
## tornado
var seek_radius: float = 300.0
var ticks: int = 1
var interval: float = 0.5
var on_tick: Callable

var _t: float = 0.0
var _start: Vector2 = Vector2.ZERO
var _waves_done: int = 0
var _ticks_done: int = 0
var _tick_timer: float = 0.0
var _finished: bool = false

func _ready() -> void:
	z_index = 7
	# Driven in _physics_process but redrawn manually; interpolation would only add lag here.
	# A strike hint sticks to its caster, so it is interpolated like the caster.
	if mode == "strike":
		process_physics_priority = 10
		reset_physics_interpolation()
	else:
		physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	_start = global_position
	_tick_timer = interval
	if mode == "projectile" and not vfx_id.is_empty():
		var opts := {"loop": true, "dir": target_point - _start}
		_missile = SkillVfxScript.play(self, vfx_id, missile_entry, Vector2.ZERO, opts.merged(missile_opts, true))
		if _missile == null and missile_entry != "missile":
			_missile = SkillVfxScript.play(self, vfx_id, "missile", Vector2.ZERO, opts)
	queue_redraw()

func _physics_process(delta: float) -> void:
	if _finished:
		return
	_t += delta
	match mode:
		"projectile":
			_step_projectile(delta)
		"delayed":
			_step_delayed()
		"tornado":
			_step_tornado(delta)
		"strike":
			_step_strike()
		_:
			if _t >= duration:
				_finish()
	queue_redraw()

func _finish() -> void:
	_finished = true
	queue_free()

func _step_strike() -> void:
	if _struck_at >= 0.0:
		if _t - _struck_at >= duration:
			_finish()
		return
	var caster: Variant = follow_ref.get_ref() if follow_ref != null else null
	if caster is Node2D and (caster as Node2D).is_inside_tree():
		global_position = (caster as Node2D).global_position
	else:
		_finish()

## The damage lands now, centred on `pos`.
func strike(pos: Vector2) -> void:
	_struck_at = _t
	global_position = pos
	reset_physics_interpolation()
	queue_redraw()

func has_struck() -> bool:
	return _struck_at >= 0.0

func _step_projectile(delta: float) -> void:
	var dest := target_point
	var tgt: Node2D = null
	if target_ref != null:
		var obj: Variant = target_ref.get_ref()
		if obj is Node2D and is_instance_valid(obj) and not (obj as Node2D).is_queued_for_deletion():
			tgt = obj as Node2D
			dest = tgt.global_position
			target_point = dest
	if needs_live_target and (tgt == null or not tgt.is_inside_tree() or int(tgt.get("hp")) <= 0):
		_finish()
		return
	if lob_time > 0.0:
		var k := clampf(_t / lob_time, 0.0, 1.0)
		global_position = _start.lerp(dest, k)
		if _missile != null:
			_missile.position = Vector2(0, _lob_lift(k))
		if k >= 1.0:
			_arrive(tgt, dest)
		return
	var to := dest - global_position
	var step := speed * delta
	if to.length() <= step or to.length() < 4.0:
		global_position = dest
		_arrive(tgt, dest)
	else:
		global_position += to.normalized() * step

static func _lob_lift(k: float) -> float:
	return -sin(k * PI) * 46.0

func _arrive(tgt: Node2D, pos: Vector2) -> void:
	if _missile != null and lob_time <= 0.0 and not needs_live_target: # a lobbed shot explodes through on_arrive instead
		SkillVfxScript.play(get_parent(), vfx_id, "impact", pos + Vector2(0, -12), {"dir": pos - _start})
	if on_arrive.is_valid():
		on_arrive.call(tgt, pos)
	_finish()

func _step_delayed() -> void:
	if _t < delay:
		return
	while _waves_done < waves and _t >= delay + wave_interval * _waves_done:
		var idx := _waves_done
		_waves_done += 1
		if on_wave.is_valid():
			on_wave.call(global_position, idx)
		if _finished or not is_inside_tree():
			return
	if _waves_done >= waves and _t >= delay + wave_interval * maxi(0, waves - 1) + 0.25:
		_finish()

func _step_tornado(delta: float) -> void:
	var best: Node2D = null
	var best_d := seek_radius
	for e in get_tree().get_nodes_in_group("enemies"):
		if not (e is Node2D) or not is_instance_valid(e) or e.is_queued_for_deletion() or int(e.get("hp")) <= 0:
			continue
		var d := global_position.distance_to((e as Node2D).global_position)
		if d < best_d:
			best_d = d
			best = e as Node2D
	if best != null and best_d > 6.0:
		global_position += (best.global_position - global_position).normalized() * minf(speed * delta, best_d)
	_tick_timer -= delta
	while _tick_timer <= 0.0 and _ticks_done < ticks:
		_tick_timer += interval
		_ticks_done += 1
		if on_tick.is_valid():
			on_tick.call(global_position)
		if _finished or not is_inside_tree():
			return
	if _ticks_done >= ticks:
		_finish()

func get_ticks_done() -> int:
	return _ticks_done

func _draw() -> void:
	match mode:
		"flash":
			var k := clampf(_t / maxf(0.01, duration), 0.0, 1.0)
			var a := (1.0 - k) * strength
			match flash_shape:
				"cone":
					var r := radius * (0.55 + 0.45 * k)
					var base := cone_dir.angle()
					var pts := PackedVector2Array([Vector2.ZERO])
					for i in range(17):
						pts.append(Vector2.RIGHT.rotated(base - cone_half_angle + cone_half_angle * 2.0 * float(i) / 16.0) * r)
					draw_colored_polygon(pts, Color(color, 0.42 * a))
					draw_arc(Vector2.ZERO, r, base - cone_half_angle, base + cone_half_angle, 24, Color(color, a), 4.0)
				"line":
					draw_line(Vector2.ZERO, line_to, Color(color, 0.9 * a), line_width * (1.0 - 0.5 * k))
					draw_line(Vector2.ZERO, line_to, Color(1, 1, 1, 0.8 * a), maxf(1.0, line_width * 0.3))
				_:
					var r2 := radius * (0.35 + 0.65 * k)
					draw_circle(Vector2.ZERO, r2, Color(color, 0.22 * a))
					draw_arc(Vector2.ZERO, r2, 0.0, TAU, 40, Color(color, 0.95 * a), 3.0)
		"strike":
			_draw_strike()
		"projectile":
			if lob_time > 0.0:
				var k2 := clampf(_t / lob_time, 0.0, 1.0)
				var lift := _lob_lift(k2)
				draw_circle(Vector2(0, 0), 4.0, Color(0, 0, 0, 0.3))
				if _missile == null:
					draw_circle(Vector2(0, lift), 6.0, color)
				draw_arc(target_point - global_position, radius, 0.0, TAU, 32, Color(color, 0.55), 2.0)
			elif _missile == null:
				draw_circle(Vector2.ZERO, 5.0, color)
				draw_circle(Vector2.ZERO, 2.5, Color.WHITE)
		"delayed":
			var tele := clampf(_t / maxf(0.01, delay), 0.0, 1.0)
			if _waves_done == 0:
				draw_circle(Vector2.ZERO, radius, Color(color, (0.12 + 0.18 * tele) * strength))
				draw_arc(Vector2.ZERO, radius, 0.0, TAU, 48, Color(color, 0.9 * strength), 2.5)
				draw_arc(Vector2.ZERO, radius * tele, 0.0, TAU, 48, Color(color, 0.7 * strength), 2.0)
			else:
				var since := _t - (delay + wave_interval * (_waves_done - 1))
				var fade := clampf(1.0 - since / 0.25, 0.0, 1.0)
				draw_circle(Vector2.ZERO, radius, Color(color, 0.35 * fade * strength))
				draw_arc(Vector2.ZERO, radius, 0.0, TAU, 48, Color(1, 1, 1, 0.8 * fade * strength), 3.0)
		"tornado":
			if strength < 1.0:
				draw_arc(Vector2.ZERO, radius, 0.0, TAU, 48, Color(color, 0.8 * strength), 2.0)
				return
			for i in range(3):
				var rr := radius * (0.45 + 0.25 * float(i))
				var spin := _t * (9.0 - float(i) * 2.0)
				draw_arc(Vector2(0, -6.0 * float(i)), rr, spin, spin + PI * 1.4, 18, Color(color, 0.85 - 0.2 * float(i)), 3.0)
		"zone":
			var a3 := clampf(1.0 - (_t - duration + 0.4) / 0.4, 0.0, 1.0) * strength
			draw_circle(Vector2.ZERO, radius, Color(color, 0.14 * a3))
			draw_arc(Vector2.ZERO, radius, 0.0, TAU, 48, Color(color, 0.6 * a3), 2.0)

func _draw_strike() -> void:
	if quiet and not has_struck():
		return
	var fill := 0.1 + 0.15 * clampf(_t / maxf(0.01, delay), 0.0, 1.0)
	var line := color
	var a := strength
	if has_struck():
		a *= clampf(1.0 - (_t - _struck_at) / maxf(0.01, duration), 0.0, 1.0)
		fill = 0.42
		line = color.lerp(Color.WHITE, 0.5)
	if flash_shape == "cone":
		var pts := SkillVfxScript.fan_polygon(cone_dir, cone_half_angle, radius)
		draw_colored_polygon(pts, Color(color, fill * a))
		pts.append(Vector2.ZERO)
		draw_polyline(pts, Color(line, a), 3.0)
	else:
		draw_circle(Vector2.ZERO, radius, Color(color, fill * a))
		draw_arc(Vector2.ZERO, radius, 0.0, TAU, 48, Color(line, a), 3.0)
