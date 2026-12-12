extends Node2D

## Straight, slow, visible shot of a ranged monster. Hits the first player-side actor it touches
## and stops at walls. The shooter's stats are read on impact, like a melee hit.

const BODY_RADIUS := 12.0
const WALL_MASK := 1 | 16

var world_ref: Node2D
var direction := Vector2.RIGHT
var speed := 180.0
var radius := 5.0
var range_left := 260.0
var color := Color.WHITE
var _shooter: WeakRef

func setup(shooter: Node2D, from: Vector2, dir: Vector2, spec: Dictionary, max_range: float, world: Node2D) -> void:
	_shooter = weakref(shooter)
	world_ref = world
	position = from
	direction = dir
	speed = float(spec.get("speed", speed))
	radius = float(spec.get("radius", radius))
	color = Color(str(spec.get("color", "#ffffff")))
	range_left = max_range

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
	var query := PhysicsRayQueryParameters2D.create(global_position, next, WALL_MASK)
	if not get_world_2d().direct_space_state.intersect_ray(query).is_empty():
		queue_free()
		return
	global_position = next
	range_left -= speed * delta
	for actor: Node2D in shooter.hostile_actors():
		if actor.global_position.distance_to(next) <= radius + BODY_RADIUS:
			shooter.strike(actor, 1.0, direction * 160.0)
			queue_free()
			return

func _draw() -> void:
	draw_circle(-direction * radius * 1.6, radius * 0.7, Color(color, 0.35))
	draw_circle(Vector2.ZERO, radius * 1.7, Color(color, 0.3))
	draw_circle(Vector2.ZERO, radius, color)
	draw_circle(Vector2.ZERO, radius * 0.5, Color.WHITE)
