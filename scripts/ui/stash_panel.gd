class_name StashPanel
extends PanelContainer

const EquipmentInstance = preload("res://scripts/equipment/equipment_instance.gd")

signal deposit_requested(inv_index: int)
signal withdraw_requested(stash_index: int)
signal close_requested

var _status_lbl: Label
var _stash_list: VBoxContainer
var _bag_list: VBoxContainer
var _shown_hash := 0 # contents the rows were built from

func _init() -> void:
	name = "StashPanel"
	_build_ui()

func _build_ui() -> void:
	_style_panel(self, Color(0.06, 0.09, 0.15, 0.96), Color("#38bdf8"), 2, 10, 18, 16)

	var body := VBoxContainer.new()
	body.add_theme_constant_override("separation", 10)
	add_child(body)

	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 12)
	body.add_child(head)

	var title := Label.new()
	title.text = "帳號共用倉庫（全帳號 3 角色共享）"
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title.add_theme_font_size_override("font_size", 22)
	title.add_theme_color_override("font_color", Color("#5eead4"))
	head.add_child(title)

	var close_btn := Button.new()
	close_btn.text = "關閉"
	close_btn.focus_mode = Control.FOCUS_NONE
	close_btn.add_theme_font_size_override("font_size", 15)
	_style_button(close_btn, Color("#2a1b24"), Color("#452735"), Color("#fb7185"))
	close_btn.pressed.connect(func(): close_requested.emit())
	head.add_child(close_btn)

	_status_lbl = Label.new()
	_status_lbl.name = "StashStatusLabel"
	_status_lbl.text = "點擊「存入」或「取出」以在同帳號角色間共享物品。"
	_status_lbl.add_theme_font_size_override("font_size", 14)
	_status_lbl.add_theme_color_override("font_color", Color("#cbd5e1"))
	body.add_child(_status_lbl)

	var cols := HBoxContainer.new()
	cols.add_theme_constant_override("separation", 16)
	cols.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body.add_child(cols)

	var left_col := VBoxContainer.new()
	left_col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	left_col.size_flags_vertical = Control.SIZE_EXPAND_FILL
	left_col.add_theme_constant_override("separation", 6)
	cols.add_child(left_col)

	var stash_hdr := Label.new()
	stash_hdr.text = "共用倉庫物品"
	stash_hdr.add_theme_font_size_override("font_size", 16)
	stash_hdr.add_theme_color_override("font_color", Color("#7dd3fc"))
	left_col.add_child(stash_hdr)

	var stash_scroll := ScrollContainer.new()
	stash_scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	stash_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	left_col.add_child(stash_scroll)

	_stash_list = VBoxContainer.new()
	_stash_list.name = "StashList"
	_stash_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_stash_list.add_theme_constant_override("separation", 6)
	stash_scroll.add_child(_stash_list)

	var right_col := VBoxContainer.new()
	right_col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right_col.size_flags_vertical = Control.SIZE_EXPAND_FILL
	right_col.add_theme_constant_override("separation", 6)
	cols.add_child(right_col)

	var bag_hdr := Label.new()
	bag_hdr.text = "角色背包物品"
	bag_hdr.add_theme_font_size_override("font_size", 16)
	bag_hdr.add_theme_color_override("font_color", Color("#fde047"))
	right_col.add_child(bag_hdr)

	var bag_scroll := ScrollContainer.new()
	bag_scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bag_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	right_col.add_child(bag_scroll)

	_bag_list = VBoxContainer.new()
	_bag_list.name = "BagDepositList"
	_bag_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_bag_list.add_theme_constant_override("separation", 6)
	bag_scroll.add_child(_bag_list)

func set_status(msg: String, is_error: bool = false) -> void:
	if _status_lbl == null:
		return
	_status_lbl.text = msg
	_status_lbl.add_theme_color_override("font_color", Color("#fca5a5") if is_error else Color("#86efac"))

func _clear_container(box: VBoxContainer) -> void:
	for child in box.get_children():
		box.remove_child(child)
		child.queue_free()

