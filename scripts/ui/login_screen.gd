class_name LoginScreen
extends Control
## LOGIN-UI-02 (DEC-423): Two-step Title Screen -> Character Select Lobby (Option B) with full-bleed
## pixel title artwork, danger-red Delete button, animated slot sprites, Sky City account progress,
## reusable Settings modal, keyboard/double-click navigation, and upgraded Character Creation view.

const Saves = preload("res://scripts/save_manager.gd")
const AccountSaveScript = preload("res://scripts/core/account_save.gd")
const InputCfg = preload("res://scripts/core/input_config.gd")
const Registry = preload("res://scripts/world_registry.gd")
const MainScript = preload("res://scripts/main.gd")
const WorldScript = preload("res://scripts/world.gd")
const WeaponHoldStyles = preload("res://scripts/equipment/weapon_hold_styles.gd")
const EquipmentInstance = preload("res://scripts/equipment/equipment_instance.gd")
const SettingsDialogScript = preload("res://scripts/ui/login_settings_dialog.gd")
const MAIN_SCENE: PackedScene = preload("res://scenes/main.tscn")

const TITLE_BACKDROP_PATH := "res://assets/ui/title_backdrop.png"

const VIEW_TITLE := "title"
const VIEW_SELECT := "select"
const VIEW_CREATE := "create"

const JOB_DISPLAY_NAMES: Dictionary = {
	"novice": "初心者",
	"warrior": "劍士",
	"ninja": "忍者",
	"lancer": "槍騎兵",
	"mechanist": "機械師",
	"druid": "德魯伊",
	"mage": "魔法師",
	"swordsman": "劍士",
	"scout": "斥候",
	"wind_mage": "風術師",
}

const TIER_LABELS: Array[String] = ["初心者", "一轉", "二轉", "三轉", "四轉"]

const RANDOM_NAMES: Array[String] = [
	"星環旅人", "破曉劍影", "翡翠行者", "霜星魔導", "蒼風長槍",
	"銅輪工匠", "暮影疾刃", "浮空守望", "鐵誓先鋒", "星輝學者",
	"赤岩獵手", "月影遊俠", "晨曦騎士", "秘銀冒險者", "星塔見習",
]

const GREEN_BG := Color("#15803d")
const GREEN_HOVER := Color("#16a34a")
const GREEN_PRESSED := Color("#166534")
const GREEN_BORDER := Color("#4ade80")
const GREEN_FONT := Color("#f0fdf4")

const RED_BG := Color("#991b1b")
const RED_HOVER := Color("#b91c1c")
const RED_PRESSED := Color("#7f1d1d")
const RED_BORDER := Color("#f87171")
const RED_FONT := Color("#fef2f2")

const GRAY_BG := Color("#334155")
const GRAY_BORDER := Color("#475569")
const GRAY_FONT := Color("#94a3b8")

var _account: Dictionary = {}
var _selected_slot: int = -1
var _create_gender: String = "male"
var _create_weapon_id: String = "starter_warrior"
var _current_view: String = VIEW_TITLE
var _random_name_idx: int = -1

var _enter_is_green: bool = false
var _delete_is_red: bool = false
var _create_is_green: bool = true

var _backdrop_shade: TextureRect
var _shade_title_tex: GradientTexture2D
var _shade_lobby_tex: GradientTexture2D

var _title_view: Control
var _title_summary_lbl: Label
var _start_adventure_btn: Button

var _lobby_shell: MarginContainer
var _select_view: VBoxContainer
var _create_view: HBoxContainer
var _delete_confirm: ConfirmationDialog
var _settings_dialog: Control
var _stash_badge_lbl: Label
var _sky_badge_lbl: Label
var _status_lbl: Label

var _slot_cards: Array[PanelContainer] = []
var _slot_entries: Array[Dictionary] = []
var _slot_anim_timer: float = 0.0

var _enter_btn: Button
var _delete_btn: Button
var _create_btn: Button

var _name_input: LineEdit
var _name_count_lbl: Label
var _male_btn: Button
var _female_btn: Button
var _weapon_buttons: Dictionary = {}
var _cancel_create_btn: Button
var _create_only_btn: Button
var _confirm_create_btn: Button

var _preview_portrait: TextureRect
var _preview_sprite: TextureRect
var _preview_weapon: TextureRect
var _preview_weapon_card: PanelContainer
var _preview_info_card: PanelContainer
var _preview_title_lbl: Label
var _preview_job_lbl: Label
var _preview_caption: Label
var _preview_frames: SpriteFrames = null
var _preview_frame_idx: int = 0
var _preview_anim_timer: float = 0.0

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	InputCfg.ensure_actions_registered()
	_adjust_window_to_screen()
	_build_ui()
	reload_account()
	_apply_view(VIEW_TITLE, false)
	WorldScript.prewarm_tileset.call_deferred(PixelArt)

func _process(delta: float) -> void:
	if _current_view == VIEW_CREATE and _preview_frames != null and _preview_sprite != null:
		var anim_name := &"idle_s"
		if _preview_frames.has_animation(anim_name):
			var fc := _preview_frames.get_frame_count(anim_name)
			if fc > 0:
				_preview_anim_timer += delta
				if _preview_anim_timer >= 0.18:
					_preview_anim_timer = 0.0
					_preview_frame_idx = (_preview_frame_idx + 1) % fc
					_preview_sprite.texture = _preview_frames.get_frame_texture(anim_name, _preview_frame_idx)
	elif _current_view == VIEW_SELECT:
		_slot_anim_timer += delta
		if _slot_anim_timer >= 0.22:
			_slot_anim_timer = 0.0
			for entry: Dictionary in _slot_entries:
				var sf: SpriteFrames = entry.get("sprite_frames", null)
				var spr_rect: TextureRect = entry.get("mini_sprite", null)
				if sf == null or spr_rect == null or not spr_rect.visible:
					continue
				if sf.has_animation(&"idle_s"):
					var fc := sf.get_frame_count(&"idle_s")
					if fc > 0:
						var next_idx := (int(entry.get("sprite_frame_idx", 0)) + 1) % fc
						entry["sprite_frame_idx"] = next_idx
						spr_rect.texture = sf.get_frame_texture(&"idle_s", next_idx)

func _unhandled_input(event: InputEvent) -> void:
	if not (event is InputEventKey) or not event.pressed or event.echo:
		return
	var kc: int = (event as InputEventKey).keycode
	if kc == KEY_F11 and DisplayServer.get_name() != "headless":
		_toggle_fullscreen()
		get_viewport().set_input_as_handled()
		return
	if _settings_dialog != null and _settings_dialog.visible:
		return
	if _delete_confirm != null and _delete_confirm.visible:
		return
	if InputCfg.is_text_input_focused(get_viewport()):
		if kc == KEY_ESCAPE and _current_view == VIEW_CREATE:
			close_create_view()
			get_viewport().set_input_as_handled()
		return
	match _current_view:
		VIEW_TITLE:
			if kc == KEY_ENTER or kc == KEY_KP_ENTER:
				open_select_view()
				get_viewport().set_input_as_handled()
		VIEW_SELECT:
			if kc == KEY_ESCAPE:
				open_title_view()
				get_viewport().set_input_as_handled()
			elif kc == KEY_ENTER or kc == KEY_KP_ENTER:
				if _is_slot_occupied(_selected_slot):
					enter_selected_character()
					get_viewport().set_input_as_handled()
			elif kc == KEY_LEFT:
				_step_occupied_slot(-1)
				get_viewport().set_input_as_handled()
			elif kc == KEY_RIGHT:
				_step_occupied_slot(1)
				get_viewport().set_input_as_handled()
		VIEW_CREATE:
			if kc == KEY_ESCAPE:
				close_create_view()
				get_viewport().set_input_as_handled()

func _toggle_fullscreen() -> void:
	var mode := DisplayServer.window_get_mode()
	if mode == DisplayServer.WINDOW_MODE_FULLSCREEN or mode == DisplayServer.WINDOW_MODE_EXCLUSIVE_FULLSCREEN:
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
	else:
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN)

func _step_occupied_slot(dir: int) -> void:
	var occupied: Array[int] = []
	for i in range(AccountSaveScript.MAX_CHARACTER_SLOTS):
		if _is_slot_occupied(i):
			occupied.append(i)
	if occupied.is_empty():
		return
	var pos := occupied.find(_selected_slot)
	if pos < 0:
		select_slot(occupied[0])
	else:
		select_slot(occupied[(pos + dir + occupied.size()) % occupied.size()])

