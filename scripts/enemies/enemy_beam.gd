extends Node2D

## Short flash of a beam skill; the damage was already dealt by the caster. Like a shot, it leaves
## the picture at the staff and bends onto the lane that was shown on the ground.

const EnemyProjectile = preload("res://scripts/enemies/enemy_projectile.gd")
const STEPS := 14

var _shooter: WeakRef
var _points := PackedVector2Array()
var _half_width := 20.0
var _color := Color.WHITE
var _show_sec := 0.28
var _age := 0.0

func setup(shooter: Node2D, from: Vector2, line: Vector2, half_width: float, muzzle: Vector2, spec: Dictionary) -> void:
	_shooter = weakref(shooter)
	position = from
	_half_width = half_width
	_color = Color(str(spec.get("color", "#67e8f9")))
	_show_sec = maxf(0.05, float(spec.get("show_sec", 0.28)))
	var settle := minf(line.length(), EnemyData.rt_float("muzzle_settle_px", 90.0))
	for i in range(STEPS + 1):
		var along := settle * i / STEPS
		_points.append(line.normalized() * along + EnemyProjectile.draw_offset(muzzle, along, settle))
	if line.length() > settle + 1.0:
		_points.append(line)

func belongs_to(shooter: Variant) -> bool:
	return _shooter != null and _shooter.get_ref() == shooter

func _ready() -> void:
	add_to_group("projectiles")
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	var unshaded := CanvasItemMaterial.new()
	unshaded.light_mode = CanvasItemMaterial.LIGHT_MODE_UNSHADED
	material = unshaded

func _physics_process(delta: float) -> void:
	_age += delta
	if _age >= _show_sec:
		queue_free()
		return
	queue_redraw()

func _draw() -> void:
	var fade := 1.0 - _age / _show_sec
	draw_polyline(_points, Color(_color, 0.35 * fade), _half_width * 2.0)
	draw_polyline(_points, Color(_color, 0.85 * fade), _half_width * 1.1 * fade)
	draw_polyline(_points, Color(1, 1, 1, fade), _half_width * 0.5 * fade)
	draw_circle(_points[0], _half_width * 0.8 * fade, Color(1, 1, 1, fade))