func refresh_view(stash_items: Array, player_slots: Array) -> void:
	# One deposit asks for several refreshes; hundreds of rows are only rebuilt on a real change.
	var contents := [stash_items, player_slots].hash()
	if contents == _shown_hash and _bag_list.get_child_count() > 0:
		return
	_shown_hash = contents
	_clear_container(_stash_list)
	_clear_container(_bag_list)

	if stash_items.is_empty():
		var empty_stash := Label.new()
		empty_stash.text = "共用倉庫目前沒有物品"
		empty_stash.add_theme_font_size_override("font_size", 14)
		empty_stash.add_theme_color_override("font_color", Color("#94a3b8"))
		_stash_list.add_child(empty_stash)
	else:
		for idx in range(stash_items.size()):
			var entry: Variant = stash_items[idx]
			if not (entry is Dictionary) or (entry as Dictionary).is_empty():
				continue
			var item_dict := entry as Dictionary
			var item_id := str(item_dict.get("id", ""))
			var cnt := int(item_dict.get("count", 1))
			var captured_stash_idx := idx
			var row := _make_item_row(item_dict, item_id, cnt, "", "取出", "StashWithdrawBtn_%d" % idx, Color("#14532d"), Color("#166534"), Color("#4ade80"), func(): withdraw_requested.emit(captured_stash_idx))
			_stash_list.add_child(row)

	var bag_count := 0
	for slot_idx in range(1, player_slots.size()):
		var slot_entry: Variant = player_slots[slot_idx]
		if not (slot_entry is Dictionary) or (slot_entry as Dictionary).is_empty():
			continue
		bag_count += 1
		var item_dict := slot_entry as Dictionary
		var item_id := str(item_dict.get("id", ""))
		var cnt := int(item_dict.get("count", 1))
		var loc := "快捷%d" % (slot_idx + 1) if slot_idx < 8 else "背包"
		var captured_idx := slot_idx
		var row := _make_item_row(item_dict, item_id, cnt, loc, "存入", "StashDepositBtn_%d" % slot_idx, Color("#0f2b46"), Color("#164066"), Color("#38bdf8"), func(): deposit_requested.emit(captured_idx))
		_bag_list.add_child(row)

	if bag_count == 0:
		var empty_bag := Label.new()
		empty_bag.text = "背包內沒有可存入的物品"
		empty_bag.add_theme_font_size_override("font_size", 14)
		empty_bag.add_theme_color_override("font_color", Color("#94a3b8"))
		_bag_list.add_child(empty_bag)

func _make_item_row(item_dict: Dictionary, item_id: String, count: int, location_tag: String, btn_text: String, btn_name: String, bg_col: Color, hover_col: Color, border_col: Color, callback: Callable) -> PanelContainer:
	var info := ItemDB.get_item(item_id)
	var is_eq := EquipmentInstance.is_equipment_entry(item_dict)
	var rarity_col := EquipmentInstance.get_display_color(str(item_dict.get("rarity", "common")), 0.0, EquipmentInstance.reduced_ancient_vfx) if is_eq else Color("#f8fafc")
	var row := PanelContainer.new()
	_style_panel(row, Color(0.10, 0.14, 0.22, 0.94), rarity_col if is_eq else Color("#334155"), 1, 6, 8, 6)

	var hb := HBoxContainer.new()
	hb.add_theme_constant_override("separation", 10)
	row.add_child(hb)

	var ic := TextureRect.new()
	ic.texture = PixelArt.get_tex(str(info.get("icon", "item_berry")))
	ic.custom_minimum_size = Vector2(32, 32)
	ic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	ic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	ic.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	hb.add_child(ic)

	var lbl := Label.new()
	lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var display_name := EquipmentInstance.format_display_name(item_dict) if is_eq else str(info.get("name", item_id))
	var qty_str := " ×%d" % count if count > 1 else ""
	var loc_str := "（%s）" % location_tag if location_tag != "" else ""
	lbl.text = "%s%s%s" % [display_name, qty_str, loc_str]
	lbl.add_theme_font_size_override("font_size", 15)
	lbl.add_theme_color_override("font_color", rarity_col)
	hb.add_child(lbl)

	var btn := Button.new()
	btn.name = btn_name
	btn.text = btn_text
	btn.focus_mode = Control.FOCUS_NONE
	btn.custom_minimum_size = Vector2(74, 32)
	btn.add_theme_font_size_override("font_size", 14)
	_style_button(btn, bg_col, hover_col, border_col)
	btn.pressed.connect(callback)
	hb.add_child(btn)

	return row

func _style_panel(panel: PanelContainer, bg_col: Color, border_col: Color, bw: int = 2, rad: int = 6, pad_x: int = 8, pad_y: int = 6) -> void:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg_col
	sb.border_color = border_col
	sb.set_border_width_all(bw)
	sb.set_corner_radius_all(rad)
	sb.content_margin_left = pad_x
	sb.content_margin_right = pad_x
	sb.content_margin_top = pad_y
	sb.content_margin_bottom = pad_y
	panel.add_theme_stylebox_override("panel", sb)

func _style_button(btn: Button, bg_col: Color, hover_col: Color, border_col: Color) -> void:
	var normal := StyleBoxFlat.new()
	normal.bg_color = bg_col
	normal.border_color = border_col
	normal.set_border_width_all(1)
	normal.set_corner_radius_all(5)
	normal.content_margin_left = 10
	normal.content_margin_right = 10
	normal.content_margin_top = 4
	normal.content_margin_bottom = 4
	btn.add_theme_stylebox_override("normal", normal)

	var hover := normal.duplicate() as StyleBoxFlat
	hover.bg_color = hover_col
	btn.add_theme_stylebox_override("hover", hover)

	var pressed := normal.duplicate() as StyleBoxFlat
	pressed.bg_color = bg_col.darkened(0.2)
	btn.add_theme_stylebox_override("pressed", pressed)
	btn.add_theme_color_override("font_color", Color("#f8fafc"))
