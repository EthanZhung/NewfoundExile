extends SceneTree

## ENH-001..003: enhancement stone drops, enhancement cost / transaction and the O forge panel.
## Pure rules first (drop odds, cost table, multiplier, huge levels), then a real game scene:
## kills drop stones, stones stack and save, enhancing spends exactly once, the panel works.

const Saves = preload("res://scripts/save_manager.gd")
const Enhancement = preload("res://scripts/equipment/enhancement.gd")
const EquipmentInstance = preload("res://scripts/equipment/equipment_instance.gd")
const EquipmentGenerator = preload("res://scripts/equipment/equipment_generator.gd")
const SafeMath = preload("res://scripts/core/safe_math.gd")
const JobSystem = preload("res://scripts/core/job_system.gd")
const AccountSave = preload("res://scripts/core/account_save.gd")

var WildSpawner: GDScript
var MainScript: GDScript
var game: Node2D
var world: Node2D
var player: CharacterBody2D
var hud: CanvasLayer
var _checks := 0
var _failures := 0
var _stamp := 0

func _initialize() -> void:
	_run.call_deferred()
	create_timer(300.0).timeout.connect(func():
		printerr("[FAIL] verify_enhancement timed out")
		_cleanup()
		quit(1)
	)

func _check(ok: bool, context: String) -> void:
	_checks += 1
	if ok:
		print("  ok  %s" % context)
	else:
		_failures += 1
		printerr("[FAIL] %s" % context)

func _cleanup() -> void:
	Enhancement.set_drop_chance_override(-1.0)
	if is_instance_valid(game):
		game.free()
	game = null
	Saves.delete_save()
	Saves.delete_account_save()

func _run() -> void:
	await process_frame
	_stamp = Time.get_ticks_usec()
	Saves.save_path = "user://verify_enhancement_%d.json" % _stamp
	Saves.account_path = "user://verify_enhancement_account_%d.json" % _stamp
	Saves.delete_save()
	Saves.delete_account_save()
	WildSpawner = load("res://scripts/enemies/wild_spawner.gd")
	MainScript = load("res://scripts/main.gd")

	_test_item_definition()
	_test_drop_rolls()
	_test_cost_table()
	_test_multiplier()
	_test_enhanced_stats()
	await _open_game()
	await _test_kill_drops()
	_test_stack_and_pickup()
	_test_transaction()
	_test_cost_steps_in_game()
	_test_huge_level()
	_test_item_level_cap()
	await _test_save_roundtrip()
	await _test_forge_panel()

	_cleanup()
	print("VERIFY_ENHANCEMENT %d checks, %d failures" % [_checks, _failures])
	quit(1 if _failures > 0 else 0)

# --- Pure rules ----------------------------------------------------------------------------------

func _test_item_definition() -> void:
	var info: Dictionary = _db().get_item(Enhancement.ITEM_ID)
	_check(str(info.get("name", "")) == "強化石" and str(info.get("category", "")) == "material",
		"ItemDB defines 強化石 as a material")
	_check(int(info.get("max_stack", 0)) >= 99, "強化石 stacks (max_stack %d)" % int(info.get("max_stack", 0)))
	_check(ResourceLoader.exists("res://assets/icons/v2/enhancement_stone.png"), "強化石 uses the delivered V2 icon")

func _test_drop_rolls() -> void:
	var cfg := Enhancement.drop_config()
	_check(is_equal_approx(float(cfg["chance"]), 0.15) and int(cfg["min_qty"]) == 1 and int(cfg["max_qty"]) == 3,
		"drop config comes from loot_config.json (15%%, 1..3): %s" % str(cfg))
	var rng := RandomNumberGenerator.new()
	rng.seed = 20261212
	var n := 60000
	var hits := 0
	var by_qty := {1: 0, 2: 0, 3: 0}
	var bad := 0
	for i in range(n):
		var q := Enhancement.roll_stone_drop(rng)
		if q == 0:
			continue
		hits += 1
		if by_qty.has(q):
			by_qty[q] += 1
		else:
			bad += 1
	var rate := float(hits) / float(n)
	_check(absf(rate - 0.15) < 0.006, "drop rate is about 15%% (%.4f over %d kills)" % [rate, n])
	_check(bad == 0, "a drop is always 1-3 stones")
	var even := true
	for q: int in by_qty:
		var share := float(by_qty[q]) / float(maxi(1, hits))
		if absf(share - 1.0 / 3.0) > 0.02:
			even = false
	_check(even, "1, 2 and 3 stones are equally likely %s" % str(by_qty))
	var never := 0
	for i in range(2000):
		never += Enhancement.roll_stone_drop(rng, {"enhancement_stone_drop": {"chance": 0.000001, "min_qty": 1, "max_qty": 3}})
	_check(never == 0, "a near-zero chance never drops in 2000 kills")
	var always := true
	for i in range(200):
		if Enhancement.roll_stone_drop(rng, {"enhancement_stone_drop": {"chance": 1.0, "min_qty": 2, "max_qty": 2}}) != 2:
			always = false
	_check(always, "chance 1.0 with qty 2..2 always drops exactly 2")

