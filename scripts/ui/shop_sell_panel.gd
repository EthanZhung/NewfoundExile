extends VBoxContainer
## SHOP-001: the sell side of the merchant window. Every row can be sold on its own; ticked rows
## are sold together. A sale cannot be undone, so the bulk button asks for a second press.
## Changes nothing itself: player.sell_slot_item() and player.sell_entries() do.

const Player = preload("res://scripts/player.gd")
const EquipmentInstance = preload("res://scripts/equipment/equipment_instance.gd")

static var _empty_box_tex: ImageTexture
static var _styles := {} # shared by every button here

var _player: Node = null
var _entries: Array[Dictionary] = [] # {key, slot, id, instance_id, count, total, bag_gear, rarity, locked, enhanced}
var _checked := {} # key -> true
var _signature := "" # what the ticked rows were at the last refresh
var _shown_hash := 0 # bag contents the rows were built from
var _armed := false # first press done, waiting for the confirming one

var _quality_btns := {} # rarity id -> Button
var _rows: VBoxContainer
var _summary_lbl: Label
var _confirm_btn: Button
var _msg_lbl: Label

func _init() -> void:
	name = "ShopSellPanel"
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	size_flags_vertical = Control.SIZE_EXPAND_FILL
	size_flags_stretch_ratio = 1.5
	add_theme_constant_override("separation", 6)
	_label(self, 16, Color("#fbbf24")).text = "出售背包與快捷欄物品（不含第 1 欄職業武器）"
	var bar := HBoxContainer.new()
	bar.add_theme_constant_override("separation", 4)
	add_child(bar)
	_label(bar, 14, Color("#cbd5e1")).text = "勾選品質："
	for rarity: String in EquipmentInstance.RARITY_ORDER:
		_quality_btns[rarity] = _button(bar, str(EquipmentInstance.get_rarity_meta(rarity).get("name", rarity)),
			EquipmentInstance.get_rarity_color(rarity), func(): toggle_quality(rarity))
	_button(bar, "全部取消", Color("#e2e8f0"), clear_checked)
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	add_child(scroll)
	_rows = VBoxContainer.new()
	_rows.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_rows.add_theme_constant_override("separation", 4)
	scroll.add_child(_rows)
	_summary_lbl = _label(self, 16, Color("#e2e8f0"))
	_confirm_btn = _button(self, "", Color("#fde047"), func(): press_sell())
	_confirm_btn.name = "ShopSellCheckedBtn"
	_confirm_btn.custom_minimum_size.y = 38
	_confirm_btn.add_theme_font_size_override("font_size", 17)
	_msg_lbl = _label(self, 14, Color("#86efac"))
	_label(self, 13, Color("#94a3b8")).text = "品質按鈕只勾背包裡的裝備，不勾鎖定或強化過的。售價不計算強化等級。"

func setup(player: Node) -> void:
	_player = player

## Forgets ticks and messages; called when the merchant window opens.
func reset() -> void:
	_selection_edited_to({})

