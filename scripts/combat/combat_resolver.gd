class_name CombatResolver
extends RefCounted

const _SafeMath = preload("res://scripts/core/safe_math.gd")

const ELEMENT_KEYS: PackedStringArray = ["fire", "ice", "lightning", "poison"]

const _ELEMENT_RESIST_KEYS := {
	"fire": "fire_resist",
	"ice": "ice_resist",
	"lightning": "lightning_resist",
	"poison": "poison_resist",
}

const _EMPTY_DICT := {}
const _MAX_SAFE_INT: int = _SafeMath.MAX_SAFE_INT
const _MAX_SAFE_FLOAT: float = float(_SafeMath.MAX_SAFE_INT)
const _FLOOR_EPS := 1e-9

const _OVER_LEVEL_INT_SPECS := [
	{"key": "max_hp", "floor": 1},
	{"key": "hp", "floor": 0},
	{"key": "attack", "floor": 1},
	{"key": "defense", "floor": 0},
	{"key": "hit", "floor": 0},
	{"key": "evasion", "floor": 0},
]

const _UNDER_LEVEL_INT_KEYS: PackedStringArray = ["defense", "evasion"]

const DEFAULT_DEFENSE_LEVEL_FACTOR := 10.0
const DEFAULT_DEFENSE_FLAT_OFFSET := 50.0
const DEFAULT_EVASION_WEIGHT := 0.25
const DEFAULT_OVER_LEVEL_BONUS := 0.10
const DEFAULT_UNDER_LEVEL_PENALTY := 0.10
const DEFAULT_HIT_RATE_MIN := 0.05
const DEFAULT_HIT_RATE_MAX := 1.0
const DEFAULT_CRIT_RATE_CAP := 1.0
const DEFAULT_CRIT_RESIST_CAP := 1.0
const DEFAULT_CRIT_MULT_BASE := 1.5
const DEFAULT_CRIT_MULT_MIN := 1.0
const DEFAULT_ELEMENT_RESIST_CAP := 0.9
const DEFAULT_LIFESTEAL_CAP := 1.0

class CombatParams extends RefCounted:
	var min_hit: float = DEFAULT_HIT_RATE_MIN
	var max_hit: float = DEFAULT_HIT_RATE_MAX
	var eva_weight: float = DEFAULT_EVASION_WEIGHT
	var def_lv_factor: float = DEFAULT_DEFENSE_LEVEL_FACTOR
	var def_flat: float = DEFAULT_DEFENSE_FLAT_OFFSET
	var crit_rate_cap: float = DEFAULT_CRIT_RATE_CAP
	var crit_resist_cap: float = DEFAULT_CRIT_RESIST_CAP
	var base_crit_mult: float = DEFAULT_CRIT_MULT_BASE
	var min_crit_mult: float = DEFAULT_CRIT_MULT_MIN
	var elem_resist_cap: float = DEFAULT_ELEMENT_RESIST_CAP
	var ls_cap: float = DEFAULT_LIFESTEAL_CAP

static var _default_params: CombatParams = CombatParams.new()

static func compile_params(combat_cfg: Dictionary = {}) -> CombatParams:
	if combat_cfg.is_empty():
		return _default_params
	var p := CombatParams.new()
	var caps: Dictionary = _sub_dict(combat_cfg, "caps")
	var formulas: Dictionary = _sub_dict(combat_cfg, "formulas")
	p.min_hit = clampf(_dict_float(caps, "hit_rate_min", DEFAULT_HIT_RATE_MIN), 0.0, 1.0)
	p.max_hit = clampf(_dict_float(caps, "hit_rate_max", DEFAULT_HIT_RATE_MAX), p.min_hit, 1.0)
	p.crit_rate_cap = clampf(_dict_float(caps, "crit_rate", DEFAULT_CRIT_RATE_CAP), 0.0, 1.0)
	p.crit_resist_cap = clampf(_dict_float(caps, "crit_resist", DEFAULT_CRIT_RESIST_CAP), 0.0, 1.0)
	p.base_crit_mult = maxf(1.0, _dict_float(caps, "crit_multiplier_base", DEFAULT_CRIT_MULT_BASE))
	p.min_crit_mult = maxf(1.0, _dict_float(caps, "crit_multiplier_min", DEFAULT_CRIT_MULT_MIN))
	p.elem_resist_cap = clampf(_dict_float(caps, "element_resist", DEFAULT_ELEMENT_RESIST_CAP), 0.0, 0.9)
	p.ls_cap = clampf(_dict_float(caps, "lifesteal", DEFAULT_LIFESTEAL_CAP), 0.0, 1.0)
	p.eva_weight = maxf(0.0, _dict_float(formulas, "evasion_weight", DEFAULT_EVASION_WEIGHT))
	p.def_lv_factor = maxf(0.0, _dict_float(formulas, "defense_level_factor", DEFAULT_DEFENSE_LEVEL_FACTOR))
	p.def_flat = maxf(0.0, _dict_float(formulas, "defense_flat_offset", DEFAULT_DEFENSE_FLAT_OFFSET))
	return p

