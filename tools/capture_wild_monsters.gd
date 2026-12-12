extends SceneTree
## Saves pictures of the wild monsters in the real game, to review size, readability and telegraphs.
##   lineup.png   every monster next to the player, then the three rarities and the three bosses
##   <boss>.png   moments of one ultimate, left to right
##   dungeon.png  the dungeon around a wild boss at Lv.40
##
## Needs a real renderer (not --headless):
##   godot --path . --script res://tools/capture_wild_monsters.gd -- --out=C:/tmp/wild

const Saves = preload("res://scripts/save_manager.gd")
const EnemyDataScript = preload("res://scripts/enemies/enemy_data.gd")

var _out := ""
var _spawner: GDScript
var game: Node
var world: Node2D
var player: CharacterBody2D

func _initialize() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--out="):
			_out = arg.substr(6)
	if _out == "":
		printerr("capture_wild_monsters: pass --out=<absolute folder>")
		quit(1)
		return
	DirAccess.make_dir_recursive_absolute(_out)
	_run.call_deferred()

func _wait(sec: float) -> void:
	await create_timer(sec).timeout

func _run() -> void:
	var stamp := Time.get_ticks_usec()
	Saves.save_path = "user://capture_wild_%d.json" % stamp
	Saves.account_path = "user://capture_wild_account_%d.json" % stamp
	game = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	root.add_child(game)
	world = game.get_node("World")
	player = game.get_node("Player")
	_spawner = load("res://scripts/enemies/wild_spawner.gd")
	await _wait(0.3)
	game.call("switch_scene", "village_warrior")
	await _wait(1.5)
	_strong_player()
	(game.get_node("HUD") as CanvasLayer).visible = false
	await _lineup()
	for id: String in EnemyDataScript.bosses():
		await _ultimate(id)
	await _dungeon()
	game.free()
	Saves.delete_save()
	Saves.delete_account_save()
	quit(0)

func _strong_player() -> void:
	player.level = 40
	player.call("recalculate_stats")
	player.max_hp = 1000000
	player.hp = 1000000

func _clear() -> void:
	for group: String in ["enemies", "projectiles", "enemy_corpses"]:
		for n in get_nodes_in_group(group):
			n.free()

func _shot() -> Image:
	await RenderingServer.frame_post_draw
	var img := root.get_texture().get_image()
	img.convert(Image.FORMAT_RGBA8)
	return img

func _lineup() -> void:
	var rows: Array = [
		["masked_swordsman", "masked_assassin", "moving_statue", "blade_statue"],
		["smiling_monkey", "fierce_monkey", "corrupted_deer", "corrupted_cub"],
		["wild_spellbook", "angry_sprite", "rogue_robot"],
		["masked_swordsman:normal", "masked_swordsman:magic", "masked_swordsman:rare"],
		EnemyDataScript.bosses().keys(),
	]
	var shots: Array[Image] = []
	for row: Array in rows:
		_clear()
		for i in range(row.size()):
			var parts: PackedStringArray = str(row[i]).split(":")
			var boss := EnemyDataScript.is_boss(parts[0])
			var pos := player.global_position + Vector2((i + 1) * (130.0 if boss else 80.0) - (200.0 if boss else 160.0), 0)
			if pos.distance_to(player.global_position) < 40.0:
				pos.x += 60.0
			var e: Node = _spawner.spawn_boss(world, parts[0], 40, pos) if boss \
				else _spawner.spawn_monster(world, parts[0], 40, parts[1] if parts.size() > 1 else "normal", pos)
			e.set_physics_process(false)
		await _wait(0.2)
		var img := await _shot()
		shots.append(img.get_region(Rect2i(0, img.get_height() / 2 - 230, img.get_width(), 330)))
	var sheet := Image.create(shots[0].get_width(), 330 * shots.size(), false, Image.FORMAT_RGBA8)
	for i in range(shots.size()):
		sheet.blit_rect(shots[i], Rect2i(Vector2i.ZERO, shots[i].get_size()), Vector2i(0, 330 * i))
	sheet.save_png(_out + "/lineup.png")

func _ultimate(id: String) -> void:
	_clear()
	await _wait(0.3)
	var b: CharacterBody2D = _spawner.spawn_boss(world, id, 40, player.global_position + Vector2(95, 0))
	b._ult_cd = 0.0
	b._atk_cd = 9.0
	var charge := float(EnemyDataScript.boss_spec(id)["telegraph_sec"])
	var t0 := Time.get_ticks_msec()
	var cells: Array[Image] = []
	for at: float in [0.25, charge * 0.75, charge + 0.12, charge + 0.45]:
		while Time.get_ticks_msec() - t0 < int(at * 1000.0):
			await process_frame
		var img := await _shot()
		img.resize(img.get_width() / 2, img.get_height() / 2, Image.INTERPOLATE_BILINEAR)
		cells.append(img)
	var size := cells[0].get_size()
	var sheet := Image.create(size.x * 2, size.y * 2, false, Image.FORMAT_RGBA8)
	for i in range(4):
		sheet.blit_rect(cells[i], Rect2i(Vector2i.ZERO, size), Vector2i(i % 2 * size.x, i / 2 * size.y))
	sheet.save_png("%s/%s.png" % [_out, id])

func _dungeon() -> void:
	_clear()
	(game.get_node("HUD") as CanvasLayer).visible = true
	game.call("switch_scene", "dungeon")
	_strong_player()
	var boss: Node2D = world.boss_container.get_child(1)
	player.call("teleport_to", boss.global_position + Vector2(-90, 0))
	for i in range(4):
		_spawner.spawn_monster(world, ["masked_swordsman", "blade_statue", "angry_sprite", "corrupted_deer"][i], 40, \
			["normal", "magic", "rare", "normal"][i], boss.global_position + Vector2.from_angle(i * TAU / 4.0 + 0.6) * 60.0)
	await _wait(1.2)
	(await _shot()).save_png(_out + "/dungeon.png")
