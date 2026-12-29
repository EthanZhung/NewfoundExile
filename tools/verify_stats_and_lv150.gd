extends SceneTree

const StatCalculator = preload("res://scripts/combat/stat_calculator.gd")
const CombatResolver = preload("res://scripts/combat/combat_resolver.gd")
const AccountSaveScript = preload("res://scripts/core/account_save.gd")
const Saves = preload("res://scripts/save_manager.gd")
const Registry = preload("res://scripts/world_registry.gd")
const JobSystemScript = preload("res://scripts/core/job_system.gd")

var slime_script: GDScript
var slime_king_script: GDScript
var game: Node2D
var world: Node2D
var player: CharacterBody2D
var hud: CanvasLayer
var _checks := 0
var _failures := 0

func _initialize() -> void:
	_run.call_deferred()
	create_timer(60.0).timeout.connect(func():
		printerr("[FAIL] Stats and Lv.150 verification timed out")
		_cleanup()
		quit(1)
	)

func _check(ok: bool, context: String) -> void:
	_checks += 1
	if not ok:
		_failures += 1
		printerr("[FAIL] %s" % context)

func _cleanup() -> void:
	if is_instance_valid(game):
		game.free()
	game = null
	world = null
	player = null
	hud = null
	Saves.delete_save()
	Saves.delete_account_save()

func _open_game(account_slot: int = -1) -> void:
	if is_instance_valid(game):
		game.free()
	var main_script := load("res://scripts/main.gd")
	main_script.pending_account_slot = account_slot
	game = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	root.add_child(game)
	world = game.get_node("World")
	player = game.get_node("Player")
	hud = game.get_node("HUD")

func _tap_key(keycode: int) -> void:
	var down := InputEventKey.new()
	down.keycode = keycode as Key
	down.pressed = true
	Input.parse_input_event(down)
	Input.flush_buffered_events()
	var up := InputEventKey.new()
	up.keycode = keycode as Key
	up.pressed = false
	Input.parse_input_event(up)
	Input.flush_buffered_events()

func _level_to(target_lv: int) -> void:
	while player.level < target_lv and player.level < player.get_max_level():
		player.gain_exp(player.get_exp_to_next() - player.exp)

func _run() -> void:
	await process_frame
	slime_script = load("res://scripts/slime.gd")
	slime_king_script = load("res://scripts/slime_king.gd")
	var stamp := Time.get_ticks_usec()
	Saves.save_path = "user://verify_stats_lv150_legacy_%d.json" % stamp
	Saves.account_path = "user://verify_stats_lv150_account_%d.json" % stamp
	Saves.delete_save()
	Saves.delete_account_save()

	_open_game()
	await process_frame

	_test_lv1_to_lv10_and_lv150_cap()
	_test_stat_allocation_and_bounds()
	_test_level_growth()
	_test_live_combat_level_diff_and_defense()
	await _test_account_save_v3_persistence()
	await _test_stat_panel_ui()

	_cleanup()
	print("VERIFY_STATS_AND_LV150 %d checks, %d failures" % [_checks, _failures])
	quit(0 if _failures == 0 else 1)

func _test_lv1_to_lv10_and_lv150_cap() -> void:
	player.reset_new_character()
	_check(player.MAX_LEVEL == 150 and player.get_max_level() == 150, "Player max level is 150")
	var exp_1_to_10 := 0
	for lv in range(1, 10):
		exp_1_to_10 += player.get_exp_to_next(lv)
	_check(exp_1_to_10 > 1800, "Lv.1 to Lv.10 takes more than the old 1800 EXP (PROG-001, got %d)" % exp_1_to_10)

	player.gain_exp(exp_1_to_10)
	_check(player.level == 10 and player.exp == 0 and player.unspent_stat_points == 45,
		"Lv.1->10 grants exact 45 unspent stat points")

	_level_to(149)
	_check(player.level == 149 and player.unspent_stat_points == 148 * 5,
		"Lv.1->149 grants exact 740 unspent stat points")
	var pts_before_150: int = player.unspent_stat_points
	var need_150: int = player.get_exp_to_next()
	player.gain_exp(need_150)
	_check(player.level == 150 and player.exp == 0 and player.unspent_stat_points == pts_before_150 + 5
		and player.unspent_stat_points == 745,
		"Lv.149->150 grants 5 points for 745 total")

	player.gain_exp(1000000)
	_check(player.level == 150 and player.exp == 0 and player.unspent_stat_points == 745,
		"+1,000,000 EXP at Lv.150 grants 0 level, 0 EXP, and 0 stat points")
	_check(hud._exp_lbl.text.begins_with("EXP MAX"),
		"HUD EXP label shows EXP MAX at Lv.150 (got '%s')" % hud._exp_lbl.text)

