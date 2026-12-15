extends SceneTree

## ENH-003: screenshot of the O forge panel for a visual check.
## xvfb-run -a -s "-screen 0 1280x720x24" godot --rendering-driver opengl3 --path . \
##   --script res://tools/capture_forge_panel.gd -- --out=<dir>

const Saves = preload("res://scripts/save_manager.gd")
const EquipmentGenerator = preload("res://scripts/equipment/equipment_generator.gd")

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	var out_dir := "user://forge_capture"
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			out_dir = a.substr(6)
	DirAccess.make_dir_recursive_absolute(out_dir)
	var stamp := Time.get_ticks_usec()
	Saves.save_path = "user://capture_forge_%d.json" % stamp
	Saves.account_path = "user://capture_forge_account_%d.json" % stamp
	root.size = Vector2i(1280, 720)
	var game: Node2D = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	root.add_child(game)
	for i in range(4):
		await process_frame
	game.call("switch_scene", "village_warrior")
	for i in range(4):
		await process_frame
	var player: Node = game.get_node("Player")
	var hud: Node = game.get_node("HUD")
	player.call("set_character", "warrior")
	player.set("level", 40)
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	var w := EquipmentGenerator.create_instance("weapon_warrior_greatsword", 35, "epic", rng)
	w["enhance_level"] = 10
	w["base_stats"] = EquipmentInstance.compute_base_stats("weapon_warrior_greatsword", 35, "epic", 10)
	player.equipment_slots["weapon"] = w
	player.equipment_slots["armor"] = EquipmentGenerator.create_instance("eq_armor", 30, "rare", rng)
	player.slots[20] = EquipmentGenerator.create_instance("eq_boots", 28, "uncommon", rng)
	player.slots[21] = EquipmentGenerator.create_instance("eq_ring", 33, "ancient", rng)
	player.call("pickup_item", "enhancement_stone", 7)
	player.set("gold", 1450)
	player.call("recalculate_stats")
	hud.call("open_forge_panel")
	for i in range(6):
		await process_frame
	_shot(out_dir + "/forge_enhance.png")
	hud.get("_forge_panel").call("press_enhance")
	for i in range(6):
		await process_frame
	_shot(out_dir + "/forge_after_click.png")
	player.set("gold", 50)
	hud.get("_forge_panel").call("refresh")
	await create_timer(0.5).timeout
	_shot(out_dir + "/forge_not_enough.png")
	hud.get("_forge_panel").call("set_tab", 1)
	for i in range(3):
		await process_frame
	_shot(out_dir + "/forge_reforge_tab.png")
	game.free()
	Saves.delete_save()
	Saves.delete_account_save()
	quit(0)

func _shot(path: String) -> void:
	var img := root.get_texture().get_image()
	img.save_png(path)
	print("saved ", path)
