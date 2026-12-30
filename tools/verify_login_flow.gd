extends SceneTree

const PerfBudget = preload("res://tools/perf_budget.gd")
const Saves = preload("res://scripts/save_manager.gd")
const AccountSaveScript = preload("res://scripts/core/account_save.gd")
const Registry = preload("res://scripts/world_registry.gd")
const InputCfg = preload("res://scripts/core/input_config.gd")

const LOGIN_SCENE_PATH := "res://scenes/login_screen.tscn"

var _checks := 0
var _failures := 0
var _active_nodes: Array[Node] = []
var _item_db: Node
var _pixel_art: Node
var _game_config: Node

func _initialize() -> void:
	_run.call_deferred()
	create_timer(90.0).timeout.connect(func():
		printerr("[FAIL] Login flow verification timed out")
		_cleanup()
		quit(1)
	)

func _check(ok: bool, context: String) -> void:
	_checks += 1
	if not ok:
		_failures += 1
		printerr("[FAIL] %s" % context)

func _track_node(n: Node) -> Node:
	if n != null and not _active_nodes.has(n):
		_active_nodes.append(n)
	return n

func _free_node(n: Node) -> void:
	_active_nodes.erase(n)
	if is_instance_valid(n):
		n.free()

func _cleanup() -> void:
	for n: Node in _active_nodes.duplicate():
		if is_instance_valid(n):
			n.free()
	_active_nodes.clear()
	Saves.delete_save()
	Saves.delete_account_save()
	InputCfg.apply_defaults()

func _open_login() -> Control:
	var scene := load(LOGIN_SCENE_PATH) as PackedScene
	var inst := scene.instantiate() as Control
	root.add_child(inst)
	_track_node(inst)
	return inst

func _run() -> void:
	await process_frame
	_item_db = root.get_node("ItemDB")
	_pixel_art = root.get_node("PixelArt")
	_game_config = root.get_node("GameConfig")

	var stamp := Time.get_ticks_usec()
	Saves.save_path = "user://verify_login_flow_legacy_%d.json" % stamp
	Saves.account_path = "user://verify_login_flow_account_%d.json" % stamp
	Saves.delete_save()
	Saves.delete_account_save()

	var login := _open_login()
	await process_frame

	_test_title_and_settings(login)
	_test_empty_state(login)
	await _test_starter_weapons_and_job_restriction(login)
	await _test_create_three_slots_and_enter_world(login)
	await _test_delete_character_persistence(login)
	await _test_shared_stash_transfer_and_full_bag(login)
	_free_node(login)
	await _test_legacy_v2_auto_migration()

	_cleanup()
	print("VERIFY_LOGIN_FLOW %d checks, %d failures" % [_checks, _failures])
	quit(0 if _failures == 0 else 1)

func _test_title_and_settings(login: Control) -> void:
	var bg := login.find_child("TitleBackdrop", true, false) as TextureRect
	_check(bg != null and bg.texture != null and bg.texture.get_width() >= 1000,
		"TitleBackdrop loads full pixel title illustration (assets/ui/title_backdrop.png)")
	_check(str(login.call("get_current_view")) == "title",
		"Option B LoginScreen starts on TitleView")
	_check(login.find_child("StartAdventureBtn", true, false) != null
		and login.find_child("TitleSettingsBtn", true, false) != null
		and login.find_child("TitleQuitBtn", true, false) != null,
		"TitleView provides Start, Settings, and Quit buttons")
	login.call("open_select_view")
	_check(str(login.call("get_current_view")) == "select",
		"open_select_view transitions to SelectView lobby")
	login.call("open_title_view")
	_check(str(login.call("get_current_view")) == "title",
		"open_title_view returns cleanly to TitleView")
	login.call("open_select_view")
	login.call("open_settings")
	var dlg := login.find_child("LoginSettingsDialog", true, false) as Control
	_check(dlg != null and dlg.visible, "LoginSettingsDialog opens from lobby")
	var vfx_btn := login.find_child("LoginReducedVfxBtn", true, false) as Button
	_check(vfx_btn != null, "Settings dialog exposes reduced VFX toggle")
	if vfx_btn != null:
		vfx_btn.pressed.emit()
		var saved_acc := Saves.load_account()
		_check(bool((saved_acc.get("settings", {}) as Dictionary).get("reduced_ancient_vfx", false)),
			"Toggling reduced VFX in LoginSettingsDialog persists to AccountSave v3")
		vfx_btn.pressed.emit()
	login.call("close_settings")
	_check(dlg != null and not dlg.visible, "close_settings hides LoginSettingsDialog")

