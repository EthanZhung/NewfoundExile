extends SceneTree

const _StatCalculator = preload("res://scripts/combat/stat_calculator.gd")
const _CombatResolver = preload("res://scripts/combat/combat_resolver.gd")

var _checks := 0
var _failures := 0

func _initialize() -> void:
	_run.call_deferred()
	create_timer(30.0).timeout.connect(func():
		printerr("[FAIL] Combat math verification timed out")
		quit(1)
	)

func _check(ok: bool, context: String) -> void:
	_checks += 1
	if not ok:
		_failures += 1
		printerr("[FAIL] %s" % context)

func _approx(a: float, b: float, eps: float = 0.0001) -> bool:
	return absf(a - b) <= eps

func _run() -> void:
	await process_frame
	var game_config: Node = root.get_node_or_null("GameConfig")
	_check(game_config != null, "GameConfig autoload is registered on root")
	var combat_cfg: Dictionary = {}
	if game_config != null:
		combat_cfg = game_config.get_section("combat")
	_check(not combat_cfg.is_empty(), "GameConfig returns non-empty combat section")

	_test_stat_calculator(combat_cfg)
	_test_physical_mitigation(combat_cfg)
	_test_hit_evasion(combat_cfg)
	_test_crit_and_resist(combat_cfg)
	_test_elemental_damage(combat_cfg)
	_test_lifesteal_and_invincibility(combat_cfg)
	_test_level_diff(combat_cfg)
	_test_1000_hit_simulation(combat_cfg)
	_test_perf_10k_hits(combat_cfg)

	print("VERIFY_COMBAT_MATH %d checks, %d failures" % [_checks, _failures])
	quit(0 if _failures == 0 else 1)

