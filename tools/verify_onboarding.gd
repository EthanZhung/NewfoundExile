extends SceneTree

const Registry = preload("res://scripts/world_registry.gd")
const Saves = preload("res://scripts/save_manager.gd")
const AssetVerifier = preload("res://tools/verify_onboarding_assets.gd")

var game: Node2D
var world: Node2D
var player: CharacterBody2D
var hud: CanvasLayer
var checks := 0
var failures := 0
var scene_changes := 0
var status_messages: Array[String] = []

func _initialize() -> void:
	_run.call_deferred()
	create_timer(90.0).timeout.connect(func():
		printerr("[FAIL] Onboarding verification timed out")
		quit(1)
	)

func _run() -> void:
	await process_frame
	Saves.save_path = "user://verify_onboarding_%d.json" % Time.get_ticks_usec()
	_check_assets()
	_open_game()
	await _check_tutorial()
	await _check_villages()
	await _check_saves()
	_check_legacy_economy_and_job()
	if is_instance_valid(game):
		game.free()
	Saves.delete_save()
	print("VERIFY_ONBOARDING %d checks, %d failures" % [checks, failures])
	quit(0 if failures == 0 else 1)

func _open_game() -> void:
	game = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	root.add_child(game)
	world = game.get_node("World")
	player = game.get_node("Player")
	hud = game.get_node("HUD")
	world.scene_loaded.connect(func(_id: String): scene_changes += 1)
	player.status_message.connect(func(message: String): status_messages.append(message))

