extends Node2D

## Skill status carried by one enemy (child node named "SkillStatus").
## Root: cannot move. Freeze: cannot move or attack. DoTs tick on a fixed interval and stop on
## their own tick count, when the enemy dies (node freed with it) or when the caster is gone.
## Timers run in `_physics_process`, so pausing the tree pauses statuses as well.

const NODE_NAME := "SkillStatus"
const ROOT_COLOR := Color(0.29, 0.87, 0.5, 0.85)
const FREEZE_COLOR := Color(0.55, 0.85, 1.0, 0.9)
const DOT_COLORS := {
	"vine": Color(0.29, 0.87, 0.5, 0.9),
	"burn": Color(0.98, 0.45, 0.2, 0.9),
	"poison": Color(0.66, 0.33, 0.97, 0.9),
}

var root_left: float = 0.0
var freeze_left: float = 0.0
var slow_left: float = 0.0
var slow_ratio: float = 0.0
var slow_boss_immune: bool = true
## Each: {"kind", "ticks_left", "interval", "timer", "mult", "caster": WeakRef, "skill_id"}
var dots: Array[Dictionary] = []
var _pulse: float = 0.0

static func get_status(enemy: Node) -> Node:
	if not is_instance_valid(enemy):
		return null
	return enemy.get_node_or_null(NODE_NAME)

static func get_or_create(enemy: Node) -> Node:
	if not is_instance_valid(enemy) or enemy.is_queued_for_deletion():
		return null
	var st := enemy.get_node_or_null(NODE_NAME)
	if st != null:
		return st
	st = Node2D.new()
	st.set_script(load("res://scripts/skills/enemy_skill_status.gd"))
	st.name = NODE_NAME
	st.z_index = 0
	st.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	enemy.add_child(st)
	return st

static func is_rooted(enemy: Node) -> bool:
	var st := get_status(enemy)
	return st != null and (float(st.get("root_left")) > 0.0 or float(st.get("freeze_left")) > 0.0)

static func is_frozen(enemy: Node) -> bool:
	var st := get_status(enemy)
	return st != null and float(st.get("freeze_left")) > 0.0

static func get_speed_mult(enemy: Node) -> float:
	var st := get_status(enemy)
	if st == null or float(st.get("slow_left")) <= 0.0:
		return 1.0
	if bool(st.get("slow_boss_immune")) and enemy.is_in_group("bosses"):
		return 1.0
	return clampf(1.0 - float(st.get("slow_ratio")), 0.15, 1.0)

## Longest remaining duration wins (re-applying never shortens a status).
func add_root(sec: float) -> void:
	if sec > 0.0 and is_finite(sec):
		root_left = maxf(root_left, sec)
		queue_redraw()

func add_freeze(sec: float) -> void:
	if sec > 0.0 and is_finite(sec):
		freeze_left = maxf(freeze_left, sec)
		queue_redraw()

func add_slow(ratio: float, sec: float, boss_immune: bool = true) -> void:
	if sec <= 0.0 or not is_finite(sec) or ratio <= 0.0 or not is_finite(ratio):
		return
	var clamped := clampf(ratio, 0.0, 0.85)
	if slow_left <= 0.0 or clamped >= slow_ratio:
		slow_ratio = clamped
		slow_boss_immune = boss_immune
	slow_left = maxf(slow_left, sec)
	queue_redraw()

func clear_slow() -> void:
	slow_left = 0.0
	slow_ratio = 0.0
	queue_redraw()

## Independent DoT instance: two casts (or burn + poison) never merge or reset each other.
func add_dot(kind: String, ticks: int, interval: float, mult: float, caster: Node, skill_id: String) -> void:
	if ticks <= 0 or interval <= 0.0 or not is_finite(interval) or mult <= 0.0 or not is_instance_valid(caster):
		return
	dots.append({
		"kind": kind,
		"ticks_left": ticks,
		"interval": interval,
		"timer": interval,
		"mult": mult,
		"caster": weakref(caster),
		"skill_id": skill_id,
	})
	queue_redraw()

func _physics_process(delta: float) -> void:
	var enemy := get_parent()
	if not is_instance_valid(enemy) or enemy.is_queued_for_deletion() or int(enemy.get("hp")) <= 0:
		return
	root_left = maxf(0.0, root_left - delta)
	freeze_left = maxf(0.0, freeze_left - delta)
	slow_left = maxf(0.0, slow_left - delta)
	if slow_left <= 0.0:
		slow_ratio = 0.0
	var i := 0
	while i < dots.size():
		var d: Dictionary = dots[i]
		d["timer"] = float(d["timer"]) - delta
		var removed := false
		while float(d["timer"]) <= 0.0 and int(d["ticks_left"]) > 0:
			d["timer"] = float(d["timer"]) + float(d["interval"])
			d["ticks_left"] = int(d["ticks_left"]) - 1
			var caster: Variant = (d["caster"] as WeakRef).get_ref()
			if caster == null or not is_instance_valid(caster) or not caster.has_method("deal_skill_tick_damage"):
				d["ticks_left"] = 0
				break
			caster.deal_skill_tick_damage(enemy, float(d["mult"]), str(d["kind"]), str(d["skill_id"]))
			if not is_instance_valid(enemy) or enemy.is_queued_for_deletion() or int(enemy.get("hp")) <= 0:
				return
		if int(d["ticks_left"]) <= 0:
			dots.remove_at(i)
			removed = true
		if not removed:
			i += 1
	_pulse += delta
	queue_redraw()
	if root_left <= 0.0 and freeze_left <= 0.0 and slow_left <= 0.0 and dots.is_empty():
		queue_free()

func _draw() -> void:
	var a := 0.75 + 0.25 * sin(_pulse * 8.0)
	if freeze_left > 0.0:
		draw_circle(Vector2(0, 4), 17.0, Color(FREEZE_COLOR, 0.28 * a))
		draw_arc(Vector2(0, 4), 17.0, 0.0, TAU, 24, Color(FREEZE_COLOR, 0.9 * a), 2.0)
	elif root_left > 0.0:
		# Vine ring at the feet (squashed circle) with a few thorns, readable at gameplay zoom.
		var pts := PackedVector2Array()
		for k in range(25):
			var ang := TAU * float(k) / 24.0
			pts.append(Vector2(cos(ang) * 18.0, 6.0 + sin(ang) * 7.0))
		draw_polyline(pts, Color(ROOT_COLOR, a), 3.0)
		for k in range(6):
			var ang2 := TAU * float(k) / 6.0 + _pulse * 0.5
			var base := Vector2(cos(ang2) * 18.0, 6.0 + sin(ang2) * 7.0)
			draw_line(base, base + Vector2(0, -7.0), Color(ROOT_COLOR, a), 2.0)
	var seen := {}
	var idx := 0
	for d: Dictionary in dots:
		var kind := str(d["kind"])
		if seen.has(kind):
			continue
		seen[kind] = true
		var col: Color = DOT_COLORS.get(kind, Color.WHITE)
		draw_circle(Vector2(-8.0 + idx * 8.0, -30.0 - 3.0 * sin(_pulse * 6.0 + idx)), 2.6, Color(col, a))
		idx += 1
