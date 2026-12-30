class_name LoginSettingsDialog
extends Control
## LOGIN-UI-02 (DEC-423): Self-contained Settings modal for the Title Screen & Character Select
## Lobby. Persists keybinds and reduced_ancient_vfx directly through the caller's AccountSave v3
## callback and toggles fullscreen/windowed mode.

signal settings_saved(settings: Dictionary)
signal closed

const InputCfg = preload("res://scripts/core/input_config.gd")
const EquipmentInstance = preload("res://scripts/equipment/equipment_instance.gd")

var _reduced_vfx: bool = false
var _waiting_action: String = ""

var _panel: PanelContainer
var _status_lbl: Label
var _vfx_btn: Button
var _fs_btn: Button
var _keybind_btns: Dictionary = {}

func _ready() -> void:
	name = "LoginSettingsDialog"
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	_build_ui()
	hide()

func open_with(settings: Dictionary) -> void:
	_waiting_action = ""
	_reduced_vfx = bool(settings.get("reduced_ancient_vfx", false))
	EquipmentInstance.reduced_ancient_vfx = _reduced_vfx
	_refresh_labels()
	_set_status("點擊欲修改的按鍵按鈕後按下新鍵；所有變更即時儲存至帳號設定。", false)
	show()

func close_dialog() -> void:
	_waiting_action = ""
	hide()
	closed.emit()

func is_capturing_key() -> bool:
	return not _waiting_action.is_empty()

func get_current_settings() -> Dictionary:
	return {
		"keybinds": InputCfg.export_keybinds(),
		"reduced_ancient_vfx": _reduced_vfx,
	}

func _input(event: InputEvent) -> void:
	if not visible:
		return
	if not _waiting_action.is_empty():
		if event is InputEventKey and event.pressed and not event.echo:
			var kc: int = (event as InputEventKey).keycode
			if kc == KEY_ESCAPE:
				_waiting_action = ""
				_refresh_labels()
				_set_status("已取消按鍵修改。", false)
				get_viewport().set_input_as_handled()
				return
			var target_act := _waiting_action
			var res: Dictionary = InputCfg.rebind_action(target_act, kc)
			_waiting_action = ""
			if bool(res.get("ok", false)):
				_refresh_labels()
				_set_status("已將【%s】改為 %s。" % [InputCfg.get_action_display_name(target_act), InputCfg.get_action_key_label(target_act)], false)
				settings_saved.emit(get_current_settings())
			else:
				var reason := str(res.get("reason", ""))
				if reason == "reserved_key":
					_set_status("此按鍵為系統保留鍵，無法指定。", true)
				elif reason == "conflict":
					var other := InputCfg.get_action_display_name(str(res.get("conflict_action", "")))
					_set_status("按鍵衝突：已被【%s】使用。" % other, true)
				else:
					_set_status("無法綁定此按鍵。", true)
				_refresh_labels()
			get_viewport().set_input_as_handled()
		return
	if event is InputEventKey and event.pressed and not event.echo and (event as InputEventKey).keycode == KEY_ESCAPE:
		close_dialog()
		get_viewport().set_input_as_handled()

func _build_ui() -> void:
	var shade := ColorRect.new()
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	shade.color = Color(0.02, 0.04, 0.09, 0.72)
	shade.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(shade)

	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(center)

	_panel = PanelContainer.new()
	_panel.name = "SettingsCard"
	_panel.custom_minimum_size = Vector2(720, 620)
	_style_panel(_panel, Color(0.05, 0.09, 0.16, 0.98), Color("#38bdf8"), 2, 14, 24, 20)
	center.add_child(_panel)

	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 12)
	_panel.add_child(vb)

	var header := HBoxContainer.new()
	vb.add_child(header)

	var title := Label.new()
	title.text = "系統設定（全帳號共用）"
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title.add_theme_font_size_override("font_size", 24)
	title.add_theme_color_override("font_color", Color("#5eead4"))
	header.add_child(title)

	var close_btn := _make_btn("關閉 (Esc)", Color("#1e293b"), Color("#334155"), Color("#64748b"), Color("#f8fafc"), 16)
	close_btn.name = "SettingsCloseBtn"
	close_btn.custom_minimum_size = Vector2(124, 38)
	close_btn.pressed.connect(close_dialog)
	header.add_child(close_btn)

	# Display & Accessibility toggles
	var disp_row := HBoxContainer.new()
	disp_row.add_theme_constant_override("separation", 12)
	vb.add_child(disp_row)

	_vfx_btn = _make_btn("減少特效靜態模式：關", Color("#172a3a"), Color("#1f3b52"), Color("#38bdf8"), Color("#e0f2fe"), 16)
	_vfx_btn.name = "LoginReducedVfxBtn"
	_vfx_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_vfx_btn.custom_minimum_size = Vector2(0, 42)
	_vfx_btn.pressed.connect(_on_toggle_vfx)
	disp_row.add_child(_vfx_btn)

	_fs_btn = _make_btn("切換全螢幕 / 視窗 (F11)", Color("#172a3a"), Color("#1f3b52"), Color("#38bdf8"), Color("#e0f2fe"), 16)
	_fs_btn.name = "LoginFullscreenBtn"
	_fs_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_fs_btn.custom_minimum_size = Vector2(0, 42)
	_fs_btn.pressed.connect(_on_toggle_fullscreen)
	disp_row.add_child(_fs_btn)

	var sep := HSeparator.new()
	vb.add_child(sep)

	var kb_title := Label.new()
	kb_title.text = "按鍵綁定"
	kb_title.add_theme_font_size_override("font_size", 18)
	kb_title.add_theme_color_override("font_color", Color("#fde047"))
	vb.add_child(kb_title)

	_status_lbl = Label.new()
	_status_lbl.name = "SettingsStatusLabel"
	_status_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_status_lbl.add_theme_font_size_override("font_size", 14)
	_status_lbl.add_theme_color_override("font_color", Color("#cbd5e1"))
	vb.add_child(_status_lbl)

	var scroll := ScrollContainer.new()
	scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	vb.add_child(scroll)

	var grid := GridContainer.new()
	grid.columns = 2
	grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	grid.add_theme_constant_override("h_separation", 16)
	grid.add_theme_constant_override("v_separation", 8)
	scroll.add_child(grid)

	_keybind_btns.clear()
	for action: String in InputCfg.REBINDABLE_ACTIONS:
		var lbl := Label.new()
		lbl.text = InputCfg.get_action_display_name(action)
		lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		lbl.add_theme_font_size_override("font_size", 16)
		lbl.add_theme_color_override("font_color", Color("#e2e8f0"))
		grid.add_child(lbl)

		var btn := _make_btn(InputCfg.get_action_key_label(action), Color("#111b2d"), Color("#1b2a44"), Color("#38bdf8"), Color("#f8fafc"), 15)
		btn.name = "LoginKeybindBtn_" + action
		btn.custom_minimum_size = Vector2(180, 36)
		var captured := action
		btn.pressed.connect(func(): _begin_rebind(captured))
		grid.add_child(btn)
		_keybind_btns[action] = btn

	var footer := HBoxContainer.new()
	footer.alignment = BoxContainer.ALIGNMENT_END
	footer.add_theme_constant_override("separation", 12)
	vb.add_child(footer)

	var reset_btn := _make_btn("恢復預設按鍵", Color("#3b1d26"), Color("#542734"), Color("#fb7185"), Color("#ffe4e6"), 16)
	reset_btn.name = "LoginResetKeybindsBtn"
	reset_btn.custom_minimum_size = Vector2(160, 40)
	reset_btn.pressed.connect(_on_reset_defaults)
	footer.add_child(reset_btn)

