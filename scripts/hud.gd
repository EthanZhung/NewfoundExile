extends CanvasLayer

signal scene_switch_requested
signal save_requested
signal restart_requested
signal village_teleport_requested(scene_id: String, village_name: String)
signal scene_teleport_requested(target_scene: String, banner_name: String)
signal atlas_open_requested
signal stats_panel_requested
signal forge_panel_requested
signal keybinds_changed(keybinds: Dictionary)
signal stash_deposit_requested(inv_index: int)
signal stash_withdraw_requested(stash_index: int)
signal return_to_login_requested
signal reduced_ancient_vfx_changed(enabled: bool)
signal sfx_volume_changed(value: float)

const SlotButton = preload("res://scripts/inventory_slot_button.gd")
const Player = preload("res://scripts/player.gd")
const BagPageButton = preload("res://scripts/ui/bag_page_button.gd")
const ShopSellPanel = preload("res://scripts/ui/shop_sell_panel.gd")
const AtlasInstance = preload("res://scripts/dungeon/atlas_instance.gd")
const Registry = preload("res://scripts/world_registry.gd")
const InputCfg = preload("res://scripts/core/input_config.gd")
const StashPanelScript = preload("res://scripts/ui/stash_panel.gd")
const WorldMapPanelScript = preload("res://scripts/ui/world_map_panel.gd")
const StatPanelScript = preload("res://scripts/ui/stat_panel.gd")
const AutoBattlePanelScript = preload("res://scripts/ui/auto_battle_panel.gd")
const ForgePanelScript = preload("res://scripts/ui/forge_panel.gd")
const JobSystemScript = preload("res://scripts/core/job_system.gd")
const EquipmentInstance = preload("res://scripts/equipment/equipment_instance.gd")
const Appraisal = preload("res://scripts/equipment/appraisal.gd")
const EnemyDataScript = preload("res://scripts/enemies/enemy_data.gd")
const EquipmentTooltipScript = preload("res://scripts/ui/equipment_tooltip.gd")
const SkillDataScript = preload("res://scripts/skills/skill_data.gd")
const Sfx = preload("res://scripts/core/sfx.gd")
const TUTORIAL_KEYS := {
	"move_up": "↑", "move_left": "←", "move_down": "↓", "move_right": "→",
}
const TUTORIAL_BADGE_NAMES := {
	"move_up": "MoveUp", "move_left": "MoveLeft", "move_down": "MoveDown", "move_right": "MoveRight",
}
const FADE_IN_SECONDS := 0.35
const FADE_HOLD_SECONDS := 0.25
const FADE_OUT_SECONDS := 0.40
const LOCAL_MAP_CENTER := Vector2i(60, 60)
const LOCAL_MAP_ZOOM := 2.5
const SKY_MAP_ZOOM := 1.65
const ADVENTURER_COUNT := 5
const PARTY_REFRESH_INTERVAL := 0.2
const PARTY_MARKER := Color("#4ade80")
const ADVENTURER_MARKER := Color("#cbd5e1")
const DOWNED_MARKER := Color("#64748b")

var _backpack_panel: PanelContainer
var _job_panel: PanelContainer
var _shop_panel: PanelContainer
var _shop_gold_lbl: Label
var _shop_bag_btn: Button
var _shop_buy_rows: Array[Dictionary] = []
var _shop_sell: ShopSellPanel
var _reset_confirm: ConfirmationDialog
## Asks before the first advancement takes the starter weapon.
var _advance_confirm: ConfirmationDialog
var _advance_confirm_job := ""
var _shade: ColorRect
var _exp_bar: ProgressBar
var _exp_lbl: Label
var _bag_button: Button
var _stat_button: Button
var _job_button: Button
var _bag_title: Label
var _job_status: Label
var _job_progress: ProgressBar
var _job_actions: Dictionary = {}
var _detail: Label
var _equip_tooltip: PanelContainer
var _equip_btn: Button
var _use_btn: Button
var _move_btn: Button
var _drop_btn: Button
var _selected_bag_slot := -1
var _inspected_slot := -1
var _selected_equip_slot := ""
var _inspected_equip_slot := ""
var _equip_slot_boxes: Dictionary = {}
var _equip_slot_icons: Dictionary = {}
var _equip_slot_names: Dictionary = {}
var _equip_slot_badges: Dictionary = {}
var _pickup_flash: Tween
var reduced_ancient_vfx: bool = false
var _pause_ancient_vfx_btn: Button
var _ancient_anim_time: float = 0.0
var _has_visible_ancient: bool = false

var player_ref: Node
var world_ref: Node

var _portrait_rect: TextureRect
var _scene_badge_lbl: Label
var _controls_help_panel: PanelContainer
var _help_lbl: Label
var _char_lbl: Label
var _hp_bar: ProgressBar
var _hp_lbl: Label
## SHIELD-001: base shield layers (one pip each) and refill countdown, under the HP bar.
var _shield_box: HBoxContainer
var _shield_pips: Array[ColorRect] = []
var _shield_lbl: Label
var _goal_lbl: Label
var _coord_lbl: Label
var _scene_switch_btn: Button
var _map_title_lbl: Label
var _map_panel: PanelContainer
var _toast_panel: PanelContainer
var _toast_lbl: Label
var _toast_timer: float = 0.0
var _selected_lbl: Label

var _hotbar_boxes: Array[PanelContainer] = []
var _hotbar_icons: Array[TextureRect] = []
var _hotbar_counts: Array[Label] = []
var _skill_panel: PanelContainer
var _skill_btn: Button
var _skill_key_lbl: Label
var _skill_name_lbl: Label
var _skill_status_lbl: Label
var _skill_cd_bar: ProgressBar
## SK-CORE-01: W/E/R engine skill slots. slot -> {"panel","icon","key","name","status","shade"}
var _engine_slot_ui: Dictionary = {}
const ENGINE_SLOT_IDS: Array[String] = ["w", "e", "r"]
## Border key last applied to the Q panel while it shows an engine Q skill ("" = legacy mode).
var _q_engine_style: String = ""

var _bag_grid: GridContainer
var _bag_page := 0
var _bag_page_btns: Array[Button] = []
var _lock_btn: Button
var _bag_boxes: Array[PanelContainer] = []
var _bag_icons: Array[TextureRect] = []
var _bag_counts: Array[Label] = []

var _minimap_rect: TextureRect
var _minimap_img: Image
var _minimap_tex: ImageTexture
var _minimap_dirty: bool = true
var _pause_panel: PanelContainer
var _party_manager: Node
var _stash_provider: Node
var _party_panel: PanelContainer
var _party_strip: PanelContainer
var _party_button: Button
var _party_summary: Label
var _invite_all_button: Button
var _disband_button: Button
var _party_rows: Array[Dictionary] = []
var _party_strip_rows: Array[Dictionary] = []
var _party_portraits: Dictionary = {}
var _bot_minimap_dots: Array[Panel] = []
var _boss_minimap_dot: Panel
var _boss_panel: PanelContainer
var _boss_name_lbl: Label
var _boss_hp_bar: ProgressBar
var _boss_hp_lbl: Label
var _party_refresh_remaining := 0.0

var onboarding_phase := Registry.OnboardingPhase.TUTORIAL_MOVE
var _tutorial_moves: Dictionary = {}
var _tutorial_panel: PanelContainer
var _tutorial_instruction: Label
var _tutorial_badges: Dictionary = {}
var _tutorial_badge_row: HBoxContainer
var _tutorial_extra_hint: Label
var _dialogue_panel: PanelContainer
var _story_view: VBoxContainer
var _village_view: VBoxContainer
var _story_page := 0
var _active_instructor: Dictionary = {}
var _story_portrait: TextureRect
var _story_speaker: Label
var _story_chapter: Label
var _story_text: Label
var _story_page_indicator: Label
var _story_previous_button: Button
var _story_next_button: Button
var _instructor_job_card: PanelContainer
var _instructor_job_portrait: TextureRect
var _instructor_job_weapon: TextureRect
var _instructor_job_info: Label
var _instructor_advance_btn: Button
var _travel_panel: PanelContainer
var _debug_panel: PanelContainer # debug builds only
var _travel_title: Label
var _travel_subtitle: Label
var _travel_grid: GridContainer
var _first_village_button: Button
var _fade_overlay: ColorRect
var _fade_title: Label
var _pause_scene_switch_btn: Button
var _keybind_panel: PanelContainer
var _keybind_status_lbl: Label
var _keybind_buttons: Dictionary = {}
var _rebinding_action: String = ""
var _stash_panel: PanelContainer
var _world_map_panel: PanelContainer
var _forge_panel: PanelContainer
var _stat_panel: PanelContainer
var _auto_btn: Button
var _auto_cfg_btn: Button
var _auto_panel: PanelContainer

func setup(p_player: Node, p_world: Node, party_manager: Node = null, stash_provider: Node = null) -> void:
	player_ref = p_player
	world_ref = p_world
	_party_manager = party_manager
	_stash_provider = stash_provider if is_instance_valid(stash_provider) else party_manager
	_party_button.visible = is_instance_valid(_party_manager)
	player_ref.inventory_changed.connect(_refresh_all)
	player_ref.progression_changed.connect(_on_progression_changed)
	player_ref.item_picked_up.connect(_on_item_picked_up)
	player_ref.job_panel_requested.connect(open_job_panel)
	player_ref.hotbar_selected.connect(_on_hotbar_selected)
	player_ref.hp_changed.connect(_on_hp_changed)
	player_ref.status_message.connect(show_toast)
	player_ref.moved_to_cell.connect(_on_player_moved)
	if player_ref.has_signal("appearance_changed"):
		player_ref.appearance_changed.connect(_on_appearance_changed)
	if player_ref.has_signal("active_skill_updated"):
		player_ref.active_skill_updated.connect(_on_active_skill_updated)
	if player_ref.has_signal("stats_changed"):
		player_ref.stats_changed.connect(_on_stats_changed)
	if player_ref.has_signal("job_tier_changed"):
		player_ref.job_tier_changed.connect(_on_job_tier_changed)
	if player_ref.has_signal("equipment_changed"):
		player_ref.equipment_changed.connect(_on_equipment_changed)
	world_ref.status_message.connect(show_toast)
	var ab: Variant = player_ref.get("auto_battle")
	if ab != null:
		ab.enabled_changed.connect(_on_auto_battle_enabled_changed)
		if _auto_panel != null:
			_auto_panel.call("setup", ab)
		_on_auto_battle_enabled_changed(bool(ab.get("enabled")))
	world_ref.core_activated.connect(_on_core_activated)
	world_ref.map_revealed.connect(func(): _minimap_dirty = true)
	if world_ref.has_signal("scene_loaded"):
		world_ref.scene_loaded.connect(on_scene_changed)

	_refresh_character_info()
	_refresh_all()
	refresh_stat_panel()
	_on_hp_changed(player_ref.hp, player_ref.max_hp)
	var shield: Variant = player_ref.get("base_shield")
	if shield != null:
		shield.changed.connect(_on_shield_changed)
		_on_shield_changed(shield.layers, shield.max_layers, shield.regen_left)
	on_scene_changed(world_ref.current_scene if "current_scene" in world_ref else "dungeon")
	_minimap_dirty = true

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_build_ui()

func _input(event: InputEvent) -> void:
	if not is_instance_valid(player_ref):
		return
	if _fade_overlay.visible:
		get_viewport().set_input_as_handled()
		return
	if _reset_confirm.visible or _advance_confirm.visible:
		return
	if _rebinding_action != "":
		if event is InputEventKey and event.pressed and not event.echo:
			if event.keycode == KEY_ESCAPE:
				_rebinding_action = ""
				if _keybind_status_lbl:
					_keybind_status_lbl.text = "已取消按鍵變更"
					_keybind_status_lbl.add_theme_color_override("font_color", Color("#cbd5e1"))
				refresh_keybind_labels()
			else:
				rebind_action_from_ui(_rebinding_action, event.keycode)
			get_viewport().set_input_as_handled()
		return
	if InputCfg.is_text_input_focused(get_viewport()):
		if event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_ESCAPE:
			get_viewport().gui_release_focus()
			get_viewport().set_input_as_handled()
		return
	if _dialogue_panel.visible and event is InputEventKey and event.pressed and not event.echo:
		match event.keycode:
			KEY_ESCAPE:
				close_panels()
			KEY_SPACE, KEY_ENTER, KEY_KP_ENTER:
				if not _story_view.visible:
					return
				_advance_story()
			KEY_TAB, KEY_UP, KEY_DOWN, KEY_LEFT, KEY_RIGHT:
				return
			_:
				pass
		get_viewport().set_input_as_handled()
		return
	if event is InputEventKey and event.pressed and not event.echo:
		if event.keycode == KEY_F11:
			_toggle_fullscreen()
			get_viewport().set_input_as_handled()
			return
		if event.keycode == KEY_ESCAPE:
			if _shade.visible:
				close_panels()
			else:
				_set_panel(_pause_panel)
			get_viewport().set_input_as_handled()
			return
		if _shade.visible:
			if event.is_action_pressed("toggle_backpack") and _backpack_panel.visible:
				close_panels()
				get_viewport().set_input_as_handled()
			elif event.is_action_pressed("toggle_job_panel") and _job_panel.visible:
				close_panels()
				get_viewport().set_input_as_handled()
			elif event.is_action_pressed("toggle_party_panel") and _party_panel.visible:
				close_panels()
				get_viewport().set_input_as_handled()
			elif event.is_action_pressed("toggle_stats") and _stat_panel.visible:
				close_panels()
				get_viewport().set_input_as_handled()
			elif event.is_action_pressed("toggle_world_map") and _world_map_panel.visible:
				close_panels()
				get_viewport().set_input_as_handled()
			elif event.keycode == KEY_F10 and _debug_panel != null and _debug_panel.visible:
				close_panels()
				get_viewport().set_input_as_handled()
			elif event.is_action_pressed("toggle_forge") and _forge_panel.visible:
				close_panels()
				get_viewport().set_input_as_handled()
			return
		if event.is_action_pressed("toggle_backpack"):
			_set_panel(_backpack_panel)
		elif event.is_action_pressed("toggle_job_panel"):
			show_toast("請前往對應職業村莊與教官對話進行轉職。")
		elif event.is_action_pressed("toggle_party_panel") and is_instance_valid(_party_manager):
			_set_panel(_party_panel)
		elif event.is_action_pressed("toggle_stats"):
			stats_panel_requested.emit()
			_set_panel(_stat_panel)
		elif event.is_action_pressed("toggle_forge"):
			forge_panel_requested.emit()
			open_forge_panel()
		elif event.keycode == KEY_F9 and OS.is_debug_build():
			player_ref.gain_exp(player_ref.get_exp_to_next() - player_ref.exp)
			show_toast("【測試】已提升等級至 Lv.%d" % player_ref.level)
		elif event.keycode == KEY_F10 and _debug_panel != null:
			_set_panel(_debug_panel)
		else:
			return
		get_viewport().set_input_as_handled()

func _on_auto_button_pressed() -> void:
	var ab: Variant = player_ref.get("auto_battle") if is_instance_valid(player_ref) else null
	if ab != null:
		ab.call("toggle")

func _on_auto_settings_pressed() -> void:
	if _auto_panel != null:
		_auto_panel.visible = not _auto_panel.visible

func _on_auto_battle_enabled_changed(on: bool) -> void:
	if _auto_btn == null:
		return
	_auto_btn.text = "自動戰鬥：開" if on else "自動戰鬥：關"
	_style_button(_auto_btn, Color("#4a3410") if on else Color("#2a2113"), Color("#5c4214") if on else Color("#3d3019"), Color("#fbbf24") if on else Color("#f59e0b"))

func _toggle_panel(panel: PanelContainer) -> void:
	_set_panel(null if panel.visible else panel)

func open_job_panel() -> void:
	show_toast("請前往對應職業村莊與教官對話進行轉職。")

func open_travel_npc_dialogue() -> void:
	if _fade_overlay.visible:
		return
	_populate_travel_panel("travel_npc")
	_set_panel(_travel_panel)

func open_return_portal_menu() -> void:
	if _fade_overlay.visible:
		return
	_populate_travel_panel("return_portal")
	_set_panel(_travel_panel)

func open_atlas_menu() -> void:
	if _fade_overlay.visible:
		return
	_populate_travel_panel("atlas")
	_set_panel(_travel_panel)

func open_shop_panel() -> void:
	_shop_sell.reset()
	_set_panel(_shop_panel)

func open_world_map() -> void:
	if _fade_overlay.visible or not is_instance_valid(world_ref):
		return
	_world_map_panel.setup(world_ref, player_ref, InputCfg.get_action_key_label("toggle_world_map"))
	_set_panel(_world_map_panel)

## ENH-003: the forge window (toggle_forge, default O).
func open_forge_panel() -> void:
	if _fade_overlay.visible or not is_instance_valid(player_ref):
		return
	_forge_panel.setup(player_ref, InputCfg.get_action_key_label("toggle_forge"))
	_set_panel(_forge_panel)

func open_stash_panel() -> void:
	_set_panel(_stash_panel)

func open_stat_panel() -> void:
	_set_panel(_stat_panel)

func open_backpack_panel() -> void:
	_set_panel(_backpack_panel)

func set_reduced_ancient_vfx(enabled: bool) -> void:
	reduced_ancient_vfx = enabled
	EquipmentInstance.reduced_ancient_vfx = enabled
	if _pause_ancient_vfx_btn != null:
		_pause_ancient_vfx_btn.text = "減少特效靜態模式：開" if enabled else "減少特效靜態模式：關"
	if _backpack_panel != null and _backpack_panel.visible:
		_refresh_all()
		_apply_ancient_colors()

func _build_sfx_volume_row() -> HBoxContainer:
	var row := HBoxContainer.new()
	row.name = "PauseSfxVolumeRow"
	row.add_theme_constant_override("separation", 12)
	var label := Label.new()
	label.add_theme_font_size_override("font_size", 18)
	label.custom_minimum_size.x = 150.0
	var slider := HSlider.new()
	slider.name = "SfxVolumeSlider"
	slider.max_value = 100.0
	slider.step = 5.0
	slider.focus_mode = Control.FOCUS_NONE
	slider.scrollable = false
	slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	slider.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var track := StyleBoxFlat.new() # the default track cannot be seen on this dark panel
	track.bg_color = Color("#334155")
	track.content_margin_top = 4.0
	track.content_margin_bottom = 4.0
	slider.add_theme_stylebox_override("slider", track)
	var show_value := func() -> void:
		slider.set_value_no_signal(Sfx.get_volume() * 100.0)
		label.text = "音效音量：%d%%" % roundi(Sfx.get_volume() * 100.0)
	slider.value_changed.connect(func(value: float):
		Sfx.set_volume(value / 100.0)
		show_value.call()
	)
	slider.drag_ended.connect(func(_changed: bool): # once per drag: a sample to judge by, then save
		Sfx.play("hit")
		sfx_volume_changed.emit(Sfx.get_volume())
	)
	row.visibility_changed.connect(show_value) # the volume of the loaded account
	show_value.call()
	row.add_child(label)
	row.add_child(slider)
	return row

func toggle_reduced_ancient_vfx() -> void:
	set_reduced_ancient_vfx(not reduced_ancient_vfx)
	reduced_ancient_vfx_changed.emit(reduced_ancient_vfx)

func _on_equipment_changed(_equipment_slots: Dictionary) -> void:
	_refresh_all()
	if _stat_panel != null and _stat_panel.visible:
		refresh_stat_panel()

func _update_stat_button() -> void:
	if _stat_button == null:
		return
	var key_lbl := InputCfg.get_action_key_label("toggle_stats")
	var pts: int = int(player_ref.unspent_stat_points) if (is_instance_valid(player_ref) and "unspent_stat_points" in player_ref) else 0
	if pts > 0:
		_stat_button.text = "能力 (%s) +%d" % [key_lbl, pts]
		_stat_button.modulate = Color("#fde047")
	else:
		_stat_button.text = "能力 (%s)" % key_lbl
		_stat_button.modulate = Color.WHITE

func refresh_stat_panel() -> void:
	_update_stat_button()
	if _stat_panel == null or not is_instance_valid(player_ref):
		return
	var title_str: String = player_ref.get_display_title() if player_ref.has_method("get_display_title") else "Lv.%d" % int(player_ref.level)
	var max_lv: int = player_ref.get_max_level() if player_ref.has_method("get_max_level") else int(player_ref.MAX_LEVEL)
	var stats: Dictionary = player_ref.get_combat_stats() if player_ref.has_method("get_combat_stats") else {}
	var unspent: int = int(player_ref.unspent_stat_points) if "unspent_stat_points" in player_ref else 0
	var allocated: Dictionary = player_ref.allocated_stats if "allocated_stats" in player_ref else {}
	_stat_panel.refresh_view(title_str, int(player_ref.level), max_lv, int(player_ref.hp), stats, unspent, allocated)

func _on_stats_changed(_stats: Dictionary, _unspent: int, _allocated: Dictionary) -> void:
	_update_stat_button()
	if _stat_panel != null and _stat_panel.visible:
		refresh_stat_panel()

func _on_stat_allocate_requested(stat_key: String, points: int) -> void:
	if not is_instance_valid(player_ref) or not player_ref.has_method("allocate_stat"):
		return
	if not player_ref.allocate_stat(stat_key, points):
		show_toast("自由能力點數不足，無法分配。")
	refresh_stat_panel()

func refresh_stash_panel() -> void:
	if _stash_panel == null or not is_instance_valid(player_ref):
		return
	var stash_items: Array = _stash_provider.get_shared_stash() if (is_instance_valid(_stash_provider) and _stash_provider.has_method("get_shared_stash")) else []
	_stash_panel.refresh_view(stash_items, player_ref.slots)

func set_stash_status(msg: String, is_error: bool = false) -> void:
	if _stash_panel != null and _stash_panel.has_method("set_status"):
		_stash_panel.set_status(msg, is_error)

func close_panels() -> void:
	_set_panel(null)

func open_keybind_panel() -> void:
	_rebinding_action = ""
	if _keybind_status_lbl:
		_keybind_status_lbl.text = "點擊欲修改的按鍵按鈕，再按下新鍵。"
		_keybind_status_lbl.add_theme_color_override("font_color", Color("#cbd5e1"))
	_set_panel(_keybind_panel)

func _begin_rebind(action: String) -> void:
	_rebinding_action = action
	if _keybind_status_lbl:
		_keybind_status_lbl.text = "等待【%s】的新按鍵…（按 Esc 取消）" % InputCfg.get_action_display_name(action)
		_keybind_status_lbl.add_theme_color_override("font_color", Color("#fde047"))
	refresh_keybind_labels()