static func apply_level_diff_to_monster(monster_stats: Dictionary, monster_level: int, player_level: int, combat_cfg: Dictionary = {}) -> Dictionary:
	var out: Dictionary = monster_stats.duplicate(true)
	var m_lv: int = maxi(1, monster_level)
	var p_lv: int = maxi(1, player_level)
	if m_lv == p_lv:
		return out

	var formulas: Dictionary = _sub_dict(combat_cfg, "formulas")
	var caps: Dictionary = _sub_dict(combat_cfg, "caps")

	if m_lv > p_lv:
		var bonus: float = maxf(0.0, _dict_float(formulas, "over_level_monster_bonus", DEFAULT_OVER_LEVEL_BONUS))
		var mult: float = 1.0 + bonus
		for spec: Dictionary in _OVER_LEVEL_INT_SPECS:
			var key: String = spec["key"]
			if out.has(key):
				out[key] = _scale_int_stat(float(out[key]), mult, int(spec["floor"]))
		if out.has("hp") and out.has("max_hp"):
			out["hp"] = clampi(int(out["hp"]), 0, int(out["max_hp"]))
		if out.has("crit_rate"):
			var crit_cap: float = clampf(_dict_float(caps, "crit_rate", DEFAULT_CRIT_RATE_CAP), 0.0, 1.0)
			out["crit_rate"] = clampf(_finite_float(out["crit_rate"], 0.0) * mult, 0.0, crit_cap)
		return out

	var penalty: float = clampf(_dict_float(formulas, "under_level_monster_resist_penalty", DEFAULT_UNDER_LEVEL_PENALTY), 0.0, 1.0)
	var reduce_mult: float = 1.0 - penalty
	for key: String in _UNDER_LEVEL_INT_KEYS:
		if out.has(key):
			out[key] = _scale_int_stat(float(out[key]), reduce_mult, 0)
	if out.has("crit_resist"):
		var resist_cap: float = clampf(_dict_float(caps, "crit_resist", DEFAULT_CRIT_RESIST_CAP), 0.0, 1.0)
		out["crit_resist"] = clampf(_finite_float(out["crit_resist"], 0.0) * reduce_mult, 0.0, resist_cap)
	return out

static func compute_physical_mitigation(defense: float, attacker_level: int, combat_cfg: Dictionary = {}) -> float:
	var def: float = defense if (defense > 0.0 and defense < INF) else 0.0
	var lv: int = maxi(1, attacker_level)
	var level_factor: float = DEFAULT_DEFENSE_LEVEL_FACTOR
	var flat_offset: float = DEFAULT_DEFENSE_FLAT_OFFSET
	if not combat_cfg.is_empty():
		var formulas: Dictionary = _sub_dict(combat_cfg, "formulas")
		level_factor = maxf(0.0, _dict_float(formulas, "defense_level_factor", DEFAULT_DEFENSE_LEVEL_FACTOR))
		flat_offset = maxf(0.0, _dict_float(formulas, "defense_flat_offset", DEFAULT_DEFENSE_FLAT_OFFSET))
	var denom: float = def + level_factor * float(lv) + flat_offset
	if denom <= 0.0:
		return 0.0
	return clampf(def / denom, 0.0, 1.0)

