extends SceneTree
## Opens the real game in a job village next to its instructor, to look at the hard-edged instructor art (DEC-352).
## Own save files, so real saves are never touched. Started by play_instructor_alpha.cmd.
##   godot --path . --script res://tools/play_instructor_alpha.gd [-- --scene=village_mage]
## --shots=<folder> visits all six villages, saves one picture per village and quits.

const Registry = preload("res://scripts/world_registry.gd")
const Saves = preload("res://scripts/save_manager.gd")

var _scene := "village_warrior"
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
	_run.call_deferred()

func _run() -> void:
	Saves.save_path = "user://playtest_instructor_alpha.json"
	Saves.account_path = "user://playtest_instructor_alpha_account.json"
	Saves.delete_save()
	Saves.delete_account_save()
	_game = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	root.add_child(_game)
	current_scene = _game
	_world = _game.get_node("World")
	_player = _game.get_node("Player")
	for i in range(5):
		await process_frame
	if _shots == "":
		await _visit(_scene)
		print("PLAY ready: instructor of %s" % _scene)
		return
	DirAccess.make_dir_recursive_absolute(_shots)
	for vmeta: Dictionary in Registry.VILLAGES:
		var sid := str(vmeta.scene_id)
		await _visit(sid)
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png(_shots.path_join("%s.png" % sid))
		print("SHOT %s" % sid)
	quit(0)

## Puts the player four tiles left of the instructor, so both are in view.
func _visit(scene_id: String) -> void:
	_game.call("switch_scene", scene_id)
	await create_timer(1.6).timeout
	(_game.get_node("HUD") as Node).call("close_panels")
	var cell: Vector2i = _world.call("get_scene_landmark_cell", "instructor")
	_player.call("teleport_to", _world.call("tile_to_world", cell + Vector2i(-4, 0)))
	await create_timer(0.8).timeout