func _test_empty_state(login: Control) -> void:
	var st: Dictionary = login.call("get_button_states")
	_check(int(login.call("get_character_count")) == 0 and int(login.call("get_selected_slot")) == -1,
		"Fresh account starts with 0 characters and selected_slot -1")
	_check(not bool(st["enter_enabled"]) and not bool(st["enter_is_green"]),
		"0/3 state disables EnterGameBtn in gray style")
	_check(not bool(st["delete_enabled"]) and not bool(st["delete_is_red"]),
		"0/3 state disables DeleteCharBtn in gray style")
	_check(bool(st["create_enabled"]) and bool(st["create_is_green"]),
		"0/3 state enables CreateCharBtn in green style")

func _test_starter_weapons_and_job_restriction(login: Control) -> void:
	var starter_ids: Array = _item_db.STARTER_WEAPON_IDS
	_check(starter_ids.size() == 6, "ItemDB defines 6 Lv.0 starter weapons")
	var jobs_cfg: Dictionary = _game_config.call("get_section", "jobs")
	var jobs_map: Dictionary = jobs_cfg.get("jobs", {})
	for wid: String in starter_ids:
		var info: Dictionary = _item_db.call("get_item", wid)
		var hint_job := str(info.get("starter_job_hint", ""))
		var job_spec: Dictionary = jobs_map.get(hint_job, {})
		var tex := _pixel_art.call("get_tex", str(info.get("icon", ""))) as Texture2D
		_check(not info.is_empty() and str(info.get("class_limit", "")) == "novice" and int(info.get("level_req", -1)) == 0,
			"Starter weapon %s has class_limit=novice and level_req=0" % wid)
		_check(int(info.get("attack", -1)) == int(job_spec.get("base_weapon_attack", -2))
			and absf(float(info.get("crit_bonus", -1.0)) - float(job_spec.get("base_weapon_crit_rate", -2.0))) < 0.0001
			and int(info.get("hit_bonus", -1)) == int(job_spec.get("base_weapon_hit", -2)),
			"Starter weapon %s stats match jobs_config.json (%s)" % [wid, hint_job])
		_check(tex != null and tex.get_width() > 0 and tex.get_height() > 0,
			"Starter weapon %s icon resolves to valid PixelArt texture" % wid)

	_check(bool(login.call("open_create_view")), "open_create_view opens CreateView when slots available")
	_check(login.find_child("CancelCreateBtn", true, false) != null
		and login.find_child("CreateOnlyBtn", true, false) != null
		and login.find_child("ConfirmCreateBtn", true, false) != null,
		"CreateView retains all 3 footer buttons (Cancel, CreateOnly, ConfirmAndEnter)")
	var rnd_name := str(login.call("pick_random_name"))
	_check(not rnd_name.is_empty(), "pick_random_name fills a non-empty character name")
	login.call("set_create_weapon", "starter_mage")
	var wpn_preview := (login.find_child("PreviewWeaponRect", true, false) as TextureRect).texture
	login.call("set_create_weapon", "starter_warrior")
	var wpn_preview2 := (login.find_child("PreviewWeaponRect", true, false) as TextureRect).texture
	_check(wpn_preview != null and wpn_preview2 != null and wpn_preview != wpn_preview2,
		"Switching CreateView starter weapon updates PreviewWeaponRect texture")
	login.call("set_create_gender", "female")
	var female_portrait: Texture2D = (login.find_child("PreviewPortraitRect", true, false) as TextureRect).texture
	login.call("set_create_gender", "male")
	var male_portrait: Texture2D = (login.find_child("PreviewPortraitRect", true, false) as TextureRect).texture
	_check(female_portrait != null and male_portrait != null and female_portrait != male_portrait,
		"Switching CreateView gender immediately updates V2 Novice portrait preview")
	login.call("close_create_view")
	await process_frame

