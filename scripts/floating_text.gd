extends Node2D

const PixelCamera = preload("res://scripts/core/pixel_camera.gd")
const HIT_NUMBERS_GROUP := "hit_numbers"
const CLEARANCE_PX := 2.0

## Number rectangles of this frame, shared by all texts: one [left, right, rectangles] per monster.
static var _numbers: Array[Array] = []
static var _numbers_frame := -1

var label: Label
var _yield_down := false
var _base_y := 0.0

func show_message(message: String, tint: Color, font_size: int, yield_down: bool = false) -> void:
	_yield_down = yield_down
	# Drawn at the camera zoom and scaled back, so the text is not magnified into blocks.
	var draw_zoom := PixelCamera.zoom_for(self)
	label = Label.new()
	label.text = message
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	label.add_theme_font_size_override("font_size", roundi(font_size * draw_zoom))
	label.add_theme_constant_override("outline_size", roundi(3 * draw_zoom))
	label.add_theme_color_override("font_outline_color", Color("#18202c"))
	label.modulate = tint
	label.material = CanvasItemMaterial.new()
	(label.material as CanvasItemMaterial).light_mode = CanvasItemMaterial.LIGHT_MODE_UNSHADED
	add_child(label)
	label.size = label.get_combined_minimum_size()
	label.scale = Vector2.ONE / draw_zoom
	var shown := label.size / draw_zoom
	label.position = Vector2(-shown.x / 2, -shown.y)
	_base_y = label.position.y
	z_index = 30
	# Tween-driven (idle frames), so skip physics interpolation to avoid 60 Hz stepping
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	var tween := create_tween().set_parallel(true)
	tween.tween_property(self, "position:y", position.y - 27.0, 0.9).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tween.tween_property(self, "modulate:a", 0.0, 0.45).set_delay(0.45)
	tween.chain().tween_callback(queue_free)
	process_priority = 10 # after the numbers moved, so one list per frame is exact for every text
	_avoid_numbers()

func _process(_delta: float) -> void:
	if _numbers_frame != Engine.get_process_frames():
		_numbers_frame = Engine.get_process_frames()
		_numbers = _collect_numbers()
	_step_aside(_numbers)

func get_rect() -> Rect2:
	return Rect2(global_position + label.position, label.size * label.scale)

func _collect_numbers() -> Array[Array]:
	var out: Array[Array] = []
	for stack: Node in get_tree().get_nodes_in_group(HIT_NUMBERS_GROUP):
		var rects: Array[Rect2] = stack.call("get_rects")
		if rects.is_empty():
			continue
		var box := rects[0]
		for rect in rects:
			box = box.merge(rect)
		out.append([box.position.x, box.end.x, rects])
	return out

func _avoid_numbers() -> void:
	_step_aside(_collect_numbers())

## Damage numbers never move for other text, so this text steps aside until nothing overlaps.
func _step_aside(numbers: Array[Array]) -> void:
	label.position.y = _base_y
	var mine := get_rect()
	var taken: Array[Rect2] = []
	for stack: Array in numbers: # it only moves up or down, so most stacks can never touch it
		if float(stack[0]) < mine.end.x + CLEARANCE_PX and float(stack[1]) > mine.position.x - CLEARANCE_PX:
			taken.append_array(stack[2])
	var blocked := true
	while blocked:
		blocked = false
		for rect: Rect2 in taken:
			if mine.intersects(rect.grow(CLEARANCE_PX * 0.5)):
				label.position.y += (rect.end.y + CLEARANCE_PX - mine.position.y) if _yield_down else (rect.position.y - CLEARANCE_PX - mine.end.y)
				mine = get_rect()
				blocked = true
