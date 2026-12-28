extends SceneTree

## AFX-004 / DIS-001: rerolling potential and dismantling gear. Pure rules, then the player
## transactions (nothing half done, repeated clicks refused), the two forge tabs and a reload.

const Saves = preload("res://scripts/save_manager.gd")
const Reforge = preload("res://scripts/equipment/reforge.gd")
const Appraisal = preload("res://scripts/equipment/appraisal.gd")
const EquipmentInstance = preload("res://scripts/equipment/equipment_instance.gd")
const EquipmentGenerator = preload("res://scripts/equipment/equipment_generator.gd")
const JobSystem = preload("res://scripts/core/job_system.gd")
const AccountSave = preload("res://scripts/core/account_save.gd")
const STONE := "enhancement_stone"
const REFORGE := "reforge_stone"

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
		printerr("[FAIL] verify_reforge_dismantle timed out")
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
	if is_instance_valid(game):
		game.free()
	game = null
	Saves.delete_save()
	Saves.delete_account_save()

func _run() -> void:
	await process_frame
	var stamp := Time.get_ticks_usec()
	Saves.save_path = "user://verify_reforge_%d.json" % stamp
	Saves.account_path = "user://verify_reforge_account_%d.json" % stamp
	Saves.delete_save()
	Saves.delete_account_save()
	MainScript = load("res://scripts/main.gd")
	_test_rules()
	await _open_game()
	_test_reforge()
	_test_dismantle()
	_test_lock()
	await _test_reforge_tab()
	await _test_dismantle_tab()
	await _test_reload()
	_cleanup()
	print("VERIFY_REFORGE_DISMANTLE %d checks, %d failures" % [_checks, _failures])
	quit(1 if _failures > 0 else 0)

func _make(id: String, rarity: String, affix_seed: int = 1, appraised: bool = true) -> Dictionary:
	var inst := EquipmentGenerator.create_instance(id, 20, rarity)
	inst["affixes"] = Appraisal.roll_affixes(int(inst["affix_slots"]), 20, _rng(affix_seed))
	inst["appraised"] = appraised
	return inst

func _test_rules() -> void:
	var costs: Array = []
	for n in range(-1, 7):
		costs.append(Reforge.cost(n))
	_check(costs == [-1, 1, 2, 6, 18, 54, 162, -1], "0-5 locked affixes cost 1/2/6/18/54/162 stones: %s" % str(costs))
	var yields: Array = []
	for r: String in EquipmentInstance.RARITY_ORDER:
		yields.append(Reforge.dismantle_yield({"rarity": r}))
	var icon := (root.get_node("PixelArt").call("get_tex", "item_reforge_stone") as Texture2D).get_size()
	_check(icon == Vector2(256, 256), "the reforge stone shows its drawn icon, not the placeholder: %s" % str(icon))
	_check(yields == [1, 2, 4, 8, 16, 32, 64], "qualities dismantle into 1/2/4/8/16/32/64: %s" % str(yields))
	var item := _make("eq_ring", "legendary")
	_check(bool(Reforge.preview(item, [0, 1, 2, 3, 4], 162)["affordable"]), "a six-affix item can lock five")
	_check(str(Reforge.preview(item, [0, 1, 2, 3, 4, 5], 999)["reason"]) == "too_many_locks", "but not all six")
	_check(str(Reforge.preview(_make("eq_ring", "common"), [0], 999)["reason"]) == "too_many_locks", "a one-affix item cannot lock any")
	_check(str(Reforge.preview(item, [1, 1], 999)["reason"]) == "bad_lock" and str(Reforge.preview(item, [6], 999)["reason"]) == "bad_lock",
		"repeated or missing lock indexes are refused")
	_check(str(Reforge.preview(_make("eq_ring", "rare", 1, false), [], 9)["reason"]) == "unappraised", "an unappraised item must be appraised first")
	_check(str(Reforge.preview(item, [0], 1)["reason"]) == "not_enough_stones", "too few stones is reported")
	var starter := EquipmentGenerator.create_starter_weapon("starter_warrior")
	_check(not Reforge.is_eligible(starter) and not Reforge.is_eligible({"id": "novice_club", "count": 3}) and Reforge.is_eligible(item),
		"starter and shop weapons are excluded, dropped gear is not")
	var ok := true
	var changed := 0
	for i in range(300):
		var got := Reforge.reroll(item, [1, 4], 150, _rng(i))
		ok = ok and got.size() == 6 and got[1] == item["affixes"][1] and got[4] == item["affixes"][4]
		if got[0] != item["affixes"][0]:
			changed += 1
	_check(ok and changed > 290, "locked affixes keep place and value, the others are rolled again")
	var high := 0.0
	for i in range(400):
		for a: Dictionary in Reforge.reroll(item, [], 150, _rng(i)):
			if str(a["id"]) == "hp_flat":
				high = maxf(high, float(a["value"]))
	_check(high > 1300.0 and high <= 1560.0, "flat values follow the character level at the reroll (Lv.150 HP up to %d)" % int(high))

