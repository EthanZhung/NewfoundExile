extends SceneTree

const PerfBudget = preload("res://tools/perf_budget.gd")
const EquipmentInstance = preload("res://scripts/equipment/equipment_instance.gd")
const EquipmentGenerator = preload("res://scripts/equipment/equipment_generator.gd")
const EquipmentTooltipScript = preload("res://scripts/ui/equipment_tooltip.gd")
const SafeMath = preload("res://scripts/core/safe_math.gd")
const AccountSaveScript = preload("res://scripts/core/account_save.gd")
const Saves = preload("res://scripts/save_manager.gd")
const Registry = preload("res://scripts/world_registry.gd")
const CombatResolver = preload("res://scripts/combat/combat_resolver.gd")

var _checks := 0
var _failures := 0
var _game: Node2D = null

func _initialize() -> void:
	_run.call_deferred()
	create_timer(60.0).timeout.connect(func():
		printerr("[FAIL] verify_equipment_7slots timed out")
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
	EquipmentInstance.reduced_ancient_vfx = false
	Saves.delete_save()
	Saves.delete_account_save()

func _open_game(account_slot: int = -1) -> void:
	if is_instance_valid(_game):
		_game.free()
	var main_script := load("res://scripts/main.gd")
	main_script.pending_account_slot = account_slot
	_game = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	root.add_child(_game)

func _level_to(player: Node, target_lv: int) -> void:
	while int(player.level) < target_lv:
		var need: int = int(player.call("get_exp_to_next")) - int(player.exp)
		player.call("gain_exp", maxi(1, need))

func _run() -> void:
	await process_frame
	var stamp := Time.get_ticks_usec()
	Saves.save_path = "user://verify_eq_7slots_legacy_%d.json" % stamp
	Saves.account_path = "user://verify_eq_7slots_account_%d.json" % stamp
	Saves.delete_save()
	Saves.delete_account_save()

	_test_eq001_templates_and_scaling()
	_test_eq002_rarities_and_rolls()
	_test_perf_10k_generations()
	await _test_eq002_and_eq003_live_snapshot_equip_combat_and_persistence()
	await _test_eq004_ui_tooltip_and_ancient_vfx()

	_cleanup()
	print("VERIFY_EQUIPMENT_7SLOTS %d checks, %d failures" % [_checks, _failures])
	quit(0 if _failures == 0 else 1)

func _test_eq001_templates_and_scaling() -> void:
	var item_db: Node = root.get_node("ItemDB")
	var pixel_art: Node = root.get_node("PixelArt")
	var gc: Node = root.get_node("GameConfig")
	var jobs_cfg: Dictionary = gc.call("get_section", "jobs")
	var jobs_map: Dictionary = jobs_cfg.get("jobs", {})
	var eq_cfg: Dictionary = gc.call("get_section", "equipment")
	var slots_cfg: Dictionary = eq_cfg.get("slots", {})

	var v2_weapons: Array = item_db.V2_WEAPON_IDS
	_check(v2_weapons.size() == 14, "ItemDB defines all 14 V2 job weapon templates")
	var ranged_jobs := ["mechanist", "druid", "mage"]
	for wid: String in v2_weapons:
		var info: Dictionary = item_db.call("get_item", wid)
		var jlim := str(info.get("job_limit", ""))
		var job_spec: Dictionary = jobs_map.get(jlim, {})
		var tex := pixel_art.call("get_tex", str(info.get("icon", ""))) as Texture2D
		var lv0_stats := EquipmentInstance.compute_base_stats(wid, 0, "common")
		var expect_ranged := jlim in ranged_jobs
		_check(
			not info.is_empty()
			and str(info.get("slot", "")) == "weapon"
			and str(info.get("weapon_category", "")) == str(job_spec.get("weapon_category", ""))
			and bool(info.get("ranged", false)) == expect_ranged
			and int(lv0_stats.get("attack", -1)) == int(job_spec.get("base_weapon_attack", -2))
			and int(lv0_stats.get("hit", -1)) == int(job_spec.get("base_weapon_hit", -2))
			and absf(float(lv0_stats.get("crit_rate", -1.0)) - float(job_spec.get("base_weapon_crit_rate", -2.0))) < 0.0001
			and tex != null and tex.get_width() > 0,
			"V2 weapon %s matches jobs_config Lv.0 base stats, ranged=%s, and valid icon" % [wid, str(expect_ranged)]
		)

	var v2_armors: Array = item_db.V2_ARMOR_ACCESSORY_IDS
	_check(v2_armors.size() == 6, "ItemDB defines all 6 universal armor/accessory templates")
	for eid: String in v2_armors:
		var info: Dictionary = item_db.call("get_item", eid)
		var slot_id := str(info.get("slot", ""))
		var cfg_lv0: Dictionary = (slots_cfg.get(slot_id, {}) as Dictionary).get("lv0_stats", {})
		var computed := EquipmentInstance.compute_base_stats(eid, 0, "common")
		var tex := pixel_art.call("get_tex", str(info.get("icon", ""))) as Texture2D
		var stats_ok := computed.size() == cfg_lv0.size()
		for k: String in cfg_lv0.keys():
			if int(computed.get(k, -1)) != int(cfg_lv0[k]):
				stats_ok = false
		_check(stats_ok and not bool(info.get("class_restricted", true)) and not info.has("defense_bonus") and tex != null and tex.get_width() > 0,
			"Universal gear %s (%s) matches equipment_config Lv.0 base stats and valid icon" % [eid, slot_id])

	var lv10_rare_gs := EquipmentInstance.compute_base_stats("weapon_warrior_greatsword", 10, "rare")
	_check(
		int(lv10_rare_gs.get("attack", -1)) == SafeMath.equipment_scaled_stat(10.0, 10, 0.08, 1.5, 1.0)
		and int(lv10_rare_gs.get("hit", -1)) == SafeMath.equipment_scaled_stat(80.0, 10, 0.08, 1.5, 1.0)
		and absf(float(lv10_rare_gs.get("crit_rate", -1.0)) - 0.10) < 0.0001,
		"Lv.10 rare greatsword scales attack/hit with single rounding step while crit_rate stays 0.10"
	)

	var lv10_ancient_armor := EquipmentInstance.compute_base_stats("eq_armor", 10, "ancient")
	_check(
		int(lv10_ancient_armor.get("max_hp", -1)) == 72
		and int(lv10_ancient_armor.get("defense", -1)) == 36
		and int(lv10_ancient_armor.get("evasion", -1)) == 36,
		"Lv.10 ancient armor matches exact single-rounding stats (HP 72, DEF 36, EVA 36)"
	)

	var starter_gs := EquipmentGenerator.create_starter_weapon("starter_warrior")
	_check(
		int(starter_gs.get("level", -1)) == 0
		and str(starter_gs.get("rarity", "")) == "common"
		and int((starter_gs["base_stats"] as Dictionary).get("attack", -1)) == 10
		and int((starter_gs["base_stats"] as Dictionary).get("hit", -1)) == 80,
		"create_starter_weapon creates canonical Lv.0 common snapshot"
	)

func _test_eq002_rarities_and_rolls() -> void:
	var eq_cfg := EquipmentInstance.get_equipment_config()
	var rarities: Array = eq_cfg.get("rarities", [])
	_check(rarities.size() == 7, "equipment_config defines 7 rarities")
	var expected_ids := ["common", "uncommon", "rare", "epic", "unique", "legendary", "ancient"]
	var expected_weights := [55.0, 25.0, 12.0, 5.0, 2.0, 0.8, 0.2]
	var expected_mults := [1.0, 1.2, 1.5, 1.9, 2.4, 3.0, 4.0]
	var expected_affixes := [1, 2, 3, 4, 5, 6, 6]
	var weight_sum := 0.0
	var badges_seen := {}
	var tags_seen := {}
	for i in range(7):
		var r: Dictionary = rarities[i]
		var rid := str(r["id"])
		weight_sum += float(r["drop_weight"])
		var badge := EquipmentInstance.get_rarity_badge(rid)
		var tag := EquipmentInstance.get_rarity_short_tag(rid)
		badges_seen[badge] = true
		tags_seen[tag] = true
		_check(
			rid == expected_ids[i]
			and absf(float(r["drop_weight"]) - expected_weights[i]) < 0.0001
			and absf(float(r["stat_mult"]) - expected_mults[i]) < 0.0001
			and int(r["affix_count"]) == expected_affixes[i],
			"Rarity tier %d (%s) matches spec weights/mults/affix_count" % [i + 1, rid]
		)
	_check(absf(weight_sum - 100.0) < 0.001, "7 rarity weights sum to 100.0")
	_check(badges_seen.size() == 7 and tags_seen.size() == 7, "All 7 rarities have distinct non-color badges and short tags")

	var boundary_probes := [
		[0.0, "common"],
		[0.5499, "common"],
		[0.5501, "uncommon"],
		[0.7999, "uncommon"],
		[0.8001, "rare"],
		[0.9201, "epic"],
		[0.9701, "unique"],
		[0.9901, "legendary"],
		[0.9985, "ancient"],
		[1.0, "ancient"],
	]
	var boundaries_ok := true
	for probe: Array in boundary_probes:
		if EquipmentGenerator.roll_rarity_from_unit_roll(float(probe[0])) != str(probe[1]):
			boundaries_ok = false
	_check(boundaries_ok, "Cumulative weight boundaries resolve all 7 rarities accurately")

	var rng := RandomNumberGenerator.new()
	rng.seed = 20260418
	var counts: Dictionary = {}
	var total_rolls := 50000
	for _i in range(total_rolls):
		var r := EquipmentGenerator.roll_rarity(rng)
		counts[r] = int(counts.get(r, 0)) + 1
	var all_reached := true
	for rid: String in expected_ids:
		if int(counts.get(rid, 0)) <= 0:
			all_reached = false
	var common_pct := float(counts.get("common", 0)) / float(total_rolls) * 100.0
	var ancient_pct := float(counts.get("ancient", 0)) / float(total_rolls) * 100.0
	_check(all_reached and absf(common_pct - 55.0) < 1.5 and ancient_pct > 0.05 and ancient_pct < 0.5,
		"50k deterministic rolls hit all 7 rarities within expected distribution (common=%.2f%% ancient=%.3f%%)" % [common_pct, ancient_pct])

func _test_eq002_and_eq003_live_snapshot_equip_combat_and_persistence() -> void:
	var acc := AccountSaveScript.create_empty_account()
	var ch := AccountSaveScript.create_character(0, "七部位測試", "male", "starter_warrior")
	ch["current_scene"] = Registry.SCENE_DUNGEON
	ch["tutorial_completed"] = true
	acc["characters"][0] = ch
	acc["active_slot"] = 0
	Saves.save_account(acc)

	_open_game(0)
	await physics_frame
	var world: Node2D = _game.get_node("World")
	var player: CharacterBody2D = _game.get_node("Player")
	world._clear_container(world.enemy_container)

	var novice_armor := EquipmentGenerator.create_instance("eq_armor", 10, "epic")
	var warrior_wpn_lv10 := EquipmentGenerator.create_instance("weapon_warrior_greatsword", 10, "unique")
	var ninja_wpn_lv10 := EquipmentGenerator.create_instance("weapon_ninja_dagger", 10, "rare")
	var orig_armor_id := str(novice_armor["instance_id"])
	var orig_armor_stats: Dictionary = (novice_armor["base_stats"] as Dictionary).duplicate(true)
	var orig_wpn_id := str(warrior_wpn_lv10["instance_id"])
	var orig_wpn_stats: Dictionary = (warrior_wpn_lv10["base_stats"] as Dictionary).duplicate(true)

	_check(player.pickup_item_entry(novice_armor), "Novice picks up Lv.10 epic armor into backpack")
	_check(player.pickup_item_entry(warrior_wpn_lv10), "Novice picks up Lv.10 unique warrior greatsword into backpack")
	_check(player.pickup_item_entry(ninja_wpn_lv10), "Novice picks up Lv.10 rare ninja dagger into backpack")

	var armor_slot := _find_slot_by_inst(player, orig_armor_id)
	var wpn_slot := _find_slot_by_inst(player, orig_wpn_id)
	_check(armor_slot >= 8 and wpn_slot >= 8, "Picked up equipment lands in backpack with exact instance_id")

	var novice_equip_armor: Dictionary = player.equip_from_inventory(armor_slot)
	_check(bool(novice_equip_armor.get("ok", false)) and str(player.get_equipped_item("armor").get("instance_id", "")) == orig_armor_id,
		"Novice can equip universal armor")

	var novice_equip_war_wpn: Dictionary = player.equip_from_inventory(wpn_slot)
	_check(not bool(novice_equip_war_wpn.get("ok", true)) and str(novice_equip_war_wpn.get("message", "")) == "與目前職業不相符",
		"Novice cannot equip warrior-only weapon")

	_level_to(player, 10)
	_check(player.advance_job("warrior"), "Player advances to warrior tier 1 at Lv.10")
	_check(player.get_equipped_item("weapon").is_empty() and str(player.get_equipped_item("armor").get("instance_id", "")) == orig_armor_id,
		"Advancing to warrior unequips starter weapon while keeping equipped universal armor")

	_level_to(player, 50)
	_check(int(player.level) == 50, "Player leveled up to Lv.50")

	var un_armor: Dictionary = player.unequip_slot("armor")
	_check(bool(un_armor.get("ok", false)), "Warrior unequips Lv.10 armor back to backpack")
	var armor_bag_idx := int(un_armor.get("inventory_index", -1))
	_check(
		str(player.slots[armor_bag_idx].get("instance_id", "")) == orig_armor_id
		and int(player.slots[armor_bag_idx].get("level", -1)) == 10
		and player.slots[armor_bag_idx]["base_stats"] == orig_armor_stats,
		"Lv.10 armor retains exact instance_id, level=10, and base_stats after player hits Lv.50"
	)

	var swap_dst := 15 if armor_bag_idx != 15 else 16
	player.swap_or_merge_slots(armor_bag_idx, swap_dst)
	player.quick_move_slot(swap_dst)
	player.sort_backpack()
	var after_ops_idx := _find_slot_by_inst(player, orig_armor_id)
	_check(
		after_ops_idx >= 1
		and int(player.slots[after_ops_idx].get("level", -1)) == 10
		and player.slots[after_ops_idx]["base_stats"] == orig_armor_stats,
		"swap_or_merge_slots, quick_move_slot, and sort_backpack preserve full equipment snapshot"
	)

	var drop_ok: bool = player.drop_slot_item(after_ops_idx)
	_check(drop_ok and _find_slot_by_inst(player, orig_armor_id) == -1, "Dropping equipment spawns ground LootDrop and clears bag slot")
	var dropped_node: Area2D = null
	for child in world.loot_container.get_children():
		if child is Area2D and str((child.get("item_instance") as Dictionary).get("instance_id", "")) == orig_armor_id:
			dropped_node = child as Area2D
			break
	_check(dropped_node != null, "Ground LootDrop carries exact equipment item_instance")
	var ground_lbl: Label = dropped_node.get_node_or_null("GroundEquipmentLabel") as Label
	_check(ground_lbl != null and "Lv.10" in ground_lbl.text and "[罕見]" in ground_lbl.text,
		"Ground LootDrop shows non-color rarity badge and locked level")
	var repicked: bool = player.pickup_item_entry(dropped_node.get("item_instance") as Dictionary)
	dropped_node.free()
	var repick_idx := _find_slot_by_inst(player, orig_armor_id)
	_check(
		repicked and repick_idx >= 1
		and int(player.slots[repick_idx].get("level", -1)) == 10
		and player.slots[repick_idx]["base_stats"] == orig_armor_stats,
		"Picking ground equipment back up preserves exact snapshot"
	)

	var dep_res: Dictionary = _game.call("deposit_item_to_stash", repick_idx)
	var wd_res: Dictionary = _game.call("withdraw_item_from_stash", 0)
	var after_stash_idx := _find_slot_by_inst(player, orig_armor_id)
	_check(
		bool(dep_res.get("ok", false)) and bool(wd_res.get("ok", false))
		and after_stash_idx >= 1
		and int(player.slots[after_stash_idx].get("level", -1)) == 10
		and player.slots[after_stash_idx]["base_stats"] == orig_armor_stats,
		"Shared stash deposit + withdraw roundtrip preserves exact equipment snapshot"
	)

	var ninja_idx := _find_slot_by_inst(player, str(ninja_wpn_lv10["instance_id"]))
	var cross_res: Dictionary = player.equip_from_inventory(ninja_idx)
	_check(not bool(cross_res.get("ok", true)) and str(cross_res.get("message", "")) == "與目前職業不相符",
		"Warrior rejects ninja weapon with '與目前職業不相符'")

	var stats_naked: Dictionary = player.get_combat_stats().duplicate(true)
	var slime_script := load("res://scripts/slime.gd")
	var dummy_slime := CharacterBody2D.new()
	dummy_slime.set_script(slime_script)
	dummy_slime.setup("purple", player.global_position + Vector2(36, 0), world)
	world.enemy_container.add_child(dummy_slime)
	dummy_slime.set_physics_process(false)
	var rolls := {"hit_roll": 0.0, "crit_roll": 0.99}
	var dmg_before: int = int(player.resolve_attack_against(dummy_slime, 1.0, {}, rolls)["total_damage"])

	var war_wpn_idx := _find_slot_by_inst(player, orig_wpn_id)
	var eq_wpn_res: Dictionary = player.equip_from_inventory(war_wpn_idx)
	_check(bool(eq_wpn_res.get("ok", false)) and str(player.get_equipped_item("weapon").get("instance_id", "")) == orig_wpn_id,
		"Warrior equips Lv.10 unique greatsword")

	var default_war_atk: int = int(root.get_node("ItemDB").call("get_item", "class_greatsword").get("attack", 18))
	var expected_atk_delta: int = int(orig_wpn_stats["attack"]) - default_war_atk
	_check(int(player.computed_stats["attack"]) == int(stats_naked["attack"]) + expected_atk_delta,
		"Equipping 7-slot weapon replaces default class weapon with zero double-counting (delta=%d)" % expected_atk_delta)

	var eq_armor_res: Dictionary = player.equip_from_inventory(_find_slot_by_inst(player, orig_armor_id))
	_check(bool(eq_armor_res.get("ok", false)), "Warrior equips Lv.10 epic armor")

	var other_slots := {
		"pants": EquipmentGenerator.create_instance("eq_pants", 10, "rare"),
		"boots": EquipmentGenerator.create_instance("eq_boots", 10, "uncommon"),
		"gloves": EquipmentGenerator.create_instance("eq_gloves", 10, "legendary"),
		"earring": EquipmentGenerator.create_instance("eq_earring", 10, "common"),
		"ring": EquipmentGenerator.create_instance("eq_ring", 10, "ancient"),
	}
	for slot_key: String in other_slots.keys():
		var item_inst: Dictionary = other_slots[slot_key]
		_check(player.pickup_item_entry(item_inst), "Pick up %s" % slot_key)
		var idx := _find_slot_by_inst(player, str(item_inst["instance_id"]))
		var r: Dictionary = player.equip_from_inventory(idx)
		_check(bool(r.get("ok", false)) and str(player.get_equipped_item(slot_key).get("instance_id", "")) == str(item_inst["instance_id"]),
			"Equip %s into 7-slot panel" % slot_key)

	var agg := EquipmentInstance.aggregate_equipped_stats(player.equipment_slots)
	var agg_flat: Dictionary = agg["flat"] as Dictionary
	var grown: Dictionary = player.computed_stats["level_bonus"] # STAT-004
	var expected_max_hp := 100 + int(grown["max_hp"]) + int(root.get_node("ItemDB").call("get_class_spec", "warrior")["hp_bonus"]) + int(agg_flat.get("max_hp", 0))
	var expected_def := 9 + int(grown["defense"]) + int(agg_flat.get("defense", 0))
	var expected_eva := 10 + int(grown["evasion"]) + int(agg_flat.get("evasion", 0))
	var expected_hit := 10 + int(grown["hit"]) + int(agg_flat.get("hit", 0))
	var expected_atk := 12 + int(grown["attack"]) + int(root.get_node("ItemDB").call("get_class_spec", "warrior")["atk_bonus"]) + int(agg_flat.get("attack", 0))
	_check(
		player.max_hp == expected_max_hp
		and int(player.computed_stats["attack"]) == expected_atk
		and int(player.computed_stats["defense"]) == expected_def
		and int(player.computed_stats["hit"]) == expected_hit
		and int(player.computed_stats["evasion"]) == expected_eva,
		"All 7 equipped slots sum cleanly into StatCalculator with zero double-counting"
	)

	var dmg_after: int = int(player.resolve_attack_against(dummy_slime, 1.0, {}, rolls)["total_damage"])
	var combat_cfg: Dictionary = root.get_node("GameConfig").call("get_section", "combat")
	var expected_hit_res := CombatResolver.resolve_hit(player.get_combat_stats(), dummy_slime.get_combat_stats(player.level), {"skill_mult": 1.0}, rolls, combat_cfg)
	_check(dmg_after > dmg_before and dmg_after == int(expected_hit_res["total_damage"]),
		"7-slot equipment increases live CombatResolver damage accurately (%d -> %d)" % [dmg_before, dmg_after])
	dummy_slime.free()

	var def_before_shield: int = int(player.computed_stats["defense"])
	_check(player.pickup_item("round_shield", 1), "Legacy round_shield still pickups cleanly")
	_check(int(player.computed_stats["defense"]) == def_before_shield + 4,
		"Legacy round_shield defense (+4) stacks cleanly alongside 7-slot equipment")

	var alt_ring := EquipmentGenerator.create_instance("eq_ring", 25, "epic")
	var alt_ring_id := str(alt_ring["instance_id"])
	var prev_ring_id := str(player.get_equipped_item("ring")["instance_id"])
	_check(player.pickup_item_entry(alt_ring), "Pick up Lv.25 epic ring for swap test")
	var alt_ring_idx := _find_slot_by_inst(player, alt_ring_id)
	var swap_res: Dictionary = player.equip_from_inventory(alt_ring_idx)
	_check(
		bool(swap_res.get("ok", false))
		and str(player.get_equipped_item("ring").get("instance_id", "")) == alt_ring_id
		and str(player.slots[alt_ring_idx].get("instance_id", "")) == prev_ring_id,
		"Equipping over occupied slot atomically swaps previous item into same inventory slot"
	)

	_check(bool(_game.call("save_active_account_slot")), "Account Save v3 saves 7-slot equipment state")
	var saved_ring_stats: Dictionary = (player.get_equipped_item("ring")["base_stats"] as Dictionary).duplicate(true)
	var saved_atk_total: int = int(player.computed_stats["attack"])
	var saved_hp_total: int = player.max_hp

	_open_game(0)
	await physics_frame
	player = _game.get_node("Player")
	_check(
		str(player.get_equipped_item("weapon").get("instance_id", "")) == orig_wpn_id
		and int(player.get_equipped_item("weapon").get("level", -1)) == 10
		and player.get_equipped_item("weapon")["base_stats"] == orig_wpn_stats
		and str(player.get_equipped_item("ring").get("instance_id", "")) == alt_ring_id
		and player.get_equipped_item("ring")["base_stats"] == saved_ring_stats
		and int(player.computed_stats["attack"]) == saved_atk_total
		and player.max_hp == saved_hp_total,
		"Reloading Account Save v3 preserves all 7 equipped slots, integer snapshot stats, and totals"
	)

	var guard := 0
	while guard < 300 and player.pickup_item("novice_club", 1):
		guard += 1
	var unequip_full: Dictionary = player.unequip_slot("ring")
	_check(
		not bool(unequip_full.get("ok", true))
		and str(unequip_full.get("reason", "")) == "inventory_full"
		and str(player.get_equipped_item("ring").get("instance_id", "")) == alt_ring_id,
		"Full-bag unequip fails atomically without losing equipped item"
	)

func _test_eq004_ui_tooltip_and_ancient_vfx() -> void:
	var acc := AccountSaveScript.create_empty_account()
	var ch := AccountSaveScript.create_character(0, "古代特效測試", "female")
	ch["job_id"] = "mage"
	ch["job_tier"] = 1
	ch["level"] = 20
	ch["current_scene"] = Registry.SCENE_DUNGEON
	ch["tutorial_completed"] = true
	acc["characters"][0] = ch
	acc["active_slot"] = 0
	Saves.save_account(acc)

	_open_game(0)
	await physics_frame
	var player: CharacterBody2D = _game.get_node("Player")
	var hud: CanvasLayer = _game.get_node("HUD")

	var ancient_orb := EquipmentGenerator.create_instance("weapon_mage_orb", 20, "ancient")
	var war_axe := EquipmentGenerator.create_instance("weapon_warrior_greataxe", 20, "legendary")
	_check(player.pickup_item_entry(ancient_orb), "Mage picks up Lv.20 ancient orb")
	_check(player.pickup_item_entry(war_axe), "Mage picks up Lv.20 legendary warrior greataxe")

	hud.open_backpack_panel()
	await process_frame
	_check(hud._backpack_panel.visible and hud._equip_slot_boxes.size() == 7,
		"Backpack UI displays all 7 equipment slot cards")

	var war_idx := _find_slot_by_inst(player, str(war_axe["instance_id"]))
	hud._on_slot_clicked(war_idx)
	var war_tip: String = hud._equip_tooltip.get_rendered_text()
	_check("♛ [傳奇]" in war_tip and "Lv.20" in war_tip and "與目前職業不相符" in war_tip and "潛能槽位：0 / 6" in war_tip,
		"Tooltip shows non-color rarity badge, level, incompatibility notice, and potential slot count")
	hud._on_slot_clicked(war_idx)

	var orb_idx := _find_slot_by_inst(player, str(ancient_orb["instance_id"]))
	hud._on_slot_clicked(orb_idx)
	var orb_tip: String = hud._equip_tooltip.get_rendered_text()
	_check("✦ [古代]" in orb_tip and "Lv.20" in orb_tip and hud._equip_tooltip.is_showing_ancient() and not hud._equip_btn.disabled,
		"Ancient orb tooltip shows non-color ancient badge and enables Equip button")

	hud._equip_btn.pressed.emit()
	await process_frame
	_check(str(player.get_equipped_item("weapon").get("instance_id", "")) == str(ancient_orb["instance_id"]),
		"Clicking BackpackEquipBtn equips ancient orb into weapon slot")
	_check(str(player.call("_get_displayed_weapon_id")) == "weapon_mage_orb",
		"Equipped 7-slot weapon drives _get_displayed_weapon_id on slot 0")

	hud._on_equip_slot_clicked("weapon")
	await process_frame
	_check(hud._equip_btn.text == "卸下裝備" and not hud._equip_btn.disabled,
		"Selecting occupied weapon slot switches action button to 卸下裝備")

	hud.set_reduced_ancient_vfx(false)
	var c0: Color = hud._equip_tooltip.update_ancient_tint(0.0, false)
	var c1: Color = hud._equip_tooltip.update_ancient_tint(1.8, false)
	var c2: Color = hud._equip_tooltip.update_ancient_tint(3.6, false)
	_check(not c0.is_equal_approx(c1) and not c1.is_equal_approx(c2),
		"Ancient rainbow gradient smoothly shifts color over time when reduced_ancient_vfx=false")

	hud.toggle_reduced_ancient_vfx()
	await process_frame
	var s0: Color = hud._equip_tooltip.update_ancient_tint(0.0, hud.reduced_ancient_vfx)
	var s1: Color = hud._equip_tooltip.update_ancient_tint(2.5, hud.reduced_ancient_vfx)
	_check(
		hud.reduced_ancient_vfx
		and EquipmentInstance.reduced_ancient_vfx
		and "開" in hud._pause_ancient_vfx_btn.text
		and s0.is_equal_approx(EquipmentInstance.ANCIENT_STATIC_COLOR)
		and s0.is_equal_approx(s1),
		"Toggling reduced_ancient_vfx locks ancient color to static #F4B8FF and updates pause menu button"
	)

	_open_game(0)
	await physics_frame
	hud = _game.get_node("HUD")
	_check(hud.reduced_ancient_vfx and EquipmentInstance.reduced_ancient_vfx and "開" in hud._pause_ancient_vfx_btn.text,
		"settings.reduced_ancient_vfx persists across Account Save v3 reload")

func _test_perf_10k_generations() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 424242
	for _w in range(50):
		EquipmentGenerator.generate_random_equipment(30, "", "", rng)
	var ids: Dictionary = {}
	var count: Array[int] = [0]
	var elapsed_ms := PerfBudget.measure(20, func():
		for _i in range(500):
			var inst := EquipmentGenerator.generate_random_equipment(1 + (count[0] % 150), "", "", rng)
			count[0] += 1
			ids[inst["instance_id"]] = true) * 20.0
	print("VERIFY_EQUIPMENT_PERF gen_10k_reference_ms=%.2f unique_ids=%d" % [elapsed_ms, ids.size()])
	_check(ids.size() == 10000, "10,000 generated equipment instances have 10,000 unique IDs")
	_check(PerfBudget.within(elapsed_ms, 120.0), "10,000 equipment generations: " + PerfBudget.describe(elapsed_ms, 120.0))

func _find_slot_by_inst(player: Node, instance_id: String) -> int:
	for i in range(1, int(player.TOTAL_SLOTS)):
		var s: Dictionary = player.slots[i]
		if str(s.get("instance_id", "")) == instance_id:
			return i
	return -1
