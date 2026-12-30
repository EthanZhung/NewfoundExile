extends SceneTree

const JobSystem = preload("res://scripts/core/job_system.gd")
const AccountSaveScript = preload("res://scripts/core/account_save.gd")
const Saves = preload("res://scripts/save_manager.gd")
const Registry = preload("res://scripts/world_registry.gd")
const BotRosterScript = preload("res://scripts/bot_roster.gd")

var _checks := 0
var _failures := 0
var _game: Node2D = null

func _initialize() -> void:
	_run.call_deferred()
	create_timer(60.0).timeout.connect(func():
		printerr("[FAIL] verify_jobs_four_tiers timed out")
		_cleanup()
		quit(1)
	)

func _check(ok: bool, context: String) -> void:
	_checks += 1
	if not ok:
		_failures += 1
		printerr("[FAIL] %s" % context)

func _cleanup() -> void:
	if is_instance_valid(_game):
		_game.free()
	_game = null
	Saves.delete_save()
	Saves.delete_account_save()

func _level_to(player: Node, target_lv: int) -> void:
	while int(player.level) < target_lv:
		var need: int = int(player.call("get_exp_to_next")) - int(player.exp)
		player.call("gain_exp", maxi(1, need))

func _run() -> void:
	await process_frame
	var stamp := Time.get_ticks_usec()
	Saves.save_path = "user://verify_pr09_legacy_%d.json" % stamp
	Saves.account_path = "user://verify_pr09_account_%d.json" % stamp
	Saves.delete_save()
	Saves.delete_account_save()

	_test_wp001_config_parity()
	_test_job_system_pure_state_machine()
	await _test_live_instructor_flow_and_persistence()
	_test_legacy_v2_migration_skills()

	_cleanup()
	print("VERIFY_JOBS_FOUR_TIERS %d checks, %d failures" % [_checks, _failures])
	quit(0 if _failures == 0 else 1)

func _test_wp001_config_parity() -> void:
	var item_db: Node = root.get_node("ItemDB")
	var gc: Node = root.get_node("GameConfig")
	var cfg_jobs: Dictionary = gc.call("get_section", "jobs")
	var tier_levels: Array[int] = JobSystem.get_tier_levels()
	_check(tier_levels == [10, 30, 60, 100], "jobs_config tier_levels equals [10, 30, 60, 100]")

	var jobs_dict: Dictionary = cfg_jobs.get("jobs", {})
	for job_id: String in JobSystem.VALID_JOBS:
		var cfg_entry: Dictionary = jobs_dict.get(job_id, {})
		var cat_info: Dictionary = item_db.call("get_job_weapon_category", job_id)
		var spec: Dictionary = item_db.call("get_class_spec", job_id)
		_check(
			str(cat_info.get("weapon_category", "")) == str(cfg_entry.get("weapon_category", ""))
			and int(cat_info.get("base_weapon_attack", -1)) == int(cfg_entry.get("base_weapon_attack", -2))
			and absf(float(cat_info.get("base_weapon_crit_rate", -1.0)) - float(cfg_entry.get("base_weapon_crit_rate", -2.0))) < 0.0001
			and int(cat_info.get("base_weapon_hit", -1)) == int(cfg_entry.get("base_weapon_hit", -2))
			and str(spec.get("weapon_category", "")) == str(cfg_entry.get("weapon_category", ""))
			and int(spec.get("base_weapon_attack", -1)) == int(cfg_entry.get("base_weapon_attack", -2))
			and int(spec.get("base_weapon_hit", -1)) == int(cfg_entry.get("base_weapon_hit", -2)),
			"WP-001 config parity holds for job " + job_id
		)

	for job_id: String in JobSystem.ADVANCED_JOBS:
		var starter_id: String = str(item_db.call("get_starter_weapon_for_job", job_id))
		var starter_info: Dictionary = item_db.call("get_item", starter_id)
		var cfg_entry: Dictionary = jobs_dict.get(job_id, {})
		_check(
			starter_id == "starter_" + job_id
			and str(starter_info.get("weapon_category", "")) == str(cfg_entry.get("weapon_category", ""))
			and int(starter_info.get("attack", -1)) == int(cfg_entry.get("base_weapon_attack", -2))
			and absf(float(starter_info.get("crit_bonus", -1.0)) - float(cfg_entry.get("base_weapon_crit_rate", -2.0))) < 0.0001
			and int(starter_info.get("hit_bonus", -1)) == int(cfg_entry.get("base_weapon_hit", -2)),
			"Starter weapon matches jobs_config base stats for " + job_id
		)

	_check(JobSystem.get_basic_skill_id("druid") == "SK-DRU-01", "DEC-304 druid tier-0 basic skill is SK-DRU-01")
	_check(JobSystem.get_basic_skill_id("mage") == "SK-MAG-01", "DEC-304 mage tier-0 basic skill is SK-MAG-01")
	_check(JobSystem.get_basic_skill_id("warrior") == "", "Warrior has no extra tier-0 basic skill")

	var roster_jobs := {}
	for scene_id: String in BotRosterScript.MAPS:
		for entry: Array in BotRosterScript.CANDIDATES[scene_id]:
			roster_jobs[JobSystem.normalize_job_id(str(entry[2]))] = true
	_check(roster_jobs.has("warrior") and roster_jobs.has("ninja") and roster_jobs.has("mage"),
		"Legacy bot roster job IDs normalize cleanly via JobSystem")