func _test_cost_table() -> void:
	var expect := {1: [1, 100], 10: [1, 100], 11: [2, 200], 20: [2, 200], 21: [4, 400], 31: [8, 800], 41: [16, 1600], 51: [32, 3200]}
	var all_ok := true
	for target: int in expect:
		var c := Enhancement.cost_for_target(target)
		if int(c["stones"]) != int(expect[target][0]) or int(c["gold"]) != int(expect[target][1]):
			all_ok = false
			printerr("    cost +%d -> %s" % [target, str(c)])
	_check(all_ok, "cost table: +1..+10 1/100, +11..+20 2/200, +21 4/400, +31 8/800, +41 16/1600, +51 32/3200")
	var huge := Enhancement.cost_for_target(1000000000000)
	_check(bool(huge["capped"]) and int(huge["stones"]) == SafeMath.MAX_SAFE_INT and int(huge["gold"]) == SafeMath.MAX_SAFE_INT,
		"a huge target level caps the cost instead of overflowing")

func _test_multiplier() -> void:
	var expect := {0: 1.0, 1: 1.05, 10: 1.5, 11: 1.56, 20: 2.1, 21: 2.18, 30: 2.9, 40: 3.9, 41: 4.0, 1000: 99.9}
	var all_ok := true
	for lv: int in expect:
		var m := Enhancement.multiplier(lv)
		if absf(m - float(expect[lv])) > 0.0001:
			all_ok = false
			printerr("    multiplier +%d = %f (expected %f)" % [lv, m, float(expect[lv])])
	_check(all_ok, "multiplier: +5%/lv to +10, +6% to +20, +8% to +30, +10% after (open-ended)")
	var t0 := Time.get_ticks_usec()
	var big := Enhancement.multiplier(1000000000)
	var us := Time.get_ticks_usec() - t0
	_check(is_finite(big) and big > 99.9 and us < 5000, "+1,000,000,000 multiplier is finite and instant (%.0f, %d us)" % [big, us])

func _test_enhanced_stats() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	var w := EquipmentGenerator.create_instance("weapon_warrior_greatsword", 30, "rare", rng)
	_check(not w.is_empty(), "test weapon created (Lv.30 rare greatsword)")
	var s0: Dictionary = EquipmentInstance.get_effective_stats(w)
	var s10 := Enhancement.enhanced_base_stats(w, 10)
	var direct := EquipmentInstance.compute_base_stats("weapon_warrior_greatsword", 30, "rare", 10)
	_check(int(s10.get("attack", 0)) == int(direct.get("attack", -1)) and int(s10.get("attack", 0)) > int(s0.get("attack", 0)),
		"+10 stats follow the spec formula in one rounding (atk %d -> %d)" % [int(s0.get("attack", 0)), int(s10.get("attack", 0))])
	_check(is_equal_approx(float(s10.get("crit_rate", -1.0)), float(s0.get("crit_rate", -2.0))), "crit rate is not scaled by enhancement")
	# A snapshot that today's config no longer reproduces is kept and scaled, not re-rolled.
	var odd := w.duplicate(true)
	odd["base_stats"] = {"attack": 1000, "hit": 500, "crit_rate": 0.1}
	var odd10 := Enhancement.enhanced_base_stats(odd, 10)
	_check(int(odd10.get("attack", 0)) == 1500 and int(odd10.get("hit", 0)) == 750, "a drop-time snapshot is scaled by the multiplier (1000 -> 1500)")
	var pv := Enhancement.preview(w, 0, 0)
	_check(bool(pv["ok"]) and not bool(pv["affordable"]) and str(pv["reason"]) == "not_enough_stones", "preview: no stones -> not affordable")
	pv = Enhancement.preview(w, 1, 50)
	_check(str(pv["reason"]) == "not_enough_gold", "preview: enough stones but 50 gold -> not enough gold")
	pv = Enhancement.preview({"id": "hp_potion", "count": 3}, 99, 99999)
	_check(not bool(pv["ok"]) and str(pv["reason"]) == "not_equipment", "preview refuses a non-equipment item")

