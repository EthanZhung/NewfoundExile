class_name TelegraphOverlay
extends Node2D

## Red ground warning for boss skills. The outer ring is the exact damage area; the inner disc
## grows and reaches the ring when the skill lands. It is a child of its caster (but does not move
## with it), so it can never outlive the caster. `line` makes it a straight lane instead of a circle:
## it starts at the centre, is `radius` wide to each side and fills up towards its end.

const EDGE := Color(1.0, 0.25, 0.2, 0.9)
const FILL := Color(0.95, 0.12, 0.1, 0.18)
const GROWTH := Color(1.0, 0.2, 0.12, 0.26)

var radius := 100.0
var duration := 1.0
var elapsed := 0.0
var line := Vector2.ZERO
## Lesser markers (a monster appears here, a basic shot lands here) use another colour than the red danger zones.
var edge := EDGE
var fill := FILL
var growth := GROWTH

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

static func create_line(caster: Node2D, from: Vector2, p_line: Vector2, half_width: float, p_duration: float) -> TelegraphOverlay:
	var t := create(caster, from, half_width, p_duration)
	t.line = p_line
	return t

static func create_marker(caster: Node2D, center: Vector2, p_radius: float, p_duration: float, color: Color) -> TelegraphOverlay:
	var t := create(caster, center, p_radius, p_duration)
	t.edge = Color(color, 0.8)
	t.fill = Color(color, 0.12)
	t.growth = Color(color, 0.3)
	return t

func _physics_process(delta: float) -> void:
	elapsed += delta
	if elapsed >= duration:
		queue_free()
		return
	queue_redraw()

func _draw() -> void:
	var p := clampf(elapsed / duration, 0.0, 1.0)
	var rim := Color(edge, 0.65 + 0.35 * absf(sin(elapsed * 9.0)))
	if line != Vector2.ZERO:
		draw_set_transform(Vector2.ZERO, line.angle())
		var lane := Rect2(0, -radius, line.length(), radius * 2.0)
		draw_rect(lane, fill)
		draw_rect(Rect2(lane.position, Vector2(lane.size.x * p, lane.size.y)), growth)
		draw_rect(lane, rim, false, 2.5)
		return
	draw_circle(Vector2.ZERO, radius, fill)
	draw_circle(Vector2.ZERO, radius * p, growth)
	draw_arc(Vector2.ZERO, radius, 0.0, TAU, 72, rim, 2.5, true)
