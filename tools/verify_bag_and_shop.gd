extends SceneTree

## BAG-001 / SHOP-001: the 240-slot bag in five pages, growing and backing up 32-slot saves, moving
## items between pages, and selling many items at once (nothing half done, repeats refused).

const Saves = preload("res://scripts/save_manager.gd")
const AccountSave = preload("res://scripts/core/account_save.gd")
const EquipmentGenerator = preload("res://scripts/equipment/equipment_generator.gd")
const PAGE := 48
const START := 8

var game: Node2D
var player: CharacterBody2D
var hud: CanvasLayer
var item_db: Node
var _checks := 0
var _failures := 0

func _initialize() -> void:
	_run.call_deferred()
	create_timer(180.0).timeout.connect(func():
		printerr("[FAIL] verify_bag_and_shop timed out")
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
	Saves.save_path = "user://verify_bag_%d.json" % stamp
	Saves.account_path = "user://verify_bag_account_%d.json" % stamp
	Saves.delete_save()
	Saves.delete_account_save()
	_test_old_account()
	_test_old_savegame()
	game = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	root.add_child(game)
	for i in range(5):
		await process_frame
	player = game.get_node("Player")
	hud = game.get_node("HUD")
	item_db = root.get_node("ItemDB")
	_check(player.TOTAL_SLOTS == AccountSave.INVENTORY_SIZE and player.TOTAL_SLOTS == 248 and player.get_backpack_capacity() == 240 \
		and player.BACKPACK_START == START and player.BACKPACK_PAGE_SIZE == PAGE, "240 bag slots, same size in game and in the save")
	_test_bag_rules()
	await _test_bag_window()
	_test_sell_rules()
	await _test_sell_window()
	await _test_full_bag_speed()
	_cleanup()
	print("VERIFY_BAG_AND_SHOP %d checks, %d failures" % [_checks, _failures])
	quit(1 if _failures > 0 else 0)

func _write(path: String, data: Variant) -> void:
	var f := FileAccess.open(path, FileAccess.WRITE)
	f.store_string(JSON.stringify(data))
	f.close()

func _old_account() -> Dictionary:
	var acc := AccountSave.create_empty_account()
	acc["active_slot"] = 0
	for s in [0, 2]:
		var ch := AccountSave.create_character(s, "Old%d" % s, "male")
		var inv: Array = []
		for _i in range(32):
			inv.append({})
		inv[1] = {"id": "hp_potion", "count": 5 + s}
		inv[31] = {"id": "slime_core", "count": 3}
		ch["inventory"] = inv
		ch["gold"] = 777
		acc["characters"][s] = ch
	return acc

func _test_old_account() -> void:
	var path := Saves.account_path
	var copy := path + Saves.OLD_BAG_BACKUP_SUFFIX
	_write(path, _old_account())
	var old_text := FileAccess.get_file_as_string(path)
	var acc := Saves.load_account()
	_check(not acc.is_empty(), "a save with 32 slots still loads")
	if acc.is_empty():
		return
	var ok := true
	for s in [0, 2]:
		var inv: Array = acc["characters"][s]["inventory"]
		ok = ok and inv.size() == 248 and int(inv[1]["count"]) == 5 + s and int(inv[31]["count"]) == 3 and inv[32] == {} and inv[247] == {}
	_check(ok and int(acc["characters"][0]["gold"]) == 777, "every item keeps its slot and the new slots are empty")
	_check(FileAccess.get_file_as_string(copy) == old_text, "the old file is copied unchanged before anything is written")
	_check(Saves.save_account(acc) and Saves.save_account(acc) and Saves.load_account()["characters"][2]["inventory"].size() == 248, "it saves and reloads at the new size")
	_check(FileAccess.get_file_as_string(copy) == old_text, "later saves leave that copy alone")
	# Overwriting an old file that was never loaded keeps it as .bak instead of dropping it.
	_write(path, _old_account())
	old_text = FileAccess.get_file_as_string(path)
	Saves.save_account(acc)
	_check(FileAccess.get_file_as_string(path + ".bak") == old_text, "an old file is a valid previous save")
	# Main file broken, .bak still old.
	_write(path, "broken")
	_check(Saves.load_account().get("characters", [null])[0] != null, "falls back to an old .bak")
	for size in [0, 31, 33, 247, 249]:
		var bad := _old_account()
		(bad["characters"][0]["inventory"] as Array).resize(size)
		for i in range(size):
			bad["characters"][0]["inventory"][i] = {}
		AccountSave.grow_old_inventories(bad)
		ok = ok and not AccountSave.validate_account(bad).is_empty()
	_check(ok, "other bag sizes are still refused")
	Saves.delete_account_save()

func _test_old_savegame() -> void:
	var slots: Array = []
	for _i in range(32):
		slots.append({})
	slots[9] = {"id": "berry", "count": 4}
	var legacy := {
		"version": 1, "job_id": "novice", "gender": "male", "level": 3, "exp": 0, "hp": 50, "gold": 10,
		"selected_slot": 0, "slots": slots, "current_scene": "tutorial_star_origin", "tutorial_completed": true,
		"core_is_active": false, "core_shards_inserted": 0, "opened_landmark_chests": {}, "pending_chest_loot": {},
	}
	legacy["current_scene"] = load("res://scripts/world_registry.gd").SCENE_TUTORIAL
	_write(Saves.save_path, legacy)
	var data: Dictionary = Saves._read(Saves.save_path)
	_check(not data.is_empty() and (data["slots"] as Array).size() == 248 and int(data["slots"][9]["count"]) == 4, "the older single-character file grows too")
	var migrated := Saves.migrate_legacy_save_to_v3()
	_check(bool(migrated["ok"]) and int(migrated["account"]["characters"][0]["inventory"][9]["count"]) == 4, "and still migrates to an account")
	Saves.delete_save()
	Saves.delete_account_save()

func _reset() -> void:
	for i in range(1, player.TOTAL_SLOTS):
		player.slots[i] = {}
	player.gold = 0
	player.call("_inventory_updated")

func _gear(rarity: String, enhance := 0, locked := false) -> Dictionary:
	var item := EquipmentGenerator.create_instance("eq_ring", 20, rarity)
	item["enhance_level"] = enhance
	item["locked"] = locked
	return item

func _test_bag_rules() -> void:
	_reset()
	for i in range(PAGE):
		player.slots[START + i] = _gear("common")
	_check(player.pickup_item_entry(_gear("rare")) and str(player.slots[START + PAGE].get("rarity", "")) == "rare", "with page 1 full, a pickup lands on page 2")
	_check(player.get_page_used_count(0) == PAGE and player.get_page_used_count(1) == 1 and player.get_backpack_used_count() == PAGE + 1, "pages report how full they are")
	_check(not player.move_slot_to_page(START + PAGE, 0) and not player.slots[START + PAGE].is_empty(), "a full page takes nothing and the item stays")
	_check(not player.move_slot_to_page(START, 0) and not player.move_slot_to_page(START, 5) and not player.move_slot_to_page(START, -1) \
		and not player.move_slot_to_page(0, 1), "same page, missing pages and the weapon slot are refused")
	var id := str(player.slots[START + 3]["instance_id"])
	_check(player.move_slot_to_page(START + 3, 4) and str(player.slots[START + 4 * PAGE]["instance_id"]) == id and player.slots[START + 3].is_empty(), "gear moves to the first empty slot of page 5")
	player.slots[START + 4 * PAGE + 7] = {"id": "berry", "count": 5}
	player.slots[2] = {"id": "berry", "count": 6}
	_check(player.move_slot_to_page(2, 4) and int(player.slots[START + 4 * PAGE + 7]["count"]) == 11 and player.slots[2].is_empty(), "a stack joins the matching stack on that page")
	player.call("sort_backpack")
	_check(player.get_page_used_count(0) == PAGE and player.get_page_used_count(1) == 2 and player.get_page_used_count(4) == 0 \
		and str(player.slots[START]["rarity"]) == "rare" and str(player.slots[START + PAGE + 1]["id"]) == "berry" and player.get_item_count("berry") == 11,
		"sorting packs all pages: gear first, best quality first")
	for i in range(1, player.TOTAL_SLOTS):
		if player.slots[i].is_empty():
			player.slots[i] = _gear("common")
	_check(player.get_backpack_used_count() == 240 and not player.pickup_item_entry(_gear("common")), "the 241st bag item is refused")

func _settle() -> void:
	for i in range(3):
		await process_frame

func _test_bag_window() -> void:
	_reset()
	player.slots[START] = _gear("common")
	player.slots[START + PAGE * 2 + 5] = _gear("epic")
	hud.call("open_backpack_panel")
	await _settle()
	var tabs: Array = hud.get("_bag_page_btns")
	_check(tabs.size() == 5 and (tabs[0] as Button).text == "1（1/48）" and (tabs[2] as Button).text == "3（1/48）", "five tabs show how full each page is")
	var boxes: Array = hud.get("_bag_boxes")
	_check(boxes.size() == START + PAGE, "one page of boxes is reused for all pages")
	(tabs[2] as Button).pressed.emit()
	var icon: TextureRect = hud.get("_bag_icons")[START + 5]
	_check(icon.texture != null and (hud.get("_bag_icons")[START] as TextureRect).texture == null, "opening page 3 shows its items")
	var btn: Button = boxes[START + 5].get_child(0)
	btn.pressed.emit()
	_check(int(hud.get("_selected_bag_slot")) == START + PAGE * 2 + 5, "a click selects the slot of the open page")
	var lock: Button = hud.get("_lock_btn")
	lock.pressed.emit()
	_check(bool(player.slots[START + PAGE * 2 + 5]["locked"]) and lock.text == "解除鎖定", "the lock button locks the chosen gear")
	lock.pressed.emit()
	_check(not bool(player.slots[START + PAGE * 2 + 5]["locked"]), "and unlocks it")
	(tabs[0] as Button).pressed.emit()
	(boxes[START + 9].get_child(0) as Button).pressed.emit()
	_check(str(player.slots[START + 9].get("rarity", "")) == "epic", "select, change page, click: the item moves there")
	hud.call("_on_item_dropped_on_page", START + 9, 3)
	_check(str(player.slots[START + PAGE * 3].get("rarity", "")) == "epic" and (tabs[3] as Button).button_pressed, "dropping on a tab puts it on that page and opens it")
	await _test_real_drag(tabs, boxes)
	var panel: Control = hud.get("_backpack_panel")
	_check(panel.get_combined_minimum_size().y <= panel.offset_bottom - panel.offset_top and panel.get_combined_minimum_size().x <= panel.offset_right - panel.offset_left,
		"the window content fits its frame: %s" % str(panel.get_combined_minimum_size()))
	hud.call("close_panels")

func _mouse(pos: Vector2, press := -1) -> void:
	var e: InputEventMouse
	if press < 0:
		e = InputEventMouseMotion.new()
		e.relative = Vector2(20, 0)
		e.button_mask = MOUSE_BUTTON_MASK_LEFT
	else:
		e = InputEventMouseButton.new()
		e.button_index = MOUSE_BUTTON_LEFT
		e.pressed = press == 1
	e.position = pos
	e.global_position = pos
	root.push_input(e, true)

## Drags page 4's item with real mouse events: hold over tab 2 until it opens, drop on a slot.
func _test_real_drag(tabs: Array, boxes: Array) -> void:
	await _settle()
	var from: Vector2 = (boxes[START] as Control).get_global_rect().get_center()
	var tab: Vector2 = (tabs[1] as Control).get_global_rect().get_center()
	_mouse(from)
	_mouse(from, 1)
	for i in range(1, 4):
		_mouse(from + Vector2(12 * i, 0))
		await process_frame
	_check(root.gui_is_dragging(), "holding the button on an item starts a drag")
	root.warp_mouse(tab)
	_mouse(tab)
	(tabs[1] as Button).set("_hover_left", 0.0) # headless has no real cursor to rest on the tab
	(tabs[1] as Button).emit_signal("drag_hovered")
	_check(int(hud.get("_bag_page")) == 1, "resting on a tab opens its page while dragging")
	var to: Vector2 = (boxes[START + 20] as Control).get_global_rect().get_center()
	_mouse(to)
	_mouse(to, 0)
	await process_frame
	_check(str(player.slots[START + PAGE + 20].get("rarity", "")) == "epic" and player.slots[START + PAGE * 3].is_empty(), "letting go on a slot there moves the item")

func _req(idx: int) -> Dictionary:
	var s: Dictionary = player.slots[idx]
	return {"slot": idx, "id": s["id"], "count": int(s.get("count", 1)), "instance_id": str(s.get("instance_id", ""))}

func _test_sell_rules() -> void:
	_reset()
	player.slots[START] = _gear("common")
	player.slots[START + 200] = _gear("ancient", 5)
	player.slots[START + 60] = {"id": "slime_gel", "count": 10}
	player.slots[START + 61] = _gear("common", 0, true)
	var price: int = item_db.get_sell_price_for_entry(player.slots[START]) + item_db.get_sell_price_for_entry(player.slots[START + 200]) + 40
	var reqs := [_req(START), _req(START + 200), _req(START + 60)]
	var before: Array = player.slots.duplicate(true)
	_check(str(player.sell_entries(reqs + [_req(START + 61)])["reason"]) == "locked" and player.slots == before and player.gold == 0, "one locked item stops the whole sale")
	_check(str(player.sell_entries([_req(START), _req(START)])["reason"]) == "stale" and player.slots == before, "the same slot twice is refused")
	var wrong := _req(START + 60)
	wrong["count"] = 9
	_check(str(player.sell_entries([_req(START), wrong])["reason"]) == "stale" and player.slots == before and player.gold == 0, "a stack that changed stops the whole sale")
	_check(str(player.sell_entries([])["reason"]) == "no_selection", "nothing ticked sells nothing")
	var emitted := [0]
	var count_signal := func(): emitted[0] += 1
	player.inventory_changed.connect(count_signal)
	var res: Dictionary = player.sell_entries(reqs)
	player.inventory_changed.disconnect(count_signal)
	_check(bool(res["ok"]) and player.gold == price and int(res["gold"]) == price and player.get_backpack_used_count() == 1 and emitted[0] == 1, "three entries sell for the sum of their prices in one update")
	_check(str(player.sell_entries(reqs)["reason"]) == "stale" and player.gold == price, "repeating the same sale pays nothing")

func _keys(panel: Node) -> Array:
	var out: Array = []
	for e: Dictionary in panel.get_entries():
		if panel.get_checked().has(e["key"]):
			out.append(int(e["slot"]))
	out.sort()
	return out

func _test_sell_window() -> void:
	_reset()
	player.slots[2] = _gear("common")
	player.slots[3] = {"id": "enhancement_stone", "count": 8}
	player.slots[START] = _gear("common")
	player.slots[START + 1] = _gear("common", 3)
	player.slots[START + 2] = _gear("common", 0, true)
	player.slots[START + 100] = _gear("common")
	player.slots[START + 101] = _gear("uncommon")
	player.slots[START + 102] = _gear("rare")
	player.slots[START + 103] = {"id": "hp_potion", "count": 4}
	hud.call("open_shop_panel")
	await _settle()
	var panel: Node = hud.get("_shop_sell")
	_check(panel.get_entries().size() == 9 and not panel.is_confirm_enabled(), "everything that can be sold is listed and nothing is ticked")
	panel.toggle_quality("common")
	_check(_keys(panel) == [START, START + 100], "a quality button skips the hotbar, locked and enhanced gear: %s" % str(_keys(panel)))
	panel.toggle_quality("uncommon")
	panel.toggle_quality("common")
	panel.toggle_quality("common")
	_check(_keys(panel) == [START, START + 100, START + 101], "qualities add up, and a second press clears only that one")
	panel.set_checked("%d:hp_potion" % (START + 103), true)
	var worth: int = item_db.get_sell_price_for_entry(player.slots[START]) * 2 + item_db.get_sell_price_for_entry(player.slots[START + 101]) + 60
	_check(("已勾選 4 格，可賣 %d G" % worth) in panel.get_text(), "the summary shows count and gold: %s" % panel.get_text())
	_check(str(panel.press_sell()["reason"]) == "confirm" and player.gold == 0 and "再按一次確認" in panel.get_text(), "the first press only asks")
	hud.call("open_shop_panel")
	_check(panel.get_checked().is_empty() and not panel.is_confirm_enabled(), "opening the window again starts with nothing ticked")
	_reset()
	player.slots[START + 5] = _gear("common")
	player.slots[START + 6] = {"id": "berry", "count": 3}
	hud.call("open_shop_panel")
	panel.toggle_quality("common")
	panel.set_checked("%d:berry" % (START + 6), true)
	panel.press_sell()
	player.pickup_item("berry", 2)
	_check(str(panel.press_sell()["reason"]) == "confirm" and player.gold == 0, "when a ticked stack grows, it asks again")
	var res: Dictionary = panel.press_sell()
	_check(bool(res["ok"]) and int(res["count"]) == 2 and player.get_backpack_used_count() == 0 and player.gold > 0, "the second press sells the ticked rows")
	var gold: int = player.gold
	_check(not bool(panel.press_sell()["ok"]) and not bool(panel.press_sell()["ok"]) and player.gold == gold, "more presses sell nothing")
	var frame: Control = hud.get("_shop_panel")
	_check(frame.get_combined_minimum_size().x <= frame.offset_right - frame.offset_left and frame.get_combined_minimum_size().y <= frame.offset_bottom - frame.offset_top,
		"the merchant window content fits its frame: %s" % str(frame.get_combined_minimum_size()))
	hud.call("close_panels")

func _ms(what: Callable) -> float:
	var best := INF
	for i in range(5):
		var t := Time.get_ticks_usec()
		what.call()
		best = minf(best, (Time.get_ticks_usec() - t) / 1000.0)
	return best

func _test_full_bag_speed() -> void:
	_reset()
	for i in range(START, player.TOTAL_SLOTS):
		player.slots[i] = _gear("common")
	player.call("_inventory_updated")
	var closed := _ms(func(): player.call("_inventory_updated"))
	var clone := _ms(func(): player.call("pickup_item", "berry", 1))
	hud.call("open_backpack_panel")
	var bag := _ms(func(): player.call("_inventory_updated"))
	hud.call("open_shop_panel")
	var panel: Node = hud.get("_shop_sell")
	var shop := _ms(func():
		panel.set("_shown_hash", 0)
		panel.refresh())
	hud.call("open_stash_panel")
	var stash := _ms(func():
		hud.get("_stash_panel").set("_shown_hash", 0)
		hud.call("refresh_stash_panel"))
	hud.call("open_forge_panel")
	var forge: Node = hud.get("_forge_panel")
	forge.call("set_tab", 2)
	var dismantle := _ms(func(): forge.call("refresh"))
	hud.call("close_panels")
	await process_frame
	hud.call("open_stash_panel")
	var again := _ms(func(): hud.call("refresh_stash_panel"))
	hud.call("close_panels")
	print("VERIFY_BAG_AND_SHOP_PERF full bag, best of 5 (ms): update %.2f, stackable pickup %.2f, bag open %.2f, shop rows %.2f, stash rows %.2f (unchanged %.2f), dismantle rows %.2f" % [closed, clone, bag, shop, stash, again, dismantle])
	_check(closed <= 8.0 and clone <= 16.0, "a full bag does not stall normal play")
