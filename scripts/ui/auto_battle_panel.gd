extends PanelContainer

## AUTO-004: settings panel for the player's auto-battle. Non-modal (the game keeps running so
## settings can be tuned while farming); every control writes straight into the controller.

const EquipmentInstance = preload("res://scripts/equipment/equipment_instance.gd")

const RARITY_LABELS := {
	"common": "普通", "uncommon": "特殊", "rare": "稀有", "epic": "罕見",
	"unique": "獨特", "legendary": "傳說", "ancient": "古代",
}
const NON_EQUIP_LABELS := {
	"gold": "金幣", "potion": "藥水", "enhancement_stone": "強化石", "reforge_stone": "重鑄石",
	"magnifier": "放大鏡", "atlas": "輿圖", "other": "其他道具",
}

var controller: Node = null
var _toggle_btn: Button
var _checks: Dictionary = {} # "key" or "group/sub" -> CheckBox
var _hp_spin: SpinBox
var _radius_spin: SpinBox
var _pickup_spin: SpinBox
var _syncing := false

func setup(p_controller: Node) -> void:
	controller = p_controller
	if controller.has_signal("enabled_changed"):
		controller.enabled_changed.connect(func(_on: bool): refresh())
	if controller.has_signal("settings_changed"):
		controller.settings_changed.connect(func(_s: Dictionary): refresh())
	refresh()

func _ready() -> void:
	name = "AutoBattlePanel"
	mouse_filter = Control.MOUSE_FILTER_STOP
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.07, 0.11, 0.16, 0.94)
	style.border_color = Color("#f59e0b")
	style.set_border_width_all(2)
	style.set_corner_radius_all(8)
	style.content_margin_left = 12
	style.content_margin_right = 12
	style.content_margin_top = 10
	style.content_margin_bottom = 10
	add_theme_stylebox_override("panel", style)
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 4)
	add_child(vb)

	var head := HBoxContainer.new()
	vb.add_child(head)
	var title := Label.new()
	title.text = "自動戰鬥設定"
	title.add_theme_font_size_override("font_size", 16)
	title.add_theme_color_override("font_color", Color("#fcd34d"))
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(title)
	var close := Button.new()
	close.text = "✕"
	close.focus_mode = Control.FOCUS_NONE
	close.pressed.connect(hide)
	head.add_child(close)

	_toggle_btn = Button.new()
	_toggle_btn.focus_mode = Control.FOCUS_NONE
	_toggle_btn.pressed.connect(_on_toggle_pressed)
	vb.add_child(_toggle_btn)

	_section(vb, "喝水")
	var row := _row(vb)
	_check(row, "auto_potion_enabled", "自動喝水")
	_hp_spin = _spin(row, "HP 低於", 5, 95, 5, "%")
	_hp_spin.value_changed.connect(func(v: float): _apply_value("auto_potion_hp_threshold", v / 100.0))

	_section(vb, "打怪")
	row = _row(vb)
	_check(row, "auto_target_enabled", "近距索敵")
	_radius_spin = _spin(row, "半徑", 60, 900, 20, "px")
	_radius_spin.value_changed.connect(func(v: float): _apply_value("auto_target_radius_px", v))
	row = _row(vb)
	_check(row, "auto_skill_enabled", "施放技能")
	for slot: String in ["Q", "W", "E", "R"]:
		_check(row, "skill_slots/" + slot, slot)

	_section(vb, "拾取")
	row = _row(vb)
	_check(row, "auto_pickup_enabled", "自動拾取")
	_pickup_spin = _spin(row, "距離", 40, 900, 20, "px")
	_pickup_spin.value_changed.connect(func(v: float): _apply_value("auto_pickup_radius_px", v))
	var grid := GridContainer.new()
	grid.columns = 4
	vb.add_child(grid)
	for rid: String in EquipmentInstance.RARITY_ORDER:
		var cb := _check(grid, "rarity_filters/" + rid, str(RARITY_LABELS.get(rid, rid)))
		cb.add_theme_color_override("font_color", EquipmentInstance.get_display_color(rid, 0.0, true))
	var grid2 := GridContainer.new()
	grid2.columns = 4
	vb.add_child(grid2)
	for key: String in NON_EQUIP_LABELS.keys():
		_check(grid2, "non_equipment_filters/" + key, str(NON_EQUIP_LABELS[key]))

	var hint := Label.new()
	hint.text = "手動移動或施放技能會暫停 2 秒，之後以新位置為中心繼續。\n切換地圖或倒下時自動關閉。"
	hint.add_theme_font_size_override("font_size", 11)
	hint.add_theme_color_override("font_color", Color("#94a3b8"))
	vb.add_child(hint)

func _on_toggle_pressed() -> void:
	if controller != null:
		controller.call("toggle")

func _section(parent: Control, text: String) -> void:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", 13)
	l.add_theme_color_override("font_color", Color("#7dd3fc"))
	parent.add_child(l)

func _row(parent: Control) -> HBoxContainer:
	var r := HBoxContainer.new()
	r.add_theme_constant_override("separation", 8)
	parent.add_child(r)
	return r

func _check(parent: Control, key: String, text: String) -> CheckBox:
	var cb := CheckBox.new()
	cb.text = text
	cb.focus_mode = Control.FOCUS_NONE
	cb.add_theme_font_size_override("font_size", 12)
	cb.toggled.connect(func(on: bool): _on_check(key, on))
	parent.add_child(cb)
	_checks[key] = cb
	return cb

func _spin(parent: Control, caption: String, lo: float, hi: float, step: float, suffix: String) -> SpinBox:
	var l := Label.new()
	l.text = caption
	l.add_theme_font_size_override("font_size", 12)
	parent.add_child(l)
	var sp := SpinBox.new()
	sp.min_value = lo
	sp.max_value = hi
	sp.step = step
	sp.suffix = suffix
	sp.custom_minimum_size.x = 92
	parent.add_child(sp)
	return sp

func _on_check(key: String, on: bool) -> void:
	if _syncing or controller == null:
		return
	if key.contains("/"):
		var parts := key.split("/")
		controller.call("set_filter", parts[0], parts[1], on)
	else:
		controller.call("set_setting", key, on)

func _apply_value(key: String, value: Variant) -> void:
	if _syncing or controller == null:
		return
	controller.call("set_setting", key, value)

func refresh() -> void:
	if controller == null or _toggle_btn == null:
		return
	_syncing = true
	var s: Dictionary = controller.get("settings")
	var on := bool(controller.get("enabled"))
	_toggle_btn.text = "■ 停止自動戰鬥" if on else "▶ 開始自動戰鬥"
	for key: String in _checks.keys():
		var cb: CheckBox = _checks[key]
		if key.contains("/"):
			var parts := key.split("/")
			cb.set_pressed_no_signal(bool((s.get(parts[0], {}) as Dictionary).get(parts[1], true)))
		else:
			cb.set_pressed_no_signal(bool(s.get(key, false)))
	_hp_spin.set_value_no_signal(roundf(float(s.get("auto_potion_hp_threshold", 0.4)) * 100.0))
	_radius_spin.set_value_no_signal(float(s.get("auto_target_radius_px", 260.0)))
	_pickup_spin.set_value_no_signal(float(s.get("auto_pickup_radius_px", 180.0)))
	_syncing = false
