extends Node2D

const LANDMARKS := preload("res://assets/sky_city/dual/landmarks.png")
const GARDENS := preload("res://assets/sky_city/dual/gardens.png")
const Layout = preload("res://scripts/sky_layout.gd")
const GOLD := Color("#df9c35")
const BRASS := Color("#86552c")
const JADE := Color("#339fa9")
const IVORY := Color("#fff4cb")
const BLUE := Color("#234f7c")
const STEP := 32

var _cells: Dictionary
var _terrace: Dictionary = Layout.terrace()
var _second: bool


func setup(cells: Dictionary, second: bool) -> void:
	_cells = cells
	_second = second
	# The moat, cliff faces and distant buildings stay beneath all walkable tiles.
	var skirt := Node2D.new()
	skirt.z_index = -3
	skirt.z_as_relative = false
	skirt.draw.connect(_draw_skirt.bind(skirt))
	add_child(skirt)
	queue_redraw()


func _stamp(layer: Node2D, key: String, center: Vector2, scale_factor: float = 1.0) -> void:
	var tex: Texture2D = PixelArt.get_tex(key)
	var size := tex.get_size() * scale_factor
	layer.draw_texture_rect(tex, Rect2(center - size * 0.5, size), false)


func _draw_skirt(layer: Node2D) -> void:
	if _second:
		layer.draw_circle(Vector2.ZERO, 440, BLUE)
		layer.draw_circle(Vector2.ZERO, 432, IVORY)
		layer.draw_circle(Vector2.ZERO, 425, Color("#177b9c"))
		for i in range(15):
			layer.draw_arc(Vector2.ZERO, 300 + i * 8, 0, TAU, 144, Color("#349fb1"), 7)
		for i in range(137):
			var angle := i * 2.4
			layer.draw_arc(Vector2.ZERO, 302 + (i * 43) % 116, angle, angle + 0.071, 5, Color("#8cefe1"), 2)
	var rng := RandomNumberGenerator.new()
	rng.seed = 4187
	for cell: Vector2i in _cells:
		if _cells.has(cell + Vector2i.DOWN):
			continue
		var p := Vector2(cell) * STEP
		if _cells[cell] == 0 and _second:
			continue
		if _cells[cell] >= 5 or _cells[cell] == 0:
			_stamp(layer, "sky_island", p + Vector2(0, 23), rng.randf_range(0.78, 1.13))
			if (cell.x + 3) % 13 == 0:
				_stamp(layer, "sky_waterfall", p + Vector2(0, 77), 1.85)
			elif cell.x % 6 == 0:
				_stamp(layer, "sky_banner", p + Vector2(0, 34))
		else:
			_draw_face(layer, p)
	# Everything here renders behind the terrain, including overhanging foliage.
	if _second:
		for i in range(56):
			var angle := i * TAU / 56
			var radial := Vector2.from_angle(angle)
			var kind := 3 if i % 4 == 0 else 1
			_vignette(layer, GARDENS, kind, radial * 1124 + Vector2(0, 8), 169)
		for i in range(16):
			var center := Vector2.from_angle(i * TAU / 16) * 1140
			_vignette(layer, GARDENS, 0 if i % 4 == 0 else 2, center, 255 if i % 4 == 0 else 187)
	else:
		for index in range(4):
			var island := Vector2(Layout.center(false, index)) * STEP
			for i in range(20):
				var axis := Vector2.from_angle(i * TAU / 20)
				if axis.dot(island.normalized()) < -0.77:
					continue
				var reach := minf(368.0 / maxf(absf(axis.x), absf(axis.y)), 496.0 / (absf(axis.x) + absf(axis.y)))
				var center := island + axis * (reach + 24)
				_vignette(layer, GARDENS, 3 if i % 4 == 1 else 1, center, 165)
			var side := signf(island.x)
			_vignette(layer, LANDMARKS, index, island + Vector2(side * 427, -100), 332)
			_vignette(layer, GARDENS, 2, island + Vector2(-side * 138, -357), 181)
	_draw_terrace_skirt(layer)