func _test_stat_calculator(combat_cfg: Dictionary) -> void:
	var base_with_cfg: Dictionary = _StatCalculator.compute_stats({}, combat_cfg)
	var base_no_cfg: Dictionary = _StatCalculator.compute_stats({})
	_check(base_with_cfg == base_no_cfg, "compute_stats with combat_cfg matches pure default call")
	_check(int(base_with_cfg["max_hp"]) == 100 and int(base_with_cfg["hp"]) == 100, "Initial max_hp and hp equal 100")
	_check(int(base_with_cfg["attack"]) == 12 and int(base_with_cfg["defense"]) == 9, "Initial attack=12 and defense=9")
	_check(int(base_with_cfg["hit"]) == 10 and int(base_with_cfg["evasion"]) == 10, "Initial hit=10 and evasion=10")
	_check(_approx(float(base_with_cfg["crit_rate"]), 0.01) and _approx(float(base_with_cfg["crit_damage"]), 0.01), "Initial crit_rate=1% and crit_damage=1%")
	_check(_approx(float(base_with_cfg["crit_multiplier"]), 1.51), "Initial crit_multiplier equals 1.51")
	_check(_approx(float(base_with_cfg["crit_resist"]), 0.01) and _approx(float(base_with_cfg["lifesteal"]), 0.0), "Initial crit_resist=1% and lifesteal=0%")
	_check(_approx(float(base_with_cfg["fire_resist"]), 0.0)
		and _approx(float(base_with_cfg["ice_resist"]), 0.0)
		and _approx(float(base_with_cfg["lightning_resist"]), 0.0)
		and _approx(float(base_with_cfg["poison_resist"]), 0.0), "All 4 initial elemental resists equal 0%")
	_check(_approx(float(base_with_cfg["move_speed"]), 100.0) and _approx(float(base_with_cfg["move_speed_mult"]), 1.0), "Initial move_speed=100 and mult=1.0")
	_check(_approx(float(base_with_cfg["gold_drop_rate"]), 1.0) and _approx(float(base_with_cfg["item_drop_rate"]), 1.0), "Initial gold and item drop rates equal 1.0")

	var scaled_input := {
		"level": 50,
		"allocated_points": {"max_hp": 5, "attack": 10, "defense": 4, "hit": 6, "evasion": 3},
		"flat": {
			"max_hp": 50,
			"attack": 28,
			"defense": 17,
			"hit": 60,
			"evasion": 25,
			"weapon_crit_rate": 0.25,
			"crit_rate": 0.14,
			"crit_damage": 0.85,
			"crit_resist": 0.30,
			"lifesteal": 0.18,
			"fire_resist": 0.35,
			"ice_resist": 0.40,
			"lightning_resist": 0.20,
			"poison_resist": 0.55,
			"move_speed_pct": 0.25,
			"gold_drop_bonus": 1.25,
			"item_drop_bonus": 0.75,
		},
		"pct": {"max_hp": 0.20, "attack": 0.50, "defense": 0.25, "hit": 0.10, "evasion": 0.20},
		"current_hp": 80,
	}
	var s: Dictionary = _StatCalculator.compute_stats(scaled_input, combat_cfg)
	var s_no_cfg: Dictionary = _StatCalculator.compute_stats(scaled_input)
	_check(s == s_no_cfg, "Scaled compute_stats matches with and without combat_cfg")
	_check(int(s["max_hp"]) == 240, "max_hp = round((100 + 50 + 50) * 1.20) = 240")
	_check(int(s["attack"]) == 75, "attack = round((12 + 10 + 28) * 1.50) = 75")
	_check(int(s["defense"]) == 38, "defense = round((9 + 4 + 17) * 1.25) = 38")
	_check(int(s["hit"]) == 110, "hit = round((10 + 30 + 60) * 1.10) = 110")
	_check(int(s["evasion"]) == 60, "evasion = round((10 + 15 + 25) * 1.20) = 60")
	_check(_approx(float(s["crit_rate"]), 0.40), "crit_rate = 0.01 + 0.25 + 0.14 = 0.40")
	_check(_approx(float(s["crit_damage"]), 0.86) and _approx(float(s["crit_multiplier"]), 2.36), "crit_damage=0.86 and crit_multiplier=2.36")
	_check(_approx(float(s["crit_resist"]), 0.31) and _approx(float(s["lifesteal"]), 0.18), "crit_resist=0.31 and lifesteal=0.18")
	_check(_approx(float(s["fire_resist"]), 0.35) and _approx(float(s["ice_resist"]), 0.40)
		and _approx(float(s["lightning_resist"]), 0.20) and _approx(float(s["poison_resist"]), 0.55),
		"All 4 elemental resists preserve exact flat bonuses below cap")
	_check(_approx(float(s["move_speed_mult"]), 1.25) and _approx(float(s["move_speed"]), 125.0), "move_speed scales by 1.25 to 125.0")
	_check(_approx(float(s["gold_drop_rate"]), 2.25) and _approx(float(s["item_drop_rate"]), 1.75), "gold_drop_rate=2.25 and item_drop_rate=1.75")
	_check(int(s["hp"]) == 80, "Increasing max_hp from 100 to 240 keeps current_hp at 80 without auto-healing")

	var shrunk_hp: Dictionary = _StatCalculator.compute_stats({"current_hp": 250}, combat_cfg)
	_check(int(shrunk_hp["hp"]) == 100, "current_hp above max_hp clamps down to max_hp")
	var neg_hp: Dictionary = _StatCalculator.compute_stats({"current_hp": -30}, combat_cfg)
	_check(int(neg_hp["hp"]) == 0, "Negative current_hp clamps to 0")

	var capped_input := {
		"flat": {
			"weapon_crit_rate": 0.50,
			"crit_rate": 1.20,
			"crit_damage": 5.00,
			"crit_resist": 1.80,
			"lifesteal": 2.50,
			"fire_resist": 1.40,
			"ice_resist": 0.95,
			"lightning_resist": 2.00,
			"poison_resist": 0.91,
			"move_speed_pct": 2.00,
			"gold_drop_bonus": 4.00,
			"item_drop_bonus": 3.50,
		},
	}
	var capped: Dictionary = _StatCalculator.compute_stats(capped_input, combat_cfg)
	_check(_approx(float(capped["crit_rate"]), 1.0), "crit_rate caps at 100%")
	_check(_approx(float(capped["crit_damage"]), 5.01) and _approx(float(capped["crit_multiplier"]), 6.51), "crit_damage has no gameplay cap")
	_check(_approx(float(capped["crit_resist"]), 1.0), "crit_resist caps at 100%")
	_check(_approx(float(capped["lifesteal"]), 1.0), "lifesteal caps at 100%")
	_check(_approx(float(capped["fire_resist"]), 0.90) and _approx(float(capped["ice_resist"]), 0.90)
		and _approx(float(capped["lightning_resist"]), 0.90) and _approx(float(capped["poison_resist"]), 0.90),
		"All 4 elemental resists hard-cap at 90%")
	_check(_approx(float(capped["move_speed_mult"]), 1.60) and _approx(float(capped["move_speed"]), 160.0), "move_speed soft-caps at 160%")
	_check(_approx(float(capped["gold_drop_rate"]), 5.0) and _approx(float(capped["item_drop_rate"]), 4.5), "Drop rates remain uncapped")

	var slow: Dictionary = _StatCalculator.compute_stats({"flat": {"move_speed_pct": -1.50}}, combat_cfg)
	_check(_approx(float(slow["move_speed_mult"]), 0.10) and _approx(float(slow["move_speed"]), 10.0), "move_speed_mult floors at 0.10")

	var monster: Dictionary = _StatCalculator.compute_stats({
		"level": 30,
		"base_override": {"max_hp": 800, "attack": 45, "defense": 30, "hit": 90, "evasion": 70, "fire_resist": 0.40},
	}, combat_cfg)
	_check(int(monster["max_hp"]) == 800 and int(monster["attack"]) == 45 and _approx(float(monster["fire_resist"]), 0.40),
		"base_override initializes monster stats cleanly")

