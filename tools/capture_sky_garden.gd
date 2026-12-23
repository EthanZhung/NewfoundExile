extends SceneTree
## Same-view pictures of both royal gardens for SKY-GARDEN-02: fixed camera, player spot, clock and lights.
## Run through run_all_checks.ps1 (isolated saves):
##   $env:SKY_GARDEN_LABEL = "after"; ./tools/run_all_checks.ps1 -Only capture_sky_garden
## Pictures go to <evidence>/sky_garden/<time>/<label>_<city>_<view>.png.

const EvidencePaths = preload("res://tools/evidence_paths.gd")
const Saves = preload("res://scripts/save_manager.gd")
## World width shown by the approved pictures, measured on the plaza ring.
const CONCEPT_WIDTH := 1531.0
const PLAY_WIDTH := 640.0
const HOME := Vector2(0, 128)
## view: [camera, world width, player, bench side (0 = standing)]
const VIEWS := {
	"plaza": [Vector2(0, 7), CONCEPT_WIDTH, HOME, 0],
	"bench_empty": [Vector2(0, -275), PLAY_WIDTH, HOME, 0],
	"bench_left": [Vector2(0, -275), PLAY_WIDTH, HOME, -1],
	"bench_right": [Vector2(0, -275), PLAY_WIDTH, HOME, 1],
	"pegasus": [Vector2(0, 330), PLAY_WIDTH, Vector2(0, 222), 0],
	"pool": [Vector2(0, 0), PLAY_WIDTH, Vector2(0, 84), 0],
	"shop": [Vector2(-250, 0), PLAY_WIDTH, Vector2(-214, 20), 0],
	"travel": [Vector2(250, 0), PLAY_WIDTH, Vector2(214, 20), 0],
}

var _failures := 0


func _initialize() -> void:
	var prefix := "user://capture_sky_garden_%d_" % Time.get_ticks_usec()
	Saves.save_path = prefix + "legacy.json"
	Saves.account_path = prefix + "account.json"
	create_timer(110.0).timeout.connect(quit.bind(1))
	_run.call_deferred()


func _run() -> void:
	var label := OS.get_environment("SKY_GARDEN_LABEL")
	label = "after" if label.is_empty() else label
	var output := EvidencePaths.new_run_dir("sky_garden")
	print("VERIFY_SKY_EVIDENCE ", output)
	var game := (load("res://scenes/main.tscn") as PackedScene).instantiate()
	root.add_child(game)
	current_scene = game
	var world: Node2D = game.get_node("World")
	var player: CharacterBody2D = game.get_node("Player")
	await process_frame
	for city in ["sky_city", "sky_city_2"]:
		seed(4187)
		game.switch_scene(city)
		await create_timer(1.2).timeout
		player.set_character("warrior", "male")
		game.get_node("HUD").hide()
		debug_collisions_hint = OS.get_environment("SKY_GARDEN_SHAPES") == "1"
		world.enemy_container.hide()
		for bot in game.active_bots:
			bot.hide()
			bot.process_mode = Node.PROCESS_MODE_DISABLED
		world.garden.set_process(false)
		world.garden._time = 11.0
		world.garden._process(0.0)
		var center: Vector2 = world.tile_to_world(world.CORE_TILE)
		var camera := Camera2D.new()
		game.add_child(camera)
		camera.make_current()
		for view: String in VIEWS:
			var spec: Array = VIEWS[view]
			player.teleport_to(center + spec[2])
			player._facing = "s"
			if spec[3] != 0:
				player.teleport_to(center + Vector2(64 * spec[3], -256))
				if not world.interact_nearest(player) or not player.is_garden_seated():
					_failures += 1
					printerr("[FAIL] ", city, " cannot sit for ", view)
			camera.position = center + spec[0]
			camera.zoom = Vector2.ONE * root.get_visible_rect().size.x / float(spec[1])
			camera.reset_physics_interpolation()
			camera.force_update_scroll()
			for i in 12:
				await physics_frame
			await process_frame
			await RenderingServer.frame_post_draw
			var path := output.path_join("%s_%s_%s.png" % [label, city, view])
			if root.get_texture().get_image().save_png(path) != OK:
				_failures += 1
				printerr("[FAIL] cannot save ", path)
		await _measure(world, city)
		camera.free()
	game.free()
	Saves.delete_save()
	Saves.delete_account_save()
	print("VERIFY_SKY_GARDEN_CAPTURE done, %d failures" % _failures)
	quit(1 if _failures else 0)


## Frame time with the moving effects on and off, without vsync or a frame cap.
func _measure(world: Node2D, city: String) -> void:
	var cap := Engine.max_fps
	Engine.max_fps = 0
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	var total := {true: 0, false: 0}
	for enabled in [true, false, false, true, true, false]:
		world.garden.set_effects_enabled(enabled)
		for i in 20:
			await process_frame
		var start := Time.get_ticks_usec()
		for i in 200:
			await process_frame
		total[enabled] += Time.get_ticks_usec() - start
	print("VERIFY_SKY_GARDEN_FRAME %s uncapped ms/frame on=%.3f off=%.3f (%s)" % [
		city, total[true] / 600000.0, total[false] / 600000.0, RenderingServer.get_video_adapter_name()])
	Engine.max_fps = cap
