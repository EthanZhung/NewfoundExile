class_name EquipmentGenerator
extends RefCounted

const _IdGen = preload("res://scripts/core/id_generator.gd")
const _SafeMath = preload("res://scripts/core/safe_math.gd")
const _EquipmentInstance = preload("res://scripts/equipment/equipment_instance.gd")
const _ItemDB = preload("res://scripts/item_db.gd")
const _JobSystem = preload("res://scripts/core/job_system.gd")
const _Appraisal = preload("res://scripts/equipment/appraisal.gd")

const _MAX_SAFE_INT: int = _SafeMath.MAX_SAFE_INT
const _MAX_SAFE_FLOAT: float = float(_SafeMath.MAX_SAFE_INT)

class _CompiledTemplate extends RefCounted:
	var id: String = ""
	var slot: String = ""
	var stat_count: int = 0
	var keys: PackedStringArray = PackedStringArray()
	var vals: PackedFloat64Array = PackedFloat64Array()
	var crit_rate: float = 0.0

static var _compiled_ready: bool = false
static var _cum_weights: PackedFloat64Array = PackedFloat64Array()
static var _rarity_ids: PackedStringArray = PackedStringArray()
static var _rarity_mults: PackedFloat64Array = PackedFloat64Array()
static var _rarity_affixes: PackedInt32Array = PackedInt32Array()
static var _total_weight: float = 0.0
static var _rarity_count: int = 0
static var _level_rate: float = 0.08
static var _slot_compiled: Array = []
static var _template_compiled: Dictionary = {}
static var _job_weapon_compiled: Dictionary = {}
static var _default_rng: RandomNumberGenerator = null

static func invalidate_cache() -> void:
	_compiled_ready = false
	_cum_weights = PackedFloat64Array()
	_rarity_ids = PackedStringArray()
	_rarity_mults = PackedFloat64Array()
	_rarity_affixes = PackedInt32Array()
	_total_weight = 0.0
	_rarity_count = 0
	_slot_compiled.clear()
	_template_compiled.clear()
	_job_weapon_compiled.clear()

static func _get_rng(rng: RandomNumberGenerator) -> RandomNumberGenerator:
	if rng != null:
		return rng
	if _default_rng == null:
		_default_rng = RandomNumberGenerator.new()
		_default_rng.randomize()
	return _default_rng

static func _ensure_compiled() -> void:
	if _compiled_ready:
		return
	var eq_cfg := _EquipmentInstance.get_equipment_config()
	_level_rate = float(eq_cfg.get("level_growth_per_level", 0.08))
	var cw := PackedFloat64Array()
	var rids := PackedStringArray()
	var rmults := PackedFloat64Array()
	var raffs := PackedInt32Array()
	var total := 0.0
	var rarities: Variant = eq_cfg.get("rarities", [])
	if rarities is Array:
		for entry in (rarities as Array):
			if not (entry is Dictionary):
				continue
			var ed := entry as Dictionary
			var w := float(ed.get("drop_weight", 0.0))
			if w <= 0.0:
				continue
			total += w
			cw.append(total)
			rids.append(str(ed.get("id", "common")))
			rmults.append(float(ed.get("stat_mult", 1.0)))
			raffs.append(int(ed.get("affix_count", 1)))
	_cum_weights = cw
	_rarity_ids = rids
	_rarity_mults = rmults
	_rarity_affixes = raffs
	_total_weight = total
	_rarity_count = cw.size()

	_template_compiled.clear()
	_slot_compiled.clear()
	_job_weapon_compiled.clear()
	for slot_id: String in _EquipmentInstance.SLOT_ORDER:
		var bucket: Array = []
		var ids: Array[String] = _ItemDB.V2_WEAPON_IDS if slot_id == "weapon" else _ItemDB.V2_ARMOR_ACCESSORY_IDS
		for tid: String in ids:
			var info: Dictionary = _ItemDB.ITEMS.get(tid, {})
			if str(info.get("slot", "")) != slot_id:
				continue
			var tpl := _compile_template(tid)
			if tpl != null:
				bucket.append(tpl)
				if slot_id == "weapon":
					var jlim := str(info.get("job_limit", ""))
					if not jlim.is_empty():
						if not _job_weapon_compiled.has(jlim):
							_job_weapon_compiled[jlim] = []
						(_job_weapon_compiled[jlim] as Array).append(tpl)
		_slot_compiled.append(bucket)
	_compiled_ready = true

