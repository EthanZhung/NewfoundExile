class_name EquipmentInstance
extends RefCounted

const _SafeMath = preload("res://scripts/core/safe_math.gd")
const _IdGen = preload("res://scripts/core/id_generator.gd")
const _JobSystem = preload("res://scripts/core/job_system.gd")
const _ItemDB = preload("res://scripts/item_db.gd")

const SLOT_ORDER: Array[String] = ["weapon", "armor", "pants", "boots", "gloves", "earring", "ring"]
const RARITY_ORDER: Array[String] = ["common", "uncommon", "rare", "epic", "unique", "legendary", "ancient"]
const INT_STAT_KEYS: Array[String] = ["attack", "max_hp", "defense", "hit", "evasion"]
const FLAT_RATE_STAT_KEYS: Array[String] = [
	"crit_rate", "crit_damage", "crit_resist", "lifesteal",
	"fire_resist", "ice_resist", "lightning_resist", "poison_resist",
	"gold_drop_bonus", "item_drop_bonus",
]
const RARITY_SYMBOLS: Dictionary = {
	"common": "◇",
	"uncommon": "◆",
	"rare": "★",
	"epic": "★★",
	"unique": "❖",
	"legendary": "♛",
	"ancient": "✦",
}
const RARITY_SHORT_TAGS: Dictionary = {
	"common": "普",
	"uncommon": "特",
	"rare": "稀",
	"epic": "罕",
	"unique": "獨",
	"legendary": "傳",
	"ancient": "古",
}
const SLOT_FALLBACK_LABELS: Dictionary = {
	"weapon": "武器",
	"armor": "衣服",
	"pants": "褲子",
	"boots": "鞋子",
	"gloves": "手套",
	"earring": "耳環",
	"ring": "戒指",
}
const SLOT_PLACEHOLDER_ICONS: Dictionary = {
	"weapon": "weapon_warrior_greatsword",
	"armor": "equip_slot_armor",
	"pants": "equip_slot_pants",
	"boots": "equip_slot_boots",
	"gloves": "equip_slot_gloves",
	"earring": "equip_slot_earring",
	"ring": "equip_slot_ring",
}
const ANCIENT_STATIC_COLOR := Color("#F4B8FF")

static var reduced_ancient_vfx: bool = false
static var _cached_sections: Dictionary = {}
static var _cached_rarity_map: Dictionary = {}
static var _cached_affix_map: Dictionary = {}
static var _cached_eq_source: Dictionary = {}
static var _cached_template_bases: Dictionary = {}
static var _cached_level_rate: float = 0.08
static var _cached_jobs_source: Dictionary = {}

static func invalidate_cache() -> void:
	_cached_sections.clear()
	_cached_rarity_map.clear()
	_cached_affix_map.clear()
	_cached_eq_source = {}
	_cached_template_bases.clear()
	_cached_jobs_source = {}

static func _load_json_dict(path: String) -> Dictionary:
	var file := FileAccess.open(path, FileAccess.READ)
	if file == null:
		return {}
	var json := JSON.new()
	if json.parse(file.get_as_text()) != OK:
		return {}
	return json.data as Dictionary if json.data is Dictionary else {}

static func _get_config_section(domain: String, fallback_path: String) -> Dictionary:
	if _cached_sections.has(domain):
		return _cached_sections[domain] as Dictionary
	var loop := Engine.get_main_loop()
	if loop is SceneTree:
		var gc: Node = (loop as SceneTree).root.get_node_or_null("GameConfig")
		if gc != null and gc.has_method("get_section"):
			var sec: Variant = gc.call("get_section", domain)
			if sec is Dictionary and not (sec as Dictionary).is_empty():
				_cached_sections[domain] = sec as Dictionary
				return sec as Dictionary
	var loaded := _load_json_dict(fallback_path)
	if not loaded.is_empty():
		_cached_sections[domain] = loaded
	return loaded

static func get_equipment_config(override_cfg: Dictionary = {}) -> Dictionary:
	if not override_cfg.is_empty():
		return override_cfg
	return _get_config_section("equipment", "res://data/config/equipment_config.json")