func _test_stat_allocation_and_bounds() -> void:
	player.reset_new_character()
	_check(player.max_hp == 100 and int(player.computed_stats["attack"]) == 12
		and int(player.computed_stats["defense"]) == 9 and int(player.computed_stats["hit"]) == 10
		and int(player.computed_stats["evasion"]) == 10,
		"Lv.1 unarmed novice matches spec initial stats")

	_check(not player.allocate_stat("attack", 1) and player.unspent_stat_points == 0,
		"allocate_stat fails when unspent_stat_points == 0")

	_level_to(4)
	_check(player.unspent_stat_points == 15, "Lv.1->4 grants 15 stat points")

	_check(not player.allocate_stat("invalid_stat", 1) and player.unspent_stat_points == 15,
		"allocate_stat rejects unknown stat key")
	_check(not player.allocate_stat("attack", 0) and not player.allocate_stat("attack", -3)
		and player.unspent_stat_points == 15,
		"allocate_stat rejects non-positive points")
	_check(not player.allocate_stat("attack", 20) and player.unspent_stat_points == 15,
		"allocate_stat rejects points exceeding unspent pool")

	player.hp = 60
	_check(player.allocate_stat("max_hp", 3), "Allocate +3 points into max_hp")
	_check(player.max_hp == 148 and player.hp == 60, # 100 + 3 levels x 6 + 30
		"Allocating max_hp increases max_hp (+30) without auto-healing current hp (60)")

	_check(player.allocate_stat("attack", 4), "Allocate +4 points into attack")
	_check(player.allocate_stat("defense", 3), "Allocate +3 points into defense")
	_check(player.allocate_stat("hit", 3), "Allocate +3 points into hit")
	_check(player.allocate_stat("evasion", 2), "Allocate +2 points into evasion")
	_check(player.unspent_stat_points == 0, "All 15 points spent cleanly to 0")

	var combat_cfg: Dictionary = root.get_node("GameConfig").get_section("combat")
	var expected: Dictionary = StatCalculator.compute_stats({
		"level": player.level,
		"level_growth": JobSystemScript.get_level_growth("novice"),
		"allocated_points": {"attack": 4, "defense": 3, "max_hp": 3, "hit": 3, "evasion": 2},
		"flat": {},
		"pct": {},
		"current_hp": 60,
	}, combat_cfg)
	_check(int(player.computed_stats["max_hp"]) == int(expected["max_hp"]) and player.max_hp == 148,
		"Allocated max_hp (+30) matches StatCalculator")
	_check(int(player.computed_stats["attack"]) == int(expected["attack"]) and int(player.computed_stats["attack"]) == 18,
		"Allocated attack (+4) matches StatCalculator")
	_check(int(player.computed_stats["defense"]) == int(expected["defense"]) and int(player.computed_stats["defense"]) == 25, # 9 + 0.9 + 3 points x 5
		"Allocated defense (+15) matches StatCalculator")
	_check(int(player.computed_stats["hit"]) == int(expected["hit"]) and int(player.computed_stats["hit"]) == 27,
		"Allocated hit (+15) matches StatCalculator")
	_check(int(player.computed_stats["evasion"]) == int(expected["evasion"]) and int(player.computed_stats["evasion"]) == 22,
		"Allocated evasion (+10) matches StatCalculator")

	for _i in range(5):
		_check(not player.allocate_stat("attack", 1), "Repeated allocation at 0 points returns false")
	_check(player.unspent_stat_points == 0 and int(player.allocated_stats["attack"]) == 4,
		"Repeated allocation at 0 points never goes negative or mutates stats")

