extends Button

signal item_right_clicked(slot: int)
signal item_dropped(source: int, target: int)

var slot_index := -1
var can_drag: Callable

func _gui_input(event: InputEvent) -> void:
	if slot_index >= 0 and event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_RIGHT and event.pressed:
		item_right_clicked.emit(slot_index)
		accept_event()

func _get_drag_data(_at_position: Vector2) -> Variant:
	if slot_index < 1 or not can_drag.is_valid() or not can_drag.call():
		return null
	var preview := TextureRect.new()
	preview.texture = get_meta("preview_texture")
	preview.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	preview.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	preview.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	preview.size = Vector2(42, 42)
	set_drag_preview(preview)
	return {"inventory_slot": slot_index}

func _can_drop_data(_at_position: Vector2, data: Variant) -> bool:
	return slot_index > 0 and data is Dictionary and data.get("inventory_slot", -1) is int and data.get("inventory_slot", -1) > 0

func _drop_data(_at_position: Vector2, data: Variant) -> void:
	item_dropped.emit(int(data.inventory_slot), slot_index)