static func get_jobs_config(override_cfg: Dictionary = {}) -> Dictionary:
	if not override_cfg.is_empty():
		return override_cfg
	return _get_config_section("jobs", "res://data/config/jobs_config.json")

static func _build_rarity_lookup(eq_cfg: Dictionary) -> Dictionary:
	var lookup: Dictionary = {}
	var rarities: Variant = eq_cfg.get("rarities", [])
	if rarities is Array:
		for entry in (rarities as Array):
			if entry is Dictionary:
				var rid := str((entry as Dictionary).get("id", ""))
				if not rid.is_empty():
					lookup[rid] = entry
	return lookup

static func _build_affix_lookup(eq_cfg: Dictionary) -> Dictionary:
	var lookup: Dictionary = {}
	var affixes: Variant = eq_cfg.get("potential_affixes", [])
	if affixes is Array:
		for entry in (affixes as Array):
			if entry is Dictionary:
				var aid := str((entry as Dictionary).get("id", ""))
				if not aid.is_empty():
					lookup[aid] = entry
	return lookup

static func _get_rarity_lookup(override_eq_cfg: Dictionary = {}) -> Dictionary:
	if not override_eq_cfg.is_empty():
		return _build_rarity_lookup(override_eq_cfg)
	var cfg := get_equipment_config()
	if _cached_rarity_map.is_empty() or not is_same(_cached_eq_source, cfg):
		_cached_eq_source = cfg
		_cached_level_rate = float(cfg.get("level_growth_per_level", 0.08))
		_cached_rarity_map = _build_rarity_lookup(cfg)
		_cached_affix_map = _build_affix_lookup(cfg)
		_cached_template_bases.clear()
	return _cached_rarity_map

static func _get_cached_template_base(template_id: String) -> Dictionary:
	var eq_cfg := get_equipment_config()
	var jobs_cfg := get_jobs_config()
	if _cached_rarity_map.is_empty() or not is_same(_cached_eq_source, eq_cfg) or not is_same(_cached_jobs_source, jobs_cfg):
		_cached_eq_source = eq_cfg
		_cached_jobs_source = jobs_cfg
		_cached_level_rate = float(eq_cfg.get("level_growth_per_level", 0.08))
		_cached_rarity_map = _build_rarity_lookup(eq_cfg)
		_cached_affix_map = _build_affix_lookup(eq_cfg)
		_cached_template_bases.clear()
	if _cached_template_bases.has(template_id):
		return _cached_template_bases[template_id] as Dictionary
	var template: Dictionary = _ItemDB.ITEMS.get(template_id, {})
	if template.is_empty():
		return {}
	var slot := str(template.get("slot", ""))
	if slot.is_empty() and str(template.get("category", "")) == "weapon":
		slot = "weapon"
	if not (slot in SLOT_ORDER):
		return {}
	var int_keys: Array[String] = []
	var int_vals: Array[float] = []
	var crit_rate := 0.0
	if slot == "weapon":
		var lv0_atk := float(template.get("attack", template.get("damage", 0)))
		var lv0_hit := float(template.get("hit_bonus", 0))
		crit_rate = float(template.get("crit_bonus", 0.0))
		var job_key := str(template.get("job_limit", "")).strip_edges()
		if job_key.is_empty():
			job_key = str(template.get("starter_job_hint", "")).strip_edges()
		var jobs_map: Variant = jobs_cfg.get("jobs", {})
		if not job_key.is_empty() and jobs_map is Dictionary and (jobs_map as Dictionary).get(job_key) is Dictionary:
			var job_entry := (jobs_map as Dictionary)[job_key] as Dictionary
			lv0_atk = float(job_entry.get("base_weapon_attack", lv0_atk))
			lv0_hit = float(job_entry.get("base_weapon_hit", lv0_hit))
			crit_rate = float(job_entry.get("base_weapon_crit_rate", crit_rate))
		if lv0_atk > 0.0:
			int_keys.append("attack")
			int_vals.append(lv0_atk)
		if lv0_hit > 0.0:
			int_keys.append("hit")
			int_vals.append(lv0_hit)
	else:
		var slots_cfg: Variant = eq_cfg.get("slots", {})
		if slots_cfg is Dictionary and (slots_cfg as Dictionary).get(slot) is Dictionary:
			var slot_cfg := (slots_cfg as Dictionary)[slot] as Dictionary
			var lv0_stats: Variant = slot_cfg.get("lv0_stats", {})
			if lv0_stats is Dictionary:
				var lv0_dict := lv0_stats as Dictionary
				for stat_key: String in INT_STAT_KEYS:
					if lv0_dict.has(stat_key):
						var v := float(lv0_dict[stat_key])
						if v > 0.0:
							int_keys.append(stat_key)
							int_vals.append(v)
	var compiled := {
		"slot": slot,
		"int_keys": int_keys,
		"int_vals": int_vals,
		"crit_rate": crit_rate,
	}
	_cached_template_bases[template_id] = compiled
	return compiled

