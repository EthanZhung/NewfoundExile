extends HBoxContainer
## AFX-004: the [潛能重鑄] tab of the forge window. Pick an item, tick the affixes to keep, pay
## reforge stones for new ones. Changes nothing itself: player.reforge_equipment() does.

const Reforge = preload("res://scripts/equipment/reforge.gd")
const Appraisal = preload("res://scripts/equipment/appraisal.gd")
const Enhancement = preload("res://scripts/equipment/enhancement.gd")
const EquipmentInstance = preload("res://scripts/equipment/equipment_instance.gd")

var _player: Node = null
var _entries: Array[Dictionary] = []
var _selected_id := ""
var _locked: Array = [] # indexes of the affixes to keep
var _cooldown_left := 0.0

var _list: ItemList
var _name_lbl: Label
var _affix_box: VBoxContainer
var _cost_lbl: Label
var _need_lbl: Label
var _confirm_btn: Button
var _msg_lbl: Label

func _init() -> void:
	name = "ForgeReforgeTab"
	add_theme_constant_override("separation", 14)
	_list = ItemList.new()
	_list.custom_minimum_size = Vector2(360, 380)
	_list.focus_mode = Control.FOCUS_NONE
	_list.add_theme_font_size_override("font_size", 15)
	_list.item_selected.connect(select_entry)
	add_child(_list)
	var detail := VBoxContainer.new()
	detail.custom_minimum_size = Vector2(390, 380)
	detail.add_theme_constant_override("separation", 6)
	add_child(detail)
	_name_lbl = _label(detail, 18, Color.WHITE)
	_affix_box = VBoxContainer.new()
	_affix_box.custom_minimum_size.y = 190
	_affix_box.add_theme_constant_override("separation", 2)
	detail.add_child(_affix_box)
	_cost_lbl = _label(detail, 16, Color("#e2e8f0"))
	_need_lbl = _label(detail, 15, Color("#fca5a5"))
	_confirm_btn = Button.new()
	_confirm_btn.name = "ReforgeConfirmBtn"
	_confirm_btn.focus_mode = Control.FOCUS_NONE
	_confirm_btn.custom_minimum_size.y = 40
	_confirm_btn.add_theme_font_size_override("font_size", 18)
	_confirm_btn.pressed.connect(func(): press_reforge())
	detail.add_child(_confirm_btn)
	_msg_lbl = _label(detail, 15, Color("#86efac"))
	var note := _label(detail, 13, Color("#94a3b8"))
	note.text = "未鎖定的潛能會全部換新，換掉的無法復原。固定數值依角色目前等級決定。"

func setup(player: Node) -> void:
	_player = player
	_msg_lbl.text = ""

func _process(delta: float) -> void:
	if _cooldown_left > 0.0:
		_cooldown_left -= delta
		if _cooldown_left <= 0.0:
			_refresh_price()

func refresh() -> void:
	if not is_instance_valid(_player):
		return
	_entries.clear()
	_list.clear()
	var keep := -1
	for e: Dictionary in _player.call("list_forge_items"):
		var item: Dictionary = e["item"]
		if not Reforge.is_eligible(item):
			continue
		if str(item["instance_id"]) == _selected_id:
			keep = _entries.size()
		_entries.append(e)
		_list.add_item("%s%s" % ["【已穿戴】" if str(e["where"]) == "equipped" else "【背包】", EquipmentInstance.format_display_name(item)])
		_list.set_item_custom_fg_color(_entries.size() - 1, EquipmentInstance.get_rarity_color(str(item.get("rarity", "common"))))
	if keep < 0:
		_locked.clear()
		_selected_id = ""
		if not _entries.is_empty():
			keep = 0
			_selected_id = str(_entries[0]["item"]["instance_id"])
	if keep >= 0:
		_list.select(keep)
	_refresh_detail()

func get_entries() -> Array[Dictionary]:
	return _entries

func get_selected_entry() -> Dictionary:
	for e: Dictionary in _entries:
		if str(e["item"]["instance_id"]) == _selected_id:
			return e
	return {}