func _test_create_three_slots_and_enter_world(login: Control) -> void:
	var c1: Dictionary = login.call("create_character", "星語法師", "female", "starter_mage")
	_check(bool(c1.get("ok", false)) and int(c1.get("slot_index", -1)) == 0,
		"Char 1 created in slot 0 with female gender and starter_mage")
	var st1: Dictionary = login.call("get_button_states")
	_check(int(login.call("get_character_count")) == 1
		and bool(st1["enter_enabled"]) and bool(st1["enter_is_green"])
		and bool(st1["delete_enabled"]) and bool(st1["delete_is_red"])
		and bool(st1["create_enabled"]) and bool(st1["create_is_green"]),
		"1/3 state enables Enter/Create in green and Delete in warning red (DEC-423)")

	var created: Array = [null]
	var login_to_world_ms := PerfBudget.measure(1, func(): created[0] = login.call("instantiate_world_for_slot", 0, root))
	var game1 := created[0] as Node2D
	_track_node(game1)
	print("VERIFY_LOGIN_FLOW_PERF login_to_world_reference_ms=%.2f" % login_to_world_ms)
	_check(game1 != null and PerfBudget.within(login_to_world_ms, 600.0),
		"instantiate_world_for_slot: " + PerfBudget.describe(login_to_world_ms, 600.0))

	var world1: Node2D = game1.get_node("World")
	var player1: CharacterBody2D = game1.get_node("Player")
	_check(str(world1.current_scene) == Registry.SCENE_TUTORIAL and not bool(world1.tutorial_completed),
		"Char 1 enters star_ring_origin with tutorial_completed=false")
	_check(str(player1.gender) == "female" and str(player1.starter_weapon_id) == "starter_mage"
		and str(player1.character_name) == "星語法師" and int(player1.level) == 1,
		"Char 1 loads female appearance, starter_mage weapon, custom name, and Lv.1")

	var novice_check: Dictionary = player1.call("can_equip_item", "starter_warrior")
	_check(bool(novice_check.get("ok", false)), "Novice can equip Lv.0 starter weapons")
	while int(player1.level) < 10:
		player1.call("gain_exp", int(player1.call("get_exp_to_next")) - int(player1.exp))
	_check(bool(player1.call("advance_job", "wind_mage")), "Char 1 advances to wind_mage at Lv.10")
	_check(str(player1.starter_weapon_id) == "", "Advancing off novice unequips Lv.0 starter weapon")
	var adv_check: Dictionary = player1.call("can_equip_item", "starter_mage")
	var equip_messages: Array[String] = []
	player1.status_message.connect(func(msg: String): equip_messages.append(msg))
	var equip_ok: bool = player1.call("try_equip_starter_weapon", "starter_mage")
	_check(not bool(adv_check.get("ok", true)) and str(adv_check.get("message", "")) == "與目前職業不相符"
		and not equip_ok and "與目前職業不相符" in equip_messages,
		"Advanced job rejects Lv.0 starter weapon with '與目前職業不相符'")
	_free_node(game1)

	var c2: Dictionary = login.call("create_character", "鐵誓劍士", "male", "starter_warrior")
	_check(bool(c2.get("ok", false)) and int(c2.get("slot_index", -1)) == 1,
		"Char 2 created in slot 1 with male gender and starter_warrior")
	var st2: Dictionary = login.call("get_button_states")
	_check(int(login.call("get_character_count")) == 2
		and bool(st2["enter_enabled"]) and bool(st2["enter_is_green"])
		and bool(st2["delete_enabled"]) and bool(st2["delete_is_red"])
		and bool(st2["create_enabled"]) and bool(st2["create_is_green"]),
		"2/3 state keeps Enter/Create green and Delete warning red (DEC-423)")

	var c3: Dictionary = login.call("create_character", "翡翠德魯伊", "female", "starter_druid")
	_check(bool(c3.get("ok", false)) and int(c3.get("slot_index", -1)) == 2,
		"Char 3 created in slot 2 with female gender and starter_druid")
	var st3: Dictionary = login.call("get_button_states")
	_check(int(login.call("get_character_count")) == 3
		and bool(st3["enter_enabled"]) and bool(st3["enter_is_green"])
		and bool(st3["delete_enabled"]) and bool(st3["delete_is_red"])
		and not bool(st3["create_enabled"]) and not bool(st3["create_is_green"]),
		"3/3 state disables CreateCharBtn in gray while keeping Enter green and Delete red")
	_check(not bool(login.call("open_create_view")), "open_create_view returns false when 3/3 slots are full")
	var c4: Dictionary = login.call("create_character", "多餘角色", "male", "starter_lancer")
	_check(not bool(c4.get("ok", true)) and str(c4.get("reason", "")) == "slots_full",
		"create_character returns ok=false when 3/3 slots are full")
	await process_frame

