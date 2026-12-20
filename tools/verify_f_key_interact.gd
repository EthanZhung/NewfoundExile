extends SceneTree
## DEC-349: NPCs and portals are used by walking up and pressing F. The nearest target wins, an NPC
## beats a portal that is less than npc_priority_margin farther, the left click only walks, and F with
## nothing in reach only says so (no potion). Only the focused target shows the key, which follows rebinds.

const Registry = preload("res://scripts/world_registry.gd")
const Saves = preload("res://scripts/save_manager.gd")
const InputCfg = preload("res://scripts/core/input_config.gd")
const NO_TARGET_TEXT := "附近沒有可互動對象"

var _checks := 0
var _failures := 0
var game: Node2D
var world: Node2D
var player: CharacterBody2D
var hud: CanvasLayer
var _messages: Array[String] = []
var _cfg: Dictionary

func _initialize() -> void:
	create_timer(120.0).timeout.connect(func():
		printerr("[FAIL] verify_f_key_interact timed out")
		quit(1))
	_run.call_deferred()

func _check(ok: bool, context: String) -> void:
	_checks += 1
	if not ok:
		_failures += 1
		printerr("[FAIL] %s" % context)

func _press_key(key: int) -> void:
	for pressed: bool in [true, false]:
		var ev := InputEventKey.new()
		ev.keycode = key as Key
		ev.pressed = pressed
		Input.parse_input_event(ev)
		Input.flush_buffered_events()

func _click(world_pos: Vector2, button: MouseButton) -> void:
	for pressed: bool in [true, false]:
		var ev := InputEventMouseButton.new()
		ev.button_index = button
		ev.position = player.get_canvas_transform() * world_pos
		ev.global_position = ev.position
		ev.pressed = pressed
		root.push_input(ev, true)

func _wait_physics(frames: int = 3) -> void:
	for _i in range(frames):
		await physics_frame

func _stand(pos: Vector2) -> void:
	player.clear_mouse_move_target()
	player.global_position = pos
	world._update_interact_focus()

func _target_cell(pos: Vector2) -> Vector2i:
	return world.find_interact_target(pos).get("cell", Vector2i(-999, -999))

func _focused_texts() -> Array[String]:
	var out: Array[String] = []
	for entry: Dictionary in world._interact_tag_labels:
		var lbl := entry.get("label", null) as Label
		if is_instance_valid(lbl) and "[" in lbl.text:
			out.append(lbl.text)
	return out

func _run() -> void:
	var stamp := Time.get_ticks_usec()
	Saves.save_path = "user://verify_f_key_interact_%d.json" % stamp
	Saves.account_path = "user://verify_f_key_interact_acc_%d.json" % stamp
	InputCfg.apply_defaults()
	_cfg = root.get_node("GameConfig").get_section("world").get("interaction", {})
	_check(float(_cfg.get("npc_radius", 0)) == 64.0 and float(_cfg.get("portal_radius", 0)) == 72.0
		and float(_cfg.get("npc_priority_margin", 0)) == 8.0, "world_config.interaction holds NPC 64 / portal 72 / margin 8")
	game = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	root.add_child(game)
	world = game.get_node("World")
	player = game.get_node("Player")
	hud = game.get_node("HUD")
	world.status_message.connect(func(text: String) -> void: _messages.append(text))
	await process_frame
	hud.close_panels()

	await _check_reach_boundary()
	_check_priority()
	await _check_left_click_portal()
	await _check_nothing_in_reach()
	await _check_focus_and_rebind()
	_check_hub_gates()

	game.free()
	Saves.delete_save()
	Saves.delete_account_save()
	InputCfg.apply_defaults()
	print("VERIFY_F_KEY_INTERACT %d checks, %d failures" % [_checks, _failures])
	quit(0 if _failures == 0 else 1)