func select_entry(idx: int) -> void:
	if idx < 0 or idx >= _entries.size():
		return
	_list.select(idx)
	_selected_id = str(_entries[idx]["item"]["instance_id"])
	_locked.clear()
	_msg_lbl.text = ""
	_refresh_detail()

func set_affix_locked(idx: int, on: bool) -> void:
	_locked.erase(idx)
	if on:
		_locked.append(idx)
	_refresh_price()

func is_confirm_enabled() -> bool:
	return not _confirm_btn.disabled

func get_text() -> String:
	var parts: PackedStringArray = []
	for c in _affix_box.get_children():
		if not c.is_queued_for_deletion():
			parts.append(str(c.get("text")))
	parts.append_array([_cost_lbl.text, _need_lbl.text, _msg_lbl.text])
	return "\n".join(parts)

func press_reforge() -> Dictionary:
	var e := get_selected_entry()
	if _cooldown_left > 0.0 or e.is_empty():
		return {"ok": false, "reason": "cooldown" if _cooldown_left > 0.0 else "no_selection", "message": ""}
	var item: Dictionary = e["item"]
	_cooldown_left = float(Enhancement.enhancement_config().get("ui_click_cooldown_sec", 0.35))
	var res: Dictionary = _player.call("reforge_equipment", str(e["where"]), e["key"], str(item["instance_id"]), item.get("affixes", []), _locked.duplicate())
	refresh()
	_msg_lbl.text = str(res.get("message", ""))
	_msg_lbl.add_theme_color_override("font_color", Color("#86efac") if bool(res.get("ok", false)) else Color("#fca5a5"))
	return res

func _refresh_detail() -> void:
	for c in _affix_box.get_children():
		c.queue_free()
	var e := get_selected_entry()
	if e.is_empty():
		_name_lbl.text = "背包與身上沒有可重鑄的裝備"
		_refresh_price()
		return
	var item: Dictionary = e["item"]
	_name_lbl.text = EquipmentInstance.format_display_name(item)
	_name_lbl.add_theme_color_override("font_color", EquipmentInstance.get_rarity_color(str(item.get("rarity", "common"))))
	if Appraisal.needs_appraisal(item):
		_label(_affix_box, 15, Color("#fde68a")).text = "潛能：？ × %d" % Reforge.affix_slots(item)
	elif (item.get("affixes", []) as Array).is_empty():
		_label(_affix_box, 15, Color("#fde68a")).text = "目前沒有潛能。重鑄後會得到 %d 條。" % Reforge.affix_slots(item)
	else:
		var affixes: Array = item["affixes"]
		for i in range(affixes.size()):
			var box := CheckBox.new()
			box.text = Appraisal.affix_text(affixes[i])
			box.tooltip_text = "勾選後重鑄時保留這一條"
			box.focus_mode = Control.FOCUS_NONE
			box.add_theme_font_size_override("font_size", 15)
			box.set_pressed_no_signal(_locked.has(i))
			box.toggled.connect(func(on: bool): set_affix_locked(i, on))
			_affix_box.add_child(box)
	_refresh_price()

func _refresh_price() -> void:
	_confirm_btn.text = "重鑄"
	_need_lbl.text = ""
	var e := get_selected_entry()
	if e.is_empty():
		_cost_lbl.text = ""
		_confirm_btn.disabled = true
		return
	var pv := Reforge.preview(e["item"], _locked, int(_player.call("get_item_count", Reforge.ITEM_ID)))
	_cost_lbl.text = "鎖定 %d 條　潛能重鑄石 %d（持有 %d）" % [_locked.size(), int(pv["stones"]), int(pv["stones_owned"])] if bool(pv["ok"]) else ""
	_need_lbl.text = str(pv["message"])
	_confirm_btn.disabled = _cooldown_left > 0.0 or not bool(pv["affordable"])

func _label(parent: Node, font_size: int, col: Color) -> Label:
	var l := Label.new()
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.custom_minimum_size.x = 390
	l.add_theme_font_size_override("font_size", font_size)
	l.add_theme_color_override("font_color", col)
	parent.add_child(l)
	return l
