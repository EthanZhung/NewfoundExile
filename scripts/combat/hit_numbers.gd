extends Node2D

## Damage numbers of ONE monster. The newest line appears right above the name and pops; older lines
## are pushed up so two lines never touch. At most `number_max_lines` show at once; the oldest goes
## first. The stack follows the monster and outlives it.

const Tuning = preload("res://scripts/combat/hit_feedback_tuning.gd")
const GROUP := "hit_numbers"
const GAP_PX := 1.0
const NAME_GAP_PX := 2.0
const DEFAULT_TOP := -30.0
const PixelCamera = preload("res://scripts/core/pixel_camera.gd")

## Oldest first: {node, size, t, x, y (bottom edge), pop, fresh (not drawn yet)}
var _lines: Array[Dictionary] = []
var _monster: WeakRef

static func of(parent: Node, monster: Node2D) -> Node2D:
	var old: Variant = monster.get_meta("hit_numbers") if monster.has_meta("hit_numbers") else null
	if is_instance_valid(old) and not (old as Node).is_queued_for_deletion() and (old as Node).get_parent() == parent:
		return old
	var made: Node2D = (load("res://scripts/combat/hit_numbers.gd") as GDScript).new()
	made.call("_follow", monster)
	parent.add_child(made)
	made.global_position = monster.global_position
	made.reset_physics_interpolation()
	monster.set_meta("hit_numbers", made)
	return made

func _follow(monster: Node2D) -> void:
	_monster = weakref(monster)
	z_index = 31 # above names (6), sparks (20) and other floating text (30)
	process_physics_priority = 100 # after the monster moved
	add_to_group(GROUP)

func add_line(text: String, color: Color, is_crit: bool, pops: bool, shift_x: float = 0.0) -> void:
	# Text is drawn at the camera zoom and scaled back, so it stays sharp while it pops.
	var draw_zoom := PixelCamera.zoom_for(self)
	var label := Label.new()
	label.text = text
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	label.add_theme_font_size_override("font_size", roundi(Tuning.num("number_crit_size" if is_crit else "number_size") * draw_zoom))
	label.add_theme_constant_override("outline_size", 9)
	label.add_theme_color_override("font_outline_color", Color("#18202c"))
	label.add_theme_color_override("font_color", color)
	label.material = CanvasItemMaterial.new()
	(label.material as CanvasItemMaterial).light_mode = CanvasItemMaterial.LIGHT_MODE_UNSHADED
	var holder := Node2D.new()
	holder.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF # moved per drawn frame
	holder.add_child(label)
	add_child(holder)
	var full := label.get_combined_minimum_size()
	label.size = full
	label.scale = Vector2.ONE / draw_zoom
	var shown := full / draw_zoom
	label.position = Vector2(-shown.x * 0.5, -shown.y)
	# Only the newest line pops: earlier ones finish growing at once and make room.
	for line: Dictionary in _lines:
		line["pop"] = 1.0
	while _lines.size() >= maxi(1, int(Tuning.num("number_max_lines"))):
		(_lines.pop_front()["node"] as Node).queue_free()
	_lines.append({"node": holder, "size": shown, "t": 0.0, "x": shift_x, "y": _top(), "fresh": true,
		"pop": Tuning.num("number_crit_pop" if is_crit else "number_pop") if pops else 1.0})
	_layout()

func _top() -> float:
	var monster: Variant = _monster.get_ref()
	var top: Variant = (monster as Node).get("nameplate_top") if is_instance_valid(monster) else null
	return (float(top) if top != null else DEFAULT_TOP) - NAME_GAP_PX

func _physics_process(_delta: float) -> void:
	var monster: Variant = _monster.get_ref()
	if is_instance_valid(monster) and (monster as Node2D).is_inside_tree():
		global_position = (monster as Node2D).global_position

func _process(delta: float) -> void:
	var life := Tuning.num("number_life_sec")
	var speed := Tuning.num("number_rise_px") / maxf(0.01, life)
	for line: Dictionary in _lines:
		if line["fresh"]:
			line["fresh"] = false # its first picture shows the full pop, whatever the frame rate
			continue
		line["t"] = float(line["t"]) + delta
		line["y"] = float(line["y"]) - speed * delta
	while not _lines.is_empty() and float(_lines[0]["t"]) >= life:
		(_lines.pop_front()["node"] as Node).queue_free()
	if _lines.is_empty():
		queue_free()
		return
	_layout()

func _layout() -> void:
	var life := Tuning.num("number_life_sec")
	var fade := maxf(0.01, Tuning.num("number_fade_sec"))
	var floor_y := INF
	for i in range(_lines.size() - 1, -1, -1):
		var line := _lines[i]
		line["y"] = minf(float(line["y"]), floor_y)
		var node := line["node"] as Node2D
		node.position = Vector2(float(line["x"]), float(line["y"]))
		node.scale = Vector2.ONE * _scale_of(line)
		node.modulate.a = clampf((life - float(line["t"])) / fade, 0.0, 1.0)
		floor_y = float(line["y"]) - (line["size"] as Vector2).y * node.scale.y - GAP_PX

func _scale_of(line: Dictionary) -> float:
	var k := clampf(float(line["t"]) / maxf(0.01, Tuning.num("number_pop_sec")), 0.0, 1.0)
	return lerpf(float(line["pop"]), 1.0, k)

## World rectangles of the visible lines, oldest first.
func get_rects() -> Array[Rect2]:
	var out: Array[Rect2] = []
	for line: Dictionary in _lines:
		var shown := (line["size"] as Vector2) * (line["node"] as Node2D).scale
		out.append(Rect2(global_position + Vector2(float(line["x"]) - shown.x * 0.5, float(line["y"]) - shown.y), shown))
	return out
