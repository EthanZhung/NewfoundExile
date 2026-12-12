extends SceneTree
## The F10 test panel: one click to the fourth job, for every job and from any other job.
## Optional picture (real renderer): -- --out=C:/tmp/debug_panel.png

const JobSystem = preload("res://scripts/core/job_system.gd")
const AccountSaveScript = preload("res://scripts/core/account_save.gd")
const EquipmentInstance = preload("res://scripts/equipment/equipment_instance.gd")
const Saves = preload("res://scripts/save_manager.gd")

var _checks := 0
var _failures := 0

func _initialize() -> void:
	create_timer(90.0).timeout.connect(func(): quit(1))
	_run.call_deferred()

func _check(ok: bool, context: String) -> void:
	_checks += 1
	if not ok:
		_failures += 1
		printerr("[FAIL] %s" % context)

func _key(keycode: Key) -> void:
	var event := InputEventKey.new()
	event.keycode = keycode
	event.physical_keycode = keycode
	event.pressed = true
	root.push_input(event)

func _run() -> void:
	Saves.save_path = "user://verify_debug_tools_%d.json" % Time.get_ticks_usec()
	var game := (load("res://scenes/main.tscn") as PackedScene).instantiate()
	root.add_child(game)
	await process_frame
	var player: CharacterBody2D = game.get_node("Player")
	var hud: CanvasLayer = game.get_node("HUD")
	var panel := hud.find_child("DebugPanel", true, false) as PanelContainer
	hud.call("close_panels")
	player.try_equip_starter_weapon("starter_warrior")
	_check(not player.get_equipped_item("weapon").is_empty(), "Novice starts with a weapon")

	_key(KEY_F10)
	_check(panel.visible and player.ui_modal_open, "F10 opens the panel")
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--out="):
			await create_timer(0.5).timeout
			await RenderingServer.frame_post_draw
			root.get_texture().get_image().save_png(arg.substr(6))
	_key(KEY_F10)
	_check(not panel.visible and not player.ui_modal_open, "F10 closes the panel")

	_press(hud, "DebugLevel")
	_check(player.level == 100 and player.job_id == "novice" and player.job_tier == 0, "Level button keeps the job")
	_check(player.unspent_stat_points == 99 * 5, "Stat points match 99 level-ups")

	for job: String in JobSystem.ADVANCED_JOBS:
		_press(hud, "DebugJob_" + job)
		_check(player.job_id == job and player.job_tier == 4 and player.level == 100, "One click to the fourth job: " + job)
		_check(player.unlocked_skill_ids == JobSystem.expected_unlocked_skills(job, 4), "Exactly this job's skills: " + job)
		_check(player.get_equipped_item("weapon").is_empty(), "No weapon of the old job stays on: " + job)
		_check(player.get_selected_item_id() == player.get_default_weapon_id(job), "Holds the class weapon: " + job)
		_check(player.hp == player.max_hp, "Full health: " + job)
		var account := AccountSaveScript.create_empty_account()
		var base: Dictionary = AccountSaveScript.create_character(0, "測試", "male", "starter_warrior")
		account["characters"][0] = player.export_account_character(base)
		_check(AccountSaveScript.validate_account(account).is_empty(), "Save data is valid: %s %s" % [job, AccountSaveScript.validate_account(account)])
		_check(str(account["characters"][0].get("job_id", "")) == job, "Job is in the save data: " + job)
	_check(player.unspent_stat_points == 99 * 5, "Changing jobs gives no extra stat points")

	var sword := {"id": "weapon_mage_grimoire", "count": 1, "instance_id": "dbg1", "slot": "weapon", "rarity": "rare", "level": 1}
	player.equipment_slots["weapon"] = EquipmentInstance.sanitize_instance(sword)
	var kept: Dictionary = player.get_equipped_item("weapon").duplicate(true)
	_check(not kept.is_empty(), "Mage weapon is on")
	var saved_slots: Array = player.slots.duplicate(true)
	for i in range(1, player.slots.size()):
		player.slots[i] = {"id": "coal", "count": 1}
	_press(hud, "DebugJob_warrior")
	_check(player.job_id == "mage" and player.job_tier == 4 and player.get_equipped_item("weapon") == kept, "Full bag: job and weapon are kept")
	for i in range(1, player.slots.size()):
		player.slots[i] = saved_slots[i]
	_press(hud, "DebugJob_warrior")
	var in_bag: bool = player.slots.any(func(s: Dictionary): return str(s.get("instance_id", "")) == str(kept.get("instance_id", "")))
	_check(player.job_id == "warrior" and in_bag, "The old weapon goes to the bag")

	game.free()
	Saves.delete_save()
	print("VERIFY_DEBUG_TOOLS %d checks, %d failures" % [_checks, _failures])
	quit(0 if _failures == 0 else 1)

func _press(hud: CanvasLayer, button_name: String) -> void:
	(hud.find_child(button_name, true, false) as Button).pressed.emit()