func _test_physical_mitigation(combat_cfg: Dictionary) -> void:
	_check(_approx(_CombatResolver.compute_physical_mitigation(0.0, 1, combat_cfg), 0.0), "0 defense gives 0% physical mitigation")
	_check(_approx(_CombatResolver.compute_physical_mitigation(60.0, 1, combat_cfg), 0.50), "Lv.1 def=60 gives exact 50% mitigation")
	_check(_approx(_CombatResolver.compute_physical_mitigation(550.0, 50, combat_cfg), 0.50), "Lv.50 def=550 gives exact 50% mitigation")
	_check(_approx(_CombatResolver.compute_physical_mitigation(1550.0, 150, combat_cfg), 0.50), "Lv.150 def=1550 gives exact 50% mitigation")
	_check(_approx(_CombatResolver.compute_physical_mitigation(4650.0, 150, combat_cfg), 0.75), "Lv.150 def=4650 gives exact 75% mitigation")
	_check(_approx(_CombatResolver.compute_physical_mitigation(550.0, 50, combat_cfg), _CombatResolver.compute_physical_mitigation(550.0, 50)),
		"compute_physical_mitigation matches with and without combat_cfg")

	var min_dmg_res: Dictionary = _CombatResolver.resolve_hit(
		{"level": 1, "attack": 1, "hit": 100, "crit_rate": 0.0, "crit_damage": 0.0},
		{"defense": 1000000, "evasion": 0, "crit_resist": 0.0, "hp": 100},
		{"skill_mult": 0.1},
		{"hit_roll": 0.0, "crit_roll": 0.99},
		combat_cfg
	)
	_check(bool(min_dmg_res["hit"]) and int(min_dmg_res["physical_damage"]) == 1 and int(min_dmg_res["total_damage"]) == 1,
		"Physical damage floors at minimum 1 against extreme defense")