func reload_account() -> void:
	if not Saves.has_account_save() and Saves.has_save():
		Saves.migrate_legacy_save_to_v3()
	_account = Saves.load_account()
	if _account.is_empty():
		_account = AccountSaveScript.create_empty_account()
	var settings: Variant = _account.get("settings", {})
	if settings is Dictionary:
		var sd := settings as Dictionary
		var saved_kb: Variant = sd.get("keybinds", {})
		if saved_kb is Dictionary and not (saved_kb as Dictionary).is_empty():
			InputCfg.import_keybinds(saved_kb as Dictionary)
		EquipmentInstance.reduced_ancient_vfx = bool(sd.get("reduced_ancient_vfx", false))
	var active_candidate := int(_account.get("active_slot", -1))
	if _is_slot_occupied(active_candidate):
		_selected_slot = active_candidate
	else:
		_selected_slot = _find_first_occupied_slot()
	_refresh_ui()

func get_current_view() -> String:
	return _current_view

func open_title_view() -> void:
	_apply_view(VIEW_TITLE, true)

func open_select_view() -> void:
	_refresh_ui()
	_apply_view(VIEW_SELECT, true)

func open_settings() -> void:
	if _settings_dialog == null:
		return
	var settings: Variant = _account.get("settings", {})
	_settings_dialog.call("open_with", settings as Dictionary if settings is Dictionary else {})

func close_settings() -> void:
	if _settings_dialog != null and _settings_dialog.visible:
		_settings_dialog.call("close_dialog")

func get_character_count() -> int:
	var chars: Variant = _account.get("characters", [])
	if not (chars is Array):
		return 0
	var count := 0
	for entry in (chars as Array):
		if entry is Dictionary:
			count += 1
	return count

func get_selected_slot() -> int:
	return _selected_slot

func select_slot(slot_index: int) -> bool:
	if not _is_slot_occupied(slot_index):
		return false
	_selected_slot = slot_index
	_refresh_ui()
	return true

func get_button_states() -> Dictionary:
	return {
		"enter_enabled": not _enter_btn.disabled,
		"delete_enabled": not _delete_btn.disabled,
		"create_enabled": not _create_btn.disabled,
		"enter_is_green": _enter_is_green,
		"delete_is_red": _delete_is_red,
		"delete_is_green": false,
		"create_is_green": _create_is_green,
	}

func open_create_view() -> bool:
	if get_character_count() >= AccountSaveScript.MAX_CHARACTER_SLOTS:
		_set_status("角色欄位已滿（3 / 3），請先刪除角色再建立新角色。", true)
		return false
	_create_gender = "male"
	_create_weapon_id = "starter_warrior"
	if _name_input != null:
		_name_input.text = ""
	_update_name_counter()
	_apply_view(VIEW_CREATE, true)
	_refresh_create_view()
	_set_status("設定角色名稱、性別與 Lv.0 初心者武器。", false)
	return true

func close_create_view() -> void:
	_apply_view(VIEW_SELECT, true)
	_refresh_ui()

func set_create_gender(gender: String) -> void:
	_create_gender = "female" if gender == "female" else "male"
	_refresh_create_view()

func set_create_weapon(weapon_id: String) -> bool:
	if not ItemDB.is_starter_weapon(weapon_id):
		return false
	_create_weapon_id = weapon_id
	_refresh_create_view()
	return true

func pick_random_name() -> String:
	_random_name_idx = (_random_name_idx + 1) % RANDOM_NAMES.size()
	var chosen := RANDOM_NAMES[_random_name_idx]
	if _name_input != null:
		_name_input.text = chosen
	_update_name_counter()
	return chosen

func create_character(name_str: String, gender: String, starter_weapon_id: String) -> Dictionary:
	var slot_idx := _find_first_empty_slot()
	if slot_idx < 0:
		return {"ok": false, "reason": "slots_full"}
	if not ItemDB.is_starter_weapon(starter_weapon_id):
		return {"ok": false, "reason": "invalid_starter_weapon"}
	var clean_name := name_str.strip_edges()
	if clean_name.is_empty():
		clean_name = "冒險者"
	var norm_gender := "female" if gender == "female" else "male"
	var ch := AccountSaveScript.create_character(slot_idx, clean_name, norm_gender, starter_weapon_id)
	var chars: Array = _account["characters"] as Array
	chars[slot_idx] = ch
	_account["active_slot"] = slot_idx
	if not Saves.save_account(_account):
		chars[slot_idx] = null
		return {"ok": false, "reason": "save_failed"}
	_selected_slot = slot_idx
	if _current_view == VIEW_CREATE:
		_apply_view(VIEW_SELECT, false)
	_refresh_ui()
	_set_status("已建立角色【%s】於欄位 %d。" % [clean_name, slot_idx + 1], false)
	return {"ok": true, "slot_index": slot_idx, "character": ch}

func create_character_and_stay() -> Dictionary:
	return create_character(_name_input.text if _name_input != null else "", _create_gender, _create_weapon_id)

func request_delete_selected() -> bool:
	if not _is_slot_occupied(_selected_slot):
		return false
	var ch: Dictionary = _account["characters"][_selected_slot] as Dictionary
	var cname := str(ch.get("name", "冒險者"))
	var lv := int(ch.get("level", 1))
	var tier := clampi(int(ch.get("job_tier", 0)), 0, TIER_LABELS.size() - 1)
	var job_txt := str(JOB_DISPLAY_NAMES.get(str(ch.get("job_id", "novice")), "初心者"))
	var equipped_count := 0
	var eq_raw: Variant = ch.get("equipment", {})
	if eq_raw is Dictionary:
		for val: Variant in (eq_raw as Dictionary).values():
			if val is Dictionary and not (val as Dictionary).is_empty():
				equipped_count += 1
	var extra_warn := ""
	if lv >= 10 or tier > 0:
		extra_warn = "\n【高階角色警示】此角色為 %s（%s），身上穿戴 %d 件裝備，刪除後將一併清除！" % [job_txt, TIER_LABELS[tier], equipped_count]
	_delete_confirm.dialog_text = "確定要永久刪除欄位 %d 的角色【%s (Lv.%d)】嗎？%s\n此動作無法復原，共用倉庫物品不受影響。" % [_selected_slot + 1, cname, lv, extra_warn]
	_delete_confirm.popup_centered()
	return true

func confirm_delete_selected() -> bool:
	if not _is_slot_occupied(_selected_slot):
		return false
	var chars: Array = _account["characters"] as Array
	var deleted_name := str((chars[_selected_slot] as Dictionary).get("name", "冒險者"))
	chars[_selected_slot] = null
	var next_slot := _find_first_occupied_slot()
	_selected_slot = next_slot
	_account["active_slot"] = next_slot
	if not Saves.save_account(_account):
		return false
	_refresh_ui()
	_set_status("已刪除角色【%s】。" % deleted_name, false)
	return true

func _sync_account_from_disk() -> void:
	var latest := Saves.load_account()
	if not latest.is_empty():
		_account = latest

func enter_selected_character() -> void:
	_sync_account_from_disk()
	if not _is_slot_occupied(_selected_slot):
		return
	_account["active_slot"] = _selected_slot
	Saves.save_account(_account)
	MainScript.pending_account_slot = _selected_slot
	get_tree().change_scene_to_packed(MAIN_SCENE)

func instantiate_world_for_slot(slot_index: int, parent: Node) -> Node2D:
	_sync_account_from_disk()
	if not _is_slot_occupied(slot_index) or not is_instance_valid(parent):
		return null
	_account["active_slot"] = slot_index
	Saves.save_account(_account)
	MainScript.pending_account_slot = slot_index
	var world_main := MAIN_SCENE.instantiate() as Node2D
	parent.add_child(world_main)
	return world_main

func _on_settings_saved(new_settings: Dictionary) -> void:
	_sync_account_from_disk()
	var cur: Variant = _account.get("settings", {})
	var merged: Dictionary = (cur as Dictionary).duplicate(true) if cur is Dictionary else {}
	for k: String in new_settings.keys():
		merged[k] = new_settings[k]
	_account["settings"] = merged
	Saves.save_account(_account)

func _is_slot_occupied(slot_index: int) -> bool:
	if slot_index < 0 or slot_index >= AccountSaveScript.MAX_CHARACTER_SLOTS:
		return false
	var chars: Variant = _account.get("characters", null)
	return chars is Array and slot_index < (chars as Array).size() and (chars as Array)[slot_index] is Dictionary

