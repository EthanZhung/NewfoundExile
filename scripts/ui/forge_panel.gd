extends PanelContainer
## ENH-003: forge window opened with the toggle_forge key (default O). Three tabs as in the spec
## (5.3): [強化] is built here; [潛能重鑄] and [分解] are forge_reforge_tab / forge_dismantle_tab.
## The panel never changes items itself: it shows Enhancement.preview() and asks
## player.enhance_equipment(), which checks and commits everything in one step.

signal close_requested

const Enhancement = preload("res://scripts/equipment/enhancement.gd")
const EquipmentInstance = preload("res://scripts/equipment/equipment_instance.gd")
const ReforgeTab = preload("res://scripts/ui/forge_reforge_tab.gd")
const DismantleTab = preload("res://scripts/ui/forge_dismantle_tab.gd")

const STAT_LABELS := {
	"attack": "攻擊力", "max_hp": "HP", "defense": "防禦力", "hit": "命中值", "evasion": "迴避值",
}
const TAB_ENHANCE := 0
const TAB_REFORGE := 1
const TAB_DISMANTLE := 2

var _player: Node = null
var _entries: Array[Dictionary] = []
var _selected_id := "" # instance_id of the selected item, kept across refreshes
var _tab := TAB_ENHANCE
var _cooldown_left := 0.0

var _close_btn: Button
var _tab_btns: Array[Button] = []
var _enhance_box: HBoxContainer
var reforge_tab: HBoxContainer
var dismantle_tab: VBoxContainer
var _list: ItemList
var _name_lbl: Label
var _level_lbl: Label
var _stats_lbl: RichTextLabel
var _cost_lbl: RichTextLabel
var _need_lbl: Label
var _confirm_btn: Button
var _msg_lbl: Label

func _init() -> void:
	name = "ForgePanel"
	mouse_filter = Control.MOUSE_FILTER_STOP
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.06, 0.08, 0.13, 0.97)
	style.border_color = Color("#f59e0b")
	style.set_border_width_all(2)
	style.set_corner_radius_all(10)
	style.content_margin_left = 16
	style.content_margin_right = 16
	style.content_margin_top = 12
	style.content_margin_bottom = 12
	add_theme_stylebox_override("panel", style)

	var body := VBoxContainer.new()
	body.add_theme_constant_override("separation", 8)
	add_child(body)

	var head := HBoxContainer.new()
	body.add_child(head)
	var title := _label(22, Color("#fcd34d"))
	title.text = "強化鍛造"
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(title)
	_close_btn = Button.new()
	_close_btn.name = "ForgeCloseBtn"
	_close_btn.focus_mode = Control.FOCUS_NONE
	_close_btn.add_theme_font_size_override("font_size", 15)
	_close_btn.pressed.connect(func(): close_requested.emit())
	head.add_child(_close_btn)

	var tabs := HBoxContainer.new()
	tabs.add_theme_constant_override("separation", 6)
	body.add_child(tabs)
	for t: String in ["強化", "潛能重鑄", "分解"]:
		var b := Button.new()
		b.text = t
		b.toggle_mode = true
		b.focus_mode = Control.FOCUS_NONE
		b.custom_minimum_size = Vector2(110, 32)
		b.add_theme_font_size_override("font_size", 16)
		var idx := _tab_btns.size()
		b.pressed.connect(func(): set_tab(idx))
		tabs.add_child(b)
		_tab_btns.append(b)

	# The engine's empty checkbox is nearly invisible on this dark panel.
	var box := Image.create_empty(16, 16, false, Image.FORMAT_RGBA8)
	box.fill_rect(Rect2i(1, 1, 14, 14), Color("#94a3b8"))
	box.fill_rect(Rect2i(2, 2, 12, 12), Color("#1e293b"))
	theme = Theme.new()
	theme.set_icon("unchecked", "CheckBox", ImageTexture.create_from_image(box))
	reforge_tab = ReforgeTab.new()
	body.add_child(reforge_tab)
	dismantle_tab = DismantleTab.new()
	body.add_child(dismantle_tab)

	_enhance_box = HBoxContainer.new()
	_enhance_box.add_theme_constant_override("separation", 14)
	body.add_child(_enhance_box)

	_list = ItemList.new()
	_list.name = "ForgeItemList"
	_list.custom_minimum_size = Vector2(360, 380)
	_list.focus_mode = Control.FOCUS_NONE
	_list.add_theme_font_size_override("font_size", 15)
	_list.item_selected.connect(_on_item_selected)
	_enhance_box.add_child(_list)

	var detail := VBoxContainer.new()
	detail.custom_minimum_size = Vector2(390, 380)
	detail.add_theme_constant_override("separation", 6)
	_enhance_box.add_child(detail)
	_name_lbl = _label(18, Color.WHITE)
	_name_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_name_lbl.custom_minimum_size.x = 390
	detail.add_child(_name_lbl)
	_level_lbl = _label(26, Color("#fde68a"))
	detail.add_child(_level_lbl)
	_stats_lbl = _rich(150)
	detail.add_child(_stats_lbl)
	_cost_lbl = _rich(64)
	detail.add_child(_cost_lbl)
	_need_lbl = _label(15, Color("#fca5a5"))
	_need_lbl.name = "ForgeNeed"
	_need_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_need_lbl.custom_minimum_size.x = 390
	detail.add_child(_need_lbl)
	_confirm_btn = Button.new()
	_confirm_btn.name = "ForgeConfirmBtn"
	_confirm_btn.focus_mode = Control.FOCUS_NONE
	_confirm_btn.custom_minimum_size = Vector2(0, 40)
	_confirm_btn.add_theme_font_size_override("font_size", 18)
	_confirm_btn.pressed.connect(func(): press_enhance())
	detail.add_child(_confirm_btn)
	_msg_lbl = _label(15, Color("#cbd5e1"))
	_msg_lbl.name = "ForgeMessage"
	_msg_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_msg_lbl.custom_minimum_size.x = 390
	detail.add_child(_msg_lbl)
	var note := _label(13, Color("#94a3b8"))
	note.text = "強化 100% 成功，不會降級或損壞。每 10 級費用加倍。裝備等級就是強化上限。"
	note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	note.custom_minimum_size.x = 390
	detail.add_child(note)
	set_tab(TAB_ENHANCE)

