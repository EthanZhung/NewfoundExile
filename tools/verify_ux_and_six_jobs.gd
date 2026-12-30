extends SceneTree

const Registry = preload("res://scripts/world_registry.gd")
const Saves = preload("res://scripts/save_manager.gd")
const AccountSaveScript = preload("res://scripts/core/account_save.gd")
const InputCfg = preload("res://scripts/core/input_config.gd")

var game: Node2D
var world: Node2D
var player: CharacterBody2D
var hud: CanvasLayer
var _checks := 0
var _failures := 0

func _initialize() -> void:
	_run.call_deferred()
	create_timer(60.0).timeout.connect(func():
		printerr("[FAIL] UX and six-jobs verification timed out")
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
	Saves.delete_save()
	Saves.delete_account_save()
	InputCfg.apply_defaults()

func _wait_transition() -> void:
	var limit := Time.get_ticks_msec() + 3500
	while game._is_transitioning and Time.get_ticks_msec() < limit:
		await process_frame
	await process_frame

func _run() -> void:
	await process_frame
	var stamp := Time.get_ticks_usec()
	Saves.save_path = "user://verify_ux_legacy_%d.json" % stamp
	Saves.account_path = "user://verify_ux_account_%d.json" % stamp
	Saves.delete_save()
	Saves.delete_account_save()
	InputCfg.apply_defaults()

	# 1. Create account character with ranged Lv.0 starter weapon (starter_mage)
	var acc := AccountSaveScript.create_empty_account()
	acc["characters"][0] = AccountSaveScript.create_character(0, "測試新手", "female", "starter_mage")
	acc["active_slot"] = 0
	Saves.save_account(acc)

	var main_script := load("res://scripts/main.gd")
	main_script.pending_account_slot = 0
	game = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	root.add_child(game)
	world = game.get_node("World")
	player = game.get_node("Player")
	hud = game.get_node("HUD")
	await physics_frame
	await physics_frame

	_check(player.starter_weapon_id == "starter_mage" and not player._should_show_held_tool()
		and not player._tool_sprite.visible and player.get_primary_attack_range() >= 200.0,
		"Novice starter_mage has ranged attack reach, no floating weapon sprite (WP-005)")

	# 2. Enter Dungeon: verify no remote buttons, no job_shrine, travel NPC & return portal work
	game.switch_scene(Registry.SCENE_DUNGEON)
	await physics_frame
	_check(hud._scene_switch_btn == null and hud._job_button == null and hud._pause_scene_switch_btn == null,
		"HUD and pause menu remove all remote scene-switch and job buttons")
	_check(hud.find_child("PauseStashBtn", true, false) == null,
		"Pause menu removes remote PauseStashBtn while keeping ShopStashBtn")
	_check(hud.find_child("ShopStashBtn", true, false) != null,
		"Shop NPC panel still provides ShopStashBtn")

	var travel_cell: Vector2i = world.CORE_TILE + world.TRAVEL_NPC_OFFSET
	var hub_cell: Vector2i = world.CORE_TILE + world.RETURN_PORTAL_OFFSET
	_check(world.find_interact_target(world.tile_to_world(travel_cell) + Vector2(0, 24)).get("cell") == travel_cell,
		"Dungeon travel NPC is the F target when standing next to it")
	_check(world.find_interact_target(world.tile_to_world(hub_cell) + Vector2(0, 24)).get("cell") == hub_cell,
		"Dungeon return portal is the F target when standing next to it")

	# Interact with travel NPC -> travel to Sky City
	_check(world.try_interact_prop(travel_cell, player) and hud._travel_panel.visible,
		"Interacting with Dungeon travel NPC opens TravelPanel")
	var sky_btn := hud.find_child("TravelTo_sky_city", true, false) as Button
	_check(sky_btn != null, "Travel NPC lists Sky City destination")
	if sky_btn != null:
		sky_btn.pressed.emit()
		await _wait_transition()
	_check(world.current_scene == Registry.SCENE_SKY_CITY, "Travel NPC teleports player to Sky City")

	# Interact with Sky City return portal -> verify Star Ring Origin + 6 villages, teleport to village_lancer
	var sky_hub_cell: Vector2i = world.CORE_TILE + world.SKY_RETURN_OFFSET
	_check(world.try_interact_prop(sky_hub_cell, player) and hud._travel_panel.visible,
		"Return portal opens hub selection menu")
	var has_origin := hud.find_child("TravelTo_star_ring_origin", true, false) != null
	var all_six_villages := true
	for v: Dictionary in Registry.VILLAGES:
		if hud.find_child("TravelTo_" + str(v.scene_id), true, false) == null:
			all_six_villages = false
	_check(has_origin and all_six_villages, "Return portal offers Star Ring Origin and all 6 job villages")
	var lancer_btn := hud.find_child("TravelTo_village_lancer", true, false) as Button
	if lancer_btn != null:
		lancer_btn.pressed.emit()
		await _wait_transition()
	_check(world.current_scene == "village_lancer", "Return portal teleports player to Lancer village")

	# 3. Instructor-only job advancement + Account Save v3 round-trip for V2 job (lancer)
	while player.level < 10:
		player.gain_exp(player.get_exp_to_next() - player.exp)
	var inst_cell: Vector2i = world.get_scene_landmark_cell("instructor")
	_check(world.try_interact_prop(inst_cell, player) and hud._dialogue_panel.visible
		and hud._instructor_job_card.visible and not hud._instructor_advance_btn.disabled
		and "槍騎兵" in hud._instructor_advance_btn.text,
		"Lancer instructor enables exclusive Lancer advancement at Lv.10")
	hud._instructor_advance_btn.pressed.emit()
	await physics_frame
	_check(player.job_id == "novice" and hud._advance_confirm.visible and not "退還" in hud._advance_confirm.dialog_text, "The first advancement asks first; nothing to refund here")
	hud._advance_confirm.confirmed.emit()
	hud._advance_confirm.hide()
	await physics_frame
	_check(player.job_id == "lancer" and player.account_job_id == "lancer"
		and not player._should_show_held_tool() and not player._tool_sprite.visible,
		"Instructor advances player natively to lancer (no floating weapon sprite, WP-005)")
	_check(game.save_active_account_slot(), "Account Save v3 saves native lancer job")
	game.free()

	# Reload from Account Save v3 and confirm lancer persists (does not reset to novice)
	main_script.pending_account_slot = 0
	game = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	root.add_child(game)
	world = game.get_node("World")
	player = game.get_node("Player")
	hud = game.get_node("HUD")
	await physics_frame
	_check(player.job_id == "lancer" and player.account_job_id == "lancer" and player.gender == "female",
		"Reloading Account Save v3 preserves native lancer job and female gender")

	# 4. Rebinding secondary_action dynamically updates the focused NPC/portal label
	for cell: Vector2i in world.placed_props:
		if world.placed_props[cell].kind in ["travel_npc", "shop_npc", "star_guide_npc", "stash_npc"]:
			player.global_position = world.tile_to_world(cell) + Vector2(0, 24)
			break
	world._update_interact_focus()
	hud.rebind_action_from_ui("secondary_action", KEY_G)
	await physics_frame
	var updated_to_g := false
	for entry: Dictionary in world._interact_tag_labels:
		var lbl := entry.get("label", null) as Label
		if is_instance_valid(lbl) and "[G]" in lbl.text:
			updated_to_g = true
	_check(updated_to_g, "Rebinding secondary_action live-updates the focused world tag label")

	_cleanup()
	print("VERIFY_UX_AND_SIX_JOBS %d checks, %d failures" % [_checks, _failures])
	quit(0 if _failures == 0 else 1)