func rebind_action_from_ui(action: String, keycode: int) -> Dictionary:
	var result := InputCfg.rebind_action(action, keycode)
	_rebinding_action = ""
	if bool(result.get("ok", false)):
		if _keybind_status_lbl:
			_keybind_status_lbl.text = "已將【%s】改為 %s" % [InputCfg.get_action_display_name(action), OS.get_keycode_string(keycode as Key)]
			_keybind_status_lbl.add_theme_color_override("font_color", Color("#86efac"))
		refresh_keybind_labels()
		keybinds_changed.emit(InputCfg.export_keybinds())
	else:
		var reason := str(result.get("reason", ""))
		var msg := "無法綁定此按鍵"
		if reason == "reserved_key":
			msg = "該按鍵為系統保留鍵，無法重新綁定"
		elif reason == "conflict":
			var conflict_label := InputCfg.get_action_display_name(str(result.get("conflict_action", "")))
			msg = "按鍵衝突：%s 已被【%s】使用" % [OS.get_keycode_string(keycode as Key), conflict_label]
		if _keybind_status_lbl:
			_keybind_status_lbl.text = msg
			_keybind_status_lbl.add_theme_color_override("font_color", Color("#fca5a5"))
		refresh_keybind_labels()
	return result

func reset_keybinds_to_default() -> void:
	_rebinding_action = ""
	InputCfg.apply_defaults()
	if _keybind_status_lbl:
		_keybind_status_lbl.text = "已恢復預設按鍵配置"
		_keybind_status_lbl.add_theme_color_override("font_color", Color("#86efac"))
	refresh_keybind_labels()
	keybinds_changed.emit(InputCfg.export_keybinds())

func _update_scene_switch_texts(scene_id: String) -> void:
	var map_key := InputCfg.get_action_key_label("toggle_world_map")
	var switch_text := "切換場景：地下城 ⇄ 天空之城 (%s)" % map_key
	if scene_id == Registry.SCENE_TUTORIAL:
		switch_text = "前往下一站：尋找星環引導者 (%s)" % map_key
	elif not Registry.village(scene_id).is_empty():
		switch_text = "前往冒險地下城 (%s)" % map_key
	elif scene_id == Registry.SCENE_SKY_CITY:
		switch_text = "切換場景：天空之城 ⇄ 地下城 (%s)" % map_key
	if _scene_switch_btn:
		_scene_switch_btn.text = switch_text
	if _pause_scene_switch_btn:
		_pause_scene_switch_btn.text = switch_text

func refresh_keybind_labels() -> void:
	InputCfg.ensure_actions_registered()
	if _help_lbl:
		_help_lbl.text = "1 職業武器 | %s/%s/%s/%s 技能 | %s 背包 | %s 能力 | %s 鍛造 | %s 組隊 | %s 跳躍 | 方向鍵/左鍵 移動攻擊 | 靠近按 %s 互動" % [
			InputCfg.get_action_key_label("skill_q"),
			InputCfg.get_action_key_label("skill_w"),
			InputCfg.get_action_key_label("skill_e"),
			InputCfg.get_action_key_label("skill_r"),
			InputCfg.get_action_key_label("toggle_backpack"),
			InputCfg.get_action_key_label("toggle_stats"),
			InputCfg.get_action_key_label("toggle_forge"),
			InputCfg.get_action_key_label("toggle_party_panel"),
			InputCfg.get_action_key_label("jump"),
			InputCfg.get_action_key_label("secondary_action"),
		]
	if _shop_bag_btn:
		_shop_bag_btn.text = "背包 (%s)" % InputCfg.get_action_key_label("toggle_backpack")
	if _skill_key_lbl:
		_skill_key_lbl.text = "[%s]" % InputCfg.get_action_key_label("skill_q")
	if is_instance_valid(world_ref) and "current_scene" in world_ref:
		_update_scene_switch_texts(str(world_ref.current_scene))
	else:
		_update_scene_switch_texts(Registry.SCENE_DUNGEON)
	if is_instance_valid(player_ref):
		_refresh_progress()
		_refresh_party()
	else:
		if _bag_button:
			_bag_button.text = "背包 (%s)" % InputCfg.get_action_key_label("toggle_backpack")
		if _party_button:
			_party_button.text = "冒險者 (%s) 0/5" % InputCfg.get_action_key_label("toggle_party_panel")
	_update_stat_button()
	if _stat_panel != null and _stat_panel.has_method("set_close_key_label"):
		_stat_panel.set_close_key_label(InputCfg.get_action_key_label("toggle_stats"))
	if is_instance_valid(world_ref) and _tutorial_panel:
		_refresh_tutorial_panel()
	for action: String in _keybind_buttons.keys():
		var btn: Button = _keybind_buttons[action]
		if _rebinding_action == action:
			btn.text = "請按鍵… (Esc取消)"
		else:
			btn.text = InputCfg.get_action_key_label(action)

func _set_panel(panel: PanelContainer) -> void:
	if panel != null and _fade_overlay.visible:
		return
	var leaving_dialogue := _dialogue_panel.visible and panel != _dialogue_panel
	if panel != _keybind_panel:
		_rebinding_action = ""
	for entry in [_backpack_panel, _job_panel, _shop_panel, _party_panel, _stash_panel, _stat_panel, _pause_panel, _keybind_panel, _dialogue_panel, _travel_panel, _world_map_panel, _debug_panel, _forge_panel]:
		if entry != null:
			entry.visible = entry == panel
	_shade.visible = panel != null
	player_ref.ui_modal_open = panel != null
	get_tree().paused = (panel == _pause_panel or panel == _keybind_panel)
	_selected_bag_slot = -1
	_inspected_slot = -1
	_selected_equip_slot = ""
	_inspected_equip_slot = ""
	_refresh_all()
	if panel == _party_panel:
		_refresh_party()
	elif panel == _shop_panel:
		_refresh_shop()
	elif panel == _stash_panel:
		refresh_stash_panel()
	elif panel == _stat_panel:
		refresh_stat_panel()
	elif panel == _keybind_panel:
		refresh_keybind_labels()
	if leaving_dialogue and not _fade_overlay.visible:
		_refresh_tutorial_panel()

func _toggle_fullscreen() -> void:
	var mode := DisplayServer.window_get_mode()
	if mode == DisplayServer.WINDOW_MODE_FULLSCREEN or mode == DisplayServer.WINDOW_MODE_EXCLUSIVE_FULLSCREEN:
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
		if get_parent().has_method("_adjust_window_to_screen"):
			get_parent()._adjust_window_to_screen()
	else:
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN)

func _toggle_pause_menu() -> void:
	_toggle_panel(_pause_panel)

func _trigger_scene_switch() -> void:
	if _pause_panel and _pause_panel.visible:
		_toggle_pause_menu()
	if scene_switch_requested.get_connections().size() > 0:
		scene_switch_requested.emit()
	elif get_parent() and get_parent().has_method("toggle_scene"):
		get_parent().toggle_scene()

func on_scene_changed(scene_id: String) -> void:
	var meta := Registry.scene(scene_id)
	var display_name: String = meta.get("display_name", "地下城")
	var accent: Color = meta.get("accent", Color("#5eead4"))
	if _scene_badge_lbl:
		_scene_badge_lbl.text = "場景：%s" % display_name
		_scene_badge_lbl.add_theme_color_override("font_color", accent)
	var is_safe_map := Registry.is_safe_scene(scene_id)
	_controls_help_panel.visible = not is_safe_map
	_update_scene_switch_texts(scene_id)
	if _map_title_lbl:
		_map_title_lbl.text = "%s地圖 (2.5×)" % display_name if meta.get("minimap_zoomed", false) else "%s探索地圖 (121×121)" % display_name
		if scene_id in [Registry.SCENE_SKY_CITY, Registry.SCENE_SKY_RING]:
			_map_title_lbl.text = "%s地圖 (%.2f×)" % [display_name, SKY_MAP_ZOOM]
		_map_title_lbl.add_theme_color_override("font_color", accent)
	if _map_panel:
		_map_panel.set_anchors_preset(Control.PRESET_TOP_LEFT if is_safe_map else Control.PRESET_TOP_RIGHT)
		_map_panel.offset_left = 24 if is_safe_map else -278
		_map_panel.offset_right = 278 if is_safe_map else -24
		_map_panel.offset_top = 268 if is_safe_map else 24
		_map_panel.offset_bottom = _map_panel.offset_top + 280
		_style_panel(_map_panel, Color(0.05, 0.07, 0.12, 0.88), accent, 2, 6, 6, 6)
	if is_instance_valid(player_ref) and is_instance_valid(world_ref):
		_on_player_moved(world_ref.world_to_tile(player_ref.global_position))
	if not _fade_overlay.visible and not _dialogue_panel.visible:
		_refresh_tutorial_panel()
	_refresh_all()
	_refresh_party()
	_minimap_dirty = true

func _on_appearance_changed(_job_id: String, _gender: String, _display_name: String) -> void:
	_refresh_character_info()

func _refresh_character_info() -> void:
	if not is_instance_valid(player_ref):
		return
	var jid: String = str(player_ref.job_id) if "job_id" in player_ref else "novice"
	var gen: String = str(player_ref.gender) if "gender" in player_ref else "male"
	var dname: String = player_ref.get_character_display_name() if player_ref.has_method("get_character_display_name") else PixelArt.get_character_display_name(jid, gen)
	if _char_lbl:
		if player_ref.has_method("get_display_title"):
			_char_lbl.text = player_ref.get_display_title()
		else:
			_char_lbl.text = "Lv.%d %s" % [player_ref.level, dname]
	if _portrait_rect:
		_portrait_rect.texture = PixelArt.get_character_portrait(jid, gen)
	if player_ref.has_method("get_active_skill_spec"):
		var sk: Dictionary = player_ref.get_active_skill_spec()
		_on_active_skill_updated(str(sk.get("name", "主動技")), float(player_ref.skill_cd), maxf(0.1, float(player_ref.skill_cd_max)), maxf(float(player_ref.skill_buff_timer), float(player_ref.guaranteed_crit_timer)))

func _on_active_skill_updated(skill_name: String, cd_remaining: float, cd_total: float, buff_remaining: float) -> void:
	if _skill_panel == null or _skill_name_lbl == null:
		return
	if _player_uses_engine_q():
		return
	_q_engine_style = ""
	var jid: String = str(player_ref.job_id) if is_instance_valid(player_ref) and "job_id" in player_ref else "novice"
	var sk := ItemDB.get_active_skill(jid)
	var accent := Color(str(sk.get("accent", "#38bdf8")))
	_skill_name_lbl.text = skill_name
	if _skill_btn:
		_skill_btn.tooltip_text = "%s\n%s" % [skill_name, str(sk.get("desc", ""))]
	var ready := cd_remaining <= 0.01
	var ratio := 1.0 if ready else clampf(1.0 - (cd_remaining / maxf(0.1, cd_total)), 0.0, 1.0)
	_skill_cd_bar.value = ratio * 100.0
	if buff_remaining > 0.05:
		_skill_status_lbl.text = "增益中 %.1fs" % buff_remaining
		_skill_status_lbl.add_theme_color_override("font_color", Color("#fde047"))
		_style_panel(_skill_panel, Color(0.11, 0.17, 0.25, 0.96), Color("#facc15"), 2, 8, 8, 6)
	elif ready:
		_skill_status_lbl.text = "就緒（按 %s 施放）" % InputCfg.get_action_key_label("skill_q")
		_skill_status_lbl.add_theme_color_override("font_color", Color("#5eead4"))
		_style_panel(_skill_panel, Color(0.06, 0.11, 0.19, 0.94), accent, 2, 8, 8, 6)
	else:
		_skill_status_lbl.text = "冷卻中 %.1fs" % cd_remaining
		_skill_status_lbl.add_theme_color_override("font_color", Color("#94a3b8"))
		_style_panel(_skill_panel, Color(0.06, 0.08, 0.13, 0.88), Color("#334155"), 2, 8, 8, 6)

func _build_engine_skill_slots(root: Control) -> void:
	var x := 452
	for slot: String in ENGINE_SLOT_IDS:
		var panel := PanelContainer.new()
		panel.name = "EngineSkill_%s" % slot.to_upper()
		panel.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
		panel.offset_left = x
		panel.offset_right = x + 76
		panel.offset_top = -96
		panel.offset_bottom = -20
		_style_panel(panel, Color(0.06, 0.08, 0.13, 0.9), Color("#334155"), 2, 8, 4, 4)
		root.add_child(panel)
		var vb := VBoxContainer.new()
		vb.add_theme_constant_override("separation", 1)
		vb.mouse_filter = Control.MOUSE_FILTER_IGNORE
		panel.add_child(vb)
		var top := HBoxContainer.new()
		top.mouse_filter = Control.MOUSE_FILTER_IGNORE
		top.add_theme_constant_override("separation", 3)
		vb.add_child(top)
		var icon_holder := Control.new()
		icon_holder.custom_minimum_size = Vector2(34, 34)
		icon_holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
		top.add_child(icon_holder)
		var icon := TextureRect.new()
		icon.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		icon.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
		icon_holder.add_child(icon)
		# Cooldown shade: covers the icon from the top, shrinking as the cooldown runs out.
		var shade := ColorRect.new()
		shade.color = Color(0.02, 0.03, 0.06, 0.72)
		shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
		shade.anchor_right = 1.0
		shade.anchor_bottom = 0.0
		icon_holder.add_child(shade)
		var key_lbl := Label.new()
		key_lbl.add_theme_font_size_override("font_size", 13)
		key_lbl.add_theme_color_override("font_color", Color("#fde047"))
		key_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		top.add_child(key_lbl)
		var name_lbl := Label.new()
		name_lbl.add_theme_font_size_override("font_size", 11)
		name_lbl.add_theme_color_override("font_color", Color("#f8fafc"))
		name_lbl.clip_text = true
		name_lbl.custom_minimum_size = Vector2(66, 0)
		name_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		vb.add_child(name_lbl)
		var status_lbl := Label.new()
		status_lbl.add_theme_font_size_override("font_size", 10)
		status_lbl.clip_text = true
		status_lbl.custom_minimum_size = Vector2(66, 0)
		status_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		vb.add_child(status_lbl)
		var btn := Button.new()
		btn.flat = true
		btn.focus_mode = Control.FOCUS_NONE
		btn.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		btn.gui_input.connect(_block_party_click)
		btn.pressed.connect(func():
			if is_instance_valid(player_ref) and player_ref.has_method("try_use_skill_slot"):
				player_ref.try_use_skill_slot(slot)
		)
		panel.add_child(btn)
		_engine_slot_ui[slot] = {"panel": panel, "icon": icon, "shade": shade, "key": key_lbl, "name": name_lbl, "status": status_lbl, "btn": btn, "skill_id": "", "style": ""}
		x += 82
	_refresh_engine_skill_slots()

func _player_uses_engine_q() -> bool:
	return is_instance_valid(player_ref) and player_ref.has_method("uses_engine_q") and bool(player_ref.uses_engine_q())

## The Q panel keeps its layout; when the job's Q is an engine skill it shows that skill's state.
func _refresh_engine_q_panel() -> void:
	if _skill_panel == null or _skill_name_lbl == null or not _player_uses_engine_q():
		if _q_engine_style != "" and is_instance_valid(player_ref) and player_ref.has_method("get_active_skill_spec"):
			_q_engine_style = ""
			var sk: Dictionary = player_ref.get_active_skill_spec()
			_on_active_skill_updated(str(sk.get("name", "主動技")), float(player_ref.skill_cd), maxf(0.1, float(player_ref.skill_cd_max)), maxf(float(player_ref.skill_buff_timer), float(player_ref.guaranteed_crit_timer)))
		return
	var st: Dictionary = player_ref.get_engine_slot_state("q")
	var sid := str(st.get("skill_id", ""))
	var name_text := str(st.get("name", sid))
	var key_label := InputCfg.get_action_key_label("skill_q")
	var status_text := ""
	var status_col := Color("#94a3b8")
	var border := Color("#334155")
	var bg := Color(0.06, 0.08, 0.13, 0.88)
	var ratio := 1.0
	var disabled := str(st.get("state", "")) == "disabled"
	if disabled:
		name_text = "%s技能" % key_label
		status_text = "改版中，暫無技能"
		ratio = 0.0
	elif not bool(st.get("unlocked", false)):
		status_text = "Lv.%d %s解鎖" % [int(st.get("unlock_level", 0)), str(st.get("tier_name", ""))]
		ratio = 0.0
	else:
		match str(st.get("state", "ready")):
			"recast":
				var rname := str(st.get("recast_name", ""))
				if rname != "":
					name_text = rname
				var rrem := float(st.get("recast_remaining", 0.0))
				var rtot := maxf(0.1, float(st.get("recast_total", 2.0)))
				status_text = "追擊 %.1fs（按 %s）" % [rrem, key_label]
				status_col = Color("#fdba74")
				border = Color("#fb923c")
				bg = Color(0.18, 0.09, 0.05, 0.96)
				ratio = clampf(rrem / rtot, 0.0, 1.0)
			"cooldown":
				var rem := float(st.get("cd_remaining", 0.0))
				status_text = "冷卻中 %.1fs" % rem
				ratio = clampf(1.0 - rem / maxf(0.1, float(st.get("cd_total", 1.0))), 0.0, 1.0)
			_:
				status_text = "就緒（按 %s 施放）" % key_label
				status_col = Color("#5eead4")
				border = SkillDataScript.get_vfx_color(sid)
				bg = Color(0.06, 0.11, 0.19, 0.94)
	_skill_name_lbl.text = name_text
	_skill_status_lbl.text = status_text
	_skill_status_lbl.add_theme_color_override("font_color", status_col)
	_skill_cd_bar.value = ratio * 100.0
	var style_key := border.to_html() + bg.to_html()
	if _q_engine_style != style_key:
		_q_engine_style = style_key
		_style_panel(_skill_panel, bg, border, 2, 8, 8, 6)
	if _skill_btn:
		var tip := "%s（%s）\n冷卻 %s 秒" % [name_text, sid, String.num(float(st.get("cooldown_sec", 0.0)), 2).trim_suffix(".0")]
		if disabled:
			tip = status_text
		if _skill_btn.tooltip_text != tip:
			_skill_btn.tooltip_text = tip

func _refresh_engine_skill_slots() -> void:
	_refresh_engine_q_panel()
	if _engine_slot_ui.is_empty() or not is_instance_valid(player_ref) or not player_ref.has_method("get_engine_slot_state"):
		return
	for slot: String in ENGINE_SLOT_IDS:
		var ui: Dictionary = _engine_slot_ui[slot]
		var st: Dictionary = player_ref.get_engine_slot_state(slot)
		var sid := str(st.get("skill_id", ""))
		(ui["key"] as Label).text = "[%s]" % InputCfg.get_action_key_label("skill_" + slot)
		if str(ui["skill_id"]) != sid:
			ui["skill_id"] = sid
			(ui["icon"] as TextureRect).texture = PixelArt.get_skill_icon(sid) if sid != "" else null
		var name_text := str(st.get("name", ""))
		var status_text := ""
		var status_col := Color("#94a3b8")
		var border := Color("#334155")
		var shade_ratio := 0.0
		var icon_alpha := 1.0
		if sid == "":
			name_text = "%s技能" % str(st.get("tier_name", ""))
			status_text = "Lv.%d 轉職解鎖" % int(st.get("unlock_level", 0))
			icon_alpha = 0.0
		elif str(st.get("state", "")) == "disabled":
			name_text = "%s技能" % slot.to_upper()
			status_text = "改版中"
			icon_alpha = 0.0
		elif not bool(st.get("unlocked", false)):
			status_text = "Lv.%d %s解鎖" % [int(st.get("unlock_level", 0)), str(st.get("tier_name", ""))]
			icon_alpha = 0.35
			shade_ratio = 1.0
		else:
			match str(st.get("state", "ready")):
				"recast":
					var rname := str(st.get("recast_name", ""))
					if rname != "":
						name_text = rname
					var rrem := float(st.get("recast_remaining", 0.0))
					status_text = "追擊 %.1fs" % rrem
					status_col = Color("#fdba74")
					border = Color("#fb923c")
					shade_ratio = 0.0
				"cooldown":
					var rem := float(st.get("cd_remaining", 0.0))
					status_text = "冷卻 %.1fs" % rem
					shade_ratio = clampf(rem / maxf(0.1, float(st.get("cd_total", 1.0))), 0.0, 1.0)
				"charging":
					status_text = "集氣中…"
					status_col = Color("#facc15")
					border = Color("#facc15")
				"channeling":
					status_text = "連續施放中"
					status_col = Color("#38bdf8")
					border = Color("#38bdf8")
				"summon_active":
					status_text = "召喚中 ×%d" % int(st.get("live_summons", 0))
					status_col = Color("#fde68a")
					border = Color("#fde68a")
					shade_ratio = 0.0
				_:
					if float(st.get("buff_remaining", 0.0)) > 0.0:
						status_text = "增益 %ds" % int(ceil(float(st.get("buff_remaining", 0.0))))
						status_col = Color("#c4b5fd")
					elif int(st.get("max_summons", 0)) > 0 and int(st.get("live_summons", 0)) > 0:
						status_text = "在場 %d/%d" % [int(st["live_summons"]), int(st["max_summons"])]
						status_col = Color("#fde68a")
					else:
						status_text = "就緒"
						status_col = Color("#5eead4")
					border = Color("#5eead4")
		(ui["name"] as Label).text = name_text
		(ui["status"] as Label).text = status_text
		(ui["status"] as Label).add_theme_color_override("font_color", status_col)
		(ui["icon"] as TextureRect).modulate.a = icon_alpha
		var shade := ui["shade"] as ColorRect
		shade.anchor_bottom = shade_ratio
		shade.offset_bottom = 0.0
		var style_key := border.to_html()
		if str(ui["style"]) != style_key:
			ui["style"] = style_key
			_style_panel(ui["panel"] as PanelContainer, Color(0.06, 0.08, 0.13, 0.9), border, 2, 8, 4, 4)
		var tip := "%s\n%s" % [name_text, status_text]
		if (ui["btn"] as Button).tooltip_text != tip:
			(ui["btn"] as Button).tooltip_text = tip

