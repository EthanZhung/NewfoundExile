class_name StatCalculator
extends RefCounted

const _SafeMath = preload("res://scripts/core/safe_math.gd")

const ELEMENT_KEYS: PackedStringArray = ["fire", "ice", "lightning", "poison"]

const _EMPTY_DICT := {}

const DEFAULT_INITIAL_STATS := {
	"max_hp": 100,
	"attack": 12,
	"defense": 9,
	"hit": 10,
	"evasion": 10,
	"crit_rate": 0.01,
	"crit_damage": 0.01,
	"crit_resist": 0.01,
	"lifesteal": 0.0,
	"fire_resist": 0.0,
	"ice_resist": 0.0,
	"lightning_resist": 0.0,
	"poison_resist": 0.0,
	"move_speed": 100.0,
	"gold_drop_bonus": 0.0,
	"item_drop_bonus": 0.0,
}

const DEFAULT_STAT_POINT_GAINS := {
	"attack": 1,
	"defense": 1,
	"max_hp": 10,
	"hit": 5,
	"evasion": 5,
}

const DEFAULT_CAPS := {
	"crit_rate": 1.0,
	"crit_resist": 1.0,
	"lifesteal": 1.0,
	"element_resist": 0.9,
	"move_speed_soft_cap": 1.6,
	"crit_multiplier_base": 1.5,
}

const SCALED_STAT_SPECS := [
	{"key": "max_hp", "floor": 1},
	{"key": "attack", "floor": 1},
	{"key": "defense", "floor": 0},
	{"key": "hit", "floor": 0},
	{"key": "evasion", "floor": 0},
]

const CRIT_DAMAGE_MAX := 1000000.0
const MOVE_SPEED_MIN_MULT := 0.1

