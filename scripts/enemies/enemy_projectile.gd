extends Node2D

## Straight, slow, visible shot of a ranged monster. Hits the first player-side actor it touches
## and stops at walls. The shooter's stats are read on impact, like a melee hit.
## The route starts at the shooter's body. Only the picture starts at its hand or muzzle (`muzzle`)
## and slides onto the route during the first `settle_px` of the flight.

const BODY_RADIUS := 12.0
const WALL_MASK := 1 | 16

var world_ref: Node2D
var direction := Vector2.RIGHT
var speed := 180.0
var radius := 5.0
var range_left := 260.0
var color := Color.WHITE
var damage_mult := 1.0
var muzzle := Vector2.ZERO
var settle_px := 1.0
var _travelled := 0.0
var _shooter: WeakRef

func setup(shooter: Node2D, from: Vector2, dir: Vector2, spec: Dictionary, max_range: float, world: Node2D, p_muzzle: Vector2 = Vector2.ZERO) -> void:
	_shooter = weakref(shooter)
	world_ref = world
	position = from
	direction = dir
	speed = float(spec.get("speed", speed))
	radius = float(spec.get("radius", radius))
	color = Color(str(spec.get("color", "#ffffff")))
	range_left = max_range
	damage_mult = float(spec.get("damage_mult", damage_mult))
	muzzle = p_muzzle
	settle_px = maxf(1.0, EnemyData.rt_float("muzzle_settle_px", 90.0))

## How far from the route the picture is drawn after `travelled` pixels.
static func draw_offset(from_muzzle: Vector2, travelled: float, settle: float) -> Vector2:
	return from_muzzle * (1.0 - smoothstep(0.0, settle, travelled))

func belongs_to(shooter: Variant) -> bool:
	return _shooter != null and _shooter.get_ref() == shooter

func _ready() -> void:
	add_to_group("projectiles")
	var unshaded := CanvasItemMaterial.new()
	unshaded.light_mode = CanvasItemMaterial.LIGHT_MODE_UNSHADED
	material = unshaded

func _physics_process(delta: float) -> void:
	var shooter: Node2D = _shooter.get_ref() if _shooter != null else null
	if not is_instance_valid(shooter) or range_left <= 0.0:
		queue_free()
		return
	var next := global_position + direction * speed * delta
	if is_instance_valid(world_ref) and world_ref.has_method("allows_sky_combat") and not world_ref.allows_sky_combat(global_position, next):
		queue_free()
		return
	var query := PhysicsRayQueryParameters2D.create(global_position, next, WALL_MASK)
	if not get_world_2d().direct_space_state.intersect_ray(query).is_empty():
		queue_free()
		return
	global_position = next
	range_left -= speed * delta
	if muzzle != Vector2.ZERO and _travelled < settle_px:
		queue_redraw()
	_travelled += speed * delta
	for actor: Node2D in shooter.hostile_actors():
		if actor.global_position.distance_to(next) <= radius + BODY_RADIUS:
			shooter.strike(actor, damage_mult, direction * 160.0)
			queue_free()
			return

func _draw() -> void:
	draw_set_transform(draw_offset(muzzle, _travelled, settle_px))
	draw_circle(-direction * radius * 1.6, radius * 0.7, Color(color, 0.35))
	draw_circle(Vector2.ZERO, radius * 1.7, Color(color, 0.3))
	draw_circle(Vector2.ZERO, radius, color)
	draw_circle(Vector2.ZERO, radius * 0.5, Color.WHITE)