func _process(delta: float) -> void:
	_refresh_engine_skill_slots()
	var shield: Variant = player_ref.get("base_shield") if is_instance_valid(player_ref) else null
	if shield != null and _shield_lbl != null and shield.regen_left > 0.0:
		_update_shield_label(shield.layers, shield.max_layers, shield.regen_left)
	if _toast_timer > 0.0:
		_toast_timer -= delta
		if _toast_timer <= 0.0 and _toast_panel:
			_toast_panel.visible = false
	if is_instance_valid(_party_manager):
		_party_refresh_remaining -= delta
		if _party_refresh_remaining <= 0.0:
			_party_refresh_remaining = PARTY_REFRESH_INTERVAL
			_refresh_party()
			_update_bot_minimap(world_ref.current_scene in [Registry.SCENE_SKY_CITY, Registry.SCENE_SKY_RING])
	if _minimap_dirty:
		_update_minimap()
		_minimap_dirty = false
	_refresh_boss_bar()
	if _backpack_panel != null and _backpack_panel.visible and _has_visible_ancient and not reduced_ancient_vfx:
		tick_ancient_vfx(delta)

func tick_ancient_vfx(delta: float) -> void:
	_ancient_anim_time += delta
	_apply_ancient_colors()

func _set_panel_border_color(panel: PanelContainer, border_col: Color) -> void:
	var existing := panel.get_theme_stylebox("panel")
	if existing is StyleBoxFlat:
		(existing as StyleBoxFlat).border_color = border_col

func _apply_ancient_colors() -> void:
	if not is_instance_valid(player_ref):
		return
	var col := EquipmentInstance.get_ancient_gradient_color(_ancient_anim_time, reduced_ancient_vfx)
	for slot_key: String in EquipmentInstance.SLOT_ORDER:
		var equipped: Dictionary = player_ref.get_equipped_item(slot_key) if player_ref.has_method("get_equipped_item") else {}
		if not equipped.is_empty() and str(equipped.get("rarity", "")) == "ancient":
			var box: PanelContainer = _equip_slot_boxes.get(slot_key, null)
			var nm: Label = _equip_slot_names.get(slot_key, null)
			var badge: Label = _equip_slot_badges.get(slot_key, null)
			if box != null:
				var border_col := Color("#facc15") if slot_key == _selected_equip_slot else col
				_set_panel_border_color(box, border_col)
			if nm != null:
				nm.add_theme_color_override("font_color", col)
			if badge != null:
				badge.add_theme_color_override("font_color", col)
	for idx in range(_bag_boxes.size()):
		if idx == 0:
			continue
		var slot_idx := _bag_slot_at(idx)
		var slot: Dictionary = player_ref.slots[slot_idx]
		if not slot.is_empty() and str(slot.get("rarity", "")) == "ancient":
			var border_col := Color("#facc15") if slot_idx == _selected_bag_slot else col
			_set_panel_border_color(_bag_boxes[idx], border_col)
	if _equip_tooltip != null and _equip_tooltip.is_showing_ancient():
		_equip_tooltip.update_ancient_tint(_ancient_anim_time, reduced_ancient_vfx)

func _build_ui() -> void:
	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	# The project default (nearest) drops strokes from text when the window is not 1920x1080 (DEC-385).
	root.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(root)

	# Top-left Status & Quick Switcher Panel (1920x1080 scale)
	var top_left := PanelContainer.new()
	top_left.position = Vector2(24, 24)
	top_left.custom_minimum_size = Vector2(368, 0)
	_style_panel(top_left, Color(0.06, 0.08, 0.13, 0.88), Color("#334155"), 2, 8, 12, 10)
	root.add_child(top_left)

	var tl_vb := VBoxContainer.new()
	tl_vb.add_theme_constant_override("separation", 6)
	top_left.add_child(tl_vb)

	# Portrait + Scene/Character/HP Header
	var header_hb := HBoxContainer.new()
	header_hb.add_theme_constant_override("separation", 10)
	tl_vb.add_child(header_hb)

	var portrait_box := PanelContainer.new()
	portrait_box.custom_minimum_size = Vector2(54, 54)
	_style_panel(portrait_box, Color(0.11, 0.15, 0.24, 0.95), Color("#475569"), 2, 6, 3, 3)
	header_hb.add_child(portrait_box)

	_portrait_rect = TextureRect.new()
	_portrait_rect.custom_minimum_size = Vector2(44, 44)
	_portrait_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_portrait_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_portrait_rect.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	portrait_box.add_child(_portrait_rect)

	var info_vb := VBoxContainer.new()
	info_vb.add_theme_constant_override("separation", 4)
	info_vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header_hb.add_child(info_vb)

	var title_row := HBoxContainer.new()
	title_row.add_theme_constant_override("separation", 10)
	info_vb.add_child(title_row)

	_scene_badge_lbl = Label.new()
	_scene_badge_lbl.text = "場景：地下城"
	_scene_badge_lbl.add_theme_font_size_override("font_size", 16)
	_scene_badge_lbl.add_theme_color_override("font_color", Color("#5eead4"))
	title_row.add_child(_scene_badge_lbl)

	_char_lbl = Label.new()
	_char_lbl.text = "Lv.1 初心者"
	_char_lbl.add_theme_font_size_override("font_size", 16)
	_char_lbl.add_theme_color_override("font_color", Color("#fde047"))
	title_row.add_child(_char_lbl)

	var hp_row := HBoxContainer.new()
	hp_row.add_theme_constant_override("separation", 8)
	info_vb.add_child(hp_row)

	_hp_bar = ProgressBar.new()
	_hp_bar.custom_minimum_size = Vector2(180, 20)
	_hp_bar.max_value = 100
	_hp_bar.value = 100
	_hp_bar.show_percentage = false
	var fill := StyleBoxFlat.new()
	fill.bg_color = Color("#ef4444")
	fill.set_corner_radius_all(3)
	var bg := StyleBoxFlat.new()
	bg.bg_color = Color("#1e293b")
	bg.set_corner_radius_all(3)
	_hp_bar.add_theme_stylebox_override("fill", fill)
	_hp_bar.add_theme_stylebox_override("background", bg)
	hp_row.add_child(_hp_bar)

	_hp_lbl = Label.new()
	_hp_lbl.text = "HP 100/100"
	_hp_lbl.add_theme_font_size_override("font_size", 15)
	hp_row.add_child(_hp_lbl)

	_shield_box = HBoxContainer.new()
	_shield_box.name = "ShieldBox"
	_shield_box.add_theme_constant_override("separation", 2)
	_shield_box.tooltip_text = "護盾：每次被擊中擋下一次傷害，全部擋完會震開周圍怪物"
	info_vb.add_child(_shield_box) # its own row: the countdown text must not widen the panel
	_shield_lbl = Label.new()
	_shield_lbl.add_theme_font_size_override("font_size", 14)
	_shield_lbl.add_theme_color_override("font_color", Color("#7dd3fc"))

	_exp_bar = ProgressBar.new()
	_exp_bar.show_percentage = false
	_exp_bar.custom_minimum_size = Vector2(180, 10)
	var xp_fill := StyleBoxFlat.new()
	xp_fill.bg_color = Color("#45c7ad")
	xp_fill.set_corner_radius_all(3)
	var xp_bg := StyleBoxFlat.new()
	xp_bg.bg_color = Color("#1e293b")
	xp_bg.set_corner_radius_all(3)
	_exp_bar.add_theme_stylebox_override("fill", xp_fill)
	_exp_bar.add_theme_stylebox_override("background", xp_bg)
	info_vb.add_child(_exp_bar)

	_exp_lbl = Label.new()
	_exp_lbl.add_theme_font_size_override("font_size", 13)
	_exp_lbl.add_theme_color_override("font_color", Color("#a7f3d0"))
	info_vb.add_child(_exp_lbl)
	_goal_lbl = Label.new()
	_goal_lbl.text = ""
	_goal_lbl.add_theme_font_size_override("font_size", 14)
	_goal_lbl.add_theme_color_override("font_color", Color("#5eead4"))
	tl_vb.add_child(_goal_lbl)

	_coord_lbl = Label.new()
	_coord_lbl.text = "地下城座標：(60, 62)"
	_coord_lbl.add_theme_font_size_override("font_size", 14)
	_coord_lbl.add_theme_color_override("font_color", Color("#cbd5e1"))
	tl_vb.add_child(_coord_lbl)

	var actions := HBoxContainer.new()
	actions.add_theme_constant_override("separation", 8)
	tl_vb.add_child(actions)
	_bag_button = _action_button(actions, "背包 (I)", func(): _set_panel(_backpack_panel))
	_bag_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_bag_button.add_theme_font_size_override("font_size", 14)
	_style_button(_bag_button, Color("#172a3a"), Color("#1f3b52"), Color("#38d9a9"))
	_stat_button = _action_button(actions, "能力 (S)", open_stat_panel)
	_stat_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_stat_button.add_theme_font_size_override("font_size", 14)
	_style_button(_stat_button, Color("#17253d"), Color("#22385c"), Color("#38bdf8"))
	_party_button = _action_button(actions, "冒險者 (P) 0/5", func(): _toggle_panel(_party_panel))
	_party_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_party_button.add_theme_font_size_override("font_size", 14)
	_party_button.gui_input.connect(_block_party_click)
	_style_button(_party_button, Color("#152b29"), Color("#1b3c37"), PARTY_MARKER)
	_party_button.hide()

	# AUTO-004: auto-battle on/off + settings (non-modal panel on the right edge).
	var auto_row := HBoxContainer.new()
	auto_row.add_theme_constant_override("separation", 8)
	tl_vb.add_child(auto_row)
	_auto_btn = _action_button(auto_row, "自動戰鬥：關", _on_auto_button_pressed)
	_auto_btn.name = "AutoBattleButton"
	_auto_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_auto_btn.add_theme_font_size_override("font_size", 14)
	_style_button(_auto_btn, Color("#2a2113"), Color("#3d3019"), Color("#f59e0b"))
	_auto_cfg_btn = _action_button(auto_row, "掛機設定", _on_auto_settings_pressed)
	_auto_cfg_btn.add_theme_font_size_override("font_size", 14)
	_style_button(_auto_cfg_btn, Color("#1e1b2e"), Color("#2a2640"), Color("#a78bfa"))
	if OS.is_debug_build():
		var debug_btn := _action_button(auto_row, "測試 (F10)", func(): _set_panel(_debug_panel))
		debug_btn.name = "DebugToolsButton"
		debug_btn.add_theme_font_size_override("font_size", 14)
		_style_button(debug_btn, Color("#2a1b24"), Color("#452735"), Color("#fb7185"))
	_auto_panel = AutoBattlePanelScript.new()
	root.add_child(_auto_panel)
	_auto_panel.set_anchors_preset(Control.PRESET_CENTER_RIGHT)
	_auto_panel.offset_left = -420
	_auto_panel.offset_right = -24
	_auto_panel.offset_top = -230
	_auto_panel.offset_bottom = 230
	_auto_panel.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	_auto_panel.hide()

	var help_panel := PanelContainer.new()
	_controls_help_panel = help_panel
	help_panel.set_anchors_preset(Control.PRESET_CENTER_TOP)
	help_panel.offset_left = -520
	help_panel.offset_right = 520
	help_panel.offset_top = 24
	help_panel.offset_bottom = 62
	_style_panel(help_panel, Color(0.06, 0.08, 0.13, 0.80), Color("#334155"), 1, 6, 12, 6)
	root.add_child(help_panel)

	_help_lbl = Label.new()
	_help_lbl.text = ""
	_help_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_help_lbl.add_theme_font_size_override("font_size", 14)
	_help_lbl.add_theme_color_override("font_color", Color(0.92, 0.95, 1.0, 0.96))
	help_panel.add_child(_help_lbl)

	# Top-right Minimap (121x121 -> 242x242 px)
	_map_panel = PanelContainer.new()
	_map_panel.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	_map_panel.offset_left = -278
	_map_panel.offset_right = -24
	_map_panel.offset_top = 24
	_map_panel.offset_bottom = 304
	_style_panel(_map_panel, Color(0.05, 0.07, 0.12, 0.88), Color("#38d9a9"), 2, 6, 6, 6)
	root.add_child(_map_panel)

	var map_vb := VBoxContainer.new()
	map_vb.add_theme_constant_override("separation", 4)
	_map_panel.add_child(map_vb)

	_map_title_lbl = Label.new()
	_map_title_lbl.text = "地下城探索地圖 (121×121)"
	_map_title_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_map_title_lbl.add_theme_font_size_override("font_size", 14)
	_map_title_lbl.add_theme_color_override("font_color", Color("#5eead4"))
	map_vb.add_child(_map_title_lbl)

	_minimap_img = Image.create_empty(121, 121, false, Image.FORMAT_RGBA8)
	_minimap_img.fill(Color("#090d16"))
	_minimap_tex = ImageTexture.create_from_image(_minimap_img)

	_minimap_rect = TextureRect.new()
	_minimap_rect.texture = _minimap_tex
	_minimap_rect.custom_minimum_size = Vector2(242, 242)
	_minimap_rect.stretch_mode = TextureRect.STRETCH_SCALE
	_minimap_rect.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	map_vb.add_child(_minimap_rect)

	for i in range(ADVENTURER_COUNT):
		var dot := Panel.new()
		dot.mouse_filter = Control.MOUSE_FILTER_IGNORE
		dot.size = Vector2(6, 6)
		var dot_style := StyleBoxFlat.new()
		dot_style.border_color = Color("#101827")
		dot_style.set_border_width_all(1)
		dot_style.set_corner_radius_all(3)
		dot.add_theme_stylebox_override("panel", dot_style)
		dot.hide()
		_minimap_rect.add_child(dot)
		_bot_minimap_dots.append(dot)

	_boss_minimap_dot = Panel.new()
	_boss_minimap_dot.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_boss_minimap_dot.size = Vector2(9, 9)
	var bdot_style := StyleBoxFlat.new()
	bdot_style.bg_color = Color("#ef4444")
	bdot_style.border_color = Color("#fde047")
	bdot_style.set_border_width_all(2)
	bdot_style.set_corner_radius_all(4)
	_boss_minimap_dot.add_theme_stylebox_override("panel", bdot_style)
	_boss_minimap_dot.hide()
	_minimap_rect.add_child(_boss_minimap_dot)

	_build_party_strip(root)

	# Top-Center Boss HP Bar (visible when near or engaged with Slime King Boss)
	_boss_panel = PanelContainer.new()
	_boss_panel.set_anchors_preset(Control.PRESET_CENTER_TOP)
	_boss_panel.offset_left = -310
	_boss_panel.offset_right = 310
	_boss_panel.offset_top = 120
	_boss_panel.offset_bottom = 176
	_boss_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_style_panel(_boss_panel, Color(0.11, 0.05, 0.08, 0.92), Color("#f59e0b"), 2, 8, 14, 6)
	_boss_panel.visible = false
	root.add_child(_boss_panel)

	var boss_vb := VBoxContainer.new()
	boss_vb.add_theme_constant_override("separation", 4)
	boss_vb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_boss_panel.add_child(boss_vb)

	var boss_hdr := HBoxContainer.new()
	boss_hdr.mouse_filter = Control.MOUSE_FILTER_IGNORE
	boss_vb.add_child(boss_hdr)

	_boss_name_lbl = Label.new()
	_boss_name_lbl.text = "BOSS 深淵史萊姆王"
	_boss_name_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_boss_name_lbl.add_theme_font_size_override("font_size", 16)
	_boss_name_lbl.add_theme_color_override("font_color", Color("#fde047"))
	_boss_name_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	boss_hdr.add_child(_boss_name_lbl)

	_boss_hp_lbl = Label.new()
	_boss_hp_lbl.text = "680 / 680"
	_boss_hp_lbl.add_theme_font_size_override("font_size", 15)
	_boss_hp_lbl.add_theme_color_override("font_color", Color("#fecaca"))
	_boss_hp_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	boss_hdr.add_child(_boss_hp_lbl)

	_boss_hp_bar = ProgressBar.new()
	_boss_hp_bar.custom_minimum_size = Vector2(560, 16)
	_boss_hp_bar.max_value = 680
	_boss_hp_bar.value = 680
	_boss_hp_bar.show_percentage = false
	_boss_hp_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var bhp_fill := StyleBoxFlat.new()
	bhp_fill.bg_color = Color("#dc2626")
	bhp_fill.set_corner_radius_all(4)
	var bhp_bg := StyleBoxFlat.new()
	bhp_bg.bg_color = Color("#1e293b")
	bhp_bg.set_corner_radius_all(4)
	_boss_hp_bar.add_theme_stylebox_override("fill", bhp_fill)
	_boss_hp_bar.add_theme_stylebox_override("background", bhp_bg)
	boss_vb.add_child(_boss_hp_bar)

	# Toast Notification (crisp dark pill so it stays legible over both Dungeon & bright Sky City)
	_toast_panel = PanelContainer.new()
	_toast_panel.set_anchors_preset(Control.PRESET_CENTER_TOP)
	_toast_panel.offset_left = -500
	_toast_panel.offset_right = 500
	_toast_panel.offset_top = 74
	_toast_panel.offset_bottom = 114
	_toast_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_style_panel(_toast_panel, Color(0.05, 0.08, 0.14, 0.88), Color("#facc15"), 1, 8, 16, 6)
	_toast_panel.visible = false
	root.add_child(_toast_panel)

	_toast_lbl = Label.new()
	_toast_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_toast_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_toast_lbl.add_theme_font_size_override("font_size", 19)
	_toast_lbl.add_theme_color_override("font_color", Color("#fef08a"))
	_toast_lbl.add_theme_color_override("font_outline_color", Color(0.02, 0.04, 0.08, 0.95))
	_toast_lbl.add_theme_constant_override("outline_size", 3)
	_toast_panel.add_child(_toast_lbl)

	# Selected item label above hotbar
	_selected_lbl = Label.new()
	_selected_lbl.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	_selected_lbl.offset_left = -220
	_selected_lbl.offset_right = 220
	_selected_lbl.offset_top = -132
	_selected_lbl.offset_bottom = -102
	_selected_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_selected_lbl.add_theme_font_size_override("font_size", 20)
	_selected_lbl.add_theme_color_override("font_color", Color("#f8fafc"))
	_selected_lbl.add_theme_color_override("font_outline_color", Color(0.02, 0.04, 0.08, 0.9))
	_selected_lbl.add_theme_constant_override("outline_size", 3)
	root.add_child(_selected_lbl)

	# Bottom Hotbar (8 slots, 1920x1080 scale)
	var hb_panel := PanelContainer.new()
	hb_panel.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	hb_panel.offset_left = -276
	hb_panel.offset_right = 276
	hb_panel.offset_top = -96
	hb_panel.offset_bottom = -20
	_style_panel(hb_panel, Color(0.06, 0.08, 0.13, 0.9), Color("#475569"), 2, 8, 8, 8)
	root.add_child(hb_panel)

	var hb := HBoxContainer.new()
	hb.add_theme_constant_override("separation", 6)
	hb_panel.add_child(hb)

	for i in range(8):
		var slot_data := _make_slot_box(i, true)
		hb.add_child(slot_data["box"])
		_hotbar_boxes.append(slot_data["box"])
		_hotbar_icons.append(slot_data["icon"])
		_hotbar_counts.append(slot_data["count"])

	_skill_panel = PanelContainer.new()
	_skill_panel.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	_skill_panel.offset_left = 290
	_skill_panel.offset_right = 446
	_skill_panel.offset_top = -96
	_skill_panel.offset_bottom = -20
	_style_panel(_skill_panel, Color(0.06, 0.11, 0.19, 0.94), Color("#38bdf8"), 2, 8, 8, 6)
	root.add_child(_skill_panel)

	var skill_vb := VBoxContainer.new()
	skill_vb.add_theme_constant_override("separation", 3)
	_skill_panel.add_child(skill_vb)

	var skill_top := HBoxContainer.new()
	skill_top.add_theme_constant_override("separation", 6)
	skill_vb.add_child(skill_top)
	_skill_key_lbl = Label.new()
	_skill_key_lbl.text = "[Q]"
	_skill_key_lbl.add_theme_font_size_override("font_size", 14)
	_skill_key_lbl.add_theme_color_override("font_color", Color("#fde047"))
	skill_top.add_child(_skill_key_lbl)
	_skill_name_lbl = Label.new()
	_skill_name_lbl.text = "鼓舞衝刺"
	_skill_name_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_skill_name_lbl.add_theme_font_size_override("font_size", 15)
	_skill_name_lbl.add_theme_color_override("font_color", Color("#f8fafc"))
	skill_top.add_child(_skill_name_lbl)

	_skill_status_lbl = Label.new()
	_skill_status_lbl.text = "就緒（按 Q 施放）"
	_skill_status_lbl.add_theme_font_size_override("font_size", 12)
	_skill_status_lbl.add_theme_color_override("font_color", Color("#5eead4"))
	skill_vb.add_child(_skill_status_lbl)

	_skill_cd_bar = ProgressBar.new()
	_skill_cd_bar.custom_minimum_size = Vector2(120, 8)
	_skill_cd_bar.max_value = 100.0
	_skill_cd_bar.value = 100.0
	_skill_cd_bar.show_percentage = false
	var sc_fill := StyleBoxFlat.new()
	sc_fill.bg_color = Color("#38bdf8")
	sc_fill.set_corner_radius_all(3)
	var sc_bg := StyleBoxFlat.new()
	sc_bg.bg_color = Color("#1e293b")
	sc_bg.set_corner_radius_all(3)
	_skill_cd_bar.add_theme_stylebox_override("fill", sc_fill)
	_skill_cd_bar.add_theme_stylebox_override("background", sc_bg)
	skill_vb.add_child(_skill_cd_bar)

	_skill_btn = Button.new()
	_skill_btn.flat = true
	_skill_btn.focus_mode = Control.FOCUS_NONE
	_skill_btn.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_skill_btn.gui_input.connect(_block_party_click)
	_skill_btn.pressed.connect(func():
		if is_instance_valid(player_ref) and player_ref.has_method("try_use_skill_slot"):
			player_ref.try_use_skill_slot("q")
		elif is_instance_valid(player_ref) and player_ref.has_method("try_use_active_skill"):
			player_ref.try_use_active_skill()
	)
	_skill_panel.add_child(_skill_btn)
	_build_engine_skill_slots(root)

	_build_tutorial_panel(root)

	_shade = ColorRect.new()
	root.add_child(_shade)
	_shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_shade.color = Color(0.025, 0.04, 0.07, 0.57)
	_shade.mouse_filter = Control.MOUSE_FILTER_STOP
	_shade.hide()
	_build_backpack(root)
	_build_job_panel(root)
	_build_shop_panel(root)
	_build_party_panel(root)
	_build_stash_panel(root)
	_world_map_panel = WorldMapPanelScript.new()
	root.add_child(_world_map_panel)
	_world_map_panel.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	_world_map_panel.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_world_map_panel.grow_vertical = Control.GROW_DIRECTION_BOTH
	_world_map_panel.close_requested.connect(close_panels)
	_world_map_panel.hide()
	_forge_panel = ForgePanelScript.new()
	root.add_child(_forge_panel)
	_forge_panel.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	_forge_panel.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_forge_panel.grow_vertical = Control.GROW_DIRECTION_BOTH
	_forge_panel.close_requested.connect(close_panels)
	_forge_panel.hide()
	_build_stat_panel(root)

	_pause_panel = PanelContainer.new()
	_pause_panel.set_anchors_preset(Control.PRESET_CENTER)
	_pause_panel.offset_left = -210
	_pause_panel.offset_right = 210
	_pause_panel.offset_top = -255
	_pause_panel.offset_bottom = 255
	_pause_panel.visible = false
	_style_panel(_pause_panel, Color(0.06, 0.08, 0.13, 0.96), Color("#38d9a9"), 2, 10, 20, 18)
	root.add_child(_pause_panel)

	var p_vb := VBoxContainer.new()
	p_vb.add_theme_constant_override("separation", 12)
	_pause_panel.add_child(p_vb)

	var p_title := Label.new()
	p_title.text = "系統選單"
	p_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	p_title.add_theme_font_size_override("font_size", 24)
	p_title.add_theme_color_override("font_color", Color("#5eead4"))
	p_vb.add_child(p_title)

	var btn_resume := Button.new()
	btn_resume.text = "繼續遊戲 (Esc)"
	btn_resume.focus_mode = Control.FOCUS_NONE
	btn_resume.add_theme_font_size_override("font_size", 18)
	btn_resume.pressed.connect(_toggle_pause_menu)
	p_vb.add_child(btn_resume)

	var btn_keybind := Button.new()
	btn_keybind.text = "按鍵設定"
	btn_keybind.focus_mode = Control.FOCUS_NONE
	btn_keybind.add_theme_font_size_override("font_size", 18)
	btn_keybind.pressed.connect(open_keybind_panel)
	p_vb.add_child(btn_keybind)

	_pause_ancient_vfx_btn = Button.new()
	_pause_ancient_vfx_btn.name = "PauseReducedAncientVfxBtn"
	_pause_ancient_vfx_btn.text = "減少特效靜態模式：開" if reduced_ancient_vfx else "減少特效靜態模式：關"
	_pause_ancient_vfx_btn.focus_mode = Control.FOCUS_NONE
	_pause_ancient_vfx_btn.add_theme_font_size_override("font_size", 18)
	_pause_ancient_vfx_btn.pressed.connect(toggle_reduced_ancient_vfx)
	p_vb.add_child(_pause_ancient_vfx_btn)
	p_vb.add_child(_build_sfx_volume_row())

	var btn_login := Button.new()
	btn_login.name = "PauseReturnLoginBtn"
	btn_login.text = "返回選角畫面"
	btn_login.focus_mode = Control.FOCUS_NONE
	btn_login.add_theme_font_size_override("font_size", 18)
	btn_login.pressed.connect(func():
		close_panels()
		return_to_login_requested.emit()
	)
	p_vb.add_child(btn_login)

	_action_button(p_vb, "儲存進度", func(): save_requested.emit())
	_action_button(p_vb, "重新開始新冒險", func(): _reset_confirm.popup_centered())
	_reset_confirm = ConfirmationDialog.new()
	_reset_confirm.title = "重新開始新冒險"
	_reset_confirm.dialog_text = "重置目前的冒險進度，回到 Lv.1 初心者？"
	_reset_confirm.ok_button_text = "重開"
	_reset_confirm.cancel_button_text = "取消"
	_reset_confirm.confirmed.connect(func():
		close_panels()
		restart_requested.emit())
	root.add_child(_reset_confirm)
	_advance_confirm = ConfirmationDialog.new()
	_advance_confirm.title = "確認一轉"
	_advance_confirm.ok_button_text = "確定轉職"
	_advance_confirm.cancel_button_text = "先不要"
	_advance_confirm.confirmed.connect(func():
		if is_instance_valid(player_ref) and player_ref.advance_job(_advance_confirm_job):
			close_panels())
	root.add_child(_advance_confirm)

	var btn_fs := Button.new()
	btn_fs.text = "切換全螢幕 / 視窗 (F11)"
	btn_fs.focus_mode = Control.FOCUS_NONE
	btn_fs.add_theme_font_size_override("font_size", 18)
	btn_fs.pressed.connect(_toggle_fullscreen)
	p_vb.add_child(btn_fs)

	var btn_quit := Button.new()
	btn_quit.text = "離開遊戲"
	btn_quit.focus_mode = Control.FOCUS_NONE
	btn_quit.add_theme_font_size_override("font_size", 18)
	btn_quit.pressed.connect(func(): get_tree().quit())
	p_vb.add_child(btn_quit)

	_build_keybind_panel(root)
	_build_onboarding_dialogue(root)
	_build_travel_panel(root)
	if OS.is_debug_build():
		_build_debug_panel(root)
	_build_teleport_overlay(root)
	refresh_keybind_labels()

