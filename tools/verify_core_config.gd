extends SceneTree

const _SafeMath = preload("res://scripts/core/safe_math.gd")

var _checks := 0
var _failures := 0

func _initialize() -> void:
	_run.call_deferred()
	create_timer(30.0).timeout.connect(func():
		printerr("[FAIL] Core config verification timed out")
		quit(1)
	)

func _check(ok: bool, context: String) -> void:
	_checks += 1
	if not ok:
		_failures += 1
		printerr("[FAIL] %s" % context)

func _run() -> void:
	await process_frame
	_test_safe_math()
	_test_game_config()
	print("VERIFY_CORE_CONFIG %d checks, %d failures" % [_checks, _failures])
	quit(0 if _failures == 0 else 1)

func _test_safe_math() -> void:
	var max_safe: int = _SafeMath.MAX_SAFE_INT
	_check(max_safe == 9007199254740991, "MAX_SAFE_INT equals 2^53 - 1")
	_check(_SafeMath.is_finite_number(0) and _SafeMath.is_finite_number(42) and _SafeMath.is_finite_number(-7.5),
		"is_finite_number accepts finite int and float")
	_check(not _SafeMath.is_finite_number(NAN) and not _SafeMath.is_finite_number(INF) and not _SafeMath.is_finite_number(-INF),
		"is_finite_number rejects NaN and Inf")
	_check(not _SafeMath.is_finite_number("123") and not _SafeMath.is_finite_number(null) and not _SafeMath.is_finite_number(true),
		"is_finite_number rejects non-numeric types")

	_check(_SafeMath.safe_non_negative(-50) == 0 and _SafeMath.safe_non_negative(123) == 123
		and _SafeMath.safe_non_negative(max_safe + 1000) == max_safe,
		"safe_non_negative clamps into [0, MAX_SAFE_INT]")

	_check(_SafeMath.safe_add(10, 25) == 35 and _SafeMath.safe_add(-5, -10) == 0 and _SafeMath.safe_add(10, -25) == 0,
		"safe_add handles normal and negative inputs")
	_check(_SafeMath.safe_add(max_safe, 1) == max_safe and _SafeMath.safe_add(9223372036854775807, 9223372036854775807) == max_safe,
		"safe_add clamps overflow without int64 wrap")

	_check(_SafeMath.safe_mul(6, 7) == 42 and _SafeMath.safe_mul(0, max_safe) == 0 and _SafeMath.safe_mul(-5, 10) == 0,
		"safe_mul handles normal, zero, and negative inputs")
	_check(_SafeMath.safe_mul(max_safe, 2) == max_safe and _SafeMath.safe_mul(1000000000, 1000000000) == max_safe,
		"safe_mul clamps overflow without int64 wrap")

	_check(_SafeMath.pow2_clamped(-1) == 1, "pow2_clamped(-1) returns 1")
	_check(_SafeMath.pow2_clamped(0) == 1, "pow2_clamped(0) returns 1")
	_check(_SafeMath.pow2_clamped(10) == 1024, "pow2_clamped(10) returns 1024")
	_check(_SafeMath.pow2_clamped(52) == 4503599627370496 and _SafeMath.pow2_clamped(52) > 0,
		"pow2_clamped(52) returns 2^52 without wrap")
	_check(_SafeMath.pow2_clamped(60) == max_safe and _SafeMath.pow2_clamped(60) > 0,
		"pow2_clamped(60) clamps to MAX_SAFE_INT")
	_check(_SafeMath.pow2_clamped(999) == max_safe and _SafeMath.pow2_clamped(999) > 0,
		"pow2_clamped(999) clamps to MAX_SAFE_INT")
	_check(_SafeMath.pow2_clamped(10, 500) == 500, "pow2_clamped respects custom max_val")

	var cost_1: Dictionary = _SafeMath.enhance_cost(1)
	var cost_10: Dictionary = _SafeMath.enhance_cost(10)
	var cost_11: Dictionary = _SafeMath.enhance_cost(11)
	var cost_20: Dictionary = _SafeMath.enhance_cost(20)
	var cost_21: Dictionary = _SafeMath.enhance_cost(21)
	var cost_31: Dictionary = _SafeMath.enhance_cost(31)
	var cost_41: Dictionary = _SafeMath.enhance_cost(41)
	var cost_600: Dictionary = _SafeMath.enhance_cost(600)
	_check(int(cost_1["stones"]) == 1 and int(cost_1["gold"]) == 100 and int(cost_1["tier_index"]) == 0 and not bool(cost_1["capped"]),
		"enhance_cost(+1) is 1 stone / 100 gold / tier 0")
	_check(int(cost_10["stones"]) == 1 and int(cost_10["gold"]) == 100 and int(cost_10["tier_index"]) == 0,
		"enhance_cost(+10) stays in tier 0")
	_check(int(cost_11["stones"]) == 2 and int(cost_11["gold"]) == 200 and int(cost_11["tier_index"]) == 1,
		"enhance_cost(+11) doubles to 2 stones / 200 gold")
	_check(int(cost_20["stones"]) == 2 and int(cost_20["gold"]) == 200 and int(cost_20["tier_index"]) == 1,
		"enhance_cost(+20) stays in tier 1")
	_check(int(cost_21["stones"]) == 4 and int(cost_21["gold"]) == 400 and int(cost_21["tier_index"]) == 2,
		"enhance_cost(+21) doubles to 4 stones / 400 gold")
	_check(int(cost_31["stones"]) == 8 and int(cost_31["gold"]) == 800 and int(cost_31["tier_index"]) == 3,
		"enhance_cost(+31) doubles to 8 stones / 800 gold")
	_check(int(cost_41["stones"]) == 16 and int(cost_41["gold"]) == 1600 and int(cost_41["tier_index"]) == 4,
		"enhance_cost(+41) doubles to 16 stones / 1600 gold")
	_check(int(cost_600["stones"]) == max_safe and int(cost_600["gold"]) == max_safe
		and int(cost_600["tier_index"]) == 59 and bool(cost_600["capped"]),
		"enhance_cost(+600) clamps cleanly without wrap")

	var hp_1: int = _SafeMath.monster_hp_for_level(50.0, 1)
	var hp_10: int = _SafeMath.monster_hp_for_level(50.0, 10)
	var hp_150: int = _SafeMath.monster_hp_for_level(50.0, 150)
	var hp_1000: int = _SafeMath.monster_hp_for_level(50.0, 1000)
	var hp_5000: int = _SafeMath.monster_hp_for_level(50.0, 5000)
	_check(hp_1 >= 1 and hp_1 < hp_10 and hp_10 < hp_150 and hp_150 <= hp_1000 and hp_1000 <= hp_5000,
		"monster_hp_for_level is positive and monotonic across Lv.1..Lv.5000")
	_check(hp_150 > 50 and hp_150 < max_safe, "monster_hp_for_level(50, 150) is finite and in safe range")
	_check(hp_1000 == max_safe and hp_5000 == max_safe, "monster_hp_for_level clamps extreme levels to MAX_SAFE_INT")
	_check(_SafeMath.monster_hp_for_level(NAN, 10) == 1 and _SafeMath.monster_hp_for_level(-10.0, 10) == 1,
		"monster_hp_for_level guards NaN and non-positive base_hp")

	var eq_0: int = _SafeMath.equipment_scaled_stat(16.0, 0, 0.08, 1.0, 1.0)
	var eq_10: int = _SafeMath.equipment_scaled_stat(16.0, 10, 0.08, 1.5, 1.2)
	var eq_150: int = _SafeMath.equipment_scaled_stat(16.0, 150, 0.08, 4.0, 2.0)
	var eq_extreme: int = _SafeMath.equipment_scaled_stat(1e12, 150, 0.08, 1e12, 1e12)
	_check(eq_0 == 16 and eq_10 == roundi(16.0 * 1.8 * 1.5 * 1.2) and eq_150 == roundi(16.0 * 13.0 * 4.0 * 2.0),
		"equipment_scaled_stat computes unified roundi values at Lv.0, Lv.10, Lv.150")
	_check(eq_extreme == max_safe, "equipment_scaled_stat clamps extreme multipliers to MAX_SAFE_INT")
	_check(_SafeMath.equipment_scaled_stat(NAN, 10) == 0
		and _SafeMath.equipment_scaled_stat(16.0, 10, 0.08, NAN, 1.0) == 0
		and _SafeMath.equipment_scaled_stat(16.0, 10, 0.08, -1.0, 1.0) == 0
		and _SafeMath.equipment_scaled_stat(16.0, 10, 0.08, 1.0, INF) == 0,
		"equipment_scaled_stat guards NaN, Inf, and negative inputs")

	_check(_SafeMath.validate_probability_weights([55, 25, 12, 5, 2, 0.8, 0.2]),
		"validate_probability_weights accepts exact rarity distribution summing to 100")
	_check(not _SafeMath.validate_probability_weights([50, 50, -1, 1]),
		"validate_probability_weights rejects negative weights")
	_check(not _SafeMath.validate_probability_weights([50, 50, 0]),
		"validate_probability_weights rejects zero weights")
	_check(not _SafeMath.validate_probability_weights([50, NAN, 50]),
		"validate_probability_weights rejects NaN weights")
	_check(not _SafeMath.validate_probability_weights([50, 40]),
		"validate_probability_weights rejects sum outside tolerance")
	_check(not _SafeMath.validate_probability_weights([]),
		"validate_probability_weights rejects empty array")

