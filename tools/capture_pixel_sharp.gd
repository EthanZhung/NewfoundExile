extends SceneTree
## Screenshots for DEC-350 (sharp picture): standing, walking and with damage numbers, plus 3x close-ups.
## Run windowed (not headless) at the window size to check, own save files:
##   godot --path . --script res://tools/capture_pixel_sharp.gd -- --out=<dir> --tag=<name> [--window=1280x720|full]
## --window=full is full screen (1920x1080 on a 1080p monitor); without it the game picks its own size.
## Works on builds without pixel_camera.gd too, so the same shots can be taken on master for comparison.

const Saves = preload("res://scripts/save_manager.gd")

var _out := "user://pixel_sharp"
var _tag := "after"
var _scene := "wild_red_rock_1"
var _window := ""
var _game: Node
var _player: CharacterBody2D
var _world: Node2D

func _initialize() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--out="):
			_out = arg.substr(6)
		elif arg.begins_with("--tag="):
			_tag = arg.substr(6)
		elif arg.begins_with("--scene="):
			_scene = arg.substr(8)
		elif arg.begins_with("--window="):
			_window = arg.substr(9)
	create_timer(120.0).timeout.connect(func():
		printerr("[CAPTURE_FAIL] capture_pixel_sharp timed out")
		quit(1))
	_run.call_deferred()

## "WxH" sets a window of that size, "full" goes full screen, "" keeps the game's choice.
static func set_window(win: Window, spec: String) -> void:
	if spec == "full":
		win.mode = Window.MODE_FULLSCREEN
	elif "x" in spec:
		win.mode = Window.MODE_WINDOWED
		win.size = Vector2i(int(spec.get_slice("x", 0)), int(spec.get_slice("x", 1)))
	else:
		return
	for i in range(6):
		await win.get_tree().process_frame

func _prefix() -> String:
	return "%s/%s_%dx%d" % [_out, _tag, root.size.x, root.size.y]

func _snap(name: String) -> void:
	await RenderingServer.frame_post_draw
	var img := root.get_texture().get_image()
	img.save_png("%s_%s.png" % [_prefix(), name])
	# Close-up around the player, enlarged 3x without smoothing so single pixels can be compared.
	var size := Vector2i(img.get_width() / 4, img.get_height() / 4)
	var centre := Vector2i(root.get_stretch_transform() * _player.get_global_transform_with_canvas().origin)
	var corner := (centre - size / 2 - Vector2i(0, size.y / 6)).clamp(Vector2i.ZERO, Vector2i(img.get_width(), img.get_height()) - size)
	var crop := img.get_region(Rect2i(corner, size))
	crop.resize(size.x * 3, size.y * 3, Image.INTERPOLATE_NEAREST)
	crop.save_png("%s_%s_closeup.png" % [_prefix(), name])
	print("CAPTURE ", "%s_%s.png" % [_prefix(), name])

## Walks right for 1.5 s and follows two marker squares in every drawn frame: one on the player, one
## fixed on the ground. Walking at a steady speed, the player should stand still on screen or drift
## one way and the ground should scroll one way; a step back is the 1 px shake. Writes a CSV.
func _measure_walk() -> void:
	for enemy: Node in (_world.get("enemy_container") as Node).get_children():
		enemy.queue_free()
	var on_player := _marker(Color(1, 0, 1))
	_player.add_child(on_player)
	on_player.position = Vector2(0, -60)
	var on_ground := _marker(Color(0, 1, 1))
	_world.add_child(on_ground)
	on_ground.global_position = _player.global_position + Vector2(60, -90) # own row, never covered by the other marker
	await create_timer(0.5).timeout
	Input.action_press("move_right")
	var rows := PackedStringArray(["frame,player_x,player_y,ground_x,ground_y"])
	var player_x: Array[int] = []
	var ground_x: Array[int] = []
	var player_y: Array[int] = []
	var start := Time.get_ticks_msec()
	while Time.get_ticks_msec() - start < 1500:
		await RenderingServer.frame_post_draw
		var img := root.get_texture().get_image()
		var p := _find(img, Color(1, 0, 1))
		var g := _find(img, Color(0, 1, 1))
		rows.append("%d,%d,%d,%d,%d" % [rows.size(), p.x, p.y, g.x, g.y])
		if p.x >= 0 and Time.get_ticks_msec() - start > 300: # skip the first steps from standing
			player_x.append(p.x)
			player_y.append(p.y)
			if g.x >= 0:
				ground_x.append(g.x)
	Input.action_release("move_right")
	var file := FileAccess.open("%s_4_walk_track.csv" % _prefix(), FileAccess.WRITE)
	file.store_string("\n".join(rows))
	print("CAPTURE walk %d frames: player x back-steps %d, player y changes %d, ground x back-steps %d" % [
		player_x.size(), _back_steps(player_x), _changes(player_y), _back_steps(ground_x)])
	on_player.queue_free()
	on_ground.queue_free()

