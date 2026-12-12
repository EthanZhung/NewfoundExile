class_name WorldMapPanel
extends PanelContainer
## Island map opened with `M`: the hub city, six villages, the 18 planned field maps and the
## player's position. It only shows information and never teleports.
## Positions come from `world_map` in world_config.json, in pixels of the map image.

signal close_requested

const Registry = preload("res://scripts/world_registry.gd")
const EnemyDataScript = preload("res://scripts/enemies/enemy_data.gd")
const MAP_TEXTURE := "res://assets/ui/world_map.webp"
const VIEW_WIDTH := 1400.0
## How far the player marker may move around a place while walking through its scene.
const WALK_RADIUS := Vector2(34, 22)

var _world: Node2D
var _player: Node2D
var _view: Control
var _info: Label
var _title: Label
var _close_btn: Button
var _you: Control
var _pins: Dictionary = {}
var _scale := 1.0
var _pulse := 0.0

func _init() -> void:
	name = "WorldMapPanel"
	mouse_filter = Control.MOUSE_FILTER_STOP
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.05, 0.08, 0.14, 0.97)
	style.border_color = Color("#7dd3fc")
	style.set_border_width_all(2)
	style.set_corner_radius_all(10)
	style.content_margin_left = 18
	style.content_margin_right = 18
	style.content_margin_top = 12
	style.content_margin_bottom = 12
	add_theme_stylebox_override("panel", style)

	var body := VBoxContainer.new()
	body.add_theme_constant_override("separation", 8)
	add_child(body)
	var head := HBoxContainer.new()
	body.add_child(head)
	_title = _label(24, Color("#e0f2fe"))
	_title.text = "星環大陸"
	_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(_title)
	_close_btn = Button.new()
	_close_btn.name = "WorldMapCloseBtn"
	_close_btn.focus_mode = Control.FOCUS_NONE
	_close_btn.add_theme_font_size_override("font_size", 16)
	_close_btn.pressed.connect(func(): close_requested.emit())
	head.add_child(_close_btn)

	_view = Control.new()
	_view.name = "WorldMapView"
	_view.clip_contents = true
	body.add_child(_view)
	_info = _label(17, Color("#cbd5e1"))
	_info.name = "WorldMapInfo"
	body.add_child(_info)

func setup(world: Node2D, player: Node2D, key_label: String) -> void:
	_world = world
	_player = player
	_close_btn.text = "關閉 (%s)" % key_label
	if _pins.is_empty():
		_build_map()
	_refresh_here()

## Scene id the marker stands on, or "" when the current scene is not on the island map.
func get_marked_scene() -> String:
	return str(_world.current_scene) if is_instance_valid(_world) and _pins.has(str(_world.current_scene)) else ""

func get_pin_ids() -> Array:
	return _pins.keys()

func get_marker_position() -> Vector2:
	return _you.position if _you != null else Vector2.ZERO

func _build_map() -> void:
	var data: Dictionary = {}
	var raw: Variant = _config().get("world_map", {})
	if raw is Dictionary:
		data = raw
	var size_px := _vec(data.get("size", [1672, 941]))
	_scale = VIEW_WIDTH / size_px.x
	_view.custom_minimum_size = size_px * _scale

	var map := TextureRect.new()
	map.texture = load(MAP_TEXTURE)
	map.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	map.stretch_mode = TextureRect.STRETCH_SCALE
	map.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	map.mouse_filter = Control.MOUSE_FILTER_IGNORE
	map.size = size_px * _scale
	_view.add_child(map)

	var wild: Dictionary = data.get("wild", {})
	for region: Variant in _config().get("regions", []):
		if not (region is Dictionary):
			continue
		for entry: Variant in (region as Dictionary).get("wild_maps", []):
			if not (entry is Dictionary) or not wild.has(entry.get("scene_id", "")):
				continue
			var boss: bool = entry.get("is_boss_map", false)
			var open := Registry.is_valid_scene(str(entry.scene_id))
			var text := "%s・%s　建議 Lv.%d～%d" % [region.get("name", ""), entry.name,
				int(entry.get("recommended_level_min", 1)), int(entry.get("recommended_level_max", 1))]
			if boss:
				text += "　BOSS：%s" % (region.get("wild_boss", {}) as Dictionary).get("name", "")
			if not open:
				text += "（尚未開放）"
			elif boss and (EnemyDataScript.encounter(str(entry.scene_id)).get("bosses", []) as Array).is_empty():
				text += "（尚未登場）"
			_add_pin(str(entry.scene_id), _vec(wild[entry.scene_id]), str(entry.name), text,
				Color("#f87171") if boss else Color("#fde68a"), 15, 7.0 if boss else 5.0, open)

	var villages: Dictionary = data.get("villages", {})
	for meta: Dictionary in Registry.VILLAGES:
		if villages.has(meta.scene_id):
			_add_pin(str(meta.scene_id), _vec(villages[meta.scene_id]), str(meta.village_name),
				"%s・%s　%s職業村莊，由%s駐守" % [meta.region_name, meta.village_name, meta.job_theme, meta.instructor_name],
				meta.accent, 18, 8.0, true)
	if data.has("origin"):
		_add_pin(Registry.SCENE_TUTORIAL, _vec(data.origin), "星環原野", "星環原野　最初抵達的地方，星環引導者在此", Color("#8ab9fa"), 14, 6.0, true)
	if data.has("hub"):
		_add_pin(Registry.SCENE_HUB, _vec(data.hub), "星環城", "星環城　中央主城：共用倉庫、補給商人與通往六村的城門", Color("#7dd3fc"), 22, 10.0, true)

	_you = Control.new()
	_you.name = "WorldMapYou"
	_you.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_you.draw.connect(_draw_you)
	_view.add_child(_you)