func _test_delete_character_persistence(login: Control) -> void:
	_check(bool(login.call("select_slot", 1)) and int(login.call("get_selected_slot")) == 1,
		"select_slot selects Char 2 in slot 1")
	_check(bool(login.call("request_delete_selected")), "request_delete_selected opens DeleteConfirmDialog")
	var dlg := login.find_child("DeleteConfirmDialog", true, false) as ConfirmationDialog
	_check(dlg != null and dlg.visible and int(login.call("get_character_count")) == 3,
		"DeleteConfirmDialog opens without deleting character prematurely")
	dlg.hide()
	_check(bool(login.call("confirm_delete_selected")), "confirm_delete_selected deletes slot 1")
	var st_after: Dictionary = login.call("get_button_states")
	_check(int(login.call("get_character_count")) == 2 and bool(st_after["create_enabled"]) and bool(st_after["create_is_green"]),
		"After deleting Char 2, count is 2/3 and CreateCharBtn returns to enabled green")

	var fresh_login := _open_login()
	await process_frame
	_check(int(fresh_login.call("get_character_count")) == 2
		and not bool(fresh_login.call("select_slot", 1))
		and bool(fresh_login.call("select_slot", 0))
		and bool(fresh_login.call("select_slot", 2)),
		"Fresh LoginScreen confirms slot 1 deletion persisted while slots 0 and 2 remain")
	_free_node(fresh_login)

func _test_shared_stash_transfer_and_full_bag(login: Control) -> void:
	var game_c1 := login.call("instantiate_world_for_slot", 0, root) as Node2D
	_track_node(game_c1)
	var player_c1: CharacterBody2D = game_c1.get_node("Player")
	var hud_c1: CanvasLayer = game_c1.get_node("HUD")
	_check(bool(player_c1.call("pickup_item", "copper_sword", 1)) and bool(player_c1.call("pickup_item", "slime_core", 3)),
		"Char 1 adds copper_sword and slime_core x3 to inventory")
	hud_c1.call("open_stash_panel")
	var sword_slot := -1
	for i in range(1, player_c1.TOTAL_SLOTS):
		if str(player_c1.slots[i].get("id", "")) == "copper_sword":
			sword_slot = i
			break
	_check(sword_slot >= 1, "Located copper_sword in Char 1 bag")
	var dep_res: Dictionary = game_c1.call("deposit_item_to_stash", sword_slot)
	var stash_after_dep: Array = game_c1.call("get_shared_stash")
	_check(bool(dep_res.get("ok", false)) and int(player_c1.call("get_item_count", "copper_sword")) == 0
		and stash_after_dep.size() == 1 and str(stash_after_dep[0].get("id", "")) == "copper_sword",
		"Depositing copper_sword removes it from Char 1 bag and stores it in shared_stash")
	_check(bool(game_c1.call("save_active_account_slot")), "Char 1 saves cleanly before switching")
	_free_node(game_c1)

	var game_c3 := login.call("instantiate_world_for_slot", 2, root) as Node2D
	_track_node(game_c3)
	var player_c3: CharacterBody2D = game_c3.get_node("Player")
	var hud_c3: CanvasLayer = game_c3.get_node("HUD")
	hud_c3.call("open_stash_panel")
	var c3_stash_before: Array = game_c3.call("get_shared_stash")
	_check(c3_stash_before.size() == 1 and str(c3_stash_before[0].get("id", "")) == "copper_sword",
		"Char 3 sees Char 1's copper_sword in shared_stash")
	var wd_res: Dictionary = game_c3.call("withdraw_item_from_stash", 0)
	_check(bool(wd_res.get("ok", false)) and (game_c3.call("get_shared_stash") as Array).is_empty()
		and int(player_c3.call("get_item_count", "copper_sword")) == 1,
		"Char 3 withdraws copper_sword from shared_stash into bag")
	_check(bool(game_c3.call("save_active_account_slot")), "Char 3 saves cleanly after withdraw")
	_free_node(game_c3)

	var reload_c3 := login.call("instantiate_world_for_slot", 2, root) as Node2D
	_track_node(reload_c3)
	var p3_reload: CharacterBody2D = reload_c3.get_node("Player")
	_check(int(p3_reload.call("get_item_count", "copper_sword")) == 1,
		"Reloaded Char 3 retains withdrawn copper_sword")
	_free_node(reload_c3)

	var reload_c1 := login.call("instantiate_world_for_slot", 0, root) as Node2D
	_track_node(reload_c1)
	var p1_reload: CharacterBody2D = reload_c1.get_node("Player")
	_check(int(p1_reload.call("get_item_count", "copper_sword")) == 0
		and int(p1_reload.call("get_item_count", "slime_core")) == 3,
		"Reloaded Char 1 no longer owns copper_sword and retains slime_core x3")

	_check(bool(p1_reload.call("pickup_item", "berry", 1)), "Char 1 picks up berry for full-bag test")
	var berry_slot := -1
	for i in range(1, p1_reload.TOTAL_SLOTS):
		if str(p1_reload.slots[i].get("id", "")) == "berry":
			berry_slot = i
			break
	var dep_berry: Dictionary = reload_c1.call("deposit_item_to_stash", berry_slot)
	_check(bool(dep_berry.get("ok", false)), "Char 1 deposits berry into shared_stash")
	_free_node(reload_c1)

	var full_c3 := login.call("instantiate_world_for_slot", 2, root) as Node2D
	_track_node(full_c3)
	var p3_full: CharacterBody2D = full_c3.get_node("Player")
	var fill_guard := 0
	while fill_guard < 300 and bool(p3_full.call("pickup_item", "novice_club", 1)):
		fill_guard += 1
	var occupied_bag := 0
	for i in range(1, p3_full.TOTAL_SLOTS):
		if not (p3_full.slots[i] as Dictionary).is_empty():
			occupied_bag += 1
	_check(occupied_bag == 247, "Char 3 bag filled to all 247 movable slots")
	var wd_full: Dictionary = full_c3.call("withdraw_item_from_stash", 0)
	var stash_still: Array = full_c3.call("get_shared_stash")
	_check(not bool(wd_full.get("ok", true)) and str(wd_full.get("reason", "")) == "inventory_full"
		and stash_still.size() == 1 and str(stash_still[0].get("id", "")) == "berry",
		"Full-bag withdraw returns inventory_full and leaves berry intact in shared_stash")
	_free_node(full_c3)
	await process_frame