func record_tutorial_move(direction_key: String) -> void:
	if onboarding_phase != Registry.OnboardingPhase.TUTORIAL_MOVE or not TUTORIAL_KEYS.has(direction_key):
		return
	if _tutorial_moves.has(direction_key):
		return
	_tutorial_moves[direction_key] = true
	_refresh_tutorial_panel()

func reset_tutorial_progress() -> void:
	_tutorial_moves.clear()
	_refresh_tutorial_panel()

func open_star_guide() -> void:
	if _fade_overlay.visible:
		return
	for direction_key: String in TUTORIAL_KEYS:
		_tutorial_moves[direction_key] = true
	_active_instructor = {}
	_story_page = 0
	_show_story_view()
	_set_panel(_dialogue_panel)
	_story_next_button.grab_focus()

func open_instructor_dialogue(meta: Dictionary) -> void:
	if _fade_overlay.visible or meta.is_empty():
		return
	_active_instructor = meta
	_show_story_view()
	_set_panel(_dialogue_panel)
	_story_next_button.grab_focus()

func _refresh_tutorial_panel() -> void:
	var at_origin: bool = is_instance_valid(world_ref) and world_ref.current_scene == Registry.SCENE_TUTORIAL
	var completed: bool = not at_origin or world_ref.tutorial_completed
	var moves_done := _tutorial_moves.size() == TUTORIAL_KEYS.size()
	if completed:
		onboarding_phase = Registry.OnboardingPhase.COMPLETED
	elif moves_done:
		onboarding_phase = Registry.OnboardingPhase.GUIDE_TO_NPC
	else:
		onboarding_phase = Registry.OnboardingPhase.TUTORIAL_MOVE
	_tutorial_panel.visible = at_origin and not completed
	_tutorial_badge_row.visible = not moves_done
	_tutorial_extra_hint.visible = not moves_done
	_tutorial_instruction.text = "走到星環引導者身旁，按 %s 對話。" % InputCfg.get_action_key_label("secondary_action") if moves_done else "滑鼠左鍵點地移動，或用方向鍵各走一次"
	_tutorial_extra_hint.text = "%s 衝刺　／　%s 跳躍" % [InputCfg.get_action_key_label("sprint"), InputCfg.get_action_key_label("jump")]
	for direction_key: String in TUTORIAL_KEYS:
		var checked := _tutorial_moves.has(direction_key)
		var badge: Label = _tutorial_badges[direction_key]
		badge.text = "%s  ✓" % TUTORIAL_KEYS[direction_key] if checked else TUTORIAL_KEYS[direction_key]
		badge.add_theme_color_override("font_color", Color("#86efac") if checked else Color("#dbeafe"))

func _build_tutorial_panel(root: Control) -> void:
	_tutorial_panel = PanelContainer.new()
	_tutorial_panel.name = "TutorialPanel"
	root.add_child(_tutorial_panel)
	_tutorial_panel.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	_tutorial_panel.offset_left = -280
	_tutorial_panel.offset_right = 280
	_tutorial_panel.offset_top = 24
	_tutorial_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_style_panel(_tutorial_panel, Color("#101d2eed"), Color("#8ab9fa"), 2, 10, 14, 10)
	var content := VBoxContainer.new()
	content.mouse_filter = Control.MOUSE_FILTER_IGNORE
	content.add_theme_constant_override("separation", 7)
	_tutorial_panel.add_child(content)
	_tutorial_instruction = _onboarding_label(content, "", 22, Color("#f8fafc"))
	_tutorial_instruction.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_tutorial_badge_row = HBoxContainer.new()
	_tutorial_badge_row.name = "TutorialBadges"
	_tutorial_badge_row.alignment = BoxContainer.ALIGNMENT_CENTER
	_tutorial_badge_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_tutorial_badge_row.add_theme_constant_override("separation", 8)
	content.add_child(_tutorial_badge_row)
	for direction_key: String in TUTORIAL_KEYS:
		var box := PanelContainer.new()
		box.custom_minimum_size.x = 118
		box.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_style_panel(box, Color("#192c44"), Color("#3c5976"), 1, 5, 6, 4)
		_tutorial_badge_row.add_child(box)
		var row := HBoxContainer.new()
		row.alignment = BoxContainer.ALIGNMENT_CENTER
		row.mouse_filter = Control.MOUSE_FILTER_IGNORE
		row.add_theme_constant_override("separation", 5)
		box.add_child(row)
		var icon := TextureRect.new()
		icon.name = TUTORIAL_BADGE_NAMES[direction_key] + "Icon"
		icon.texture = PixelArt.get_tex("tutorial_" + direction_key)
		icon.custom_minimum_size = Vector2(20, 20)
		icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		icon.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
		icon.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		row.add_child(icon)
		var badge := _onboarding_label(row, TUTORIAL_KEYS[direction_key], 18, Color("#dbeafe"))
		badge.name = TUTORIAL_BADGE_NAMES[direction_key]
		badge.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		_tutorial_badges[direction_key] = badge
	_tutorial_extra_hint = _onboarding_label(content, "Shift 衝刺　／　Space 跳躍", 16, Color("#cbd5e1"))
	_tutorial_extra_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_tutorial_panel.hide()

func _build_keybind_panel(root: Control) -> void:
	_keybind_panel = _new_panel(root, Vector2(360, 340))
	_keybind_panel.name = "KeybindPanel"
	_style_panel(_keybind_panel, Color(0.06, 0.08, 0.13, 0.96), Color("#38bdf8"), 2, 10, 20, 16)
	var body := VBoxContainer.new()
	body.add_theme_constant_override("separation", 8)
	_keybind_panel.add_child(body)

	var title := Label.new()
	title.text = "按鍵設定（點擊按鈕後按新鍵）"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 22)
	title.add_theme_color_override("font_color", Color("#5eead4"))
	body.add_child(title)

	_keybind_status_lbl = Label.new()
	_keybind_status_lbl.text = "點擊欲修改的按鍵按鈕，再按下新鍵。"
	_keybind_status_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_keybind_status_lbl.add_theme_font_size_override("font_size", 14)
	_keybind_status_lbl.add_theme_color_override("font_color", Color("#cbd5e1"))
	body.add_child(_keybind_status_lbl)

	var scroll := ScrollContainer.new()
	scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body.add_child(scroll)

	var grid := GridContainer.new()
	grid.columns = 2
	grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	grid.add_theme_constant_override("h_separation", 14)
	grid.add_theme_constant_override("v_separation", 6)
	scroll.add_child(grid)

	_keybind_buttons.clear()
	for action: String in InputCfg.REBINDABLE_ACTIONS:
		var lbl := Label.new()
		lbl.text = InputCfg.get_action_display_name(action)
		lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		lbl.add_theme_font_size_override("font_size", 16)
		lbl.add_theme_color_override("font_color", Color("#e2e8f0"))
		grid.add_child(lbl)

		var btn := _action_button(grid, InputCfg.get_action_key_label(action), _begin_rebind.bind(action))
		btn.name = "KeybindBtn_" + action
		btn.custom_minimum_size = Vector2(180, 34)
		btn.add_theme_font_size_override("font_size", 15)
		_style_button(btn, Color("#172a3a"), Color("#1f3b52"), Color("#38bdf8"))
		_keybind_buttons[action] = btn

	var footer := HBoxContainer.new()
	footer.alignment = BoxContainer.ALIGNMENT_END
	footer.add_theme_constant_override("separation", 12)
	body.add_child(footer)

	var btn_reset := _action_button(footer, "恢復預設按鍵", reset_keybinds_to_default)
	btn_reset.add_theme_font_size_override("font_size", 15)
	_style_button(btn_reset, Color("#3f1d2b"), Color("#5c263c"), Color("#fb7185"))

	var btn_back := _action_button(footer, "返回選單", func():
		_rebinding_action = ""
		_set_panel(_pause_panel)
	)
	btn_back.add_theme_font_size_override("font_size", 15)
	_style_button(btn_back, Color("#1e293b"), Color("#334155"), Color("#38d9a9"))

func _build_onboarding_dialogue(root: Control) -> void:
	_dialogue_panel = _new_panel(root, Vector2(525, 247))
	_dialogue_panel.name = "OnboardingDialogue"
	_style_panel(_dialogue_panel, Color("#142232"), Color("#8ab9fa"), 2, 11, 26, 24)
	var content := Control.new()
	_dialogue_panel.add_child(content)
	_story_view = VBoxContainer.new()
	content.add_child(_story_view)
	_story_view.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_story_view.add_theme_constant_override("separation", 16)
	var story_header := HBoxContainer.new()
	story_header.add_theme_constant_override("separation", 18)
	_story_view.add_child(story_header)
	_story_portrait = TextureRect.new()
	_story_portrait.custom_minimum_size = Vector2(112, 112)
	_story_portrait.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_story_portrait.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_story_portrait.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_story_portrait.mouse_filter = Control.MOUSE_FILTER_IGNORE
	story_header.add_child(_story_portrait)
	var head := VBoxContainer.new()
	head.alignment = BoxContainer.ALIGNMENT_CENTER
	head.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_theme_constant_override("separation", 6)
	story_header.add_child(head)
	_story_speaker = _onboarding_label(head, "", 21, Color("#a5c8f8"))
	_story_chapter = _onboarding_label(head, "", 34, Color("#f8fafc"))
	_story_text = _onboarding_label(_story_view, "", 22, Color("#e2e8f0"))
	_story_text.name = "StoryPage"
	_story_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_story_text.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_story_text.add_theme_constant_override("line_spacing", 8)

	_instructor_job_card = PanelContainer.new()
	_instructor_job_card.name = "InstructorJobCard"
	_style_panel(_instructor_job_card, Color("#102033"), Color("#38bdf8"), 1, 8, 14, 10)
	_story_view.add_child(_instructor_job_card)
	var job_row := HBoxContainer.new()
	job_row.add_theme_constant_override("separation", 14)
	_instructor_job_card.add_child(job_row)
	_instructor_job_portrait = TextureRect.new()
	_instructor_job_portrait.custom_minimum_size = Vector2(72, 72)
	_instructor_job_portrait.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_instructor_job_portrait.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_instructor_job_portrait.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	job_row.add_child(_instructor_job_portrait)
	_instructor_job_weapon = TextureRect.new()
	_instructor_job_weapon.custom_minimum_size = Vector2(56, 56)
	_instructor_job_weapon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_instructor_job_weapon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_instructor_job_weapon.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	job_row.add_child(_instructor_job_weapon)
	_instructor_job_info = _onboarding_label(job_row, "", 16, Color("#e2e8f0"))
	_instructor_job_info.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_instructor_job_info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_instructor_advance_btn = _onboarding_button(job_row, "轉職", _on_instructor_advance_pressed, Color("#facc15"))
	_instructor_advance_btn.name = "InstructorAdvanceBtn"
	_instructor_advance_btn.custom_minimum_size = Vector2(180, 44)
	_instructor_job_card.hide()

	var story_actions := HBoxContainer.new()
	story_actions.add_theme_constant_override("separation", 10)
	_story_view.add_child(story_actions)
	_story_previous_button = _onboarding_button(story_actions, "上一頁", _previous_story_page, Color("#7299cb"))
	_story_previous_button.name = "PreviousStoryPage"
	_story_page_indicator = _onboarding_label(story_actions, "", 19, Color("#cbd5e1"))
	_story_page_indicator.name = "StoryPageIndicator"
	_story_page_indicator.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_story_page_indicator.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_story_page_indicator.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_story_next_button = _onboarding_button(story_actions, "下一頁", _advance_story, Color("#93c5fd"))
	_story_next_button.name = "NextStoryPage"
	_build_village_view(content)

func _build_village_view(content: Control) -> void:
	_village_view = VBoxContainer.new()
	content.add_child(_village_view)
	_village_view.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_village_view.add_theme_constant_override("separation", 13)
	_onboarding_label(_village_view, "選擇前往的村莊", 30, Color("#f8fafc"))
	var grid := GridContainer.new()
	grid.name = "VillageChoices"
	grid.columns = 3
	grid.size_flags_vertical = Control.SIZE_EXPAND_FILL
	grid.add_theme_constant_override("h_separation", 12)
	grid.add_theme_constant_override("v_separation", 12)
	_village_view.add_child(grid)
	for meta: Dictionary in Registry.VILLAGES:
		var card := PanelContainer.new()
		card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		card.size_flags_vertical = Control.SIZE_EXPAND_FILL
		_style_panel(card, Color("#192b40"), meta.accent, 1, 7, 12, 10)
		grid.add_child(card)
		var contents := VBoxContainer.new()
		contents.add_theme_constant_override("separation", 4)
		card.add_child(contents)
		_onboarding_label(contents, meta.village_name, 24, Color("#f8fafc"))
		_onboarding_label(contents, meta.region_name, 17, meta.accent)
		_onboarding_label(contents, "%s・%s" % [meta.instructor_name, meta.job_theme], 17, Color("#cbd5e1"))
		var summary := _onboarding_label(contents, meta.summary, 17, Color("#e2e8f0"))
		summary.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		summary.size_flags_vertical = Control.SIZE_EXPAND_FILL
		var button := _onboarding_button(contents, "傳送至此村莊", _choose_village.bind(meta.scene_id, meta.village_name), meta.accent)
		button.name = "Teleport_" + str(meta.scene_id)
		if _first_village_button == null:
			_first_village_button = button
	var bottom := HBoxContainer.new()
	bottom.alignment = BoxContainer.ALIGNMENT_END
	bottom.add_theme_constant_override("separation", 10)
	_village_view.add_child(bottom)
	_onboarding_button(bottom, "重看故事", open_star_guide, Color("#7299cb"))
	_onboarding_button(bottom, "稍後再出發", close_panels, Color("#7299cb"))
	_village_view.hide()

func _show_story_view() -> void:
	onboarding_phase = Registry.OnboardingPhase.IN_DIALOGUE
	_dialogue_panel.offset_top = -275
	_dialogue_panel.offset_bottom = 275
	_story_view.show()
	_village_view.hide()
	_tutorial_panel.hide()
	var instructor := not _active_instructor.is_empty()
	_story_previous_button.visible = not instructor
	_story_page_indicator.visible = not instructor
	if _instructor_job_card != null:
		_instructor_job_card.visible = instructor
	if instructor:
		_story_portrait.texture = PixelArt.get_tex(_active_instructor.prop_key)
		_story_speaker.text = _active_instructor.instructor_name
		_story_chapter.text = _active_instructor.village_name
		_story_text.text = "%s\n\n達到 Lv.10 / 30 / 60 / 100 時可向我進行一至四轉並解鎖專屬技能。此地亦可補給，並可由傳送門前往地下城或返回星環原野。" % [
			_active_instructor.summary
		]
		_refresh_instructor_job_card()
		_story_next_button.text = "結束對話"
		return
	_story_portrait.texture = PixelArt.get_tex("star_guide_portrait")
	_story_speaker.text = "星環引導者"
	_render_story_page()

func _on_job_tier_changed(_new_job_id: String, _new_tier: int, _unlocked_skills: Array) -> void:
	_refresh_character_info()
	refresh_stat_panel()
	if _dialogue_panel.visible and not _active_instructor.is_empty():
		_refresh_instructor_job_card()

