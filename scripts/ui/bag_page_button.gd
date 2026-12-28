extends Button
## BAG-001: tab of one backpack page. Holding a dragged item over it opens that page; letting go
## on the tab itself puts the item on that page.

signal drag_hovered
signal item_dropped(source: int)

const HOVER_SEC := 0.35

var _hover_left := -1.0

func _can_drop_data(_at_position: Vector2, data: Variant) -> bool:
	var ok: bool = data is Dictionary and data.get("inventory_slot", -1) is int and int(data["inventory_slot"]) > 0
	if ok and _hover_left < 0.0 and not button_pressed:
		_hover_left = HOVER_SEC
	return ok

func _drop_data(_at_position: Vector2, data: Variant) -> void:
	_hover_left = -1.0
	item_dropped.emit(int(data.inventory_slot))

func _process(delta: float) -> void:
	if _hover_left < 0.0:
		return
	if not get_viewport().gui_is_dragging() or not get_global_rect().has_point(get_global_mouse_position()):
		_hover_left = -1.0
		return
	_hover_left -= delta
	if _hover_left < 0.0:
		_hover_left = -1.0
		drag_hovered.emit()