func _find_first_occupied_slot() -> int:
	for i in range(AccountSaveScript.MAX_CHARACTER_SLOTS):
		if _is_slot_occupied(i):
			return i
	return -1

func _find_first_empty_slot() -> int:
	for i in range(AccountSaveScript.MAX_CHARACTER_SLOTS):
		if not _is_slot_occupied(i):
			return i
	return -1

func _set_status(msg: String, is_error: bool) -> void:
	if _status_lbl == null:
		return
	_status_lbl.text = msg
	_status_lbl.add_theme_color_override("font_color", Color("#fca5a5") if is_error else Color("#bae6fd"))

func _apply_view(view_name: String, animate: bool) -> void:
	_current_view = view_name
	var is_title := (view_name == VIEW_TITLE)
	var is_select := (view_name == VIEW_SELECT)
	var is_create := (view_name == VIEW_CREATE)

	_title_view.visible = is_title
	_lobby_shell.visible = not is_title
	_select_view.visible = is_select
	_create_view.visible = is_create
	if _backdrop_shade != null:
		_backdrop_shade.texture = _shade_title_tex if is_title else _shade_lobby_tex

	if animate and DisplayServer.get_name() != "headless":
		var target: Control = _title_view if is_title else _lobby_shell
		target.modulate.a = 0.0
		var tw := create_tween()
		tw.tween_property(target, "modulate:a", 1.0, 0.22).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	else:
		_title_view.modulate.a = 1.0
		_lobby_shell.modulate.a = 1.0

func _build_ui() -> void:
	# Linear filter keeps Chinese strokes crisp at non-native window sizes (DEC-385).
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR

	var bg_rect := TextureRect.new()
	bg_rect.name = "TitleBackdrop"
	bg_rect.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	bg_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bg_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	bg_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	var title_tex := _load_title_backdrop()
	bg_rect.texture = title_tex if title_tex != null else _make_fallback_backdrop_gradient()
	add_child(bg_rect)

	_shade_title_tex = _make_shade_gradient(Color(0.03, 0.05, 0.10, 0.04), Color(0.03, 0.05, 0.10, 0.44))
	_shade_lobby_tex = _make_shade_gradient(Color(0.03, 0.05, 0.10, 0.22), Color(0.03, 0.05, 0.10, 0.88))

	_backdrop_shade = TextureRect.new()
	_backdrop_shade.name = "BackdropShade"
	_backdrop_shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_backdrop_shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_backdrop_shade.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_backdrop_shade.stretch_mode = TextureRect.STRETCH_SCALE
	_backdrop_shade.texture = _shade_title_tex
	add_child(_backdrop_shade)

	_build_title_view()
	_build_lobby_shell()

	_settings_dialog = SettingsDialogScript.new()
	_settings_dialog.connect("settings_saved", _on_settings_saved)
	add_child(_settings_dialog)

	_delete_confirm = ConfirmationDialog.new()
	_delete_confirm.name = "DeleteConfirmDialog"
	_delete_confirm.title = "確認刪除角色"
	_delete_confirm.ok_button_text = "確認刪除"
	_delete_confirm.cancel_button_text = "取消"
	_delete_confirm.confirmed.connect(confirm_delete_selected)
	add_child(_delete_confirm)

func _load_title_backdrop() -> Texture2D:
	if ResourceLoader.exists(TITLE_BACKDROP_PATH):
		return load(TITLE_BACKDROP_PATH) as Texture2D
	return null

func _build_title_view() -> void:
	_title_view = Control.new()
	_title_view.name = "TitleView"
	_title_view.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(_title_view)

	# Bottom-left version & account summary pill (leaves center NewfoundExile logo unobstructed)
	var summary_pill := PanelContainer.new()
	summary_pill.name = "TitleSummaryPill"
	summary_pill.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	summary_pill.offset_left = 40
	summary_pill.offset_right = 490
	summary_pill.offset_top = -114
	summary_pill.offset_bottom = -38
	_style_panel(summary_pill, Color(0.03, 0.06, 0.12, 0.84), Color("#38bdf8"), 1, 12, 18, 12)
	_title_view.add_child(summary_pill)

	var sum_vb := VBoxContainer.new()
	sum_vb.add_theme_constant_override("separation", 4)
	summary_pill.add_child(sum_vb)

	_title_summary_lbl = Label.new()
	_title_summary_lbl.text = "NewfoundExile v2  ｜  已有 0 / 3 名角色"
	_title_summary_lbl.add_theme_font_size_override("font_size", 18)
	_title_summary_lbl.add_theme_color_override("font_color", Color("#f1f5f9"))
	sum_vb.add_child(_title_summary_lbl)

	var sum_sub := Label.new()
	sum_sub.text = "異界流亡：星環起源  ·  單機動作刷寶 RPG"
	sum_sub.add_theme_font_size_override("font_size", 14)
	sum_sub.add_theme_color_override("font_color", Color("#94a3b8"))
	sum_vb.add_child(sum_sub)

	# Bottom-right floating Main Menu Card (preserves full view of sky islands & center logo)
	var menu_card := PanelContainer.new()
	menu_card.name = "TitleMenuCard"
	menu_card.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	menu_card.offset_left = -460
	menu_card.offset_right = -48
	menu_card.offset_top = -410
	menu_card.offset_bottom = -48
	_style_panel(menu_card, Color(0.04, 0.07, 0.13, 0.90), Color("#facc15"), 2, 16, 28, 22)
	_title_view.add_child(menu_card)

	var m_vb := VBoxContainer.new()
	m_vb.add_theme_constant_override("separation", 14)
	menu_card.add_child(m_vb)

	var m_hdr := Label.new()
	m_hdr.text = "星環起源 · 主選單"
	m_hdr.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	m_hdr.add_theme_font_size_override("font_size", 22)
	m_hdr.add_theme_color_override("font_color", Color("#fef08a"))
	m_vb.add_child(m_hdr)

	var sep := HSeparator.new()
	m_vb.add_child(sep)

	_start_adventure_btn = Button.new()
	_start_adventure_btn.name = "StartAdventureBtn"
	_start_adventure_btn.text = "開始冒險（進入選角）"
	_start_adventure_btn.focus_mode = Control.FOCUS_NONE
	_start_adventure_btn.custom_minimum_size = Vector2(0, 62)
	_start_adventure_btn.add_theme_font_size_override("font_size", 22)
	_apply_green_button(_start_adventure_btn)
	_start_adventure_btn.pressed.connect(open_select_view)
	m_vb.add_child(_start_adventure_btn)

	var settings_btn := Button.new()
	settings_btn.name = "TitleSettingsBtn"
	settings_btn.text = "系統設定（按鍵／畫面）"
	settings_btn.focus_mode = Control.FOCUS_NONE
	settings_btn.custom_minimum_size = Vector2(0, 54)
	settings_btn.add_theme_font_size_override("font_size", 19)
	_style_custom_button(settings_btn, Color("#14243b"), Color("#1e3656"), Color("#0f172a"), Color("#38bdf8"), Color("#e0f2fe"))
	settings_btn.pressed.connect(open_settings)
	m_vb.add_child(settings_btn)

	var quit_btn := Button.new()
	quit_btn.name = "TitleQuitBtn"
	quit_btn.text = "離開遊戲"
	quit_btn.focus_mode = Control.FOCUS_NONE
	quit_btn.custom_minimum_size = Vector2(0, 52)
	quit_btn.add_theme_font_size_override("font_size", 19)
	_style_custom_button(quit_btn, Color("#3b1622"), Color("#521d2e"), Color("#290e17"), Color("#f43f5e"), Color("#fecdd3"))
	quit_btn.pressed.connect(func(): get_tree().quit())
	m_vb.add_child(quit_btn)

	var hint_lbl := Label.new()
	hint_lbl.text = "按 Enter 快速進入角色大廳  ｜  F11 切換全螢幕"
	hint_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hint_lbl.add_theme_font_size_override("font_size", 13)
	hint_lbl.add_theme_color_override("font_color", Color("#94a3b8"))
	m_vb.add_child(hint_lbl)