static func compute_hit_chance(attacker_hit: float, defender_evasion: float, combat_cfg: Dictionary = {}) -> float:
	var h: float = attacker_hit if (attacker_hit > 0.0 and attacker_hit < INF) else 0.0
	var e: float = defender_evasion if (defender_evasion > 0.0 and defender_evasion < INF) else 0.0
	var min_hit: float = DEFAULT_HIT_RATE_MIN
	var max_hit: float = DEFAULT_HIT_RATE_MAX
	var eva_weight: float = DEFAULT_EVASION_WEIGHT
	if not combat_cfg.is_empty():
		var caps: Dictionary = _sub_dict(combat_cfg, "caps")
		var formulas: Dictionary = _sub_dict(combat_cfg, "formulas")
		min_hit = clampf(_dict_float(caps, "hit_rate_min", DEFAULT_HIT_RATE_MIN), 0.0, 1.0)
		max_hit = clampf(_dict_float(caps, "hit_rate_max", DEFAULT_HIT_RATE_MAX), min_hit, 1.0)
		eva_weight = maxf(0.0, _dict_float(formulas, "evasion_weight", DEFAULT_EVASION_WEIGHT))
	if h <= 0.0:
		return min_hit
	var denom: float = h + e * eva_weight
	if denom <= 0.0:
		return max_hit
	return clampf(h / denom, min_hit, max_hit)

static func compute_crit_params(
	attacker_crit_rate: float,
	attacker_crit_damage: float,
	defender_crit_resist: float,
	guaranteed_crit: bool = false,
	combat_cfg: Dictionary = {}
) -> Dictionary:
	var crit_rate_cap: float = DEFAULT_CRIT_RATE_CAP
	var crit_resist_cap: float = DEFAULT_CRIT_RESIST_CAP
	var base_crit_mult: float = DEFAULT_CRIT_MULT_BASE
	var min_crit_mult: float = DEFAULT_CRIT_MULT_MIN
	if not combat_cfg.is_empty():
		var caps: Dictionary = _sub_dict(combat_cfg, "caps")
		crit_rate_cap = clampf(_dict_float(caps, "crit_rate", DEFAULT_CRIT_RATE_CAP), 0.0, 1.0)
		crit_resist_cap = clampf(_dict_float(caps, "crit_resist", DEFAULT_CRIT_RESIST_CAP), 0.0, 1.0)
		base_crit_mult = maxf(1.0, _dict_float(caps, "crit_multiplier_base", DEFAULT_CRIT_MULT_BASE))
		min_crit_mult = maxf(1.0, _dict_float(caps, "crit_multiplier_min", DEFAULT_CRIT_MULT_MIN))

	var rate: float = clampf(attacker_crit_rate if (attacker_crit_rate > 0.0 and attacker_crit_rate < INF) else 0.0, 0.0, crit_rate_cap)
	var dmg: float = attacker_crit_damage if (attacker_crit_damage > 0.0 and attacker_crit_damage < INF) else 0.0
	var resist: float = clampf(defender_crit_resist if (defender_crit_resist > 0.0 and defender_crit_resist < INF) else 0.0, 0.0, crit_resist_cap)

	var eff_rate: float = 1.0 if guaranteed_crit else clampf(rate - resist, 0.0, 1.0)
	var overflow: float = maxf(0.0, resist - rate)
	var final_mult: float = maxf(min_crit_mult, base_crit_mult + dmg - overflow)
	return {
		"effective_crit_rate": eff_rate,
		"overflow": overflow,
		"crit_multiplier": final_mult,
	}

static func compute_elemental_damage(
	attacker_attack: float,
	element_ratios: Dictionary,
	defender_stats: Dictionary,
	combat_cfg: Dictionary = {}
) -> Dictionary:
	if element_ratios.is_empty():
		return {"breakdown": {}, "total": 0}
	var atk: float = attacker_attack if (attacker_attack > 0.0 and attacker_attack < INF) else 0.0
	var resist_cap: float = DEFAULT_ELEMENT_RESIST_CAP
	if not combat_cfg.is_empty():
		var caps: Dictionary = _sub_dict(combat_cfg, "caps")
		resist_cap = clampf(_dict_float(caps, "element_resist", DEFAULT_ELEMENT_RESIST_CAP), 0.0, 0.9)

	var breakdown: Dictionary = {}
	var out: Dictionary = {}
	var total: int = 0
	for element: String in ELEMENT_KEYS:
		if not element_ratios.has(element):
			continue
		var ratio: float = _finite_float(element_ratios[element], 0.0)
		if ratio <= 0.0:
			continue
		var res_key: String = _ELEMENT_RESIST_KEYS[element]
		var resist: float = clampf(_finite_float(defender_stats.get(res_key, 0.0), 0.0), 0.0, resist_cap)
		var scaled: float = atk * ratio * (1.0 - resist)
		var actual: int = _floor_clamped_int(scaled, 0)
		breakdown[element] = actual
		out[element] = actual
		total = _SafeMath.safe_add(total, actual)
	out["breakdown"] = breakdown
	out["total"] = total
	return out