static func compute_base_stats_fast(template_id: String, equip_level: int, rarity_mult: float) -> Dictionary:
	var compiled := _get_cached_template_base(template_id)
	if compiled.is_empty():
		return {}
	var clamped_level := maxi(0, equip_level)
	var level_rate := _cached_level_rate
	var int_keys: Array[String] = compiled["int_keys"]
	var int_vals: Array[float] = compiled["int_vals"]
	var out: Dictionary = {}
	for i in range(int_keys.size()):
		var scaled := _SafeMath.equipment_scaled_stat(int_vals[i], clamped_level, level_rate, rarity_mult, 1.0)
		if scaled > 0:
			out[int_keys[i]] = scaled
	var crit_rate: float = float(compiled["crit_rate"])
	if crit_rate > 0.0:
		out["crit_rate"] = crit_rate
	return out

static func _get_affix_lookup(override_eq_cfg: Dictionary = {}) -> Dictionary:
	if not override_eq_cfg.is_empty():
		return _build_affix_lookup(override_eq_cfg)
	_get_rarity_lookup()
	return _cached_affix_map

static func normalize_rarity_id(rarity_id: String) -> String:
	var clean := rarity_id.strip_edges().to_lower()
	return clean if clean in RARITY_ORDER else "common"

static func get_rarity_meta(rarity_id: String, override_eq_cfg: Dictionary = {}) -> Dictionary:
	var norm := normalize_rarity_id(rarity_id)
	var lookup := _get_rarity_lookup(override_eq_cfg)
	if lookup.has(norm):
		return lookup[norm] as Dictionary
	return {
		"tier": 1,
		"id": "common",
		"name": "一般",
		"color": "#F2F2F2",
		"drop_weight": 55.0,
		"stat_mult": 1.0,
		"affix_count": 1,
		"dismantle_stones": 1,
		"animated_gradient": false,
	}

static func get_rarity_tier(rarity_id: String, override_eq_cfg: Dictionary = {}) -> int:
	return int(get_rarity_meta(rarity_id, override_eq_cfg).get("tier", 1))

static func get_rarity_color(rarity_id: String, override_eq_cfg: Dictionary = {}) -> Color:
	var meta := get_rarity_meta(rarity_id, override_eq_cfg)
	return Color(str(meta.get("color", "#F2F2F2")))

static func get_rarity_badge(rarity_id: String, override_eq_cfg: Dictionary = {}) -> String:
	var norm := normalize_rarity_id(rarity_id)
	var meta := get_rarity_meta(norm, override_eq_cfg)
	var sym := str(RARITY_SYMBOLS.get(norm, "◇"))
	var rname := str(meta.get("name", "一般"))
	return "%s [%s]" % [sym, rname]

static func get_rarity_short_tag(rarity_id: String) -> String:
	var norm := normalize_rarity_id(rarity_id)
	return str(RARITY_SHORT_TAGS.get(norm, "普"))

static func get_slot_label(slot_id: String, override_eq_cfg: Dictionary = {}) -> String:
	var cfg := get_equipment_config(override_eq_cfg)
	var slots_cfg: Variant = cfg.get("slots", {})
	if slots_cfg is Dictionary and (slots_cfg as Dictionary).get(slot_id) is Dictionary:
		var sname := str(((slots_cfg as Dictionary)[slot_id] as Dictionary).get("name", ""))
		if not sname.is_empty():
			return sname
	return str(SLOT_FALLBACK_LABELS.get(slot_id, slot_id))