func _refresh_instructor_job_card() -> void:
	if _instructor_job_card == null or _active_instructor.is_empty() or not is_instance_valid(player_ref):
		return
	var target_job := str(_active_instructor.get("job_id", ""))
	var spec: Dictionary = ItemDB.get_class_spec(target_job)
	var cat_info: Dictionary = JobSystemScript.get_weapon_category_info(target_job)
	var accent: Color = _active_instructor.get("accent", Color("#38bdf8"))
	_style_panel(_instructor_job_card, Color("#102033"), accent, 1, 8, 14, 10)
	var gen: String = str(player_ref.gender) if "gender" in player_ref else "male"
	_instructor_job_portrait.texture = PixelArt.get_character_portrait(target_job, gen)
	var def_wpn := str(spec.get("default_weapon", "class_unarmed"))
	_instructor_job_weapon.texture = PixelArt.get_tex(str(ItemDB.get_item(def_wpn).get("icon", "class_unarmed")))
	var examples_arr: Array = cat_info.get("weapon_examples", [])
	var examples_str := "／".join(examples_arr) if not examples_arr.is_empty() else ItemDB.get_item_name(def_wpn)
	var wpn_cat := str(cat_info.get("weapon_category", spec.get("weapon_category", "")))
	var base_atk := int(cat_info.get("base_weapon_attack", 0))
	var base_crit := roundi(float(cat_info.get("base_weapon_crit_rate", spec.get("crit_chance", 0.05))) * 100.0)
	var base_hit := int(cat_info.get("base_weapon_hit", 0))
	var check: Dictionary = player_ref.get_job_advancement_check(target_job) if player_ref.has_method("get_job_advancement_check") else {}
	var next_tier := int(check.get("next_tier", 0))
	var cur_tier := int(player_ref.job_tier) if "job_tier" in player_ref else 0
	var cur_job := JobSystemScript.normalize_job_id(str(player_ref.job_id))
	var tier_status := "目前：%s" % (JobSystemScript.get_tier_name(cur_tier) if cur_job == target_job else "初心者")
	var unlock_preview := ""
	var next_tier_sid := JobSystemScript.get_skill_for_tier(target_job, next_tier) if next_tier >= 1 else ""
	var next_tier_skill_name := JobSystemScript.get_skill_display_name(next_tier_sid) if not next_tier_sid.is_empty() else ""
	if cur_job == target_job and cur_tier >= JobSystemScript.MAX_TIER:
		unlock_preview = "四階技能已全數解鎖"
	elif next_tier >= 1:
		var preview_names: Array[String] = []
		var basic_sid := str(cat_info.get("basic_skill_id", ""))
		if next_tier == 1 and not basic_sid.is_empty():
			preview_names.append("普攻技 %s" % JobSystemScript.get_skill_display_name(basic_sid))
		if not next_tier_skill_name.is_empty():
			preview_names.append("%s技 %s" % [JobSystemScript.TIER_SLOT_ORDER[next_tier - 1], next_tier_skill_name])
		if not preview_names.is_empty():
			unlock_preview = "%s解鎖：%s" % [JobSystemScript.get_tier_name(next_tier), "、".join(preview_names)]
	var info_lines := "%s（%s）｜%s（%s）｜%s\n基礎武器 攻 %d / 暴率 %d%% / 命中 %d" % [
		str(cat_info.get("name", spec.get("name", target_job))),
		str(spec.get("title", "")),
		wpn_cat,
		examples_str,
		tier_status,
		base_atk,
		base_crit,
		base_hit,
	]
	if not unlock_preview.is_empty():
		info_lines += "\n" + unlock_preview
	_instructor_job_info.text = info_lines
	var ok: bool = bool(check.get("ok", false))
	var reason := str(check.get("reason", ""))
	if ok:
		_instructor_advance_btn.disabled = false
		var unlock_suffix := "（解鎖 %s）" % next_tier_skill_name if not next_tier_skill_name.is_empty() else ""
		if next_tier == 1:
			_instructor_advance_btn.text = "一轉為%s%s" % [str(cat_info.get("name", target_job)), unlock_suffix]
		else:
			_instructor_advance_btn.text = "進行%s%s" % [JobSystemScript.get_tier_name(next_tier), unlock_suffix]
	elif reason == "wrong_instructor":
		_instructor_advance_btn.disabled = true
		_instructor_advance_btn.text = "已轉職其他職業"
	elif reason == "max_tier":
		_instructor_advance_btn.disabled = true
		_instructor_advance_btn.text = "已完成四轉（最高階）"
	elif reason == "level_too_low":
		_instructor_advance_btn.disabled = true
		var req_lv := int(check.get("required_level", 10))
		var t_lbl := JobSystemScript.get_tier_name(maxi(1, next_tier))
		_instructor_advance_btn.text = "需達 Lv.%d %s（目前 Lv.%d）" % [req_lv, t_lbl, int(player_ref.level)]
	else:
		_instructor_advance_btn.disabled = true
		_instructor_advance_btn.text = "目前無法轉職"

func _on_instructor_advance_pressed() -> void:
	if _active_instructor.is_empty() or not is_instance_valid(player_ref):
		return
	var target_job := str(_active_instructor.get("job_id", ""))
	var handover: Dictionary = player_ref.get_starter_weapon_handover()
	if target_job != "" and str(handover["weapon"]) != "" and player_ref.can_advance_job(target_job):
		_advance_confirm_job = target_job
		_advance_confirm.dialog_text = _advance_question(target_job, handover)
		_advance_confirm.popup_centered()
		return
	if target_job != "" and player_ref.advance_job(target_job):
		close_panels()

func _advance_question(target_job: String, handover: Dictionary) -> String:
	var enhance_level := int(handover["enhance_level"])
	var text := "一轉後，%s%s會被收回，換成職業武器「%s」。" % ["+%d " % enhance_level if enhance_level > 0 else "",
		handover["weapon"], ItemDB.get_item_name(player_ref.get_default_weapon_id(target_job))]
	if int(handover["stones"]) > 0:
		text += "\n用在它身上的 %d 顆強化石與 %d G 會全部退還。" % [int(handover["stones"]), int(handover["gold"])]
	return text + "\n一轉後不能改選其他職業，確定要轉職嗎？"

func _build_debug_panel(root: Control) -> void:
	_debug_panel = _new_panel(root, Vector2(330, 160))
	_debug_panel.name = "DebugPanel"
	var body := VBoxContainer.new()
	body.add_theme_constant_override("separation", 10)
	_debug_panel.add_child(body)
	var head := HBoxContainer.new()
	body.add_child(head)
	_onboarding_label(head, "測試工具", 24, Color("#f8fafc")).size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_style_button(_action_button(head, "關閉 (Esc)", close_panels), Color("#2a1b24"), Color("#452735"), Color("#fb7185"))
	var level := JobSystemScript.get_tier_required_level(JobSystemScript.MAX_TIER)
	_onboarding_label(body, "會直接改變目前角色並自動存檔，建議用測試角色。", 15, Color("#fda4af"))
	var level_btn := _onboarding_button(body, "只升到 Lv.%d（不轉職）" % level, _on_debug_max_out.bind(""), Color("#facc15"))
	level_btn.name = "DebugLevel"
	_onboarding_label(body, "升到 Lv.%d 並完成四轉：" % level, 16, Color("#cbd5e1"))
	var grid := GridContainer.new()
	grid.columns = 3
	grid.add_theme_constant_override("h_separation", 10)
	grid.add_theme_constant_override("v_separation", 10)
	body.add_child(grid)
	for job: String in JobSystemScript.ADVANCED_JOBS:
		var btn := _onboarding_button(grid, str(JobSystemScript.get_job_data(job).get("name", job)), _on_debug_max_out.bind(job), Color("#67e8f9"))
		btn.name = "DebugJob_" + job
		btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_onboarding_button(body, "取得 5 張輿圖", _on_debug_atlas, Color("#a7f3d0")).name = "DebugAtlas"

func _on_debug_atlas() -> void:
	show_toast("【測試】取得 5 張輿圖。" if player_ref.pickup_item(AtlasInstance.ITEM_ID, 5) else "【測試】背包已滿。")

func _on_debug_max_out(job: String) -> void:
	if player_ref.debug_max_out(job):
		close_panels()
		show_toast("【測試】%s" % player_ref.get_display_title())
	else:
		show_toast("【測試】無法變更：角色已倒下，或背包已滿放不下原本的武器。")

func _build_travel_panel(root: Control) -> void:
	_travel_panel = _new_panel(root, Vector2(525, 315))
	_travel_panel.name = "TravelPanel"
	_style_panel(_travel_panel, Color("#142232"), Color("#67e8f9"), 2, 11, 24, 20)
	var body := VBoxContainer.new()
	body.add_theme_constant_override("separation", 12)
	_travel_panel.add_child(body)
	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 10)
	body.add_child(head)
	var title_box := VBoxContainer.new()
	title_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title_box.add_theme_constant_override("separation", 2)
	head.add_child(title_box)
	_travel_title = _onboarding_label(title_box, "選擇傳送目的地", 26, Color("#f8fafc"))
	_travel_subtitle = _onboarding_label(title_box, "", 16, Color("#cbd5e1"))
	var close_btn := _action_button(head, "關閉 (Esc)", close_panels)
	_style_button(close_btn, Color("#2a1b24"), Color("#452735"), Color("#fb7185"))
	var scroll := ScrollContainer.new()
	scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body.add_child(scroll)
	_travel_grid = GridContainer.new()
	_travel_grid.name = "TravelChoices"
	_travel_grid.columns = 3
	_travel_grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_travel_grid.add_theme_constant_override("h_separation", 12)
	_travel_grid.add_theme_constant_override("v_separation", 12)
	scroll.add_child(_travel_grid)

func _add_travel_card(scene_id: String, title: String, subtitle: String, desc: String, accent: Color, action: Callable = Callable(), caption: String = "前往此區域") -> Button:
	var card := PanelContainer.new()
	card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	card.custom_minimum_size = Vector2(0, 146)
	_style_panel(card, Color("#192b40"), accent, 1, 7, 12, 10)
	_travel_grid.add_child(card)
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 4)
	card.add_child(vb)
	_onboarding_label(vb, title, 20, Color("#f8fafc"))
	_onboarding_label(vb, subtitle, 15, accent)
	var dlbl := _onboarding_label(vb, desc, 14, Color("#e2e8f0"))
	dlbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	dlbl.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var btn := _onboarding_button(vb, caption, func():
		close_panels()
		if action.is_valid():
			action.call()
		else:
			scene_teleport_requested.emit(scene_id, title)
	, accent)
	btn.name = "TravelTo_" + scene_id
	return btn

## DUN-001: what opening costs and what comes with it, then one button.
func _add_atlas_card() -> void:
	var held: int = player_ref.get_item_count(AtlasInstance.ITEM_ID)
	var need_level := AtlasInstance.min_player_level()
	var caption := "開啟副本（消耗 1 張輿圖）"
	if player_ref.level < need_level:
		caption = "需要 Lv.%d" % need_level
	elif held < 1:
		caption = "沒有輿圖"
	var btn := _add_travel_card(Registry.SCENE_ATLAS, "隨機副本", "持有輿圖 %d 張・怪物與 BOSS 固定 Lv.%d" % [held, player_ref.level],
		"地形、怪物與 BOSS 每次不同。打倒 BOSS 後從 BOSS 房離開；中途離開或倒下，副本就會關閉，輿圖不退還。",
		Color("#67e8f9"), func(): atlas_open_requested.emit(), caption)
	btn.disabled = held < 1 or player_ref.level < need_level

func _add_hub_travel_card() -> void:
	_add_travel_card(Registry.SCENE_HUB, "星環城", "中央主城・倉庫與補給", "六座城門通往六座村莊，也有帳號共用倉庫。", Color("#7dd3fc"))

func _populate_travel_panel(mode: String) -> void:
	if _travel_grid == null:
		return
	for child in _travel_grid.get_children():
		child.queue_free()
	var current_scene: String = str(world_ref.current_scene) if (is_instance_valid(world_ref) and "current_scene" in world_ref) else ""
	_travel_grid.columns = 1 if mode == "atlas" else 3
	var half_height := 130.0 if mode == "atlas" else 315.0
	_travel_panel.offset_top = -half_height
	_travel_panel.offset_bottom = half_height
	if mode == "atlas":
		_travel_title.text = "輿圖傳送門"
		_travel_subtitle.text = "輿圖由野外與地下城的怪物掉落，稀有怪更容易掉。"
		_add_atlas_card()
	elif mode == "return_portal":
		_travel_title.text = "返回轉職區傳送門"
		_travel_subtitle.text = "可前往星環城、返回星環原野，或直接傳送至六座職業村莊找教官轉職與補給。"
		_add_hub_travel_card()
		_add_travel_card(Registry.SCENE_TUTORIAL, "星環原野", "初始區域・星環引導者", "回到最初抵達的星環原野廣場。", Color("#8ab9fa"))
		for meta: Dictionary in Registry.VILLAGES:
			_add_travel_card(str(meta.scene_id), str(meta.village_name), "%s・%s" % [meta.region_name, meta.job_theme], str(meta.summary), meta.accent)
	else:
		_travel_title.text = "領域傳送師"
		_travel_subtitle.text = "透過傳送陣前往天空之城、地下城、星環城或各職業庇護村莊。"
		_add_hub_travel_card()
		if current_scene != Registry.SCENE_SKY_CITY:
			_add_travel_card(Registry.SCENE_SKY_CITY, "天空之城 1", "高空浮空聖殿", "沿四座風晶橋探索雲海上方的浮島。", Color("#7dd3fc"))
		if current_scene != Registry.SCENE_DUNGEON:
			_add_travel_card(Registry.SCENE_DUNGEON, "地下城", "深層迷宮與聖殿", "探索古老水道與深淵迷宮，挑戰深淵史萊姆王。", Color("#5eead4"))
		_add_travel_card(Registry.SCENE_TUTORIAL, "星環原野", "初始區域・星環引導者", "返回星環原野。", Color("#8ab9fa"))
		for meta: Dictionary in Registry.VILLAGES:
			_add_travel_card(str(meta.scene_id), str(meta.village_name), "%s・%s" % [meta.region_name, meta.job_theme], str(meta.summary), meta.accent)

func _render_story_page() -> void:
	var pages := Registry.STAR_GUIDE_PAGES
	_story_chapter.text = pages[_story_page].chapter
	_story_text.text = pages[_story_page].text
	_story_page_indicator.text = "%d / %d" % [_story_page + 1, pages.size()]
	_story_previous_button.disabled = _story_page == 0
	_story_next_button.text = "選擇村莊" if _story_page == pages.size() - 1 else "下一頁"

func _previous_story_page() -> void:
	if _dialogue_panel.visible and _story_view.visible and _story_page > 0:
		_story_page -= 1
		_render_story_page()
		if _story_previous_button.disabled:
			_story_next_button.grab_focus()

func _advance_story() -> void:
	if not _dialogue_panel.visible or not _story_view.visible:
		return
	if not _active_instructor.is_empty():
		close_panels()
	elif _story_page < Registry.STAR_GUIDE_PAGES.size() - 1:
		_story_page += 1
		_render_story_page()
	else:
		onboarding_phase = Registry.OnboardingPhase.SELECT_VILLAGE
		_dialogue_panel.offset_top = -310
		_dialogue_panel.offset_bottom = 310
		_story_view.hide()
		_village_view.show()
		_first_village_button.grab_focus()

func _choose_village(scene_id: String, village_name: String) -> void:
	if _dialogue_panel.visible and onboarding_phase == Registry.OnboardingPhase.SELECT_VILLAGE:
		village_teleport_requested.emit(scene_id, village_name)

func _onboarding_label(parent: Control, caption: String, font_size: int, tint: Color) -> Label:
	var label := Label.new()
	label.text = caption
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", tint)
	parent.add_child(label)
	return label

func _onboarding_button(parent: Control, caption: String, callback: Callable, accent: Color) -> Button:
	var button := Button.new()
	button.text = caption
	button.custom_minimum_size.y = 38
	button.add_theme_font_size_override("font_size", 18)
	_style_button(button, Color("#223955"), Color("#304f70"), accent, 6)
	var focus := StyleBoxFlat.new()
	focus.draw_center = false
	focus.border_color = Color("#f8fafc")
	focus.set_border_width_all(2)
	focus.set_corner_radius_all(5)
	button.add_theme_stylebox_override("focus", focus)
	button.pressed.connect(callback)
	parent.add_child(button)
	return button

func _build_teleport_overlay(root: Control) -> void:
	_fade_overlay = ColorRect.new()
	_fade_overlay.name = "TeleportFade"
	root.add_child(_fade_overlay)
	_fade_overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_fade_overlay.color = Color.BLACK
	_fade_overlay.z_index = 100
	_fade_overlay.mouse_filter = Control.MOUSE_FILTER_STOP
	_fade_overlay.hide()
	var center := CenterContainer.new()
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_fade_overlay.add_child(center)
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_fade_title = _onboarding_label(center, "", 32, Color("#f8fafc"))

func play_teleport_fade(title_text: String, on_midpoint: Callable) -> void:
	if _fade_overlay.visible or not on_midpoint.is_valid():
		return
	_fade_title.text = title_text
	_fade_overlay.modulate.a = 0.0
	_fade_overlay.show()
	close_panels()
	_tutorial_panel.hide()
	onboarding_phase = Registry.OnboardingPhase.TELEPORTING
	var fade := create_tween()
	fade.tween_property(_fade_overlay, "modulate:a", 1.0, FADE_IN_SECONDS)
	fade.tween_callback(on_midpoint)
	fade.tween_interval(FADE_HOLD_SECONDS)
	fade.tween_property(_fade_overlay, "modulate:a", 0.0, FADE_OUT_SECONDS)
	await fade.finished
	_fade_overlay.hide()
	_refresh_tutorial_panel()

func _make_slot_box(slot_idx: int, is_hotbar: bool, inventory: bool = false) -> Dictionary:
	var box := PanelContainer.new()
	box.custom_minimum_size = Vector2(60, 60)
	_style_panel(box, Color(0.12, 0.15, 0.22, 0.92), Color("#334155"), 2, 6, 4, 4)

	var btn := SlotButton.new()
	btn.flat = true
	btn.focus_mode = Control.FOCUS_NONE
	if inventory:
		btn.slot_index = slot_idx
		# slot_index changes with the bag page, so it is read when the button is used.
		btn.can_drag = func(): return btn.slot_index > 0 and not player_ref.slots[btn.slot_index].is_empty()
		btn.item_dropped.connect(_on_slot_dropped)
		btn.item_right_clicked.connect(_quick_action)
		btn.mouse_entered.connect(func(): _inspect_slot(btn.slot_index))
		btn.pressed.connect(func(): _on_slot_clicked(btn.slot_index))
	else:
		btn.pressed.connect(func(): player_ref.select_slot(slot_idx))
	box.add_child(btn)

	var icon := TextureRect.new()
	icon.custom_minimum_size = Vector2(40, 40)
	icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	icon.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_child(icon)

	var cnt := Label.new()
	cnt.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	cnt.vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM
	cnt.add_theme_font_size_override("font_size", 15)
	cnt.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.9))
	cnt.add_theme_constant_override("shadow_offset_x", 1)
	cnt.add_theme_constant_override("shadow_offset_y", 1)
	cnt.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_child(cnt)

	if is_hotbar:
		var num := Label.new()
		if slot_idx == 0:
			num.text = "1·武"
			num.add_theme_font_size_override("font_size", 11)
			num.add_theme_color_override("font_color", Color("#5eead4"))
		else:
			num.text = str(slot_idx + 1)
			num.add_theme_font_size_override("font_size", 13)
			num.add_theme_color_override("font_color", Color(0.65, 0.72, 0.82, 0.85))
		num.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.9))
		num.add_theme_constant_override("shadow_offset_x", 1)
		num.add_theme_constant_override("shadow_offset_y", 1)
		num.mouse_filter = Control.MOUSE_FILTER_IGNORE
		box.add_child(num)

	return {"box": box, "icon": icon, "count": cnt}

func _get_slot0_display_entry() -> Dictionary:
	var eq_wpn: Dictionary = player_ref.get_equipped_item("weapon") if player_ref.has_method("get_equipped_item") else {}
	if not eq_wpn.is_empty():
		return eq_wpn
	if str(player_ref.job_id) == "novice" and "starter_weapon_id" in player_ref and str(player_ref.starter_weapon_id) != "":
		return {"id": str(player_ref.starter_weapon_id), "count": 1}
	return player_ref.slots[0]