func _begin_rebind(action: String) -> void:
	_waiting_action = action
	_refresh_labels()
	_set_status("請按下【%s】的新按鍵（按 Esc 取消）…" % InputCfg.get_action_display_name(action), false)

func _on_toggle_vfx() -> void:
	_reduced_vfx = not _reduced_vfx
	EquipmentInstance.reduced_ancient_vfx = _reduced_vfx
	_refresh_labels()
	_set_status("減少特效靜態模式已設為：%s。" % ("開" if _reduced_vfx else "關"), false)
	settings_saved.emit(get_current_settings())

func _on_toggle_fullscreen() -> void:
	if DisplayServer.get_name() == "headless":
		return
	var mode := DisplayServer.window_get_mode()
	if mode == DisplayServer.WINDOW_MODE_FULLSCREEN or mode == DisplayServer.WINDOW_MODE_EXCLUSIVE_FULLSCREEN:
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
	else:
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN)
	_refresh_labels()

func _on_reset_defaults() -> void:
	_waiting_action = ""
	InputCfg.apply_defaults()
	_refresh_labels()
	_set_status("已恢復所有預設按鍵並儲存。", false)
	settings_saved.emit(get_current_settings())

func _refresh_labels() -> void:
	if _vfx_btn != null:
		_vfx_btn.text = "減少特效靜態模式：開" if _reduced_vfx else "減少特效靜態模式：關"
	for action: String in _keybind_btns.keys():
		var btn: Button = _keybind_btns[action]
		btn.text = "請按任意鍵…" if action == _waiting_action else InputCfg.get_action_key_label(action)

func _set_status(msg: String, is_err: bool) -> void:
	if _status_lbl != null:
		_status_lbl.text = msg
		_status_lbl.add_theme_color_override("font_color", Color("#fca5a5") if is_err else Color("#bae6fd"))

func _make_btn(label: String, bg: Color, hover: Color, border: Color, font_col: Color, font_size: int) -> Button:
	var btn := Button.new()
	btn.text = label
	btn.focus_mode = Control.FOCUS_NONE
	btn.add_theme_font_size_override("font_size", font_size)
	var normal := StyleBoxFlat.new()
	normal.bg_color = bg
	normal.border_color = border
	normal.set_border_width_all(2)
	normal.set_corner_radius_all(8)
	normal.content_margin_left = 12
	normal.content_margin_right = 12
	normal.content_margin_top = 6
	normal.content_margin_bottom = 6
	btn.add_theme_stylebox_override("normal", normal)
	var hov := normal.duplicate() as StyleBoxFlat
	hov.bg_color = hover
	btn.add_theme_stylebox_override("hover", hov)
	var prs := normal.duplicate() as StyleBoxFlat
	prs.bg_color = bg.darkened(0.18)
	btn.add_theme_stylebox_override("pressed", prs)
	btn.add_theme_color_override("font_color", font_col)
	btn.add_theme_color_override("font_hover_color", font_col)
	btn.add_theme_color_override("font_pressed_color", font_col)
	return btn

func _style_panel(panel: PanelContainer, bg_col: Color, border_col: Color, bw: int = 2, rad: int = 10, pad_x: int = 16, pad_y: int = 14) -> void:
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
