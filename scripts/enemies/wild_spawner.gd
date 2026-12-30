extends RefCounted

## Puts wild monsters and bosses into a scene according to `encounters` in enemies_config.json.
## Scenes without an encounter, or players below its level, keep their old monsters.

const SkyEnemy = preload("res://scripts/enemies/sky_enemy.gd")
const SkyLayout = preload("res://scripts/sky_layout.gd")
const Registry = preload("res://scripts/world_registry.gd")
const EnemyDataScript = preload("res://scripts/enemies/enemy_data.gd")
const WildEnemyScript = preload("res://scripts/enemies/wild_enemy.gd")
const WildBossScript = preload("res://scripts/enemies/wild_boss.gd")
const SkeletonMageScript = preload("res://scripts/enemies/skeleton_mage.gd")
const BanditChiefScript = preload("res://scripts/enemies/bandit_chief.gd")
const MechTitanScript = preload("res://scripts/enemies/mech_titan.gd")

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

static func _boss_script(id: String) -> GDScript:
	match id:
		SkeletonMageScript.ID: return SkeletonMageScript
		BanditChiefScript.ID: return BanditChiefScript
		MechTitanScript.ID: return MechTitanScript
	return WildBossScript

static func spawn_boss(world: Node2D, id: String, level: int, pos: Vector2) -> CharacterBody2D:
	var boss: CharacterBody2D = _boss_script(id).new()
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

## Wild maps: keeps `count_per_zone` monsters in every monster zone of the layout. Used both when
## the map opens and by the respawn timer; new ones never appear right next to the player.
static func fill_zones(world: Node2D, scene_id: String, player: Node2D) -> void:
	var enc := active_encounter(scene_id, player.level)
	var pool: Array = enc.get("monsters", [])
	if pool.is_empty():
		return
	var alive := {}
	var taken := {}
	for enemy: Node in world.enemy_container.get_children():
		if enemy.is_in_group("enemies") and not enemy.is_queued_for_deletion():
			alive[enemy.get_meta("zone", -1)] = int(alive.get(enemy.get_meta("zone", -1), 0)) + 1
			taken[world.world_to_tile((enemy as Node2D).global_position)] = true
	var player_cell: Vector2i = world.world_to_tile(player.global_position)
	var open: Array[Vector2i] = world.get_open_spawn_cells(0.0, 60.0).filter(func(cell: Vector2i) -> bool:
		return not taken.has(cell) and Vector2(cell - player_cell).length() >= float(enc.get("spawn_min_tiles_from_player", 4)))
	var zones: Array = Registry.get_map_layout(scene_id).get("monster_spawns", [])
	for i in range(zones.size()):
		var center: Vector2i = world.CORE_TILE + Vector2i(int(zones[i]["center"][0]), int(zones[i]["center"][1]))
		var cells := open.filter(func(cell: Vector2i) -> bool:
			return Vector2(cell - center).length() <= float(zones[i]["radius_tiles"]))
		cells.shuffle()
		for cell: Vector2i in cells.slice(0, maxi(0, int(enc.get("count_per_zone", 4)) - int(alive.get(i, 0)))):
			var enemy := spawn_monster(world, str(pool.pick_random()), roll_level(enc, player.level),
				EnemyDataScript.roll_rarity(), world.tile_to_world(cell))
			enemy.set_meta("zone", i)

## Bosses are wider than a tile, so the cells around the spawn have to be open as well.
static func _has_room(world: Node2D, cell: Vector2i) -> bool:
	for y in range(-1, 2):
		for x in range(-1, 2):
			if world.has_wall(cell + Vector2i(x, y)) or world.has_barrier(cell + Vector2i(x, y)):
				return false
	return true

## Boss maps: one boss on the "boss" landmark, or on the closest open cell that keeps
## `spawn_min_tiles_from_player` away from the player. Null when the map has a boss or none is planned.
static func spawn_territory_boss(world: Node2D, scene_id: String, player: Node2D) -> CharacterBody2D:
	var enc := active_encounter(scene_id, player.level)
	var pool: Array = enc.get("bosses", [])
	var home: Vector2i = world.get_scene_landmark_cell("boss")
	if pool.is_empty() or world.boss_container.get_children().any(func(b: Node) -> bool: return not b.is_queued_for_deletion()):
		return null
	var player_cell: Vector2i = world.world_to_tile(player.global_position)
	var best := Vector2i(-1, -1)
	for cell: Vector2i in world.get_open_spawn_cells(0.0, 60.0):
		if Vector2(cell - player_cell).length() >= float(enc.get("spawn_min_tiles_from_player", 8)) and _has_room(world, cell) \
				and (best == Vector2i(-1, -1) or Vector2(cell - home).length_squared() < Vector2(best - home).length_squared()):
			best = cell
	if best == Vector2i(-1, -1):
		return null
	return spawn_boss(world, str(pool.pick_random()), roll_level(enc, player.level), world.tile_to_world(best))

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

static func fill_sky(world: Node2D, player: Node2D, on_elite_kill: Callable) -> void:
	var enc := EnemyDataScript.encounter(Registry.SCENE_SKY_CITY)
	var occupied := {}
	for actor in world.enemy_container.get_children():
		if actor is SkyEnemy and not actor.is_queued_for_deletion():
			occupied[world.world_to_tile(actor.home)] = true
			occupied[world.world_to_tile(actor.global_position)] = true
	var player_cell: Vector2i = world.world_to_tile(player.global_position)
	var slots: Array[Vector2i] = [Vector2i.ZERO]
	for offset: Array in enc["normal_offsets"]:
		slots.append(Vector2i(int(offset[0]), int(offset[1])))
	for index in range(SkyLayout.QUADRANTS.size()):
		var region := SkyLayout.FIRST_ARENA + index
		var center: Vector2i = world.CORE_TILE + SkyLayout.center(false, index)
		for slot in slots:
			var cell: Vector2i = center + slot * SkyLayout.QUADRANTS[index]
			if occupied.has(cell) or cell.distance_to(player_cell) < float(enc["spawn_min_tiles_from_player"]):
				continue
			if world.sky_regions.get(cell) != region or not world.is_cell_walkable_for_bot(cell):
				continue
			var enemy := SkyEnemy.new()
			enemy.setup_island(world, world.tile_to_world(cell), region, slot == Vector2i.ZERO,
				enc["monsters"][index], roll_level(enc, player.level), enc)
			if enemy.is_sky_elite:
				enemy.elite_defeated.connect(on_elite_kill)
			world.enemy_container.add_child(enemy)
			occupied[cell] = true