func _build_lobby_shell() -> void:
	# Responsive MarginContainer adapts cleanly across 1280x720, 1920x1080, and ultrawide screens.
	_lobby_shell = MarginContainer.new()
	_lobby_shell.name = "LobbyShell"
	_lobby_shell.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_lobby_shell.add_theme_constant_override("margin_left", 72)
	_lobby_shell.add_theme_constant_override("margin_right", 72)
	_lobby_shell.add_theme_constant_override("margin_top", 44)
	_lobby_shell.add_theme_constant_override("margin_bottom", 44)
	add_child(_lobby_shell)

	var frame := PanelContainer.new()
	frame.name = "LoginCardFrame"
	frame.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	frame.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_style_panel(frame, Color(0.04, 0.07, 0.13, 0.90), Color("#38bdf8"), 2, 16, 28, 22)
	_lobby_shell.add_child(frame)

	var root_vb := VBoxContainer.new()
	root_vb.add_theme_constant_override("separation", 14)
	frame.add_child(root_vb)

	var header := HBoxContainer.new()
	header.add_theme_constant_override("separation", 12)
	root_vb.add_child(header)

	var back_title_btn := Button.new()
	back_title_btn.name = "BackToTitleBtn"
	back_title_btn.text = "← 返回標題"
	back_title_btn.focus_mode = Control.FOCUS_NONE
	back_title_btn.custom_minimum_size = Vector2(128, 42)
	back_title_btn.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	back_title_btn.add_theme_font_size_override("font_size", 16)
	_style_custom_button(back_title_btn, Color("#172538"), Color("#243954"), Color("#0f172a"), Color("#64748b"), Color("#e2e8f0"))
	back_title_btn.pressed.connect(open_title_view)
	header.add_child(back_title_btn)

	var title_vb := VBoxContainer.new()
	title_vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title_vb.add_theme_constant_override("separation", 2)
	header.add_child(title_vb)

	var title_lbl := Label.new()
	title_lbl.text = "異界流亡：星環起源"
	title_lbl.add_theme_font_size_override("font_size", 30)
	title_lbl.add_theme_color_override("font_color", Color("#f8fafc"))
	title_vb.add_child(title_lbl)

	var sub_lbl := Label.new()
	sub_lbl.text = "帳號角色大廳　｜　最多 3 名角色，全帳號共享倉庫、天空之城進度與設定"
	sub_lbl.add_theme_font_size_override("font_size", 15)
	sub_lbl.add_theme_color_override("font_color", Color("#94a3b8"))
	title_vb.add_child(sub_lbl)

	var stash_pill := PanelContainer.new()
	stash_pill.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_style_panel(stash_pill, Color(0.06, 0.14, 0.22, 0.95), Color("#38d9a9"), 1, 8, 14, 8)
	header.add_child(stash_pill)

	_stash_badge_lbl = Label.new()
	_stash_badge_lbl.name = "SharedStashBadge"
	_stash_badge_lbl.text = "共用倉庫：0 件物品"
	_stash_badge_lbl.add_theme_font_size_override("font_size", 15)
	_stash_badge_lbl.add_theme_color_override("font_color", Color("#5eead4"))
	stash_pill.add_child(_stash_badge_lbl)

	var sky_pill := PanelContainer.new()
	sky_pill.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_style_panel(sky_pill, Color(0.08, 0.12, 0.24, 0.95), Color("#7dd3fc"), 1, 8, 14, 8)
	header.add_child(sky_pill)

	_sky_badge_lbl = Label.new()
	_sky_badge_lbl.name = "SkyProgressBadge"
	_sky_badge_lbl.text = "天空之城精英：0 / 4"
	_sky_badge_lbl.add_theme_font_size_override("font_size", 15)
	_sky_badge_lbl.add_theme_color_override("font_color", Color("#bae6fd"))
	sky_pill.add_child(_sky_badge_lbl)

	var lobby_settings_btn := Button.new()
	lobby_settings_btn.name = "LobbySettingsBtn"
	lobby_settings_btn.text = "設定"
	lobby_settings_btn.focus_mode = Control.FOCUS_NONE
	lobby_settings_btn.custom_minimum_size = Vector2(96, 40)
	lobby_settings_btn.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	lobby_settings_btn.add_theme_font_size_override("font_size", 16)
	_style_custom_button(lobby_settings_btn, Color("#172538"), Color("#243954"), Color("#0f172a"), Color("#38bdf8"), Color("#e0f2fe"))
	lobby_settings_btn.pressed.connect(open_settings)
	header.add_child(lobby_settings_btn)

	var lobby_quit_btn := Button.new()
	lobby_quit_btn.name = "LobbyQuitBtn"
	lobby_quit_btn.text = "離開遊戲"
	lobby_quit_btn.focus_mode = Control.FOCUS_NONE
	lobby_quit_btn.custom_minimum_size = Vector2(114, 40)
	lobby_quit_btn.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	lobby_quit_btn.add_theme_font_size_override("font_size", 16)
	_style_custom_button(lobby_quit_btn, Color("#3b1622"), Color("#521d2e"), Color("#290e17"), Color("#f43f5e"), Color("#fecdd3"))
	lobby_quit_btn.pressed.connect(func(): get_tree().quit())
	header.add_child(lobby_quit_btn)

	_status_lbl = Label.new()
	_status_lbl.name = "LoginStatusLabel"
	_status_lbl.text = "選擇角色（雙擊卡片或按 Enter 進入，← / → 切換欄位），或點擊空欄位建立新角色。"
	_status_lbl.add_theme_font_size_override("font_size", 15)
	_status_lbl.add_theme_color_override("font_color", Color("#bae6fd"))
	root_vb.add_child(_status_lbl)

	var content_area := Control.new()
	content_area.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	content_area.size_flags_vertical = Control.SIZE_EXPAND_FILL
	root_vb.add_child(content_area)

	_build_select_view(content_area)
	_build_create_view(content_area)
	_create_view.hide()

