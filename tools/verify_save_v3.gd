extends SceneTree

const IdGen = preload("res://scripts/core/id_generator.gd")
const AccountSaveScript = preload("res://scripts/core/account_save.gd")
const Saves = preload("res://scripts/save_manager.gd")

var _checks := 0
var _failures := 0
var _temp_paths: Array[String] = []
var _prefix := ""

func _initialize() -> void:
	_run.call_deferred()
	create_timer(30.0).timeout.connect(func():
		printerr("[FAIL] Account Save v3 verification timed out")
		_cleanup()
		quit(1)
	)

func _check(ok: bool, context: String) -> void:
	_checks += 1
	if not ok:
		_failures += 1
		printerr("[FAIL] %s" % context)

func _track(path: String) -> String:
	for candidate: String in [path, path + ".bak", path + ".tmp", path + ".v1v2.bak"]:
		if not _temp_paths.has(candidate):
			_temp_paths.append(candidate)
	return path

func _write_raw(path: String, text: String) -> bool:
	_track(path)
	var f := FileAccess.open(path, FileAccess.WRITE)
	if f == null:
		return false
	f.store_string(text)
	f.close()
	return true

func _cleanup() -> void:
	Saves.delete_save()
	Saves.delete_account_save()
	for p: String in _temp_paths:
		if FileAccess.file_exists(p):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(p))

func _run() -> void:
	await process_frame
	_prefix = "user://verify_save_v3_%d" % Time.get_ticks_usec()
	Saves.save_path = _track(_prefix + "_legacy.json")
	Saves.account_path = _track(_prefix + "_account.json")

	_test_id_generator()
	_test_schema_and_validation()
	_test_legacy_migrations()
	_test_atomic_write_and_bak_recovery()
	_test_idempotent_stash_transactions()
	_test_sky_elite_account()
	_test_perf_roundtrip()

	_cleanup()
	print("VERIFY_SAVE_V3 %d checks, %d failures" % [_checks, _failures])
	quit(0 if _failures == 0 else 1)

func _test_id_generator() -> void:
	var seen: Dictionary = {}
	for _i in range(10000):
		var id := IdGen.next_equipment_id()
		seen[id] = true
	_check(seen.size() == 10000, "IdGenerator produces 10,000 unique IDs with 0 collisions")
	_check(IdGen.next_equipment_id().begins_with("eq_"), "next_equipment_id uses eq_ prefix")
	_check(IdGen.next_drop_id().begins_with("drop_"), "next_drop_id uses drop_ prefix")
	_check(IdGen.next_dungeon_id().begins_with("dng_"), "next_dungeon_id uses dng_ prefix")
	_check(IdGen.next_character_id().begins_with("chr_"), "next_character_id uses chr_ prefix")
	_check(IdGen.next_tx_id().begins_with("tx_"), "next_tx_id uses tx_ prefix")