func _refresh_all() -> void:
	if not is_instance_valid(player_ref):
		return
	_has_visible_ancient = false
	for i in range(8):
		var display_slot: Dictionary = _get_slot0_display_entry() if i == 0 else player_ref.slots[i]
		_update_slot_visual(display_slot, _hotbar_icons[i], _hotbar_counts[i])
		var is_locked: bool = (player_ref.has_method("is_locked_slot") and player_ref.is_locked_slot(i)) or (i == 0)
		var is_sel: bool = (i == player_ref.selected_slot)
		var is_eq := EquipmentInstance.is_equipment_entry(display_slot)
		var eq_border := EquipmentInstance.get_display_color(str(display_slot.get("rarity", "common")), _ancient_anim_time, reduced_ancient_vfx) if is_eq else Color("#334155")
		if is_locked:
			var wpn_id: String = str(display_slot.get("id", ""))
			var slot_btn := _hotbar_boxes[i].get_child(0)
			if slot_btn is Button:
				if is_eq:
					(slot_btn as Button).tooltip_text = EquipmentInstance.format_display_name(display_slot)
				else:
					(slot_btn as Button).tooltip_text = "%s（職業預設武器）" % ItemDB.get_item_name(wpn_id) if wpn_id != "" else "職業預設武器"
			var bg_col := Color(0.11, 0.22, 0.30, 0.96) if is_sel else Color(0.08, 0.16, 0.24, 0.94)
			var border_col := Color("#facc15") if is_sel else (eq_border if is_eq else Color("#2dd4bf"))
			_style_panel(_hotbar_boxes[i], bg_col, border_col, 2, 6, 4, 4)
		else:
			var border_col := Color("#facc15") if is_sel else (eq_border if is_eq else Color("#334155"))
			_style_panel(_hotbar_boxes[i], Color(0.14, 0.18, 0.28, 0.95), border_col, 2, 6, 4, 4)

	for idx in range(_bag_boxes.size()):
		var slot_idx := _bag_slot_at(idx)
		var slot: Dictionary = _get_slot0_display_entry() if idx == 0 else player_ref.slots[slot_idx]
		_update_slot_visual(slot, _bag_icons[idx], _bag_counts[idx])
		var is_eq := EquipmentInstance.is_equipment_entry(slot)
		if is_eq and str(slot.get("rarity", "")) == "ancient":
			_has_visible_ancient = true
		var eq_border := EquipmentInstance.get_display_color(str(slot.get("rarity", "common")), _ancient_anim_time, reduced_ancient_vfx) if is_eq else Color("#334155")
		if idx == 0:
			_style_panel(_bag_boxes[idx], Color(0.08, 0.17, 0.25, 0.96), eq_border if is_eq else Color("#2dd4bf"), 2, 6, 4, 4)
		elif slot_idx == _selected_bag_slot:
			_style_panel(_bag_boxes[idx], Color(0.20, 0.28, 0.42, 0.98), Color("#facc15"), 2, 6, 4, 4)
		elif idx < 8:
			_style_panel(_bag_boxes[idx], Color(0.12, 0.16, 0.26, 0.95), eq_border if is_eq else Color("#475569"), 2, 6, 4, 4)
		else:
			_style_panel(_bag_boxes[idx], Color(0.11, 0.16, 0.24, 0.94), eq_border if is_eq else Color("#334155"), 2, 6, 4, 4)
		var slot_control := _bag_boxes[idx].get_child(0) as Button
		slot_control.icon = null
		(slot_control as SlotButton).slot_index = slot_idx
		if is_eq:
			slot_control.tooltip_text = EquipmentInstance.format_display_name(slot)
		elif idx == 0 and not slot.is_empty():
			slot_control.tooltip_text = "%s（職業專屬武器・已鎖定）" % ItemDB.get_item_name(str(slot["id"]))
		else:
			slot_control.tooltip_text = str(ItemDB.get_item(str(slot["id"])).get("name", "")) if not slot.is_empty() else ""
		slot_control.set_meta("preview_texture", _bag_icons[idx].texture)
	for page in range(_bag_page_btns.size()):
		_bag_page_btns[page].text = "%d（%d/%d）" % [page + 1, player_ref.get_page_used_count(page), player_ref.BACKPACK_PAGE_SIZE]
		_bag_page_btns[page].set_pressed_no_signal(page == _bag_page)

	_refresh_equipment_slots()
	_refresh_progress()
	_refresh_details()
	var sel_id: String = player_ref.get_selected_item_id()
	var eq_weapon: Dictionary = player_ref.get_equipped_item("weapon") if player_ref.has_method("get_equipped_item") else {}
	if player_ref.selected_slot == 0 and not eq_weapon.is_empty():
		_selected_lbl.text = EquipmentInstance.format_display_name(eq_weapon)
	elif player_ref.selected_slot == 0 and str(player_ref.job_id) == "novice" and "starter_weapon_id" in player_ref and str(player_ref.starter_weapon_id) != "":
		_selected_lbl.text = "%s [新手武器]" % ItemDB.get_item_name(str(player_ref.starter_weapon_id))
	elif sel_id == "":
		if player_ref.has_method("get_default_weapon_id"):
			var def_id: String = player_ref.get_default_weapon_id()
			_selected_lbl.text = "%s（預設武器）" % ItemDB.get_item_name(def_id)
		else:
			_selected_lbl.text = ""
	elif (player_ref.has_method("is_locked_slot") and player_ref.is_locked_slot(player_ref.selected_slot)) or player_ref.selected_slot == 0:
		_selected_lbl.text = "%s [職業武器]" % ItemDB.get_item_name(sel_id)
	else:
		var sel_slot: Dictionary = player_ref.slots[player_ref.selected_slot]
		_selected_lbl.text = EquipmentInstance.format_display_name(sel_slot) if EquipmentInstance.is_equipment_entry(sel_slot) else ItemDB.get_item_name(sel_id)

	if is_instance_valid(world_ref):
		var scene_id: String = world_ref.current_scene
		var is_sky := scene_id in [Registry.SCENE_SKY_CITY, Registry.SCENE_SKY_RING]
		var village := Registry.village(scene_id)
		if scene_id == Registry.SCENE_TUTORIAL:
			_goal_lbl.text = "與星環引導者對話，選擇前往的村莊。"
		elif scene_id == Registry.SCENE_HUB:
			_goal_lbl.text = "六座城門通往六座村莊；廣場南側有倉庫與補給。"
		elif not village.is_empty():
			_goal_lbl.text = "向%s請教或轉職，或從傳送門前往地下城。" % village.instructor_name
		elif not Registry.wild(scene_id).is_empty():
			var enc := EnemyDataScript.encounter(scene_id)
			var goal := "擊敗這裡的怪物，或從入口傳送門返回%s。"
			if not (enc.get("bosses", []) as Array).is_empty():
				goal = "討伐這裡的 BOSS，或從入口傳送門返回%s。"
			elif (enc.get("monsters", []) as Array).is_empty():
				goal = "BOSS 尚未登場，可從入口傳送門返回%s。"
			_goal_lbl.text = goal % Registry.scene(Registry.wild(scene_id).previous).display_name
		elif scene_id == Registry.SCENE_ATLAS:
			_goal_lbl.text = "找到並打倒副本 BOSS，再從 BOSS 房的傳送門離開。"
		elif scene_id == Registry.SCENE_SKY_CITY:
			_goal_lbl.text = "討伐四島精英，靠近風晶按 %s 查進度" % InputCfg.get_action_key_label("secondary_action")
		elif world_ref.core_is_active:
			_goal_lbl.text = "風晶聖殿：遠古核心共鳴守護中！" if is_sky else "遠古核心：已覺醒！(地心守護啟用中)"
		else:
			_goal_lbl.text = "遠古核心：%d / %d 碎片 (靠近祭壇按 %s)" % [world_ref.core_shards_inserted, world_ref.CORE_SHARDS_REQUIRED, InputCfg.get_action_key_label("secondary_action")]

	if _shop_panel and _shop_panel.visible:
		_refresh_shop()
	if _stash_panel and _stash_panel.visible:
		refresh_stash_panel()

func _refresh_equipment_slots() -> void:
	if not is_instance_valid(player_ref) or _equip_slot_boxes.is_empty():
		return
	for slot_key: String in EquipmentInstance.SLOT_ORDER:
		var box: PanelContainer = _equip_slot_boxes.get(slot_key, null)
		var ic: TextureRect = _equip_slot_icons.get(slot_key, null)
		var nm: Label = _equip_slot_names.get(slot_key, null)
		var badge: Label = _equip_slot_badges.get(slot_key, null)
		if box == null or ic == null or nm == null or badge == null:
			continue
		var slot_label := EquipmentInstance.get_slot_label(slot_key)
		var equipped: Dictionary = player_ref.get_equipped_item(slot_key) if player_ref.has_method("get_equipped_item") else {}
		var is_selected := (slot_key == _selected_equip_slot)
		if equipped.is_empty():
			ic.texture = PixelArt.get_tex(EquipmentInstance.get_slot_placeholder_icon(slot_key))
			ic.modulate = Color(0.55, 0.62, 0.72, 0.35)
			_set_rarity_art(ic, "")
			_set_unappraised_mark(ic, false)
			nm.text = "%s：未穿戴" % slot_label
			nm.add_theme_color_override("font_color", Color("#64748b"))
			badge.text = ""
			_style_panel(box, Color(0.08, 0.11, 0.18, 0.90), Color("#facc15") if is_selected else Color("#2b394d"), 2, 6, 6, 4)
		else:
			var tid := str(equipped.get("id", ""))
			var info := ItemDB.get_item(tid)
			var rarity_id := EquipmentInstance.normalize_rarity_id(str(equipped.get("rarity", "common")))
			if rarity_id == "ancient":
				_has_visible_ancient = true
			var rarity_col := EquipmentInstance.get_display_color(rarity_id, _ancient_anim_time, reduced_ancient_vfx)
			ic.texture = PixelArt.get_tex(str(info.get("icon", EquipmentInstance.get_slot_placeholder_icon(slot_key))))
			ic.modulate = Color.WHITE
			_set_rarity_art(ic, rarity_id)
			var lv := maxi(0, int(equipped.get("level", 1)))
			nm.text = "%s｜Lv.%d %s" % [slot_label, lv, str(info.get("name", tid))]
			nm.add_theme_color_override("font_color", rarity_col)
			badge.text = EquipmentInstance.get_rarity_short_tag(rarity_id)
			_set_unappraised_mark(ic, Appraisal.needs_appraisal(equipped))
			badge.add_theme_color_override("font_color", rarity_col)
			_style_panel(box, Color(0.11, 0.15, 0.24, 0.96), Color("#facc15") if is_selected else rarity_col, 2, 6, 6, 4)

## Quality frame and badge art on an item icon; an empty rarity hides both.
func _set_rarity_art(icon: TextureRect, rarity_id: String) -> void:
	for kind: String in ["frame", "badge"]:
		var art := icon.get_node_or_null("Rarity_" + kind) as TextureRect
		if rarity_id == "":
			if art != null:
				art.visible = false
			continue
		if art == null:
			art = TextureRect.new()
			art.name = "Rarity_" + kind
			art.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			art.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
			art.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
			art.mouse_filter = Control.MOUSE_FILTER_IGNORE
			if kind == "frame":
				art.set_anchors_preset(Control.PRESET_FULL_RECT)
			else:
				art.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_LEFT)
				art.offset_right = 16
				art.offset_top = -16
			icon.add_child(art)
		art.texture = PixelArt.get_tex("rarity_%s_%s" % [kind, rarity_id])
		art.visible = true

## AFX-003: a yellow "?" in the top right corner of an item that still has to be appraised.
func _set_unappraised_mark(icon: TextureRect, shown: bool) -> void:
	var mark := icon.get_node_or_null("UnappraisedMark") as Label
	if mark == null:
		if not shown:
			return
		mark = Label.new()
		mark.name = "UnappraisedMark"
		mark.text = "?"
		mark.add_theme_font_size_override("font_size", 24)
		mark.add_theme_color_override("font_color", Color("#fde047"))
		mark.add_theme_color_override("font_outline_color", Color(0.03, 0.05, 0.09))
		mark.add_theme_constant_override("outline_size", 8)
		mark.mouse_filter = Control.MOUSE_FILTER_IGNORE
		mark.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
		mark.grow_horizontal = Control.GROW_DIRECTION_BEGIN
		mark.offset_top = -10
		mark.offset_right = 5
		icon.add_child(mark)
	mark.visible = shown

func _update_slot_visual(slot: Dictionary, icon: TextureRect, cnt: Label) -> void:
	var is_equipment := not slot.is_empty() and EquipmentInstance.is_equipment_entry(slot)
	_set_rarity_art(icon, EquipmentInstance.normalize_rarity_id(str(slot.get("rarity", "common"))) if is_equipment else "")
	_set_unappraised_mark(icon, is_equipment and Appraisal.needs_appraisal(slot))
	if slot.is_empty():
		icon.texture = null
		cnt.text = ""
	else:
		var info := ItemDB.get_item(str(slot["id"]))
		icon.texture = PixelArt.get_tex(info.get("icon", "item_berry"))
		var c: int = int(slot.get("count", 1))
		cnt.text = str(c) if c > 1 else ""

func _on_hotbar_selected(_idx: int) -> void:
	_refresh_all()

func _on_shield_changed(layers: int, max_layers: int, regen_left: float) -> void:
	if _shield_box == null:
		return
	var shield: Variant = player_ref.get("base_shield") if is_instance_valid(player_ref) else null
	_shield_box.visible = shield == null or bool(shield.is_enabled())
	if _shield_pips.size() != max_layers:
		for pip in _shield_pips:
			pip.queue_free()
		_shield_pips.clear()
		if _shield_lbl.get_parent() == _shield_box:
			_shield_box.remove_child(_shield_lbl)
		for i in max_layers:
			var pip := ColorRect.new()
			pip.custom_minimum_size = Vector2(7, 14)
			pip.mouse_filter = Control.MOUSE_FILTER_IGNORE
			_shield_box.add_child(pip)
			_shield_pips.append(pip)
		_shield_box.add_child(_shield_lbl)
	for i in _shield_pips.size():
		_shield_pips[i].color = Color("#38bdf8") if i < layers else Color("#334155")
	_update_shield_label(layers, max_layers, regen_left)

## Damaged or broken: seconds without a hit until the full refill.
func _update_shield_label(layers: int, max_layers: int, regen_left: float) -> void:
	if layers <= 0 and regen_left > 0.0:
		_shield_lbl.text = "護盾補回 %.1f 秒" % regen_left
		_shield_lbl.add_theme_color_override("font_color", Color("#fca5a5"))
	elif regen_left > 0.0:
		_shield_lbl.text = "護盾 %d/%d · 補回 %.1f 秒" % [layers, max_layers, regen_left]
		_shield_lbl.add_theme_color_override("font_color", Color("#7dd3fc"))
	else:
		_shield_lbl.text = "護盾 %d/%d" % [layers, max_layers]
		_shield_lbl.add_theme_color_override("font_color", Color("#7dd3fc"))

func get_shield_text() -> String:
	return _shield_lbl.text if _shield_lbl != null else ""

func _on_hp_changed(cur: int, mx: int) -> void:
	_hp_bar.max_value = mx
	_hp_bar.value = cur
	_hp_lbl.text = "HP %d/%d" % [cur, mx]
	if _stat_panel != null and _stat_panel.visible:
		refresh_stat_panel()

func _on_player_moved(cell: Vector2i) -> void:
	if _coord_lbl:
		var display_name: String = Registry.scene(world_ref.current_scene).get("display_name", "地下城")
		_coord_lbl.text = "%s座標：(%d, %d)" % [display_name, cell.x, cell.y]
	_minimap_dirty = true

func _update_minimap() -> void:
	if not is_instance_valid(world_ref) or not is_instance_valid(player_ref):
		return
	var scene_id: String = world_ref.current_scene
	var meta := Registry.scene(scene_id)
	if scene_id in [Registry.SCENE_SKY_CITY, Registry.SCENE_SKY_RING]:
		_update_sky_minimap()
	elif meta.get("minimap_zoomed", false):
		_update_onboarding_minimap(meta.accent)
	else:
		_update_dungeon_minimap()
	_minimap_tex.update(_minimap_img)

func _update_onboarding_minimap(accent: Color) -> void:
	var center: Vector2i = world_ref.world_to_tile(player_ref.global_position)
	_minimap_img.fill(Color("#090d16"))
	for dy in range(-24, 25):
		for dx in range(-24, 25):
			var cell := center + Vector2i(dx, dy)
			if not world_ref.is_explored(cell):
				continue
			var pixel := LOCAL_MAP_CENTER + Vector2i(floori(dx * LOCAL_MAP_ZOOM), floori(dy * LOCAL_MAP_ZOOM))
			var pixel_end := LOCAL_MAP_CENTER + Vector2i(floori((dx + 1) * LOCAL_MAP_ZOOM), floori((dy + 1) * LOCAL_MAP_ZOOM))
			var size := pixel_end - pixel
			if world_ref.has_wall(cell):
				_minimap_img.fill_rect(Rect2i(pixel, size), accent.darkened(0.35))
			elif world_ref.has_method("is_bridge_cell") and world_ref.is_bridge_cell(cell):
				_minimap_img.fill_rect(Rect2i(pixel, size), accent.lerp(Color("#e2e8f0"), 0.35).darkened(0.25))
			elif world_ref.get_floor_type(cell) >= 0:
				_minimap_img.fill_rect(Rect2i(pixel, size), accent.darkened(0.72))
	for cell: Vector2i in world_ref.placed_props:
		if not world_ref.is_explored(cell):
			continue
		var kind: String = world_ref.placed_props[cell].get("kind", "")
		var tint := Color.TRANSPARENT
		if world_ref.portal_cells.has(cell):
			tint = Color("#67e8f9")
		elif kind == "star_guide_npc" or kind.begins_with("instructor_"):
			tint = Color("#fbbf24")
		elif kind == "shop_npc":
			tint = Color("#34d399")
		elif kind == "job_shrine":
			tint = Color("#c4a3ff")
		elif kind.ends_with("_landmark"):
			tint = accent.lightened(0.35)
		var pixel := LOCAL_MAP_CENTER + Vector2i((Vector2(cell - center) * LOCAL_MAP_ZOOM).round())
		if tint.a > 0.0 and Rect2i(Vector2i.ZERO, _minimap_img.get_size()).has_point(pixel):
			_stamp_minimap_dot(pixel.x, pixel.y, tint, 2)
	_stamp_minimap_dot(LOCAL_MAP_CENTER.x, LOCAL_MAP_CENTER.y, Color("#fef08a"), 2)
	_update_bot_minimap(false)

func _update_dungeon_minimap() -> void:
	var w: int = world_ref.MAP_W
	var h: int = world_ref.MAP_H
	for y in range(h):
		for x in range(w):
			var cell := Vector2i(x, y)
			if not world_ref.is_explored(cell):
				_minimap_img.set_pixel(x, y, Color("#090d16"))
				continue
			var wt: int = world_ref.get_wall_type(cell)
			if wt == -1:
				var ft: int = world_ref.get_floor_type(cell) if world_ref.has_method("get_floor_type") else -1
				if ft >= world_ref.TileIdx.FLOOR_WATER and ft <= world_ref.TileIdx.WATER_WATERFALL:
					_minimap_img.set_pixel(x, y, Color("#0e6c8a"))
				elif ft == world_ref.TileIdx.FLOOR_WOOD:
					_minimap_img.set_pixel(x, y, Color("#a67449"))
				else:
					_minimap_img.set_pixel(x, y, Color("#2a3647"))
			elif wt == world_ref.TileIdx.WALL_COPPER:
				_minimap_img.set_pixel(x, y, Color("#e87c3e"))
			elif wt == world_ref.TileIdx.WALL_IRON:
				_minimap_img.set_pixel(x, y, Color("#74b9ff"))
			elif wt == world_ref.TileIdx.WALL_CORE_RUIN:
				_minimap_img.set_pixel(x, y, Color("#38d9a9"))
			elif wt == world_ref.TileIdx.WALL_STONE or wt == world_ref.TileIdx.WALL_STONE_1 or wt == world_ref.TileIdx.WALL_STONE_2 or wt == world_ref.TileIdx.WALL_STONE_3:
				_minimap_img.set_pixel(x, y, Color("#6e7787"))
			else:
				_minimap_img.set_pixel(x, y, Color("#7c533e"))

	# Mark Ancient Core (cyan), Portals (sky cyan), & Player (bright yellow)
	var cc: Vector2i = world_ref.CORE_TILE
	if is_instance_valid(world_ref.core_node):
		_stamp_minimap_dot(cc.x, cc.y, Color("#2dd4bf"), 1)
	if "portal_cells" in world_ref:
		for pcell: Vector2i in world_ref.portal_cells.keys():
			_stamp_minimap_dot(pcell.x, pcell.y, Color("#67e8f9"), 1)
	_mark_points_of_interest()
	var pc: Vector2i = world_ref.world_to_tile(player_ref.global_position)
	_stamp_minimap_dot(pc.x, pc.y, Color("#fde047"), 1)
	_update_bot_minimap(false)

func _update_sky_minimap() -> void:
	var cc: Vector2i = world_ref.CORE_TILE
	_minimap_img.fill(Color("#387398") if world_ref.current_scene == Registry.SCENE_SKY_CITY else Color("#805377"))
	for cell: Vector2i in world_ref.sky_regions:
		var pixel := cc + Vector2i((Vector2(cell - cc) * SKY_MAP_ZOOM).round())
		var tint := Color("#84e2d2") if world_ref.is_safe_cell(cell) else Color("#ffe9bd")
		_minimap_img.fill_rect(Rect2i(pixel, Vector2i(2, 2)), tint)
	_mark_points_of_interest()
	for cell: Vector2i in world_ref.portal_cells:
		var portal := cc + Vector2i((Vector2(cell - cc) * SKY_MAP_ZOOM).round())
		_stamp_minimap_dot(portal.x, portal.y, Color("#9752da"), 2)
	_stamp_minimap_dot(cc.x, cc.y, Color("#078d9b"), 2)
	var pc: Vector2i = world_ref.world_to_tile(player_ref.global_position)
	var pos := cc + Vector2i((Vector2(pc - cc) * SKY_MAP_ZOOM).round())
	_stamp_minimap_dot(pos.x, pos.y, Color("#dc3236"), 2)
	if Rect2i(Vector2i.ZERO, _minimap_img.get_size()).has_point(pos):
		_minimap_img.set_pixelv(pos, Color.WHITE)
	_update_bot_minimap(true)

func _stamp_minimap_dot(cx: int, cy: int, col: Color, radius: int) -> void:
	for dy in range(-radius, radius + 1):
		for dx in range(-radius, radius + 1):
			var px := clampi(cx + dx, 0, 120)
			var py := clampi(cy + dy, 0, 120)
			_minimap_img.set_pixel(px, py, col)

func _on_core_activated() -> void:
	_refresh_all()
	show_toast("恭喜！遠古核心已完全覺醒，地心與天空之城同時綻放守護之光！")

func show_toast(text: String) -> void:
	_toast_lbl.text = text
	if _toast_panel:
		_toast_panel.visible = true
	_toast_panel.get_parent().move_child(_toast_panel, -1)
	_toast_timer = 3.8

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

func _style_button(btn: Button, bg_col: Color, hover_col: Color, border_col: Color, pad_y: int = 4) -> void:
	var normal := StyleBoxFlat.new()
	normal.bg_color = bg_col
	normal.border_color = border_col
	normal.set_border_width_all(1)
	normal.set_corner_radius_all(5)
	normal.content_margin_left = 8
	normal.content_margin_right = 8
	normal.content_margin_top = pad_y
	normal.content_margin_bottom = pad_y
	btn.add_theme_stylebox_override("normal", normal)

	var hover := normal.duplicate() as StyleBoxFlat
	hover.bg_color = hover_col
	btn.add_theme_stylebox_override("hover", hover)

	var pressed := normal.duplicate() as StyleBoxFlat
	pressed.bg_color = bg_col.darkened(0.2)
	btn.add_theme_stylebox_override("pressed", pressed)
	btn.add_theme_color_override("font_color", Color("#f8fafc"))

func _mark_points_of_interest() -> void:
	for cell: Vector2i in world_ref.placed_props:
		if not world_ref.is_explored(cell):
			continue
		var prop: Dictionary = world_ref.placed_props[cell]
		var kind: String = str(prop.get("kind", ""))
		var portal_or_travel: bool = kind == "travel_npc" or kind == "portal_to_hub" or world_ref.portal_cells.has(cell)
		var shop: bool = kind == "shop_npc" or kind == "stash_npc"
		if not portal_or_travel and not shop and (kind != "chest" or prop.get("opened", false)):
			continue
		var pixel := cell
		if world_ref.current_scene in [Registry.SCENE_SKY_CITY, Registry.SCENE_SKY_RING]:
			var offset := Vector2(cell - Vector2i(world_ref.CORE_TILE)) * SKY_MAP_ZOOM
			pixel = Vector2i(60, 60) + Vector2i(offset.round())
		var dot_col := Color("#67e8f9") if portal_or_travel else (Color("#34d399") if shop else Color("#f4c45e"))
		_stamp_minimap_dot(pixel.x, pixel.y, dot_col, 1)

func _action_button(parent: Control, caption: String, callback: Callable) -> Button:
	var button := Button.new()
	button.text = caption
	button.focus_mode = Control.FOCUS_NONE
	button.pressed.connect(callback)
	parent.add_child(button)
	return button

func _new_panel(root: Control, half_size: Vector2) -> PanelContainer:
	var panel := PanelContainer.new()
	root.add_child(panel)
	panel.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	panel.offset_left = -half_size.x
	panel.offset_right = half_size.x
	panel.offset_top = -half_size.y
	panel.offset_bottom = half_size.y
	_style_panel(panel, Color("#142232"), Color("#478b91"), 2, 10, 18, 16)
	panel.hide()
	return panel