func _count(id: String) -> int:
	return player.get_item_count(id)

func _test_reforge() -> void:
	_reset_bag()
	var item := _make("eq_ring", "epic")
	player.slots[20] = item
	var id := str(item["instance_id"])
	var seen: Array = item["affixes"].duplicate(true)
	_check(str(player.reforge_equipment("bag", 20, id, seen, [])["reason"]) == "not_enough_stones" and player.slots[20]["affixes"] == seen, "no stones: refused, nothing changes")
	player.pickup_item(REFORGE, 10)
	var res: Dictionary = player.reforge_equipment("bag", 20, id, seen, [0, 2], _rng(8))
	var now: Array = player.slots[20]["affixes"]
	_check(bool(res["ok"]) and _count(REFORGE) == 4, "two locks take exactly 6 stones")
	_check(now.size() == 4 and now[0] == seen[0] and now[2] == seen[2] and now != seen, "the two locked affixes stay")
	_check(str(player.reforge_equipment("bag", 20, id, seen, [0, 2])["reason"]) == "stale" and _count(REFORGE) == 4 and player.slots[20]["affixes"] == now, "the same click again is refused and free")
	_check(str(player.reforge_equipment("bag", 20, "other", now, [])["reason"]) == "stale", "another item in that slot is refused")
	_check(str(player.slots[20]["instance_id"]) == id and int(player.slots[20]["level"]) == 20 and player.slots[20]["base_stats"] == item["base_stats"], "level, base stats and id do not change")
	# Gear from before potential existed gets its full set.
	var old := EquipmentGenerator.create_instance("eq_boots", 12, "rare")
	player.slots[21] = old
	player.reforge_equipment("bag", 21, str(old["instance_id"]), [], [])
	_check((player.slots[21]["affixes"] as Array).size() == 3 and _count(REFORGE) == 3, "older gear without potential gets all its affixes for 1 stone")
	# Worn gear updates the character at once.
	var ring := _make("eq_ring", "common")
	ring["affixes"] = [{"id": "attack_flat", "value": 500.0}]
	player.equipment_slots["ring"] = ring
	player.recalculate_stats()
	var atk: int = player.computed_stats["attack"]
	var s := 0
	while str(Reforge.reroll(ring, [], player.level, _rng(s))[0]["id"]).begins_with("attack"):
		s += 1
	player.reforge_equipment("equipped", "ring", str(ring["instance_id"]), ring["affixes"], [], _rng(s))
	_check(int(player.computed_stats["attack"]) <= atk - 500, "rerolling worn gear changes the character at once (%d -> %d attack)" % [atk, int(player.computed_stats["attack"])])

