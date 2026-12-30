extends Node2D

## The basic shot of the robots: a rocket that leaves the muzzle, flies a flat arc to the spot where the
## target stood, trails smoke and explodes there. A yellow circle marks the spot, so walking away avoids
## it; red stays reserved for the big attacks.
## This node is the point on the ground under the rocket; the picture hangs above it. A wall in between
## stops it early. Numbers: `projectile` of the monster in enemies_config.json.

const BlastScript = preload("res://scripts/enemies/rocket_blast.gd")
const SHEET := "res://assets/enemies/effects/rocket_%s.png"
const FRAMES := 2
## Length of the drawn body without its flame, in pixels of the sheet.
const BODY_PX := {"big": 101.0, "small": 74.0}
const WALL_MASK := 1 | 16
const PUFF_SEC := 0.5
const PUFF_EVERY_PX := 9.0

var _shooter: WeakRef
var _world: Node2D
var _from := Vector2.ZERO
var _to := Vector2.ZERO
var _muzzle := Vector2.ZERO
var _speed := 200.0
var _arc := 24.0
var _radius := 40.0
var _damage_mult := 1.0
var _knockback := 160.0
var _length := 30.0
var _ring_color := Color("#fde047")
var _gone := 0.0 # pixels flown along the ground
var _age := 0.0
var _picture: Sprite2D
var _ring: TelegraphOverlay
## Smoke: {"at" (global), "age", "size"}.
var _puffs: Array[Dictionary] = []
var _last_puff := Vector2.INF
var _last_air := Vector2.INF

func setup(shooter: Node2D, from: Vector2, to: Vector2, spec: Dictionary, world: Node2D, muzzle: Vector2) -> void:
	_shooter = weakref(shooter)
	_world = world
	_from = from
	_to = to
	_muzzle = muzzle
	_speed = float(spec.get("speed", _speed))
	_arc = float(spec.get("arc_px", _arc))
	_radius = float(spec.get("blast_radius_px", _radius))
	_damage_mult = float(spec.get("damage_mult", _damage_mult))
	_knockback = float(spec.get("knockback", _knockback))
	_length = float(spec.get("length_px", _length))
	_ring_color = Color(str(spec.get("ring_color", _ring_color.to_html())))
	position = from
	_picture = Sprite2D.new()
	var art := str(spec.get("art", "small"))
	_picture.texture = load(SHEET % art)
	_picture.scale = Vector2.ONE * (_length / float(BODY_PX[art]))
	_picture.hframes = FRAMES

func belongs_to(shooter: Variant) -> bool:
	return _shooter != null and _shooter.get_ref() == shooter

func target_spot() -> Vector2:
	return _to

func _ready() -> void:
	add_to_group("projectiles")
	z_as_relative = false
	z_index = 11
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	var unshaded := CanvasItemMaterial.new()
	unshaded.light_mode = CanvasItemMaterial.LIGHT_MODE_UNSHADED
	material = unshaded
	_picture.material = unshaded
	_picture.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	add_child(_picture)
	var wall := get_world_2d().direct_space_state.intersect_ray(PhysicsRayQueryParameters2D.create(_from, _to, WALL_MASK))
	if not wall.is_empty():
		_to = Vector2(wall["position"]).move_toward(_from, 2.0) # on this side of the wall
	_ring = TelegraphOverlay.create_marker(_shooter.get_ref(), _to, _radius, flight_sec() + 0.1, _ring_color)
	_place()

## The motor needs a moment: from 35 % to full speed during the first quarter of a second.
func _pace() -> float:
	return _speed * lerpf(0.35, 1.0, clampf(_age / 0.25, 0.0, 1.0))

func flight_sec() -> float:
	return _from.distance_to(_to) / _speed + 0.08

func _physics_process(delta: float) -> void:
	_age += delta
	_gone += _pace() * delta
	var total := _from.distance_to(_to)
	var next := _from.move_toward(_to, _gone)
	if is_instance_valid(_world) and _world.has_method("allows_sky_combat") and not _world.allows_sky_combat(global_position, next):
		_explode(false)
		return
	global_position = next
	_place()
	for p: Dictionary in _puffs:
		p["age"] = float(p["age"]) + delta
	_puffs = _puffs.filter(func(p: Dictionary) -> bool: return float(p["age"]) < PUFF_SEC)
	queue_redraw()
	if _gone >= total:
		_explode(_shooter_lives())

## Height above the ground: straight out of the muzzle, a climb of `arc_px`, then a dive to the target's feet.
func _place() -> void:
	var total := maxf(1.0, _from.distance_to(_to))
	var p := clampf(_gone / total, 0.0, 1.0)
	var rise := minf(1.0, total / 160.0) # a short flight stays low
	_picture.position = _muzzle.lerp(Vector2(0, -2), smoothstep(0.0, 1.0, p)) + Vector2(0, -_arc * rise * 6.75 * p * p * (1.0 - p))
	var air := global_position + _picture.position
	if _last_air != Vector2.INF and air.distance_to(_last_air) > 0.05:
		_picture.rotation = (air - _last_air).angle()
	elif _last_air == Vector2.INF:
		_picture.rotation = (_to - _from).angle()
	_last_air = air
	_picture.frame = int(_age * 14.0) % FRAMES
	var tail := air - Vector2.RIGHT.rotated(_picture.rotation) * _length * 0.75
	if _last_puff == Vector2.INF or tail.distance_to(_last_puff) >= PUFF_EVERY_PX:
		_last_puff = tail
		_puffs.append({"at": tail + Vector2(randf_range(-1.5, 1.5), randf_range(-1.5, 1.5)), "age": 0.0, "size": _length * randf_range(0.10, 0.16)})

func _draw() -> void:
	draw_set_transform(Vector2.ZERO, 0.0, Vector2(1.0, 0.5))
	draw_circle(Vector2.ZERO, _length * 0.28, Color(0, 0, 0, 0.28)) # its shadow on the ground
	draw_set_transform(Vector2.ZERO)
	for puff: Dictionary in _puffs:
		var q := float(puff["age"]) / PUFF_SEC
		var at: Vector2 = puff["at"] - global_position + Vector2(0, -8.0 * q)
		draw_circle(at, float(puff["size"]) * (1.0 + 1.6 * q), Color(0.95, 0.72, 0.45).lerp(Color(0.55, 0.55, 0.58), minf(1.0, q * 3.0)) * Color(1, 1, 1, 0.55 * (1.0 - q)))

## A fallen shooter stays in the tree until the end of the frame.
func _shooter_lives() -> bool:
	var shooter: Node2D = _shooter.get_ref()
	return is_instance_valid(shooter) and not shooter.is_queued_for_deletion() and shooter.hp > 0

func _walled_off(spot: Vector2) -> bool:
	return not get_world_2d().direct_space_state.intersect_ray(PhysicsRayQueryParameters2D.create(global_position, spot, WALL_MASK)).is_empty()

## The picture of the blast is always shown; it only hurts while the shooter lives.
func _explode(hurts: bool) -> void:
	if is_instance_valid(_ring):
		_ring.queue_free()
	if hurts:
		var shooter: Node2D = _shooter.get_ref()
		for actor: Node2D in shooter.hostile_actors():
			var offset := actor.global_position - global_position
			if offset.length() <= _radius and not _walled_off(actor.global_position):
				var push := offset if offset.length() > 1.0 else _to - _from
				shooter.strike(actor, _damage_mult, push.normalized() * _knockback)
	var blast := BlastScript.new()
	blast.setup(global_position, _radius)
	get_parent().add_child(blast)
	queue_free()