func _test_schema_and_validation() -> void:
	var acc := AccountSaveScript.create_empty_account()
	_check(AccountSaveScript.validate_account(acc).is_empty(), "Empty v3 account validates cleanly")
	_check(acc["account_version"] == 3 and acc["characters"].size() == 3 and acc["active_slot"] == -1,
		"Empty v3 account has version 3, 3 slots, and active_slot -1")

	var c0 := AccountSaveScript.create_character(0, "Astra", "female", "novice_club")
	var c1 := AccountSaveScript.create_character(1, "Bram", "male")
	var c2 := AccountSaveScript.create_character(2, "Ciri", "female")
	acc["characters"] = [c0, c1, c2]
	acc["active_slot"] = 0
	_check(AccountSaveScript.validate_account(acc).is_empty(), "Populated 3-character v3 account validates cleanly")
	_check((c0["equipment"] as Dictionary).size() == 7 and c0["equipment"]["weapon"] != null and c0["equipment"]["armor"] == null,
		"Character has all 7 equipment slots with starter weapon assigned")
	_check((c0["inventory"] as Array).size() == 248, "Character has 248 inventory slots")

	var bad_ver := acc.duplicate(true)
	bad_ver["account_version"] = 2
	_check(not AccountSaveScript.validate_account(bad_ver).is_empty(), "Validator rejects non-v3 account_version")

	var bad_lv := acc.duplicate(true)
	bad_lv["characters"][0]["level"] = 151
	_check(not AccountSaveScript.validate_account(bad_lv).is_empty(), "Validator rejects level > 150")

	var bad_lv_low := acc.duplicate(true)
	bad_lv_low["characters"][0]["level"] = 0
	_check(not AccountSaveScript.validate_account(bad_lv_low).is_empty(), "Validator rejects level < 1")

	var bad_job := acc.duplicate(true)
	bad_job["characters"][1]["job_id"] = "swordsman"
	_check(not AccountSaveScript.validate_account(bad_job).is_empty(), "Validator rejects unmapped legacy job_id")

	var bad_slots := acc.duplicate(true)
	(bad_slots["characters"] as Array).pop_back()
	_check(not AccountSaveScript.validate_account(bad_slots).is_empty(), "Validator rejects characters array != 3")

	var bad_eq := acc.duplicate(true)
	(bad_eq["characters"][0]["equipment"] as Dictionary).erase("ring")
	_check(not AccountSaveScript.validate_account(bad_eq).is_empty(), "Validator rejects missing equipment slot")

	var bad_scene := acc.duplicate(true)
	bad_scene["characters"][0]["current_scene"] = "invalid_scene_xyz"
	_check(not AccountSaveScript.validate_account(bad_scene).is_empty(), "Validator rejects invalid current_scene")

func _make_empty_legacy_slots() -> Array:
	var slots: Array = []
	for _i in range(32):
		slots.append({})
	return slots

