extends SceneTree

const Registry = preload("res://scripts/world_registry.gd")
const Saves = preload("res://scripts/save_manager.gd")

const FPS := 30

var game: Node = null
var world: Node = null
var player: CharacterBody2D = null
var hud: CanvasLayer = null
var cam: Camera2D = null

func _initialize() -> void:
	_run.call_deferred()

func _wait(sec: float) -> void:
	var frames := maxi(1, int(round(sec * FPS)))
	for _i in range(frames):
		await process_frame

func _hold_move_action(action: String, sec: float) -> void:
	Input.action_press(action)
	await _wait(sec)
	Input.action_release(action)
	await _wait(0.12)

func _walk_to_cell(target_cell: Vector2i, max_sec: float = 4.5, arrive_px: float = 14.0) -> void:
	var target_pos: Vector2 = world.tile_to_world(target_cell)
	var frames := maxi(1, int(round(max_sec * FPS)))
	var actions := ["move_left", "move_right", "move_up", "move_down"]
	for _i in range(frames):
		var delta := target_pos - player.global_position
		if delta.length() <= arrive_px:
			break
		_release_all_move(actions)
		if delta.x < -6.0:
			Input.action_press("move_left")
		elif delta.x > 6.0:
			Input.action_press("move_right")
		if delta.y < -6.0:
			Input.action_press("move_up")
		elif delta.y > 6.0:
			Input.action_press("move_down")
		await process_frame
	_release_all_move(actions)
	await _wait(0.15)

func _release_all_move(actions: Array) -> void:
	for a: String in actions:
		if Input.is_action_pressed(a):
			Input.action_release(a)

func _set_cam_zoom(z: float) -> void:
	if cam != null:
		cam.zoom = Vector2(z, z)
		cam.call("snap_to_player")

func _wait_transition_done() -> void:
	for _i in range(180):
		await process_frame
		if not game._is_transitioning and not player.transition_locked:
			break
	await _wait(0.35)