func _test_hit_evasion(combat_cfg: Dictionary) -> void:
	_check(_approx(_CombatResolver.compute_hit_chance(10.0, 10.0, combat_cfg), 0.80), "Equal hit=10 / eva=10 gives exact 0.80")
	_check(_approx(_CombatResolver.compute_hit_chance(250.0, 250.0, combat_cfg), 0.80), "Equal hit=250 / eva=250 gives exact 0.80")
	_check(_approx(_CombatResolver.compute_hit_chance(50000.0, 50000.0, combat_cfg), 0.80), "Equal Lv.150 hit=50000 / eva=50000 gives exact 0.80")
	_check(_approx(_CombatResolver.compute_hit_chance(100.0, 0.0, combat_cfg), 1.00), "Zero evasion gives 1.00 hit chance")
	_check(_approx(_CombatResolver.compute_hit_chance(10.0, 1000000.0, combat_cfg), 0.05), "Extreme evasion floors hit chance at 0.05")
	_check(_approx(_CombatResolver.compute_hit_chance(0.0, 50.0, combat_cfg), 0.05), "Zero hit vs positive evasion floors at 0.05")
	_check(_approx(_CombatResolver.compute_hit_chance(120.0, 80.0, combat_cfg), _CombatResolver.compute_hit_chance(120.0, 80.0)),
		"compute_hit_chance matches with and without combat_cfg")

	var cannot_miss_res: Dictionary = _CombatResolver.resolve_hit(
		{"level": 1, "attack": 20, "hit": 1, "crit_rate": 0.0},
		{"defense": 0, "evasion": 999999, "hp": 100},
		{"cannot_miss": true},
		{"hit_roll": 0.999, "crit_roll": 0.99},
		combat_cfg
	)
	_check(bool(cannot_miss_res["hit"]) and int(cannot_miss_res["physical_damage"]) == 20,
		"cannot_miss ignores high hit_roll and extreme evasion")

func _test_crit_and_resist(combat_cfg: Dictionary) -> void:
	var c1: Dictionary = _CombatResolver.compute_crit_params(0.45, 0.50, 0.15, false, combat_cfg)
	var c1_no_cfg: Dictionary = _CombatResolver.compute_crit_params(0.45, 0.50, 0.15, false)
	_check(c1 == c1_no_cfg, "compute_crit_params matches with and without combat_cfg")
	_check(_approx(float(c1["effective_crit_rate"]), 0.30) and _approx(float(c1["overflow"]), 0.0) and _approx(float(c1["crit_multiplier"]), 2.00),
		"Crit subtraction 45%-15%=30%, overflow=0, mult=2.00")

	var c2: Dictionary = _CombatResolver.compute_crit_params(0.20, 0.40, 0.55, false, combat_cfg)
	_check(_approx(float(c2["effective_crit_rate"]), 0.0) and _approx(float(c2["overflow"]), 0.35) and _approx(float(c2["crit_multiplier"]), 1.55),
		"Crit resist overflow 35% reduces crit_multiplier from 1.90 to 1.55")

	var c3: Dictionary = _CombatResolver.compute_crit_params(0.05, 0.10, 1.00, false, combat_cfg)
	_check(_approx(float(c3["overflow"]), 0.95) and _approx(float(c3["crit_multiplier"]), 1.00),
		"Extreme crit resist overflow floors crit_multiplier at 1.00 (never < 1.00)")

	var c4: Dictionary = _CombatResolver.compute_crit_params(0.0, 0.25, 0.40, true, combat_cfg)
	_check(_approx(float(c4["effective_crit_rate"]), 1.0) and _approx(float(c4["crit_multiplier"]), 1.35),
		"Guaranteed crit forces 100% effective_crit_rate while still applying overflow penalty")

	var gcrit_hit: Dictionary = _CombatResolver.resolve_hit(
		{"level": 10, "attack": 100, "hit": 100, "crit_rate": 0.0, "crit_damage": 0.50},
		{"defense": 0, "evasion": 0, "crit_resist": 0.20, "hp": 500},
		{"guaranteed_crit": true, "skill_mult": 1.0},
		{"hit_roll": 0.0, "crit_roll": 0.9999},
		combat_cfg
	)
	_check(bool(gcrit_hit["is_crit"]) and _approx(float(gcrit_hit["crit_multiplier"]), 1.80) and int(gcrit_hit["physical_damage"]) == 180,
		"Guaranteed crit bypasses crit_roll=0.9999 and applies 1.80x multiplier")

