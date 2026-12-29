extends SceneTree

## BAG-001 / SHOP-001: screenshots of the backpack pages and the merchant's bulk sale at 1920x1080.
## Saves to <evidence>/bag_and_shop/<date_time>/ (tools/evidence_paths.gd), or --out=<dir>.
## Needs a real renderer (not --headless):
##   godot --path . --script res://tools/capture_bag_and_shop.gd

const EvidencePaths = preload("res://tools/evidence_paths.gd")
const Saves = preload("res://scripts/save_manager.gd")

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	var out_dir := ""
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			out_dir = a.substr(6)
	if out_dir == "":
		out_dir = EvidencePaths.new_run_dir("bag_and_shop")
	DirAccess.make_dir_recursive_absolute(out_dir)
	var stamp := Time.get_ticks_usec()
	Saves.save_path = "user://capture_bag_%d.json" % stamp
	Saves.account_path = "user://capture_bag_account_%d.json" % stamp
	var game: Node2D = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	root.add_child(game)
	root.mode = Window.MODE_EXCLUSIVE_FULLSCREEN
	for i in range(4):
		await process_frame
	game.call("switch_scene", "star_ring_city")
	await create_timer(1.5).timeout
	var player: Node = game.get_node("Player")
	var hud: Node = game.get_node("HUD")
	player.call("set_character", "warrior")
	player.set("level", 40)
	load("res://tools/play_bag.gd").fill(player)
	hud.call("open_backpack_panel")
	hud.call("_on_slot_clicked", 11)
	await _shot(out_dir + "/bag_page1.png")
	hud.call("_on_slot_clicked", 11) # deselect
	hud.call("_set_bag_page", 1)
	hud.call("_on_slot_clicked", 8 + 48 + 20)
	await _shot(out_dir + "/bag_page2.png")
	hud.call("open_shop_panel")
	await _shot(out_dir + "/shop.png")
	var sell: Node = hud.get("_shop_sell")
	sell.call("toggle_quality", "common")
	sell.call("toggle_quality", "uncommon")
	await _shot(out_dir + "/shop_ticked.png")
	sell.call("press_sell")
	await _shot(out_dir + "/shop_confirm.png")
	sell.call("press_sell")
	await _shot(out_dir + "/shop_sold.png")
	game.free()
	Saves.delete_save()
	Saves.delete_account_save()
	quit(0)

func _shot(path: String) -> void:
	for i in range(4):
		await process_frame
	root.get_texture().get_image().save_png(path)
	print("saved ", path)
