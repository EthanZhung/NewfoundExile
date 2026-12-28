class_name StatPanel
extends PanelContainer

signal allocate_requested(stat_key: String, points: int)
signal close_requested

const ALLOC_ROWS := [
	{"key": "max_hp", "label": "最大 HP"},
	{"key": "attack", "label": "攻擊力"},
	{"key": "defense", "label": "防禦力"},
	{"key": "hit", "label": "命中值"},
	{"key": "evasion", "label": "迴避值"},
]

const COMBAT_ROWS := [
	{"key": "crit_rate", "label": "暴擊率"},
	{"key": "crit_damage", "label": "暴擊傷害"},
	{"key": "crit_resist", "label": "暴擊抵抗"},
	{"key": "lifesteal", "label": "傷害吸血"},
	{"key": "element_resists", "label": "火／冰／電／毒抗性"},
	{"key": "move_speed", "label": "移動速度"},
	{"key": "gold_drop_rate", "label": "金幣掉落率"},
	{"key": "item_drop_rate", "label": "物品掉落率"},
]

var _summary_lbl: Label
var _close_btn: Button
var _points_banner: PanelContainer
var _points_lbl: Label
var _alloc_value_labels: Dictionary = {}
var _alloc_count_labels: Dictionary = {}
var _level_bonus_labels: Dictionary = {}
var _alloc_buttons: Dictionary = {}
var _combat_value_labels: Dictionary = {}
var _last_snapshot: Dictionary = {}

func _init() -> void:
	name = "StatPanel"
	_build_ui()