func _test_job_system_pure_state_machine() -> void:
	var lv9_state := {"level": 9, "job_id": "novice", "job_tier": 0, "unlocked_skill_ids": []}
	var lv9_res := JobSystem.apply_advance(lv9_state, "warrior")
	_check(not bool(lv9_res.get("ok", true)) and str(lv9_res.get("reason", "")) == "level_too_low",
		"Novice Lv.9 is rejected from tier 1 advancement")

	var skip_from_0 := JobSystem.apply_advance({"level": 100, "job_id": "novice", "job_tier": 0, "unlocked_skill_ids": []}, "warrior", 2)
	_check(not bool(skip_from_0.get("ok", true)) and str(skip_from_0.get("reason", "")) == "tier_skip_forbidden",
		"Tier skipping 0 -> 2 is forbidden even at Lv.100")

	for job_id: String in JobSystem.ADVANCED_JOBS:
		var state := {"level": 10, "job_id": "novice", "job_tier": 0, "unlocked_skill_ids": []}
		var r1 := JobSystem.apply_advance(state, job_id)
		_check(bool(r1.get("ok", false)) and int(r1.get("job_tier", 0)) == 1,
			"Tier 1 succeeds at Lv.10 for " + job_id)
		state["job_id"] = str(r1["job_id"])
		state["job_tier"] = int(r1["job_tier"])
		state["unlocked_skill_ids"] = r1["unlocked_skill_ids"]

		var dup1 := JobSystem.apply_advance(state, job_id, 1)
		_check(not bool(dup1.get("ok", true)) and str(dup1.get("reason", "")) == "already_unlocked",
			"Duplicate tier 1 unlock is rejected for " + job_id)

		var skip3 := JobSystem.apply_advance({"level": 100, "job_id": job_id, "job_tier": 1, "unlocked_skill_ids": state["unlocked_skill_ids"]}, job_id, 3)
		_check(not bool(skip3.get("ok", true)) and str(skip3.get("reason", "")) == "tier_skip_forbidden",
			"Tier skipping 1 -> 3 is forbidden for " + job_id)

		var other_job := "mage" if job_id != "mage" else "warrior"
		var cross := JobSystem.apply_advance({"level": 100, "job_id": job_id, "job_tier": 1, "unlocked_skill_ids": state["unlocked_skill_ids"]}, other_job)
		_check(not bool(cross.get("ok", true)) and str(cross.get("reason", "")) == "wrong_instructor",
			"Cross-job instructor rejected after tier 1 for " + job_id)

		var expected_tier_levels := [30, 60, 100]
		for i in range(3):
			var next_tier := i + 2
			var req_lv: int = expected_tier_levels[i]
			state["level"] = req_lv - 1
			var blocked := JobSystem.apply_advance(state, job_id)
			_check(not bool(blocked.get("ok", true)) and str(blocked.get("reason", "")) == "level_too_low",
				"Tier %d blocked at Lv.%d for %s" % [next_tier, req_lv - 1, job_id])
			state["level"] = req_lv
			var prev_count: int = (state["unlocked_skill_ids"] as Array).size()
			var ok_res := JobSystem.apply_advance(state, job_id)
			_check(bool(ok_res.get("ok", false)) and int(ok_res.get("job_tier", 0)) == next_tier,
				"Tier %d succeeds at Lv.%d for %s" % [next_tier, req_lv, job_id])
			state["job_tier"] = int(ok_res["job_tier"])
			state["unlocked_skill_ids"] = ok_res["unlocked_skill_ids"]
			_check((state["unlocked_skill_ids"] as Array).size() == prev_count + 1,
				"Tier %d preserves all prior skills and appends 1 skill for %s" % [next_tier, job_id])

		var over := JobSystem.apply_advance(state, job_id)
		_check(not bool(over.get("ok", true)) and str(over.get("reason", "")) == "max_tier",
			"Tier 5 advance beyond max tier 4 is rejected for " + job_id)
		var expected_all := JobSystem.expected_unlocked_skills(job_id, 4)
		_check(state["unlocked_skill_ids"] == expected_all,
			"Final unlocked skills match expected DEC-304 set for " + job_id)

	var item_db: Node = root.get_node("ItemDB")
	var starter_ok := JobSystem.validate_weapon_equip("novice", 0, item_db.call("get_item", "starter_warrior"))
	_check(bool(starter_ok.get("ok", false)), "validate_weapon_equip allows starter_warrior for novice tier 0")
	var starter_check := JobSystem.validate_weapon_equip("warrior", 1, item_db.call("get_item", "starter_warrior"))
	_check(not bool(starter_check.get("ok", true)) and str(starter_check.get("message", "")) == "與目前職業不相符",
		"validate_weapon_equip rejects Lv.0 starter weapon after tier 1 with '與目前職業不相符'")
	var cat_mismatch := JobSystem.validate_weapon_equip("ninja", 1, {"category": "weapon", "weapon_category": "雙手武器"})
	_check(not bool(cat_mismatch.get("ok", true)) and str(cat_mismatch.get("message", "")) == "與目前職業不相符",
		"validate_weapon_equip rejects mismatched weapon_category for advanced job")
	var bad_limit := JobSystem.validate_weapon_equip("novice", 0, {"category": "weapon", "job_limit": "typo_job"})
	_check(not bool(bad_limit.get("ok", true)), "validate_weapon_equip rejects unknown job_limit string")

	var sanitized_novice := JobSystem.sanitize_job_state("novice", 3, ["SK-WAR-01"])
	_check(int(sanitized_novice["job_tier"]) == 0 and (sanitized_novice["unlocked_skill_ids"] as Array).is_empty(),
		"sanitize_job_state resets novice non-zero tier and skills to tier 0 empty")
	_check(JobSystem.normalize_job_id("unknown_job_xyz") == "novice",
		"normalize_job_id falls back unknown job strings to novice")

	var bad_acc_novice := AccountSaveScript.create_empty_account()
	bad_acc_novice["characters"][0] = AccountSaveScript.create_character(0, "測試", "male")
	bad_acc_novice["characters"][0]["job_tier"] = 2
	_check(not AccountSaveScript.validate_account(bad_acc_novice).is_empty(),
		"AccountSave validator rejects novice with job_tier != 0")
	var bad_acc_adv := AccountSaveScript.create_empty_account()
	bad_acc_adv["characters"][0] = AccountSaveScript.create_character(0, "測試", "male")
	bad_acc_adv["characters"][0]["job_id"] = "warrior"
	bad_acc_adv["characters"][0]["job_tier"] = 0
	_check(not AccountSaveScript.validate_account(bad_acc_adv).is_empty(),
		"AccountSave validator rejects advanced job with job_tier == 0")