## The edge of the NPC radius and of the portal radius, measured from the target's foot.
func _check_reach_boundary() -> void:
	game._change_scene(Registry.SCENE_DUNGEON)
	await _wait_physics()
	var spot := _open_spot()
	_check(spot != Vector2i(-1, -1), "Found an open dungeon spot for the reach tests")
	for kind: String in ["shop_npc", "portal_to_dungeon"]:
		var radius := float(_cfg.npc_radius if kind == "shop_npc" else _cfg.portal_radius)
		world._place_prop(spot, kind)
		var pos: Vector2 = world.tile_to_world(spot)
		for dir: Vector2 in [Vector2.LEFT, Vector2.RIGHT, Vector2.UP, Vector2.DOWN]:
			_check(_target_cell(pos + dir * (radius - 1.0)) == spot, "%s reachable just inside %.0f px towards %s" % [kind, radius, dir])
			_check(_target_cell(pos + dir * (radius + 1.0)) != spot, "%s not reachable just outside %.0f px towards %s" % [kind, radius, dir])
		_remove_prop(spot)
	var npc: Vector2i = world.CORE_TILE + world.TRAVEL_NPC_OFFSET
	_stand(world.tile_to_world(npc) + Vector2(0, 30))
	_press_key(KEY_F)
	await _wait_physics()
	_check(hud._travel_panel.visible, "F next to the travel NPC opens its panel")
	hud.close_panels()
	await _wait_physics()

## An NPC and a portal in reach of the same spot: the closest wins, but an NPC wins a near tie.
func _check_priority() -> void:
	var npc := _open_spot()
	var portal := npc + Vector2i(2, 0)
	world._place_prop(npc, "shop_npc")
	world._place_prop(portal, "portal_to_dungeon")
	var a: Vector2 = world.tile_to_world(npc)
	var b: Vector2 = world.tile_to_world(portal)
	var mid := (a + b) * 0.5
	var margin := float(_cfg.npc_priority_margin)
	# Along the line between them, moving d px toward the portal makes the NPC 2*d px farther.
	var near_tie := mid + Vector2((margin - 2.0) * 0.5, 0)
	var clear_gap := mid + Vector2((margin + 2.0) * 0.5, 0)
	_check(near_tie.distance_to(a) - near_tie.distance_to(b) < margin and _target_cell(near_tie) == npc,
		"Within %.0f px of each other the NPC wins over the portal" % margin)
	_check(clear_gap.distance_to(a) - clear_gap.distance_to(b) > margin and _target_cell(clear_gap) == portal,
		"More than %.0f px apart the closer portal wins" % margin)
	_check(_target_cell(mid - Vector2(10, 0)) == npc, "The closer NPC wins")
	_remove_prop(npc)
	_remove_prop(portal)

## A tile with no wall and no other prop within reach, away from the core altar.
func _open_spot() -> Vector2i:
	var core_r := float(_cfg.core_radius) + 96.0
	for y in range(-30, 31):
		for x in range(-30, 31):
			var cell: Vector2i = world.CORE_TILE + Vector2i(x, y)
			if (world.tile_to_world(cell) - world.tile_to_world(world.CORE_TILE)).length() < core_r:
				continue
			var clear: bool = not world.has_wall(cell) and not world.has_wall(cell + Vector2i(2, 0))
			for dy in range(-5, 6):
				for dx in range(-5, 8):
					clear = clear and not world.placed_props.has(cell + Vector2i(dx, dy))
			if clear:
				return cell
	return Vector2i(-1, -1)

func _remove_prop(cell: Vector2i) -> void:
	(world.placed_props[cell].node as Node).free()
	world.placed_props.erase(cell)
	world.portal_cells.erase(cell)

## A left click on a portal right next to the player only walks there.
func _check_left_click_portal() -> void:
	var portal: Vector2i = world.CORE_TILE + world.RETURN_PORTAL_OFFSET
	var pos: Vector2 = world.tile_to_world(portal)
	_stand(pos + Vector2(0, 40))
	await _wait_physics(1)
	_click(pos + Vector2(0, -30), MOUSE_BUTTON_LEFT)
	await _wait_physics(2)
	_check(player._has_move_target and not game._is_transitioning and not player.ui_modal_open, "LMB on the portal only sets a walk target")
	for _i in range(40):
		await physics_frame
	_check(not game._is_transitioning and world.current_scene == Registry.SCENE_DUNGEON and not player.ui_modal_open,
		"Walking into the clicked portal does not use it")
	_stand(pos + Vector2(0, 40))
	_click(pos, MOUSE_BUTTON_RIGHT)
	await _wait_physics(2)
	_check(not game._is_transitioning and not player.ui_modal_open, "RMB on the portal does nothing")