func _test_dismantle() -> void:
	_reset_bag()
	var a := _make("eq_ring", "rare")
	var b := _make("weapon_mage_orb", "ancient", 2, false)
	var c := _make("eq_boots", "common")
	player.slots[3] = a
	player.slots[20] = b
	player.slots[21] = c
	var ids := [str(a["instance_id"]), str(b["instance_id"])]
	var res: Dictionary = player.dismantle_equipment(ids)
	_check(bool(res["ok"]) and int(res["count"]) == 2 and _count(STONE) == 68 and _count(REFORGE) == 68, "a rare and an ancient item give 4 + 64 of each stone")
	_check(player.slots[21].get("instance_id", "") == c["instance_id"] and player.list_forge_items().filter(func(e: Dictionary) -> bool: return ids.has(str(e["item"]["instance_id"]))).is_empty(), "only the chosen items are gone")
	_check(str(player.dismantle_equipment(ids)["reason"]) == "stale" and _count(STONE) == 68, "the same request again gives nothing")
	_check(str(player.dismantle_equipment([str(c["instance_id"]), "gone"])["reason"]) == "stale" and not player.slots[21].is_empty(), "one missing item refuses the whole batch")
	_check(str(player.dismantle_equipment([])["reason"]) == "stale", "an empty batch is refused")
	var worn := _make("eq_ring", "epic")
	player.equipment_slots["ring"] = worn
	_check(not bool(player.dismantle_equipment([str(worn["instance_id"])])["ok"]) and not player.get_equipped_item("ring").is_empty(), "worn gear cannot be dismantled")
	var starter := EquipmentGenerator.create_starter_weapon("starter_warrior")
	player.slots[22] = starter
	_check(not bool(player.dismantle_equipment([str(starter["instance_id"])])["ok"]) and not player.slots[22].is_empty(), "a starter weapon cannot be dismantled")
	# Full bag: one freed slot is not enough for two kinds of stone.
	_reset_bag()
	for i in range(1, player.TOTAL_SLOTS):
		player.slots[i] = _make("eq_boots", "common", i)
	var one := [str(player.slots[5]["instance_id"])]
	_check(str(player.dismantle_equipment(one)["reason"]) == "inventory_full" and not player.slots[5].is_empty() and _count(STONE) == 0, "no room for the stones: refused, the item stays")
	_check(bool(player.dismantle_equipment(one + [str(player.slots[6]["instance_id"])])["ok"]) and _count(STONE) == 2 and _count(REFORGE) == 2, "two items free enough room")

func _test_lock() -> void:
	_reset_bag()
	var a := _make("eq_ring", "epic")
	player.slots[20] = a
	var id := str(a["instance_id"])
	_check(player.set_equipment_locked("bag", 20, id, true) and bool(player.slots[20]["locked"]), "an item can be locked")
	_check(str(player.dismantle_equipment([id])["reason"]) == "locked" and player.sell_slot_item(20) == 0 and not player.slots[20].is_empty() and player.gold == 0, "a locked item cannot be dismantled or sold")
	_check(not player.set_equipment_locked("bag", 20, "other", false), "a different item in that slot is not unlocked")
	player.set_equipment_locked("bag", 20, id, false)
	_check(player.sell_slot_item(20) > 0, "after unlocking it can be sold")

func _test_reforge_tab() -> void:
	_reset_bag()
	player.equipment_slots["weapon"] = null
	var item := _make("eq_ring", "epic")
	player.slots[20] = item
	player.slots[21] = _make("eq_boots", "rare", 3, false)
	player.slots[22] = EquipmentGenerator.create_starter_weapon("starter_warrior")
	player.pickup_item(REFORGE, 3)
	hud.open_forge_panel()
	var panel: PanelContainer = hud._forge_panel
	panel.set_tab(1)
	await process_frame
	var tab: Node = panel.reforge_tab
	_check(tab.visible and tab.get_entries().size() == 2, "the tab lists dropped gear only")
	tab.select_entry(0)
	_check(tab.get_text().contains(Appraisal.affix_text(item["affixes"][0])) and tab.get_text().contains("持有 3") and tab.is_confirm_enabled(), "it shows the affixes, the price and what is owned")
	tab.set_affix_locked(0, true)
	tab.set_affix_locked(1, true)
	_check(not tab.is_confirm_enabled() and tab.get_text().contains("需要 6"), "locking two asks for 6 stones and turns the button off")
	tab.set_affix_locked(1, false)
	var keep: Dictionary = item["affixes"][0]
	var r1: Dictionary = tab.press_reforge()
	var r2: Dictionary = tab.press_reforge()
	_check(bool(r1["ok"]) and not bool(r2["ok"]) and _count(REFORGE) == 1 and player.slots[20]["affixes"][0] == keep, "two fast clicks reroll once and keep the locked affix")
	tab.select_entry(1)
	_check(not tab.is_confirm_enabled() and tab.get_text().contains("未鑑定"), "an unappraised item only shows how to appraise it")