static func get_slot_placeholder_icon(slot_id: String) -> String:
	return str(SLOT_PLACEHOLDER_ICONS.get(slot_id, "equip_slot_armor"))

static func get_ancient_gradient_color(time_sec: float, reduced_vfx: bool) -> Color:
	if reduced_vfx:
		return ANCIENT_STATIC_COLOR
	var hue := fposmod(time_sec * 0.16, 1.0)
	return Color.from_hsv(hue, 0.58, 1.0, 1.0)

static func get_display_color(rarity_id: String, time_sec: float = 0.0, reduced_vfx: bool = false, override_eq_cfg: Dictionary = {}) -> Color:
	if normalize_rarity_id(rarity_id) == "ancient":
		return get_ancient_gradient_color(time_sec, reduced_vfx)
	return get_rarity_color(rarity_id, override_eq_cfg)

static func _compute_enhance_multiplier(enhance_level: int, eq_cfg: Dictionary) -> float:
	if enhance_level <= 0:
		return 1.0
	# ENH-002: closed form per tier (no per-level loop, so +1,000,000 costs the same as +10).
	# Levels not covered by any tier use the default 5%, except that the highest tier is
	# open-ended: "+41 以上 +10%/級" keeps applying past its configured max.
	var enh: Variant = eq_cfg.get("enhancement", {})
	var tiers_raw: Variant = (enh as Dictionary).get("tiers", []) if enh is Dictionary else []
	var tiers: Array[Dictionary] = []
	if tiers_raw is Array:
		for t in (tiers_raw as Array):
			if t is Dictionary:
				tiers.append(t as Dictionary)
	tiers.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return int(a.get("min", 1)) < int(b.get("min", 1)))
	var bonus := 0.0
	var covered := 0
	for i in range(tiers.size()):
		var td := tiers[i]
		var lo := maxi(1, int(td.get("min", 1)))
		var hi := enhance_level if i == tiers.size() - 1 else mini(int(td.get("max", lo)), enhance_level)
		if hi < lo:
			continue
		var n := hi - lo + 1
		bonus += float(n) * float(td.get("bonus_per_level", 0.05))
		covered += n
	bonus += float(maxi(0, enhance_level - covered)) * 0.05
	if is_nan(bonus) or is_inf(bonus):
		return 1.0
	return 1.0 + bonus