func _test_legacy_migrations() -> void:
	var v1_slots := _make_empty_legacy_slots()
	v1_slots[1] = {"id": "wood_pickaxe", "count": 1}
	v1_slots[2] = {"id": "copper_ore", "count": 2}
	v1_slots[3] = {"id": "berry", "count": 3}
	v1_slots[4] = {"id": "copper_sword", "count": 1}
	var v1_fixture := {
		"version": 1,
		"job_id": "swordsman",
		"gender": "male",
		"level": 12,
		"exp": 45,
		"hp": 140,
		"gold": 100,
		"selected_slot": 0,
		"slots": v1_slots,
		"current_scene": "dungeon",
		"tutorial_completed": true,
		"core_is_active": true,
		"core_shards_inserted": 2,
		"opened_landmark_chests": {"dungeon:10,10": true},
		"pending_chest_loot": {"dungeon:10,10": {"torch": 2, "berry": 1}},
	}
	var v1_path := _track(_prefix + "_v1.json")
	var v1_dst := _track(_prefix + "_v1_acc.json")
	_write_raw(v1_path, JSON.stringify(v1_fixture))

	var res1 := Saves.migrate_legacy_save_to_v3(v1_path, v1_dst)
	_check(bool(res1.get("ok", false)) and str(res1.get("status", "")) == "migrated",
		"v1 legacy save migrates with status == migrated")
	_check(not FileAccess.file_exists(v1_path) and not FileAccess.file_exists(v1_path + ".v1v2.bak"),
		"v1 migration converts directly to v3 without leaving legacy file or .v1v2.bak")

	var acc1 := Saves.load_account(v1_dst)
	_check(not acc1.is_empty() and bool(acc1.get("migrated_from_legacy", false)) and int(acc1.get("active_slot", -1)) == 0,
		"Migrated v1 account loads cleanly with active_slot 0 and migrated_from_legacy true")
	var ch1: Dictionary = acc1["characters"][0]
	_check(str(ch1["job_id"]) == "warrior" and int(ch1["job_tier"]) == 1 and int(ch1["level"]) == 12,
		"v1 swordsman Lv.12 maps to warrior tier 1 Lv.12")
	_check(int(ch1["gold"]) == 130, "v1 compensation converts wood_pickaxe (10) + copper_ore x2 (20) into gold 130")
	var inv1: Array = ch1["inventory"]
	_check((inv1[1] as Dictionary).is_empty() and (inv1[2] as Dictionary).is_empty(),
		"Removed legacy items (wood_pickaxe, copper_ore) are stripped from inventory")
	_check(str(inv1[3].get("id", "")) == "berry" and int(inv1[3].get("count", 0)) == 3,
		"Valid stackable item (berry x3) is preserved")
	_check(str(inv1[4].get("id", "")) == "copper_sword" and not str(inv1[4].get("instance_id", "")).is_empty(),
		"Non-stackable legacy weapon receives unique instance_id")
	_check(ch1["world_state"]["pending_chest_loot"].get("dungeon:10,10", {}) == {"berry": 1},
		"Legacy removed items stripped from pending_chest_loot while valid loot stays")

	var res1_again := Saves.migrate_legacy_save_to_v3(v1_path, v1_dst)
	var acc1_again := Saves.load_account(v1_dst)
	_check(bool(res1_again.get("ok", false)) and str(res1_again.get("status", "")) == "already_v3",
		"Re-running migration returns already_v3 idempotently")
	_check(int(acc1_again["characters"][0]["gold"]) == 130 and int(acc1_again["characters"][0]["inventory"][3]["count"]) == 3
		and not FileAccess.file_exists(v1_path + ".v1v2.bak"),
		"Idempotent re-run causes zero gold/item duplication and leaves no .v1v2.bak")

	var v2_slots := _make_empty_legacy_slots()
	v2_slots[1] = {"id": "slime_gel", "count": 5}
	var v2_bots := {"version": 1, "party": ["bot_a", "bot_b"], "roster": {"bot_a": {"level": 14}}}
	var v2_fixture := {
		"version": 2,
		"job_id": "scout",
		"gender": "female",
		"level": 15,
		"exp": 80,
		"hp": 160,
		"gold": 250,
		"selected_slot": 0,
		"slots": v2_slots,
		"current_scene": "sky_city",
		"tutorial_completed": true,
		"core_is_active": false,
		"core_shards_inserted": 0,
		"opened_landmark_chests": {},
		"pending_chest_loot": {},
		"bots": v2_bots,
	}
	var v2_path := _track(_prefix + "_v2.json")
	var v2_dst := _track(_prefix + "_v2_acc.json")
	_write_raw(v2_path, JSON.stringify(v2_fixture))

	var res2 := Saves.migrate_legacy_save_to_v3(v2_path, v2_dst)
	var acc2 := Saves.load_account(v2_dst)
	_check(bool(res2.get("ok", false)) and str(res2.get("status", "")) == "migrated" and not acc2.is_empty(),
		"v2 legacy save migrates cleanly")
	var ch2: Dictionary = acc2["characters"][0]
	_check(str(ch2["job_id"]) == "ninja" and int(ch2["job_tier"]) == 1 and int(ch2["level"]) == 15 and str(ch2["gender"]) == "female",
		"v2 scout Lv.15 female maps to ninja tier 1 Lv.15")
	_check(ch2["bots"].get("party", []) == ["bot_a", "bot_b"] and int(ch2["bots"]["roster"]["bot_a"]["level"]) == 14,
		"v2 bots roster is preserved intact")

	var mage_fixture := v2_fixture.duplicate(true)
	mage_fixture["job_id"] = "wind_mage"
	var mage_acc := AccountSaveScript.migrate_legacy_v1_v2(mage_fixture)
	_check(str(mage_acc["characters"][0]["job_id"]) == "mage" and int(mage_acc["characters"][0]["job_tier"]) == 1,
		"wind_mage maps to mage tier 1")

	var novice_fixture := v1_fixture.duplicate(true)
	novice_fixture["job_id"] = "novice"
	novice_fixture["level"] = 5
	var novice_acc := AccountSaveScript.migrate_legacy_v1_v2(novice_fixture)
	_check(str(novice_acc["characters"][0]["job_id"]) == "novice" and int(novice_acc["characters"][0]["job_tier"]) == 0,
		"novice stays novice tier 0")

	var corrupt_path := _track(_prefix + "_corrupt_legacy.json")
	var corrupt_dst := _track(_prefix + "_corrupt_acc.json")
	_write_raw(corrupt_path, "{broken json!!!")
	var res_corrupt := Saves.migrate_legacy_save_to_v3(corrupt_path, corrupt_dst)
	_check(not bool(res_corrupt.get("ok", true)) and str(res_corrupt.get("status", "")) == "invalid_legacy"
		and not FileAccess.file_exists(corrupt_dst) and FileAccess.file_exists(corrupt_path),
		"Corrupt legacy JSON fails safely without creating v3 or deleting original file")