func _test_elemental_damage(combat_cfg: Dictionary) -> void:
	var ratios := {"fire": 0.50, "ice": 0.40, "lightning": 0.30, "poison": 0.20}
	var defender := {"fire_resist": 0.0, "ice_resist": 0.25, "lightning_resist": 0.90, "poison_resist": 1.50}
	var el_res: Dictionary = _CombatResolver.compute_elemental_damage(200.0, ratios, defender, combat_cfg)
	var el_no_cfg: Dictionary = _CombatResolver.compute_elemental_damage(200.0, ratios, defender)
	_check(el_res == el_no_cfg, "compute_elemental_damage matches with and without combat_cfg")
	var bd: Dictionary = el_res["breakdown"]
	_check(int(bd["fire"]) == 100, "Fire 0% resist: floor(200 * 0.50 * 1.00) = 100")
	_check(int(bd["ice"]) == 60, "Ice 25% resist: floor(200 * 0.40 * 0.75) = 60")
	_check(int(bd["lightning"]) == 6, "Lightning 90% resist: floor(200 * 0.30 * 0.10) = 6")
	_check(int(bd["poison"]) == 4, "Poison 150% input resist hard-caps at 90%: floor(200 * 0.20 * 0.10) = 4")
	_check(int(el_res["total"]) == 170, "Total elemental damage equals 100+60+6+4=170")

	var full_hit: Dictionary = _CombatResolver.resolve_hit(
		{"level": 1, "attack": 200, "hit": 100, "crit_rate": 0.0},
		{"defense": 60, "evasion": 0, "crit_resist": 0.0, "hp": 500, "fire_resist": 0.0, "ice_resist": 0.25, "lightning_resist": 0.90, "poison_resist": 1.50},
		{"skill_mult": 1.0, "elements": ratios},
		{"hit_roll": 0.0, "crit_roll": 0.99},
		combat_cfg
	)
	var full_hit_no_cfg: Dictionary = _CombatResolver.resolve_hit(
		{"level": 1, "attack": 200, "hit": 100, "crit_rate": 0.0},
		{"defense": 60, "evasion": 0, "crit_resist": 0.0, "hp": 500, "fire_resist": 0.0, "ice_resist": 0.25, "lightning_resist": 0.90, "poison_resist": 1.50},
		{"skill_mult": 1.0, "elements": ratios},
		{"hit_roll": 0.0, "crit_roll": 0.99}
	)
	_check(full_hit == full_hit_no_cfg, "resolve_hit matches identically with and without combat_cfg")
	_check(int(full_hit["physical_damage"]) == 100 and int(full_hit["elemental_damage"]) == 170 and int(full_hit["total_damage"]) == 270,
		"resolve_hit combines physical(100) + 4-element(170) = 270 total damage")