func _draw_face(layer: Node2D, p: Vector2) -> void:
	layer.draw_rect(Rect2(p + Vector2(-16, 12), Vector2(32, 21)), BRASS)
	layer.draw_rect(Rect2(p + Vector2(-15, 12), Vector2(30, 16)), Color("#cdb297"))


## Rock, hanging flowers and the south waterfall under the terraces.
func _draw_terrace_skirt(layer: Node2D) -> void:
	for side in [-1.0, 1.0]:
		_vignette(layer, GARDENS, 1, Vector2(352 * float(side), 2), 190)
		# The rock below the pavilion's garden, whose own ends taper off.
		_cut(layer, 2, Rect2(75, 415, 480, 185), Rect2(Vector2(96 * float(side) - 74, 390), Vector2(148, 78)))
	_cut(layer, 3, Rect2(250, 318, 128, 262), Rect2(-36, 330, 72, 147))
	for cell: Vector2i in _terrace:
		if not _has_floor(cell + Vector2i.DOWN):
			_draw_face(layer, Vector2(cell) * STEP)


func _has_floor(cell: Vector2i) -> bool:
	return _cells.has(cell) or _terrace.has(cell)


func _cut(layer: Node2D, index: int, source: Rect2, target: Rect2) -> void:
	source.position += Vector2(index % 2, index / 2) * GARDENS.get_size() * 0.5
	layer.draw_texture_rect_region(GARDENS, target, source)


func _vignette(layer: Node2D, atlas: Texture2D, index: int, point: Vector2, width: float) -> void:
	var size := atlas.get_size() * 0.5
	var source := Rect2(Vector2(index % 2, index / 2) * size, size)
	layer.draw_texture_rect_region(atlas, Rect2(point - Vector2.ONE * width / 2.0, Vector2.ONE * width), source)


func _draw_avenues() -> void:
	var distance := (20.5 if _second else 24.5) * STEP / sqrt(2.0)
	for axis in Layout.QUADRANTS:
		var forward := Vector2(axis).normalized()
		var sideways := forward.orthogonal()
		for side in [-1.0, 1.0]:
			var edge := sideways * float(side) * 126.0
			var a := forward * 170 + edge
			var b := forward * distance + edge
			draw_line(a, b, BRASS, 12)
			draw_line(a, b, IVORY, 9)
			draw_line(a, b, GOLD, 4)
			var inset := sideways * float(side) * 10
			draw_line(a - inset, b - inset, JADE, 3)
		var threshold := forward * ((Layout.BRIDGE_START - 0.5) * STEP / sqrt(2.0))
		draw_line(threshold - sideways * 120, threshold + sideways * 120, GOLD, 3)
		var center := (threshold + forward * distance) * 0.5
		draw_line(forward * 212, forward * (distance - 18), Color("#d89c49bb"), 3)
		_star(center, 40, 4, GOLD, IVORY)
		_star(center, 22, 4, JADE, BLUE)
		draw_circle(center, 5, IVORY)