func _test_atomic_write_and_bak_recovery() -> void:
	var acc_v1 := AccountSaveScript.create_empty_account()
	var ch := AccountSaveScript.create_character(0, "RecoveryHero", "male", "novice_club")
	ch["gold"] = 500
	acc_v1["characters"][0] = ch
	acc_v1["active_slot"] = 0

	_check(Saves.save_account(acc_v1), "First save_account writes valid primary file")
	var acc_v2 := acc_v1.duplicate(true)
	acc_v2["characters"][0]["gold"] = 999
	_check(Saves.save_account(acc_v2), "Second save_account rotates previous valid save to .bak")
	_check(FileAccess.file_exists(Saves.account_path) and FileAccess.file_exists(Saves.account_path + ".bak"),
		"Both primary and .bak files exist after second save")

	var invalid_acc := acc_v2.duplicate(true)
	invalid_acc["account_version"] = 999
	_check(not Saves.save_account(invalid_acc), "save_account refuses to write invalid account state")
	_check(int(Saves.load_account()["characters"][0]["gold"]) == 999,
		"Refused invalid save leaves existing primary intact")

	_write_raw(Saves.account_path, "{corrupt primary payload")
	var recovered := Saves.load_account()
	_check(not recovered.is_empty() and int(recovered["characters"][0]["gold"]) == 500,
		"Corrupt primary account_save_v3.json automatically recovers from .bak")

func _test_idempotent_stash_transactions() -> void:
	var acc := AccountSaveScript.create_empty_account()
	var ch := AccountSaveScript.create_character(0, "StashHero", "female")
	var sword := {
		"instance_id": IdGen.next_equipment_id(),
		"id": "iron_sword",
		"slot": "weapon",
		"rarity": "epic",
		"level": 20,
		"enhance_level": 5,
		"affixes": [{"id": "atk_pct", "value": 8.5}],
	}
	ch["inventory"][1] = sword
	acc["characters"][0] = ch
	acc["active_slot"] = 0

	var tx_dep := IdGen.next_tx_id()
	var d1 := AccountSaveScript.deposit_to_stash(acc, 0, 1, tx_dep)
	_check(bool(d1.get("ok", false)) and not bool(d1.get("already_applied", true))
		and (acc["shared_stash"] as Array).size() == 1 and (ch["inventory"][1] as Dictionary).is_empty(),
		"First deposit moves item to shared_stash and clears inventory slot")

	var d2 := AccountSaveScript.deposit_to_stash(acc, 0, 1, tx_dep)
	_check(bool(d2.get("ok", false)) and bool(d2.get("already_applied", false))
		and (acc["shared_stash"] as Array).size() == 1,
		"Retrying deposit with same tx_id is idempotent with zero duplication")

	for i in range(1, AccountSaveScript.INVENTORY_SIZE):
		ch["inventory"][i] = {"id": "berry", "count": 1}
	var tx_wd := IdGen.next_tx_id()
	var w_full := AccountSaveScript.withdraw_from_stash(acc, 0, 0, tx_wd)
	_check(not bool(w_full.get("ok", true)) and str(w_full.get("reason", "")) == "inventory_full"
		and (acc["shared_stash"] as Array).size() == 1 and not (acc["processed_tx_ids"] as Array).has(tx_wd),
		"Withdraw into full inventory fails atomically without mutating stash or recording tx_id")

	ch["inventory"][7] = {}
	var w1 := AccountSaveScript.withdraw_from_stash(acc, 0, 0, tx_wd)
	_check(bool(w1.get("ok", false)) and not bool(w1.get("already_applied", true))
		and int(w1.get("inventory_index", -1)) == 7 and (acc["shared_stash"] as Array).is_empty()
		and str(ch["inventory"][7].get("instance_id", "")) == str(sword["instance_id"]),
		"Withdraw after freeing slot succeeds into first empty slot 1..31")

	var w2 := AccountSaveScript.withdraw_from_stash(acc, 0, 0, tx_wd)
	_check(bool(w2.get("ok", false)) and bool(w2.get("already_applied", false))
		and (acc["shared_stash"] as Array).is_empty(),
		"Retrying withdraw with same tx_id is idempotent")

	for _k in range(140):
		ch["inventory"][1] = {"id": "berry", "count": 1}
		AccountSaveScript.deposit_to_stash(acc, 0, 1, IdGen.next_tx_id())
	_check((acc["processed_tx_ids"] as Array).size() == AccountSaveScript.MAX_PROCESSED_TX_IDS,
		"processed_tx_ids ring buffer stays bounded at 128")
	_check(AccountSaveScript.validate_account(acc).is_empty(),
		"Account remains valid after 140 stash transactions")