static func compute_base_stats(
	template_id: String,
	equip_level: int,
	rarity_id: String,
	enhance_level: int = 0,
	override_eq_cfg: Dictionary = {},
	override_jobs_cfg: Dictionary = {}
) -> Dictionary:
	var eq_cfg := get_equipment_config(override_eq_cfg)
	var jobs_cfg := get_jobs_config(override_jobs_cfg)
	var template: Dictionary = _ItemDB.ITEMS.get(template_id, {})
	if template.is_empty():
		return {}
	var slot := str(template.get("slot", ""))
	if slot.is_empty() and str(template.get("category", "")) == "weapon":
		slot = "weapon"
	if not (slot in SLOT_ORDER):
		return {}

	var level_rate := float(eq_cfg.get("level_growth_per_level", 0.08))
	var rarity_meta := get_rarity_meta(rarity_id, override_eq_cfg)
	var rarity_mult := float(rarity_meta.get("stat_mult", 1.0))
	var enhance_mult := _compute_enhance_multiplier(maxi(0, enhance_level), eq_cfg)
	var clamped_level := maxi(0, equip_level)
	if override_eq_cfg.is_empty() and override_jobs_cfg.is_empty() and enhance_level <= 0:
		var fast_meta := get_rarity_meta(rarity_id)
		return compute_base_stats_fast(template_id, clamped_level, float(fast_meta.get("stat_mult", 1.0)))
	var out: Dictionary = {}

	if slot == "weapon":
		var lv0_atk := float(template.get("attack", template.get("damage", 0)))
		var lv0_hit := float(template.get("hit_bonus", 0))
		var crit_rate := float(template.get("crit_bonus", 0.0))
		var job_key := str(template.get("job_limit", "")).strip_edges()
		if job_key.is_empty():
			job_key = str(template.get("starter_job_hint", "")).strip_edges()
		var jobs_map: Variant = jobs_cfg.get("jobs", {})
		if not job_key.is_empty() and jobs_map is Dictionary and (jobs_map as Dictionary).get(job_key) is Dictionary:
			var job_entry := (jobs_map as Dictionary)[job_key] as Dictionary
			lv0_atk = float(job_entry.get("base_weapon_attack", lv0_atk))
			lv0_hit = float(job_entry.get("base_weapon_hit", lv0_hit))
			crit_rate = float(job_entry.get("base_weapon_crit_rate", crit_rate))
		var scaled_atk := _SafeMath.equipment_scaled_stat(lv0_atk, clamped_level, level_rate, rarity_mult, enhance_mult)
		var scaled_hit := _SafeMath.equipment_scaled_stat(lv0_hit, clamped_level, level_rate, rarity_mult, enhance_mult)
		if scaled_atk > 0:
			out["attack"] = scaled_atk
		if scaled_hit > 0:
			out["hit"] = scaled_hit
		if crit_rate > 0.0:
			out["crit_rate"] = crit_rate
		return out

	var slots_cfg: Variant = eq_cfg.get("slots", {})
	if slots_cfg is Dictionary and (slots_cfg as Dictionary).get(slot) is Dictionary:
		var slot_cfg := (slots_cfg as Dictionary)[slot] as Dictionary
		var lv0_stats: Variant = slot_cfg.get("lv0_stats", {})
		if lv0_stats is Dictionary:
			var lv0_dict := lv0_stats as Dictionary
			for stat_key: String in INT_STAT_KEYS:
				if lv0_dict.has(stat_key):
					var scaled := _SafeMath.equipment_scaled_stat(float(lv0_dict[stat_key]), clamped_level, level_rate, rarity_mult, enhance_mult)
					if scaled > 0:
						out[stat_key] = scaled
	return out

static func resolve_slot(entry: Dictionary) -> String:
	if entry.is_empty():
		return ""
	var direct := str(entry.get("slot", ""))
	if direct in SLOT_ORDER:
		return direct
	var item_id := str(entry.get("id", ""))
	if item_id.is_empty():
		return ""
	var template: Dictionary = _ItemDB.ITEMS.get(item_id, {})
	if template.is_empty():
		return ""
	var tpl_slot := str(template.get("slot", ""))
	if tpl_slot in SLOT_ORDER:
		return tpl_slot
	if str(template.get("category", "")) == "weapon":
		return "weapon"
	return ""

static func is_equipment_entry(entry: Variant) -> bool:
	if not (entry is Dictionary):
		return false
	var d := entry as Dictionary
	if d.is_empty():
		return false
	var item_id := str(d.get("id", "")).strip_edges()
	if item_id.is_empty():
		return false
	return resolve_slot(d) in SLOT_ORDER

static func get_effective_stats(inst: Dictionary, override_eq_cfg: Dictionary = {}, override_jobs_cfg: Dictionary = {}) -> Dictionary:
	if inst.is_empty():
		return {}
	var stored: Variant = inst.get("base_stats", null)
	if stored is Dictionary and not (stored as Dictionary).is_empty():
		var out: Dictionary = {}
		var sd := stored as Dictionary
		for key: String in INT_STAT_KEYS:
			if sd.has(key):
				out[key] = maxi(0, int(sd[key]))
		if sd.has("crit_rate"):
			out["crit_rate"] = maxf(0.0, float(sd["crit_rate"]))
		return out
	var template_id := str(inst.get("id", ""))
	var equip_lv := maxi(0, int(inst.get("level", 0 if template_id in _ItemDB.STARTER_WEAPON_IDS else 1)))
	var rarity_id := normalize_rarity_id(str(inst.get("rarity", "common")))
	var enhance_lv := maxi(0, int(inst.get("enhance_level", 0)))
	return compute_base_stats(template_id, equip_lv, rarity_id, enhance_lv, override_eq_cfg, override_jobs_cfg)

