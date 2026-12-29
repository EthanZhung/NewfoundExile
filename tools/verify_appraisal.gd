extends SceneTree

## AFX-001..003: potential rolls on drops, magnifiers, appraising and the backpack UI.
## Pure rules first (rates, counts, ranges, all affix types), then a real game scene: kills drop
## magnifiers, one appraisal spends exactly one, hidden potential does nothing until revealed,
## and the result survives the stash and a reload.

const Saves = preload("res://scripts/save_manager.gd")
const Appraisal = preload("res://scripts/equipment/appraisal.gd")
const DropBonus = preload("res://scripts/equipment/drop_bonus.gd")
const Enhancement = preload("res://scripts/equipment/enhancement.gd")
const EquipmentInstance = preload("res://scripts/equipment/equipment_instance.gd")
const EquipmentGenerator = preload("res://scripts/equipment/equipment_generator.gd")
const StatCalculator = preload("res://scripts/combat/stat_calculator.gd")
const CombatResolver = preload("res://scripts/combat/combat_resolver.gd")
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

func _initialize() -> void:
	_run.call_deferred()
	create_timer(300.0).timeout.connect(func():
		printerr("[FAIL] verify_appraisal timed out")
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
	Appraisal.set_drop_chance_override(-1.0)
	Appraisal.set_unappraised_rate_override(-1.0)
	Enhancement.set_drop_chance_override(-1.0)
	if is_instance_valid(game):
		game.free()
	game = null
	Saves.delete_save()
	Saves.delete_account_save()

func _run() -> void:
	await process_frame
	var stamp := Time.get_ticks_usec()
	Saves.save_path = "user://verify_appraisal_%d.json" % stamp
	Saves.account_path = "user://verify_appraisal_account_%d.json" % stamp
	Saves.delete_save()
	Saves.delete_account_save()
	WildSpawner = load("res://scripts/enemies/wild_spawner.gd")
	MainScript = load("res://scripts/main.gd")

	_test_drop_rolls()
	_test_affix_values()
	_test_hidden_potential()
	_test_every_affix_stat()
	_test_caps_and_combat()
	_test_text()
	_test_retired_affixes()
	await _open_game()
	_test_shop()
	await _test_kill_drops()
	_test_drop_bonus()
	_test_transaction()
	await _test_backpack_ui()
	await _test_stash_and_reload()

	_cleanup()
	print("VERIFY_APPRAISAL %d checks, %d failures" % [_checks, _failures])
	quit(1 if _failures > 0 else 0)

func _rng(s: int) -> RandomNumberGenerator:
	var rng := RandomNumberGenerator.new()
	rng.seed = s
	return rng

func _defs() -> Dictionary:
	var out := {}
	for d: Dictionary in EquipmentInstance.get_equipment_config()["potential_affixes"]:
		out[str(d["id"])] = d
	return out

# --- Pure rules ----------------------------------------------------------------------------------

func _test_drop_rolls() -> void:
	var counts := {"common": 1, "uncommon": 2, "rare": 3, "epic": 4, "unique": 5, "legendary": 6, "ancient": 6}
	var rates := {"common": 0.1, "uncommon": 0.2, "rare": 0.35, "epic": 0.5, "unique": 0.65, "legendary": 0.8, "ancient": 1.0}
	var rng := _rng(11)
	var seen := {}
	var wrong_count := 0
	var duplicates := 0
	var hidden_ok := true
	for rarity: String in counts:
		var hidden := 0
		for i in range(4000):
			var inst := Appraisal.roll_drop({"id": "eq_ring", "slot": "ring", "rarity": rarity, "level": 20, "affix_slots": counts[rarity]}, rng)
			var affixes: Array = inst["affixes"]
			if affixes.size() != int(counts[rarity]):
				wrong_count += 1
			var ids := {}
			for a: Dictionary in affixes:
				seen[a["id"]] = true
				ids[a["id"]] = true
			if ids.size() < affixes.size():
				duplicates += 1
			if not bool(inst["appraised"]):
				hidden += 1
		var share := float(hidden) / 4000.0
		if absf(share - float(rates[rarity])) > 0.03:
			hidden_ok = false
			printerr("    %s unappraised %.3f, expected %.2f" % [rarity, share, rates[rarity]])
	_check(wrong_count == 0, "quality decides the number of affixes (1/2/3/4/5/6/6)")
	_check(hidden_ok, "unappraised share per quality is 10/20/35/50/65/80/100%")
	var retired: Array = EquipmentInstance.get_equipment_config()["retired_affixes"]
	_check(seen.size() == 17 and not retired.any(func(id: String) -> bool: return seen.has(id)), "all 17 affixes can be rolled and no retired one (%d seen)" % seen.size())
	_check(duplicates > 0, "the same affix may appear twice on one item (DEC-305)")

	var ok := true
	var hidden_drops := 0
	for i in range(3000):
		var inst := EquipmentGenerator.generate_random_equipment(30, "", "", rng)
		if (inst["affixes"] as Array).size() != int(inst["affix_slots"]) or not EquipmentInstance.validate_instance(inst).is_empty():
			ok = false
		if not bool(inst["appraised"]):
			hidden_drops += 1
	_check(ok, "every generated drop carries its full set of affixes")
	_check(hidden_drops > 300 and hidden_drops < 900, "some generated drops are unappraised (%d of 3000)" % hidden_drops)
	var a := EquipmentGenerator.generate_random_equipment(30, "", "", _rng(77))
	var b := EquipmentGenerator.generate_random_equipment(30, "", "", _rng(77))
	_check(str(a["affixes"]) == str(b["affixes"]) and a["appraised"] == b["appraised"], "the same seed gives the same potential")
	var starter := EquipmentGenerator.create_starter_weapon("starter_warrior")
	_check(bool(starter["appraised"]) and (starter["affixes"] as Array).is_empty(), "starter weapons stay as they were")

func _test_affix_values() -> void:
	var rng := _rng(5)
	var ok := true
	for lv: int in [0, 1, 50, 150]:
		var growth := 1.0 + lv * 0.08
		for row: Variant in Appraisal.affix_pool():
			var def: Dictionary = _defs()[row.id]
			var pct := bool(def["is_percent"])
			var lo := float(def["min"]) * (1.0 if pct else growth)
			var hi := float(def["max"]) * (1.0 if pct else growth)
			var low_seen := INF
			var high_seen := -INF
			for i in range(400):
				var v := Appraisal.roll_value(row, lv, rng)
				low_seen = minf(low_seen, v)
				high_seen = maxf(high_seen, v)
			var slack := 0.0001 if pct else 0.51
			if low_seen < lo - slack or high_seen > hi + slack or high_seen - low_seen < (hi - lo) * 0.8:
				ok = false
				printerr("    %s Lv.%d rolled %f..%f, expected %f..%f" % [def["id"], lv, low_seen, high_seen, lo, hi])
	_check(ok, "values stay in the spec ranges; flat ones grow 8% per level, percentages do not")

func _item(slot: String, affixes: Array, appraised: bool = true) -> Dictionary:
	var inst := EquipmentGenerator.create_instance("eq_" + slot, 20, "legendary")
	inst["affixes"] = affixes
	inst["appraised"] = appraised
	return inst

func _test_hidden_potential() -> void:
	var affixes := [{"id": "attack_flat", "value": 100.0}, {"id": "attack_pct", "value": 0.1}]
	var plain := EquipmentInstance.aggregate_equipped_stats({"ring": _item("ring", [])})
	var hidden := EquipmentInstance.aggregate_equipped_stats({"ring": _item("ring", affixes, false)})
	var shown := EquipmentInstance.aggregate_equipped_stats({"ring": _item("ring", affixes)})
	_check(str(plain) == str(hidden), "an unappraised item gives its base stats only")
	_check(float(shown["flat"]["attack"]) == float(plain["flat"]["attack"]) + 100.0 and is_equal_approx(float(shown["pct"]["attack"]), 0.1),
		"after appraising, flat and percent affixes both count")

func _stats_with(affixes: Array) -> Dictionary:
	var agg := EquipmentInstance.aggregate_equipped_stats({"ring": _item("ring", affixes)} if not affixes.is_empty() else {})
	if affixes.is_empty():
		agg = EquipmentInstance.aggregate_equipped_stats({"ring": _item("ring", [])})
	return StatCalculator.compute_stats({"level": 20, "allocated_points": {}, "flat": agg["flat"], "pct": agg["pct"], "current_hp": 100}, _combat_cfg())

func _combat_cfg() -> Dictionary:
	return root.get_node("GameConfig").get_section("combat")

func _test_every_affix_stat() -> void:
	var base := _stats_with([])
	var ok := true
	for id: String in _defs():
		var def: Dictionary = _defs()[id]
		var key := str(def["stat"])
		if key == "move_speed":
			key = "move_speed_mult"
		var with := _stats_with([{"id": id, "value": float(def["max"])}])
		var gain := float(with.get(key, 0.0)) - float(base.get(key, 0.0))
		var want := float(def["max"])
		if bool(def["is_percent"]) and str(def["stat"]) in EquipmentInstance.INT_STAT_KEYS:
			want = float(base[key]) * float(def["max"])
		var slack := 1.01 if str(def["stat"]) in EquipmentInstance.INT_STAT_KEYS else 0.0001
		if absf(gain - want) > slack or gain <= 0.0:
			ok = false
			printerr("    %s: %s +%f, expected +%f" % [id, key, gain, want])
	_check(ok, "each of the 17 affixes raises its own stat by its value")

func _test_caps_and_combat() -> void:
	var many := func(id: String, v: float) -> Array:
		var out: Array = []
		for i in range(12):
			out.append({"id": id, "value": v})
		return out
	_check(is_equal_approx(float(_stats_with(many.call("crit_rate_pct", 0.1))["crit_rate"]), 1.0), "crit rate stops at 100%")
	_check(is_equal_approx(float(_stats_with(many.call("crit_resist_pct", 0.15))["crit_resist"]), 1.0), "crit resistance stops at 100%")
	_check(is_equal_approx(float(_stats_with(many.call("lifesteal_pct", 0.1))["lifesteal"]), 1.0), "lifesteal stops at 100%")
	_check(is_equal_approx(float(_stats_with(many.call("move_speed_pct", 0.15))["move_speed_mult"]), 1.6), "move speed stops at 160%")
	_check(float(_stats_with(many.call("crit_damage_pct", 0.2))["crit_damage"]) > 2.0, "crit damage has no cap")

	var foe := {"hp": 100000, "max_hp": 100000, "defense": 0, "evasion": 0.0}
	var biter := _stats_with([{"id": "lifesteal_pct", "value": 0.1}])
	biter["hp"] = 1
	var leech: Dictionary = CombatResolver.resolve_hit(biter, foe, {"cannot_miss": true}, {"crit_roll": 0.99}, _combat_cfg())
	_check(absi(int(leech["lifesteal_heal"]) - roundi(int(leech["total_damage"]) * 0.1)) <= 1 and int(leech["total_damage"]) > 0,
		"10%% lifesteal heals a tenth of the damage (%d of %d)" % [int(leech["lifesteal_heal"]), int(leech["total_damage"])])

func _test_text() -> void:
	_check(Appraisal.affix_text({"id": "hp_flat", "value": 312.0}) == "HP + 312", "flat text: %s" % Appraisal.affix_text({"id": "hp_flat", "value": 312.0}))
	_check(Appraisal.affix_text({"id": "attack_pct", "value": 0.125}) == "攻擊力 + 12.5%", "percent text: %s" % Appraisal.affix_text({"id": "attack_pct", "value": 0.125}))
	_check(Appraisal.affix_text({"id": "lifesteal_pct", "value": 0.07}) == "造成傷害的 7% 吸血", "lifesteal text: %s" % Appraisal.affix_text({"id": "lifesteal_pct", "value": 0.07}))
	_check(Appraisal.affix_text({"id": "gone", "value": 1.0}) == "gone", "an affix that is no longer in the config does not break the tooltip")

## DEC-408: elemental resistances were removed; saved gear that has them gets another affix instead.
func _test_retired_affixes() -> void:
	var keep := {"id": "attack_flat", "value": 77.0}
	var make := func(iid: String, appraised: bool) -> Dictionary:
		var inst := _item("ring", [{"id": "fire_resist_pct", "value": 0.2}, keep.duplicate(), {"id": "ice_resist_pct", "value": 0.1},
			{"id": "lightning_resist_pct", "value": 0.1}, {"id": "poison_resist_pct", "value": 0.05}, {"id": "hp_pct", "value": 0.08}], appraised)
		inst["instance_id"] = iid
		return inst
	var acc := AccountSave.create_empty_account()
	var ch := AccountSave.create_character(0, "Old", "male")
	ch["equipment"]["ring"] = make.call("old-worn", true)
	ch["inventory"][20] = make.call("old-bag", false)
	acc["characters"][0] = ch
	acc["shared_stash"].append(make.call("old-stash", true))
	_check(Saves.save_account(acc), "a save with resistance gear is written")
	var first := Saves.load_account()
	var second := Saves.load_account()
	_check(not first.is_empty() and str(first) == str(second), "it loads, and loading it again gives the same potential")
	var defs := _defs()
	var got: Array = [first["characters"][0]["equipment"]["ring"], first["characters"][0]["inventory"][20], first["shared_stash"][0]]
	var ok := true
	for inst: Dictionary in got:
		var affixes: Array = inst["affixes"]
		ok = ok and affixes.size() == 6 and str(affixes[1]["id"]) == "attack_flat" and float(affixes[1]["value"]) == 77.0 and str(affixes[5]["id"]) == "hp_pct"
		for a: Dictionary in affixes:
			var def: Dictionary = defs.get(str(a["id"]), {})
			ok = ok and not def.is_empty()
			if def.is_empty() or a["value"] == 77.0:
				continue
			var growth := 1.0 if bool(def["is_percent"]) else 1.0 + int(inst["level"]) * 0.08
			ok = ok and float(a["value"]) >= float(def["min"]) * growth - 0.51 and float(a["value"]) <= float(def["max"]) * growth + 0.51
	_check(ok, "worn, bag and stash gear keep six affixes; only the resistances changed, to values in range")
	_check(bool(got[0]["appraised"]) and not bool(got[1]["appraised"]), "appraised and unappraised stay as they were")
	_check(str(got[0]["affixes"]) != str(got[1]["affixes"]), "different items get different potential")
	_check(Saves.save_account(first) and str(Saves.load_account()) == str(first), "saving and loading again changes nothing more")
	Saves.delete_account_save()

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

func _reset_bag() -> void:
	for i in range(1, player.TOTAL_SLOTS):
		player.slots[i] = {}
	player.equipment_slots["ring"] = null
	player.gold = 0
	player.recalculate_stats()

func _on_ground(id: String) -> int:
	var n := 0
	for d in get_nodes_in_group("loot_drops"):
		if str(d.get("item_id")) == id:
			n += int(d.get("amount"))
	return n

func _clear_loot() -> void:
	for d in get_nodes_in_group("loot_drops"):
		d.free()

func _test_shop() -> void:
	_reset_bag()
	var row := {}
	for offer: Dictionary in root.get_node("ItemDB").get_shop_stock():
		if str(offer["id"]) == Appraisal.ITEM_ID:
			row = offer
	_check(int(row.get("price", 0)) == 50, "merchants sell the magnifier for 50 gold (from config)")
	player.gold = 120
	_check(player.buy_shop_item(Appraisal.ITEM_ID, 1, 50) and player.buy_shop_item(Appraisal.ITEM_ID, 1, 50)
		and player.get_item_count(Appraisal.ITEM_ID) == 2 and player.gold == 20, "buying two takes 100 gold and they stack")
	_check(not player.buy_shop_item(Appraisal.ITEM_ID, 1, 50) and player.gold == 20, "without enough gold nothing is bought")
	_check(root.get_node("ItemDB").get_sell_price(Appraisal.ITEM_ID) < 50, "selling one back pays less than it costs")

func _kill(kind: String, by: Node) -> void:
	_clear_loot()
	var spot: Vector2 = player.global_position + Vector2(60, 0)
	var e: CharacterBody2D
	if kind == "boss":
		e = WildSpawner.spawn_boss(world, "boss_gorilla", 20, spot)
	elif kind == "wild":
		e = WildSpawner.spawn_monster(world, "blade_statue", 20, "normal", spot)
	else:
		e = CharacterBody2D.new()
		e.set_script(load("res://scripts/slime_king.gd" if kind == "king" else "res://scripts/slime.gd"))
		if kind == "king":
			e.setup("dungeon_king", spot, world)
		else:
			e.setup("green", spot, world)
		world.enemy_container.add_child(e)
		await process_frame
	e.set_physics_process(false)
	e.take_damage(999999999, Vector2.ZERO, false, by)
	await process_frame

func _test_kill_drops() -> void:
	Appraisal.set_drop_chance_override(1.0)
	for kind: String in ["wild", "boss", "slime", "king"]:
		await _kill(kind, player)
		# A field boss adds its guaranteed magnifier to the random one (DEC-409).
		var want: int = 1 + (int(load("res://scripts/enemies/enemy_data.gd").runtime()["boss_drops"]["magnifier"]) if kind == "boss" else 0)
		_check(_on_ground(Appraisal.ITEM_ID) == want, "%s killed by the player drops %d magnifier(s) at chance 1" % [kind, want])
	await _kill("wild", null)
	_check(_on_ground(Appraisal.ITEM_ID) == 0, "a monster the player side never hit drops none")
	Appraisal.set_drop_chance_override(0.0)
	await _kill("wild", player)
	_check(_on_ground(Appraisal.ITEM_ID) == 0, "chance 0 drops none")
	Appraisal.set_drop_chance_override(-1.0)
	_check(is_equal_approx(Appraisal.drop_chance(), 0.03), "the configured drop chance is 3%")
	_clear_loot()

func _test_drop_bonus() -> void:
	_reset_bag()
	_check(DropBonus.gold(100, player) == 100 and is_equal_approx(DropBonus.chance(0.2, player), 0.2), "no bonus: gold and chances unchanged")
	player.equipment_slots["ring"] = _item("ring", [{"id": "gold_drop_pct", "value": 0.25}, {"id": "item_drop_pct", "value": 0.15}])
	player.recalculate_stats()
	var total := 0
	for i in range(4000):
		total += DropBonus.gold(3, player)
	_check(absf(float(total) / 4000.0 - 3.75) < 0.05, "+25%% gold gives a quarter more on average, also on small piles (%.2f from 3)" % (float(total) / 4000.0))
	_check(is_equal_approx(DropBonus.chance(0.2, player), 0.23) and DropBonus.chance(0.95, player) == 1.0, "+15% item drop turns 20% into 23% and stops at 100%")
	_check(is_equal_approx(Appraisal.drop_chance(DropBonus.item_mult(player)), 0.0345), "the bonus reaches the magnifier chance")
	_check(DropBonus.gold(10, null) == 10, "without a player there is no bonus")
	_reset_bag()

func _test_transaction() -> void:
	_reset_bag()
	var affixes := [{"id": "attack_flat", "value": 200.0}, {"id": "hp_flat", "value": 300.0}]
	var ring := _item("ring", affixes.duplicate(true), false)
	player.slots[20] = ring
	var iid := str(ring["instance_id"])
	var none: Dictionary = player.appraise_equipment("bag", 20, iid)
	_check(not bool(none["ok"]) and str(none["reason"]) == "no_magnifier" and not bool(player.slots[20]["appraised"]), "no magnifier: refused, nothing changes")
	player.pickup_item(Appraisal.ITEM_ID, 3)
	var moved: Dictionary = player.appraise_equipment("bag", 20, "someone-else")
	_check(str(moved["reason"]) == "stale" and player.get_item_count(Appraisal.ITEM_ID) == 3, "a different item in that slot: refused, nothing spent")
	var ok: Dictionary = player.appraise_equipment("bag", 20, iid)
	_check(bool(ok["ok"]) and bool(player.slots[20]["appraised"]) and player.get_item_count(Appraisal.ITEM_ID) == 2, "appraising takes exactly one magnifier")
	_check(str(player.slots[20]["affixes"]) == str(affixes) and str(player.slots[20]["instance_id"]) == iid, "it reveals the potential fixed at the drop")
	var again: Dictionary = player.appraise_equipment("bag", 20, iid)
	_check(str(again["reason"]) == "already_appraised" and player.get_item_count(Appraisal.ITEM_ID) == 2, "a second click is refused and free")
	_check(str(player.appraise_equipment("bag", 21, "")["reason"]) == "not_equipment", "an empty slot is refused")

	# Worn: allowed while unappraised, base stats only, then the stats rise at once.
	_reset_bag()
	player.slots[20] = _item("ring", affixes.duplicate(true), false)
	player.pickup_item(Appraisal.ITEM_ID, 1)
	_check(bool(player.equip_from_inventory(20)["ok"]), "an unappraised item can be worn")
	var atk: int = player.computed_stats["attack"]
	var mhp: int = player.max_hp
	var worn: Dictionary = player.get_equipped_item("ring")
	_check(not bool(worn["appraised"]) and (worn["affixes"] as Array).size() == 2, "wearing it keeps the potential hidden")
	player.appraise_equipment("equipped", "ring", str(worn["instance_id"]))
	_check(int(player.computed_stats["attack"]) >= atk + 200 and player.max_hp >= mhp + 300, "appraising worn gear raises the character (%d -> %d attack)" % [atk, int(player.computed_stats["attack"])])
	player.pickup_item("enhancement_stone", 1)
	player.gold = 100
	player.enhance_equipment("equipped", "ring", 0)
	_check(int(player.get_equipped_item("ring")["enhance_level"]) == 1 and str(player.get_equipped_item("ring")["affixes"]) == str(affixes), "enhancing leaves the potential alone")

func _test_backpack_ui() -> void:
	_reset_bag()
	player.slots[20] = _item("ring", [{"id": "attack_flat", "value": 77.0}, {"id": "hp_pct", "value": 0.08}], false)
	player.pickup_item(Appraisal.ITEM_ID, 2)
	hud.call("_set_panel", hud._backpack_panel)
	hud.call("_on_slot_clicked", 20)
	await process_frame
	var mark: Label = (hud._bag_icons[20] as TextureRect).get_node_or_null("UnappraisedMark")
	_check(mark != null and mark.visible, "the bag slot shows the ？ mark")
	var text: String = hud._equip_tooltip.get_rendered_text()
	_check(text.contains("未鑑定") and not text.contains("77"), "the details say 未鑑定 and do not leak the values")
	var btn: Button = hud._use_btn
	_check(btn.text.begins_with("鑑定") and not btn.disabled, "the button offers to appraise: %s" % btn.text)
	btn.pressed.emit()
	btn.pressed.emit()
	await process_frame
	text = hud._equip_tooltip.get_rendered_text()
	_check(player.get_item_count(Appraisal.ITEM_ID) == 1 and bool(player.slots[20]["appraised"]), "two fast clicks spend one magnifier")
	_check(text.contains("攻擊力 + 77") and text.contains("HP + 8%") and not mark.visible, "the values appear and the mark goes away")
	_check(btn.text == "使用消耗品" and btn.disabled, "the button goes back to normal")
	player.slots[21] = _item("boots", [{"id": "hp_flat", "value": 5.0}], false)
	player.call("_take_items_silent", Appraisal.ITEM_ID, 1)
	hud.set("_selected_bag_slot", -1)
	hud.call("_on_slot_clicked", 21)
	_check(btn.disabled and btn.text.contains("缺少放大鏡"), "without a magnifier the button is off and says why: %s" % btn.text)
	hud.close_panels()

func _test_stash_and_reload() -> void:
	var acc := AccountSave.create_empty_account()
	var chars: Array = acc["characters"]
	chars[0] = AccountSave.create_character(0, "Seer", "male")
	acc["characters"] = chars
	acc["active_slot"] = 0
	game.set("_account_data", acc)
	game.set("active_account_slot", 0)
	_reset_bag()
	var hidden := EquipmentGenerator.generate_random_equipment(40, "armor", "", _rng(3))
	hidden["appraised"] = false
	var known := EquipmentGenerator.generate_random_equipment(40, "boots", "", _rng(4))
	known["appraised"] = true
	var stored := EquipmentGenerator.generate_random_equipment(40, "gloves", "", _rng(9))
	stored["appraised"] = false
	player.slots[20] = hidden.duplicate(true)
	player.slots[21] = known.duplicate(true)
	player.slots[22] = stored.duplicate(true)
	player.pickup_item(Appraisal.ITEM_ID, 4)
	_check(bool(game.call("deposit_item_to_stash", 22)["ok"]), "an unappraised item goes into the shared stash")
	_check(bool(game.call("save_active_account_slot")), "the account slot saves")
	game.free()
	game = null
	await process_frame
	MainScript.pending_account_slot = 0
	await _open_game(false)
	player.set_physics_process(false)
	_check(bool(game.call("withdraw_item_from_stash", 0)["ok"]), "and comes back out after a reload")
	var by_id := {}
	for s: Dictionary in player.slots:
		if s.has("instance_id"):
			by_id[str(s["instance_id"])] = s
	for pair: Array in [[hidden, "unappraised"], [known, "appraised"], [stored, "stashed"]]:
		var want: Dictionary = pair[0]
		var got: Dictionary = by_id.get(str(want["instance_id"]), {})
		var same := not got.is_empty() and bool(got["appraised"]) == bool(want["appraised"]) and (got["affixes"] as Array).size() == (want["affixes"] as Array).size()
		if same:
			for i in range((want["affixes"] as Array).size()):
				var x: Dictionary = want["affixes"][i]
				var y: Dictionary = got["affixes"][i]
				same = same and str(x["id"]) == str(y["id"]) and is_equal_approx(float(x["value"]), float(y["value"]))
		_check(same, "after a reload the %s item has the same state and potential" % pair[1])
	_check(player.get_item_count(Appraisal.ITEM_ID) == 4, "magnifiers are kept")
	# Gear saved before this feature: appraised, no affixes.
	var old := EquipmentInstance.sanitize_instance({"id": "eq_ring", "instance_id": "old-1", "rarity": "epic", "level": 12})
	_check(bool(old["appraised"]) and (old["affixes"] as Array).is_empty(), "older gear loads as before (appraised, no potential)")