func _build_select_view(parent: Control) -> void:
	_select_view = VBoxContainer.new()
	_select_view.name = "SelectView"
	_select_view.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_select_view.add_theme_constant_override("separation", 20)
	parent.add_child(_select_view)

	var cards_row := HBoxContainer.new()
	cards_row.name = "CharacterSlotCards"
	cards_row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	cards_row.size_flags_vertical = Control.SIZE_EXPAND_FILL
	cards_row.add_theme_constant_override("separation", 20)
	_select_view.add_child(cards_row)

	_slot_cards.clear()
	_slot_entries.clear()
	for i in range(AccountSaveScript.MAX_CHARACTER_SLOTS):
		var card := PanelContainer.new()
		card.name = "SlotCard_%d" % i
		card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		card.size_flags_vertical = Control.SIZE_EXPAND_FILL
		_style_panel(card, Color(0.07, 0.11, 0.19, 0.94), Color("#334155"), 2, 12, 18, 16)
		cards_row.add_child(card)
		_slot_cards.append(card)

		var card_vb := VBoxContainer.new()
		card_vb.add_theme_constant_override("separation", 10)
		card.add_child(card_vb)

		var top_row := HBoxContainer.new()
		card_vb.add_child(top_row)

		var slot_hdr := Label.new()
		slot_hdr.text = "角色欄位 %d" % (i + 1)
		slot_hdr.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		slot_hdr.add_theme_font_size_override("font_size", 16)
		slot_hdr.add_theme_color_override("font_color", Color("#94a3b8"))
		top_row.add_child(slot_hdr)

		var tier_pill := PanelContainer.new()
		_style_panel(tier_pill, Color(0.10, 0.16, 0.28, 0.95), Color("#475569"), 1, 6, 10, 3)
		top_row.add_child(tier_pill)

		var tier_lbl := Label.new()
		tier_lbl.text = "初心者"
		tier_lbl.add_theme_font_size_override("font_size", 14)
		tier_lbl.add_theme_color_override("font_color", Color("#cbd5e1"))
		tier_pill.add_child(tier_lbl)

		var visual_row := HBoxContainer.new()
		visual_row.alignment = BoxContainer.ALIGNMENT_CENTER
		visual_row.add_theme_constant_override("separation", 14)
		card_vb.add_child(visual_row)

		var portrait_box := PanelContainer.new()
		portrait_box.custom_minimum_size = Vector2(156, 156)
		_style_panel(portrait_box, Color(0.05, 0.08, 0.14, 0.95), Color("#475569"), 2, 10, 6, 6)
		visual_row.add_child(portrait_box)

		var portrait := TextureRect.new()
		portrait.custom_minimum_size = Vector2(140, 140)
		portrait.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		portrait.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		portrait.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		portrait_box.add_child(portrait)

		var empty_plus := Label.new()
		empty_plus.text = "＋"
		empty_plus.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		empty_plus.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		empty_plus.mouse_filter = Control.MOUSE_FILTER_IGNORE
		empty_plus.add_theme_font_size_override("font_size", 56)
		empty_plus.add_theme_color_override("font_color", Color("#34d399"))
		empty_plus.visible = false
		portrait_box.add_child(empty_plus)

		var mini_sprite_box := PanelContainer.new()
		mini_sprite_box.custom_minimum_size = Vector2(124, 156)
		_style_panel(mini_sprite_box, Color(0.05, 0.08, 0.14, 0.92), Color("#334155"), 1, 10, 6, 6)
		visual_row.add_child(mini_sprite_box)

		var mini_sprite := TextureRect.new()
		mini_sprite.name = "SlotSpriteRect_%d" % i
		mini_sprite.custom_minimum_size = Vector2(108, 136)
		mini_sprite.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		mini_sprite.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		mini_sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		mini_sprite_box.add_child(mini_sprite)

		var name_lbl := Label.new()
		name_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		name_lbl.add_theme_font_size_override("font_size", 26)
		name_lbl.add_theme_color_override("font_color", Color("#f8fafc"))
		card_vb.add_child(name_lbl)

		var job_lbl := Label.new()
		job_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		job_lbl.add_theme_font_size_override("font_size", 18)
		job_lbl.add_theme_color_override("font_color", Color("#5eead4"))
		card_vb.add_child(job_lbl)

		var meta_lbl := Label.new()
		meta_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		meta_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		meta_lbl.size_flags_vertical = Control.SIZE_EXPAND_FILL
		meta_lbl.add_theme_font_size_override("font_size", 16)
		meta_lbl.add_theme_color_override("font_color", Color("#cbd5e1"))
		card_vb.add_child(meta_lbl)

		var select_btn := Button.new()
		select_btn.name = "SelectSlotBtn_%d" % i
		select_btn.text = "選擇此角色"
		select_btn.focus_mode = Control.FOCUS_NONE
		select_btn.custom_minimum_size = Vector2(0, 42)
		select_btn.add_theme_font_size_override("font_size", 16)
		var captured_i := i
		select_btn.pressed.connect(func():
			if _is_slot_occupied(captured_i):
				select_slot(captured_i)
			else:
				open_create_view()
		)
		card_vb.add_child(select_btn)

		card.gui_input.connect(func(ev: InputEvent):
			if ev is InputEventMouseButton and ev.pressed and ev.button_index == MOUSE_BUTTON_LEFT:
				if _is_slot_occupied(captured_i):
					select_slot(captured_i)
					if (ev as InputEventMouseButton).double_click:
						enter_selected_character()
				else:
					open_create_view()
		)

		_slot_entries.append({
			"card": card,
			"slot_hdr": slot_hdr,
			"tier_pill": tier_pill,
			"tier_lbl": tier_lbl,
			"portrait_box": portrait_box,
			"portrait": portrait,
			"empty_plus": empty_plus,
			"mini_sprite_box": mini_sprite_box,
			"mini_sprite": mini_sprite,
			"sprite_frames": null,
			"sprite_frame_idx": 0,
			"name_lbl": name_lbl,
			"job_lbl": job_lbl,
			"meta_lbl": meta_lbl,
			"select_btn": select_btn,
		})

	var actions := HBoxContainer.new()
	actions.name = "ActionButtons"
	actions.alignment = BoxContainer.ALIGNMENT_CENTER
	actions.add_theme_constant_override("separation", 24)
	_select_view.add_child(actions)

	_enter_btn = Button.new()
	_enter_btn.name = "EnterGameBtn"
	_enter_btn.text = "進入遊戲 (Enter)"
	_enter_btn.focus_mode = Control.FOCUS_NONE
	_enter_btn.custom_minimum_size = Vector2(256, 58)
	_enter_btn.add_theme_font_size_override("font_size", 22)
	_enter_btn.pressed.connect(enter_selected_character)
	actions.add_child(_enter_btn)

	_create_btn = Button.new()
	_create_btn.name = "CreateCharBtn"
	_create_btn.text = "＋ 建立角色"
	_create_btn.focus_mode = Control.FOCUS_NONE
	_create_btn.custom_minimum_size = Vector2(240, 58)
	_create_btn.add_theme_font_size_override("font_size", 22)
	_create_btn.pressed.connect(open_create_view)
	actions.add_child(_create_btn)

	_delete_btn = Button.new()
	_delete_btn.name = "DeleteCharBtn"
	_delete_btn.text = "刪除角色"
	_delete_btn.focus_mode = Control.FOCUS_NONE
	_delete_btn.custom_minimum_size = Vector2(240, 58)
	_delete_btn.add_theme_font_size_override("font_size", 22)
	_delete_btn.pressed.connect(request_delete_selected)
	actions.add_child(_delete_btn)