static func aggregate_equipped_stats(equipment_slots: Dictionary, override_eq_cfg: Dictionary = {}, override_jobs_cfg: Dictionary = {}) -> Dictionary:
	var flat: Dictionary = {}
	var pct: Dictionary = {}
	var has_weapon := false
	var affix_lookup := _get_affix_lookup(override_eq_cfg)

	for slot_key: String in SLOT_ORDER:
		var raw: Variant = equipment_slots.get(slot_key, null)
		if not (raw is Dictionary) or (raw as Dictionary).is_empty():
			continue
		var inst := raw as Dictionary
		if slot_key == "weapon":
			has_weapon = true
		var stats := get_effective_stats(inst, override_eq_cfg, override_jobs_cfg)
		for stat_key: String in INT_STAT_KEYS:
			if stats.has(stat_key):
				flat[stat_key] = int(flat.get(stat_key, 0)) + int(stats[stat_key])
		if stats.has("crit_rate"):
			var crit_v := float(stats["crit_rate"])
			if slot_key == "weapon":
				flat["weapon_crit_rate"] = float(flat.get("weapon_crit_rate", 0.0)) + crit_v
			else:
				flat["crit_rate"] = float(flat.get("crit_rate", 0.0)) + crit_v
		if bool(inst.get("appraised", true)):
			var affixes: Variant = inst.get("affixes", [])
			if affixes is Array:
				for aff in (affixes as Array):
					if not (aff is Dictionary):
						continue
					var ad := aff as Dictionary
					var aid := str(ad.get("id", ""))
					var meta: Dictionary = affix_lookup.get(aid, {}) as Dictionary if affix_lookup.has(aid) else {}
					var stat_name := str(ad.get("stat", meta.get("stat", "")))
					if stat_name.is_empty():
						continue
					var is_pct := bool(ad.get("is_percent", meta.get("is_percent", false)))
					var val := float(ad.get("value", 0.0))
					if not _SafeMath.is_finite_number(val) or val == 0.0:
						continue
					if stat_name in INT_STAT_KEYS:
						if is_pct:
							pct[stat_name] = float(pct.get(stat_name, 0.0)) + val
						else:
							flat[stat_name] = float(flat.get(stat_name, 0.0)) + val
					elif stat_name == "move_speed":
						flat["move_speed_pct"] = float(flat.get("move_speed_pct", 0.0)) + val
					elif stat_name in FLAT_RATE_STAT_KEYS:
						flat[stat_name] = float(flat.get(stat_name, 0.0)) + val

	return {
		"flat": flat,
		"pct": pct,
		"has_weapon": has_weapon,
	}

static func can_equip(job_id: String, job_tier: int, inst: Dictionary, override_jobs_cfg: Dictionary = {}) -> Dictionary:
	if not is_equipment_entry(inst):
		return {"ok": false, "reason": "not_equipment", "message": "此物品無法穿戴至裝備欄"}
	var slot := resolve_slot(inst)
	if slot != "weapon":
		return {"ok": true, "reason": "", "message": ""}
	var template_id := str(inst.get("id", ""))
	var template: Dictionary = _ItemDB.ITEMS.get(template_id, {})
	return _JobSystem.validate_weapon_equip(job_id, job_tier, template, override_jobs_cfg)