func _add_pin(id: String, at: Vector2, title: String, info: String, accent: Color, font_size: int, radius: float, open: bool) -> void:
	var pin := Control.new()
	pin.name = "Pin_" + id
	var half := Vector2(60, 16)
	pin.size = half * 2.0
	pin.position = at * _scale - half
	pin.mouse_filter = Control.MOUSE_FILTER_STOP
	pin.mouse_entered.connect(func(): _info.text = info)
	pin.mouse_exited.connect(_refresh_here)
	var tint := accent if open else accent.lerp(Color("#94a3b8"), 0.45)
	pin.draw.connect(func():
		pin.draw_circle(half, radius + 2.5, Color(0.02, 0.04, 0.09, 0.9))
		pin.draw_circle(half, radius, tint)
		if not open:
			pin.draw_circle(half, radius * 0.5, Color(0.02, 0.04, 0.09, 0.9)))
	var label := _label(font_size, Color("#f8fafc") if open else Color("#cbd5e1"))
	label.text = title
	label.add_theme_color_override("font_outline_color", Color(0.02, 0.04, 0.09, 0.95))
	label.add_theme_constant_override("outline_size", 7)
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.size = Vector2(200, font_size + 8)
	label.position = Vector2(half.x - 100.0, half.y + radius + 1.0)
	pin.add_child(label)
	_view.add_child(pin)
	_pins[id] = at * _scale

func _refresh_here() -> void:
	if not is_instance_valid(_world):
		return
	var here: String = _world.get_scene_display_name()
	if get_marked_scene().is_empty():
		_info.text = "目前位置：%s（不在星環大陸地表上）" % here
	else:
		_info.text = "目前位置：%s　　滑鼠移到地點上可看說明，大地圖不會傳送。" % here
	_update_marker()

func _process(delta: float) -> void:
	if not visible or _you == null:
		return
	_pulse += delta
	_update_marker()

func _update_marker() -> void:
	if _you == null:
		return
	var id := get_marked_scene()
	_you.visible = not id.is_empty()
	if id.is_empty() or not is_instance_valid(_player):
		return
	var offset: Vector2 = (_player.global_position - _world.tile_to_world(_world.CORE_TILE)) / (18.0 * float(_world.TILE_SIZE))
	_you.position = (_pins[id] as Vector2) + offset.clampf(-1.0, 1.0) * WALK_RADIUS
	_you.queue_redraw()

func _draw_you() -> void:
	var lift := Vector2(0, -6.0 - 3.0 * absf(sin(_pulse * 3.0)))
	_you.draw_arc(Vector2.ZERO, 9.0 + 4.0 * absf(sin(_pulse * 2.0)), 0.0, TAU, 28, Color("#ef4444"), 2.5, true)
	var arrow := PackedVector2Array([lift, lift + Vector2(-11, -20), lift + Vector2(11, -20)])
	_you.draw_colored_polygon(arrow, Color("#ef4444"))
	arrow.append(lift)
	_you.draw_polyline(arrow, Color.WHITE, 2.0, true)

func _config() -> Dictionary:
	var node := get_node_or_null("/root/GameConfig")
	return node.get_section("world") if node != null else {}

func _vec(raw: Variant) -> Vector2:
	return Vector2(float(raw[0]), float(raw[1])) if raw is Array and raw.size() >= 2 else Vector2.ZERO

func _label(font_size: int, tint: Color) -> Label:
	var label := Label.new()
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", tint)
	return label