## STAT-004: the character itself grows with its level, on top of the free stat points.
func _test_level_growth() -> void:
	var keys: Array[String] = ["max_hp", "attack", "defense", "hit", "evasion"]
	var budget := {"max_hp": 10.0, "attack": 1.0, "defense": 1.0, "hit": 5.0, "evasion": 5.0} # weights in jobs_config, not the free point gains
	var novice: Dictionary = JobSystemScript.get_level_growth("novice")
	for job: String in JobSystemScript.VALID_JOBS:
		var growth: Dictionary = JobSystemScript.get_level_growth(job)
		var worth := 0.0
		var never_lower := true
		for key: String in keys:
			worth += float(growth[key]) / float(budget[key])
			never_lower = never_lower and float(growth[key]) >= float(novice[key])
		_check(is_equal_approx(worth, 1.7 if job == "novice" else 3.0), "%s level growth uses exactly its growth budget (%.2f)" % [job, worth])
		_check(never_lower, "%s grows at least as fast as the novice in every stat, so a job change never lowers one" % job)

		player.reset_new_character()
		player.set_character(job)
		player.level = 1
		player.recalculate_stats()
		var first: Dictionary = player.computed_stats.duplicate(true)
		player.level = 100
		player.recalculate_stats()
		var exact := true
		for key: String in keys:
			exact = exact and absf(float(player.computed_stats[key]) - float(first[key]) - 99.0 * float(growth[key])) <= 0.5001
			exact = exact and int(player.computed_stats["level_bonus"][key]) == roundi(99.0 * float(growth[key])) and int(first["level_bonus"][key]) == 0
		_check(exact, "%s Lv.1 to Lv.100 without any stat point gains 99 x its level growth" % job)
		var again: Dictionary = player.computed_stats.duplicate(true)
		player.recalculate_stats()
		_check(player.computed_stats == again, "%s recalculating does not add the growth twice" % job)

	var before: Dictionary = {}
	player.reset_new_character()
	_level_to(10)
	before = player.computed_stats.duplicate(true)
	_check(player.hp == player.max_hp and player.max_hp == 154, "Leveling up raises max HP and heals to the new maximum")
	player.set_character("mage")
	var kept := true
	for key: String in keys:
		kept = kept and int(player.computed_stats[key]) >= int(before[key])
	_check(kept, "Changing job at Lv.10 lowers no stat")
	_check(StatCalculator.compute_stats({"level": 50}, {})["max_hp"] == 100, "Without level_growth the calculator adds nothing (monsters, summons)")
	var broken: Dictionary = StatCalculator.compute_stats({"level": 50, "level_growth": {"max_hp": -5.0, "attack": NAN}}, {})
	_check(int(broken["max_hp"]) == 100 and int(broken["attack"]) == 12, "Negative or invalid growth is ignored")
	player.reset_new_character()