static func _compile_template(template_id: String) -> _CompiledTemplate:
	if _template_compiled.has(template_id):
		return _template_compiled[template_id] as _CompiledTemplate
	var base := _EquipmentInstance._get_cached_template_base(template_id)
	if base.is_empty():
		return null
	var tpl := _CompiledTemplate.new()
	tpl.id = template_id
	tpl.slot = str(base["slot"])
	var keys: Array[String] = base["int_keys"]
	var vals: Array[float] = base["int_vals"]
	tpl.stat_count = keys.size()
	tpl.keys = PackedStringArray(keys)
	var packed_vals := PackedFloat64Array()
	for v: float in vals:
		packed_vals.append(v)
	tpl.vals = packed_vals
	tpl.crit_rate = float(base["crit_rate"])
	_template_compiled[template_id] = tpl
	return tpl

static func _compile_override_rarities(eq_cfg: Dictionary) -> Dictionary:
	var table: Array = []
	var total := 0.0
	var rarities: Variant = eq_cfg.get("rarities", [])
	if rarities is Array:
		for entry in (rarities as Array):
			if not (entry is Dictionary):
				continue
			var ed := entry as Dictionary
			var w := float(ed.get("drop_weight", 0.0))
			if w <= 0.0:
				continue
			total += w
			table.append({
				"id": str(ed.get("id", "common")),
				"cum_weight": total,
				"stat_mult": float(ed.get("stat_mult", 1.0)),
				"affix_count": int(ed.get("affix_count", 1)),
			})
	return {"table": table, "total": total}

static func roll_rarity(rng: RandomNumberGenerator = null, override_cfg: Dictionary = {}) -> String:
	var gen_rng := _get_rng(rng)
	if override_cfg.is_empty():
		if not _compiled_ready:
			_ensure_compiled()
		if _rarity_count == 0 or _total_weight <= 0.0:
			return "common"
		var r := gen_rng.randf() * _total_weight
		for i in range(_rarity_count):
			if r < _cum_weights[i]:
				return _rarity_ids[i]
		return _rarity_ids[_rarity_count - 1]
	var compiled := _compile_override_rarities(override_cfg)
	var table: Array = compiled["table"] as Array
	var total := float(compiled["total"])
	if table.is_empty() or total <= 0.0:
		return "common"
	var r := gen_rng.randf() * total
	for entry: Dictionary in table:
		if r < float(entry["cum_weight"]):
			return str(entry["id"])
	return str((table[table.size() - 1] as Dictionary)["id"])

static func roll_rarity_from_unit_roll(unit_roll: float, override_cfg: Dictionary = {}) -> String:
	var clamped := clampf(unit_roll, 0.0, 1.0)
	if override_cfg.is_empty():
		if not _compiled_ready:
			_ensure_compiled()
		if _rarity_count == 0 or _total_weight <= 0.0:
			return "common"
		var r := clamped * _total_weight
		for i in range(_rarity_count):
			if r < _cum_weights[i]:
				return _rarity_ids[i]
		return _rarity_ids[_rarity_count - 1]
	var compiled := _compile_override_rarities(override_cfg)
	var table: Array = compiled["table"] as Array
	var total := float(compiled["total"])
	if table.is_empty() or total <= 0.0:
		return "common"
	var r := clamped * total
	for entry: Dictionary in table:
		if r < float(entry["cum_weight"]):
			return str(entry["id"])
	return str((table[table.size() - 1] as Dictionary)["id"])