func _test_game_config() -> void:
	var game_config: Node = root.get_node_or_null("GameConfig")
	_check(game_config != null, "GameConfig autoload is registered on root")
	if game_config == null:
		return

	var all_json_exist := true
	for filename: String in game_config.DOMAIN_FILES.values():
		if not FileAccess.file_exists(game_config.DEFAULT_BASE_DIR.path_join(filename)):
			all_json_exist = false
			break
	_check(all_json_exist, "All 6 JSON config files exist under res://data/config")

	if all_json_exist:
		var ok: bool = game_config.reload_all()
		_check(ok and not game_config.has_errors() and game_config.get_load_errors().is_empty(),
			"GameConfig.reload_all() succeeds with zero errors across all 6 domains")
		for domain: String in game_config.DOMAIN_FILES.keys():
			_check(not game_config.is_using_fallback(domain),
				"Domain '%s' loads from JSON without fallback" % domain)

		var jobs_sec: Dictionary = game_config.get_section("jobs")
		var jobs_map: Dictionary = jobs_sec.get("jobs", {})
		_check(jobs_map.size() == 7, "jobs_config defines 7 jobs (novice + 6 classes)")

		var eq_sec: Dictionary = game_config.get_section("equipment")
		var slots_map: Dictionary = eq_sec.get("slots", {})
		var rarities: Variant = eq_sec.get("rarities", [])
		var affixes: Variant = eq_sec.get("potential_affixes", [])
		_check(slots_map.size() == 7, "equipment_config defines 7 slots")
		_check(rarities is Array and (rarities as Array).size() == 7, "equipment_config defines 7 rarities")
		_check(affixes is Array and (affixes as Array).size() == 21, "equipment_config defines 21 expanded potential affixes (18 spec rows incl. 4 elemental resists)")

		var skills_sec: Dictionary = game_config.get_section("skills")
		var skills_map: Dictionary = skills_sec.get("skills", {})
		_check(skills_map.size() == 26, "skills_config defines 26 skills")

		var world_sec: Dictionary = game_config.get_section("world")
		var regions: Variant = world_sec.get("regions", [])
		var total_wild_maps := 0
		if regions is Array:
			for reg in (regions as Array):
				if reg is Dictionary and (reg as Dictionary).get("wild_maps", null) is Array:
					total_wild_maps += ((reg as Dictionary)["wild_maps"] as Array).size()
		_check(regions is Array and (regions as Array).size() == 6 and total_wild_maps == 18,
			"world_config defines 6 regions and 18 wild maps")

		var expiry: float = float(game_config.get_value("loot", "ground_expiry_sec", -1.0))
		_check(is_equal_approx(expiry, 30.0), "loot_config ground_expiry_sec is 30.0")
		_check(int(game_config.get_value("combat", "max_level", -1)) == 150,
			"get_value dot-path reads combat.max_level == 150")
		_check(str(game_config.get_value("combat", "does.not.exist", "sentinel")) == "sentinel",
			"get_value returns default_val on missing path")

	_test_fault_tolerance(game_config)

	if all_json_exist:
		var restored: bool = game_config.reload_all()
		_check(restored and not game_config.has_errors(), "GameConfig restores cleanly from res://data/config")
		var start_usec := Time.get_ticks_usec()
		for _i in range(100):
			game_config.reload_all()
		var elapsed_usec := Time.get_ticks_usec() - start_usec
		var avg_load_ms := float(elapsed_usec) / 1000.0 / 100.0
		print("VERIFY_CORE_CONFIG_PERF avg_load_ms=%.4f runs=100" % avg_load_ms)
		_check(avg_load_ms <= 5.0, "Average config reload time %.4f ms <= 5.0 ms" % avg_load_ms)