func _test_lifesteal_and_invincibility(combat_cfg: Dictionary) -> void:
	var overkill: Dictionary = _CombatResolver.resolve_hit(
		{"level": 10, "attack": 500, "hit": 100, "crit_rate": 0.0, "lifesteal": 0.50, "hp": 100, "max_hp": 500},
		{"defense": 0, "evasion": 0, "crit_resist": 0.0, "hp": 40},
		{"skill_mult": 1.0},
		{"hit_roll": 0.0, "crit_roll": 0.99},
		combat_cfg
	)
	_check(int(overkill["total_damage"]) == 500 and int(overkill["effective_hp_lost"]) == 40 and int(overkill["lifesteal_heal"]) == 20,
		"Overkill 500 dmg to 40 HP target heals only from 40 effective HP (20 heal)")

	var capped_heal: Dictionary = _CombatResolver.resolve_hit(
		{"level": 10, "attack": 500, "hit": 100, "crit_rate": 0.0, "lifesteal": 0.50, "hp": 493, "max_hp": 500},
		{"defense": 0, "evasion": 0, "crit_resist": 0.0, "hp": 40},
		{"skill_mult": 1.0},
		{"hit_roll": 0.0, "crit_roll": 0.99},
		combat_cfg
	)
	_check(int(capped_heal["lifesteal_heal"]) == 7, "Lifesteal heal caps at attacker missing HP (max_hp - hp)")

	var full_hp_ls: Dictionary = _CombatResolver.resolve_hit(
		{"level": 10, "attack": 500, "hit": 100, "crit_rate": 0.0, "lifesteal": 1.50, "hp": 500, "max_hp": 500},
		{"defense": 0, "evasion": 0, "crit_resist": 0.0, "hp": 200},
		{"skill_mult": 1.0},
		{"hit_roll": 0.0, "crit_roll": 0.99},
		combat_cfg
	)
	_check(int(full_hp_ls["lifesteal_heal"]) == 0, "Full HP attacker receives 0 lifesteal heal")

	var uncapped_ls_clamp: Dictionary = _CombatResolver.resolve_hit(
		{"level": 10, "attack": 100, "hit": 100, "crit_rate": 0.0, "lifesteal": 1.80, "hp": 10, "max_hp": 500},
		{"defense": 0, "evasion": 0, "crit_resist": 0.0, "hp": 100},
		{"skill_mult": 1.0},
		{"hit_roll": 0.0, "crit_roll": 0.99},
		combat_cfg
	)
	_check(int(uncapped_ls_clamp["lifesteal_heal"]) == 100, "Lifesteal > 100% clamps at 100% of effective HP lost")

	var inv_res: Dictionary = _CombatResolver.resolve_hit(
		{"level": 50, "attack": 1000, "hit": 500, "crit_rate": 1.0, "crit_damage": 2.0, "lifesteal": 1.0, "hp": 10, "max_hp": 500},
		{"defense": 0, "evasion": 0, "crit_resist": 0.0, "hp": 500, "invincible": true},
		{"guaranteed_crit": true, "cannot_miss": true, "elements": {"fire": 0.5}},
		{"hit_roll": 0.0, "crit_roll": 0.0},
		combat_cfg
	)
	_check(bool(inv_res["invincible_blocked"]) and not bool(inv_res["is_crit"])
		and int(inv_res["total_damage"]) == 0 and int(inv_res["effective_hp_lost"]) == 0 and int(inv_res["lifesteal_heal"]) == 0,
		"Invincible target takes 0 damage and grants 0 lifesteal even vs guaranteed crit")

	var miss_res: Dictionary = _CombatResolver.resolve_hit(
		{"level": 10, "attack": 500, "hit": 100, "crit_rate": 1.0, "lifesteal": 1.0, "hp": 10, "max_hp": 500},
		{"defense": 0, "evasion": 100, "crit_resist": 0.0, "hp": 500},
		{"skill_mult": 2.0, "elements": {"fire": 0.5}},
		{"hit_roll": 0.90, "crit_roll": 0.0},
		combat_cfg
	)
	_check(not bool(miss_res["hit"]) and int(miss_res["total_damage"]) == 0
		and int(miss_res["effective_hp_lost"]) == 0 and int(miss_res["lifesteal_heal"]) == 0
		and _approx(float(miss_res["hit_chance"]), 0.80),
		"Miss deals 0 damage, 0 effective HP lost, 0 lifesteal, and reports 0.80 hit_chance")