func _test_live_combat_level_diff_and_defense() -> void:
	game.switch_scene(Registry.SCENE_DUNGEON)
	world._clear_container(world.enemy_container)
	var combat_cfg: Dictionary = root.get_node("GameConfig").get_section("combat")

	player.reset_new_character()
	_level_to(5)
	player.allocate_stat("attack", 20)

	var slime := CharacterBody2D.new()
	slime.set_script(slime_script)
	slime.setup("purple", player.global_position + Vector2(36, 0), world)
	world.enemy_container.add_child(slime)
	slime.set_physics_process(false)

	var base_slime_stats: Dictionary = slime.get_combat_stats(-1)
	var over_slime_stats: Dictionary = slime.get_combat_stats(5)
	_check(int(over_slime_stats["defense"]) == roundi(float(base_slime_stats["defense"]) * 1.10)
		and int(over_slime_stats["attack"]) == roundi(float(base_slime_stats["attack"]) * 1.10)
		and int(over_slime_stats["evasion"]) == roundi(float(base_slime_stats["evasion"]) * 1.10),
		"Over-level monster (Lv.9 vs Lv.5 player) receives +10% level-diff pressure")

	var rolls := {"hit_roll": 0.0, "crit_roll": 0.99}
	var res_over: Dictionary = player.resolve_attack_against(slime, 1.0, {}, rolls)
	var expected_over: Dictionary = CombatResolver.resolve_hit(player.get_combat_stats(), over_slime_stats, {"skill_mult": 1.0}, rolls, combat_cfg)
	_check(res_over["hit"] == expected_over["hit"] and int(res_over["total_damage"]) == int(expected_over["total_damage"]),
		"Player resolve_attack_against over-level slime matches CombatResolver")

	_level_to(15)
	var under_slime_stats: Dictionary = slime.get_combat_stats(15)
	_check(int(under_slime_stats["defense"]) == roundi(float(base_slime_stats["defense"]) * 0.90)
		and int(under_slime_stats["evasion"]) == roundi(float(base_slime_stats["evasion"]) * 0.90),
		"Under-level monster (Lv.9 vs Lv.15 player) receives -10% defense/evasion pressure")

	var res_under: Dictionary = player.resolve_attack_against(slime, 1.0, {}, rolls)
	var expected_under: Dictionary = CombatResolver.resolve_hit(player.get_combat_stats(), under_slime_stats, {"skill_mult": 1.0}, rolls, combat_cfg)
	_check(res_under["hit"] == expected_under["hit"] and int(res_under["total_damage"]) == int(expected_under["total_damage"])
		and int(res_under["total_damage"]) >= int(res_over["total_damage"]),
		"Player resolve_attack_against under-level slime matches CombatResolver and deals >= damage")

	var boss := CharacterBody2D.new()
	boss.set_script(slime_king_script)
	boss.setup("dungeon_king", player.global_position + Vector2(96, 0), world)
	world.enemy_container.add_child(boss)
	boss.set_physics_process(false)
	var boss_base: Dictionary = boss.get_combat_stats(-1)
	var boss_under: Dictionary = boss.get_combat_stats(15)
	_check(int(boss_under["defense"]) == roundi(float(boss_base["defense"]) * 0.90),
		"SlimeKing get_combat_stats applies level-diff pressure")

	player.allocate_stat("defense", 25)
	player.allocate_stat("evasion", 25)
	player.hp = player.max_hp
	player._invuln_timer = 0.0
	var hp_before_miss: int = player.hp
	var miss_res: Dictionary = player.take_combat_hit(under_slime_stats, 1.0, Vector2.ZERO, slime, {"hit_roll": 0.999, "crit_roll": 0.99})
	_check(not bool(miss_res.get("hit", true)) and player.hp == hp_before_miss,
		"take_combat_hit handles evasion miss with 0 HP lost")

	player._invuln_timer = 0.0
	player.base_shield.drain() # SHIELD-001: measure HP mitigation, not the base shield
	var hit_rolls := {"hit_roll": 0.0, "crit_roll": 0.99}
	var expected_in: Dictionary = CombatResolver.resolve_hit(under_slime_stats, player.get_combat_stats(), {"skill_mult": 1.0}, hit_rolls, combat_cfg)
	var hit_res: Dictionary = player.take_combat_hit(under_slime_stats, 1.0, Vector2.ZERO, slime, hit_rolls)
	_check(bool(hit_res.get("hit", false)) and int(hit_res["total_damage"]) == int(expected_in["total_damage"])
		and player.hp == hp_before_miss - int(expected_in["total_damage"]),
		"take_combat_hit applies PoE physical defense mitigation accurately")

	slime.free()
	boss.free()

func _test_account_save_v3_persistence() -> void:
	var acc := AccountSaveScript.create_empty_account()
	var ch := AccountSaveScript.create_character(0, "StatTester", "female")
	ch["current_scene"] = Registry.SCENE_DUNGEON
	ch["tutorial_completed"] = true
	acc["characters"][0] = ch
	acc["active_slot"] = 0
	_check(Saves.save_account(acc), "Seed Account Save v3 slot 0")

	_open_game(0)
	await process_frame

	_level_to(12)
	_check(player.unspent_stat_points == 55, "Loaded account slot 0 Lv.1->12 has 55 unspent points")
	_check(player.allocate_stat("attack", 10) and player.allocate_stat("defense", 8)
		and player.allocate_stat("max_hp", 7) and player.allocate_stat("hit", 5)
		and player.allocate_stat("evasion", 5),
		"Allocate 35 points across all 5 stats")
	player.hp = 123
	var saved_stats: Dictionary = player.computed_stats.duplicate(true)
	saved_stats["hp"] = 123
	_check(game.save_active_account_slot(), "Save active Account Save v3 slot with allocated stats")

	_open_game(0)
	await process_frame

	_check(player.level == 12 and player.unspent_stat_points == 20,
		"Reloaded Account Save v3 preserves level (12) and unspent_stat_points (20)")
	_check(player.allocated_stats == {"attack": 10, "defense": 8, "max_hp": 7, "hit": 5, "evasion": 5},
		"Reloaded Account Save v3 preserves exact allocated_stats")
	_check(player.hp == 123 and player.max_hp == int(saved_stats["max_hp"])
		and int(player.computed_stats["attack"]) == int(saved_stats["attack"])
		and int(player.computed_stats["defense"]) == int(saved_stats["defense"])
		and int(player.computed_stats["hit"]) == int(saved_stats["hit"])
		and int(player.computed_stats["evasion"]) == int(saved_stats["evasion"]),
		"Reloaded Account Save v3 preserves computed_stats and exact hp (123)")

