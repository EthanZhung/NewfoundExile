extends RefCounted

## DUN-001 / DUN-003: one opened atlas dungeon. `level` is the opener's level at that moment and
## never changes; every monster and boss inside uses it. Leaving ends the instance, and so does falling without a revival left.
## Also holds the atlas item rules (drop chance). Numbers: world_config.json `atlas_dungeon`,
## loot_config.json `atlas_drop_chance` / `atlas_drop_rarity_mult`.

const Generator = preload("res://scripts/dungeon/atlas_generator.gd")
const IdGen = preload("res://scripts/core/id_generator.gd")
const EnemyDataScript = preload("res://scripts/enemies/enemy_data.gd")

const ITEM_ID := "dungeon_atlas"
const CENTER := Vector2i(60, 60) # World.CORE_TILE

## Tests force the chance without touching the config files. < 0 = use config.
static var _drop_chance_override := -1.0

var instance_id := ""
var level := 1
var seed_value := 0
var rules_version := Generator.RULES_VERSION
var plan: Dictionary = {}
var cleared := false
## DEC-414: how many more falls the dungeon survives. Beaten monsters stay beaten and the boss keeps
## the HP it had.
var revives_left := 0

static func config() -> Dictionary:
	return EnemyDataScript._dict(EnemyDataScript._section("world"), "atlas_dungeon")

static func min_player_level() -> int:
	return int(config().get("min_player_level", 1))

## Null when no valid dungeon could be generated; nothing has been spent by then.
static func create(player_level: int, p_seed: int = -1) -> RefCounted:
	var inst := new()
	inst.seed_value = p_seed if p_seed >= 0 else randi()
	inst.plan = Generator.generate(inst.seed_value, config(), EnemyDataScript._dict(EnemyDataScript.runtime(), "rarity_weights"), CENTER)
	if inst.plan.is_empty():
		push_warning("Atlas dungeon seed %d gave no valid layout" % inst.seed_value)
		return null
	inst.instance_id = IdGen.next_dungeon_id()
	inst.level = maxi(1, player_level)
	inst.revives_left = maxi(0, int(config().get("revives", 0)))
	return inst

func theme_name() -> String:
	return str((plan["theme"] as Dictionary).get("name", ""))

static func set_drop_chance_override(chance: float) -> void:
	_drop_chance_override = chance

static func drop_chance(rarity: String = "normal", chance_mult: float = 1.0) -> float:
	if _drop_chance_override >= 0.0:
		return clampf(_drop_chance_override, 0.0, 1.0)
	var loot := EnemyDataScript._section("loot")
	var rarity_mult := float(EnemyDataScript._dict(loot, "atlas_drop_rarity_mult").get(rarity, 1.0))
	return clampf(float(loot.get("atlas_drop_chance", 0.02)) * rarity_mult * chance_mult, 0.0, 1.0)

## Rolls one kill's atlas and puts it on the ground at `pos`. Returns true when one dropped.
static func drop_atlas_at(world: Node, pos: Vector2, rarity: String = "normal", chance_mult: float = 1.0) -> bool:
	if not is_instance_valid(world) or not world.has_method("spawn_loot") or randf() >= drop_chance(rarity, chance_mult):
		return false
	world.call("spawn_loot", ITEM_ID, 1, pos + Vector2(randf_range(-18.0, 18.0), randf_range(-12.0, 12.0)))
	return true