func refresh() -> void:
	if not is_instance_valid(_player):
		return
	var slots: Array = _player.get("slots")
	# A sale or an opened window asks for several refreshes; 247 rows are only rebuilt on a real change.
	var bag_hash := slots.hash()
	if bag_hash == _shown_hash and _rows.get_child_count() > 0:
		return
	_shown_hash = bag_hash
	for c in _rows.get_children():
		_rows.remove_child(c)
		c.queue_free()
	_entries.clear()
	var still := {}
	for i in range(1, slots.size()):
		var item: Dictionary = slots[i]
		if item.is_empty():
			continue
		var unit_price := ItemDB.get_sell_price_for_entry(item)
		if unit_price <= 0:
			continue
		var instance_id := str(item.get("instance_id", ""))
		var count := int(item.get("count", 1))
		var gear := EquipmentInstance.is_equipment_entry(item)
		var e := {
			"key": instance_id if instance_id != "" else "%d:%s" % [i, item["id"]],
			"slot": i, "id": str(item["id"]), "instance_id": instance_id, "count": count,
			"total": unit_price * count,
			"bag_gear": gear and i >= Player.BACKPACK_START,
			"rarity": EquipmentInstance.normalize_rarity_id(str(item.get("rarity", "common"))) if gear else "",
			"locked": bool(item.get("locked", false)),
			"enhanced": int(item.get("enhance_level", 0)) > 0,
		}
		_entries.append(e)
		if _checked.has(e["key"]) and not e["locked"]:
			still[e["key"]] = true
		_add_row(e, item, unit_price, still.has(e["key"]))
	_checked = still
	if _entries.is_empty():
		_label(_rows, 14, Color("#94a3b8")).text = "目前沒有可出售的物品。"
	# The bag changed under the confirm question (a stack grew, something was used): ask again.
	if _checked_signature() != _signature:
		_armed = false
	_refresh_summary()

func _add_row(e: Dictionary, item: Dictionary, unit_price: int, checked: bool) -> void:
	var gear: bool = e["rarity"] != ""
	var info := ItemDB.get_item(e["id"])
	var col := EquipmentInstance.get_rarity_color(e["rarity"]) if gear else Color("#f8fafc")
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	_rows.add_child(row)
	var box := CheckBox.new()
	box.focus_mode = Control.FOCUS_NONE
	box.disabled = e["locked"]
	box.set_pressed_no_signal(checked)
	box.add_theme_icon_override("unchecked", _empty_box())
	box.add_theme_icon_override("unchecked_disabled", _empty_box())
	box.toggled.connect(func(on: bool): set_checked(e["key"], on))
	row.add_child(box)
	e["box"] = box
	var ic := TextureRect.new()
	ic.texture = PixelArt.get_tex(str(info.get("icon", "item_berry")))
	ic.custom_minimum_size = Vector2(32, 32)
	ic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	ic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	ic.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	row.add_child(ic)
	var lbl := _label(row, 14, col)
	lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	lbl.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART # long names must not push the sell button out
	var slot: int = e["slot"]
	var loc := "快捷%d" % (slot + 1) if slot < Player.BACKPACK_START else "第%d頁" % ((slot - Player.BACKPACK_START) / Player.BACKPACK_PAGE_SIZE + 1)
	lbl.text = "%s ×%d（%s・單價 %d G）" % [EquipmentInstance.format_display_name(item) if gear else str(info.get("name", e["id"])), e["count"], loc, unit_price]
	if e["locked"]:
		_label(row, 14, Color("#fbbf24")).text = "已鎖定"
		return
	_button(row, "賣1 (+%dG)" % unit_price, Color("#fcd34d"), func(): _player.call("sell_slot_item", slot, false))
	if int(e["count"]) > 1:
		_button(row, "全賣 (+%dG)" % int(e["total"]), Color("#fcd34d"), func(): _player.call("sell_slot_item", slot, true))

func get_entries() -> Array[Dictionary]:
	return _entries

func get_checked() -> Array:
	return _checked.keys()

func get_text() -> String:
	return "%s\n%s\n%s" % [_summary_lbl.text, _confirm_btn.text, _msg_lbl.text]

func is_confirm_enabled() -> bool:
	return not _confirm_btn.disabled

func set_checked(key: String, on: bool) -> void:
	if on:
		_checked[key] = true
	else:
		_checked.erase(key)
	_selection_edited()

## Ticks every bag item of one quality that is neither locked nor enhanced; clears them when all
## of those are ticked already.
func toggle_quality(rarity: String) -> void:
	var keys: Array = []
	var all_on := true
	for e: Dictionary in _entries:
		if e["bag_gear"] and e["rarity"] == rarity and not e["locked"] and not e["enhanced"]:
			keys.append(e["key"])
			all_on = all_on and _checked.has(e["key"])
	for key: String in keys:
		if all_on:
			_checked.erase(key)
		else:
			_checked[key] = true
	_selection_edited()

