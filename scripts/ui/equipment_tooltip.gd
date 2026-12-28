class_name EquipmentTooltip
extends PanelContainer

const _EquipmentInstance = preload("res://scripts/equipment/equipment_instance.gd")
const _JobSystem = preload("res://scripts/core/job_system.gd")
const _ItemDB = preload("res://scripts/item_db.gd")
const _Appraisal = preload("res://scripts/equipment/appraisal.gd")

const STAT_LABELS: Dictionary = {
	"attack": "攻擊力",
	"max_hp": "最大 HP",
	"defense": "防禦力",
	"hit": "命中值",
	"evasion": "迴避值",
}

var _header_lbl: Label
var _meta_lbl: Label
var _compat_lbl: Label
var _stats_lbl: Label
var _affix_lbl: Label
var _desc_lbl: Label
var _showing_ancient: bool = false
var _border_color: Color = Color("#334155")
var _panel_style: StyleBoxFlat

func _init() -> void:
	name = "EquipmentTooltip"
	_build_ui()

func _build_ui() -> void:
	_panel_style = StyleBoxFlat.new()
	_panel_style.bg_color = Color(0.06, 0.09, 0.15, 0.96)
	_panel_style.border_color = _border_color
	_panel_style.set_border_width_all(2)
	_panel_style.set_corner_radius_all(8)
	_panel_style.content_margin_left = 12
	_panel_style.content_margin_right = 12
	_panel_style.content_margin_top = 10
	_panel_style.content_margin_bottom = 10
	add_theme_stylebox_override("panel", _panel_style)
	var body := VBoxContainer.new()
	body.add_theme_constant_override("separation", 6)
	add_child(body)

	_header_lbl = Label.new()
	_header_lbl.name = "TooltipHeader"
	_header_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_header_lbl.add_theme_font_size_override("font_size", 16)
	_header_lbl.add_theme_color_override("font_color", Color("#f8fafc"))
	body.add_child(_header_lbl)

	_meta_lbl = Label.new()
	_meta_lbl.name = "TooltipMeta"
	_meta_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_meta_lbl.add_theme_font_size_override("font_size", 13)
	_meta_lbl.add_theme_color_override("font_color", Color("#94a3b8"))
	body.add_child(_meta_lbl)

	_compat_lbl = Label.new()
	_compat_lbl.name = "TooltipCompat"
	_compat_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_compat_lbl.add_theme_font_size_override("font_size", 13)
	_compat_lbl.add_theme_color_override("font_color", Color("#fca5a5"))
	_compat_lbl.visible = false
	body.add_child(_compat_lbl)

	_stats_lbl = Label.new()
	_stats_lbl.name = "TooltipStats"
	_stats_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_stats_lbl.add_theme_font_size_override("font_size", 14)
	_stats_lbl.add_theme_color_override("font_color", Color("#a7f3d0"))
	body.add_child(_stats_lbl)

	_affix_lbl = Label.new()
	_affix_lbl.name = "TooltipAffixes"
	_affix_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_affix_lbl.add_theme_font_size_override("font_size", 13)
	_affix_lbl.add_theme_color_override("font_color", Color("#fde68a"))
	body.add_child(_affix_lbl)

	_desc_lbl = Label.new()
	_desc_lbl.name = "TooltipDesc"
	_desc_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_desc_lbl.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_desc_lbl.add_theme_font_size_override("font_size", 13)
	_desc_lbl.add_theme_color_override("font_color", Color("#cbd5e1"))
	body.add_child(_desc_lbl)

func _apply_border(border_col: Color) -> void:
	_border_color = border_col
	if _panel_style != null:
		_panel_style.border_color = border_col

func show_empty(message: String) -> void:
	_showing_ancient = false
	_apply_border(Color("#334155"))
	_header_lbl.text = "物品資訊"
	_header_lbl.add_theme_color_override("font_color", Color("#cbd5e1"))
	_meta_lbl.text = ""
	_meta_lbl.visible = false
	_compat_lbl.text = ""
	_compat_lbl.visible = false
	_stats_lbl.text = ""
	_stats_lbl.visible = false
	_affix_lbl.text = ""
	_affix_lbl.visible = false
	_desc_lbl.text = message
	_desc_lbl.visible = true