func _build_create_view(parent: Control) -> void:
	_create_view = HBoxContainer.new()
	_create_view.name = "CreateView"
	_create_view.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_create_view.add_theme_constant_override("separation", 24)
	parent.add_child(_create_view)

	var preview_panel := PanelContainer.new()
	preview_panel.name = "PreviewPanel"
	preview_panel.custom_minimum_size = Vector2(450, 0)
	preview_panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_style_panel(preview_panel, Color(0.07, 0.11, 0.20, 0.96), Color("#475569"), 2, 12, 20, 18)
	_create_view.add_child(preview_panel)

	var p_vb := VBoxContainer.new()
	p_vb.add_theme_constant_override("separation", 14)
	preview_panel.add_child(p_vb)

	var p_title := Label.new()
	p_title.text = "初心者外觀與武器預覽"
	p_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	p_title.add_theme_font_size_override("font_size", 22)
	p_title.add_theme_color_override("font_color", Color("#5eead4"))
	p_vb.add_child(p_title)

	var preview_imgs := HBoxContainer.new()
	preview_imgs.alignment = BoxContainer.ALIGNMENT_CENTER
	preview_imgs.add_theme_constant_override("separation", 12)
	p_vb.add_child(preview_imgs)

	var portrait_card := PanelContainer.new()
	portrait_card.custom_minimum_size = Vector2(130, 130)
	_style_panel(portrait_card, Color(0.05, 0.08, 0.14, 0.95), Color("#38bdf8"), 2, 8, 6, 6)
	preview_imgs.add_child(portrait_card)

	_preview_portrait = TextureRect.new()
	_preview_portrait.name = "PreviewPortraitRect"
	_preview_portrait.custom_minimum_size = Vector2(114, 114)
	_preview_portrait.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_preview_portrait.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_preview_portrait.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	portrait_card.add_child(_preview_portrait)

	var sprite_card := PanelContainer.new()
	sprite_card.custom_minimum_size = Vector2(130, 130)
	_style_panel(sprite_card, Color(0.05, 0.08, 0.14, 0.95), Color("#4ade80"), 2, 8, 6, 6)
	preview_imgs.add_child(sprite_card)

	_preview_sprite = TextureRect.new()
	_preview_sprite.name = "PreviewSpriteRect"
	_preview_sprite.custom_minimum_size = Vector2(114, 114)
	_preview_sprite.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_preview_sprite.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_preview_sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	sprite_card.add_child(_preview_sprite)

	_preview_weapon_card = PanelContainer.new()
	_preview_weapon_card.custom_minimum_size = Vector2(130, 130)
	_style_panel(_preview_weapon_card, Color(0.05, 0.08, 0.14, 0.95), Color("#fb927d"), 2, 8, 6, 6)
	preview_imgs.add_child(_preview_weapon_card)

	_preview_weapon = TextureRect.new()
	_preview_weapon.name = "PreviewWeaponRect"
	_preview_weapon.custom_minimum_size = Vector2(114, 114)
	_preview_weapon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_preview_weapon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_preview_weapon.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_preview_weapon_card.add_child(_preview_weapon)

	_preview_info_card = PanelContainer.new()
	_preview_info_card.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_style_panel(_preview_info_card, Color(0.05, 0.09, 0.17, 0.95), Color("#38bdf8"), 2, 10, 16, 14)
	p_vb.add_child(_preview_info_card)

	var info_vb := VBoxContainer.new()
	info_vb.add_theme_constant_override("separation", 8)
	_preview_info_card.add_child(info_vb)

	_preview_title_lbl = Label.new()
	_preview_title_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_preview_title_lbl.add_theme_font_size_override("font_size", 20)
	_preview_title_lbl.add_theme_color_override("font_color", Color("#f8fafc"))
	info_vb.add_child(_preview_title_lbl)

	_preview_job_lbl = Label.new()
	_preview_job_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_preview_job_lbl.add_theme_font_size_override("font_size", 17)
	_preview_job_lbl.add_theme_color_override("font_color", Color("#fb927d"))
	info_vb.add_child(_preview_job_lbl)

	var info_sep := HSeparator.new()
	info_vb.add_child(info_sep)

	_preview_caption = Label.new()
	_preview_caption.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_preview_caption.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_preview_caption.add_theme_font_size_override("font_size", 15)
	_preview_caption.add_theme_color_override("font_color", Color("#cbd5e1"))
	info_vb.add_child(_preview_caption)

	var form_vb := VBoxContainer.new()
	form_vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	form_vb.size_flags_vertical = Control.SIZE_EXPAND_FILL
	form_vb.add_theme_constant_override("separation", 14)
	_create_view.add_child(form_vb)

	var name_row := HBoxContainer.new()
	name_row.add_theme_constant_override("separation", 12)
	form_vb.add_child(name_row)

	var name_lbl := Label.new()
	name_lbl.text = "角色名稱"
	name_lbl.custom_minimum_size = Vector2(92, 0)
	name_lbl.add_theme_font_size_override("font_size", 18)
	name_lbl.add_theme_color_override("font_color", Color("#e2e8f0"))
	name_row.add_child(name_lbl)

	_name_input = LineEdit.new()
	_name_input.name = "CharNameInput"
	_name_input.placeholder_text = "輸入角色名稱（留空預設冒險者）"
	_name_input.max_length = 16
	_name_input.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_name_input.custom_minimum_size = Vector2(0, 44)
	_name_input.add_theme_font_size_override("font_size", 18)
	_name_input.text_changed.connect(func(_t: String): _update_name_counter())
	name_row.add_child(_name_input)

	_name_count_lbl = Label.new()
	_name_count_lbl.text = "0 / 16"
	_name_count_lbl.custom_minimum_size = Vector2(62, 0)
	_name_count_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_name_count_lbl.add_theme_font_size_override("font_size", 15)
	_name_count_lbl.add_theme_color_override("font_color", Color("#94a3b8"))
	name_row.add_child(_name_count_lbl)

	var rnd_btn := Button.new()
	rnd_btn.name = "RandomNameBtn"
	rnd_btn.text = "隨機名稱"
	rnd_btn.focus_mode = Control.FOCUS_NONE
	rnd_btn.custom_minimum_size = Vector2(124, 44)
	rnd_btn.add_theme_font_size_override("font_size", 16)
	_style_custom_button(rnd_btn, Color("#1e293b"), Color("#334155"), Color("#0f172a"), Color("#64748b"), Color("#f8fafc"))
	rnd_btn.pressed.connect(func(): pick_random_name())
	name_row.add_child(rnd_btn)

	var gender_row := HBoxContainer.new()
	gender_row.add_theme_constant_override("separation", 12)
	form_vb.add_child(gender_row)

	var gender_lbl := Label.new()
	gender_lbl.text = "角色性別"
	gender_lbl.custom_minimum_size = Vector2(92, 0)
	gender_lbl.add_theme_font_size_override("font_size", 18)
	gender_lbl.add_theme_color_override("font_color", Color("#e2e8f0"))
	gender_row.add_child(gender_lbl)

	_male_btn = Button.new()
	_male_btn.name = "GenderMaleBtn"
	_male_btn.text = "男"
	_male_btn.focus_mode = Control.FOCUS_NONE
	_male_btn.custom_minimum_size = Vector2(148, 44)
	_male_btn.add_theme_font_size_override("font_size", 18)
	_male_btn.pressed.connect(func(): set_create_gender("male"))
	gender_row.add_child(_male_btn)

	_female_btn = Button.new()
	_female_btn.name = "GenderFemaleBtn"
	_female_btn.text = "女"
	_female_btn.focus_mode = Control.FOCUS_NONE
	_female_btn.custom_minimum_size = Vector2(148, 44)
	_female_btn.add_theme_font_size_override("font_size", 18)
	_female_btn.pressed.connect(func(): set_create_gender("female"))
	gender_row.add_child(_female_btn)

	var wpn_title := Label.new()
	wpn_title.text = "選擇初心者 Lv.0 武器（六選一，卡片標示對應未來職業與近／遠程定位）"
	wpn_title.add_theme_font_size_override("font_size", 18)
	wpn_title.add_theme_color_override("font_color", Color("#fde047"))
	form_vb.add_child(wpn_title)

	var wpn_grid := GridContainer.new()
	wpn_grid.name = "StarterWeaponGrid"
	wpn_grid.columns = 3
	wpn_grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	wpn_grid.size_flags_vertical = Control.SIZE_EXPAND_FILL
	wpn_grid.add_theme_constant_override("h_separation", 12)
	wpn_grid.add_theme_constant_override("v_separation", 12)
	form_vb.add_child(wpn_grid)

	_weapon_buttons.clear()
	for wid: String in ItemDB.STARTER_WEAPON_IDS:
		var info := ItemDB.get_item(wid)
		var hint_job := str(info.get("starter_job_hint", "warrior"))
		var spec := ItemDB.get_class_spec(hint_job)
		var job_name := str(spec.get("name", JOB_DISPLAY_NAMES.get(hint_job, hint_job)))
		var range_tag := "遠程" if bool(spec.get("ranged", false)) else ("中距" if hint_job == "lancer" else "近戰")
		var btn := Button.new()
		btn.name = "StarterWeaponBtn_%s" % wid
		btn.focus_mode = Control.FOCUS_NONE
		btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		btn.size_flags_vertical = Control.SIZE_EXPAND_FILL
		btn.custom_minimum_size = Vector2(0, 118)
		btn.icon = PixelArt.get_tex(str(info.get("icon", "class_sword")))
		btn.expand_icon = true
		btn.alignment = HORIZONTAL_ALIGNMENT_LEFT
		btn.add_theme_font_size_override("font_size", 15)
		var crit_pct := roundi(float(info.get("crit_bonus", 0.0)) * 100.0)
		btn.text = "%s\n%s・%s\n攻 %d｜暴 %d%%｜命 %d" % [
			str(info.get("name", wid)),
			job_name,
			range_tag,
			int(info.get("attack", 0)),
			crit_pct,
			int(info.get("hit_bonus", 0)),
		]
		var captured_wid := wid
		btn.pressed.connect(func(): set_create_weapon(captured_wid))
		wpn_grid.add_child(btn)
		_weapon_buttons[wid] = btn

	var footer := HBoxContainer.new()
	footer.alignment = BoxContainer.ALIGNMENT_END
	footer.add_theme_constant_override("separation", 14)
	form_vb.add_child(footer)

	_cancel_create_btn = Button.new()
	_cancel_create_btn.name = "CancelCreateBtn"
	_cancel_create_btn.text = "返回選角 (Esc)"
	_cancel_create_btn.focus_mode = Control.FOCUS_NONE
	_cancel_create_btn.custom_minimum_size = Vector2(180, 50)
	_cancel_create_btn.add_theme_font_size_override("font_size", 18)
	_style_custom_button(_cancel_create_btn, Color("#1e293b"), Color("#334155"), Color("#0f172a"), Color("#64748b"), Color("#f8fafc"))
	_cancel_create_btn.pressed.connect(close_create_view)
	footer.add_child(_cancel_create_btn)

	_create_only_btn = Button.new()
	_create_only_btn.name = "CreateOnlyBtn"
	_create_only_btn.text = "建立並回大廳"
	_create_only_btn.focus_mode = Control.FOCUS_NONE
	_create_only_btn.custom_minimum_size = Vector2(190, 50)
	_create_only_btn.add_theme_font_size_override("font_size", 18)
	_style_custom_button(_create_only_btn, Color("#15304a"), Color("#1e4468"), Color("#0f2235"), Color("#38bdf8"), Color("#e0f2fe"))
	_create_only_btn.pressed.connect(_on_create_only_pressed)
	footer.add_child(_create_only_btn)

	_confirm_create_btn = Button.new()
	_confirm_create_btn.name = "ConfirmCreateBtn"
	_confirm_create_btn.text = "創角並立即出發"
	_confirm_create_btn.focus_mode = Control.FOCUS_NONE
	_confirm_create_btn.custom_minimum_size = Vector2(236, 50)
	_confirm_create_btn.add_theme_font_size_override("font_size", 18)
	_apply_green_button(_confirm_create_btn)
	_confirm_create_btn.pressed.connect(_on_confirm_create_pressed)
	footer.add_child(_confirm_create_btn)