func _test_dismantle_tab() -> void:
	_reset_bag()
	for i in range(3):
		player.slots[10 + i] = _make("eq_boots", "common", i)
	player.slots[13] = _make("eq_ring", "epic")
	player.slots[11]["locked"] = true
	var panel: PanelContainer = hud._forge_panel
	panel.set_tab(2)
	await process_frame
	var tab: Node = panel.dismantle_tab
	_check(tab.visible and tab.get_entries().size() == 4 and not tab.is_confirm_enabled(), "the tab lists the bag; nothing is ticked at first")
	tab.toggle_quality("common")
	_check(tab.get_checked().size() == 2 and tab.get_text().contains("強化石 2"), "ticking a quality skips the locked item")
	tab.toggle_quality("common")
	_check(tab.get_checked().is_empty(), "pressing it again clears them")
	tab.toggle_quality("common")
	_check(str(tab.press_dismantle()["reason"]) == "confirm" and _count(STONE) == 0 and tab.get_text().contains("再按一次"), "the first press only asks to confirm")
	tab.set_checked(str(player.slots[13]["instance_id"]), true)
	_check(str(tab.press_dismantle()["reason"]) == "confirm", "changing the selection asks again")
	_check(bool(tab.press_dismantle()["ok"]) and _count(STONE) == 10 and _count(REFORGE) == 10 and tab.get_entries().size() == 1, "the second press dismantles the three ticked items")
	_check(str(tab.press_dismantle()["reason"]) == "no_selection" and _count(STONE) == 10, "a further click does nothing")
	hud.close_panels()

func _test_reload() -> void:
	var acc := AccountSave.create_empty_account()
	var chars: Array = acc["characters"]
	chars[0] = AccountSave.create_character(0, "Smith", "male")
	acc["characters"] = chars
	acc["active_slot"] = 0
	game.set("_account_data", acc)
	game.set("active_account_slot", 0)
	_reset_bag()
	var item := _make("eq_ring", "unique")
	player.slots[20] = item
	player.pickup_item(REFORGE, 5)
	player.reforge_equipment("bag", 20, str(item["instance_id"]), item["affixes"], [3])
	player.set_equipment_locked("bag", 20, str(item["instance_id"]), true)
	var want: Array = player.slots[20]["affixes"].duplicate(true)
	_check(bool(game.call("save_active_account_slot")), "the account slot saves")
	game.free()
	game = null
	await process_frame
	MainScript.pending_account_slot = 0
	await _open_game(false)
	player.set_physics_process(false)
	var got: Dictionary = player.slots[20]
	var same := str(got.get("instance_id", "")) == str(item["instance_id"]) and bool(got.get("locked", false)) and (got["affixes"] as Array).size() == want.size()
	for i in range(want.size()):
		same = same and str(got["affixes"][i]["id"]) == str(want[i]["id"]) and is_equal_approx(float(got["affixes"][i]["value"]), float(want[i]["value"]))
	_check(same and _count(REFORGE) == 3, "after a reload the new potential, the lock and the stones are kept")
	_check(bool(player.reforge_equipment("bag", 20, str(got["instance_id"]), (got["affixes"] as Array).duplicate(true), [])["ok"]), "and the item can be rerolled again")

func _rng(s: int) -> RandomNumberGenerator:
	var rng := RandomNumberGenerator.new()
	rng.seed = s
	return rng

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