func _check(ok: bool, context: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		printerr("[FAIL] ", context)

func _check_assets() -> void:
	var pixel_art := root.get_node("PixelArt")
	for key: String in AssetVerifier.ASSETS:
		var spec: Array = AssetVerifier.ASSETS[key]
		var texture := pixel_art.call("get_tex", key) as Texture2D
		_check(pixel_art.call("has_asset_key", key) and FileAccess.file_exists(spec[0])
			and texture != null and Vector2i(texture.get_size()) == spec[1], "Asset and dimensions: " + key)

func _control(name: String) -> Control:
	return hud.find_child(name, true, false) as Control

func _button(name: String) -> Button:
	return _control(name) as Button

func _label(name: String) -> Label:
	return _control(name) as Label

func _press_key(key: int) -> void:
	var event := InputEventKey.new()
	event.keycode = key
	event.pressed = true
	Input.parse_input_event(event)
	Input.flush_buffered_events()
	var release := event.duplicate() as InputEventKey
	release.pressed = false
	Input.parse_input_event(release)
	Input.flush_buffered_events()

func _click(world_position: Vector2, pressed: bool) -> void:
	var event := InputEventMouseButton.new()
	event.button_index = MOUSE_BUTTON_LEFT
	event.position = player.get_canvas_transform() * world_position
	event.global_position = event.position
	event.pressed = pressed
	root.push_input(event, true)

func _wait_physics() -> void:
	await physics_frame
	await physics_frame
	await physics_frame

func _go_near_guide() -> Vector2:
	var guide: Vector2 = world.tile_to_world(world.get_scene_landmark_cell("guide"))
	player.global_position = guide + Vector2(-48, 0)
	player.get_node("Camera2D").reset_smoothing()
	return guide

func _check_tutorial() -> void:
	var layout := Registry.get_map_layout(Registry.SCENE_TUTORIAL)
	var guide_cell: Vector2i = world.get_scene_landmark_cell("guide")
	var spawn: Vector2i = world.get_scene_landmark_cell("spawn")
	var boundary: Vector2i = world.CORE_TILE + (layout.boundary_tiles[0].offset as Vector2i)
	var outer_barrier: Vector2i = world.CORE_TILE + (layout.outer_barriers[0] as Vector2i)
	var wall: TileData = world.wall_layer.get_cell_tile_data(boundary)
	_check(world.current_scene == Registry.SCENE_TUTORIAL and not game.tutorial_completed, "Fresh game starts unfinished in Star Ring Origin")
	_check(_safe_populations_empty(), "Tutorial has no monsters, boss, or bots")
	_check(world.get_spawn_tile() == spawn and world.world_to_tile(player.global_position) == spawn
		and world.is_cell_walkable_for_bot(spawn) and world.floor_layer.get_used_cells().size() == layout.walkable.size(),
		"Tutorial interior and walkable spawn match layout coordinates")
	_check(wall != null and wall.get_collision_polygons_count(0) > 0 and world.has_barrier(outer_barrier)
		and not world.has_method("damage_wall"), "Tutorial boundary collides and cannot be mined")
	var arrows_ok := true
	for badge_name: String in ["MoveUp", "MoveLeft", "MoveDown", "MoveRight"]:
		var icon := _control(badge_name + "Icon") as TextureRect
		var lbl := _label(badge_name)
		arrows_ok = arrows_ok and icon != null and icon.texture != null and lbl != null
	_check(arrows_ok, "Tutorial movement badges include arrow icons and labels")
	var lights_ok: bool = layout.lights.size() > 0
	for lt: Vector2i in layout.lights:
		var lcell: Vector2i = world.CORE_TILE + lt
		lights_ok = lights_ok and world.placed_props.get(lcell, {}).get("kind", "") == "origin_lantern" and world.is_cell_walkable_for_bot(lcell)
	_check(lights_ok, "Origin lanterns placed at layout lights without blocking movement")
	_check(_control("TutorialPanel").visible and _control("TutorialBadges").visible
		and hud.onboarding_phase == Registry.OnboardingPhase.TUTORIAL_MOVE, "Tutorial HUD initially shows movement")
	_press_key(KEY_M)
	hud.scene_switch_requested.emit()
	_check(world.current_scene == Registry.SCENE_TUTORIAL and not game._is_transitioning, "Tutorial M and HUD shortcut cannot skip the guide")

	await _wait_physics()
	var guide: Vector2 = world.tile_to_world(guide_cell)
	_click(guide, true)
	Input.action_press("primary_action")
	await _wait_physics()
	_check(not _control("OnboardingDialogue").visible and player._has_move_target
		and player._attack_timer == 0 and player._swing_timer == 0, "Distant guide click only walks: no talk, punch or mining")
	Input.action_release("primary_action")
	_click(guide, false)
	player.clear_mouse_move_target()
	await _wait_physics()

	guide = _go_near_guide()
	await _wait_physics()
	_click(guide, true)
	_click(guide, false)
	await _wait_physics()
	_check(not _control("OnboardingDialogue").visible and not player.ui_modal_open, "Nearby left click on the guide only walks (DEC-349)")
	player.clear_mouse_move_target()
	guide = _go_near_guide()
	_press_key(KEY_F)
	_check(_control("OnboardingDialogue").visible and player.ui_modal_open and not _control("TutorialPanel").visible,
		"F next to the guide opens the guide before completing movement")
	_check(hud._tutorial_moves.size() == 4 and not game.tutorial_completed, "Early guide talk completes movement hints, not onboarding")
	var locked_position := player.global_position
	Input.action_press("move_right")
	Input.action_press("primary_action")
	await _wait_physics()
	_check(player.global_position.is_equal_approx(locked_position) and player.velocity == Vector2.ZERO
		and player._attack_timer == 0, "Modal blocks movement and held attack")
	Input.action_release("move_right")
	_press_key(KEY_ESCAPE)
	await _wait_physics()
	_check(not player.ui_modal_open and not _control("OnboardingDialogue").visible and player._attack_timer == 0,
		"Esc closes dialog without passing through held attack")
	Input.action_release("primary_action")

	hud.reset_tutorial_progress()
	player.global_position = world.get_spawn_world_pos()
	await _wait_physics()
	for step: Array in [[KEY_W, "move_up"], [KEY_A, "move_left"], [KEY_S, "move_down"], [KEY_D, "move_right"]]:
		var before := player.global_position
		Input.action_press(step[1])
		await _wait_physics()
		Input.action_release(step[1])
		_check(not player.global_position.is_equal_approx(before) and hud._tutorial_moves.has(step[1]), "Actual movement ticks " + step[1])
	_check(hud.onboarding_phase == Registry.OnboardingPhase.GUIDE_TO_NPC and not _control("TutorialBadges").visible,
		"All four movement actions reach guide phase")
	_check(hud._minimap_img.get_pixel(60,60).is_equal_approx(Color("#fef08a")), "Tutorial minimap centers player")
	await _open_guide_with_f()
	_check(_label("StoryPageIndicator").text == "1 / 5" and "星環大陸" in _label("StoryPage").text and _button("PreviousStoryPage").disabled,
		"First story page presents continent origin")
	_press_key(KEY_SPACE)
	_check(_label("StoryPageIndicator").text == "2 / 5" and "暗潮" in _label("StoryPage").text, "Space reveals the Dark Tide")
	_press_key(KEY_ENTER)
	_check(_label("StoryPageIndicator").text == "3 / 5" and "六位教官" in _label("StoryPage").text, "Enter reveals six instructors")
	_button("PreviousStoryPage").pressed.emit()
	_check(_label("StoryPageIndicator").text == "2 / 5", "Previous button returns a page")
	for _n in range(3):
		_button("NextStoryPage").pressed.emit()
	_check(_label("StoryPageIndicator").text == "5 / 5", "Five story pages can be advanced")
	_button("NextStoryPage").pressed.emit()
	var grid := _control("VillageChoices") as GridContainer
	var buttons := {}
	for village: Dictionary in Registry.VILLAGES:
		var button := _button("Teleport_" + str(village.scene_id))
		if button != null and button.is_visible_in_tree():
			buttons[village.scene_id] = button
	_check(grid.is_visible_in_tree() and grid.columns == 3 and grid.get_child_count() == 6 and buttons.size() == 6,
		"Village selection presents exactly six independently reachable options")

func _open_guide_with_f() -> void:
	_go_near_guide()
	await _wait_physics()
	_press_key(KEY_F)

func _safe_populations_empty() -> bool:
	return game.active_bots.is_empty() and world.enemy_container.get_child_count() == 0 \
		and world.boss_container.get_child_count() == 0 and world.bot_container.get_child_count() == 0

func _wait_for_transition() -> void:
	var limit := Time.get_ticks_msec() + 3500
	while game._is_transitioning and Time.get_ticks_msec() < limit:
		await process_frame
	await process_frame

func _check_villages() -> void:
	for index: int in range(Registry.VILLAGES.size()):
		var village: Dictionary = Registry.VILLAGES[index]
		var scene_id: String = village.scene_id
		if index > 0:
			await _open_guide_with_f()
			for _page in range(5):
				_button("NextStoryPage").pressed.emit()
		var choice := _button("Teleport_" + scene_id)
		var load_count := scene_changes
		choice.pressed.emit()
		choice.pressed.emit()
		_check(game._is_transitioning and player.transition_locked and world.current_scene == Registry.SCENE_TUTORIAL and _control("TeleportFade").visible,
			"Selection begins black overlay before loading " + scene_id)
		_check(not game.teleport_to_scene(Registry.SCENE_DUNGEON, "地下城"), "Duplicate/different target is rejected in fade: " + scene_id)
		await _wait_for_transition()
		_check(world.current_scene == scene_id and scene_changes == load_count + 1 and game.tutorial_completed
			and not game._is_transitioning and not player.transition_locked and not _control("TeleportFade").visible,
			"Exactly one black fade completes and unlocks " + scene_id)
		var layout := Registry.get_map_layout(scene_id)
		_check(_safe_populations_empty() and world.floor_layer.get_used_cells().size() == layout.walkable.size()
			and world.get_spawn_tile() == world.get_scene_landmark_cell("spawn")
			and world.is_cell_walkable_for_bot(world.get_spawn_tile()), "Safe and walkable village matches layout: " + scene_id)
		game._replenish_enemies()
		_check(_safe_populations_empty(), "Replenishment is also disabled in " + scene_id)
		var teacher: Vector2i = world.get_scene_landmark_cell("instructor")
		_check(world.find_interact_target(world.tile_to_world(teacher) + Vector2(0, 24)).get("kind") == village.prop_key
			and world.try_interact_prop(teacher, player) and _control("OnboardingDialogue").visible
			and _control("InstructorJobCard").visible and _button("InstructorAdvanceBtn").disabled
			and village.summary in _label("StoryPage").text, "Instructor opens local briefing and exclusive job card: " + scene_id)
		hud.close_panels()
		var pixel_art := root.get_node("PixelArt")
		var merchant_cell: Vector2i = world.get_scene_landmark_cell("merchant")
		_check(world.try_interact_prop(merchant_cell, player) and hud._shop_panel.visible
			and (world.placed_props[merchant_cell].sprite as Sprite2D).texture == pixel_art.call("get_tex", village.merchant_key),
			"Themed merchant uses normal shop panel: " + scene_id)
		hud.close_panels()
		var altar_cell: Vector2i = world.get_scene_landmark_cell("altar")
		_check(not world.placed_props.has(altar_cell), "Village removes legacy job_shrine altar: " + scene_id)
		var landmark_cell: Vector2i = world.get_scene_landmark_cell("landmark")
		_check(world.placed_props.get(landmark_cell, {}).get("kind", "") == village.landmark_key
			and world.is_cell_walkable_for_bot(landmark_cell), "Themed landmark placed non-blocking: " + scene_id)
		_check(_all_landmarks_reachable_around_solid_props(layout),
			"All village landmarks reachable around solid NPC/stall colliders: " + scene_id)
		var fence: Vector2i = world.CORE_TILE + (layout.boundary_tiles[0].offset as Vector2i)
		var wall: TileData = world.wall_layer.get_cell_tile_data(fence)
		var barrier_cell: Vector2i = world.CORE_TILE + (layout.outer_barriers[0] as Vector2i)
		_check(wall != null and wall.get_collision_polygons_count(0) > 0 and world.has_barrier(barrier_cell)
			and not world.has_method("damage_wall"), "Village edge boundary collides and is protected: " + scene_id)
		if scene_id == "village_mage":
			var bridge_ok: bool = layout.bridge.size() == 35
			for bentry: Dictionary in layout.bridge:
				var bcell: Vector2i = world.CORE_TILE + (bentry.offset as Vector2i)
				bridge_ok = bridge_ok and world.is_bridge_cell(bcell) and world.is_cell_walkable_for_bot(bcell) and not world.has_wall(bcell)
			_check(bridge_ok, "Mage village bridge tiles are walkable and marked as bridge")
		var return_gate: Vector2i = world.get_scene_landmark_cell("return")
		var dungeon_gate: Vector2i = world.get_scene_landmark_cell("dungeon")
		_check(world.portal_cells.get(return_gate) == Registry.SCENE_TUTORIAL and world.portal_cells.get(dungeon_gate) == Registry.SCENE_DUNGEON
			and (world.placed_props[return_gate].sprite as Sprite2D).texture == pixel_art.call("get_tex", village.return_portal_key)
			and (world.placed_props[dungeon_gate].sprite as Sprite2D).texture == pixel_art.call("get_tex", village.dungeon_portal_key),
			"Two themed portals target the origin and dungeon: " + scene_id)
		var saved := Saves._read(Saves.save_path)
		_check(saved.get("current_scene", "") == scene_id and saved.get("tutorial_completed", false), "Village and completion persisted: " + scene_id)
		if index == 0:
			game.free()
			_open_game()
			_check(world.current_scene == scene_id and game.tutorial_completed and _safe_populations_empty(), "Village reload preserves onboarding complete")
		if index == Registry.VILLAGES.size() - 1:
			_check(world.try_interact_prop(dungeon_gate, player) and game._is_transitioning, "Village-to-dungeon portal goes through fade")
			await _wait_for_transition()
			_check(world.current_scene == Registry.SCENE_DUNGEON and game.active_bots.size() == 5
				and world.enemy_container.get_child_count() > 0 and world.boss_container.get_child_count() == 2,
				"Adventure map still spawns bots, mobs and boss")
		else:
			_check(world.try_interact_prop(return_gate, player) and game._is_transitioning, "Origin portal goes through fade: " + scene_id)
			await _wait_for_transition()
			_check(world.current_scene == Registry.SCENE_TUTORIAL and game.tutorial_completed and not _control("TutorialPanel").visible,
				"Return to the origin keeps completion: " + scene_id)

func _check_saves() -> void:
	_check(player.pickup_item("slime_gel", 2), "Backpack accepts the legacy fixture item")
	for scene_id: String in [Registry.SCENE_DUNGEON, Registry.SCENE_SKY_CITY]:
		game.switch_scene(scene_id)
		for version: int in [1, 2]:
			var gold := 40 + version
			player.gold = gold
			var roster: RefCounted = game.bot_roster if version == 2 else null
			var wrote := Saves.save_game(player, world, roster)
			var fixture := Saves._read(Saves.save_path)
			fixture.erase("tutorial_completed")
			var legacy: bool = wrote and fixture.get("version") == version and _write_legacy_fixture(fixture)
			_check(legacy, "Created isolated legacy v%d %s fixture" % [version, scene_id])
			game.free()
			_open_game()
			_check(world.current_scene == scene_id and game.tutorial_completed and player.gold == gold and player.get_item_count("slime_gel") == 2,
				"Legacy v%d %s keeps scene, gold, bag and completed default" % [version, scene_id])
			# Two slime kings in the dungeon; Sky City is a town without a boss (DEC-345).
			var bosses_expected := 2 if scene_id == Registry.SCENE_DUNGEON else 0
			_check(game.active_bots.size() == 5 and world.boss_container.get_child_count() == bosses_expected,
				"Legacy v%d %s still spawns party candidates and boss" % [version, scene_id])
	var pr02_gold := 77
	player.gold = pr02_gold
	var pr02_wrote := Saves.save_game(player, world, game.bot_roster)
	var pr02_fixture := Saves._read(Saves.save_path)
	pr02_fixture["slots"][1] = {"id": "wood_pickaxe", "count": 1}
	var chest_key := "dungeon:68,61"
	pr02_fixture["opened_landmark_chests"][chest_key] = true
	pr02_fixture["pending_chest_loot"][chest_key] = {"torch": 4, "berry": 2}
	var pr02_ready := pr02_wrote and _write_legacy_fixture(pr02_fixture)
	_check(pr02_ready, "Created legacy v2 fixture with removed wood_pickaxe and chest torch")
	game.free()
	_open_game()
	_check(world.current_scene == Registry.SCENE_SKY_CITY and player.gold == pr02_gold and player.slots[1].is_empty()
		and player.get_item_count("slime_gel") == 2 and world.pending_chest_loot.get(chest_key, {}) == {"berry": 2},
		"Legacy v2 save strips removed items while preserving scene, gold, and valid loot")
	var bad_fixture := Saves._read(Saves.save_path)
	bad_fixture["slots"][1] = {"id": "nonexistent_corrupt_item", "count": 1}
	_write_legacy_fixture(bad_fixture)
	_check(Saves._read(Saves.save_path).is_empty(), "Corrupted unknown item ID is still rejected")
	game.restart_adventure()
	await process_frame
	_check(world.current_scene == Registry.SCENE_TUTORIAL and player.level == 1 and not game.tutorial_completed
		and player.get_item_count("slime_gel") == 0 and player.slots[1].is_empty() and _control("TutorialPanel").visible and _safe_populations_empty(),
		"Restart restores fresh tutorial, move progress and empty backpack")

func _check_legacy_economy_and_job() -> void:
	game.switch_scene(Registry.SCENE_DUNGEON)
	player.gold = 10
	_check(not player.buy_shop_item("berry", 1, 15) and player.gold == 10 and player.get_item_count("berry") == 0,
		"Unaffordable purchase keeps gold and backpack")
	player.gold = 30
	_check(player.buy_shop_item("berry", 1, 15) and player.gold == 15 and player.get_item_count("berry") == 1,
		"Merchant purchase inserts the item and debits gold")
	var berry_slot := -1
	for i in range(1, player.slots.size()):
		if player.slots[i].get("id") == "berry":
			berry_slot = i
			break
	_check(berry_slot >= 0 and player.sell_slot_item(berry_slot) == 6 and player.gold == 21 and player.get_item_count("berry") == 0,
		"Merchant resale credits gold and removes the item")
	_check(player.sell_slot_item(0) == 0 and player.gold == 21, "Class weapon slot remains protected")
	_check(not player.advance_job("warrior") and player.job_id == "novice", "Job advance still requires level 10")
	for step in range(9):
		player.gain_exp(player.get_exp_to_next())
	_check(player.advance_job("warrior") and player.job_id == "warrior" and not player.can_advance_job()
		and player.get_selected_item_id() == player.get_default_weapon_id("warrior"),
		"Level 10 V2 job advance and weapon assignment work")

func _all_landmarks_reachable_around_solid_props(layout: Dictionary) -> bool:
	var walkable: Dictionary = {}
	for offset: Vector2i in layout.get("walkable", []):
		walkable[offset] = true
	var landmarks: Dictionary = layout.get("landmarks", {})
	if not landmarks.has("spawn"):
		return false
	var solid: Dictionary = {}
	for k: String in ["merchant", "altar", "instructor", "guide"]:
		if landmarks.has(k):
			solid[landmarks[k]] = true
	var start: Vector2i = landmarks["spawn"]
	if not walkable.has(start) or solid.has(start):
		return false
	var visited: Dictionary = {start: true}
	var queue: Array[Vector2i] = [start]
	var head := 0
	while head < queue.size():
		var cur := queue[head]
		head += 1
		for d: Vector2i in [Vector2i.RIGHT, Vector2i.LEFT, Vector2i.DOWN, Vector2i.UP]:
			var nxt := cur + d
			if walkable.has(nxt) and not solid.has(nxt) and not visited.has(nxt):
				visited[nxt] = true
				queue.append(nxt)
	for lm_key: String in landmarks:
		var pt: Vector2i = landmarks[lm_key]
		if visited.has(pt):
			continue
		var adj_ok := false
		for d: Vector2i in [Vector2i.RIGHT, Vector2i.LEFT, Vector2i.DOWN, Vector2i.UP]:
			if visited.has(pt + d):
				adj_ok = true
				break
		if not adj_ok:
			return false
	return true

func _write_legacy_fixture(data: Dictionary) -> bool:
	var file := FileAccess.open(Saves.save_path, FileAccess.WRITE)
	if file == null:
		return false
	file.store_string(JSON.stringify(data))
	file.close()
	return true
