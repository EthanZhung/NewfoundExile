extends VBoxContainer
## DIS-001: the [分解] tab of the forge window. Tick bag items (or a whole quality at once) and
## turn them into enhancement and reforge stones. Dismantling cannot be undone, so the button
## asks for a second press. Changes nothing itself: player.dismantle_equipment() does.

const Reforge = preload("res://scripts/equipment/reforge.gd")
const EquipmentInstance = preload("res://scripts/equipment/equipment_instance.gd")

var _player: Node = null
var _entries: Array[Dictionary] = []
var _checked := {} # instance_id -> true
var _armed := false # first press done, waiting for the confirming one

var _quality_btns := {} # rarity id -> Button
var _rows: VBoxContainer
var _summary_lbl: Label
var _confirm_btn: Button
var _msg_lbl: Label

func _init() -> void:
	name = "ForgeDismantleTab"
	custom_minimum_size = Vector2(764, 380)
	add_theme_constant_override("separation", 8)
	var bar := HBoxContainer.new()
	bar.add_theme_constant_override("separation", 6)
	add_child(bar)
	_label(bar, 15, Color("#cbd5e1")).text = "勾選品質："
	for rarity: String in EquipmentInstance.RARITY_ORDER:
		var b := Button.new()
		b.text = str(EquipmentInstance.get_rarity_meta(rarity).get("name", rarity))
		b.focus_mode = Control.FOCUS_NONE
		b.custom_minimum_size = Vector2(76, 30)
		b.add_theme_font_size_override("font_size", 15)
		b.add_theme_color_override("font_color", EquipmentInstance.get_rarity_color(rarity))
		b.pressed.connect(func(): toggle_quality(rarity))
		bar.add_child(b)
		_quality_btns[rarity] = b
	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size.y = 240
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	add_child(scroll)
	_rows = VBoxContainer.new()
	_rows.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(_rows)
	_summary_lbl = _label(self, 16, Color("#e2e8f0"))
	_confirm_btn = Button.new()
	_confirm_btn.name = "DismantleConfirmBtn"
	_confirm_btn.focus_mode = Control.FOCUS_NONE
	_confirm_btn.custom_minimum_size.y = 40
	_confirm_btn.add_theme_font_size_override("font_size", 18)
	_confirm_btn.pressed.connect(func(): press_dismantle())
	add_child(_confirm_btn)
	_msg_lbl = _label(self, 15, Color("#86efac"))
	_label(self, 13, Color("#94a3b8")).text = "只列出背包裡的裝備，穿戴中的不會被分解。鎖定的裝備無法分解或出售。強化用掉的材料不會退回。"

func setup(player: Node) -> void:
	_player = player
	_checked.clear()
	_armed = false
	_msg_lbl.text = ""

func refresh() -> void:
	if not is_instance_valid(_player):
		return
	_entries.clear()
	var still := {}
	for c in _rows.get_children():
		c.queue_free()
	for e: Dictionary in _player.call("list_forge_items"):
		var item: Dictionary = e["item"]
		if str(e["where"]) != "bag" or not Reforge.is_eligible(item):
			continue
		_entries.append(e)
		var id := str(item["instance_id"])
		if _checked.has(id) and not bool(item.get("locked", false)):
			still[id] = true
		_add_row(e, still.has(id))
	if still.size() != _checked.size():
		_armed = false
	_checked = still
	if _entries.is_empty():
		_label(_rows, 15, Color("#94a3b8")).text = "背包裡沒有可分解的裝備"
	_refresh_summary()

func _add_row(e: Dictionary, checked: bool) -> void:
	var item: Dictionary = e["item"]
	var id := str(item["instance_id"])
	var locked := bool(item.get("locked", false))
	var row := HBoxContainer.new()
	_rows.add_child(row)
	var box := CheckBox.new()
	box.text = "%s　→　各 %d 顆" % [EquipmentInstance.format_display_name(item), Reforge.dismantle_yield(item)]
	box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	box.focus_mode = Control.FOCUS_NONE
	box.disabled = locked
	box.set_pressed_no_signal(checked)
	box.add_theme_font_size_override("font_size", 15)
	box.add_theme_color_override("font_color", EquipmentInstance.get_rarity_color(str(item.get("rarity", "common"))))
	box.toggled.connect(func(on: bool): set_checked(id, on))
	row.add_child(box)
	var lock := Button.new()
	lock.text = "解除鎖定" if locked else "鎖定"
	lock.focus_mode = Control.FOCUS_NONE
	lock.custom_minimum_size.x = 90
	lock.add_theme_font_size_override("font_size", 14)
	lock.pressed.connect(func(): _player.call("set_equipment_locked", str(e["where"]), e["key"], id, not locked))
	row.add_child(lock)

func get_entries() -> Array[Dictionary]:
	return _entries

func get_checked() -> Array:
	return _checked.keys()

func get_text() -> String:
	return "%s\n%s\n%s" % [_summary_lbl.text, _confirm_btn.text, _msg_lbl.text]

func is_confirm_enabled() -> bool:
	return not _confirm_btn.disabled

func set_checked(id: String, on: bool) -> void:
	if on:
		_checked[id] = true
	else:
		_checked.erase(id)
	_armed = false
	_msg_lbl.text = ""
	_refresh_summary()

## Ticks every unlocked item of one quality, or clears them when all are ticked already.
func toggle_quality(rarity: String) -> void:
	var ids: Array = []
	var all_on := true
	for e: Dictionary in _entries:
		var item: Dictionary = e["item"]
		if str(item.get("rarity", "")) == rarity and not bool(item.get("locked", false)):
			ids.append(str(item["instance_id"]))
			all_on = all_on and _checked.has(ids[-1])
	for id: String in ids:
		if all_on:
			_checked.erase(id)
		else:
			_checked[id] = true
	_armed = false
	_msg_lbl.text = ""
	refresh()

func press_dismantle() -> Dictionary:
	if _checked.is_empty():
		return {"ok": false, "reason": "no_selection", "message": ""}
	if not _armed:
		_armed = true
		_refresh_summary()
		return {"ok": false, "reason": "confirm", "message": ""}
	_armed = false
	var res: Dictionary = _player.call("dismantle_equipment", _checked.keys())
	refresh()
	_msg_lbl.text = str(res.get("message", ""))
	_msg_lbl.add_theme_color_override("font_color", Color("#86efac") if bool(res.get("ok", false)) else Color("#fca5a5"))
	return res

func _refresh_summary() -> void:
	var stones := 0
	var enhanced := 0
	for e: Dictionary in _entries:
		if _checked.has(str(e["item"]["instance_id"])):
			stones += Reforge.dismantle_yield(e["item"])
			enhanced += 1 if int(e["item"].get("enhance_level", 0)) > 0 else 0
	_summary_lbl.text = "已勾選 %d 件，可得強化石 %d、潛能重鑄石 %d" % [_checked.size(), stones, stones]
	if enhanced > 0:
		_summary_lbl.text += "（其中 %d 件已強化）" % enhanced
	_confirm_btn.disabled = _checked.is_empty()
	_confirm_btn.text = "再按一次確認，分解後無法復原" if _armed else "分解"

func _label(parent: Node, font_size: int, col: Color) -> Label:
	var l := Label.new()
	l.add_theme_font_size_override("font_size", font_size)
	l.add_theme_color_override("font_color", col)
	parent.add_child(l)
	return l
