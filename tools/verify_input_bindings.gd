extends SceneTree

const InputCfg = preload("res://scripts/core/input_config.gd")
const Saves = preload("res://scripts/save_manager.gd")
const Registry = preload("res://scripts/world_registry.gd")

var slime_script: GDScript
var game: Node2D
var world: Node2D
var player: CharacterBody2D
var hud: CanvasLayer
var _checks := 0
var _failures := 0
var _skill_slots_fired: Array[String] = []
var _stats_requests := 0
var _forge_requests := 0

func _initialize() -> void:
	_run.call_deferred()
	create_timer(60.0).timeout.connect(func():
		printerr("[FAIL] Input bindings verification timed out")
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
	world = null
	player = null
	hud = null
	Saves.delete_save()
	Saves.delete_account_save()
	InputCfg.apply_defaults()

func _open_game() -> void:
	if is_instance_valid(game):
		game.free()
	game = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	root.add_child(game)
	world = game.get_node("World")
	player = game.get_node("Player")
	hud = game.get_node("HUD")
	player.skill_slot_triggered.connect(func(slot_id: String): _skill_slots_fired.append(slot_id))
	hud.stats_panel_requested.connect(func(): _stats_requests += 1)
	hud.forge_panel_requested.connect(func(): _forge_requests += 1)

func _wait_physics(frames: int = 4) -> void:
	for _i in range(frames):
		await physics_frame

func _send_key(keycode: int, pressed: bool) -> void:
	var ev := InputEventKey.new()
	ev.keycode = keycode as Key
	ev.pressed = pressed
	Input.parse_input_event(ev)
	Input.flush_buffered_events()

func _tap_key(keycode: int) -> void:
	_send_key(keycode, true)
	_send_key(keycode, false)

func _send_lmb(world_pos: Vector2, pressed: bool) -> void:
	_send_mouse(MOUSE_BUTTON_LEFT, world_pos, pressed)

func _send_mouse(button: MouseButton, world_pos: Vector2, pressed: bool) -> void:
	var ev := InputEventMouseButton.new()
	ev.button_index = button
	ev.button_mask = ((1 << (button - 1)) as MouseButtonMask) if pressed else (0 as MouseButtonMask)
	ev.position = player.get_canvas_transform() * world_pos
	ev.global_position = ev.position
	ev.pressed = pressed
	root.push_input(ev, true)

func _action_has_keycode(action: String, keycode: int) -> bool:
	if not InputMap.has_action(action):
		return false
	for ev in InputMap.action_get_events(action):
		if ev is InputEventKey and int((ev as InputEventKey).keycode) == keycode:
			return true
	return false

func _action_has_mouse_button(action: String, btn: int) -> bool:
	if not InputMap.has_action(action):
		return false
	for ev in InputMap.action_get_events(action):
		if ev is InputEventMouseButton and int((ev as InputEventMouseButton).button_index) == btn:
			return true
	return false

func _run() -> void:
	await process_frame
	slime_script = load("res://scripts/slime.gd")
	var stamp := Time.get_ticks_usec()
	Saves.save_path = "user://verify_input_bindings_legacy_%d.json" % stamp
	Saves.account_path = "user://verify_input_bindings_account_%d.json" % stamp
	Saves.delete_save()
	Saves.delete_account_save()
	InputCfg.apply_defaults()

	_open_game()
	await _wait_physics(2)

	_test_default_bindings()
	await _test_arrow_vs_wasd_movement()
	await _test_mouse_ground_movement()
	await _test_mouse_enemy_attack()
	await _test_f_key_interact_no_gender_toggle()
	await _test_skill_and_system_hotkeys()
	_test_conflict_and_reserved_detection()
	await _test_hud_rebind_and_persistence()
	await _test_modal_blocking()
	await _test_text_input_focus_blocking()

	_cleanup()
	print("VERIFY_INPUT_BINDINGS %d checks, %d failures" % [_checks, _failures])
	quit(0 if _failures == 0 else 1)

func _test_default_bindings() -> void:
	_check(_action_has_keycode("move_up", KEY_UP) and not _action_has_keycode("move_up", KEY_W),
		"move_up is bound to KEY_UP and not KEY_W")
	_check(_action_has_keycode("move_down", KEY_DOWN) and not _action_has_keycode("move_down", KEY_S),
		"move_down is bound to KEY_DOWN and not KEY_S")
	_check(_action_has_keycode("move_left", KEY_LEFT) and not _action_has_keycode("move_left", KEY_A),
		"move_left is bound to KEY_LEFT and not KEY_A")
	_check(_action_has_keycode("move_right", KEY_RIGHT) and not _action_has_keycode("move_right", KEY_D),
		"move_right is bound to KEY_RIGHT and not KEY_D")
	_check(InputMap.action_get_events("move_up").size() == 1 and InputMap.action_get_events("move_down").size() == 1
		and InputMap.action_get_events("move_left").size() == 1 and InputMap.action_get_events("move_right").size() == 1,
		"Each directional movement action has exactly one arrow key binding")

	_check(InputCfg.get_action_keycode("skill_q") == KEY_Q and _action_has_keycode("use_active_skill", KEY_Q),
		"skill_q and use_active_skill default to KEY_Q")
	_check(InputCfg.get_action_keycode("skill_w") == KEY_W, "skill_w defaults to KEY_W")
	_check(InputCfg.get_action_keycode("skill_e") == KEY_E, "skill_e defaults to KEY_E")
	_check(InputCfg.get_action_keycode("skill_r") == KEY_R, "skill_r defaults to KEY_R")
	_check(InputCfg.get_action_keycode("toggle_stats") == KEY_S, "toggle_stats defaults to KEY_S")
	_check(InputCfg.get_action_keycode("toggle_forge") == KEY_O, "toggle_forge defaults to KEY_O")
	_check(InputCfg.get_action_keycode("toggle_world_map") == KEY_M, "toggle_world_map defaults to KEY_M")
	_check(_action_has_keycode("toggle_backpack", KEY_I) and _action_has_keycode("toggle_backpack", KEY_B),
		"toggle_backpack has both KEY_I and KEY_B")
	_check(_action_has_keycode("secondary_action", KEY_F) and not _action_has_mouse_button("secondary_action", MOUSE_BUTTON_RIGHT)
		and not _action_has_keycode("secondary_action", KEY_E),
		"secondary_action has KEY_F only: RMB no longer interacts (DEC-349)")
	_check(InputCfg.get_action_keycode("toggle_party_panel") == KEY_P, "toggle_party_panel defaults to KEY_P")
	_check(InputCfg.get_action_keycode("jump") == KEY_SPACE, "jump defaults to KEY_SPACE")
	_check(InputCfg.get_action_keycode("sprint") == KEY_SHIFT, "sprint defaults to KEY_SHIFT")

func _test_arrow_vs_wasd_movement() -> void:
	player.global_position = world.get_spawn_world_pos()
	player.clear_mouse_move_target()
	await _wait_physics(2)

	var start_pos := player.global_position
	_send_key(KEY_RIGHT, true)
	await _wait_physics(5)
	_send_key(KEY_RIGHT, false)
	await _wait_physics(2)
	_check(player.global_position.x > start_pos.x + 4.0, "Arrow KEY_RIGHT moves player right")

	player.global_position = world.get_spawn_world_pos()
	await _wait_physics(2)
	for raw_key: int in [KEY_W, KEY_A, KEY_S, KEY_D]:
		var before := player.global_position
		_send_key(raw_key, true)
		await _wait_physics(4)
		_send_key(raw_key, false)
		await _wait_physics(1)
		_check(player.global_position.is_equal_approx(before), "Raw %s key does not move player" % OS.get_keycode_string(raw_key as Key))
		if player.ui_modal_open:
			hud.close_panels()
			await _wait_physics(1)

func _test_mouse_ground_movement() -> void:
	player.global_position = world.get_spawn_world_pos()
	player.clear_mouse_move_target()
	player.get_node("Camera2D").reset_smoothing()
	await _wait_physics(2)

	var target := player.global_position + Vector2(48, 0)
	player.command_move_to(target)
	for _step in range(30):
		await physics_frame
		if not player._has_move_target:
			break
	_check(player.global_position.distance_to(target) <= player.MOVE_ARRIVAL_TOLERANCE + 2.0 and not player._has_move_target,
		"command_move_to moves player to target and stops on arrival")

	var click_target := player.global_position + Vector2(-42, 0)
	player.get_node("Camera2D").reset_smoothing()
	await process_frame
	_send_lmb(click_target, true)
	_send_lmb(click_target, false)
	await _wait_physics(2)
	_check(player._has_move_target and player.global_position.x < target.x - 1.0,
		"Simulated LMB click on empty ground starts mouse movement")

	var override_target := player.global_position + Vector2(120, 0)
	player.command_move_to(override_target)
	_send_key(KEY_LEFT, true)
	await _wait_physics(4)
	_send_key(KEY_LEFT, false)
	await _wait_physics(1)
	_check(not player._has_move_target and player.global_position.x < override_target.x - 120.0,
		"Arrow key immediately overrides active mouse move target")

func _test_mouse_enemy_attack() -> void:
	game.switch_scene(Registry.SCENE_DUNGEON)
	world._clear_container(world.enemy_container)
	game._hunt_timer.stop()
	for bot in game.active_bots:
		bot.set_physics_process(false)
		bot.hunt_allowed = false

	# Fight outside the dungeon safe zone (DEC-345): monsters never stand next to the NPCs.
	var arena_cell: Vector2i = world.CORE_TILE + Vector2i(-2, 2)
	for cell: Vector2i in world.get_open_spawn_cells(14.0, 24.0):
		var clear: bool = not world.is_safe_cell(cell)
		for dx in range(0, 6):
			clear = clear and world.is_cell_walkable_for_bot(cell + Vector2i(dx, 0))
		if clear:
			arena_cell = cell
			break
	_check(not world.is_safe_cell(arena_cell), "Mouse attack test arena lies outside the dungeon safe zone")
	var arena: Vector2 = world.tile_to_world(arena_cell)
	player.global_position = arena
	player.clear_mouse_move_target()
	player.unspent_stat_points += 20
	player.allocate_stat("hit", 20)
	player.select_slot(0)
	player._action_cd = 0.0
	player.get_node("Camera2D").reset_smoothing()
	await _wait_physics(2)

	var slime := CharacterBody2D.new()
	slime.set_script(slime_script)
	slime.setup("green", arena + Vector2(115, 0), world)
	world.enemy_container.add_child(slime)
	slime.set_physics_process(false)
	var hp_before: int = slime.hp

	await process_frame
	seed(42)
	_send_lmb(slime.global_position, true)
	_send_lmb(slime.global_position, false)
	for _step in range(90):
		await physics_frame
		if not is_instance_valid(slime) or slime.hp < hp_before:
			break
	var damaged: bool = (not is_instance_valid(slime)) or (int(slime.hp) < hp_before)
	_check(damaged, "LMB click on enemy chases into range and deals damage automatically")
	player.clear_mouse_move_target()

func _test_f_key_interact_no_gender_toggle() -> void:
	game.restart_adventure()
	await _wait_physics(2)
	var gender_before: String = player.gender
	var guide_pos: Vector2 = world.tile_to_world(world.get_scene_landmark_cell("guide"))
	player.global_position = guide_pos + Vector2(-24, 0)
	await _wait_physics(2)

	_send_lmb(guide_pos + Vector2(0, -30), true)
	_send_lmb(guide_pos + Vector2(0, -30), false)
	await _wait_physics(4)
	_check(not hud._dialogue_panel.visible and not player.ui_modal_open, "LMB on an NPC next to the player does not open the dialogue")
	player.clear_mouse_move_target()
	player.global_position = guide_pos + Vector2(-24, 0)
	_send_mouse(MOUSE_BUTTON_RIGHT, guide_pos, true)
	_send_mouse(MOUSE_BUTTON_RIGHT, guide_pos, false)
	await _wait_physics(2)
	_check(not hud._dialogue_panel.visible and not player.ui_modal_open, "RMB on an NPC does not open the dialogue")

	_tap_key(KEY_F)
	await _wait_physics(2)
	_check(player.gender == gender_before, "KEY_F does not toggle character gender")
	_check(hud._dialogue_panel.visible and player.ui_modal_open, "KEY_F triggers secondary_action interaction with nearby NPC")
	hud.close_panels()
	await _wait_physics(2)

func _test_skill_and_system_hotkeys() -> void:
	game.switch_scene(Registry.SCENE_DUNGEON)
	await _wait_physics(2)
	_skill_slots_fired.clear()
	_stats_requests = 0
	_forge_requests = 0
	player.skill_cd = 0.0

	_tap_key(KEY_Q)
	_tap_key(KEY_W)
	_tap_key(KEY_E)
	_tap_key(KEY_R)
	await _wait_physics(2)
	_check("q" in _skill_slots_fired and "w" in _skill_slots_fired and "e" in _skill_slots_fired and "r" in _skill_slots_fired,
		"Q, W, E, R keys trigger all four skill slots")

	_tap_key(KEY_S)
	await _wait_physics(1)
	_check(_stats_requests == 1 and hud._stat_panel.visible, "KEY_S emits hud.stats_panel_requested and opens StatPanel")
	_tap_key(KEY_S)
	await _wait_physics(1)
	_check(not hud._stat_panel.visible, "Second KEY_S closes StatPanel cleanly")
	_tap_key(KEY_O)
	await _wait_physics(1)
	_check(_forge_requests == 1 and hud._forge_panel.visible, "KEY_O emits hud.forge_panel_requested and opens ForgePanel (ENH-003)")
	_tap_key(KEY_O)
	await _wait_physics(1)
	_check(not hud._forge_panel.visible and not player.ui_modal_open, "Second KEY_O closes ForgePanel cleanly")

	var scene_before: String = world.current_scene
	_tap_key(KEY_M)
	await _wait_physics(2)
	_check(world.current_scene == scene_before and world.current_scene == Registry.SCENE_DUNGEON,
		"KEY_M does not remote-teleport out of dungeon (must use travel NPC or return portal)")

	for cell: Vector2i in world.placed_props:
		if world.placed_props[cell].kind == "travel_npc":
			player.global_position = world.tile_to_world(cell) + Vector2(-30, 0)
	world._update_interact_focus()
	var tag_has_f := 0
	var tag_has_e := false
	for entry: Dictionary in world._interact_tag_labels:
		var lbl := entry.get("label", null) as Label
		if is_instance_valid(lbl):
			if "[F]" in lbl.text:
				tag_has_f += 1
			if "[E]" in lbl.text:
				tag_has_e = true
	_check(tag_has_f == 1 and not tag_has_e, "Only the focused interact tag shows the dynamic [F], never a stale [E]")
	_check(hud._scene_switch_btn == null and hud._job_button == null and hud._pause_scene_switch_btn == null,
		"Remote scene-switch and remote job buttons are removed from HUD and Pause menu")

func _test_conflict_and_reserved_detection() -> void:
	var conflict_res := InputCfg.rebind_action("toggle_forge", KEY_Q)
	_check(not bool(conflict_res.get("ok", true))
		and str(conflict_res.get("reason", "")) == "conflict"
		and str(conflict_res.get("conflict_action", "")) == "skill_q"
		and InputCfg.get_action_keycode("toggle_forge") == KEY_O,
		"Conflict detection blocks binding toggle_forge to KEY_Q and preserves KEY_O")

	var esc_res := InputCfg.rebind_action("toggle_forge", KEY_ESCAPE)
	_check(not bool(esc_res.get("ok", true)) and str(esc_res.get("reason", "")) == "reserved_key",
		"Reserved key KEY_ESCAPE is rejected")

	var up_res := InputCfg.rebind_action("toggle_forge", KEY_UP)
	_check(not bool(up_res.get("ok", true)) and str(up_res.get("reason", "")) == "reserved_key",
		"Reserved arrow key KEY_UP is rejected")

	var swap_res := InputCfg.import_keybinds({"skill_q": "W", "skill_w": "Q"})
	_check(int(swap_res.get("applied", 0)) == 2 and (swap_res.get("rejected", []) as Array).is_empty()
		and InputCfg.get_action_keycode("skill_q") == KEY_W
		and InputCfg.get_action_keycode("skill_w") == KEY_Q
		and _action_has_keycode("use_active_skill", KEY_W),
		"import_keybinds supports clean two-pass swap without false conflicts")
	InputCfg.apply_defaults()

func _test_hud_rebind_and_persistence() -> void:
	hud.open_keybind_panel()
	await _wait_physics(1)
	_check(hud._keybind_panel.visible and player.ui_modal_open and paused,
		"open_keybind_panel opens modal and pauses tree")

	var res: Dictionary = hud.rebind_action_from_ui("toggle_forge", KEY_K)
	_check(bool(res.get("ok", false)) and InputCfg.get_action_keycode("toggle_forge") == KEY_K,
		"HUD rebind_action_from_ui binds toggle_forge to KEY_K")
	_check(Saves.has_account_save(), "HUD rebind persists to Account Save v3")
	var saved_acc := Saves.load_account()
	_check(str(saved_acc.get("settings", {}).get("keybinds", {}).get("toggle_forge", "")) == "K",
		"Account Save v3 settings.keybinds records toggle_forge == K")

	hud.close_panels()
	InputCfg.apply_defaults()
	_check(InputCfg.get_action_keycode("toggle_forge") == KEY_O,
		"Resetting to defaults before reload restores KEY_O in memory")

	_open_game()
	await _wait_physics(2)
	_check(InputCfg.get_action_keycode("toggle_forge") == KEY_K,
		"Reloading main.tscn restores persisted toggle_forge == KEY_K from Account Save v3")

	_forge_requests = 0
	_tap_key(KEY_O)
	await _wait_physics(1)
	_check(_forge_requests == 0, "Old KEY_O no longer triggers forge after rebind")
	_tap_key(KEY_K)
	await _wait_physics(1)
	_check(_forge_requests == 1, "Rebound KEY_K triggers forge_panel_requested")
	_check(hud._forge_panel.visible, "Rebound KEY_K opens ForgePanel")
	_tap_key(KEY_K)
	await _wait_physics(1)
	_check(not hud._forge_panel.visible, "Rebound KEY_K closes ForgePanel")

	hud.reset_keybinds_to_default()
	_check(InputCfg.get_action_keycode("toggle_forge") == KEY_O,
		"reset_keybinds_to_default restores toggle_forge to KEY_O")

func _test_modal_blocking() -> void:
	game.switch_scene(Registry.SCENE_DUNGEON)
	await _wait_physics(2)

	hud._set_panel(hud._pause_panel)
	await _wait_physics(1)
	_skill_slots_fired.clear()
	_stats_requests = 0
	_forge_requests = 0
	player.skill_cd = 0.0
	var scene_before: String = world.current_scene

	for kc: int in [KEY_Q, KEY_W, KEY_E, KEY_R, KEY_S, KEY_O, KEY_M, KEY_I]:
		_tap_key(kc)
	await _wait_physics(1)
	_check(_skill_slots_fired.is_empty() and _stats_requests == 0 and _forge_requests == 0
		and world.current_scene == scene_before and not hud._backpack_panel.visible,
		"Pause modal blocks Q/W/E/R/S/O/M/I hotkeys")
	hud.close_panels()
	await _wait_physics(1)

	hud.open_star_guide()
	await _wait_physics(1)
	_skill_slots_fired.clear()
	_stats_requests = 0
	_forge_requests = 0
	player.skill_cd = 0.0
	for kc: int in [KEY_Q, KEY_W, KEY_E, KEY_R, KEY_S, KEY_O, KEY_M, KEY_I]:
		_tap_key(kc)
	await _wait_physics(1)
	_check(_skill_slots_fired.is_empty() and _stats_requests == 0 and _forge_requests == 0
		and world.current_scene == scene_before and not hud._backpack_panel.visible,
		"Dialogue modal blocks Q/W/E/R/S/O/M/I hotkeys")
	hud.close_panels()
	await _wait_physics(1)

func _test_text_input_focus_blocking() -> void:
	var line_edit := LineEdit.new()
	hud.add_child(line_edit)
	line_edit.grab_focus()
	await process_frame
	_check(InputCfg.is_text_input_focused(root), "InputConfig.is_text_input_focused detects focused LineEdit")

	_skill_slots_fired.clear()
	_stats_requests = 0
	_forge_requests = 0
	player.skill_cd = 0.0
	var scene_before: String = world.current_scene

	for kc: int in [KEY_Q, KEY_W, KEY_E, KEY_R, KEY_S, KEY_O, KEY_M, KEY_I]:
		_tap_key(kc)
	await _wait_physics(1)
	_check(_skill_slots_fired.is_empty() and _stats_requests == 0 and _forge_requests == 0
		and world.current_scene == scene_before and not hud._backpack_panel.visible,
		"Focused LineEdit blocks Q/W/E/R/S/O/M/I hotkeys")

	line_edit.queue_free()
	await process_frame