func _build_party_strip(root: Control) -> void:
	_party_strip = PanelContainer.new()
	_party_strip.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	_party_strip.offset_left = -278
	_party_strip.offset_right = -24
	_party_strip.offset_top = 310
	_style_panel(_party_strip, Color("#142232ed"), Color("#36574d"), 1, 6, 6, 4)
	_party_strip.hide()
	root.add_child(_party_strip)

	var body := VBoxContainer.new()
	body.add_theme_constant_override("separation", 2)
	_party_strip.add_child(body)
	for i in range(ADVENTURER_COUNT):
		var row := HBoxContainer.new()
		row.custom_minimum_size.y = 26
		row.add_theme_constant_override("separation", 6)
		row.hide()
		body.add_child(row)
		var icon := _party_portrait(row, 22)
		var name_label := _party_label(row, "", 14, Color("#e2e8f0"))
		name_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		name_label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		var hp_bar := _party_bar(row, Color("#4ade80"), Vector2(50, 6))
		hp_bar.size_flags_horizontal = Control.SIZE_SHRINK_END
		hp_bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		var action := _party_membership_button(row, "×", true)
		action.gui_input.connect(_block_party_click)
		action.add_theme_font_size_override("font_size", 14)
		_style_button(action, Color("#232b38"), Color("#3a2532"), Color("#64748b"), 3)
		_party_strip_rows.append({"container": row, "icon": icon, "name": name_label, "hp": hp_bar, "action": action})

func _build_stash_panel(root: Control) -> void:
	_stash_panel = StashPanelScript.new()
	root.add_child(_stash_panel)
	_stash_panel.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	_stash_panel.offset_left = -495
	_stash_panel.offset_right = 495
	_stash_panel.offset_top = -290
	_stash_panel.offset_bottom = 290
	_stash_panel.hide()
	_stash_panel.deposit_requested.connect(func(inv_index: int): stash_deposit_requested.emit(inv_index))
	_stash_panel.withdraw_requested.connect(func(stash_index: int): stash_withdraw_requested.emit(stash_index))
	_stash_panel.close_requested.connect(close_panels)

func _build_stat_panel(root: Control) -> void:
	_stat_panel = StatPanelScript.new()
	root.add_child(_stat_panel)
	_stat_panel.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	_stat_panel.offset_left = -295
	_stat_panel.offset_right = 295
	_stat_panel.offset_top = -260
	_stat_panel.offset_bottom = 260
	_stat_panel.hide()
	_stat_panel.allocate_requested.connect(_on_stat_allocate_requested)
	_stat_panel.close_requested.connect(close_panels)

func _build_party_panel(root: Control) -> void:
	_party_panel = _new_panel(root, Vector2(435, 265))
	var body := VBoxContainer.new()
	body.add_theme_constant_override("separation", 12)
	_party_panel.add_child(body)
	var heading := HBoxContainer.new()
	heading.add_theme_constant_override("separation", 8)
	body.add_child(heading)
	_party_summary = _party_label(heading, "地圖冒險者", 24, Color("#86efac"))
	_party_summary.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_invite_all_button = _action_button(heading, "全部邀請", _invite_all_adventurers)
	_disband_button = _action_button(heading, "解散隊伍", _disband_adventurers)
	var close := _action_button(heading, "關閉 (P / Esc)", close_panels)
	for button: Button in [_invite_all_button, _disband_button, close]:
		button.focus_mode = Control.FOCUS_ALL
		button.custom_minimum_size.y = 36
		_style_button(button, Color("#23364a"), Color("#31516a"), Color("#648294"))

	var cards := VBoxContainer.new()
	cards.add_theme_constant_override("separation", 7)
	cards.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body.add_child(cards)
	for i in range(ADVENTURER_COUNT):
		var card := PanelContainer.new()
		card.size_flags_vertical = Control.SIZE_EXPAND_FILL
		_style_panel(card, Color("#0e1a2a"), Color("#37485b"), 1, 7, 12, 6)
		card.hide()
		cards.add_child(card)
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 14)
		card.add_child(row)
		var portrait := _party_portrait(row, 51)

		var identity := VBoxContainer.new()
		identity.custom_minimum_size.x = 170
		identity.add_theme_constant_override("separation", 2)
		identity.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		row.add_child(identity)
		var name_label := _party_label(identity, "", 18, Color("#f8fafc"))
		var state_label := _party_label(identity, "", 15, Color("#cbd5e1"))

		var metrics := VBoxContainer.new()
		metrics.add_theme_constant_override("separation", 3)
		metrics.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		metrics.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		row.add_child(metrics)
		var hp_label := _party_label(metrics, "", 15, Color("#bbf7d0"))
		var hp_bar := _party_bar(metrics, Color("#4ade80"), Vector2(126, 6))
		var exp_label := _party_label(metrics, "", 15, Color("#a5f3fc"))
		var exp_bar := _party_bar(metrics, Color("#38bdf8"), Vector2(126, 6))

		var actions := VBoxContainer.new()
		actions.custom_minimum_size.x = 144
		actions.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		row.add_child(actions)
		var action := _party_membership_button(actions, "邀請入隊")
		action.focus_mode = Control.FOCUS_ALL
		action.custom_minimum_size.y = 34
		_style_button(action, Color("#17372f"), Color("#205545"), Color("#54846e"))
		var limit := _party_label(actions, "", 13, Color("#facc75"))
		limit.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		_party_rows.append({
			"container": card, "icon": portrait, "name": name_label, "status": state_label,
			"hp": hp_bar, "hp_text": hp_label, "exp": exp_bar, "exp_text": exp_label,
			"action": action, "limit": limit
		})

func _party_portrait(parent: Control, extent: int) -> TextureRect:
	var portrait := TextureRect.new()
	portrait.custom_minimum_size = Vector2(extent, extent)
	portrait.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	portrait.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	portrait.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	portrait.mouse_filter = Control.MOUSE_FILTER_IGNORE
	portrait.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	parent.add_child(portrait)
	return portrait

func _party_membership_button(parent: Control, caption: String, remove_only: bool = false) -> Button:
	var button := Button.new()
	button.text = caption
	button.focus_mode = Control.FOCUS_NONE
	button.pressed.connect(_toggle_adventurer_membership.bind(button, remove_only))
	parent.add_child(button)
	return button

func _party_label(parent: Control, caption: String, size_px: int, color: Color) -> Label:
	var label := Label.new()
	label.text = caption
	label.add_theme_font_size_override("font_size", size_px)
	label.add_theme_color_override("font_color", color)
	parent.add_child(label)
	return label

func _party_bar(parent: Control, color: Color, minimum: Vector2) -> ProgressBar:
	var bar := ProgressBar.new()
	bar.show_percentage = false
	bar.custom_minimum_size = minimum
	bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var background := StyleBoxFlat.new()
	background.bg_color = Color("#28384b")
	background.set_corner_radius_all(3)
	var fill := StyleBoxFlat.new()
	fill.bg_color = color
	fill.set_corner_radius_all(3)
	bar.add_theme_stylebox_override("background", background)
	bar.add_theme_stylebox_override("fill", fill)
	parent.add_child(bar)
	return bar

func _refresh_party() -> void:
	if not is_instance_valid(_party_manager):
		return
	var bots: Array = _party_manager.active_bots
	var members: Array = _party_manager.get_party_bots()
	_party_button.text = "冒險者 (%s) %d/%d" % [InputCfg.get_action_key_label("toggle_party_panel"), members.size(), ADVENTURER_COUNT]
	_party_strip.visible = not members.is_empty()
	for i in range(_party_strip_rows.size()):
		var row: Dictionary = _party_strip_rows[i]
		row.container.visible = i < members.size()
		if i < members.size():
			var bot: Node = members[i]
			var spec: Dictionary = ItemDB.get_class_spec(bot.job_id)
			var weapon: Dictionary = ItemDB.get_item(str(spec.default_weapon))
			row.icon.texture = PixelArt.get_tex(str(weapon.icon))
			row.name.text = "%s  Lv.%d" % [bot.display_name, bot.level]
			row.name.add_theme_color_override("font_color", Color("#94a3b8") if bot.is_downed() else Color("#e2e8f0"))
			row.hp.max_value = bot.max_hp
			row.hp.value = bot.hp
			row.action.set_meta("bot_id", bot.bot_id)
			row.action.tooltip_text = "將 %s 移出隊伍" % bot.display_name
	if not _party_panel.visible:
		return
	_party_summary.text = "地圖冒險者   %d/%d 已入隊" % [members.size(), ADVENTURER_COUNT]
	_disband_button.disabled = members.is_empty()
	var can_invite_any := false
	for i in range(_party_rows.size()):
		var row: Dictionary = _party_rows[i]
		row.container.visible = i < bots.size()
		if i < bots.size():
			var bot: Node = bots[i]
			var can_invite: bool = _party_manager.can_invite_bot(bot)
			_refresh_adventurer_card(row, bot, can_invite)
			can_invite_any = can_invite_any or (not bot.in_party and can_invite)
	_invite_all_button.disabled = not can_invite_any

func _refresh_adventurer_card(row: Dictionary, bot: Node, can_invite: bool) -> void:
	var spec: Dictionary = ItemDB.get_class_spec(bot.job_id)
	row.icon.texture = _adventurer_headshot(bot.job_id, bot.gender)
	row.name.text = "%s  Lv.%d %s" % [bot.display_name, bot.level, spec.name]
	row.status.text = str(bot.get_status_label())
	row.status.add_theme_color_override("font_color", PARTY_MARKER if bot.in_party and not bot.is_downed() else Color("#cbd5e1"))
	row.hp.max_value = bot.max_hp
	row.hp.value = bot.hp
	row.hp_text.text = "HP  %d / %d" % [bot.hp, bot.max_hp]
	var next_level: int = bot.get_exp_to_next()
	row.exp.max_value = next_level
	row.exp.value = next_level if bot.level >= 30 else bot.exp
	row.exp_text.text = "EXP  已達上限" if bot.level >= 30 else "EXP  %d / %d" % [bot.exp, next_level]
	row.action.set_meta("bot_id", bot.bot_id)
	row.action.text = "移出隊伍" if bot.in_party else "邀請入隊"
	row.action.disabled = not bot.in_party and not can_invite
	row.limit.text = ""
	if row.action.disabled:
		if bot.is_downed():
			row.limit.text = "倒地中，復活後可邀請"
		else:
			row.limit.text = "等級門檻未達"

func _adventurer_headshot(job_id: String, gender: String) -> Texture2D:
	var key := "%s_%s" % [job_id, gender]
	if not _party_portraits.has(key):
		var source: Texture2D = PixelArt.get_character_portrait(job_id, gender)
		if source == null:
			return null
		var image := source.get_image()
		var bounds := image.get_used_rect()
		var extent := maxi(bounds.size.x + 6, roundi(bounds.size.y * 0.55))
		var top_left := Vector2i(bounds.get_center().x - extent / 2.0, bounds.position.y - 3)
		var headshot := AtlasTexture.new()
		headshot.atlas = source
		headshot.region = Rect2i(top_left, Vector2i(extent, extent)).intersection(Rect2i(Vector2i.ZERO, image.get_size()))
		headshot.filter_clip = true
		_party_portraits[key] = headshot
	return _party_portraits[key]

func _toggle_adventurer_membership(action: Button, remove_only: bool = false) -> void:
	var bot_id: String = str(action.get_meta("bot_id", ""))
	if bot_id.is_empty():
		return
	if remove_only or action.text == "移出隊伍":
		_party_manager.remove_bot_from_party(bot_id)
	else:
		_party_manager.invite_bot(bot_id)
	_refresh_party()
	_update_bot_minimap(world_ref.current_scene in [Registry.SCENE_SKY_CITY, Registry.SCENE_SKY_RING])

func _invite_all_adventurers() -> void:
	_party_manager.invite_all_eligible()
	_refresh_party()
	_update_bot_minimap(world_ref.current_scene in [Registry.SCENE_SKY_CITY, Registry.SCENE_SKY_RING])

func _disband_adventurers() -> void:
	_party_manager.disband_party()
	_refresh_party()
	_update_bot_minimap(world_ref.current_scene in [Registry.SCENE_SKY_CITY, Registry.SCENE_SKY_RING])

func _block_party_click(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.pressed and not _shade.visible:
		player_ref.latch_primary_release()

func _update_bot_minimap(is_sky: bool) -> void:
	var bots: Array = _party_manager.active_bots if is_instance_valid(_party_manager) else []
	var grid_size := Vector2(_minimap_img.get_size())
	for i in range(_bot_minimap_dots.size()):
		var dot := _bot_minimap_dots[i]
		if i >= bots.size() or not is_instance_valid(bots[i]):
			dot.hide()
			continue
		var bot: Node2D = bots[i]
		var cell: Vector2i = world_ref.world_to_tile(bot.global_position)
		var pixel := Vector2(cell)
		if is_sky:
			var offset := Vector2(cell - Vector2i(world_ref.CORE_TILE)) * SKY_MAP_ZOOM
			pixel = Vector2(60, 60) + offset.round()
		if not Rect2(Vector2.ZERO, grid_size).has_point(pixel):
			dot.hide()
			continue
		var style := dot.get_theme_stylebox("panel") as StyleBoxFlat
		style.bg_color = DOWNED_MARKER if bot.is_downed() else PARTY_MARKER if bot.in_party else ADVENTURER_MARKER
		dot.position = (pixel + Vector2(0.5, 0.5)) * (_minimap_rect.size / grid_size) - dot.size * 0.5
		dot.show()
	_update_boss_minimap(is_sky, grid_size)

func _update_boss_minimap(is_sky: bool, grid_size: Vector2) -> void:
	if _boss_minimap_dot == null or not is_instance_valid(world_ref):
		return
	var active_boss: Node2D = _find_active_boss()
	if active_boss == null:
		_boss_minimap_dot.hide()
		return
	var cell: Vector2i = world_ref.world_to_tile(active_boss.global_position)
	var pixel := Vector2(cell)
	if is_sky:
		var offset := Vector2(cell - Vector2i(world_ref.CORE_TILE)) * SKY_MAP_ZOOM
		pixel = Vector2(60, 60) + offset.round()
	if not Rect2(Vector2.ZERO, grid_size).has_point(pixel):
		_boss_minimap_dot.hide()
		return
	_boss_minimap_dot.position = (pixel + Vector2(0.5, 0.5)) * (_minimap_rect.size / grid_size) - _boss_minimap_dot.size * 0.5
	_boss_minimap_dot.show()

func _find_active_boss() -> Node2D:
	if not is_instance_valid(world_ref) or not ("boss_container" in world_ref) or not is_instance_valid(world_ref.boss_container):
		return null
	# A scene can hold several bosses: show the one closest to the player.
	var nearest: Node2D = null
	var origin: Vector2 = (player_ref as Node2D).global_position if is_instance_valid(player_ref) else Vector2.ZERO
	for child in world_ref.boss_container.get_children():
		if is_instance_valid(child) and not child.is_queued_for_deletion() and int(child.get("hp")) > 0:
			var boss := child as Node2D
			if nearest == null or origin.distance_squared_to(boss.global_position) < origin.distance_squared_to(nearest.global_position):
				nearest = boss
	return nearest

func _refresh_boss_bar() -> void:
	if _boss_panel == null or not is_instance_valid(player_ref):
		return
	var boss := _find_active_boss()
	if boss == null:
		_boss_panel.visible = false
		return
	var dist: float = (player_ref as Node2D).global_position.distance_to(boss.global_position)
	var engaged: bool = boss.has_method("is_engaged_with_player_side") and boss.is_engaged_with_player_side()
	var should_show: bool = dist <= 460.0 or engaged
	_boss_panel.visible = should_show
	if not should_show:
		return
	var bname: String = str(boss.get("boss_name"))
	var blv: int = int(boss.get("boss_level"))
	var cur_hp: int = int(boss.get("hp"))
	var mx_hp: int = maxi(1, int(boss.get("max_hp")))
	var enraged: bool = bool(boss.get("is_enraged"))
	var state := " 【狂暴】" if enraged else ""
	if "phase" in boss and int(boss.get("phase")) > 0:
		state = " 【第 %d 階段】" % (int(boss.get("phase")) + 1) + state
	if boss.has_method("is_weak") and boss.is_weak():
		state += " 【虛弱】"
	_boss_name_lbl.text = "👑 BOSS Lv.%d %s%s" % [blv, bname, state]
	_boss_hp_lbl.text = "HP %d / %d" % [cur_hp, mx_hp]
	_boss_hp_bar.max_value = mx_hp
	_boss_hp_bar.value = cur_hp
	var border_col := Color("#ef4444") if enraged else Color("#f59e0b")
	_style_panel(_boss_panel, Color(0.11, 0.05, 0.08, 0.92), border_col, 2, 8, 14, 6)

func _build_backpack(root: Control) -> void:
	_backpack_panel = _new_panel(root, Vector2(660, 345))
	_backpack_panel.name = "BackpackPanel"
	var body := VBoxContainer.new()
	body.add_theme_constant_override("separation", 10)
	_backpack_panel.add_child(body)
	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 8)
	body.add_child(head)
	_bag_title = Label.new()
	_bag_title.add_theme_font_size_override("font_size", 22)
	_bag_title.add_theme_color_override("font_color", Color("#5eead4"))
	_bag_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(_bag_title)
	var btn_sort := _action_button(head, "整理背包", func(): player_ref.sort_backpack())
	_style_button(btn_sort, Color("#1e293b"), Color("#334155"), Color("#38d9a9"))
	var btn_close := _action_button(head, "關閉 (Esc)", close_panels)
	_style_button(btn_close, Color("#2a1b24"), Color("#452735"), Color("#fb7185"))

	var columns := HBoxContainer.new()
	columns.add_theme_constant_override("separation", 14)
	columns.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body.add_child(columns)

	var equip_col := VBoxContainer.new()
	equip_col.name = "EquipmentColumn"
	equip_col.custom_minimum_size = Vector2(218, 0)
	equip_col.add_theme_constant_override("separation", 5)
	columns.add_child(equip_col)
	var equip_hdr := Label.new()
	equip_hdr.text = "已穿戴裝備（7 部位）"
	equip_hdr.add_theme_font_size_override("font_size", 15)
	equip_hdr.add_theme_color_override("font_color", Color("#fde047"))
	equip_col.add_child(equip_hdr)

	_equip_slot_boxes.clear()
	_equip_slot_icons.clear()
	_equip_slot_names.clear()
	_equip_slot_badges.clear()
	for slot_key: String in EquipmentInstance.SLOT_ORDER:
		var eq_box := PanelContainer.new()
		eq_box.name = "EquipSlotBox_" + slot_key
		eq_box.custom_minimum_size = Vector2(214, 58)
		_style_panel(eq_box, Color(0.08, 0.11, 0.18, 0.90), Color("#2b394d"), 2, 6, 6, 4)
		equip_col.add_child(eq_box)

		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 8)
		row.mouse_filter = Control.MOUSE_FILTER_IGNORE
		eq_box.add_child(row)

		var ic := TextureRect.new()
		ic.custom_minimum_size = Vector2(36, 36)
		ic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		ic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		ic.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		ic.mouse_filter = Control.MOUSE_FILTER_IGNORE
		row.add_child(ic)

		var nm := Label.new()
		nm.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		nm.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		nm.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		nm.add_theme_font_size_override("font_size", 13)
		nm.mouse_filter = Control.MOUSE_FILTER_IGNORE
		row.add_child(nm)

		var badge := Label.new()
		badge.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		badge.add_theme_font_size_override("font_size", 13)
		badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
		row.add_child(badge)

		var hit_btn := Button.new()
		hit_btn.name = "EquipSlotBtn_" + slot_key
		hit_btn.flat = true
		hit_btn.focus_mode = Control.FOCUS_NONE
		hit_btn.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		var captured_key := slot_key
		hit_btn.pressed.connect(func(): _on_equip_slot_clicked(captured_key))
		hit_btn.mouse_entered.connect(func(): _inspect_equip_slot(captured_key))
		hit_btn.gui_input.connect(func(ev: InputEvent):
			if ev is InputEventMouseButton and ev.button_index == MOUSE_BUTTON_RIGHT and ev.pressed:
				_on_equip_slot_right_clicked(captured_key)
				hit_btn.accept_event()
		)
		eq_box.add_child(hit_btn)

		_equip_slot_boxes[slot_key] = eq_box
		_equip_slot_icons[slot_key] = ic
		_equip_slot_names[slot_key] = nm
		_equip_slot_badges[slot_key] = badge

	var items := VBoxContainer.new()
	items.add_theme_constant_override("separation", 8)
	columns.add_child(items)
	var tabs := HBoxContainer.new()
	tabs.add_theme_constant_override("separation", 6)
	items.add_child(tabs)
	for page in range(Player.BACKPACK_PAGES):
		var tab := BagPageButton.new()
		tab.name = "BagPageBtn_%d" % page
		tab.toggle_mode = true
		tab.focus_mode = Control.FOCUS_NONE
		tab.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		tab.custom_minimum_size.y = 34
		tab.add_theme_font_size_override("font_size", 15)
		_style_button(tab, Color("#172a3a"), Color("#1f3b52"), Color("#334155"))
		var open_style := (tab.get_theme_stylebox("normal") as StyleBoxFlat).duplicate() as StyleBoxFlat
		open_style.bg_color = Color("#0f5c4c")
		open_style.border_color = Color("#5eead4")
		open_style.set_border_width_all(2)
		tab.add_theme_stylebox_override("pressed", open_style)
		tab.add_theme_stylebox_override("hover_pressed", open_style)
		tab.tooltip_text = "點一下切換。拖著道具停在這裡會翻到這一頁，直接放開則放進這一頁的空格。"
		tab.pressed.connect(func(): _set_bag_page(page))
		tab.drag_hovered.connect(func(): _set_bag_page(page))
		tab.item_dropped.connect(_on_item_dropped_on_page.bind(page))
		tabs.add_child(tab)
		_bag_page_btns.append(tab)
	_bag_grid = GridContainer.new()
	_bag_grid.columns = 8
	_bag_grid.add_theme_constant_override("h_separation", 6)
	_bag_grid.add_theme_constant_override("v_separation", 6)
	items.add_child(_bag_grid)
	var hot_label := Label.new()
	hot_label.text = "快捷欄（第 1 欄為武器欄，第 2–8 欄可自由交換）"
	hot_label.add_theme_font_size_override("font_size", 14)
	hot_label.add_theme_color_override("font_color", Color("#cbd5e1"))
	items.add_child(hot_label)
	var hot := HBoxContainer.new()
	hot.add_theme_constant_override("separation", 6)
	items.add_child(hot)
	for i in range(Player.BACKPACK_START + Player.BACKPACK_PAGE_SIZE): # hotbar and one page
		var data := _make_slot_box(i, i < 8, true)
		var grid: Container = hot if i < 8 else _bag_grid
		grid.add_child(data.box)
		_bag_boxes.append(data.box)
		_bag_icons.append(data.icon)
		_bag_counts.append(data.count)

	var detail_col := VBoxContainer.new()
	detail_col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	detail_col.size_flags_vertical = Control.SIZE_EXPAND_FILL
	detail_col.custom_minimum_size = Vector2(265, 0)
	detail_col.add_theme_constant_override("separation", 8)
	columns.add_child(detail_col)

	_equip_tooltip = EquipmentTooltipScript.new()
	_equip_tooltip.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_equip_tooltip.size_flags_vertical = Control.SIZE_EXPAND_FILL
	detail_col.add_child(_equip_tooltip)

	_detail = Label.new()
	_detail.visible = false
	detail_col.add_child(_detail)

	_equip_btn = _action_button(detail_col, "穿戴裝備", _on_equip_or_unequip_pressed)
	_equip_btn.name = "BackpackEquipBtn"
	_style_button(_equip_btn, Color("#1f2e4d"), Color("#2c4470"), Color("#facc15"))
	_use_btn = _action_button(detail_col, "使用消耗品", _on_use_or_appraise_pressed)
	_style_button(_use_btn, Color("#14532d"), Color("#166534"), Color("#4ade80"))
	_move_btn = _action_button(detail_col, "移至快捷欄", func(): player_ref.quick_move_slot(_selected_bag_slot))
	_style_button(_move_btn, Color("#0f2b46"), Color("#164066"), Color("#38bdf8"))
	_lock_btn = _action_button(detail_col, "鎖定", _on_lock_pressed)
	_lock_btn.name = "BackpackLockBtn"
	_style_button(_lock_btn, Color("#3b2f0b"), Color("#574510"), Color("#fbbf24"))
	_drop_btn = _action_button(detail_col, "丟棄整疊", func(): player_ref.drop_slot_item(_selected_bag_slot))
	_style_button(_drop_btn, Color("#451a1a"), Color("#6b2121"), Color("#f87171"))

	var hint := Label.new()
	hint.text = "操作提示：左鍵選取或拖曳交換，拖到上方頁碼可搬到其他頁；右鍵點擊裝備可快速穿戴／卸下，點擊消耗品直接使用。標有「？」的裝備尚未鑑定。"
	hint.add_theme_font_size_override("font_size", 13)
	hint.add_theme_color_override("font_color", Color("#94a3b8"))
	body.add_child(hint)

