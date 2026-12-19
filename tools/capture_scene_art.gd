extends SceneTree
## Pictures of the star ring field, the six villages and the quality frames in the bag.
## Needs a real renderer (not --headless):
##   godot --path . --script res://tools/capture_scene_art.gd -- --out=C:/tmp/scene_art

const Saves = preload("res://scripts/save_manager.gd")
const Registry = preload("res://scripts/world_registry.gd")
const RARITIES: Array[String] = ["common", "uncommon", "rare", "epic", "unique", "legendary", "ancient"]

var _out := ""

func _initialize() -> void:
	create_timer(120.0).timeout.connect(func(): quit(1))
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--out="):
			_out = arg.substr(6)
	if _out == "":
		printerr("capture_scene_art: pass --out=<absolute folder>")
		quit(1)
		return
	DirAccess.make_dir_recursive_absolute(_out)
	_run.call_deferred()

func _save(name: String) -> void:
	await create_timer(0.6).timeout
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("%s/%s.png" % [_out, name])

func _run() -> void:
	Saves.save_path = "user://capture_scene_art_%d.json" % Time.get_ticks_usec()
	var game := (load("res://scenes/main.tscn") as PackedScene).instantiate()
	root.add_child(game)
	var world: Node2D = game.get_node("World")
	var player: CharacterBody2D = game.get_node("Player")
	var hud: CanvasLayer = game.get_node("HUD")
	var cam := player.get_node("Camera2D") as Camera2D
	var zoom := cam.zoom
	await create_timer(0.3).timeout
	var scenes: Array[String] = [Registry.SCENE_TUTORIAL]
	for meta: Dictionary in Registry.VILLAGES:
		scenes.append(str(meta.scene_id))
	for scene_id in scenes:
		game.call("switch_scene", scene_id)
		hud.call("close_panels")
		await _save(scene_id + "_spawn")
		hud.visible = false
		cam.zoom = Vector2.ONE * (root.get_visible_rect().size.x / 2304.0)
		cam.call("snap_to_player")
		await _save(scene_id + "_overview")
		cam.zoom = zoom
		hud.visible = true
	for i in range(RARITIES.size()):
		player.slots[8 + i] = {"id": "weapon_warrior_greatsword", "count": 1, "instance_id": "c%d" % i, "slot": "weapon", "rarity": RARITIES[i], "level": 1}
	hud.call("open_backpack_panel")
	hud.call("_refresh_all")
	await _save("quality_frames")
	game.free()
	Saves.delete_save()
	quit(0)
