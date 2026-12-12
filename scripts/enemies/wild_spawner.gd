extends RefCounted

## Puts wild monsters and bosses into a scene according to `encounters` in enemies_config.json.
## Scenes without an encounter, or players below its level, keep their old monsters.

const EnemyDataScript = preload("res://scripts/enemies/enemy_data.gd")
const WildEnemyScript = preload("res://scripts/enemies/wild_enemy.gd")
const WildBossScript = preload("res://scripts/enemies/wild_boss.gd")

static func active_encounter(scene_id: String, player_level: int) -> Dictionary:
	var enc := EnemyDataScript.encounter(scene_id)
	return enc if not enc.is_empty() and player_level >= int(enc.get("min_player_level", 1)) else {}

static func roll_level(enc: Dictionary, player_level: int) -> int:
	var spread := int(enc.get("level_spread", 0))
	return clampi(player_level + randi_range(-spread, spread), int(enc.get("level_min", 1)), int(enc.get("level_max", 150)))

static func spawn_monster(world: Node2D, id: String, level: int, rarity: String, pos: Vector2) -> CharacterBody2D:
	var enemy: CharacterBody2D = WildEnemyScript.new()
	enemy.setup_wild(id, level, rarity, pos, world)
	world.enemy_container.add_child(enemy)
	return enemy

static func spawn_boss(world: Node2D, id: String, level: int, pos: Vector2) -> CharacterBody2D:
	var boss: CharacterBody2D = WildBossScript.new()
	boss.setup_boss(id, level, pos, world)
	world.boss_container.add_child(boss)
	return boss

## True when a wild monster took this spawn slot.
static func try_spawn_monster(world: Node2D, scene_id: String, player_level: int, pos: Vector2) -> bool:
	var enc := active_encounter(scene_id, player_level)
	var pool: Array = enc.get("monsters", [])
	if pool.is_empty() or randf() >= float(enc.get("wild_share", 0.0)):
		return false
	spawn_monster(world, str(pool.pick_random()), roll_level(enc, player_level), EnemyDataScript.roll_rarity(), pos)
	return true

## Bosses are wider than a tile, so the cells around the spawn have to be open as well.
static func _has_room(world: Node2D, cell: Vector2i) -> bool:
	for y in range(-1, 2):
		for x in range(-1, 2):
			if world.has_wall(cell + Vector2i(x, y)) or world.has_barrier(cell + Vector2i(x, y)):
				return false
	return true

## Spawns one random boss of the encounter, away from bosses that are already there.
static func try_spawn_boss(world: Node2D, scene_id: String, player_level: int, cells: Array[Vector2i]) -> CharacterBody2D:
	var enc := active_encounter(scene_id, player_level)
	var pool: Array = enc.get("bosses", [])
	if pool.is_empty():
		return null
	var min_tiles := float(enc.get("boss_min_tiles_from_other_boss", 16))
	var free_cells := cells.filter(func(cell: Vector2i) -> bool:
		return _has_room(world, cell) and world.boss_container.get_children().all(func(other: Node) -> bool:
			return Vector2(cell - world.world_to_tile((other as Node2D).global_position)).length() >= min_tiles))
	if free_cells.is_empty():
		return null
	return spawn_boss(world, str(pool.pick_random()), roll_level(enc, player_level), world.tile_to_world(free_cells.pick_random()))