static func _marker(color: Color) -> Polygon2D:
	var m := Polygon2D.new()
	m.polygon = PackedVector2Array([Vector2(-2, -2), Vector2(2, -2), Vector2(2, 2), Vector2(-2, 2)])
	m.color = color
	m.z_index = 4000
	m.material = CanvasItemMaterial.new()
	(m.material as CanvasItemMaterial).light_mode = CanvasItemMaterial.LIGHT_MODE_UNSHADED
	return m

## Left-top pixel of the marker colour, or (-1, -1).
static func _find(img: Image, color: Color) -> Vector2i:
	for y in range(img.get_height() / 4, img.get_height() * 3 / 4, 2):
		for x in range(img.get_width() / 4, img.get_width() * 3 / 4, 2):
			var c := img.get_pixel(x, y)
			if absf(c.r - color.r) < 0.02 and absf(c.g - color.g) < 0.02 and absf(c.b - color.b) < 0.02:
				var left := x
				while left > 0 and img.get_pixel(left - 1, y).is_equal_approx(c):
					left -= 1
				var top := y
				while top > 0 and img.get_pixel(left, top - 1).is_equal_approx(c):
					top -= 1
				return Vector2i(left, top)
	return Vector2i(-1, -1)

## Moves against the main direction of travel.
static func _back_steps(xs: Array[int]) -> int:
	if xs.size() < 2:
		return 0
	var direction := signi(xs[-1] - xs[0])
	var count := 0
	for i in range(1, xs.size()):
		if direction != 0 and signi(xs[i] - xs[i - 1]) == -direction:
			count += 1
	return count

static func _changes(ys: Array[int]) -> int:
	var count := 0
	for i in range(1, ys.size()):
		if ys[i] != ys[i - 1]:
			count += 1
	return count

func _run() -> void:
	DirAccess.make_dir_recursive_absolute(_out)
	Saves.save_path = "user://capture_pixel_sharp.json"
	Saves.account_path = "user://capture_pixel_sharp_account.json"
	Saves.delete_save()
	Saves.delete_account_save()
	_game = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	root.add_child(_game)
	current_scene = _game
	_world = _game.get_node("World")
	_player = _game.get_node("Player")
	for i in range(5):
		await process_frame
	_player.call("debug_max_out", "warrior")
	_player.call("set_character", "warrior", "male")
	_game.call("switch_scene", _scene)
	await create_timer(1.6).timeout
	(_game.get_node("HUD") as Node).call("close_panels")
	await set_window(root, _window)
	var open: Vector2 = _player.global_position + Vector2(176, 0)
	if bool(_world.call("is_cell_walkable_for_bot", _world.call("world_to_tile", open))):
		_player.call("teleport_to", open)
	for enemy: Node in (_world.get("enemy_container") as Node).get_children():
		enemy.queue_free()
	await create_timer(0.8).timeout
	var cam := _player.get_node("Camera2D") as Camera2D
	var shown := cam.zoom.x * root.get_stretch_transform().get_scale().x
	print("CAPTURE window %s zoom %.3f on screen %.3f" % [str(root.size), cam.zoom.x, shown])
	await _snap("1_standing")

	Input.action_press("move_right")
	await create_timer(0.55).timeout
	await _snap("2_walking")
	Input.action_release("move_right")
	await create_timer(1.0).timeout

	for i in range(3):
		var m := (load("res://scripts/enemies/wild_enemy.gd") as GDScript).new() as Node2D
		m.call("setup_wild", "masked_swordsman", 25, "normal", _player.global_position + Vector2(44, -14 + 14 * i), _world)
		(_world.get("enemy_container") as Node).add_child(m)
		m.set("max_hp", 99999)
		m.set("hp", 99999)
	await create_timer(0.4).timeout
	_player.call("try_use_skill_slot", "q")
	await create_timer(0.35).timeout
	await _snap("3_damage_numbers")

	await _measure_walk()

	Saves.delete_save()
	Saves.delete_account_save()
	print("CAPTURE_PIXEL_SHARP_DONE")
	quit(0)
