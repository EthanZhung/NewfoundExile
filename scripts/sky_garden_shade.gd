extends Node2D
## Ground shadows of the royal garden. This node draws the floor they may fall on; the shadows are
## its children and only show inside that floor, all in one flat tone however much they overlap.
## The lanes in front of the bridges are left out, so no shadow ever crosses them.

const Layout = preload("res://scripts/sky_layout.gd")
const STEP := 32
## Half width and near end of a bridge lane, both measured along x + y (lane width 8, depth 6 tiles).
const LANE_HALF := 181.02
const LANE_START := 256.0
const REACH := 430.0
const FLAT_CODE := "shader_type canvas_item;
uniform vec4 tint : source_color;
void fragment() {
	COLOR = vec4(tint.rgb, step(0.4, texture(TEXTURE, UV).a));
}"
const RICH_CODE := "shader_type canvas_item;
void fragment() {
	vec4 c = texture(TEXTURE, UV);
	float gold = smoothstep(0.18, 0.4, c.r - c.b);
	float water = smoothstep(0.2, 0.5, c.b - c.r);
	vec3 stone = (c.rgb - 0.5) * 1.18 + 0.44;
	vec3 metal = (c.rgb - 0.5) * vec3(1.15, 1.25, 1.2) + vec3(0.5, 0.45, 0.4);
	COLOR = vec4(mix(mix(stone, metal, gold), c.rgb * vec3(0.8, 0.96, 1.0), water), c.a);
}"

static var _rich: ShaderMaterial
var _second := false
var _flat := ShaderMaterial.new()
var _tint := Color("#5b6684")
var _strength := 0.34
## Where a point one pixel above the ground lands. One direction for the whole city.
var _fall := Vector2(0.26, 0.13)


static func rich_stone() -> ShaderMaterial:
	if _rich == null:
		_rich = ShaderMaterial.new()
		_rich.shader = Shader.new()
		_rich.shader.code = RICH_CODE
	return _rich


func setup(second: bool) -> void:
	_second = second
	if second:
		_tint = Color("#5a3f78")
		_strength = 0.46
		_fall = Vector2(0.72, 0.34)
	clip_children = CLIP_CHILDREN_ONLY
	_flat.shader = Shader.new()
	_flat.shader.code = FLAT_CODE
	_flat.set_shader_parameter("tint", _tint)
	queue_redraw()


func _draw() -> void:
	var zones: Array[PackedVector2Array] = [PackedVector2Array([
		Vector2(0, -LANE_START), Vector2(LANE_START, 0), Vector2(0, LANE_START), Vector2(-LANE_START, 0)])]
	var near := (LANE_START + LANE_HALF) / 2
	for turn in 4:
		var wedge := PackedVector2Array()
		for point in [Vector2(LANE_START - near, -near), Vector2(0, -LANE_START), Vector2(near - LANE_START, -near),
				Vector2(LANE_HALF - REACH, -REACH), Vector2(REACH - LANE_HALF, -REACH)]:
			wedge.append(point.rotated(turn * PI / 2))
		zones.append(wedge)
	var color := Color(1, 1, 1, _strength)
	draw_colored_polygon(zones[0], color)
	var floor_cells := Layout.terrace()
	var walkable := Layout.build(_second)
	for cell: Vector2i in walkable:
		if walkable[cell] == Layout.PLAZA:
			floor_cells[cell] = true
	for cell: Vector2i in floor_cells:
		var corner := Vector2(cell) * STEP - Vector2(16, 16)
		var square := PackedVector2Array([corner, corner + Vector2(32, 0), corner + Vector2(32, 32), corner + Vector2(0, 32)])
		for i in range(1, zones.size()):
			for part in Geometry2D.intersect_polygons(square, zones[i]):
				draw_colored_polygon(part, color)


## Shadow of a standing sprite. `foot` is how far below its centre it meets the ground.
func cast(piece: Sprite2D, foot: float, contact_radius: float) -> void:
	var ground := piece.position + Vector2(0, foot)
	_lay(piece, Transform2D(Vector2.RIGHT, -_fall, ground), foot)
	if contact_radius > 0:
		contact(ground, contact_radius)


## Same for one part of a picture that stands on `ground`.
func cast_part(texture: Texture2D, part: Rect2, ground: Vector2) -> void:
	var piece := Sprite2D.new()
	piece.texture = texture
	piece.region_enabled = true
	piece.region_rect = part
	piece.material = _flat
	piece.transform = Transform2D(Vector2.RIGHT, -_fall, ground)
	piece.offset = Vector2(0, -part.size.y / 2)
	add_child(piece)


func cast_under(holder: Node2D, piece: Sprite2D, foot: float) -> void:
	_lay(piece, holder.transform * Transform2D(Vector2.RIGHT, -_fall, Vector2(0, foot)), foot)


func _lay(piece: Sprite2D, pose: Transform2D, foot: float) -> void:
	var shadow := Sprite2D.new()
	shadow.texture = piece.texture
	shadow.material = _flat
	shadow.transform = pose
	shadow.offset = Vector2(0, -foot)
	add_child(shadow)


## Dark patch right under a base.
func contact(at: Vector2, radius: float, flatness := 0.36) -> void:
	var patch := Polygon2D.new()
	var points := PackedVector2Array()
	for i in 20:
		points.append(Vector2.from_angle(TAU * i / 20) * Vector2(radius, radius * flatness))
	patch.polygon = points
	patch.position = at + Vector2(1, 0)
	patch.color = _tint
	add_child(patch)