func _test_level_diff(combat_cfg: Dictionary) -> void:
	var base_monster := {
		"max_hp": 1000,
		"hp": 1000,
		"attack": 100,
		"defense": 200,
		"hit": 150,
		"evasion": 120,
		"crit_rate": 0.30,
		"crit_resist": 0.40,
		"fire_resist": 0.50,
		"ice_resist": 0.35,
		"lightning_resist": 0.20,
		"poison_resist": 0.15,
	}

	var eq: Dictionary = _CombatResolver.apply_level_diff_to_monster(base_monster, 20, 20, combat_cfg)
	_check(eq == base_monster, "Equal level leaves monster stats unchanged")

	var over: Dictionary = _CombatResolver.apply_level_diff_to_monster(base_monster, 21, 20, combat_cfg)
	var over_no_cfg: Dictionary = _CombatResolver.apply_level_diff_to_monster(base_monster, 21, 20)
	_check(over == over_no_cfg, "apply_level_diff_to_monster over-level matches with and without combat_cfg")
	_check(int(over["max_hp"]) == 1100 and int(over["hp"]) == 1100 and int(over["attack"]) == 110,
		"Over-level monster boosts max_hp/hp/attack by +10%")
	_check(int(over["defense"]) == 220 and int(over["hit"]) == 165 and int(over["evasion"]) == 132
		and _approx(float(over["crit_rate"]), 0.33),
		"Over-level monster boosts defense/hit/evasion/crit_rate by +10%")
	_check(_approx(float(over["fire_resist"]), 0.50) and _approx(float(over["ice_resist"]), 0.35)
		and _approx(float(over["lightning_resist"]), 0.20) and _approx(float(over["poison_resist"]), 0.15),
		"Over-level monster leaves all 4 elemental resists strictly unchanged")

	var high_crit := {"max_hp": 100, "crit_rate": 0.95}
	var over_crit: Dictionary = _CombatResolver.apply_level_diff_to_monster(high_crit, 50, 40, combat_cfg)
	_check(_approx(float(over_crit["crit_rate"]), 1.0), "Over-level monster crit_rate clamps to 1.00")

	var under: Dictionary = _CombatResolver.apply_level_diff_to_monster(base_monster, 19, 20, combat_cfg)
	var under_no_cfg: Dictionary = _CombatResolver.apply_level_diff_to_monster(base_monster, 19, 20)
	_check(under == under_no_cfg, "apply_level_diff_to_monster under-level matches with and without combat_cfg")
	_check(int(under["defense"]) == 180 and int(under["evasion"]) == 108 and _approx(float(under["crit_resist"]), 0.36),
		"Under-level monster reduces defense/evasion/crit_resist by -10%")
	_check(int(under["max_hp"]) == 1000 and int(under["attack"]) == 100 and int(under["hit"]) == 150,
		"Under-level monster leaves max_hp/attack/hit unchanged")
	_check(_approx(float(under["fire_resist"]), 0.50) and _approx(float(under["ice_resist"]), 0.35)
		and _approx(float(under["lightning_resist"]), 0.20) and _approx(float(under["poison_resist"]), 0.15),
		"Under-level monster leaves all 4 elemental resists strictly unchanged")
	_check(int(base_monster["defense"]) == 200 and int(base_monster["max_hp"]) == 1000,
		"apply_level_diff_to_monster does not mutate input dictionary")

