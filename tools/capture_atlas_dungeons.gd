extends SceneTree

## DUN-001..004: screenshots of the atlas portal menu and of every dungeon theme (entrance, a
## monster room, the boss room, the whole map).
## Saves to <evidence>/atlas_dungeons/<date_time>/ (tools/evidence_paths.gd), or --out=<dir>.
## Needs a real renderer (not --headless):
##   godot --path . --fixed-fps 60 --resolution 1280x720 --script res://tools/capture_atlas_dungeons.gd

const EvidencePaths = preload("res://tools/evidence_paths.gd")
const Saves = preload("res://scripts/save_manager.gd")

var _out := ""
var game: Node2D
var world: Node2D
var player: CharacterBody2D

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			_out = a.substr(6)
	if _out == "":
		_out = EvidencePaths.new_run_dir("atlas_dungeons")
	DirAccess.make_dir_recursive_absolute(_out)
	var stamp := Time.get_ticks_usec()
	Saves.save_path = "user://capture_atlas_%d.json" % stamp
	Saves.account_path = "user://capture_atlas_account_%d.json" % stamp
	var Atlas: GDScript = load("res://scripts/dungeon/atlas_instance.gd")
	game = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	root.add_child(game)
	root.size = Vector2i(1280, 720)
	world = game.get_node("World")
	player = game.get_node("Player")
	await _wait(4)
	world.tutorial_completed = true
	player.call("debug_max_out", "warrior")
	player.pickup_item(Atlas.ITEM_ID, 20)
	game.call("switch_scene", "star_ring_city")
	RenderingServer.render_loop_enabled = false
	await _wait(260)
	RenderingServer.render_loop_enabled = true
	world.try_interact_prop(world.get_scene_landmark_cell("atlas"), player)
	await _shot("0_menu")
	game.get_node("HUD").call("close_panels")
	var seen := {}
	var p_seed := 0
	while seen.size() < Atlas.config()["themes"].size():
		p_seed += 1
		var plan: Dictionary = Atlas.create(1, p_seed).plan
		var id := str(plan.theme.id)
		if seen.has(id):
			continue
		seen[id] = true
		world.atlas_instance = Atlas.create(player.level, p_seed)
		game.call("_change_scene", "atlas_dungeon")
		for group: Node in [world.enemy_container, world.boss_container]:
			group.process_mode = Node.PROCESS_MODE_DISABLED
		await _shot(id + "_1_entrance")
		await _stand(world.tile_to_world(plan.monsters[0].cell) + Vector2(0, 40))
		await _shot(id + "_2_monsters")
		await _stand(world.tile_to_world(plan.boss) + Vector2(0, 96))
		await _shot(id + "_3_boss")
		await _shot_map(id + "_4_map", plan)
		world.load_scene("star_ring_city")
		world.enemy_container.process_mode = Node.PROCESS_MODE_INHERIT
		world.boss_container.process_mode = Node.PROCESS_MODE_INHERIT
	Saves.delete_save()
	Saves.delete_account_save()
	quit()

func _wait(frames: int) -> void:
	for i in range(frames):
		await process_frame

func _stand(pos: Vector2) -> void:
	player.teleport_to(pos)
	(player.get_node("Camera2D") as Camera2D).reset_smoothing()

func _shot(shot_name: String) -> void:
	player.set("_invuln_timer", 5.0)
	# Only the last frames are drawn: much faster without a GPU. Needs --fixed-fps 60, and has to go
	# if the game ever uses GPU particles.
	RenderingServer.render_loop_enabled = false
	await _wait(10)
	RenderingServer.render_loop_enabled = true
	await _wait(4)
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(_out.path_join(shot_name + ".png"))

func _shot_map(shot_name: String, plan: Dictionary) -> void:
	var hud := game.get_node("HUD") as CanvasLayer
	hud.hide()
	var cam := Camera2D.new()
	cam.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	world.add_child(cam)
	cam.position = world.tile_to_world(world.CORE_TILE)
	cam.zoom = Vector2.ONE * 0.44
	cam.make_current()
	game.get_node("CavernDarkness").hide()
	await _shot(shot_name)
	game.get_node("CavernDarkness").show()
	(player.get_node("Camera2D") as Camera2D).make_current()
	cam.queue_free()
	hud.show()