func _build_ui() -> void:
	_style_panel(self, Color(0.06, 0.09, 0.15, 0.96), Color("#38bdf8"), 2, 10, 18, 14)

	var body := VBoxContainer.new()
	body.add_theme_constant_override("separation", 10)
	add_child(body)

	var header := HBoxContainer.new()
	header.add_theme_constant_override("separation", 10)
	body.add_child(header)

	var title_box := VBoxContainer.new()
	title_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title_box.add_theme_constant_override("separation", 2)
	header.add_child(title_box)

	var title := Label.new()
	title.text = "角色能力值"
	title.add_theme_font_size_override("font_size", 22)
	title.add_theme_color_override("font_color", Color("#5eead4"))
	title_box.add_child(title)

	_summary_lbl = Label.new()
	_summary_lbl.name = "StatSummaryLabel"
	_summary_lbl.text = "Lv.1 / 150"
	_summary_lbl.add_theme_font_size_override("font_size", 13)
	_summary_lbl.add_theme_color_override("font_color", Color("#cbd5e1"))
	title_box.add_child(_summary_lbl)

	_close_btn = Button.new()
	_close_btn.name = "StatCloseBtn"
	_close_btn.text = "關閉 (S / Esc)"
	_close_btn.focus_mode = Control.FOCUS_NONE
	_close_btn.custom_minimum_size = Vector2(124, 34)
	_close_btn.add_theme_font_size_override("font_size", 14)
	_style_button(_close_btn, Color("#2a1b24"), Color("#452735"), Color("#fb7185"))
	_close_btn.pressed.connect(func(): close_requested.emit())
	header.add_child(_close_btn)

	_points_banner = PanelContainer.new()
	_style_panel(_points_banner, Color(0.11, 0.16, 0.25, 0.96), Color("#475569"), 1, 6, 12, 6)
	body.add_child(_points_banner)

	_points_lbl = Label.new()
	_points_lbl.name = "UnspentPointsLabel"
	_points_lbl.text = "剩餘自由能力點數：0"
	_points_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_points_lbl.add_theme_font_size_override("font_size", 16)
	_points_lbl.add_theme_color_override("font_color", Color("#fde047"))
	_points_banner.add_child(_points_lbl)

	var sec1_hdr := Label.new()
	sec1_hdr.text = "基礎能力配點"
	sec1_hdr.add_theme_font_size_override("font_size", 15)
	sec1_hdr.add_theme_color_override("font_color", Color("#7dd3fc"))
	body.add_child(sec1_hdr)

	var alloc_list := VBoxContainer.new()
	alloc_list.add_theme_constant_override("separation", 5)
	body.add_child(alloc_list)

	for spec: Dictionary in ALLOC_ROWS:
		var stat_key: String = str(spec["key"])
		var row_card := PanelContainer.new()
		_style_panel(row_card, Color(0.09, 0.13, 0.21, 0.94), Color("#334155"), 1, 6, 10, 5)
		alloc_list.add_child(row_card)

		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 8)
		row_card.add_child(row)

		var name_lbl := Label.new()
		name_lbl.text = "%s (+%d)" % [str(spec["label"]), _point_gain(stat_key)]
		name_lbl.custom_minimum_size = Vector2(148, 0)
		name_lbl.add_theme_font_size_override("font_size", 14)
		name_lbl.add_theme_color_override("font_color", Color("#e2e8f0"))
		row.add_child(name_lbl)

		var val_lbl := Label.new()
		val_lbl.name = "StatValue_" + stat_key
		val_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		val_lbl.add_theme_font_size_override("font_size", 15)
		val_lbl.add_theme_color_override("font_color", Color("#f8fafc"))
		row.add_child(val_lbl)
		_alloc_value_labels[stat_key] = val_lbl

		var lv_lbl := Label.new()
		lv_lbl.name = "StatLevelBonus_" + stat_key
		lv_lbl.custom_minimum_size = Vector2(84, 0)
		lv_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		lv_lbl.tooltip_text = "角色隨等級自動提升的數值，各職業不同，不需要配點。"
		lv_lbl.mouse_filter = Control.MOUSE_FILTER_PASS
		lv_lbl.add_theme_font_size_override("font_size", 13)
		lv_lbl.add_theme_color_override("font_color", Color("#7dd3fc"))
		row.add_child(lv_lbl)
		_level_bonus_labels[stat_key] = lv_lbl

		var cnt_lbl := Label.new()
		cnt_lbl.name = "StatAlloc_" + stat_key
		cnt_lbl.custom_minimum_size = Vector2(72, 0)
		cnt_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		cnt_lbl.add_theme_font_size_override("font_size", 13)
		cnt_lbl.add_theme_color_override("font_color", Color("#94a3b8"))
		row.add_child(cnt_lbl)
		_alloc_count_labels[stat_key] = cnt_lbl

		var btn1 := _make_alloc_btn(stat_key, 1)
		var btn5 := _make_alloc_btn(stat_key, 5)
		row.add_child(btn1)
		row.add_child(btn5)
		_alloc_buttons[stat_key] = {"1": btn1, "5": btn5}

	var sec2_hdr := Label.new()
	sec2_hdr.text = "戰鬥與掉落屬性"
	sec2_hdr.add_theme_font_size_override("font_size", 15)
	sec2_hdr.add_theme_color_override("font_color", Color("#7dd3fc"))
	body.add_child(sec2_hdr)

	var combat_card := PanelContainer.new()
	combat_card.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_style_panel(combat_card, Color(0.08, 0.12, 0.19, 0.94), Color("#334155"), 1, 6, 10, 8)
	body.add_child(combat_card)

	var grid := GridContainer.new()
	grid.columns = 2
	grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	grid.add_theme_constant_override("h_separation", 14)
	grid.add_theme_constant_override("v_separation", 6)
	combat_card.add_child(grid)

	for cspec: Dictionary in COMBAT_ROWS:
		var ckey: String = str(cspec["key"])
		var cell := HBoxContainer.new()
		cell.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		cell.add_theme_constant_override("separation", 6)
		grid.add_child(cell)

		var lbl := Label.new()
		lbl.text = str(cspec["label"])
		lbl.add_theme_font_size_override("font_size", 13)
		lbl.add_theme_color_override("font_color", Color("#94a3b8"))
		cell.add_child(lbl)

		var val := Label.new()
		val.name = "CombatValue_" + ckey
		val.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		val.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		val.add_theme_font_size_override("font_size", 13)
		val.add_theme_color_override("font_color", Color("#f8fafc"))
		cell.add_child(val)
		_combat_value_labels[ckey] = val

## What one free point adds, from combat_config `stat_point_gains`.
func _point_gain(stat_key: String) -> int:
	var cfg: Dictionary = GameConfig.get_section("combat")
	return int((cfg.get("stat_point_gains", {}) as Dictionary).get(stat_key, StatCalculator.DEFAULT_STAT_POINT_GAINS[stat_key]))

