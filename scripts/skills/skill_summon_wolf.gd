extends "res://scripts/skills/skill_summon.gd"

## SK-DRU-03 召喚野狼 (DRU-SK-01, spec §4.3): fades in on its circle, runs after an enemy, crouches,
## leaps and bites once. The art only faces right, west is mirrored and north / south keep the last
## side. All numbers are in skills_config.json runtime.summon.wolf.

const SkillVfxScript = preload("res://scripts/skills/skill_vfx.gd")
const VFX_ID := "SK-DRU-03"
const MOUTH := Vector2(30, -22)

var _age: float = 0.0
var _side: float = 1.0
## Seconds since the crouch, negative while not attacking.
var _bite_t: float = -1.0
var _bite_target: WeakRef = null
var _bitten := false
## Distance this leap can still cover, so that an enemy that runs or dashes off is missed.
var _leap_left := 0.0
var _landed := false
var _leaf_shown := false
var _run_art: Array[Node2D] = []

func _ready() -> void:
	super()
	_sprite.position = Vector2(0, -27)
	_sprite.scale = Vector2(0.84, 0.84)
	_sprite.self_modulate.a = 0.0
	_sprite.play("idle")
	_bar_y = -58.0
	_arrived = false
	var o := get_summon_owner()
	if o != null and o.has_method("_facing_vector"):
		_turn((o.call("_facing_vector") as Vector2).x)

static func _cfg(key: String, fallback: float) -> float:
	return SkillDataScript.rt_float("summon.wolf." + key, fallback)

func is_biting() -> bool:
	return _bite_t >= 0.0

func _turn(x: float) -> void:
	if absf(x) > 0.5:
		_side = signf(x)
		_sprite.flip_h = _side < 0.0

func _behave(delta: float, owner_pos: Vector2, leash: float) -> void:
	_age += delta
	var emerge := _cfg("emerge_sec", 0.7)
	if _age < emerge:
		var from := _cfg("emerge_delay_sec", 0.3)
		_sprite.self_modulate.a = clampf((_age - from) / maxf(0.01, emerge - from), 0.0, 1.0)
		if not _leaf_shown:
			_leaf_shown = true
			_art("leaf", global_position, {"dir": Vector2(_side, 0)})
		return
	if not _arrived:
		_arrived = true
		_sprite.self_modulate.a = 1.0
		queue_redraw()
	if is_biting():
		_tick_bite(delta)
		return
	var speed := _cfg("move_speed_px_s", 235.0)
	var target := _find_target(owner_pos, leash)
	var move := Vector2.ZERO
	if target != null:
		var to_t := target.global_position - global_position
		_turn(to_t.x)
		if to_t.length() > _cfg("attack_range_px", 78.0):
			move = to_t.normalized() * speed
		elif _atk_timer <= 0.0:
			_begin_bite(target)
			return
	else:
		var home := owner_pos + Vector2.RIGHT.rotated(_slot_angle) * SkillDataScript.rt_float("summon.follow_distance_px", 56.0)
		var to_h := home - global_position
		if to_h.length() > 8.0:
			move = to_h.normalized() * minf(speed * 1.2, to_h.length() / maxf(delta, 0.001))
			_turn(to_h.x)
	global_position += move * delta
	_show_run(move.length() > 20.0)

func _show_run(running: bool) -> void:
	var anim := "run" if running else "idle"
	if _sprite.animation != anim:
		_sprite.play(anim)
	if running and _run_art.is_empty():
		for spec: Array in [["dust", Vector2(-4 * _side, 0)], ["trail", Vector2(-40 * _side, -22)]]:
			var fx := _art(spec[0], global_position, {"follow": self, "loop": true, "offset": spec[1]})
			if fx != null:
				_run_art.append(fx)
	elif not running:
		_stop_run_art()
	for fx: Node2D in _run_art: # the wake stays behind the tail when the wolf turns round
		if is_instance_valid(fx) and fx.get("entry_name") == "trail":
			fx.set("follow_offset", Vector2(-40 * _side, -22))
			fx.scale.x = _side

func _stop_run_art() -> void:
	for fx: Node2D in _run_art:
		if is_instance_valid(fx):
			fx.call("release")
	_run_art.clear()

func _begin_bite(target: Node2D) -> void:
	_stop_run_art()
	_atk_timer = _cfg("attack_interval_sec", 1.2)
	_bite_t = 0.0
	_bite_target = weakref(target)
	_bitten = false
	_landed = false
	_leap_left = _cfg("attack_range_px", 78.0)
	_sprite.play("attack")
	_sprite.pause()
	_sprite.frame = 0

func _tick_bite(delta: float) -> void:
	var before := _bite_t
	_bite_t += delta
	var target := _live_target()
	var bite_at := _cfg("bite_sec", 0.32)
	var leap_at := _cfg("leap_from_sec", 0.14)
	if target != null and not _bitten:
		_turn(target.global_position.x - global_position.x)
		if _bite_t > leap_at: # closes the gap so that the jaws meet the target at bite_at
			var to_t := target.global_position - global_position
			var gap := maxf(0.0, to_t.length() - _cfg("contact_px", 34.0))
			var share := clampf(delta / maxf(delta, bite_at - maxf(before, leap_at)), 0.0, 1.0)
			var step := minf(gap * share, _leap_left)
			_leap_left -= step
			global_position += to_t.normalized() * step
	if not _bitten and _bite_t >= bite_at:
		_bitten = true
		_bite(target)
	if not _landed and _bite_t >= _cfg("land_sec", 0.44):
		_landed = true
		_art("landing", global_position)
	_sprite.frame = _bite_frame()
	if _bite_t >= _cfg("attack_end_sec", 0.66):
		_bite_t = -1.0
		_sprite.play("idle")

func _bite_frame() -> int:
	var frame := 0
	var wolf: Variant = (SkillDataScript.get_runtime().get("summon", {}) as Dictionary).get("wolf", {})
	var starts: Variant = (wolf as Dictionary).get("frame_sec", []) if wolf is Dictionary else []
	if starts is Array:
		for i in range((starts as Array).size()):
			if _bite_t >= float(starts[i]):
				frame = i
	return frame

func _live_target() -> Node2D:
	var t: Variant = _bite_target.get_ref() if _bite_target != null else null
	if not (t is Node2D) or not is_instance_valid(t) or (t as Node).is_queued_for_deletion() or int(t.get("hp")) <= 0:
		return null
	return t as Node2D

## The jaws close once: damage and teeth on a hit, only the swish when the target got away or dodged.
func _bite(target: Node2D) -> void:
	var mouth := global_position + Vector2(MOUTH.x * _side, MOUTH.y)
	var reached := target != null and global_position.distance_to(target.global_position) <= _cfg("bite_reach_px", 52.0)
	var spot := target.global_position + Vector2(0, -18) if reached else mouth
	if reached and _strike(target, _cfg("bite_mult", 1.0)):
		_art("bite", spot, {"hit_times": [0.03]})
		_art("spark", spot)
	else:
		_art("whiff", mouth, {"dir": Vector2(_side, 0)})

func _art(entry: String, pos: Vector2, opts: Dictionary = {}) -> Node2D:
	return SkillVfxScript.play(get_parent(), VFX_ID, entry, pos, opts)
