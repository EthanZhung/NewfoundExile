extends "res://tools/play_warrior.gd"
## Same playground as play_warrior.gd with gear, enhancement stones and gold in the bag, to try the
## O forge window (ENH-003). Own save files (user://playtest_forge*.json). Started by play_forge.cmd.
##   -- --job=lancer   lancer instead of warrior (any job with a weapon below)
##   -- --poor         start with too few stones
## Extra key: F4 = next purse (plenty / too few stones / too little gold).

const Enhancement = preload("res://scripts/equipment/enhancement.gd")

const WEAPONS := {
	"warrior": "weapon_warrior_greatsword", "lancer": "weapon_lancer_lance", "ninja": "weapon_ninja_dagger",
}
## [name, stones, gold]. The worn weapon starts at +9: its next step costs 1 stone, the one after 2.
const PURSES := [["材料充足", 500, 200000], ["強化石不足", 0, 200000], ["金幣不足", 500, 50]]

var _purse := 0

func _initialize() -> void:
	_save_tag = "forge"
	for arg in OS.get_cmdline_user_args():
		if arg == "--poor":
			_purse = 1
		elif arg.begins_with("--job=") and WEAPONS.has(arg.substr(6)):
			_job = arg.substr(6)
	_hint = "O 強化鍛造　F4 切換材料充足／不足"
	super()

func _run() -> void:
	await super()
	var rng := RandomNumberGenerator.new()
	rng.randomize()
	var weapon := EquipmentGenerator.create_instance(WEAPONS[_job], 60, "epic", rng)
	weapon["enhance_level"] = 9
	weapon["base_stats"] = EquipmentInstance.compute_base_stats(WEAPONS[_job], 60, "epic", 9)
	_player.equipment_slots["weapon"] = weapon
	_player.equipment_slots["armor"] = EquipmentGenerator.create_instance("eq_armor", 50, "rare", rng)
	_player.call("pickup_item_entry", EquipmentGenerator.create_instance("eq_boots", 40, "uncommon", rng))
	_player.call("pickup_item_entry", EquipmentGenerator.create_instance("eq_ring", 55, "ancient", rng))
	_player.call("_apply_character_frames", true)
	_fill_purse()

func _process(delta: float) -> bool:
	if is_instance_valid(_player) and _pressed(KEY_F4):
		_purse = (_purse + 1) % PURSES.size()
		_fill_purse()
	return super(delta)

func _fill_purse() -> void:
	var purse: Array = PURSES[_purse]
	_player.call("_take_items_silent", Enhancement.ITEM_ID, _player.call("get_item_count", Enhancement.ITEM_ID))
	if int(purse[1]) > 0:
		_player.call("pickup_item", Enhancement.ITEM_ID, int(purse[1]))
	_player.gold = int(purse[2])
	_player.call("_inventory_updated") # also refreshes an open forge window
	_player.emit_signal("progression_changed", _player.level, _player.exp, _player.call("get_exp_to_next"), _player.gold)
	_say("%s：強化石 %d、金幣 %d" % purse)
	print("PLAY forge purse: ", purse)