# --- In game -------------------------------------------------------------------------------------

func _open_game(fresh: bool = true) -> void:
	game = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	root.add_child(game)
	world = game.get_node("World")
	player = game.get_node("Player")
	hud = game.get_node("HUD")
	await _frames(3)
	var rt: Variant = game.get("_respawn_timer")
	if rt is Timer:
		(rt as Timer).stop()
	if not fresh:
		return
	game.call("switch_scene", "village_warrior")
	await _frames(3)
	player.set_physics_process(false)
	player.call("set_character", "warrior")
	player.level = 60
	player.job_tier = 3
	player.unlocked_skill_ids = JobSystem.expected_unlocked_skills("warrior", 3)

func _frames(n: int) -> void:
	for i in range(n):
		await physics_frame

func _stones_on_ground() -> Array:
	var out: Array = []
	for d in get_nodes_in_group("loot_drops"):
		if str(d.get("item_id")) == Enhancement.ITEM_ID:
			out.append(d)
	return out

func _clear_loot() -> void:
	for d in get_nodes_in_group("loot_drops"):
		d.free()

func _test_kill_drops() -> void:
	var spot: Vector2 = player.global_position + Vector2(60, 0)
	Enhancement.set_drop_chance_override(1.0)
	_clear_loot()
	var e: CharacterBody2D = WildSpawner.spawn_monster(world, "blade_statue", 20, "normal", spot)
	e.set_physics_process(false)
	e.take_damage(e.max_hp, Vector2.ZERO, false, player)
	await process_frame
	var stones := _stones_on_ground()
	var qty := int(stones[0].get("amount")) if stones.size() == 1 else -1
	_check(stones.size() == 1 and qty >= 1 and qty <= 3, "a wild monster killed by the player drops one pile of 1-3 stones (got %d)" % qty)

	_clear_loot()
	var b: CharacterBody2D = WildSpawner.spawn_boss(world, "boss_gorilla", 20, spot)
	if is_instance_valid(b):
		b.set_physics_process(false)
		b.take_damage(b.max_hp, Vector2.ZERO, false, player)
		await process_frame
		_check(_stones_on_ground().size() == 2, "a field boss drops its guaranteed stones plus the random pile (DEC-409)")
	else:
		_check(false, "could not spawn a field boss")

	_clear_loot()
	var slime := CharacterBody2D.new()
	slime.set_script(load("res://scripts/slime.gd"))
	slime.setup("green", spot, world)
	world.enemy_container.add_child(slime)
	await process_frame
	slime.take_damage(999999, Vector2.ZERO, false, player)
	await process_frame
	_check(_stones_on_ground().size() == 1, "a slime killed by the player drops stones")

	# Not eligible: a monster that dies without the player side hitting it drops nothing.
	_clear_loot()
	var e2: CharacterBody2D = WildSpawner.spawn_monster(world, "blade_statue", 20, "normal", spot)
	e2.set_physics_process(false)
	e2.take_damage(e2.max_hp, Vector2.ZERO, false, null)
	await process_frame
	_check(_stones_on_ground().is_empty(), "a monster not damaged by the player side drops no stones")

	Enhancement.set_drop_chance_override(0.0)
	_clear_loot()
	var e3: CharacterBody2D = WildSpawner.spawn_monster(world, "blade_statue", 20, "normal", spot)
	e3.set_physics_process(false)
	e3.take_damage(e3.max_hp, Vector2.ZERO, false, player)
	await process_frame
	_check(_stones_on_ground().is_empty(), "chance 0 drops no stones")
	Enhancement.set_drop_chance_override(-1.0)
	_clear_loot()

func _reset_bag() -> void:
	var empty: Array[Dictionary] = []
	empty.resize(player.TOTAL_SLOTS)
	for i in range(player.TOTAL_SLOTS):
		empty[i] = {}
	empty[0] = player.slots[0]
	player.slots = empty
	player.gold = 0

