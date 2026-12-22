extends SceneTree
## Opens the real game with the player standing next to a supply merchant, to compare their heights
## (DEC-351: merchant v2 art at 1.0x, same 60 px as the player). Own save files; real saves are never touched.
## Started by play_merchant_v2.cmd.
##   godot --path . --script res://tools/play_merchant_v2.gd [-- --scene=village_ninja]
##   --shots=<dir>  visit every merchant scene, save one picture each and quit.
## Extra key: F6 = next scene with a merchant.

const Registry = preload("res://scripts/world_registry.gd")
const Saves = preload("res://scripts/save_manager.gd")

const MERCHANT_SCENES: Array[String] = [
	Registry.SCENE_HUB, Registry.SCENE_DUNGEON, Registry.SCENE_SKY_CITY,
	"village_warrior", "village_lancer", "village_mage", "village_ninja", "village_druid", "village_mechanist",
]

var _scene := Registry.SCENE_HUB
var _shots := ""
var _game: Node
var _player: CharacterBody2D
var _world: Node2D
var _f6_was_down := false

func _initialize() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--scene="):
			_scene = arg.substr(8)
		elif arg.begins_with("--shots="):
			_shots = arg.substr(8)
	_run.call_deferred()

func _run() -> void:
	Saves.save_path = "user://playtest_merchant_v2.json"
	Saves.account_path = "user://playtest_merchant_v2_account.json"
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
	if _shots != "":
		DirAccess.make_dir_recursive_absolute(_shots)
		for sid: String in MERCHANT_SCENES:
			await _visit(sid)
			await create_timer(0.6).timeout
			await RenderingServer.frame_post_draw
			var path := _shots.path_join("merchant_v2_%s.png" % sid)
			root.get_texture().get_image().save_png(path)
			print("SHOT %s" % path)
		quit(0)
		return
	await _visit(_scene)

func _visit(sid: String) -> void:
	_scene = sid
	_game.call("switch_scene", sid)
	await create_timer(1.6).timeout
	(_game.get_node("HUD") as Node).call("close_panels")
	var merchant: Vector2i = _world.call("get_scene_landmark_cell", "merchant")
	for side: Vector2i in [Vector2i(-1, 0), Vector2i(1, 0), Vector2i(-2, 0), Vector2i(2, 0)]:
		if bool(_world.call("is_cell_walkable_for_bot", merchant + side)):
			_player.call("teleport_to", _world.call("tile_to_world", merchant + side))
			break
	print("PLAY ready: %s, merchant at %s" % [sid, str(merchant)])

func _process(_delta: float) -> bool:
	var down := Input.is_physical_key_pressed(KEY_F6)
	if down and not _f6_was_down and _shots == "" and is_instance_valid(_player):
		_visit(MERCHANT_SCENES[(MERCHANT_SCENES.find(_scene) + 1) % MERCHANT_SCENES.size()])
	_f6_was_down = down
	return false