static func sanitize_instance(raw: Dictionary, override_eq_cfg: Dictionary = {}, override_jobs_cfg: Dictionary = {}) -> Dictionary:
	if raw.is_empty():
		return {}
	var template_id := str(raw.get("id", "")).strip_edges()
	var slot := resolve_slot(raw)
	if template_id.is_empty() or not (slot in SLOT_ORDER):
		return {}
	var rarity_id := normalize_rarity_id(str(raw.get("rarity", "common")))
	var rarity_meta := get_rarity_meta(rarity_id, override_eq_cfg)
	var default_lv := 0 if template_id in _ItemDB.STARTER_WEAPON_IDS else 1
	var equip_lv := maxi(0, int(raw.get("level", default_lv)))
	var enhance_lv := maxi(0, int(raw.get("enhance_level", 0)))
	var inst_id := str(raw.get("instance_id", "")).strip_edges()
	if inst_id.is_empty():
		inst_id = _IdGen.next_equipment_id()
	var affix_slots := maxi(0, int(raw.get("affix_slots", int(rarity_meta.get("affix_count", 1)))))
	var raw_stats: Variant = raw.get("base_stats", null)
	var base_stats: Dictionary
	if raw_stats is Dictionary and not (raw_stats as Dictionary).is_empty():
		base_stats = {}
		var rsd := raw_stats as Dictionary
		for key: String in INT_STAT_KEYS:
			if rsd.has(key):
				base_stats[key] = maxi(0, int(rsd[key]))
		if rsd.has("crit_rate"):
			base_stats["crit_rate"] = maxf(0.0, float(rsd["crit_rate"]))
	else:
		base_stats = compute_base_stats(template_id, equip_lv, rarity_id, enhance_lv, override_eq_cfg, override_jobs_cfg)
	var raw_affixes: Variant = raw.get("affixes", [])
	var affixes: Array = (raw_affixes as Array).duplicate(true) if raw_affixes is Array else []
	return {
		"instance_id": inst_id,
		"id": template_id,
		"slot": slot,
		"rarity": rarity_id,
		"level": equip_lv,
		"enhance_level": enhance_lv,
		"affix_slots": affix_slots,
		"appraised": bool(raw.get("appraised", true)),
		"locked": bool(raw.get("locked", false)),
		"base_stats": base_stats,
		"affixes": affixes,
		"count": 1,
	}

static func validate_instance(entry: Variant) -> Array[String]:
	var errors: Array[String] = []
	if not (entry is Dictionary):
		errors.append("equipment entry must be a dictionary")
		return errors
	var d := entry as Dictionary
	var iid := str(d.get("instance_id", "")).strip_edges()
	if iid.is_empty():
		errors.append("equipment.instance_id must be a non-empty string")
	var tid := str(d.get("id", "")).strip_edges()
	if tid.is_empty():
		errors.append("equipment.id must be a non-empty string")
	var slot := str(d.get("slot", ""))
	if not (slot in SLOT_ORDER):
		errors.append("equipment.slot is invalid: %s" % slot)
	var rarity := str(d.get("rarity", ""))
	if not (rarity in RARITY_ORDER):
		errors.append("equipment.rarity is invalid: %s" % rarity)
	if not _SafeMath.is_finite_number(d.get("level", null)) or int(d["level"]) < 0:
		errors.append("equipment.level must be >= 0")
	if not _SafeMath.is_finite_number(d.get("enhance_level", null)) or int(d["enhance_level"]) < 0:
		errors.append("equipment.enhance_level must be >= 0")
	if d.has("affix_slots") and (not _SafeMath.is_finite_number(d["affix_slots"]) or int(d["affix_slots"]) < 0):
		errors.append("equipment.affix_slots must be >= 0")
	if d.has("base_stats") and not (d["base_stats"] is Dictionary):
		errors.append("equipment.base_stats must be a dictionary")
	if d.has("affixes") and not (d["affixes"] is Array):
		errors.append("equipment.affixes must be an array")
	return errors

static func format_display_name(inst: Dictionary, override_eq_cfg: Dictionary = {}) -> String:
	var tid := str(inst.get("id", ""))
	var base_name := str((_ItemDB.ITEMS.get(tid, {}) as Dictionary).get("name", tid))
	if not is_equipment_entry(inst):
		return base_name
	var badge := get_rarity_badge(str(inst.get("rarity", "common")), override_eq_cfg)
	var lv := maxi(0, int(inst.get("level", 0 if tid in _ItemDB.STARTER_WEAPON_IDS else 1)))
	var enh := maxi(0, int(inst.get("enhance_level", 0)))
	var enh_suffix := " +%d" % enh if enh > 0 else ""
	var hidden_suffix := "" if bool(inst.get("appraised", true)) else "（未鑑定）"
	return "%s Lv.%d %s%s%s" % [badge, lv, base_name, enh_suffix, hidden_suffix]

static func format_ground_label(inst: Dictionary, override_eq_cfg: Dictionary = {}) -> String:
	return format_display_name(inst, override_eq_cfg)