func _test_stack_and_pickup() -> void:
	_reset_bag()
	_check(player.pickup_item(Enhancement.ITEM_ID, 3), "picking up 3 stones succeeds")
	_check(player.pickup_item(Enhancement.ITEM_ID, 2), "picking up 2 more stones succeeds")
	var piles := 0
	for i in range(1, player.TOTAL_SLOTS):
		if str(player.slots[i].get("id", "")) == Enhancement.ITEM_ID:
			piles += 1
	_check(player.get_item_count(Enhancement.ITEM_ID) == 5 and piles == 1, "stones stack into one slot (5 in %d slot)" % piles)
	var limit := int(_db().get_item(Enhancement.ITEM_ID)["max_stack"])
	player.pickup_item(Enhancement.ITEM_ID, limit)
	_check(player.get_item_count(Enhancement.ITEM_ID) == limit + 5, "more than one stack spills into a second slot")

func _equip_weapon(enh: int) -> Dictionary:
	var rng := RandomNumberGenerator.new()
	rng.seed = 99
	var w := EquipmentGenerator.create_instance("weapon_warrior_greatsword", 30, "rare", rng)
	w["enhance_level"] = enh
	w["base_stats"] = EquipmentInstance.compute_base_stats("weapon_warrior_greatsword", 30, "rare", enh)
	player.equipment_slots["weapon"] = w
	player.call("recalculate_stats")
	return w

func _test_transaction() -> void:
	_reset_bag()
	var w := _equip_weapon(0)
	var atk_before := int(player.computed_stats.get("attack", 0))
	player.pickup_item(Enhancement.ITEM_ID, 5)
	player.gold = 1000
	var res: Dictionary = player.enhance_equipment("equipped", "weapon", 0)
	var after: Dictionary = player.get_equipped_item("weapon")
	_check(bool(res["ok"]) and int(after["enhance_level"]) == 1, "+0 -> +1 succeeds")
	_check(player.get_item_count(Enhancement.ITEM_ID) == 4 and player.gold == 900, "it takes exactly 1 stone and 100 gold")
	_check(int(after["base_stats"]["attack"]) == int(EquipmentInstance.compute_base_stats("weapon_warrior_greatsword", 30, "rare", 1)["attack"]),
		"the item's stats become the +1 stats")
	_check(int(player.computed_stats.get("attack", 0)) > atk_before, "character attack goes up (%d -> %d)" % [atk_before, int(player.computed_stats.get("attack", 0))])
	_check(str(after["instance_id"]) == str(w["instance_id"]) and int(after["level"]) == 30 and str(after["rarity"]) == "rare",
		"instance id, item level and quality do not change")

	# The same click delivered twice: the second one still says "from +0" and is refused.
	var again: Dictionary = player.enhance_equipment("equipped", "weapon", 0)
	_check(not bool(again["ok"]) and str(again["reason"]) == "stale" and int(player.get_equipped_item("weapon")["enhance_level"]) == 1
		and player.get_item_count(Enhancement.ITEM_ID) == 4 and player.gold == 900, "a repeated request is refused and spends nothing")

	player.gold = 50
	var poor: Dictionary = player.enhance_equipment("equipped", "weapon", 1)
	_check(not bool(poor["ok"]) and str(poor["reason"]) == "not_enough_gold" and player.gold == 50
		and player.get_item_count(Enhancement.ITEM_ID) == 4 and int(player.get_equipped_item("weapon")["enhance_level"]) == 1,
		"not enough gold: refused, no stones or gold taken")
	player.gold = 5000
	player.call("consume_item", Enhancement.ITEM_ID, 4)
	var no_stone: Dictionary = player.enhance_equipment("equipped", "weapon", 1)
	_check(not bool(no_stone["ok"]) and str(no_stone["reason"]) == "not_enough_stones" and player.gold == 5000
		and int(player.get_equipped_item("weapon")["enhance_level"]) == 1, "no stones: refused, no gold taken")

	# Bag items can be enhanced too (all seven slots, worn or not).
	_reset_bag()
	var rng := RandomNumberGenerator.new()
	rng.seed = 3
	var boots := EquipmentGenerator.create_instance("eq_boots", 10, "common", rng)
	player.slots[20] = boots
	player.pickup_item(Enhancement.ITEM_ID, 2)
	player.gold = 300
	var bag_res: Dictionary = player.enhance_equipment("bag", 20, 0)
	_check(bool(bag_res["ok"]) and int(player.slots[20]["enhance_level"]) == 1 and player.gold == 200,
		"an item in the bag (boots) can be enhanced")
	var bad: Dictionary = player.enhance_equipment("bag", 21, 0)
	_check(not bool(bad["ok"]) and str(bad["reason"]) == "not_equipment", "an empty bag slot is refused")
	var listed: Array = player.list_forge_items()
	var found_weapon := false
	var found_boots := false
	for e: Dictionary in listed:
		if str(e["where"]) == "equipped" and str(e["key"]) == "weapon":
			found_weapon = true
		if str(e["where"]) == "bag" and int(e["key"]) == 20:
			found_boots = true
	_check(found_weapon and found_boots and str(listed[0]["where"]) == "equipped", "the forge list has worn items first, then the bag")