func _build_job_panel(root: Control) -> void:
	_job_panel = _new_panel(root, Vector2(540, 320))
	var body := VBoxContainer.new()
	body.add_theme_constant_override("separation", 10)
	_job_panel.add_child(body)
	var heading := HBoxContainer.new()
	body.add_child(heading)
	_job_status = Label.new()
	_job_status.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_job_status.add_theme_font_size_override("font_size", 22)
	_job_status.add_theme_color_override("font_color", Color("#fde047"))
	heading.add_child(_job_status)
	var close_btn := _action_button(heading, "關閉 (Esc)", close_panels)
	_style_button(close_btn, Color("#2a1b24"), Color("#452735"), Color("#fb7185"))
	_job_progress = ProgressBar.new()
	_job_progress.max_value = 10
	_job_progress.custom_minimum_size.y = 14
	_job_progress.show_percentage = false
	var jp_fill := StyleBoxFlat.new()
	jp_fill.bg_color = Color("#facc15")
	jp_fill.set_corner_radius_all(4)
	var jp_bg := StyleBoxFlat.new()
	jp_bg.bg_color = Color("#1e293b")
	jp_bg.set_corner_radius_all(4)
	_job_progress.add_theme_stylebox_override("fill", jp_fill)
	_job_progress.add_theme_stylebox_override("background", jp_bg)
	body.add_child(_job_progress)
	var cards := GridContainer.new()
	cards.columns = 3
	cards.add_theme_constant_override("h_separation", 12)
	cards.add_theme_constant_override("v_separation", 12)
	cards.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body.add_child(cards)
	for id: String in ItemDB.ADVANCED_JOBS:
		var spec: Dictionary = ItemDB.CLASS_SPECS[id]
		var accent := Color(str(spec.get("accent", "#38bdf8")))
		var card_panel := PanelContainer.new()
		card_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		card_panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
		_style_panel(card_panel, Color(0.07, 0.11, 0.18, 0.95), accent, 2, 8, 12, 10)
		cards.add_child(card_panel)
		var card := VBoxContainer.new()
		card.add_theme_constant_override("separation", 6)
		card_panel.add_child(card)
		var images := HBoxContainer.new()
		images.add_theme_constant_override("separation", 10)
		images.alignment = BoxContainer.ALIGNMENT_CENTER
		card.add_child(images)
		for texture: Texture2D in [PixelArt.get_character_portrait(id), PixelArt.get_tex(str(ItemDB.get_item(spec.default_weapon).icon))]:
			var icon := TextureRect.new()
			icon.texture = texture
			icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
			icon.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
			icon.custom_minimum_size = Vector2(54, 54)
			images.add_child(icon)
		var stats := Label.new()
		stats.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		stats.size_flags_vertical = Control.SIZE_EXPAND_FILL
		stats.add_theme_font_size_override("font_size", 13)
		var vmeta := Registry.village_for_job(id)
		var vhint := "轉職地點：%s" % str(vmeta.get("village_name", "")) if not vmeta.is_empty() else ""
		stats.text = "%s（%s）\n武器：%s\n生命 +%d　攻擊 +%d　暴擊 %d%%\n%s" % [
			spec.name, str(spec.get("title", "")), str(spec.get("weapon_category", ItemDB.get_item_name(spec.default_weapon))),
			spec.hp_bonus, spec.atk_bonus, roundi(float(spec.crit_chance) * 100), vhint
		]
		card.add_child(stats)
		var act_btn := _action_button(card, "前往教官轉職", func():
			show_toast("請前往對應職業村莊與教官對話進行轉職。")
		)
		act_btn.disabled = true
		act_btn.add_theme_font_size_override("font_size", 14)
		_style_button(act_btn, Color("#1e293b"), Color("#334155"), accent)
		_job_actions[id] = act_btn

func _on_progression_changed(_level: int, _exp: int, _next: int, _gold: int) -> void:
	_refresh_progress()

func _on_item_picked_up(_id: String, _amount: int, in_bag: bool) -> void:
	if in_bag:
		if _pickup_flash:
			_pickup_flash.kill()
		_bag_button.modulate = Color("#80f5cb")
		_pickup_flash = create_tween()
		_pickup_flash.tween_property(_bag_button, "modulate", Color.WHITE, 0.65)

func _refresh_progress() -> void:
	var lv: int = player_ref.level
	var needed: int = player_ref.get_exp_to_next()
	var max_lv: int = player_ref.get_max_level() if player_ref.has_method("get_max_level") else int(player_ref.MAX_LEVEL)
	var maxed: bool = lv >= max_lv
	_exp_bar.max_value = maxi(1, needed)
	_exp_bar.value = _exp_bar.max_value if maxed else player_ref.exp
	_exp_lbl.text = ("EXP MAX" if maxed else "EXP %d / %d" % [player_ref.exp, needed]) + "　金幣 %d" % player_ref.gold
	var available: bool = player_ref.can_advance_job()
	var beginner: bool = player_ref.job_id == "novice"
	if _job_button != null:
		_job_button.modulate = Color("#ffe095") if available else Color.WHITE
		_job_button.text = "★ 可轉職 (J)" if available else ("轉職 (J)　尚差 %d 級" % (10-lv) if beginner else "職業資訊 (J)")
	_refresh_character_info()
	_update_stat_button()
	var bag_used: int = player_ref.get_backpack_used_count()
	var bag_cap: int = player_ref.get_backpack_capacity()
	_bag_title.text = "角色背包　%d / %d" % [bag_used, bag_cap]
	_bag_button.text = "背包 (%s)　%d/%d" % [InputCfg.get_action_key_label("toggle_backpack"), bag_used, bag_cap]
	_job_status.text = "%s　Lv.%d ／ 轉職門檻 Lv.10" % [player_ref.get_character_display_name(), lv]
	_job_progress.value = mini(lv, 10)
	for id in _job_actions:
		var btn: Button = _job_actions[id]
		btn.disabled = true
		btn.text = "目前職業" if player_ref.job_id == id else "請找對應教官"
	if _shop_panel and _shop_panel.visible:
		_refresh_shop()
	if _stash_panel and _stash_panel.visible:
		refresh_stash_panel()
	if _stat_panel and _stat_panel.visible:
		refresh_stat_panel()

func _build_shop_panel(root: Control) -> void:
	_shop_panel = _new_panel(root, Vector2(620, 350))
	_style_panel(_shop_panel, Color(0.07, 0.10, 0.16, 0.96), Color("#f59e0b"), 2, 10, 18, 16)
	var body := VBoxContainer.new()
	body.add_theme_constant_override("separation", 10)
	_shop_panel.add_child(body)

	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 12)
	body.add_child(head)
	var title := Label.new()
	title.text = "補給商人 — 冒險補給站"
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title.add_theme_font_size_override("font_size", 22)
	title.add_theme_color_override("font_color", Color("#fde047"))
	head.add_child(title)
	_shop_gold_lbl = Label.new()
	_shop_gold_lbl.text = "持有金幣：0 G"
	_shop_gold_lbl.add_theme_font_size_override("font_size", 18)
	_shop_gold_lbl.add_theme_color_override("font_color", Color("#facc15"))
	head.add_child(_shop_gold_lbl)
	var btn_stash := _action_button(head, "共用倉庫", open_stash_panel)
	btn_stash.name = "ShopStashBtn"
	_style_button(btn_stash, Color("#0f2b46"), Color("#164066"), Color("#38bdf8"))
	_shop_bag_btn = _action_button(head, "背包 (%s)" % InputCfg.get_action_key_label("toggle_backpack"), func(): _set_panel(_backpack_panel))
	_style_button(_shop_bag_btn, Color("#172a3a"), Color("#1f3b52"), Color("#38d9a9"))
	var btn_close := _action_button(head, "關閉 (Esc)", close_panels)
	_style_button(btn_close, Color("#2a1b24"), Color("#452735"), Color("#fb7185"))

	var cols := HBoxContainer.new()
	cols.add_theme_constant_override("separation", 16)
	cols.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body.add_child(cols)

	# Left column: Merchant Stock (Buy)
	var buy_col := VBoxContainer.new()
	buy_col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	buy_col.size_flags_vertical = Control.SIZE_EXPAND_FILL
	buy_col.add_theme_constant_override("separation", 6)
	cols.add_child(buy_col)
	var buy_hdr := Label.new()
	buy_hdr.text = "購買補給與裝備"
	buy_hdr.add_theme_font_size_override("font_size", 16)
	buy_hdr.add_theme_color_override("font_color", Color("#5eead4"))
	buy_col.add_child(buy_hdr)
	var buy_scroll := ScrollContainer.new()
	buy_scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	buy_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	buy_col.add_child(buy_scroll)
	var buy_list := VBoxContainer.new()
	buy_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	buy_list.add_theme_constant_override("separation", 6)
	buy_scroll.add_child(buy_list)

	for offer: Dictionary in ItemDB.get_shop_stock():
		var item_id: String = str(offer["id"])
		var amount: int = int(offer["amount"])
		var price: int = int(offer["price"])
		var info := ItemDB.get_item(item_id)
		var row := PanelContainer.new()
		_style_panel(row, Color(0.10, 0.14, 0.22, 0.94), Color("#334155"), 1, 6, 8, 6)
		buy_list.add_child(row)
		var hb := HBoxContainer.new()
		hb.add_theme_constant_override("separation", 10)
		row.add_child(hb)
		var ic := TextureRect.new()
		ic.texture = PixelArt.get_tex(str(info.get("icon", "item_berry")))
		ic.custom_minimum_size = Vector2(36, 36)
		ic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		ic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		ic.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		hb.add_child(ic)
		var vb := VBoxContainer.new()
		vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		hb.add_child(vb)
		var nm := Label.new()
		var qty_txt := " ×%d" % amount if amount > 1 else ""
		nm.text = "[%s] %s%s" % [str(offer.get("tag", "商品")), str(info.get("name", item_id)), qty_txt]
		nm.add_theme_font_size_override("font_size", 15)
		vb.add_child(nm)
		var desc := Label.new()
		desc.text = str(info.get("desc", ""))
		desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		desc.add_theme_font_size_override("font_size", 12)
		desc.add_theme_color_override("font_color", Color("#94a3b8"))
		vb.add_child(desc)
		var buy_btn := _action_button(hb, "%d G" % price, func():
			if player_ref.buy_shop_item(item_id, amount, price):
				_refresh_shop()
		)
		buy_btn.custom_minimum_size = Vector2(82, 34)
		buy_btn.add_theme_font_size_override("font_size", 14)
		_style_button(buy_btn, Color("#14532d"), Color("#166534"), Color("#4ade80"))
		_shop_buy_rows.append({"offer": offer, "btn": buy_btn})

	# Right column: what the player can sell, one by one or in bulk (SHOP-001)
	_shop_sell = ShopSellPanel.new()
	cols.add_child(_shop_sell)

func _refresh_shop() -> void:
	if not is_instance_valid(player_ref) or _shop_gold_lbl == null:
		return
	var bag_used: int = player_ref.get_backpack_used_count()
	var bag_cap: int = player_ref.get_backpack_capacity()
	_shop_gold_lbl.text = "持有金幣：%d G　｜　背包：%d / %d" % [player_ref.gold, bag_used, bag_cap]

	for entry: Dictionary in _shop_buy_rows:
		var offer: Dictionary = entry["offer"]
		var btn: Button = entry["btn"]
		var price: int = int(offer["price"])
		var can_buy: bool = player_ref.gold >= price and player_ref.can_pickup_item(str(offer["id"]), int(offer["amount"]))
		btn.disabled = not can_buy
		btn.text = "%d G" % price

	_shop_sell.setup(player_ref)
	_shop_sell.refresh()

func _on_equip_slot_clicked(slot_key: String) -> void:
	_selected_bag_slot = -1
	_inspected_slot = -1
	_selected_equip_slot = "" if _selected_equip_slot == slot_key else slot_key
	_inspected_equip_slot = slot_key
	_refresh_all()

func _on_equip_slot_right_clicked(slot_key: String) -> void:
	if not is_instance_valid(player_ref) or not player_ref.has_method("unequip_slot"):
		return
	var res: Dictionary = player_ref.unequip_slot(slot_key)
	if bool(res.get("ok", false)):
		_selected_equip_slot = ""
		_inspected_equip_slot = ""
		_refresh_all()

func _inspect_equip_slot(slot_key: String) -> void:
	_inspected_equip_slot = slot_key
	_inspected_slot = -1
	_refresh_details()

func _on_equip_or_unequip_pressed() -> void:
	if not is_instance_valid(player_ref):
		return
	if not _selected_equip_slot.is_empty():
		var un_res: Dictionary = player_ref.unequip_slot(_selected_equip_slot)
		if bool(un_res.get("ok", false)):
			_selected_equip_slot = ""
			_inspected_equip_slot = ""
			_refresh_all()
		return
	if _selected_bag_slot > 0 and _selected_bag_slot < player_ref.slots.size():
		var eq_res: Dictionary = player_ref.equip_from_inventory(_selected_bag_slot)
		if bool(eq_res.get("ok", false)):
			_selected_bag_slot = -1
			_inspected_slot = -1
			_refresh_all()

## The green button: drinks a consumable, or appraises when the chosen item needs it.
func _on_use_or_appraise_pressed() -> void:
	if not is_instance_valid(player_ref):
		return
	var where := "equipped" if not _selected_equip_slot.is_empty() else "bag"
	var key: Variant = _selected_equip_slot if where == "equipped" else _selected_bag_slot
	var item: Dictionary = player_ref.get_forge_item(where, key)
	if not Appraisal.needs_appraisal(item):
		player_ref.use_slot_item(_selected_bag_slot)
		return
	player_ref.appraise_equipment(where, key, str(item.get("instance_id", "")))
	_refresh_all()

## Label and state of that button for the item in the details box.
func _refresh_use_button(item: Dictionary, selected: bool) -> void:
	if Appraisal.needs_appraisal(item):
		var owned: int = player_ref.get_item_count(Appraisal.ITEM_ID)
		_use_btn.text = "鑑定（放大鏡 1 / 持有 %d）" % owned if owned > 0 else "鑑定（缺少放大鏡）"
		_use_btn.disabled = not selected or owned < 1
		return
	_use_btn.text = "使用消耗品"
	_use_btn.disabled = not selected or not _is_consumable(item)

func _on_slot_clicked(index: int) -> void:
	_selected_equip_slot = ""
	_inspected_equip_slot = ""
	if index == 0:
		if _selected_bag_slot > 0:
			show_toast("第 1 欄為職業武器欄，無法移動或替換！")
		_selected_bag_slot = -1
		_inspected_slot = 0
		_refresh_all()
		return
	if _selected_bag_slot > 0 and _selected_bag_slot != index:
		player_ref.swap_or_merge_slots(_selected_bag_slot, index)
		_selected_bag_slot = -1
	elif _selected_bag_slot == index:
		_selected_bag_slot = -1
	elif not player_ref.slots[index].is_empty():
		_selected_bag_slot = index
	else:
		_selected_bag_slot = -1
	_inspected_slot = index
	_refresh_all()

## Slot shown by a box of the backpack window: 0-7 are the hotbar, the rest show the open page.
func _bag_slot_at(box_idx: int) -> int:
	if box_idx < Player.BACKPACK_START:
		return box_idx
	return box_idx + _bag_page * Player.BACKPACK_PAGE_SIZE

func _set_bag_page(page: int) -> void:
	_bag_page = clampi(page, 0, Player.BACKPACK_PAGES - 1)
	_refresh_all()

func _on_item_dropped_on_page(source: int, page: int) -> void:
	_selected_bag_slot = -1
	if player_ref.move_slot_to_page(source, page):
		_bag_page = page
	_refresh_all()

func _on_lock_pressed() -> void:
	var where := "equipped" if not _selected_equip_slot.is_empty() else "bag"
	var key: Variant = _selected_equip_slot if where == "equipped" else _selected_bag_slot
	var item: Dictionary = player_ref.get_forge_item(where, key)
	if not item.is_empty():
		player_ref.set_equipment_locked(where, key, str(item.get("instance_id", "")), not bool(item.get("locked", false)))

func _refresh_lock_button(item: Dictionary, selected: bool) -> void:
	_lock_btn.disabled = not selected or not EquipmentInstance.is_equipment_entry(item)
	_lock_btn.text = "解除鎖定" if bool(item.get("locked", false)) else "鎖定（不會被賣出或分解）"

func _on_slot_dropped(source: int, target: int) -> void:
	player_ref.swap_or_merge_slots(source, target)
	_selected_bag_slot = -1
	_selected_equip_slot = ""
	_inspected_slot = target
	_refresh_all()

func _quick_action(index: int) -> void:
	var slot: Dictionary = player_ref.slots[index]
	if index == 0 or slot.is_empty():
		return
	if EquipmentInstance.is_equipment_entry(slot):
		player_ref.equip_from_inventory(index)
		_selected_bag_slot = -1
		_refresh_all()
		return
	if index >= 8 and _is_consumable(slot):
		player_ref.use_slot_item(index)
	else:
		player_ref.quick_move_slot(index)

func _is_consumable(slot: Dictionary) -> bool:
	var item := ItemDB.get_item(str(slot.get("id", "")))
	return item.get("category", "") == "consumable" or int(item.get("heal", 0)) > 0

func _inspect_slot(index: int) -> void:
	_inspected_slot = index
	_inspected_equip_slot = ""
	_refresh_details()

func _refresh_details() -> void:
	if not is_instance_valid(player_ref) or _equip_tooltip == null:
		return
	var jid: String = str(player_ref.job_id) if "job_id" in player_ref else "novice"
	var jtier: int = int(player_ref.job_tier) if "job_tier" in player_ref else 0
	var active_equip_key := _selected_equip_slot if not _selected_equip_slot.is_empty() else _inspected_equip_slot
	if not active_equip_key.is_empty() and _selected_bag_slot < 0:
		var equipped: Dictionary = player_ref.get_equipped_item(active_equip_key) if player_ref.has_method("get_equipped_item") else {}
		var has_equipped := not equipped.is_empty()
		_equip_btn.text = "卸下裝備"
		_equip_btn.disabled = _selected_equip_slot.is_empty() or not has_equipped
		_refresh_use_button(equipped, not _selected_equip_slot.is_empty())
		_refresh_lock_button(equipped, not _selected_equip_slot.is_empty())
		_move_btn.disabled = true
		_drop_btn.disabled = true
		if has_equipped:
			_equip_tooltip.show_entry(equipped, jid, jtier, reduced_ancient_vfx, _ancient_anim_time)
			if _equip_tooltip.is_showing_ancient():
				_has_visible_ancient = true
		else:
			_equip_tooltip.show_empty("%s槽位目前尚未穿戴裝備。" % EquipmentInstance.get_slot_label(active_equip_key))
		_detail.text = _equip_tooltip.get_rendered_text()
		return

	var idx := _selected_bag_slot if _selected_bag_slot >= 0 else _inspected_slot
	var slot: Dictionary = (_get_slot0_display_entry() if idx == 0 else player_ref.slots[idx]) if idx >= 0 else {}
	var can_act := _selected_bag_slot > 0 and not slot.is_empty()
	var is_eq := can_act and EquipmentInstance.is_equipment_entry(slot)
	_equip_btn.text = "穿戴裝備"
	_equip_btn.disabled = not is_eq
	_refresh_use_button(slot, can_act)
	_refresh_lock_button(slot, can_act)
	_move_btn.disabled = not can_act
	_drop_btn.disabled = not can_act
	_move_btn.text = "移回背包" if idx >= 0 and idx < 8 else "移至快捷欄"
	if slot.is_empty():
		var msg := "背包目前是空的！擊敗怪物或開啟寶箱來收集戰利品吧。" if player_ref.get_backpack_used_count() == 0 else "選取物品或裝備槽位查看詳情。"
		_equip_tooltip.show_empty(msg)
		_detail.text = _equip_tooltip.get_rendered_text()
		return
	_equip_tooltip.show_entry(slot, jid, jtier, reduced_ancient_vfx, _ancient_anim_time)
	if _equip_tooltip.is_showing_ancient():
		_has_visible_ancient = true
	_detail.text = _equip_tooltip.get_rendered_text()