func setup(player: Node, key_label: String) -> void:
	if _player != player:
		_player = player
		if is_instance_valid(_player):
			# Stones picked up, gold spent or gear swapped while the window is open.
			_player.connect("inventory_changed", _on_player_changed)
			_player.connect("progression_changed", _on_player_changed.unbind(4))
			_player.connect("equipment_changed", _on_player_changed.unbind(1))
	_close_btn.text = "關閉 (%s)" % key_label
	_msg_lbl.text = ""
	reforge_tab.call("setup", _player)
	dismantle_tab.call("setup", _player)
	refresh()
	_fit.call_deferred()

## Shrinks the window to its content and centres it (wrapped labels can report a tall minimum
## size before their width is known, and a container never shrinks back by itself).
func _fit() -> void:
	reset_size()
	var vp := get_viewport_rect().size
	position = ((vp - size) * 0.5).floor()

func _process(delta: float) -> void:
	if _cooldown_left > 0.0:
		_cooldown_left = maxf(0.0, _cooldown_left - delta)
		if _cooldown_left <= 0.0 and visible:
			_refresh_detail()

func set_tab(idx: int) -> void:
	_tab = clampi(idx, TAB_ENHANCE, TAB_DISMANTLE)
	for i in range(_tab_btns.size()):
		_tab_btns[i].button_pressed = i == _tab
	_enhance_box.visible = _tab == TAB_ENHANCE
	reforge_tab.visible = _tab == TAB_REFORGE
	dismantle_tab.visible = _tab == TAB_DISMANTLE
	if is_instance_valid(_player):
		refresh()
		_fit.call_deferred()

func get_tab() -> int:
	return _tab

func refresh() -> void:
	if not is_instance_valid(_player):
		return
	if _tab != TAB_ENHANCE:
		(reforge_tab if _tab == TAB_REFORGE else dismantle_tab).call("refresh")
		return
	_entries = _player.call("list_forge_items")
	_list.clear()
	var keep := -1
	for i in range(_entries.size()):
		var e: Dictionary = _entries[i]
		var item: Dictionary = e["item"]
		var tag := "【已穿戴】" if str(e["where"]) == "equipped" else "【背包】"
		_list.add_item("%s%s" % [tag, EquipmentInstance.format_display_name(item)])
		_list.set_item_custom_fg_color(i, EquipmentInstance.get_rarity_color(str(item.get("rarity", "common"))))
		if str(item.get("instance_id", "")) == _selected_id and _selected_id != "":
			keep = i
	if keep < 0 and not _entries.is_empty():
		keep = 0
	if keep >= 0:
		_list.select(keep)
		_selected_id = str((_entries[keep]["item"] as Dictionary).get("instance_id", ""))
	else:
		_selected_id = ""
	_refresh_detail()

func get_entry_count() -> int:
	return _entries.size()

func get_entries() -> Array[Dictionary]:
	return _entries

func select_entry(idx: int) -> void:
	if idx < 0 or idx >= _entries.size():
		return
	_list.select(idx)
	_on_item_selected(idx)

func get_selected_entry() -> Dictionary:
	for e: Dictionary in _entries:
		if str((e["item"] as Dictionary).get("instance_id", "")) == _selected_id:
			return e
	return {}

## Result of the last click plus why the next step is not possible (if it is not).
func get_message() -> String:
	return ("%s %s" % [_msg_lbl.text, _need_lbl.text]).strip_edges()

func is_confirm_enabled() -> bool:
	return not _confirm_btn.disabled

func get_cost_text() -> String:
	return _cost_lbl.get_parsed_text()