## F with nothing in reach: a hint, no teleport, no potion.
func _check_nothing_in_reach() -> void:
	var far := Vector2i(-1, -1)
	for y in range(-14, 15):
		for x in range(-14, 15):
			var cell: Vector2i = world.CORE_TILE + Vector2i(x, y)
			if world.is_cell_walkable_for_bot(cell) and world.find_interact_target(world.tile_to_world(cell)).is_empty():
				far = cell
				break
		if far != Vector2i(-1, -1):
			break
	_check(far != Vector2i(-1, -1), "Found a dungeon tile with nothing in reach")
	_stand(world.tile_to_world(far))
	player.slots[1] = {"id": "hp_potion", "count": 3}
	player.select_slot(1)
	player.hp = maxi(1, player.max_hp / 2)
	var hp_before: int = player.hp
	_messages.clear()
	_press_key(KEY_F)
	await _wait_physics()
	_check(int(player.slots[1].get("count", 0)) == 3 and player.hp == hp_before, "F out of reach does not drink the selected potion")
	_check(not game._is_transitioning and world.current_scene == Registry.SCENE_DUNGEON, "F out of reach does not teleport")
	_check(_messages.has(NO_TARGET_TEXT), "F out of reach says that nothing is near (got %s)" % str(_messages))
	player.slots[1] = {}

## Only the focused tag shows "[key] verb"; untagged targets get a bubble; both follow a rebind.
func _check_focus_and_rebind() -> void:
	var npc: Vector2i = world.CORE_TILE + world.TRAVEL_NPC_OFFSET
	_stand(world.tile_to_world(npc) + Vector2(0, 30))
	var texts := _focused_texts()
	_check(texts.size() == 1 and texts[0] == "領域傳送師 [F] 傳送", "Only the focused NPC tag shows [F] (got %s)" % str(texts))
	_stand(world.tile_to_world(world.CORE_TILE + world.RETURN_PORTAL_OFFSET) + Vector2(0, 30))
	texts = _focused_texts()
	_check(texts.size() == 1 and "[F] 傳送" in texts[0], "Focus moves to the portal tag (got %s)" % str(texts))
	var door: Vector2i = world.CORE_TILE + Vector2i(6, 0)
	_stand(world.tile_to_world(door) + Vector2(-30, 0))
	var bubble: Label = world._interact_bubble
	_check(_focused_texts().is_empty() and is_instance_valid(bubble) and bubble.visible and bubble.text == "[F] 開門",
		"A door without a tag gets the [F] bubble")
	var res: Dictionary = hud.rebind_action_from_ui("secondary_action", KEY_H)
	await _wait_physics(1)
	_check(bool(res.get("ok", false)) and bubble.text == "[H] 開門", "Rebinding to H updates the bubble (got %s)" % bubble.text)
	hud.close_panels()
	await _wait_physics(1)
	_press_key(KEY_F)
	await _wait_physics(1)
	_check(not bool(world.placed_props[door].get("opened", false)), "Old F key no longer interacts after the rebind")
	_press_key(KEY_H)
	await _wait_physics(1)
	world._update_interact_focus()
	_check(bool(world.placed_props[door].get("opened", false)) and bubble.text == "[H] 關門", "H opens the door and the bubble follows")
	_stand(world.tile_to_world(npc) + Vector2(0, 30))
	texts = _focused_texts()
	_check(texts.size() == 1 and texts[0] == "領域傳送師 [H] 傳送" and not bubble.visible, "Focused tag shows the rebound key (got %s)" % str(texts))
	hud.close_panels()
	hud.reset_keybinds_to_default()

## Star Ring City: standing at the foot of each painted gate focuses that gate.
func _check_hub_gates() -> void:
	game._change_scene(Registry.SCENE_HUB)
	for meta: Dictionary in Registry.VILLAGES:
		var gate: Vector2i = world.get_scene_landmark_cell("gate_" + str(meta.scene_id))
		_stand(world.tile_to_world(gate))
		var texts := _focused_texts()
		_check(_target_cell(player.global_position) == gate and texts.size() == 1 and "[F] 傳送" in texts[0],
			"Standing at the gate to %s focuses it (got %s)" % [meta.scene_id, str(texts)])
	var atlas: Vector2i = world.get_scene_landmark_cell("atlas")
	_stand(world.tile_to_world(atlas) + Vector2(0, 20))
	_check(_target_cell(player.global_position) == atlas, "The atlas portal is reachable at its foot")