func _draw() -> void:
	var paving: Texture2D = PixelArt.get_tex("sky_floor_white")
	for cell: Vector2i in _cells.keys() + _terrace.keys():
		var p := Vector2(cell) * STEP
		var zone: int = _cells.get(cell, Layout.PLAZA)
		var wash := Color("#ffe7c997") if _second else Color("#fff4d97d")
		if zone < Layout.FIRST_ARENA:
			wash = Color("#ffceb48c") if _second else Color("#fff1dcb8")
		if _terrace.has(cell):
			draw_texture_rect(paving, Rect2(p - Vector2(16, 16), Vector2(32, 32)), false)
		draw_rect(Rect2(p - Vector2(16, 16), Vector2(32, 32)), wash)
		for direction: Vector2i in [Vector2i.UP, Vector2i.RIGHT, Vector2i.DOWN, Vector2i.LEFT]:
			var neighbor := cell + direction
			var normal := Vector2(direction)
			var end := p + normal * 16
			var tangent := normal.orthogonal() * 16
			# The south ledge keeps a curb against the walkable floor: it is not a way out.
			var curb := _cells.has(cell) and _terrace.has(neighbor) and neighbor.y > Layout.PLAZA_RADIUS
			if curb or not _has_floor(neighbor):
				draw_line(end - tangent, end + tangent, BRASS, 9)
				draw_line(end - tangent, end + tangent, IVORY, 6)
				draw_line(end - tangent, end + tangent, GOLD, 2)
			elif zone > 0 and zone <= 4 and int(_cells.get(neighbor, 0)) >= 5:
				draw_line(end - tangent, end + tangent, JADE, 7)
				draw_line(end - tangent, end + tangent, IVORY, 2)
	_draw_avenues()
	if _second:
		for radius in [1010, 1017, 1028]:
			for sector in range(4):
				var angle := sector * PI / 2
				draw_arc(Vector2.ZERO, radius, angle + 0.09, angle + PI / 2 - 0.09, 64, JADE if radius == 1017 else GOLD, 4)
	for i in range(4):
		var center := Vector2(Layout.center(_second, i)) * STEP
		_medallion(center, 196 if _second else 142, i if _second else 3)
		if not _second:
			for width in [302, 310, 321]:
				var border := PackedVector2Array()
				for k in range(9):
					border.append(center + Vector2.from_angle(PI / 8 + k * PI / 4) * width * 1.08)
				draw_polyline(border, JADE if width == 310 else GOLD, 3)
			for k in range(4):
				var point := center + Vector2.from_angle(k * PI / 2) * 299
				_star(point, 33, 4, IVORY, GOLD)
				_star(point, 21, 4, JADE, GOLD)
	for radius in [186, 190, 202, 206]:
		draw_arc(Vector2.ZERO, radius, 0, TAU, 112, GOLD if radius == 186 or radius == 206 else IVORY, 3)
	draw_arc(Vector2.ZERO, 196, 0, TAU, 112, JADE, 7)
	for i in range(16):
		var stud := Vector2.from_angle(i * TAU / 16) * 196
		draw_circle(stud, 7, GOLD)
		draw_circle(stud, 4, IVORY)


func _medallion(p: Vector2, radius: float, symbol: int) -> void:
	var tint := Color("#409ca4a8")
	var gold := Color("#dc9639ce")
	draw_circle(p, radius, Color("#fff3ce60"))
	draw_arc(p, radius, 0, TAU, 128, gold, 5)
	draw_arc(p, radius - 9, 0, TAU, 128, tint, 3)
	draw_arc(p, radius * 0.67, 0, TAU, 96, gold, 2)
	for i in range(32):
		var ray := Vector2.from_angle(i * TAU / 32)
		draw_line(p + ray * (radius - 13), p + ray * (radius - (29 if i % 4 == 0 else 19)), gold, 4)
	match symbol:
		0:
			_star(p, radius * 0.84, 16, GOLD, Color("#f6bf55"))
			draw_circle(p, radius * 0.42, BRASS)
			draw_circle(p, radius * 0.4, GOLD)
			draw_circle(p, radius * 0.32, IVORY)
		1:
			for i in range(46):
				var angle := (i + 1) * PI / 47
				var length := sin(angle) * radius
				var row := p + Vector2(0, cos(angle) * radius * 0.62)
				draw_line(row - Vector2(length * 0.62, 0), row - Vector2(length * 0.16, 0), JADE, 8)
			_star(p + Vector2(radius * 0.32, 0), radius * 0.32, 4, gold, IVORY)
		2:
			_star(p, radius * 0.86, 8, BLUE, GOLD)
			_star(p, radius * 0.53, 8, JADE, IVORY)
		3:
			_star(p, radius * 0.8, 8, JADE, GOLD)
			_star(p, radius * 1.12, 4, gold, tint)
	draw_circle(p, 12, GOLD)
	draw_circle(p, 8, IVORY)


func _star(p: Vector2, radius: float, count: int, light: Color, dark: Color) -> void:
	var step := TAU / count
	for i in range(count):
		var tip := p + Vector2.from_angle(i * step) * radius
		for side in [-1, 1]:
			var root := p + Vector2.from_angle((i + side * 0.5) * step) * radius * 0.37
			draw_colored_polygon(PackedVector2Array([p, tip, root]), light if side == 1 else dark)
