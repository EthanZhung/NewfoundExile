extends SceneTree

## ENH-003: screenshots of the O forge window at 1920x1080: before and after one enhancement, too
## few stones, too little gold, and the reforge and dismantle tabs in use.
## Saves to <evidence>/forge_panel/<date_time>/ (tools/evidence_paths.gd), or --out=<dir>.
##
## Needs a real renderer (not --headless) and a 1920x1080 monitor (the game runs full screen):
##   godot --path . --script res://tools/capture_forge_panel.gd

const EvidencePaths = preload("res://tools/evidence_paths.gd")
const Saves = preload("res://scripts/save_manager.gd")
const EquipmentGenerator = preload("res://scripts/equipment/equipment_generator.gd")
const Appraisal = preload("res://scripts/equipment/appraisal.gd")

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	var out_dir := ""
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			out_dir = a.substr(6)
	if out_dir == "":
		out_dir = EvidencePaths.new_run_dir("forge_panel")
	DirAccess.make_dir_recursive_absolute(out_dir)
	var stamp := Time.get_ticks_usec()
	Saves.save_path = "user://capture_forge_%d.json" % stamp
	Saves.account_path = "user://capture_forge_account_%d.json" % stamp
	var game: Node2D = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	root.add_child(game)
	root.mode = Window.MODE_EXCLUSIVE_FULLSCREEN # main.gd shrinks a window to 85% of the screen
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
	await create_timer(0.5).timeout # click cooldown, so the button shows its own state
	player.call("_take_items_silent", "enhancement_stone", 99)
	hud.get("_forge_panel").call("refresh")
	await process_frame
	_shot(out_dir + "/forge_not_enough_stones.png")
	player.call("pickup_item", "enhancement_stone", 7)
	player.set("gold", 50)
	hud.get("_forge_panel").call("refresh")
	await process_frame
	_shot(out_dir + "/forge_not_enough_gold.png")
	for item: Dictionary in [w, player.equipment_slots["armor"], player.slots[20], player.slots[21]]:
		item["affixes"] = Appraisal.roll_affixes(int(item["affix_slots"]), 40, rng)
	player.equipment_slots["weapon"] = w
	player.slots[20]["locked"] = true
	player.slots[22] = EquipmentGenerator.create_instance("eq_gloves", 31, "common", rng)
	player.slots[23] = EquipmentGenerator.create_instance("eq_pants", 25, "common", rng)
	player.slots[23]["appraised"] = false
	player.call("pickup_item", "reforge_stone", 9)
	var panel: Node = hud.get("_forge_panel")
	for tab: Array in [[1, "reforge"], [2, "dismantle"]]:
		panel.call("set_tab", tab[0])
		if tab[0] == 1:
			panel.reforge_tab.set_affix_locked(0, true)
			panel.reforge_tab.set_affix_locked(2, true)
			panel.reforge_tab.call("_refresh_detail")
		else:
			panel.dismantle_tab.toggle_quality("common")
		for i in range(3):
			await process_frame
		_shot(out_dir + "/forge_%s_tab.png" % tab[1])
	game.free()
	Saves.delete_save()
	Saves.delete_account_save()
	quit(0)

func _shot(path: String) -> void:
	var img := root.get_texture().get_image()
	img.save_png(path)
	print("saved ", path)