func show_entry(entry: Dictionary, player_job_id: String = "novice", player_job_tier: int = 0, reduced_vfx: bool = false, time_sec: float = 0.0) -> void:
	if entry.is_empty():
		show_empty("選取物品或裝備槽位查看詳情。")
		return
	var item_id := str(entry.get("id", ""))
	var info: Dictionary = _ItemDB.ITEMS.get(item_id, {})
	if info.is_empty():
		show_empty("未知物品：%s" % item_id)
		return

	if _EquipmentInstance.is_equipment_entry(entry):
		var rarity_id := _EquipmentInstance.normalize_rarity_id(str(entry.get("rarity", "common")))
		_showing_ancient = (rarity_id == "ancient")
		var display_col := _EquipmentInstance.get_display_color(rarity_id, time_sec, reduced_vfx)
		_apply_border(display_col)
		_header_lbl.text = _EquipmentInstance.format_display_name(entry)
		_header_lbl.add_theme_color_override("font_color", display_col)

		var slot_id := _EquipmentInstance.resolve_slot(entry)
		var slot_label := _EquipmentInstance.get_slot_label(slot_id)
		var restrict_text := "全職業通用"
		if slot_id == "weapon":
			var wcat := str(info.get("weapon_category", ""))
			if str(info.get("class_limit", "")) == "novice":
				restrict_text = ("%s・初心者專用" % wcat) if not wcat.is_empty() else "初心者專用"
			else:
				var jlim := str(info.get("job_limit", ""))
				if not jlim.is_empty():
					var jname := str(_JobSystem.get_job_data(jlim).get("name", jlim))
					restrict_text = ("%s・限%s" % [wcat, jname]) if not wcat.is_empty() else "限%s" % jname
				elif not wcat.is_empty():
					restrict_text = wcat
		_meta_lbl.text = "部位：%s｜%s%s" % [slot_label, restrict_text, "｜已鎖定" if bool(entry.get("locked", false)) else ""]
		_meta_lbl.visible = true

		var check := _EquipmentInstance.can_equip(player_job_id, player_job_tier, entry)
		if not bool(check.get("ok", false)):
			_compat_lbl.text = "⚠ 無法穿戴：%s" % str(check.get("message", "與目前職業不相符"))
			_compat_lbl.visible = true
		else:
			_compat_lbl.text = ""
			_compat_lbl.visible = false

		var stats := _EquipmentInstance.get_effective_stats(entry)
		var stat_lines: PackedStringArray = []
		for key: String in _EquipmentInstance.INT_STAT_KEYS:
			if stats.has(key) and int(stats[key]) > 0:
				stat_lines.append("%s +%d" % [str(STAT_LABELS.get(key, key)), int(stats[key])])
		if stats.has("crit_rate") and float(stats["crit_rate"]) > 0.0:
			stat_lines.append("基礎暴擊率 +%d%%" % roundi(float(stats["crit_rate"]) * 100.0))
		_stats_lbl.text = "\n".join(stat_lines) if not stat_lines.is_empty() else "基礎屬性：無"
		_stats_lbl.visible = true

		var rarity_meta := _EquipmentInstance.get_rarity_meta(rarity_id)
		var affix_cap := maxi(0, int(entry.get("affix_slots", int(rarity_meta.get("affix_count", 1)))))
		var raw_affixes: Variant = entry.get("affixes", [])
		var affixes: Array = raw_affixes as Array if raw_affixes is Array else []
		var affix_lines: PackedStringArray = []
		if not bool(entry.get("appraised", true)):
			affix_lines.append("潛能：？ × %d" % affix_cap)
			affix_lines.append("（未鑑定，穿戴時潛能尚未生效）")
		else:
			affix_lines.append("潛能槽位：%d / %d" % [affixes.size(), affix_cap])
			for aff in affixes:
				if aff is Dictionary:
					var aname := _Appraisal.affix_text(aff as Dictionary)
					if not aname.is_empty():
						affix_lines.append("• " + aname)
		_affix_lbl.text = "\n".join(affix_lines)
		_affix_lbl.visible = true

		_desc_lbl.text = str(info.get("desc", ""))
		_desc_lbl.visible = not _desc_lbl.text.is_empty()
		return

	_showing_ancient = false
	_apply_border(Color("#475569"))
	_header_lbl.text = str(info.get("name", item_id))
	_header_lbl.add_theme_color_override("font_color", Color("#f8fafc"))
	_meta_lbl.text = _category_label(str(info.get("category", "")))
	_meta_lbl.visible = true
	_compat_lbl.text = ""
	_compat_lbl.visible = false
	var lines: PackedStringArray = []
	for key: String in ["attack", "heal", "defense_bonus"]:
		if info.has(key):
			lines.append("%s +%d" % [{"attack": "攻擊力", "heal": "回復生命", "defense_bonus": "防禦力"}[key], int(info[key])])
	_stats_lbl.text = "\n".join(lines)
	_stats_lbl.visible = not lines.is_empty()
	_affix_lbl.text = ""
	_affix_lbl.visible = false
	_desc_lbl.text = str(info.get("desc", ""))
	_desc_lbl.visible = not _desc_lbl.text.is_empty()

func update_ancient_tint(time_sec: float, reduced_vfx: bool) -> Color:
	if not _showing_ancient:
		return _border_color
	var col := _EquipmentInstance.get_ancient_gradient_color(time_sec, reduced_vfx)
	_apply_border(col)
	_header_lbl.add_theme_color_override("font_color", col)
	return col

func is_showing_ancient() -> bool:
	return _showing_ancient

func _category_label(category: String) -> String:
	match category:
		"class_weapon":
			return "職業武器"
		"weapon":
			return "武器"
		"equipment":
			return "裝備"
		"consumable":
			return "消耗品"
		"material":
			return "材料"
		"currency":
			return "貨幣"
		_:
			return "其他"

func get_rendered_text() -> String:
	var parts: PackedStringArray = []
	for lbl: Label in [_header_lbl, _meta_lbl, _compat_lbl, _stats_lbl, _affix_lbl, _desc_lbl]:
		if lbl != null and lbl.visible and not lbl.text.is_empty():
			parts.append(lbl.text)
	return "\n".join(parts)