func _test_live_instructor_flow_and_persistence() -> void:
	var acc := AccountSaveScript.create_empty_account()
	acc["characters"][0] = AccountSaveScript.create_character(0, "四轉劍士", "female", "starter_warrior")
	acc["active_slot"] = 0
	Saves.save_account(acc)

	var main_script := load("res://scripts/main.gd")
	main_script.pending_account_slot = 0
	_game = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	root.add_child(_game)
	var world: Node2D = _game.get_node("World")
	var player: CharacterBody2D = _game.get_node("Player")
	var hud: CanvasLayer = _game.get_node("HUD")
	await physics_frame
	await physics_frame

	_check(str(player.job_id) == "novice" and int(player.job_tier) == 0 and str(player.starter_weapon_id) == "starter_warrior",
		"Fresh novice loads with job_tier=0 and starter_warrior equipped")

	_game.switch_scene("village_warrior")
	await physics_frame
	_level_to(player, 9)
	var war_inst: Vector2i = world.call("get_scene_landmark_cell", "instructor")
	_check(bool(world.call("try_interact_prop", war_inst, player)) and hud._dialogue_panel.visible
		and hud._instructor_advance_btn.disabled and "Lv.10" in hud._instructor_advance_btn.text,
		"Warrior instructor disables tier 1 button at Lv.9")
	hud.close_panels()

	_level_to(player, 10)
	_check(bool(world.call("try_interact_prop", war_inst, player)) and not hud._instructor_advance_btn.disabled
		and "一轉" in hud._instructor_advance_btn.text and not ("橫掃" in hud._instructor_advance_btn.text) and not ("解鎖" in hud._instructor_advance_btn.text),
		"Warrior instructor enables tier 1 button at Lv.10 without advertising the switched-off 橫掃")
	# ENH-005: the first advancement asks, names both weapons and returns what old saves spent on the
	# starter weapon.
	(player.equipment_slots["weapon"] as Dictionary)["enhance_level"] = 12
	var refund: Dictionary = player.get_starter_weapon_handover()
	_check(int(refund["stones"]) == 14 and int(refund["gold"]) == 1400 and bool(refund["fits"]), "A +12 starter weapon is worth 14 stones and 1,400 gold (%s)" % str(refund))
	hud._instructor_advance_btn.pressed.emit()
	await physics_frame
	var ask: String = hud._advance_confirm.dialog_text
	_check(str(player.job_id) == "novice" and hud._advance_confirm.visible, "The button only asks first")
	_check("+12 新手大劍" in ask and "「%s」" % root.get_node("ItemDB").get_item_name(player.get_default_weapon_id("warrior")) in ask and "14 顆" in ask, "The question names both weapons and the refund (%s)" % ask)
	var bag: Array = player.slots.duplicate(true)
	for i in range(1, player.slots.size()):
		player.slots[i] = {"id": "core_shard", "count": 1}
	_check(not player.advance_job("warrior") and player.job_id == "novice" and not player.get_equipped_item("weapon").is_empty(), "A full bag stops the advancement before anything is taken")
	for i in range(bag.size()):
		player.slots[i] = bag[i]
	var stones_before: int = player.get_item_count("enhancement_stone")
	var gold_before: int = player.gold
	hud._advance_confirm.confirmed.emit()
	hud._advance_confirm.hide()
	await physics_frame
	_check(player.get_item_count("enhancement_stone") == stones_before + 14 and player.gold == gold_before + 1400, "Stones and gold come back once")
	_check(str(player.get_starter_weapon_handover()["weapon"]) == "", "Nothing left to hand over afterwards")
	_check(str(player.job_id) == "warrior" and int(player.job_tier) == 1
		and player.unlocked_skill_ids == ["SK-WAR-02"] and str(player.starter_weapon_id) == "",
		"Clicking warrior instructor button advances to tier 1, unlocks SK-WAR-02, unequips starter weapon")

	var equip_res: Dictionary = player.call("can_equip_item", "starter_warrior")
	_check(not bool(equip_res.get("ok", true)) and str(equip_res.get("message", "")) == "與目前職業不相符",
		"Player blocks re-equipping Lv.0 starter weapon after tier 1")

	_game.switch_scene("village_mage")
	await physics_frame
	var mage_inst: Vector2i = world.call("get_scene_landmark_cell", "instructor")
	_check(bool(world.call("try_interact_prop", mage_inst, player)) and hud._instructor_advance_btn.disabled
		and "已轉職其他職業" in hud._instructor_advance_btn.text,
		"Mage instructor rejects already-advanced warrior with disabled button")
	hud.close_panels()

	_game.switch_scene("village_warrior")
	await physics_frame
	war_inst = world.call("get_scene_landmark_cell", "instructor")

	for step_spec: Array in [[29, 30, 2, "旋風斬", "SK-WAR-01"], [59, 60, 3, "躍擊", "SK-WAR-03"], [99, 100, 4, "震地", "SK-WAR-04"]]:
		var block_lv: int = int(step_spec[0])
		var pass_lv: int = int(step_spec[1])
		var exp_tier: int = int(step_spec[2])
		var skill_label: String = str(step_spec[3])
		var skill_id: String = str(step_spec[4])
		_level_to(player, block_lv)
		world.call("try_interact_prop", war_inst, player)
		_check(hud._instructor_advance_btn.disabled and ("Lv.%d" % pass_lv) in hud._instructor_advance_btn.text,
			"Warrior instructor blocks tier %d at Lv.%d" % [exp_tier, block_lv])
		hud.close_panels()

		_level_to(player, pass_lv)
		world.call("try_interact_prop", war_inst, player)
		_check(not hud._instructor_advance_btn.disabled and skill_label in hud._instructor_advance_btn.text,
			"Warrior instructor enables tier %d at Lv.%d (%s)" % [exp_tier, pass_lv, skill_label])
		hud._instructor_advance_btn.pressed.emit()
		await physics_frame
		_check(int(player.job_tier) == exp_tier and bool(player.call("has_unlocked_skill", skill_id)),
			"Warrior reaches tier %d and unlocks %s" % [exp_tier, skill_id])

	world.call("try_interact_prop", war_inst, player)
	_check(hud._instructor_advance_btn.disabled and "最高階" in hud._instructor_advance_btn.text,
		"Warrior instructor disables button at max tier 4")
	hud.close_panels()

	_check(bool(_game.call("save_active_account_slot")), "Account Save v3 saves tier 4 warrior state")
	_game.free()
	_game = null

	main_script.pending_account_slot = 0
	_game = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	root.add_child(_game)
	player = _game.get_node("Player")
	await physics_frame
	_check(str(player.job_id) == "warrior" and int(player.job_tier) == 4
		and player.unlocked_skill_ids == ["SK-WAR-02", "SK-WAR-01", "SK-WAR-03", "SK-WAR-04"]
		and str(player.starter_weapon_id) == ""
		and not bool(player.call("can_equip_item", "starter_warrior").get("ok", true)),
		"Reloading Account Save v3 preserves job_tier=4, all 4 unlocked skills, and starter weapon lock")
	_game.free()
	_game = null

func _test_legacy_v2_migration_skills() -> void:
	var slots: Array = []
	for _i in range(32):
		slots.append({})
	var legacy := {
		"version": 2,
		"job_id": "wind_mage",
		"gender": "female",
		"level": 12,
		"exp": 0,
		"hp": 120,
		"gold": 100,
		"selected_slot": 0,
		"slots": slots,
		"current_scene": Registry.SCENE_DUNGEON,
		"tutorial_completed": true,
		"core_is_active": false,
		"core_shards_inserted": 0,
		"opened_landmark_chests": {},
		"pending_chest_loot": {},
		"bots": {},
	}
	var migrated := AccountSaveScript.migrate_legacy_v1_v2(legacy)
	var errs := AccountSaveScript.validate_account(migrated)
	var ch: Dictionary = migrated["characters"][0]
	_check(errs.is_empty() and str(ch.get("job_id", "")) == "mage" and int(ch.get("job_tier", 0)) == 1
		and ch.get("unlocked_skill_ids", []) == ["SK-MAG-01", "SK-MAG-02"],
		"Legacy wind_mage migrates to mage tier 1 with SK-MAG-01 and SK-MAG-02 unlocked")
