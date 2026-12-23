extends SceneTree
## Records the moving parts of one royal garden with Godot's movie writer (fixed frame rate, own saves).
##   godot --path . --script res://tools/record_sky_garden.gd --resolution 1280x720 --fixed-fps 30 \
##     --write-movie <file>.avi -- --city=sky_city_2
## Set APPDATA to an empty folder first, as run_all_checks.ps1 does.

const Saves = preload("res://scripts/save_manager.gd")
const SECONDS := 6.0
## camera, player, bench side
const SHOTS := [
	[Vector2(0, 0), Vector2(0, 128), 0],
	[Vector2(0, -290), Vector2.ZERO, 1],
	[Vector2(0, 350), Vector2(0, 200), 0],
	[Vector2(-250, 0), Vector2(-214, 20), 0],
	[Vector2(250, 0), Vector2(214, 20), 0],
]


func _initialize() -> void:
	var prefix := "user://record_sky_garden_%d_" % Time.get_ticks_usec()
	Saves.save_path = prefix + "legacy.json"
	Saves.account_path = prefix + "account.json"
	_run.call_deferred()


func _run() -> void:
	var city := "sky_city"
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--city="):
			city = arg.substr(7)
	var game := (load("res://scenes/main.tscn") as PackedScene).instantiate()
	root.add_child(game)
	current_scene = game
	var world: Node2D = game.get_node("World")
	var player: CharacterBody2D = game.get_node("Player")
	await process_frame
	game.switch_scene(city)
	await create_timer(1.5).timeout
	player.set_character("warrior", "male")
	game.get_node("HUD").hide()
	var center: Vector2 = world.tile_to_world(world.CORE_TILE)
	var camera := Camera2D.new()
	game.add_child(camera)
	camera.zoom = Vector2.ONE * 3.0
	camera.make_current()
	for shot: Array in SHOTS:
		if shot[2] != 0:
			player.teleport_to(center + Vector2(64 * shot[2], -256))
			world.interact_nearest(player)
		else:
			player.teleport_to(center + shot[1])
		camera.position = center + shot[0]
		camera.reset_physics_interpolation()
		camera.force_update_scroll()
		await create_timer(SECONDS).timeout
	game.free()
	Saves.delete_save()
	Saves.delete_account_save()
	quit(0)