func _test_1000_hit_simulation(combat_cfg: Dictionary) -> void:
	var attacker: Dictionary = _StatCalculator.compute_stats({
		"level": 50,
		"allocated_points": {"attack": 80, "hit": 20},
		"flat": {"attack": 120, "hit": 90, "weapon_crit_rate": 0.29, "crit_rate": 0.20, "crit_damage": 0.49, "lifesteal": 0.20},
	}, combat_cfg)
	attacker["max_hp"] = 100000
	attacker["hp"] = 1000

	var defender: Dictionary = _StatCalculator.compute_stats({
		"level": 50,
		"base_override": {
			"max_hp": 1000000,
			"defense": 550,
			"evasion": int(attacker["hit"]),
			"crit_resist": 0.10,
			"fire_resist": 0.25,
		},
	}, combat_cfg)

	var rng := RandomNumberGenerator.new()
	rng.seed = 20261207
	var spec := {"skill_mult": 1.0, "elements": {"fire": 0.25}}
	var hits := 0
	var crits := 0
	var total_lifesteal := 0
	var predicted_lifesteal := 0
	var rolls := {"hit_roll": 0.0, "crit_roll": 0.0}

	for _i in range(1000):
		rolls["hit_roll"] = rng.randf()
		rolls["crit_roll"] = rng.randf()
		var res: Dictionary = _CombatResolver.resolve_hit(attacker, defender, spec, rolls, combat_cfg)
		if bool(res["hit"]):
			hits += 1
			if bool(res["is_crit"]):
				crits += 1
			var eff: int = int(res["effective_hp_lost"])
			var heal: int = int(res["lifesteal_heal"])
			total_lifesteal += heal
			predicted_lifesteal += floori(float(eff) * float(attacker["lifesteal"]))

	var hit_rate := float(hits) / 1000.0
	var crit_rate_on_hit := float(crits) / float(maxi(1, hits))
	_check(hit_rate >= 0.76 and hit_rate <= 0.84, "1000-hit simulation equal hit/eva observed hit rate %.3f near 0.80" % hit_rate)
	_check(crit_rate_on_hit >= 0.34 and crit_rate_on_hit <= 0.46, "1000-hit simulation observed crit rate %.3f near 0.40" % crit_rate_on_hit)
	_check(total_lifesteal == predicted_lifesteal and total_lifesteal > 0, "1000-hit cumulative lifesteal %d matches pure prediction %d" % [total_lifesteal, predicted_lifesteal])

func _test_perf_10k_hits(combat_cfg: Dictionary) -> void:
	var attacker: Dictionary = _StatCalculator.compute_stats({
		"level": 100,
		"allocated_points": {"attack": 100, "hit": 50},
		"flat": {"attack": 250, "hit": 200, "weapon_crit_rate": 0.25, "crit_rate": 0.15, "crit_damage": 0.60, "lifesteal": 0.15},
	}, combat_cfg)
	attacker["max_hp"] = 5000
	attacker["hp"] = 500

	var defender: Dictionary = _StatCalculator.compute_stats({
		"level": 100,
		"base_override": {
			"max_hp": 10000,
			"defense": 800,
			"evasion": 400,
			"crit_resist": 0.15,
			"fire_resist": 0.30,
			"ice_resist": 0.20,
		},
	}, combat_cfg)
	var phys_spec := {"skill_mult": 1.6}
	var elem_spec := {"skill_mult": 1.6, "elements": {"fire": 0.20}}
	var rolls := {"hit_roll": 0.25, "crit_roll": 0.10}

	var params = _CombatResolver.compile_params(combat_cfg)
	var _warmup: Dictionary = _CombatResolver.resolve_hit(attacker, defender, elem_spec, rolls, params)
	var samples: Array[float] = []
	var checksum: int = 0
	for _run_idx in range(5):
		var start_usec: int = Time.get_ticks_usec()
		for _i in range(5000):
			var r1: Dictionary = _CombatResolver.resolve_hit(attacker, defender, phys_spec, rolls, params)
			var r2: Dictionary = _CombatResolver.resolve_hit(attacker, defender, elem_spec, rolls, params)
			checksum += int(r1["total_damage"]) + int(r2["total_damage"])
		samples.append(float(Time.get_ticks_usec() - start_usec) / 1000.0)
	samples.sort()
	var median_ms: float = samples[2]
	print("VERIFY_COMBAT_MATH_PERF resolve_10k_p50_ms=%.4f min=%.4f max=%.4f runs=5 hits=10000" % [median_ms, samples[0], samples[4]])
	_check(checksum > 0, "Perf probe produced positive deterministic damage checksum")
	_check(median_ms <= 50.0, "10,000 resolve_hit calls p50 %.4f ms <= 50.0 ms" % median_ms)
