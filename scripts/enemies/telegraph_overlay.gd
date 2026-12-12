class_name TelegraphOverlay
extends Node2D

## Red ground warning for boss skills. The outer ring is the exact damage area; the inner disc
## grows and reaches the ring when the skill lands. It is a child of its caster (but does not move
## with it), so it can never outlive the caster.

const EDGE := Color(1.0, 0.25, 0.2, 0.9)
const FILL := Color(0.95, 0.12, 0.1, 0.18)
const GROWTH := Color(1.0, 0.2, 0.12, 0.26)

var radius := 100.0
var duration := 1.0
var elapsed := 0.0

static func create(caster: Node2D, center: Vector2, p_radius: float, p_duration: float) -> TelegraphOverlay:
	var t := TelegraphOverlay.new()
	t.radius = p_radius
	t.duration = maxf(0.05, p_duration)
	t.top_level = true
	t.z_as_relative = false
	t.z_index = 2
	t.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	var unshaded := CanvasItemMaterial.new()
	unshaded.light_mode = CanvasItemMaterial.LIGHT_MODE_UNSHADED
	t.material = unshaded
	caster.add_child(t)
	t.global_position = center
	return t

func _physics_process(delta: float) -> void:
	elapsed += delta
	if elapsed >= duration:
		queue_free()
		return
	queue_redraw()

func _draw() -> void:
	var p := clampf(elapsed / duration, 0.0, 1.0)
	draw_circle(Vector2.ZERO, radius, FILL)
	draw_circle(Vector2.ZERO, radius * p, GROWTH)
	draw_arc(Vector2.ZERO, radius, 0.0, TAU, 72, Color(EDGE, 0.65 + 0.35 * absf(sin(elapsed * 9.0))), 2.5, true)