static func resolve_hit(
	attacker: Dictionary,
	defender: Dictionary,
	attack_spec: Dictionary = {},
	rng_rolls: Dictionary = {},
	combat_cfg: Variant = null
) -> Dictionary:
	if defender.get("invincible", false):
		return {
			"hit": true,
			"is_crit": false,
			"invincible_blocked": true,
			"physical_damage": 0,
			"elemental_damage": 0,
			"elemental_breakdown": {},
			"total_damage": 0,
			"effective_hp_lost": 0,
			"lifesteal_heal": 0,
			"hit_chance": 1.0,
			"crit_multiplier": 1.0,
		}

	var p: CombatParams
	if combat_cfg is CombatParams:
		p = combat_cfg
	elif combat_cfg is Dictionary and not (combat_cfg as Dictionary).is_empty():
		p = compile_params(combat_cfg as Dictionary)
	else:
		p = _default_params

	var cannot_miss: bool = bool(attack_spec.get("cannot_miss", false))
	var hit_chance: float = 1.0
	if not cannot_miss:
		var h: float = float(attacker.get("hit", 0.0))
		if not (h > 0.0 and h < INF):
			hit_chance = p.min_hit
		else:
			var e: float = float(defender.get("evasion", 0.0))
			if not (e > 0.0 and e < INF):
				e = 0.0
			var denom_hit: float = h + e * p.eva_weight
			hit_chance = p.max_hit if denom_hit <= 0.0 else clampf(h / denom_hit, p.min_hit, p.max_hit)
		var hr: Variant = rng_rolls.get("hit_roll")
		if (randf() if hr == null else float(hr)) >= hit_chance:
			return {
				"hit": false,
				"is_crit": false,
				"invincible_blocked": false,
				"physical_damage": 0,
				"elemental_damage": 0,
				"elemental_breakdown": {},
				"total_damage": 0,
				"effective_hp_lost": 0,
				"lifesteal_heal": 0,
				"hit_chance": hit_chance,
				"crit_multiplier": 1.0,
			}

	var def_val: float = float(defender.get("defense", 0.0))
	if not (def_val > 0.0 and def_val < INF):
		def_val = 0.0
	var atk_lv: int = maxi(1, int(attacker.get("level", 1)))
	var denom_def: float = def_val + p.def_lv_factor * float(atk_lv) + p.def_flat
	var phys_mit: float = clampf(def_val / denom_def, 0.0, 1.0) if denom_def > 0.0 else 0.0

	var guaranteed_crit: bool = bool(attack_spec.get("guaranteed_crit", false))
	var atk_crit: float = float(attacker.get("crit_rate", 0.0))
	atk_crit = clampf(atk_crit, 0.0, p.crit_rate_cap) if (atk_crit > 0.0 and atk_crit < INF) else 0.0
	var atk_cdmg: float = float(attacker.get("crit_damage", 0.0))
	if not (atk_cdmg > 0.0 and atk_cdmg < INF):
		atk_cdmg = 0.0
	var def_cresist: float = float(defender.get("crit_resist", 0.0))
	def_cresist = clampf(def_cresist, 0.0, p.crit_resist_cap) if (def_cresist > 0.0 and def_cresist < INF) else 0.0
	var eff_crit: float = 1.0 if guaranteed_crit else clampf(atk_crit - def_cresist, 0.0, 1.0)
	var crit_mult: float = maxf(p.min_crit_mult, p.base_crit_mult + atk_cdmg - maxf(0.0, def_cresist - atk_crit))
	var is_crit: bool = guaranteed_crit
	if not is_crit and eff_crit > 0.0:
		var cr: Variant = rng_rolls.get("crit_roll")
		is_crit = (randf() if cr == null else float(cr)) < eff_crit

	var atk_val: float = float(attacker.get("attack", 0.0))
	if not (atk_val > 0.0 and atk_val < INF):
		atk_val = 0.0
	var skill_mult: float = float(attack_spec.get("skill_mult", 1.0))
	if not (skill_mult >= 0.0 and skill_mult < INF):
		skill_mult = 0.0
	var bp_raw: float = atk_val * skill_mult * (1.0 - phys_mit)
	var base_phys: int = int(bp_raw + _FLOOR_EPS) if (bp_raw >= 1.0 and bp_raw < _MAX_SAFE_FLOAT) else (_MAX_SAFE_INT if bp_raw >= _MAX_SAFE_FLOAT else 1)
	var phys_dmg: int = base_phys
	if is_crit:
		var cr_raw: float = float(base_phys) * crit_mult
		phys_dmg = int(cr_raw + _FLOOR_EPS) if (cr_raw >= 1.0 and cr_raw < _MAX_SAFE_FLOAT) else (_MAX_SAFE_INT if cr_raw >= _MAX_SAFE_FLOAT else 1)

	var elem_dmg: int = 0
	var elem_breakdown: Dictionary = {}
	var elements_v: Variant = attack_spec.get("elements")
	if elements_v is Dictionary and not (elements_v as Dictionary).is_empty():
		var ed: Dictionary = elements_v
		for element_v in ed:
			var res_key_v: Variant = _ELEMENT_RESIST_KEYS.get(element_v)
			if res_key_v == null:
				continue
			var ratio: float = float(ed[element_v])
			if not (ratio > 0.0 and ratio < INF):
				continue
			var resist: float = float(defender.get(res_key_v, 0.0))
			resist = clampf(resist, 0.0, p.elem_resist_cap) if (resist > 0.0 and resist < INF) else 0.0
			var sc: float = atk_val * ratio * (1.0 - resist)
			var actual: int = int(sc + _FLOOR_EPS) if (sc > 0.0 and sc < _MAX_SAFE_FLOAT) else (_MAX_SAFE_INT if sc >= _MAX_SAFE_FLOAT else 0)
			elem_breakdown[element_v] = actual
			elem_dmg = elem_dmg + actual if elem_dmg <= _MAX_SAFE_INT - actual else _MAX_SAFE_INT

	var total_dmg: int = phys_dmg + elem_dmg if phys_dmg <= _MAX_SAFE_INT - elem_dmg else _MAX_SAFE_INT
	var def_hp: int = maxi(0, int(defender.get("hp", total_dmg)))
	var eff_hp: int = mini(total_dmg, def_hp)
	var ls: float = float(attacker.get("lifesteal", 0.0))
	ls = clampf(ls, 0.0, p.ls_cap) if (ls > 0.0 and ls < INF) else 0.0
	var heal: int = 0
	if ls > 0.0 and eff_hp > 0:
		var hrw: float = float(eff_hp) * ls
		heal = int(hrw + _FLOOR_EPS) if hrw < _MAX_SAFE_FLOAT else _MAX_SAFE_INT
		var amh: Variant = attacker.get("max_hp")
		var ahp: Variant = attacker.get("hp")
		if amh != null and ahp != null:
			heal = mini(heal, maxi(0, int(amh) - int(ahp)))

	return {
		"hit": true,
		"is_crit": is_crit,
		"invincible_blocked": false,
		"physical_damage": phys_dmg,
		"elemental_damage": elem_dmg,
		"elemental_breakdown": elem_breakdown,
		"total_damage": total_dmg,
		"effective_hp_lost": eff_hp,
		"lifesteal_heal": heal,
		"hit_chance": hit_chance,
		"crit_multiplier": crit_mult if is_crit else 1.0,
	}