func _run() -> void:
	await _wait(0.25)
	Saves.save_path = "user://record_showcase_20261205_%d.json" % Time.get_ticks_usec()
	Saves.delete_save()

	game = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	root.add_child(game)
	await _wait(0.4)

	world = game.get_node("World")
	player = game.get_node("Player") as CharacterBody2D
	hud = game.get_node("HUD") as CanvasLayer
	cam = player.get_node_or_null("Camera2D") as Camera2D

	# =========================================================================
	# PART 1: Star Ring Origin — 4-direction tutorial arrows, V2 male/female, guide
	# =========================================================================
	_set_cam_zoom(2.05)
	player.global_position = world.tile_to_world(world.get_scene_landmark_cell("rune") + Vector2i(-3, 2))
	if cam != null:
		cam.call("snap_to_player")
	await _wait(0.8)

	# Walk all 4 directions to tick off pixel arrow tutorial badges
	await _hold_move_action("move_up", 0.45)
	await _hold_move_action("move_right", 0.55)
	await _hold_move_action("move_down", 0.45)
	await _hold_move_action("move_left", 0.45)
	await _wait(0.5)

	# Live toggle Novice Male -> Female (V2 40-anim SpriteFrames + cropped bust portrait)
	player.toggle_gender()
	await _wait(0.9)

	# Walk to Star Guide NPC across the rune circle
	await _walk_to_cell(world.get_scene_landmark_cell("rune") + Vector2i(2, -1), 2.5)
	await _walk_to_cell(world.get_scene_landmark_cell("guide") + Vector2i(-2, 1), 3.0)
	await _wait(0.35)

	# Open Star Guide dialogue (96x96 portrait), browse pages, open village selector, choose 暮影聚落
	hud.open_star_guide()
	await _wait(1.1)
	var next_btn := hud.find_child("NextStoryPage", true, false) as Button
	if next_btn != null:
		for _p in range(4):
			next_btn.pressed.emit()
			await _wait(0.32)
		next_btn.pressed.emit() # opens village selection grid
		await _wait(1.1)

	var ninja_btn := hud.find_child("Teleport_village_ninja", true, false) as Button
	if ninja_btn != null:
		ninja_btn.pressed.emit()
		await _wait_transition_done()

	# =========================================================================
	# PART 2: 暮影聚落 — Verify fixed western corridor past relocated merchant
	# =========================================================================
	_set_cam_zoom(1.75)
	await _wait(0.5)
	# Walk smoothly from spawn (-11, 9) up through the previously blocked (-5, 3) neck past merchant (-2, 1) to altar (5, 0)
	await _walk_to_cell(world.CORE_TILE + Vector2i(-8, 6), 2.2)
	await _walk_to_cell(world.CORE_TILE + Vector2i(-5, 3), 2.5)
	await _walk_to_cell(world.CORE_TILE + Vector2i(-2, 3), 2.2)
	# Open merchant shop briefly to prove interaction works cleanly
	world.try_interact_prop(world.get_scene_landmark_cell("merchant"), player)
	await _wait(0.9)
	hud.close_panels()
	await _wait(0.25)
	await _walk_to_cell(world.CORE_TILE + Vector2i(3, 1), 2.5)
	await _wait(0.5)

	# =========================================================================
	# PART 3: 鐵誓營地 -> 銅輪工坊 (fixed gear landmark) -> 星塔村 (35-tile bridge)
	# =========================================================================
	world.load_scene("village_warrior")
	player.global_position = world.tile_to_world(world.get_scene_landmark_cell("spawn") + Vector2i(-3, 0))
	_set_cam_zoom(1.70)
	hud._refresh_all()
	await _wait(0.4)
	await _walk_to_cell(world.get_scene_landmark_cell("landmark") + Vector2i(0, 2), 2.2)
	await _walk_to_cell(world.get_scene_landmark_cell("altar") + Vector2i(-3, 0), 2.4)
	await _wait(0.4)

	# 銅輪工坊: show Mechanist Instructor unobstructed in front of golden gear landmark
	world.load_scene("village_mechanist")
	player.global_position = world.tile_to_world(world.get_scene_landmark_cell("merchant") + Vector2i(2, 1))
	_set_cam_zoom(1.70)
	hud._refresh_all()
	await _wait(0.4)
	await _walk_to_cell(world.get_scene_landmark_cell("instructor") + Vector2i(0, 2), 2.6)
	await _wait(0.75)

	# 星塔村: walk from west island across the 35-tile stone bridge onto east island
	world.load_scene("village_mage")
	player.global_position = world.tile_to_world(world.get_scene_landmark_cell("spawn") + Vector2i(1, 0))
	_set_cam_zoom(1.65)
	hud._refresh_all()
	await _wait(0.4)
	await _walk_to_cell(world.CORE_TILE + Vector2i(-4, 0), 2.4)
	await _walk_to_cell(world.CORE_TILE + Vector2i(1, -4), 2.6)
	await _walk_to_cell(world.get_scene_landmark_cell("instructor") + Vector2i(0, 2), 2.4)
	await _wait(0.6)

	# =========================================================================
	# PART 4: Swordsman First-Batch Weapons (彎刀 / 單手戰斧 / 副手圓盾) + Dungeon Combat
	# =========================================================================
	world.load_scene(Registry.SCENE_DUNGEON)
	player.level = 10
	player.advance_job("swordsman")
	player.slots[2] = {"id": "copper_sword", "count": 1}
	player.slots[3] = {"id": "iron_sword", "count": 1}
	player.slots[4] = {"id": "scimitar", "count": 1}
	player.slots[5] = {"id": "battle_axe", "count": 1}
	player.slots[6] = {"id": "round_shield", "count": 1}
	player.inventory_changed.emit()
	player.select_slot(4) # 彎刀 + 副手圓盾
	player.global_position = world.get_spawn_world_pos()
	_set_cam_zoom(2.25)
	hud._refresh_all()

	# Spawn showcase slimes just south of the sanctuary so combat is immediate and crisp
	var fight_center: Vector2 = world.get_spawn_world_pos() + Vector2(0, 128)
	world.spawn_loot("copper_sword", 1, world.get_spawn_world_pos() + Vector2(-42, 22))
	world.spawn_loot("iron_sword", 1, world.get_spawn_world_pos() + Vector2(42, 22))
	await _wait(0.9)

	# Walk south & swing 彎刀 + Q Whirlwind Slash
	await _walk_to_cell(world.CORE_TILE + Vector2i(0, 5), 2.0)
	var slime_script := load("res://scripts/slime.gd")
	var slime_specs := [
		["green", Vector2(-34, 16)],
		["orange", Vector2(34, 16)],
		["green", Vector2(0, 40)],
	]
	for sp: Array in slime_specs:
		var s := CharacterBody2D.new()
		s.set_script(slime_script)
		s.setup(sp[0], player.global_position + (sp[1] as Vector2), world)
		world.enemy_container.add_child(s)
	await _wait(0.35)

	# Perform melee attacks with 彎刀
	for _atk in range(3):
		player._do_primary_action(player.global_position + Vector2(30, 14))
		await _wait(0.32)

	# Trigger Q active skill (旋風重斬)
	player.try_use_active_skill()
	await _wait(0.7)

	# Switch to 單手戰斧 (battle_axe) + keep 圓盾 on offhand & swing
	player.select_slot(5)
	await _wait(0.45)
	for _atk in range(3):
		player._do_primary_action(player.global_position + Vector2(-28, 18))
		await _wait(0.4)
	await _wait(1.0)

	Saves.delete_save()
	print("RECORD_SHOWCASE_20261205_DONE")
	quit(0)
