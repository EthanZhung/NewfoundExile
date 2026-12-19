extends SceneTree

const Registry = preload("res://scripts/world_registry.gd")
const Saves = preload("res://scripts/save_manager.gd")
const PixelCamera = preload("res://scripts/core/pixel_camera.gd")

const OUT_DIR := "res://tools/evidence/v20261205"

func _initialize() -> void:
	_run.call_deferred()

func _wait_frames(n: int = 8) -> void:
	for _i in range(n):
		await process_frame

func _snap(filename: String) -> void:
	await _wait_frames(10)
	var vp := root.get_viewport()
	var img := vp.get_texture().get_image()
	if img == null or img.is_empty():
		printerr("[CAPTURE_FAIL] empty image for ", filename)
		return
	var abs_dir := ProjectSettings.globalize_path(OUT_DIR)
	DirAccess.make_dir_recursive_absolute(abs_dir)
	var out_path := abs_dir.path_join(filename)
	var err := img.save_png(out_path)
	if err != OK:
		printerr("[CAPTURE_FAIL] save error ", err, " for ", out_path)
	else:
		print("[CAPTURED] ", filename, " ", img.get_width(), "x", img.get_height())

func _run() -> void:
	await _wait_frames(4)
	Saves.save_path = "user://capture_visual_%d.json" % Time.get_ticks_usec()
	Saves.delete_save()

	var game := (load("res://scenes/main.tscn") as PackedScene).instantiate()
	root.add_child(game)
	await _wait_frames(12)

	var world := game.get_node("World")
	var player := game.get_node("Player")
	var hud := game.get_node("HUD")
	var cam := player.get_node_or_null("Camera2D") as Camera2D

	# 01. Star Ring Origin opening (male novice, tutorial arrow badges, rune, guide, organic edges)
	player.global_position = world.tile_to_world(world.get_scene_landmark_cell("rune") + Vector2i(-2, 2))
	if cam != null:
		cam.call("snap_to_player")
	_snap_prep_camera(cam, Vector2(2.0, 2.0))
	await _snap("01_star_ring_origin_tutorial.png")

	# 02. Toggle novice female + open Star Guide dialogue
	player.toggle_gender()
	player.global_position = world.tile_to_world(world.get_scene_landmark_cell("guide") + Vector2i(-2, 1))
	if cam != null:
		cam.call("snap_to_player")
	hud.open_star_guide()
	await _snap("02_star_guide_dialogue_female.png")
	hud._set_panel(null)
	game.tutorial_completed = true
	world.tutorial_completed = true
	hud._refresh_tutorial_panel()

	# 03-08. All 6 Villages (zoom out slightly to 1.65 so organic island silhouette + bridge + props show clearly)
	var village_shots := [
		["village_warrior", "03_village_warrior.png", "landmark", Vector2i(0, 2), Vector2(1.65, 1.65)],
		["village_mage", "04_village_mage_bridge.png", "spawn", Vector2i(6, -3), Vector2(1.55, 1.55)],
		["village_ninja", "05_village_ninja.png", "merchant", Vector2i(-2, 2), Vector2(1.65, 1.65)],
		["village_lancer", "06_village_lancer.png", "instructor", Vector2i(0, 2), Vector2(1.65, 1.65)],
		["village_mechanist", "07_village_mechanist.png", "instructor", Vector2i(0, 2), Vector2(1.65, 1.65)],
		["village_druid", "08_village_druid.png", "landmark", Vector2i(1, 2), Vector2(1.65, 1.65)],
	]
	for shot: Array in village_shots:
		var sid: String = shot[0]
		world.load_scene(sid)
		var target_cell: Vector2i = world.get_scene_landmark_cell(shot[2]) + (shot[3] as Vector2i)
		player.global_position = world.tile_to_world(target_cell)
		_snap_prep_camera(cam, shot[4] as Vector2)
		hud._refresh_all()
		await _snap(shot[1])

	# 09. Swordsman First-Batch Weapons close-up (scimitar + round_shield + hotbar icons + backpack details)
	world.load_scene("village_warrior")
	player.level = 10
	player.advance_job("swordsman")
	player.slots[2] = {"id": "copper_sword", "count": 1}
	player.slots[3] = {"id": "iron_sword", "count": 1}
	player.slots[4] = {"id": "scimitar", "count": 1}
	player.slots[5] = {"id": "battle_axe", "count": 1}
	player.slots[6] = {"id": "round_shield", "count": 1}
	player.inventory_changed.emit()
	player.select_slot(4) # scimitar in main hand + round_shield on off hand
	player._facing = "s"
	player._apply_character_frames(false)
	player._refresh_held_tool()
	player._refresh_offhand_sprite()
	var w_cell: Vector2i = world.get_scene_landmark_cell("spawn")
	player.global_position = world.tile_to_world(w_cell)
	_snap_prep_camera(cam, Vector2(2.6, 2.6))
	hud._refresh_all()
	await _snap("09_weapons_scimitar_shield.png")

	# 10. Battle axe + round shield + dropped weapon scale in Dungeon
	world.load_scene(Registry.SCENE_DUNGEON)
	player.global_position = world.get_spawn_world_pos()
	player.select_slot(5) # battle_axe
	player._facing = "se"
	player._apply_character_frames(false)
	player._refresh_held_tool()
	player._refresh_offhand_sprite()
	world.spawn_loot("copper_sword", 1, player.global_position + Vector2(36, 8))
	world.spawn_loot("scimitar", 1, player.global_position + Vector2(-36, 8))
	# Default in-game zoom: whole-number scale for this window (DEC-350).
	_snap_prep_camera(cam, Vector2.ONE * PixelCamera.integer_zoom(PixelCamera.BASE_ZOOM, PixelCamera.stretch_of(root)))
	hud._refresh_all()
	await _snap("10_weapons_battle_axe_dungeon.png")

	Saves.delete_save()
	print("CAPTURE_VISUAL_EVIDENCE_DONE")
	quit(0)

func _snap_prep_camera(cam: Camera2D, zoom_val: Vector2) -> void:
	if cam == null:
		return
	cam.zoom = zoom_val
	cam.call("snap_to_player")