func _test_fault_tolerance(game_config: Node) -> void:
	var temp_dir := "user://verify_corrupt_cfg_%d" % Time.get_ticks_usec()
	var abs_dir := ProjectSettings.globalize_path(temp_dir)
	var mk_err := DirAccess.make_dir_recursive_absolute(abs_dir)
	_check(mk_err == OK, "Created temporary fault-tolerance config directory")

	_write_text(temp_dir.path_join("combat_config.json"), "{broken")

	var bad_equipment := {
		"slots": {"weapon": {}, "armor": {}, "pants": {}, "boots": {}, "gloves": {}, "earring": {}, "ring": {}},
		"rarities": [
			{"id": "common", "drop_weight": 80.0},
			{"id": "uncommon", "drop_weight": 30.0},
			{"id": "rare", "drop_weight": 20.0},
			{"id": "epic", "drop_weight": 5.0},
			{"id": "unique", "drop_weight": 2.0},
			{"id": "legendary", "drop_weight": 3.0},
			{"id": "ancient", "drop_weight": -10.0},
		],
		"potential_affixes": [],
		"reforge": {"lock_costs": [1, 2, 6, 18, 54, 162]},
		"enhancement": {"cost_double_step": 10},
	}
	_write_text(temp_dir.path_join("equipment_config.json"), JSON.stringify(bad_equipment))

	for domain: String in ["jobs", "skills", "world"]:
		var src_path: String = game_config.DEFAULT_BASE_DIR.path_join(game_config.DOMAIN_FILES[domain])
		var dst_path: String = temp_dir.path_join(game_config.DOMAIN_FILES[domain])
		_write_text(dst_path, FileAccess.get_file_as_string(src_path))

	var reload_ok: bool = game_config.reload_all(temp_dir)
	var errors: Dictionary = game_config.get_load_errors()
	_check(not reload_ok and game_config.has_errors(),
		"reload_all returns false and sets has_errors on corrupt/missing configs")
	_check(game_config.is_using_fallback("loot") and errors.has("loot"),
		"Missing loot_config.json triggers fallback and records error")
	_check(game_config.is_using_fallback("combat") and errors.has("combat"),
		"Malformed combat_config.json triggers fallback and records error")
	_check(game_config.is_using_fallback("equipment") and errors.has("equipment"),
		"Invalid probability weights in equipment_config.json trigger fallback and record error")
	_check(not game_config.is_using_fallback("jobs")
		and not game_config.is_using_fallback("skills")
		and not game_config.is_using_fallback("world"),
		"Valid sibling domains load without fallback during partial corruption")

	_check(int(game_config.get_value("combat", "max_level", -1)) == 150,
		"Fallback combat section serves valid max_level == 150")
	_check(is_equal_approx(float(game_config.get_value("loot", "ground_expiry_sec", -1.0)), 30.0),
		"Fallback loot section serves valid ground_expiry_sec == 30.0")
	var fb_rarities: Variant = game_config.get_section("equipment").get("rarities", [])
	_check(fb_rarities is Array and (fb_rarities as Array).size() == 7,
		"Fallback equipment section serves 7 valid rarities")

	_remove_flat_dir(abs_dir)

func _write_text(path: String, content: String) -> void:
	var f := FileAccess.open(path, FileAccess.WRITE)
	if f != null:
		f.store_string(content)

func _remove_flat_dir(abs_dir: String) -> void:
	var dir := DirAccess.open(abs_dir)
	if dir == null:
		return
	dir.list_dir_begin()
	var name := dir.get_next()
	while name != "":
		if not dir.current_is_dir():
			DirAccess.remove_absolute(abs_dir.path_join(name))
		name = dir.get_next()
	dir.list_dir_end()
	DirAccess.remove_absolute(abs_dir)