func _make_equipment_snapshot(slot_name: String, idx: int) -> Dictionary:
	var rarities := ["common", "uncommon", "rare", "epic", "unique", "legendary"]
	var rarity: String = rarities[idx % rarities.size()]
	var affixes: Array = [{"id": "attack_pct", "value": 6.0 + float(idx % 5)}]
	if idx % 3 == 0:
		affixes.append({"id": "crit_rate", "value": 4.5})
	return {
		"instance_id": IdGen.next_equipment_id(),
		"id": "eq_%s_%d" % [slot_name, idx],
		"slot": slot_name,
		"rarity": rarity,
		"level": 50 + (idx % 100),
		"enhance_level": idx % 16,
		"affixes": affixes,
	}

func _test_sky_elite_account() -> void:
	var path := _track(_prefix + "_sky.json")
	var other_path := _track(_prefix + "_other.json")
	var old := AccountSaveScript.create_empty_account()
	old.erase("sky_elite_regions")
	old["characters"][0] = AccountSaveScript.create_character(0, "Eve", "female")
	old["characters"][1] = AccountSaveScript.create_character(1, "Eli", "male")
	old["active_slot"] = 0
	old["shared_stash"] = [{"id": "berry", "count": 3}]
	old["characters"][0]["world_state"]["core_is_active"] = true
	_check(_write_raw(path, JSON.stringify(old)), "Write pre-sky v3 account")
	_check(Saves.save_account(AccountSaveScript.create_empty_account(), other_path), "Write independent account")
	var acc := Saves.load_account(path)
	_check(acc.has("sky_elite_regions") and AccountSaveScript.sky_elite_regions(acc).is_empty(),
		"Pre-sky account starts without credit")
	if acc.is_empty():
		return
	var baseline := acc.duplicate(true)
	_check(acc["characters"][0]["world_state"]["core_is_active"] and acc["characters"][1]["name"] == "Eli"
		and acc["shared_stash"][0]["count"] == 3, "Old progress remains when adding sky field")
	_check(not AccountSaveScript.record_sky_elite(acc, 4) and not AccountSaveScript.record_sky_elite(acc, 9),
		"Only training grounds can grant credit")
	_check(AccountSaveScript.record_sky_elite(acc, 7) and Saves.save_account(acc, path), "Slot zero earns SW")
	acc = Saves.load_account(path)
	acc["active_slot"] = 1
	_check(not AccountSaveScript.record_sky_elite(acc, 7), "Slot one cannot repeat SW")
	_check(AccountSaveScript.record_sky_elite(acc, 5) and AccountSaveScript.record_sky_elite(acc, 8)
		and not AccountSaveScript.sky_city_2_unlocked(acc), "Three distinct islands do not unlock")
	_check(AccountSaveScript.record_sky_elite(acc, 6) and Saves.save_account(acc, path), "Slot one finishes NE")
	acc = Saves.load_account(path)
	_check(AccountSaveScript.sky_city_2_unlocked(acc) and acc["active_slot"] == 1,
		"Unlock persists after loading slot one")
	acc["active_slot"] = 0
	_check(AccountSaveScript.sky_city_2_unlocked(acc) and not AccountSaveScript.record_sky_elite(acc, 5),
		"Returning character keeps permanent unlock")
	_check(acc["characters"] == baseline["characters"] and acc["shared_stash"] == baseline["shared_stash"],
		"Character progress and shared stash are preserved")
	_check(AccountSaveScript.sky_elite_regions(Saves.load_account(other_path)).is_empty(), "Other file stays isolated")
	old["sky_elite_regions"] = [5, 5, 6, 7, 8.5, "8", true, 9]
	_check(_write_raw(path, JSON.stringify(old)), "Write malformed sky progress")
	var recovered := Saves.load_account(path)
	_check(AccountSaveScript.sky_elite_regions(recovered) == [5, 6, 7]
		and not AccountSaveScript.sky_city_2_unlocked(recovered), "Invalid entries do not grant credit")