static func _build_fast_instance(tpl: _CompiledTemplate, locked_level: int, r_id: String, r_mult: float, affix_count: int) -> Dictionary:
	var lv_factor: float = 1.0 + float(locked_level) * _level_rate
	var base_stats: Dictionary = {}
	for i in range(tpl.stat_count):
		var raw: float = tpl.vals[i] * lv_factor * r_mult
		base_stats[tpl.keys[i]] = _MAX_SAFE_INT if raw >= _MAX_SAFE_FLOAT else roundi(raw)
	if tpl.crit_rate > 0.0:
		base_stats["crit_rate"] = tpl.crit_rate
	return {
		"instance_id": _IdGen.next_equipment_id(),
		"id": tpl.id,
		"slot": tpl.slot,
		"rarity": r_id,
		"level": locked_level,
		"enhance_level": 0,
		"affix_slots": affix_count,
		"appraised": true,
		"locked": false,
		"base_stats": base_stats,
		"affixes": [],
		"count": 1,
	}

static func create_instance(
	template_id: String,
	player_level: int,
	rarity_id: String = "",
	rng: RandomNumberGenerator = null,
	override_eq_cfg: Dictionary = {},
	override_jobs_cfg: Dictionary = {}
) -> Dictionary:
	var locked_level := maxi(1, player_level)
	if override_eq_cfg.is_empty() and override_jobs_cfg.is_empty():
		if not _compiled_ready:
			_ensure_compiled()
		var tpl := _compile_template(template_id)
		if tpl == null:
			return {}
		if rarity_id.is_empty():
			var gen_rng := _get_rng(rng)
			var r_idx := _rarity_count - 1
			var r := gen_rng.randf() * _total_weight
			for i in range(_rarity_count):
				if r < _cum_weights[i]:
					r_idx = i
					break
			if r_idx >= 0:
				return _build_fast_instance(tpl, locked_level, _rarity_ids[r_idx], _rarity_mults[r_idx], _rarity_affixes[r_idx])
			return _build_fast_instance(tpl, locked_level, "common", 1.0, 1)
		var norm := _EquipmentInstance.normalize_rarity_id(rarity_id)
		var meta := _EquipmentInstance.get_rarity_meta(norm)
		return _build_fast_instance(tpl, locked_level, norm, float(meta.get("stat_mult", 1.0)), int(meta.get("affix_count", 1)))

	var template: Dictionary = _ItemDB.ITEMS.get(template_id, {})
	if template.is_empty():
		return {}
	var slot := str(template.get("slot", ""))
	if slot.is_empty() and str(template.get("category", "")) == "weapon":
		slot = "weapon"
	if not (slot in _EquipmentInstance.SLOT_ORDER):
		return {}
	var resolved_rarity := _EquipmentInstance.normalize_rarity_id(rarity_id) if not rarity_id.is_empty() else roll_rarity(rng, override_eq_cfg)
	var rarity_meta := _EquipmentInstance.get_rarity_meta(resolved_rarity, override_eq_cfg)
	var base_stats := _EquipmentInstance.compute_base_stats(template_id, locked_level, resolved_rarity, 0, override_eq_cfg, override_jobs_cfg)
	return {
		"instance_id": _IdGen.next_equipment_id(),
		"id": template_id,
		"slot": slot,
		"rarity": resolved_rarity,
		"level": locked_level,
		"enhance_level": 0,
		"affix_slots": int(rarity_meta.get("affix_count", 1)),
		"appraised": true,
		"locked": false,
		"base_stats": base_stats,
		"affixes": [],
		"count": 1,
	}

static func create_starter_weapon(
	starter_weapon_id: String,
	override_eq_cfg: Dictionary = {},
	override_jobs_cfg: Dictionary = {}
) -> Dictionary:
	var template: Dictionary = _ItemDB.ITEMS.get(starter_weapon_id, {})
	if template.is_empty():
		return {}
	var is_starter := starter_weapon_id in _ItemDB.STARTER_WEAPON_IDS
	var equip_lv := 0 if is_starter else 1
	var rarity_meta := _EquipmentInstance.get_rarity_meta("common", override_eq_cfg)
	var base_stats := _EquipmentInstance.compute_base_stats(starter_weapon_id, equip_lv, "common", 0, override_eq_cfg, override_jobs_cfg)
	return {
		"instance_id": _IdGen.next_equipment_id(),
		"id": starter_weapon_id,
		"slot": "weapon",
		"rarity": "common",
		"level": equip_lv,
		"enhance_level": 0,
		"affix_slots": int(rarity_meta.get("affix_count", 1)),
		"appraised": true,
		"locked": false,
		"base_stats": base_stats,
		"affixes": [],
		"count": 1,
	}