func _make_alloc_btn(stat_key: String, pts: int) -> Button:
	var btn := Button.new()
	btn.name = "AllocBtn_%s_%d" % [stat_key, pts]
	btn.text = "+%d" % pts
	btn.focus_mode = Control.FOCUS_NONE
	btn.custom_minimum_size = Vector2(46, 28)
	btn.add_theme_font_size_override("font_size", 13)
	_style_button(btn, Color("#14532d"), Color("#166534"), Color("#4ade80"))
	btn.pressed.connect(func(): allocate_requested.emit(stat_key, pts))
	return btn

func get_allocate_button(stat_key: String, points: int = 1) -> Button:
	var pair: Variant = _alloc_buttons.get(stat_key, null)
	if pair is Dictionary:
		var btn: Variant = (pair as Dictionary).get(str(points), null)
		if btn is Button:
			return btn as Button
	return null

func set_close_key_label(key_label: String) -> void:
	if _close_btn != null:
		_close_btn.text = "關閉 (%s / Esc)" % key_label

func refresh_view(player_title: String, level: int, max_level: int, hp: int, stats: Dictionary, unspent_points: int, allocated: Dictionary) -> void:
	var lv_text := "Lv.%d (MAX)" % level if level >= max_level else "Lv.%d / %d" % [level, max_level]
	_summary_lbl.text = "%s　｜　%s" % [player_title, lv_text]

	_points_lbl.text = "剩餘自由能力點數：%d" % unspent_points
	if unspent_points > 0:
		_style_panel(_points_banner, Color(0.18, 0.16, 0.08, 0.96), Color("#facc15"), 1, 6, 12, 6)
		_points_lbl.add_theme_color_override("font_color", Color("#fde047"))
	else:
		_style_panel(_points_banner, Color(0.10, 0.13, 0.20, 0.94), Color("#334155"), 1, 6, 12, 6)
		_points_lbl.add_theme_color_override("font_color", Color("#94a3b8"))

	var max_hp_val := int(stats.get("max_hp", 100))
	var atk_val := int(stats.get("attack", 12))
	var def_val := int(stats.get("defense", 9))
	var hit_val := int(stats.get("hit", 10))
	var eva_val := int(stats.get("evasion", 10))

	(_alloc_value_labels["max_hp"] as Label).text = "%d / %d" % [hp, max_hp_val]
	(_alloc_value_labels["attack"] as Label).text = str(atk_val)
	(_alloc_value_labels["defense"] as Label).text = str(def_val)
	(_alloc_value_labels["hit"] as Label).text = str(hit_val)
	(_alloc_value_labels["evasion"] as Label).text = str(eva_val)

	var level_bonus: Dictionary = stats.get("level_bonus", {})
	for spec: Dictionary in ALLOC_ROWS:
		var key: String = str(spec["key"])
		(_level_bonus_labels[key] as Label).text = "等級 +%d" % int(level_bonus.get(key, 0))
		var alloc_cnt := int(allocated.get(key, 0))
		(_alloc_count_labels[key] as Label).text = "已配 +%d" % alloc_cnt
		var btns: Dictionary = _alloc_buttons[key]
		(btns["1"] as Button).disabled = unspent_points < 1
		(btns["5"] as Button).disabled = unspent_points < 5

	var crit_rate := float(stats.get("crit_rate", 0.01))
	var crit_dmg := float(stats.get("crit_damage", 0.01))
	var crit_mult := float(stats.get("crit_multiplier", 1.5 + crit_dmg))
	var crit_res := float(stats.get("crit_resist", 0.01))
	var lifesteal := float(stats.get("lifesteal", 0.0))
	var fire_r := float(stats.get("fire_resist", 0.0))
	var ice_r := float(stats.get("ice_resist", 0.0))
	var light_r := float(stats.get("lightning_resist", 0.0))
	var poison_r := float(stats.get("poison_resist", 0.0))
	var move_spd := float(stats.get("move_speed", 100.0))
	var move_mult := float(stats.get("move_speed_mult", 1.0))
	var gold_rate := float(stats.get("gold_drop_rate", 1.0))
	var item_rate := float(stats.get("item_drop_rate", 1.0))

	(_combat_value_labels["crit_rate"] as Label).text = "%.1f%%" % (crit_rate * 100.0)
	(_combat_value_labels["crit_damage"] as Label).text = "+%.1f%% (×%.2f)" % [crit_dmg * 100.0, crit_mult]
	(_combat_value_labels["crit_resist"] as Label).text = "%.1f%%" % (crit_res * 100.0)
	(_combat_value_labels["lifesteal"] as Label).text = "%.1f%%" % (lifesteal * 100.0)
	(_combat_value_labels["element_resists"] as Label).text = "火%d%% 冰%d%% 電%d%% 毒%d%%" % [
		roundi(fire_r * 100.0), roundi(ice_r * 100.0), roundi(light_r * 100.0), roundi(poison_r * 100.0)
	]
	(_combat_value_labels["move_speed"] as Label).text = "%d (%d%% / 上限160%%)" % [roundi(move_spd), roundi(move_mult * 100.0)]
	(_combat_value_labels["gold_drop_rate"] as Label).text = "%.1f%%" % (gold_rate * 100.0)
	(_combat_value_labels["item_drop_rate"] as Label).text = "%.1f%%" % (item_rate * 100.0)

	_last_snapshot = {
		"title": player_title,
		"summary_text": _summary_lbl.text,
		"points_text": _points_lbl.text,
		"level": level,
		"max_level": max_level,
		"hp": hp,
		"unspent_points": unspent_points,
		"allocated": allocated.duplicate(),
		"level_bonus": level_bonus.duplicate(),
		"max_hp": max_hp_val,
		"attack": atk_val,
		"defense": def_val,
		"hit": hit_val,
		"evasion": eva_val,
		"crit_rate": crit_rate,
		"crit_damage": crit_dmg,
		"crit_multiplier": crit_mult,
		"crit_resist": crit_res,
		"lifesteal": lifesteal,
		"fire_resist": fire_r,
		"ice_resist": ice_r,
		"lightning_resist": light_r,
		"poison_resist": poison_r,
		"move_speed": move_spd,
		"move_speed_mult": move_mult,
		"gold_drop_rate": gold_rate,
		"item_drop_rate": item_rate,
		"labels": {
			"max_hp": (_alloc_value_labels["max_hp"] as Label).text,
			"attack": (_alloc_value_labels["attack"] as Label).text,
			"defense": (_alloc_value_labels["defense"] as Label).text,
			"hit": (_alloc_value_labels["hit"] as Label).text,
			"evasion": (_alloc_value_labels["evasion"] as Label).text,
			"crit_rate": (_combat_value_labels["crit_rate"] as Label).text,
			"crit_damage": (_combat_value_labels["crit_damage"] as Label).text,
			"crit_resist": (_combat_value_labels["crit_resist"] as Label).text,
			"lifesteal": (_combat_value_labels["lifesteal"] as Label).text,
			"element_resists": (_combat_value_labels["element_resists"] as Label).text,
			"move_speed": (_combat_value_labels["move_speed"] as Label).text,
			"gold_drop_rate": (_combat_value_labels["gold_drop_rate"] as Label).text,
			"item_drop_rate": (_combat_value_labels["item_drop_rate"] as Label).text,
		},
	}

func get_displayed_values() -> Dictionary:
	return _last_snapshot.duplicate(true)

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
	normal.content_margin_left = 6
	normal.content_margin_right = 6
	normal.content_margin_top = 3
	normal.content_margin_bottom = 3
	btn.add_theme_stylebox_override("normal", normal)

	var hover := normal.duplicate() as StyleBoxFlat
	hover.bg_color = hover_col
	btn.add_theme_stylebox_override("hover", hover)

	var pressed := normal.duplicate() as StyleBoxFlat
	pressed.bg_color = bg_col.darkened(0.2)
	btn.add_theme_stylebox_override("pressed", pressed)

	var disabled_sb := normal.duplicate() as StyleBoxFlat
	disabled_sb.bg_color = Color(0.11, 0.14, 0.20, 0.7)
	disabled_sb.border_color = Color("#334155")
	btn.add_theme_stylebox_override("disabled", disabled_sb)

	btn.add_theme_color_override("font_color", Color("#f8fafc"))
	btn.add_theme_color_override("font_disabled_color", Color("#64748b"))