func _update_name_counter() -> void:
	if _name_count_lbl != null and _name_input != null:
		_name_count_lbl.text = "%d / %d" % [_name_input.text.length(), _name_input.max_length]

func _on_create_only_pressed() -> void:
	create_character_and_stay()

func _on_confirm_create_pressed() -> void:
	var res := create_character(_name_input.text, _create_gender, _create_weapon_id)
	if bool(res.get("ok", false)):
		enter_selected_character()

func _refresh_ui() -> void:
	var count := get_character_count()
	if count > 0 and not _is_slot_occupied(_selected_slot):
		_selected_slot = _find_first_occupied_slot()
	elif count == 0:
		_selected_slot = -1

	if _title_summary_lbl != null:
		_title_summary_lbl.text = "NewfoundExile v2  ｜  已有 %d / %d 名角色" % [count, AccountSaveScript.MAX_CHARACTER_SLOTS]

	var stash: Variant = _account.get("shared_stash", [])
	var stash_count := (stash as Array).size() if stash is Array else 0
	if _stash_badge_lbl != null:
		_stash_badge_lbl.text = "共用倉庫：%d 件物品" % stash_count

	var sky_regions: Array[int] = AccountSaveScript.sky_elite_regions(_account)
	if _sky_badge_lbl != null:
		_sky_badge_lbl.text = "天空之城精英：%d / 4%s" % [sky_regions.size(), "（已解鎖）" if AccountSaveScript.sky_city_2_unlocked(_account) else ""]

	var chars: Array = _account.get("characters", [null, null, null]) as Array
	for i in range(AccountSaveScript.MAX_CHARACTER_SLOTS):
		var entry: Dictionary = _slot_entries[i]
		var card: PanelContainer = entry["card"]
		var tier_pill: PanelContainer = entry["tier_pill"]
		var tier_lbl: Label = entry["tier_lbl"]
		var portrait_box: PanelContainer = entry["portrait_box"]
		var portrait: TextureRect = entry["portrait"]
		var empty_plus: Label = entry["empty_plus"]
		var mini_sprite_box: PanelContainer = entry["mini_sprite_box"]
		var mini_sprite: TextureRect = entry["mini_sprite"]
		var name_lbl: Label = entry["name_lbl"]
		var job_lbl: Label = entry["job_lbl"]
		var meta_lbl: Label = entry["meta_lbl"]
		var select_btn: Button = entry["select_btn"]
		var ch_raw: Variant = chars[i] if i < chars.size() else null

		if ch_raw is Dictionary:
			var ch := ch_raw as Dictionary
			var is_sel := (i == _selected_slot)
			var job_key := str(ch.get("job_id", "novice"))
			var gender_key := str(ch.get("gender", "male"))
			var gender_txt := "女" if gender_key == "female" else "男"
			var job_txt := str(JOB_DISPLAY_NAMES.get(job_key, job_key))
			var tier_idx := clampi(int(ch.get("job_tier", 0)), 0, TIER_LABELS.size() - 1)
			var spec := ItemDB.get_class_spec(job_key)
			var accent := Color(str(spec.get("accent", "#38bdf8")))
			var scene_id := str(ch.get("current_scene", Registry.SCENE_TUTORIAL))
			var scene_txt := str(Registry.scene(scene_id).get("display_name", scene_id))
			var wpn_txt := "無"
			var wpn_icon := ""
			var eq_raw: Variant = ch.get("equipment", {})
			if eq_raw is Dictionary:
				var wpn_raw: Variant = (eq_raw as Dictionary).get("weapon", null)
				if wpn_raw is Dictionary:
					var wd := wpn_raw as Dictionary
					var wid := str(wd.get("id", ""))
					if wid != "":
						var enh := int(wd.get("enhance_level", 0))
						wpn_txt = "%s +%d" % [ItemDB.get_item_name(wid), enh] if enh > 0 else ItemDB.get_item_name(wid)
						wpn_icon = str(ItemDB.get_item(wid).get("icon", ""))

			tier_pill.visible = true
			tier_lbl.text = TIER_LABELS[tier_idx]
			tier_lbl.add_theme_color_override("font_color", accent)
			_style_panel(tier_pill, Color(0.08, 0.14, 0.24, 0.96), accent, 1, 6, 10, 3)

			portrait.texture = PixelArt.get_character_portrait(job_key, gender_key)
			empty_plus.visible = false
			_style_panel(portrait_box, Color(0.05, 0.08, 0.14, 0.96), accent, 2, 10, 6, 6)

			var armed := WeaponHoldStyles.armed_set_for(job_key, wpn_icon)
			var sf: SpriteFrames = PixelArt.get_armed_sprite_frames(str(armed.get("frames", "")), gender_key, armed.get("skill_frames", ""), str(armed.get("motion_frames", "")))
			if sf == null:
				sf = PixelArt.get_character_sprite_frames(job_key, gender_key, false)
			entry["sprite_frames"] = sf
			entry["sprite_frame_idx"] = 0
			mini_sprite_box.visible = true
			mini_sprite.visible = true
			if sf != null and sf.has_animation(&"idle_s") and sf.get_frame_count(&"idle_s") > 0:
				mini_sprite.texture = sf.get_frame_texture(&"idle_s", 0)
			else:
				mini_sprite.texture = portrait.texture

			name_lbl.text = str(ch.get("name", "冒險者"))
			job_lbl.text = "Lv.%d %s（%s）" % [int(ch.get("level", 1)), job_txt, gender_txt]
			job_lbl.add_theme_color_override("font_color", accent)
			meta_lbl.text = "武器：%s\n位置：%s\n金幣：%d G" % [wpn_txt, scene_txt, int(ch.get("gold", 0))]

			select_btn.visible = true
			select_btn.text = "已選擇（雙擊進入）" if is_sel else "選擇此角色"
			if is_sel:
				_style_panel(card, Color(0.08, 0.16, 0.27, 0.96), GREEN_BORDER, 3, 12, 18, 16)
				_apply_green_button(select_btn)
			else:
				_style_panel(card, Color(0.07, 0.11, 0.19, 0.92), Color("#38bdf8"), 2, 12, 18, 16)
				_style_custom_button(select_btn, Color("#172a3a"), Color("#1f3b52"), Color("#0f172a"), Color("#38bdf8"), Color("#f8fafc"))
		else:
			tier_pill.visible = false
			portrait.texture = null
			empty_plus.visible = true
			_style_panel(portrait_box, Color(0.05, 0.10, 0.14, 0.85), Color("#34d399"), 2, 10, 6, 6)
			entry["sprite_frames"] = null
			mini_sprite_box.visible = false
			mini_sprite.visible = false
			name_lbl.text = "空角色欄位"
			job_lbl.text = "尚可建立新角色"
			job_lbl.add_theme_color_override("font_color", Color("#94a3b8"))
			meta_lbl.text = "點擊此卡片或下方「＋ 建立角色」\n立即開啟星環原野冒險"
			select_btn.visible = true
			select_btn.text = "＋ 建立新角色"
			_style_custom_button(select_btn, Color("#112622"), Color("#173a32"), Color("#0b1a17"), Color("#34d399"), Color("#a7f3d0"))
			_style_panel(card, Color(0.05, 0.08, 0.14, 0.78), Color("#334155"), 1, 12, 18, 16)

	_apply_three_button_state(count)

func _apply_three_button_state(char_count: int) -> void:
	var has_chars := char_count > 0
	var has_room := char_count < AccountSaveScript.MAX_CHARACTER_SLOTS

	_enter_btn.disabled = not has_chars
	_enter_is_green = has_chars
	if _enter_is_green:
		_apply_green_button(_enter_btn)
	else:
		_apply_gray_button(_enter_btn)

	_delete_btn.disabled = not has_chars
	_delete_is_red = has_chars
	if _delete_is_red:
		_apply_red_button(_delete_btn)
	else:
		_apply_gray_button(_delete_btn)

	_create_btn.disabled = not has_room
	_create_is_green = has_room
	if _create_is_green:
		_apply_green_button(_create_btn)
	else:
		_apply_gray_button(_create_btn)

