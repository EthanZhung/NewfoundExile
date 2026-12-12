extends SceneTree
## Saves pictures of Star Ring City and the world map. Needs a real renderer (not --headless):
##   godot --path . --script res://tools/capture_star_ring_city.gd -- --out=C:/tmp/city

const Saves = preload("res://scripts/save_manager.gd")

var _out := ""

func _initialize() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--out="):
			_out = arg.substr(6)
	if _out == "":
		printerr("capture_star_ring_city: pass --out=<absolute folder>")
		quit(1)
		return
	DirAccess.make_dir_recursive_absolute(_out)
	_run.call_deferred()

func _save(name: String) -> void:
	await create_timer(0.6).timeout
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("%s/%s.png" % [_out, name])

func _run() -> void:
	Saves.save_path = "user://capture_city_%d.json" % Time.get_ticks_usec()
	var game := (load("res://scenes/main.tscn") as PackedScene).instantiate()
	root.add_child(game)
	var world: Node2D = game.get_node("World")
	var player: CharacterBody2D = game.get_node("Player")
	var hud: CanvasLayer = game.get_node("HUD")
	await create_timer(0.3).timeout
	game.call("switch_scene", "village_warrior")
	player.teleport_to(world.tile_to_world(world.get_scene_landmark_cell("city")) + Vector2(0, 60))
	await _save("village_portal")
	game.call("switch_scene", "star_ring_city")
	await _save("square")
	for spot: Array in [["behind_portal", Vector2i(1, -4)], ["storage", Vector2i(-9, 6)], ["merchant", Vector2i(2, 6)],
			["gate_south", Vector2i(0, 9)], ["gate_northwest", Vector2i(-14, -4)], ["gate_southeast", Vector2i(14, 5)],
			["behind_goddess", Vector2i(12, -4)]]:
		player.teleport_to(world.tile_to_world(world.CORE_TILE + (spot[1] as Vector2i)))
		(player.get_node("Camera2D") as Camera2D).reset_smoothing()
		await _save(spot[0])
	hud.call("open_world_map")
	await _save("world_map")
	hud.call("close_panels")
	hud.visible = false
	var cam := player.get_node("Camera2D") as Camera2D
	cam.zoom = Vector2(1.18, 1.18)
	player.teleport_to(world.tile_to_world(world.CORE_TILE + Vector2i(0, 3)))
	cam.reset_smoothing()
	await _save("overview")
	game.free()
	Saves.delete_save()
	quit(0)