func _test_legacy_v2_auto_migration() -> void:
	Saves.delete_account_save()
	Saves.delete_save()
	var legacy_slots: Array = []
	for _i in range(32):
		legacy_slots.append({})
	legacy_slots[1] = {"id": "slime_gel", "count": 4}
	var v2_payload := {
		"version": 2,
		"job_id": "swordsman",
		"gender": "male",
		"level": 12,
		"exp": 30,
		"hp": 150,
		"gold": 220,
		"selected_slot": 0,
		"slots": legacy_slots,
		"current_scene": "dungeon",
		"tutorial_completed": true,
		"core_is_active": false,
		"core_shards_inserted": 1,
		"opened_landmark_chests": {},
		"pending_chest_loot": {},
		"bots": {},
	}
	var f := FileAccess.open(Saves.save_path, FileAccess.WRITE)
	_check(f != null, "Created temporary legacy v2 save file")
	f.store_string(JSON.stringify(v2_payload))
	f.close()

	var mig_login := _open_login()
	await process_frame
	var mig_st: Dictionary = mig_login.call("get_button_states")
	_check(Saves.has_account_save() and not FileAccess.file_exists(Saves.save_path),
		"LoginScreen auto-migrates legacy v2 save to v3 and removes legacy file")
	_check(int(mig_login.call("get_character_count")) == 1
		and int(mig_login.call("get_selected_slot")) == 0
		and bool(mig_st["enter_enabled"]) and bool(mig_st["enter_is_green"])
		and bool(mig_st["delete_enabled"]) and bool(mig_st["delete_is_red"])
		and bool(mig_st["create_enabled"]) and bool(mig_st["create_is_green"]),
		"Migrated v2 account shows 1/3 character in slot 0 with Enter/Create green and Delete red")
	_free_node(mig_login)
