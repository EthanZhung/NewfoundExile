class_name SafeMath
extends RefCounted

const MAX_SAFE_INT := 9007199254740991

static func is_finite_number(v: Variant) -> bool:
	var t := typeof(v)
	if t == TYPE_INT:
		return true
	if t == TYPE_FLOAT:
		var f := float(v)
		return not is_nan(f) and not is_inf(f)
	return false

static func safe_non_negative(v: int) -> int:
	return clampi(v, 0, MAX_SAFE_INT)

static func safe_add(a: int, b: int) -> int:
	if a >= 0 and b >= 0:
		if a >= MAX_SAFE_INT or b >= MAX_SAFE_INT:
			return MAX_SAFE_INT
		if a > MAX_SAFE_INT - b:
			return MAX_SAFE_INT
		return a + b
	if a <= 0 and b <= 0:
		return 0
	return clampi(a + b, 0, MAX_SAFE_INT)

@warning_ignore("integer_division")
static func safe_mul(a: int, b: int) -> int:
	if a == 0 or b == 0:
		return 0
	if (a < 0) != (b < 0):
		return 0
	if a < 0:
		if a <= -MAX_SAFE_INT or b <= -MAX_SAFE_INT:
			return MAX_SAFE_INT
		var ua := -a
		var ub := -b
		if ua > MAX_SAFE_INT / ub:
			return MAX_SAFE_INT
		return ua * ub
	if a >= MAX_SAFE_INT or b >= MAX_SAFE_INT:
		return MAX_SAFE_INT
	if a > MAX_SAFE_INT / b:
		return MAX_SAFE_INT
	return a * b

static func pow2_clamped(exp_val: int, max_val: int = MAX_SAFE_INT) -> int:
	var cap := clampi(max_val, 0, MAX_SAFE_INT)
	if exp_val <= 0:
		return mini(1, cap)
	if exp_val >= 53:
		return cap
	return mini(1 << exp_val, cap)

@warning_ignore("integer_division")
static func enhance_cost(target_level: int, base_stones: int = 1, base_gold: int = 100, double_step: int = 10) -> Dictionary:
	var lvl := maxi(1, target_level)
	var b_stones := maxi(1, base_stones)
	var b_gold := maxi(0, base_gold)
	var step := maxi(1, double_step)
	var k: int = (lvl - 1) / step
	var mult := pow2_clamped(k)
	var stones := safe_mul(b_stones, mult)
	var gold := safe_mul(b_gold, mult)
	var capped := k >= 53 or mult >= MAX_SAFE_INT or stones >= MAX_SAFE_INT or (b_gold > 0 and gold >= MAX_SAFE_INT)
	return {
		"stones": stones,
		"gold": gold,
		"tier_index": k,
		"capped": capped,
	}

static func monster_hp_for_level(base_hp: float, level: int, linear_rate: float = 0.15, exp_base: float = 1.03) -> int:
	var lvl := maxi(1, level)
	if not is_finite_number(base_hp) or base_hp <= 0.0:
		return 1
	var lin := linear_rate if (is_finite_number(linear_rate) and linear_rate >= 0.0) else 0.0
	var exp_b := exp_base if (is_finite_number(exp_base) and exp_base >= 1.0) else 1.0
	var linear_factor := 1.0 + float(lvl - 1) * lin
	var exp_factor := pow(exp_b, float(lvl))
	if is_nan(exp_factor) or is_inf(exp_factor):
		return MAX_SAFE_INT
	var raw := base_hp * linear_factor * exp_factor
	if is_nan(raw):
		return 1
	if is_inf(raw) or raw >= float(MAX_SAFE_INT):
		return MAX_SAFE_INT
	if raw < 1.0:
		return 1
	return clampi(roundi(raw), 1, MAX_SAFE_INT)

static func equipment_scaled_stat(lv0_val: float, equip_level: int, level_rate: float = 0.08, rarity_mult: float = 1.0, enhance_mult: float = 1.0) -> int:
	if not is_finite_number(lv0_val) or lv0_val <= 0.0:
		return 0
	if not is_finite_number(level_rate) or level_rate < 0.0:
		return 0
	if not is_finite_number(rarity_mult) or rarity_mult <= 0.0:
		return 0
	if not is_finite_number(enhance_mult) or enhance_mult <= 0.0:
		return 0
	var lvl := maxi(0, equip_level)
	var raw := lv0_val * (1.0 + float(lvl) * level_rate) * rarity_mult * enhance_mult
	if is_nan(raw) or raw <= 0.0:
		return 0
	if is_inf(raw) or raw >= float(MAX_SAFE_INT):
		return MAX_SAFE_INT
	return clampi(roundi(raw), 0, MAX_SAFE_INT)

static func validate_probability_weights(weights: Array, expected_sum: float = 100.0, tolerance: float = 0.01) -> bool:
	if weights.is_empty():
		return false
	if not is_finite_number(expected_sum) or expected_sum <= 0.0:
		return false
	if not is_finite_number(tolerance) or tolerance < 0.0:
		return false
	var total := 0.0
	for w in weights:
		if not is_finite_number(w):
			return false
		var wf := float(w)
		if wf <= 0.0:
			return false
		total += wf
	if is_nan(total) or is_inf(total):
		return false
	return absf(total - expected_sum) <= tolerance