func _test_perf_roundtrip() -> void:
	var acc := AccountSaveScript.create_empty_account()
	acc["active_slot"] = 0
	for s in range(3):
		var ch := AccountSaveScript.create_character(s, "PerfHero%d" % s, "female" if s == 1 else "male", "iron_sword")
		ch["level"] = 120
		ch["job_id"] = ["warrior", "mage", "ninja"][s]
		ch["job_tier"] = 4
		ch["gold"] = 1234567
		for slot_key: String in AccountSaveScript.EQUIPMENT_SLOTS:
			ch["equipment"][slot_key] = _make_equipment_snapshot(slot_key, s)
		for i in range(AccountSaveScript.INVENTORY_SIZE):
			if i % 2 == 0:
				ch["inventory"][i] = _make_equipment_snapshot("ring", s * AccountSaveScript.INVENTORY_SIZE + i)
			else:
				ch["inventory"][i] = {"id": "hp_potion" if i % 4 == 1 else "slime_gel", "count": 10 + (i % 10)}
		acc["characters"][s] = ch
	for j in range(64):
		(acc["shared_stash"] as Array).append(_make_equipment_snapshot("weapon", j))

	var perf_path := _track(_prefix + "_perf.json")
	var warmup_ok := Saves.save_account(acc, perf_path) and not Saves.load_account(perf_path).is_empty()
	_check(warmup_ok, "Full 3-character + 64-stash perf fixture saves and reloads on warmup")

	var runs := 10
	var cpu_samples: Array[float] = []
	var disk_samples: Array[float] = []
	var all_ok := true
	for _r in range(runs):
		var c0 := Time.get_ticks_usec()
		var payload := JSON.stringify(acc)
		var parsed: Variant = JSON.parse_string(payload)
		var errs := AccountSaveScript.validate_account(parsed)
		if not errs.is_empty():
			all_ok = false
		else:
			AccountSaveScript.normalize_account(parsed as Dictionary)
		cpu_samples.append(float(Time.get_ticks_usec() - c0) / 1000.0)

		var t0 := Time.get_ticks_usec()
		if not Saves.save_account(acc, perf_path):
			all_ok = false
		var loaded := Saves.load_account(perf_path)
		if loaded.is_empty() or (loaded["shared_stash"] as Array).size() != 64:
			all_ok = false
		disk_samples.append(float(Time.get_ticks_usec() - t0) / 1000.0)
	cpu_samples.sort()
	disk_samples.sort()
	var cpu_p50: float = (cpu_samples[4] + cpu_samples[5]) * 0.5
	var disk_p50: float = (disk_samples[4] + disk_samples[5]) * 0.5
	print("VERIFY_SAVE_V3_PERF cpu_p50_ms=%.4f (min=%.4f max=%.4f) disk_p50_ms=%.4f (min=%.4f max=%.4f) runs=%d" % [
		cpu_p50, cpu_samples[0], cpu_samples[runs - 1],
		disk_p50, disk_samples[0], disk_samples[runs - 1],
		runs
	])
	_check(all_ok, "All 10 perf roundtrips succeeded with intact 64-item stash")
	_check(cpu_p50 <= 10.0, "Serialize+parse+validate p50 %.4f ms <= 10.0 ms" % cpu_p50)
	_check(disk_p50 <= 60.0, "Full disk save+readback p50 %.4f ms <= 60.0 ms (incl. OS file scan)" % disk_p50)