static func compute_stats(input: Dictionary, combat_cfg: Dictionary = {}) -> Dictionary:
	var cfg_initial: Dictionary = _sub_dict(combat_cfg, "initial_stats")
	var cfg_gains: Dictionary = _sub_dict(combat_cfg, "stat_point_gains")
	var cfg_caps: Dictionary = _sub_dict(combat_cfg, "caps")

	var base_override: Dictionary = _sub_dict(input, "base_override")
	var alloc: Dictionary = _sub_dict(input, "allocated_points")
	var flat: Dictionary = _sub_dict(input, "flat")
	var pct: Dictionary = _sub_dict(input, "pct")
	# STAT-004: what the character itself gains per level above 1 (jobs_config `level_growth`).
	var growth: Dictionary = _sub_dict(input, "level_growth")

	var stats: Dictionary = {}
	stats["level"] = maxi(1, int(input.get("level", 1)))
	var levels_gained: float = float(int(stats["level"]) - 1)
	var level_bonus: Dictionary = {}

	for spec: Dictionary in SCALED_STAT_SPECS:
		var key: String = spec["key"]
		var min_floor: int = int(spec["floor"])
		var base_val: float = _resolve_base(key, base_override, cfg_initial)
		var gain_val: float = maxf(0.0, _resolve_dict_float(cfg_gains, key, float(DEFAULT_STAT_POINT_GAINS[key])))
		var alloc_pts: float = maxf(0.0, _safe_float(alloc.get(key, 0.0), 0.0))
		var flat_val: float = _safe_float(flat.get(key, 0.0), 0.0)
		var pct_val: float = _safe_float(pct.get(key, 0.0), 0.0)
		var level_val: float = levels_gained * maxf(0.0, _resolve_dict_float(growth, key, 0.0))
		level_bonus[key] = roundi(level_val)
		stats[key] = _compute_scaled_int(base_val + level_val, alloc_pts, gain_val, flat_val, pct_val, min_floor)

	stats["level_bonus"] = level_bonus # shown in the stat panel

	var crit_rate_cap: float = clampf(_resolve_dict_float(cfg_caps, "crit_rate", float(DEFAULT_CAPS["crit_rate"])), 0.0, 1.0)
	var crit_resist_cap: float = clampf(_resolve_dict_float(cfg_caps, "crit_resist", float(DEFAULT_CAPS["crit_resist"])), 0.0, 1.0)
	var lifesteal_cap: float = clampf(_resolve_dict_float(cfg_caps, "lifesteal", float(DEFAULT_CAPS["lifesteal"])), 0.0, 1.0)
	var elem_resist_cap: float = clampf(_resolve_dict_float(cfg_caps, "element_resist", float(DEFAULT_CAPS["element_resist"])), 0.0, 0.9)
	var move_speed_cap: float = maxf(MOVE_SPEED_MIN_MULT, _resolve_dict_float(cfg_caps, "move_speed_soft_cap", float(DEFAULT_CAPS["move_speed_soft_cap"])))
	var crit_mult_base: float = maxf(1.0, _resolve_dict_float(cfg_caps, "crit_multiplier_base", float(DEFAULT_CAPS["crit_multiplier_base"])))

	var crit_rate: float = clampf(
		_resolve_base("crit_rate", base_override, cfg_initial)
		+ _safe_float(flat.get("weapon_crit_rate", 0.0), 0.0)
		+ _safe_float(flat.get("crit_rate", 0.0), 0.0),
		0.0,
		crit_rate_cap
	)
	var crit_damage: float = clampf(
		_resolve_base("crit_damage", base_override, cfg_initial)
		+ _safe_float(flat.get("crit_damage", 0.0), 0.0),
		0.0,
		CRIT_DAMAGE_MAX
	)
	var crit_resist: float = clampf(
		_resolve_base("crit_resist", base_override, cfg_initial)
		+ _safe_float(flat.get("crit_resist", 0.0), 0.0),
		0.0,
		crit_resist_cap
	)
	var lifesteal: float = clampf(
		_resolve_base("lifesteal", base_override, cfg_initial)
		+ _safe_float(flat.get("lifesteal", 0.0), 0.0),
		0.0,
		lifesteal_cap
	)

	stats["crit_rate"] = crit_rate
	stats["crit_damage"] = crit_damage
	stats["crit_multiplier"] = crit_mult_base + crit_damage
	stats["crit_resist"] = crit_resist
	stats["lifesteal"] = lifesteal

	for element: String in ELEMENT_KEYS:
		var res_key: String = element + "_resist"
		var res_val: float = _resolve_base(res_key, base_override, cfg_initial) + _safe_float(flat.get(res_key, 0.0), 0.0)
		stats[res_key] = clampf(res_val, 0.0, elem_resist_cap)

	var base_move_speed: float = maxf(0.0, _resolve_base("move_speed", base_override, cfg_initial))
	var move_speed_pct: float = _safe_float(flat.get("move_speed_pct", 0.0), 0.0)
	var move_speed_mult: float = clampf(1.0 + move_speed_pct, MOVE_SPEED_MIN_MULT, move_speed_cap)
	stats["move_speed_mult"] = move_speed_mult
	stats["move_speed"] = base_move_speed * move_speed_mult

	var gold_bonus: float = _resolve_base("gold_drop_bonus", base_override, cfg_initial) + _safe_float(flat.get("gold_drop_bonus", 0.0), 0.0)
	var item_bonus: float = _resolve_base("item_drop_bonus", base_override, cfg_initial) + _safe_float(flat.get("item_drop_bonus", 0.0), 0.0)
	stats["gold_drop_bonus"] = gold_bonus
	stats["item_drop_bonus"] = item_bonus
	stats["gold_drop_rate"] = maxf(0.0, 1.0 + gold_bonus)
	stats["item_drop_rate"] = maxf(0.0, 1.0 + item_bonus)

	var final_max_hp: int = int(stats["max_hp"])
	if input.has("current_hp"):
		stats["hp"] = clampi(int(input["current_hp"]), 0, final_max_hp)
	else:
		stats["hp"] = final_max_hp

	return stats

static func _sub_dict(src: Dictionary, key: String) -> Dictionary:
	if src.is_empty():
		return _EMPTY_DICT
	var v: Variant = src.get(key, null)
	if v is Dictionary:
		return v as Dictionary
	return _EMPTY_DICT

static func _safe_float(v: Variant, fallback: float) -> float:
	if not _SafeMath.is_finite_number(v):
		return fallback
	return float(v)

static func _resolve_dict_float(d: Dictionary, key: String, fallback: float) -> float:
	if d.is_empty() or not d.has(key):
		return fallback
	return _safe_float(d[key], fallback)

static func _resolve_base(key: String, base_override: Dictionary, cfg_initial: Dictionary) -> float:
	var default_val: float = float(DEFAULT_INITIAL_STATS[key])
	if not base_override.is_empty() and base_override.has(key):
		return _safe_float(base_override[key], default_val)
	if not cfg_initial.is_empty() and cfg_initial.has(key):
		return _safe_float(cfg_initial[key], default_val)
	return default_val

static func _compute_scaled_int(base_val: float, alloc_pts: float, gain_val: float, flat_val: float, pct_val: float, min_floor: int) -> int:
	var combined: float = base_val + alloc_pts * gain_val + flat_val
	var mult: float = maxf(0.0, 1.0 + pct_val)
	var raw: float = combined * mult
	if is_nan(raw) or raw <= 0.0:
		return min_floor
	if is_inf(raw) or raw >= float(_SafeMath.MAX_SAFE_INT):
		return _SafeMath.MAX_SAFE_INT
	return maxi(min_floor, _SafeMath.safe_non_negative(roundi(raw)))