## A monster drop: random item, quality and potential (AFX-001). `create_instance` alone gives an
## item without potential, for starter gear and tests. `min_rarity` (bosses, BOSS-RWD-001) is the
## lowest quality that can come up; it is not supported together with the override configs.
static func generate_random_equipment(
	player_level: int,
	slot_filter: String = "",
	job_filter: String = "",
	rng: RandomNumberGenerator = null,
	override_eq_cfg: Dictionary = {},
	override_jobs_cfg: Dictionary = {},
	min_rarity: String = ""
) -> Dictionary:
	var gen_rng: RandomNumberGenerator = rng if rng != null else _get_rng(null)
	if override_eq_cfg.is_empty() and override_jobs_cfg.is_empty():
		if not _compiled_ready:
			_ensure_compiled()
		var slot_idx: int = gen_rng.randi() % 7 if slot_filter.is_empty() else _EquipmentInstance.SLOT_ORDER.find(slot_filter)
		if slot_idx < 0:
			slot_idx = gen_rng.randi() % 7
		var bucket: Array
		if slot_idx == 0 and not job_filter.is_empty():
			var norm_job := _JobSystem.normalize_job_id(job_filter)
			bucket = _job_weapon_compiled.get(norm_job, _slot_compiled[0]) as Array
		else:
			bucket = _slot_compiled[slot_idx] as Array
		var bsize: int = bucket.size()
		if bsize == 0:
			return {}
		var tpl: _CompiledTemplate = bucket[0 if bsize == 1 else (gen_rng.randi() % bsize)]
		var r_idx: int = _rarity_count - 1
		# `min_rarity` cuts the lower qualities off; the others keep their weights among each other.
		var first: int = maxi(0, _rarity_ids.find(min_rarity)) if not min_rarity.is_empty() else 0
		var skipped: float = _cum_weights[first - 1] if first > 0 else 0.0
		var r: float = skipped + gen_rng.randf() * (_total_weight - skipped)
		for i in range(first, _rarity_count):
			if r < _cum_weights[i]:
				r_idx = i
				break
		var locked_level: int = player_level if player_level > 1 else 1
		return _Appraisal.roll_drop(_build_fast_instance(tpl, locked_level, _rarity_ids[r_idx], _rarity_mults[r_idx], _rarity_affixes[r_idx]), gen_rng)

	var slot_id := slot_filter if (slot_filter in _EquipmentInstance.SLOT_ORDER) else _EquipmentInstance.SLOT_ORDER[gen_rng.randi() % _EquipmentInstance.SLOT_ORDER.size()]
	var candidates: Array[String] = []
	var src_ids: Array[String] = _ItemDB.V2_WEAPON_IDS if slot_id == "weapon" else _ItemDB.V2_ARMOR_ACCESSORY_IDS
	var norm_j := _JobSystem.normalize_job_id(job_filter) if (slot_id == "weapon" and not job_filter.is_empty()) else ""
	for tid: String in src_ids:
		var info: Dictionary = _ItemDB.ITEMS.get(tid, {})
		if str(info.get("slot", "")) != slot_id:
			continue
		if slot_id == "weapon" and not norm_j.is_empty() and norm_j != "novice" and str(info.get("job_limit", "")) != norm_j:
			continue
		candidates.append(tid)
	if candidates.is_empty():
		return {}
	return _Appraisal.roll_drop(create_instance(candidates[gen_rng.randi() % candidates.size()], player_level, "", gen_rng, override_eq_cfg, override_jobs_cfg), gen_rng, override_eq_cfg)