func _step(from_level: int) -> Dictionary:
	_reset_bag()
	_equip_weapon(from_level)
	player.pickup_item(Enhancement.ITEM_ID, 50)
	player.gold = 100000
	var res: Dictionary = player.enhance_equipment("equipped", "weapon", from_level)
	return {
		"ok": bool(res["ok"]),
		"level": int(player.get_equipped_item("weapon")["enhance_level"]),
		"stones": 50 - player.get_item_count(Enhancement.ITEM_ID),
		"gold": 100000 - player.gold,
	}

func _test_cost_steps_in_game() -> void:
	var cases := [[9, 1, 100], [10, 2, 200], [19, 2, 200], [20, 4, 400]]
	for c: Array in cases:
		var r := _step(int(c[0]))
		_check(bool(r["ok"]) and int(r["level"]) == int(c[0]) + 1 and int(r["stones"]) == int(c[1]) and int(r["gold"]) == int(c[2]),
			"+%d -> +%d takes %d stones and %d gold (took %d / %d)" % [int(c[0]), int(c[0]) + 1, int(c[1]), int(c[2]), int(r["stones"]), int(r["gold"])])

func _test_huge_level() -> void:
	_reset_bag()
	var huge := 1000000000000
	var w := _equip_weapon(0)
	w["enhance_level"] = huge
	player.equipment_slots["weapon"] = w
	player.pickup_item(Enhancement.ITEM_ID, 999)
	player.gold = 999999999
	var res: Dictionary = player.enhance_equipment("equipped", "weapon", huge)
	_check(not bool(res["ok"]) and str(res["reason"]) == "item_level_cap" and player.gold == 999999999
		and player.get_item_count(Enhancement.ITEM_ID) == 999, "at +1,000,000,000,000 the item level limit refuses safely")
	var no_cap: Dictionary = EquipmentInstance.get_equipment_config().duplicate(true)
	no_cap["enhancement"]["max_per_item_level"] = 0
	var pv := Enhancement.preview(w, 999, 999999999, no_cap)
	_check(str(pv["reason"]) == "cost_capped", "without the item level limit the capped cost refuses")
	var stats: Dictionary = pv.get("next_stats", {})
	_check(stats.has("attack") and int(stats["attack"]) > 0 and int(stats["attack"]) <= SafeMath.MAX_SAFE_INT, "huge-level stats stay in the safe integer range")

## DEC-412: an item can be enhanced up to its own level.
func _test_item_level_cap() -> void:
	_check(is_equal_approx(float(Enhancement.enhancement_config()["max_per_item_level"]), 1.0), "the limit comes from equipment_config.json")
	var last := _step(29)
	_check(bool(last["ok"]) and int(last["level"]) == 30, "a Lv.30 weapon reaches +30")
	var over := _step(30)
	_check(not bool(over["ok"]) and int(over["level"]) == 30 and int(over["stones"]) == 0 and int(over["gold"]) == 0, "+31 is refused and spends nothing")
	# Gear from before the rule: it keeps its level and its stats.
	_reset_bag()
	var old := _equip_weapon(64)
	var atk := int(old["base_stats"]["attack"])
	player.pickup_item(Enhancement.ITEM_ID, 999)
	player.gold = 999999
	var res: Dictionary = player.enhance_equipment("equipped", "weapon", 64)
	player.call("recalculate_stats")
	var kept: Dictionary = player.get_equipped_item("weapon")
	_check(str(res["reason"]) == "item_level_cap" and int(kept["enhance_level"]) == 64 and int(kept["base_stats"]["attack"]) == atk
		and player.gold == 999999 and player.get_item_count(Enhancement.ITEM_ID) == 999, "an old +64 item on Lv.30 gear stays as it is")
	_check(EquipmentInstance.validate_instance(kept).is_empty(), "it still validates")
	var starter := EquipmentGenerator.create_starter_weapon("starter_warrior")
	_check(str(Enhancement.preview(starter, 99, 9999)["message"]) == "新手裝備無法強化", "a Lv.0 starter weapon cannot be enhanced")

