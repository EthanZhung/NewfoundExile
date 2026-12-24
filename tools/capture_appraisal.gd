extends SceneTree

## AFX-003: screenshots of appraising in the backpack at 1920x1080: an unappraised item before and
## after, no magnifier left, a six-affix item, and the merchant's stock.
## Saves to <evidence>/appraisal/<date_time>/ (tools/evidence_paths.gd), or --out=<dir>.
##
## Needs a real renderer (not --headless) and a 1920x1080 monitor (the game runs full screen):
##   godot --path . --script res://tools/capture_appraisal.gd

const EvidencePaths = preload("res://tools/evidence_paths.gd")
const Saves = preload("res://scripts/save_manager.gd")
const Appraisal = preload("res://scripts/equipment/appraisal.gd")
const EquipmentGenerator = preload("res://scripts/equipment/equipment_generator.gd")

var _out := ""
var _rng := RandomNumberGenerator.new()

func _initialize() -> void:
	_run.call_deferred()

func _make(id: String, level: int, rarity: String, appraised: bool) -> Dictionary:
	var inst := Appraisal.roll_drop(EquipmentGenerator.create_instance(id, level, rarity, _rng), _rng)
	inst["appraised"] = appraised
	return inst

func _run() -> void:
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			_out = a.substr(6)
	if _out == "":
		_out = EvidencePaths.new_run_dir("appraisal")
	DirAccess.make_dir_recursive_absolute(_out)
	var stamp := Time.get_ticks_usec()
	Saves.save_path = "user://capture_appraisal_%d.json" % stamp
	Saves.account_path = "user://capture_appraisal_account_%d.json" % stamp
	var game: Node2D = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	root.add_child(game)
	root.mode = Window.MODE_EXCLUSIVE_FULLSCREEN # main.gd shrinks a window to 85% of the screen
	await _wait(4)
	game.call("switch_scene", "village_warrior")
	await _wait(4)
	var player: Node = game.get_node("Player")
	var hud: Node = game.get_node("HUD")
	player.call("set_character", "warrior")
	player.set("level", 40)
	_rng.seed = 12
	player.equipment_slots["weapon"] = _make("weapon_warrior_greatsword", 35, "epic", true)
	player.equipment_slots["armor"] = _make("eq_armor", 30, "rare", false)
	player.slots[8] = _make("eq_boots", 38, "unique", false)
	player.slots[9] = _make("eq_ring", 40, "ancient", false)
	player.slots[10] = _make("eq_gloves", 33, "common", true)
	player.call("pickup_item", Appraisal.ITEM_ID, 2)
	player.set("gold", 1450)
	player.call("recalculate_stats")
	hud.call("_set_panel", hud.get("_backpack_panel"))
	hud.call("_on_slot_clicked", 9)
	await _wait(6)
	_shot("1_unappraised")
	hud.get("_use_btn").pressed.emit()
	await _wait(6)
	_shot("2_appraised_six_affixes")
	player.call("_take_items_silent", Appraisal.ITEM_ID, 9)
	hud.set("_selected_bag_slot", -1)
	hud.call("_on_slot_clicked", 8)
	await _wait(6)
	_shot("3_no_magnifier")
	hud.call("open_shop_panel")
	hud.call("_refresh_shop")
	await _wait(6)
	_shot("4_shop")
	game.free()
	Saves.delete_save()
	Saves.delete_account_save()
	quit(0)

func _wait(frames: int) -> void:
	for i in range(frames):
		await process_frame

func _shot(file: String) -> void:
	root.get_texture().get_image().save_png("%s/%s.png" % [_out, file])
	print("saved ", _out, "/", file, ".png")