## The confirm button. Returns the player's result, or a refusal while the click cooldown runs.
func press_enhance() -> Dictionary:
	if _cooldown_left > 0.0:
		return {"ok": false, "reason": "cooldown", "message": ""}
	var e := get_selected_entry()
	if e.is_empty() or not is_instance_valid(_player):
		_show_msg("請先選擇一件裝備", false)
		return {"ok": false, "reason": "no_selection", "message": "請先選擇一件裝備"}
	var item: Dictionary = e["item"]
	_cooldown_left = float(Enhancement.enhancement_config().get("ui_click_cooldown_sec", 0.35))
	_confirm_btn.disabled = true
	var res: Dictionary = _player.call("enhance_equipment", str(e["where"]), e["key"], int(item.get("enhance_level", 0)))
	refresh()
	if bool(res.get("ok", false)):
		_show_msg("強化成功！+%d → +%d" % [int(item.get("enhance_level", 0)), int((res["item"] as Dictionary).get("enhance_level", 0))], true)
	else:
		_show_msg(str(res.get("message", "無法強化")), false)
	return res

func _on_player_changed() -> void:
	if visible:
		refresh()

func _on_item_selected(idx: int) -> void:
	if idx < 0 or idx >= _entries.size():
		return
	_selected_id = str((_entries[idx]["item"] as Dictionary).get("instance_id", ""))
	_msg_lbl.text = ""
	_refresh_detail()

func _refresh_detail() -> void:
	var e := get_selected_entry()
	_need_lbl.text = ""
	if e.is_empty():
		_name_lbl.text = "背包與身上沒有可強化的裝備"
		_level_lbl.text = ""
		_stats_lbl.text = ""
		_cost_lbl.text = ""
		_confirm_btn.text = "強化"
		_confirm_btn.disabled = true
		return
	var item: Dictionary = e["item"]
	_name_lbl.text = EquipmentInstance.format_display_name(item)
	_name_lbl.add_theme_color_override("font_color", EquipmentInstance.get_rarity_color(str(item.get("rarity", "common"))))
	var pv := Enhancement.preview(item, int(_player.call("get_item_count", Enhancement.ITEM_ID)), int(_player.get("gold")))
	var cur := int(item.get("enhance_level", 0))
	if not bool(pv.get("ok", false)):
		_level_lbl.text = "+%d" % cur
		_stats_lbl.text = ""
		_cost_lbl.text = ""
		_confirm_btn.text = "無法強化"
		_confirm_btn.disabled = true
		_need_lbl.text = str(pv.get("message", ""))
		return
	_level_lbl.text = "+%d  →  +%d" % [cur, int(pv["target_level"])]
	if int(pv["cap"]) < 100000: # a config without a limit shows none
		_level_lbl.text += "（上限 +%d）" % int(pv["cap"])
	var cs: Dictionary = pv["current_stats"]
	var ns: Dictionary = pv["next_stats"]
	var lines: PackedStringArray = []
	for key: String in EquipmentInstance.INT_STAT_KEYS:
		if not cs.has(key) and not ns.has(key):
			continue
		var a := int(cs.get(key, 0))
		var b := int(ns.get(key, 0))
		lines.append("%s  %s  →  [color=#86efac]%s[/color]  [color=#86efac](+%s)[/color]" % [
			STAT_LABELS.get(key, key), _num(a), _num(b), _num(b - a)])
	if cs.has("crit_rate"):
		lines.append("暴擊率  %.0f%%（強化不影響）" % (float(cs["crit_rate"]) * 100.0 if float(cs["crit_rate"]) <= 1.0 else float(cs["crit_rate"])))
	_stats_lbl.text = "\n".join(lines)
	var stones_ok := int(pv["stones_owned"]) >= int(pv["stones"])
	var gold_ok := int(pv["gold_owned"]) >= int(pv["gold"])
	_cost_lbl.text = "強化石  [color=%s]%s[/color]  （持有 %s）\n金幣  [color=%s]%s[/color]  （持有 %s）" % [
		"#86efac" if stones_ok else "#f87171", _num(int(pv["stones"])), _num(int(pv["stones_owned"])),
		"#86efac" if gold_ok else "#f87171", _num(int(pv["gold"])), _num(int(pv["gold_owned"]))]
	_confirm_btn.text = "強化（+%d → +%d）" % [cur, int(pv["target_level"])]
	_confirm_btn.disabled = _cooldown_left > 0.0 or not bool(pv.get("affordable", false))
	if not bool(pv.get("affordable", false)):
		_need_lbl.text = str(pv.get("message", ""))

func _show_msg(text: String, good: bool) -> void:
	_msg_lbl.text = text
	_msg_lbl.add_theme_color_override("font_color", Color("#86efac") if good else Color("#fca5a5"))

static func _num(v: int) -> String:
	var s := str(absi(v))
	var out := ""
	while s.length() > 3:
		out = "," + s.substr(s.length() - 3) + out
		s = s.substr(0, s.length() - 3)
	return ("-" if v < 0 else "") + s + out

func _label(size: int, col: Color) -> Label:
	var l := Label.new()
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", col)
	return l

func _rich(min_h: float) -> RichTextLabel:
	var r := RichTextLabel.new()
	r.bbcode_enabled = true
	r.fit_content = true
	r.scroll_active = false
	r.custom_minimum_size = Vector2(390, min_h)
	r.add_theme_font_size_override("normal_font_size", 16)
	return r