func _test_save_roundtrip() -> void:
	# The real game saves through Account Save v3 (one of three character slots).
	var acc := AccountSave.create_empty_account()
	var chars: Array = acc["characters"]
	chars[0] = AccountSave.create_character(0, "Forger", "male")
	acc["characters"] = chars
	acc["active_slot"] = 0
	game.set("_account_data", acc)
	game.set("active_account_slot", 0)
	_reset_bag()
	var w := _equip_weapon(0)
	player.pickup_item(Enhancement.ITEM_ID, 12)
	player.gold = 1000
	player.enhance_equipment("equipped", "weapon", 0)
	player.enhance_equipment("equipped", "weapon", 1)
	var atk := int(player.get_equipped_item("weapon")["base_stats"]["attack"])
	var stones: int = player.get_item_count(Enhancement.ITEM_ID)
	_check(bool(game.call("save_active_account_slot")), "the account slot saves")
	game.free()
	game = null
	await process_frame
	MainScript.pending_account_slot = 0
	await _open_game(false)
	var w2: Dictionary = player.get_equipped_item("weapon")
	if int(w2.get("enhance_level", -1)) != 2:
		printerr("    reloaded weapon: %s" % str(w2))
	_check(str(w2.get("instance_id", "")) == str(w["instance_id"]) and int(w2.get("enhance_level", -1)) == 2
		and int((w2.get("base_stats", {}) as Dictionary).get("attack", 0)) == atk, "after reload the weapon is still +2 with the same attack (%d)" % atk)
	_check(player.get_item_count(Enhancement.ITEM_ID) == stones and player.gold == 800, "after reload stones (%d) and gold (800) are kept" % stones)
	player.set_physics_process(false)

func _test_forge_panel() -> void:
	_reset_bag()
	_equip_weapon(0)
	player.pickup_item(Enhancement.ITEM_ID, 3)
	player.gold = 1000
	hud.open_forge_panel()
	await process_frame
	var panel: PanelContainer = hud._forge_panel
	_check(panel.visible and player.ui_modal_open, "the forge panel opens and blocks the game like other windows")
	_check(panel.get_tab() == 0, "it opens on the [強化] tab")
	_check(panel.get_entry_count() >= 1 and str(panel.get_selected_entry().get("key", "")) == "weapon", "the worn weapon is listed and selected")
	var cost: String = panel.get_cost_text()
	_check(cost.contains("強化石") and cost.contains("持有 3") and cost.contains("金幣") and cost.contains("100"), "cost and holdings are shown: %s" % cost.replace("\n", " / "))
	_check(panel.is_confirm_enabled(), "confirm is enabled when affordable")
	var r1: Dictionary = panel.press_enhance()
	var r2: Dictionary = panel.press_enhance()
	_check(bool(r1["ok"]) and not bool(r2["ok"]) and int(player.get_equipped_item("weapon")["enhance_level"]) == 1
		and player.get_item_count(Enhancement.ITEM_ID) == 2 and player.gold == 900, "two fast clicks enhance once")
	_check(panel.get_message().contains("強化成功"), "success message: %s" % panel.get_message())
	await create_timer(0.5).timeout
	player.gold = 10
	panel.refresh()
	_check(not panel.is_confirm_enabled() and panel.get_message().contains("金幣不足"), "not enough gold: confirm disabled with a message (%s)" % panel.get_message())
	var r3: Dictionary = panel.press_enhance()
	_check(not bool(r3["ok"]) and player.gold == 10 and int(player.get_equipped_item("weapon")["enhance_level"]) == 1, "pressing anyway spends nothing")
	panel.set_tab(1)
	_check(panel.get_tab() == 1, "the [潛能重鑄] tab opens")
	panel.set_tab(2)
	_check(panel.get_tab() == 2, "the [分解] tab opens")
	panel.set_tab(0)
	# Stones picked up while the window is open show up at once.
	player.pickup_item(Enhancement.ITEM_ID, 5)
	await process_frame
	_check(panel.get_cost_text().contains("持有 7"), "holdings refresh while the window is open")
	hud.close_panels()
	_check(not panel.visible and not player.ui_modal_open, "closing the panel gives control back")

func _db() -> Node:
	return root.get_node("ItemDB")
