extends SceneTree
## Hands-on test of DEC-349 (walk up and press F). Opens the real game as a Lv.100 warrior with the
## tutorial done, in Star Ring City by default. Own save files, so real saves are never touched.
##   godot --path . --script res://tools/play_f_key_interact.gd [-- --scene=dungeon --shots=D:/out]
## --shots=<dir> stands at a few targets, saves one picture each and quits.

const Saves = preload("res://scripts/save_manager.gd")
const Registry = preload("res://scripts/world_registry.gd")

var _scene := Registry.SCENE_HUB
var _shots := ""
var _game: Node
var _world: Node2D
var _player: CharacterBody2D

func _initialize() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--scene="):
			_scene = arg.substr(8)
		elif arg.begins_with("--shots="):
			_shots = arg.substr(8)
			DirAccess.make_dir_recursive_absolute(_shots)
	_run.call_deferred()

func _run() -> void:
	Saves.save_path = "user://playtest_f_key_interact.json"
	Saves.account_path = "user://playtest_f_key_interact_account.json"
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
	_world.set("tutorial_completed", true)
	_game.call("switch_scene", _scene)
	await create_timer(1.6).timeout
	(_game.get_node("HUD") as Node).call("close_panels")
	_player.call("_float_message", "走近 NPC 或傳送門按 F；左鍵只會移動", Color("#fde047"), 16)
	print("PLAY ready: F interact test in %s" % _scene)
	if _shots != "":
		await _take_shots()
		quit(0)

func _take_shots() -> void:
	_game.call("_change_scene", Registry.SCENE_HUB)
	var hub_gate: Vector2i = _world.call("get_scene_landmark_cell", "gate_village_mage")
	await _shot_at(_world.call("tile_to_world", hub_gate), "01_hub_gate_focus.png")
	var stash: Vector2i = _world.call("get_scene_landmark_cell", "stash")
	await _shot_at(_world.call("tile_to_world", stash) + Vector2(0, 30), "02_npc_focus.png")
	var origin: Vector2i = _world.call("get_scene_landmark_cell", "origin")
	await _shot_at(_world.call("tile_to_world", origin) + Vector2(0, 24), "03_origin_portal_focus.png")
	_game.call("_change_scene", "village_warrior")
	var instructor: Vector2i = _world.call("get_scene_landmark_cell", "instructor")
	await _shot_at(_world.call("tile_to_world", instructor) + Vector2(0, 30), "04_village_instructor_focus.png")
	var city: Vector2i = _world.call("get_scene_landmark_cell", "city")
	await _shot_at(_world.call("tile_to_world", city) + Vector2(0, 24), "05_village_city_portal_focus.png")
	_game.call("_change_scene", Registry.SCENE_DUNGEON)
	var door: Vector2i = _world.CORE_TILE + Vector2i(6, 0)
	await _shot_at(_world.call("tile_to_world", door) + Vector2(-30, 0), "06_dungeon_door_bubble.png")
	_player.call("teleport_to", _world.call("tile_to_world", _empty_tile()))
	await _settle()
	_player.call("_do_secondary_action")
	await create_timer(0.3).timeout
	await _save("07_f_out_of_reach.png")

## A walkable tile near the core with nothing in F reach.
func _empty_tile() -> Vector2i:
	for r in range(4, 16):
		for x in range(-r, r + 1):
			var cell: Vector2i = _world.CORE_TILE + Vector2i(x, r)
			if _world.call("is_cell_walkable_for_bot", cell) and (_world.call("find_interact_target", _world.call("tile_to_world", cell)) as Dictionary).is_empty():
				return cell
	return _world.CORE_TILE

func _shot_at(pos: Vector2, file: String) -> void:
	for enemy: Node in (_world.get("enemy_container") as Node).get_children():
		enemy.queue_free()
	_player.call("teleport_to", pos)
	await _settle()
	await _save(file)

func _settle() -> void:
	for i in range(20):
		await process_frame

func _save(file: String) -> void:
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(_shots.path_join(file))
	print("PLAY shot %s" % file)