func _refresh_create_view() -> void:
	_preview_portrait.texture = PixelArt.get_character_portrait("novice", _create_gender)
	var wpn_info := ItemDB.get_item(_create_weapon_id)
	var wpn_icon_key := str(wpn_info.get("icon", "class_sword"))
	if _preview_weapon != null:
		_preview_weapon.texture = PixelArt.get_tex(wpn_icon_key)

	var armed := WeaponHoldStyles.armed_set_for("novice", wpn_icon_key)
	_preview_frames = PixelArt.get_armed_sprite_frames(str(armed.get("frames", "")), _create_gender)
	if _preview_frames == null:
		_preview_frames = PixelArt.get_character_sprite_frames("novice", _create_gender, false)
	_preview_frame_idx = 0
	_preview_anim_timer = 0.0
	if _preview_frames != null and _preview_frames.has_animation(&"idle_s") and _preview_frames.get_frame_count(&"idle_s") > 0:
		_preview_sprite.texture = _preview_frames.get_frame_texture(&"idle_s", 0)
	else:
		_preview_sprite.texture = _preview_portrait.texture

	if _create_gender == "male":
		_apply_green_button(_male_btn)
		_style_custom_button(_female_btn, Color("#1e293b"), Color("#334155"), Color("#0f172a"), Color("#475569"), Color("#cbd5e1"))
	else:
		_style_custom_button(_male_btn, Color("#1e293b"), Color("#334155"), Color("#0f172a"), Color("#475569"), Color("#cbd5e1"))
		_apply_green_button(_female_btn)

	for wid: String in _weapon_buttons.keys():
		var btn: Button = _weapon_buttons[wid]
		var w_info := ItemDB.get_item(wid)
		var h_job := str(w_info.get("starter_job_hint", "warrior"))
		var accent := Color(str(ItemDB.get_class_spec(h_job).get("accent", "#38bdf8")))
		if wid == _create_weapon_id:
			_apply_green_button(btn)
		else:
			_style_custom_button(btn, Color("#10192b"), Color("#192842"), Color("#0d1524"), accent, Color("#e2e8f0"))

	var hint_job := str(wpn_info.get("starter_job_hint", "warrior"))
	var spec := ItemDB.get_class_spec(hint_job)
	var job_accent := Color(str(spec.get("accent", "#38bdf8")))
	var job_name := str(spec.get("name", JOB_DISPLAY_NAMES.get(hint_job, hint_job)))
	var job_title := str(spec.get("title", ""))
	var range_tag := "遠程" if bool(spec.get("ranged", false)) else ("中距" if hint_job == "lancer" else "近戰")
	var village_id := str(spec.get("village_scene_id", ""))
	var village_name := str(Registry.scene(village_id).get("display_name", village_id)) if not village_id.is_empty() else "各職業村莊"
	var gender_txt := "女" if _create_gender == "female" else "男"
	var crit_pct := roundi(float(wpn_info.get("crit_bonus", 0.0)) * 100.0)

	if _preview_weapon_card != null:
		_style_panel(_preview_weapon_card, Color(0.05, 0.08, 0.14, 0.96), job_accent, 2, 8, 6, 6)
	if _preview_info_card != null:
		_style_panel(_preview_info_card, Color(0.05, 0.09, 0.17, 0.95), job_accent, 2, 10, 16, 14)
	if _preview_title_lbl != null:
		_preview_title_lbl.text = "%s（%s）" % [str(wpn_info.get("name", _create_weapon_id)), str(wpn_info.get("weapon_category", ""))]
	if _preview_job_lbl != null:
		_preview_job_lbl.text = "對應未來職業：%s・%s（%s）" % [job_name, job_title, range_tag]
		_preview_job_lbl.add_theme_color_override("font_color", job_accent)

	_preview_caption.text = "Lv.1 初心者（%s）\n基礎攻擊 %d  ｜  暴擊率 %d%%  ｜  命中 %d\n\n對應轉職村莊：%s\n%s\n\n※ 達 Lv.10 可於任一村莊自由轉職；完成一轉後新手武器將鎖定不可再裝備。" % [
		gender_txt,
		int(wpn_info.get("attack", 0)),
		crit_pct,
		int(wpn_info.get("hit_bonus", 0)),
		village_name,
		str(spec.get("summary", "")),
	]

func _apply_green_button(btn: Button) -> void:
	_style_custom_button(btn, GREEN_BG, GREEN_HOVER, GREEN_PRESSED, GREEN_BORDER, GREEN_FONT)

func _apply_red_button(btn: Button) -> void:
	_style_custom_button(btn, RED_BG, RED_HOVER, RED_PRESSED, RED_BORDER, RED_FONT)

func _apply_gray_button(btn: Button) -> void:
	_style_custom_button(btn, GRAY_BG, GRAY_BG, GRAY_BG, GRAY_BORDER, GRAY_FONT)

func _style_custom_button(btn: Button, bg: Color, hover_bg: Color, pressed_bg: Color, border: Color, font_col: Color) -> void:
	var normal := StyleBoxFlat.new()
	normal.bg_color = bg
	normal.border_color = border
	normal.set_border_width_all(2)
	normal.set_corner_radius_all(10)
	normal.content_margin_left = 12
	normal.content_margin_right = 12
	normal.content_margin_top = 8
	normal.content_margin_bottom = 8
	btn.add_theme_stylebox_override("normal", normal)

	var hover := normal.duplicate() as StyleBoxFlat
	hover.bg_color = hover_bg
	btn.add_theme_stylebox_override("hover", hover)

	var pressed := normal.duplicate() as StyleBoxFlat
	pressed.bg_color = pressed_bg
	btn.add_theme_stylebox_override("pressed", pressed)

	var disabled := normal.duplicate() as StyleBoxFlat
	disabled.bg_color = GRAY_BG
	disabled.border_color = GRAY_BORDER
	btn.add_theme_stylebox_override("disabled", disabled)

	btn.add_theme_color_override("font_color", font_col)
	btn.add_theme_color_override("font_hover_color", font_col)
	btn.add_theme_color_override("font_pressed_color", font_col)
	btn.add_theme_color_override("font_disabled_color", GRAY_FONT)

func _style_panel(panel: PanelContainer, bg_col: Color, border_col: Color, bw: int = 2, rad: int = 8, pad_x: int = 12, pad_y: int = 10) -> void:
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

func _make_shade_gradient(top_col: Color, bottom_col: Color) -> GradientTexture2D:
	var grad := Gradient.new()
	grad.colors = PackedColorArray([top_col, top_col.lerp(bottom_col, 0.45), bottom_col])
	grad.offsets = PackedFloat32Array([0.0, 0.42, 1.0])
	var tex := GradientTexture2D.new()
	tex.gradient = grad
	tex.width = 16
	tex.height = 256
	tex.fill = GradientTexture2D.FILL_LINEAR
	tex.fill_from = Vector2(0.5, 0.0)
	tex.fill_to = Vector2(0.5, 1.0)
	return tex

func _make_fallback_backdrop_gradient() -> GradientTexture2D:
	var grad := Gradient.new()
	grad.colors = PackedColorArray([Color("#060a14"), Color("#0e1a32"), Color("#152542"), Color("#09101f")])
	grad.offsets = PackedFloat32Array([0.0, 0.38, 0.72, 1.0])
	var tex := GradientTexture2D.new()
	tex.gradient = grad
	tex.width = 16
	tex.height = 256
	tex.fill = GradientTexture2D.FILL_LINEAR
	tex.fill_from = Vector2(0.5, 0.0)
	tex.fill_to = Vector2(0.5, 1.0)
	return tex

func _adjust_window_to_screen() -> void:
	if DisplayServer.get_name() == "headless":
		return
	var mode := DisplayServer.window_get_mode()
	if mode == DisplayServer.WINDOW_MODE_FULLSCREEN or mode == DisplayServer.WINDOW_MODE_EXCLUSIVE_FULLSCREEN:
		return
	var screen_idx := DisplayServer.window_get_current_screen()
	var usable: Rect2i = DisplayServer.screen_get_usable_rect(screen_idx)
	if usable.size.x <= 0 or usable.size.y <= 0:
		return
	var max_w: int = int(usable.size.x * 0.85)
	var max_h: int = int(usable.size.y * 0.85)
	var target_w: int = mini(max_w, int(max_h * 16.0 / 9.0))
	var target_h: int = int(target_w * 9.0 / 16.0)
	target_w = maxi(960, target_w)
	target_h = maxi(540, target_h)
	var win_size := Vector2i(target_w, target_h)
	DisplayServer.window_set_size(win_size)
	var pos := usable.position + (usable.size - win_size) / 2
	DisplayServer.window_set_position(pos)