static func _sub_dict(src: Dictionary, key: String) -> Dictionary:
	if src.is_empty():
		return _EMPTY_DICT
	var v: Variant = src.get(key)
	if v is Dictionary:
		return v as Dictionary
	return _EMPTY_DICT

static func _finite_float(v: Variant, fallback: float) -> float:
	if not _SafeMath.is_finite_number(v):
		return fallback
	return float(v)

static func _dict_float(d: Dictionary, key: String, fallback: float) -> float:
	if d.is_empty() or not d.has(key):
		return fallback
	var f: float = float(d[key])
	if is_nan(f) or is_inf(f):
		return fallback
	return f

static func _scale_int_stat(val: float, mult: float, min_floor: int) -> int:
	if is_nan(val) or is_inf(val) or val <= 0.0:
		return min_floor
	var raw: float = val * mult
	if is_nan(raw) or raw <= 0.0:
		return min_floor
	if is_inf(raw) or raw >= _MAX_SAFE_FLOAT:
		return _MAX_SAFE_INT
	return maxi(min_floor, _SafeMath.safe_non_negative(roundi(raw)))

static func _floor_clamped_int(raw: float, min_floor: int) -> int:
	if is_nan(raw) or raw <= 0.0:
		return min_floor
	if is_inf(raw) or raw >= _MAX_SAFE_FLOAT:
		return _MAX_SAFE_INT
	return maxi(min_floor, _SafeMath.safe_non_negative(floori(raw + _FLOOR_EPS)))
