extends "res://tools/play_warrior.gd"
## Star Ring City with a well-filled bag, to try the five bag pages and selling in bulk
## (BAG-001, SHOP-001). Own save files (user://playtest_bag*.json). Started by play_bag.cmd.
## Extra key: F4 = fill the bag again.

const COUNTS := {"common": 34, "uncommon": 22, "rare": 12, "epic": 6, "unique": 4, "legendary": 2, "ancient": 1}
const GEAR := ["eq_armor", "eq_pants", "eq_boots", "eq_gloves", "eq_earring", "eq_ring", "weapon_warrior_greatsword"]

func _initialize() -> void:
	_save_tag = "bag"
	_scene = "star_ring_city"
	_hint = "I 背包　靠近商人按 F 販賣　F4 重新裝滿背包"
	super()

func _run() -> void:
	await super()
	fill(_player)

func _process(delta: float) -> bool:
	if is_instance_valid(_player) and _pressed(KEY_F4):
		fill(_player)
	return super(delta)

## Also used by capture_bag_and_shop.gd.
static func fill(player: Node) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	for i in range(1, player.slots.size()):
		player.slots[i] = {}
	var generator: GDScript = load("res://scripts/equipment/equipment_generator.gd")
	var n := 0
	for rarity: String in COUNTS:
		for i in range(COUNTS[rarity]):
			var item: Dictionary = generator.create_instance(GEAR[n % GEAR.size()], 20 + n % 15, rarity, rng)
			item["locked"] = n == 3
			if n == 5:
				item["enhance_level"] = 4
				item["base_stats"] = load("res://scripts/equipment/equipment_instance.gd").compute_base_stats(item["id"], int(item["level"]), rarity, 4)
			player.slots[player.BACKPACK_START + n] = item
			n += 1
	for stack: Array in [["hp_potion", 12], ["enhancement_stone", 60], ["reforge_stone", 20], ["magnifier", 5], ["slime_gel", 80], ["dungeon_atlas", 2]]:
		player.pickup_item(stack[0], stack[1])
	player.call("_inventory_updated")