func _test_stat_panel_ui() -> void:
	_check(hud._stat_panel != null and not hud._stat_panel.visible, "StatPanel is instantiated and hidden initially")
	_tap_key(KEY_S)
	await process_frame
	_check(hud._stat_panel.visible and player.ui_modal_open, "Pressing S (toggle_stats) opens StatPanel")

	var shown: Dictionary = hud._stat_panel.get_displayed_values()
	var labels: Dictionary = shown.get("labels", {})
	var required_label_keys: Array[String] = [
		"max_hp", "attack", "defense", "hit", "evasion",
		"crit_rate", "crit_damage", "crit_resist", "lifesteal",
		"element_resists", "move_speed", "gold_drop_rate", "item_drop_rate",
	]
	var all_labels_present := true
	for k: String in required_label_keys:
		if str(labels.get(k, "")).is_empty():
			all_labels_present = false
	_check(all_labels_present, "StatPanel renders all 12 stat groups with non-empty labels")
	_check(int(shown["unspent_points"]) == player.unspent_stat_points
		and int(shown["attack"]) == int(player.computed_stats["attack"])
		and int(shown["defense"]) == int(player.computed_stats["defense"])
		and int(shown["max_hp"]) == int(player.computed_stats["max_hp"])
		and int(shown["hit"]) == int(player.computed_stats["hit"])
		and int(shown["evasion"]) == int(player.computed_stats["evasion"])
		and shown["level_bonus"] == player.computed_stats["level_bonus"]
		and hud._stat_panel._level_bonus_labels["max_hp"].text == "等級 +%d" % int(player.computed_stats["level_bonus"]["max_hp"])
		and is_equal_approx(float(shown["crit_rate"]), float(player.computed_stats["crit_rate"]))
		and is_equal_approx(float(shown["crit_damage"]), float(player.computed_stats["crit_damage"]))
		and is_equal_approx(float(shown["crit_resist"]), float(player.computed_stats["crit_resist"]))
		and is_equal_approx(float(shown["lifesteal"]), float(player.computed_stats["lifesteal"]))
		and is_equal_approx(float(shown["move_speed_mult"]), float(player.computed_stats["move_speed_mult"]))
		and is_equal_approx(float(shown["gold_drop_rate"]), float(player.computed_stats["gold_drop_rate"]))
		and is_equal_approx(float(shown["item_drop_rate"]), float(player.computed_stats["item_drop_rate"])),
		"StatPanel displayed values match player.computed_stats exactly")

	for row: Array in [["max_hp", 10], ["attack", 1], ["defense", 5], ["hit", 5], ["evasion", 5]]:
		var name_lbl: Label = hud._stat_panel._alloc_value_labels[row[0]].get_parent().get_child(0)
		_check(name_lbl.text.ends_with("(+%d)" % row[1]), "Stat row shows what one point adds: %s" % name_lbl.text)

	var atk_btn_1: Button = hud._stat_panel.get_allocate_button("attack", 1)
	var def_btn_5: Button = hud._stat_panel.get_allocate_button("defense", 5)
	_check(atk_btn_1 != null and not atk_btn_1.disabled and def_btn_5 != null and not def_btn_5.disabled,
		"Allocation buttons (+1/+5) are enabled when unspent points >= 5")

	var atk_before: int = int(player.computed_stats["attack"])
	var def_before: int = int(player.computed_stats["defense"])
	var pts_before: int = player.unspent_stat_points
	atk_btn_1.pressed.emit()
	def_btn_5.pressed.emit()
	await process_frame

	var shown_after: Dictionary = hud._stat_panel.get_displayed_values()
	_check(player.unspent_stat_points == pts_before - 6
		and int(player.computed_stats["attack"]) == atk_before + 1
		and int(player.computed_stats["defense"]) == def_before + 25
		and int(shown_after["unspent_points"]) == player.unspent_stat_points
		and int(shown_after["attack"]) == atk_before + 1
		and int(shown_after["defense"]) == def_before + 25,
		"Clicking StatPanel +1/+5 buttons allocates stats and updates displayed values live")

	_tap_key(KEY_S)
	await process_frame
	_check(not hud._stat_panel.visible and not player.ui_modal_open,
		"Pressing S again closes StatPanel cleanly")