func clear_checked() -> void:
	_selection_edited_to({})

func press_sell() -> Dictionary:
	if _checked.is_empty():
		return {"ok": false, "reason": "no_selection", "message": ""}
	if not _armed:
		_armed = true
		_refresh_summary()
		return {"ok": false, "reason": "confirm", "message": ""}
	_armed = false
	var requests: Array = _entries.filter(func(e: Dictionary) -> bool: return _checked.has(e["key"]))
	var res: Dictionary = _player.call("sell_entries", requests)
	refresh()
	_msg_lbl.text = str(res.get("message", ""))
	_msg_lbl.add_theme_color_override("font_color", Color("#86efac") if bool(res.get("ok", false)) else Color("#fca5a5"))
	return res

func _selection_edited_to(checked: Dictionary) -> void:
	_checked = checked
	_selection_edited()

func _selection_edited() -> void:
	_armed = false
	_msg_lbl.text = ""
	for e: Dictionary in _entries:
		(e["box"] as CheckBox).set_pressed_no_signal(_checked.has(e["key"]))
	_refresh_summary()

func _checked_signature() -> String:
	var parts: PackedStringArray = []
	for e: Dictionary in _entries:
		if _checked.has(e["key"]):
			parts.append("%s=%d" % [e["key"], e["total"]])
	return ";".join(parts)

func _refresh_summary() -> void:
	_signature = _checked_signature()
	var total := 0
	var enhanced := 0
	for e: Dictionary in _entries:
		if _checked.has(e["key"]):
			total += int(e["total"])
			enhanced += 1 if e["enhanced"] else 0
	_summary_lbl.text = "已勾選 %d 格，可賣 %d G" % [_checked.size(), total]
	if enhanced > 0:
		_summary_lbl.text += "（其中 %d 件已強化）" % enhanced
	_confirm_btn.disabled = _checked.is_empty()
	_confirm_btn.text = "再按一次確認，賣出後拿不回來" if _armed else "賣出勾選的物品"

## The theme's empty check box is nearly invisible on this dark window.
static func _empty_box() -> ImageTexture:
	if _empty_box_tex == null:
		var img := Image.create(16, 16, false, Image.FORMAT_RGBA8)
		img.fill_rect(Rect2i(1, 1, 14, 14), Color("#94a3b8"))
		img.fill_rect(Rect2i(2, 2, 12, 12), Color("#0f172a"))
		_empty_box_tex = ImageTexture.create_from_image(img)
	return _empty_box_tex

static func _box_style(bg: String, border: String) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(bg)
	sb.border_color = Color(border)
	sb.set_border_width_all(1)
	sb.set_corner_radius_all(4)
	sb.content_margin_left = 8
	sb.content_margin_right = 8
	sb.content_margin_top = 3
	sb.content_margin_bottom = 3
	return sb

func _button(parent: Node, text: String, col: Color, callback: Callable) -> Button:
	var b := Button.new()
	b.text = text
	b.focus_mode = Control.FOCUS_NONE
	b.add_theme_font_size_override("font_size", 13)
	b.add_theme_color_override("font_color", col)
	if _styles.is_empty():
		_styles = {
			"normal": _box_style("#1e293b", "#475569"), "hover": _box_style("#334155", "#94a3b8"),
			"pressed": _box_style("#422006", "#fbbf24"), "disabled": _box_style("#111827", "#1f2937"),
		}
	for state: String in _styles:
		b.add_theme_stylebox_override(state, _styles[state])
	b.pressed.connect(callback)
	parent.add_child(b)
	return b

func _label(parent: Node, font_size: int, col: Color) -> Label:
	var l := Label.new()
	l.add_theme_font_size_override("font_size", font_size)
	l.add_theme_color_override("font_color", col)
	parent.add_child(l)
	return l
