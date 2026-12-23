extends SceneTree

## SAFE-001 / DEC-345: where monsters roam there are no NPCs.
## - Sky City has four training islands, safe bridges and no boss.
## - The dungeon keeps its NPCs inside a central safe zone that monsters never spawn in,
##   walk into or chase into; the Sky City slime king now lives in the dungeon depths.

const Saves = preload("res://scripts/save_manager.gd")
const Registry = preload("res://scripts/world_registry.gd")

var slime_king_script: GDScript
var game: Node2D
var world: Node2D
var player: CharacterBody2D
var _checks := 0
var _failures := 0

func _initialize() -> void:
	var prefix := "user://verify_safe_zones_%d_%d_" % [OS.get_process_id(), Time.get_ticks_usec()]
	Saves.save_path = prefix + "savegame.json"
	Saves.account_path = prefix + "account_save_v3.json"
	_run.call_deferred()
	create_timer(90.0).timeout.connect(func():
		_check(false, "Safe zone verification timed out")
		_finish()
	)

func _check(ok: bool, context: String) -> void:
	_checks += 1
	if not ok:
		_failures += 1
		printerr("[FAIL] %s" % context)

func _finish() -> void:
	if is_instance_valid(game):
		game.free()
	Saves.delete_save()
	Saves.delete_account_save()
	print("VERIFY_SAFE_ZONES %d checks, %d failures" % [_checks, _failures])
	quit(0 if _failures == 0 else 1)

func _run() -> void:
	Saves.delete_save()
	Saves.delete_account_save()
	game = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	root.add_child(game)
	world = game.get_node("World")
	player = game.get_node("Player")
	slime_king_script = load("res://scripts/slime_king.gd")
	await process_frame
	await physics_frame

	_check_config()
	_check_sky_training()
	_check_dungeon_population()
	await _check_monsters_stay_out()
	_check_npcs_inside_safe_zone()
	_finish()

func _check_config() -> void:
	var world_cfg: Dictionary = _cfg().get_section("world")
	var zones: Dictionary = world_cfg.get("safe_zones", {})
	_check(zones.has("dungeon") and float(zones.dungeon.get("radius_tiles", 0)) > 0.0,
		"world_config.json defines a dungeon safe-zone radius")
	_check(world.get_safe_zone_radius(Registry.SCENE_DUNGEON) == float(zones.dungeon.radius_tiles),
		"World reads the dungeon safe-zone radius from config")
	_check(world.get_safe_zone_radius(Registry.SCENE_HUB) == 0.0, "Scenes without a configured zone have radius 0")
	var bosses: Array = world_cfg.get("dungeon_population", {}).get("bosses", [])
	_check(bosses.has("dungeon_king") and bosses.has("sky_king"), "Dungeon population config lists both slime kings")

func _check_sky_training() -> void:
	var meta: Dictionary = Registry.scene(Registry.SCENE_SKY_CITY)
	_check(meta.has_enemies and not meta.has_boss, "Sky City has training enemies but no boss")
	game.switch_scene(Registry.SCENE_SKY_CITY)
	_check(world.current_scene == Registry.SCENE_SKY_CITY, "Switched to Sky City")
	_check(world.enemy_container.get_child_count() > 0 and world.enemy_container.get_children().all(
		func(e: Node2D) -> bool: return not world.is_safe_cell(world.world_to_tile(e.global_position))),
		"Sky City training stays outside safe cells")
	_check(world.boss_container.get_child_count() == 0, "Sky City spawns no boss")
	world._clear_container(world.enemy_container)
	game._replenish_enemies()
	_check(world.enemy_container.get_child_count() > 0 and world.enemy_container.get_children().all(
		func(e: Node2D) -> bool: return not world.is_safe_cell(world.world_to_tile(e.global_position))),
		"Sky City training stays outside safe cells")
	_check(game.active_bots.all(func(b: CharacterBody2D) -> bool: return not b.hunt_allowed),
		"No adventurer is sent hunting in Sky City")
	_check(_count_props(["shop_npc", "travel_npc"]) == 2, "Sky City keeps its merchant and travel NPC")

func _check_dungeon_population() -> void:
	game.switch_scene(Registry.SCENE_DUNGEON)
	_check(world.current_scene == Registry.SCENE_DUNGEON, "Switched to the dungeon")
	var radius: float = world.get_safe_zone_radius()
	_check(world.is_safe_cell(world.CORE_TILE) and not world.is_safe_cell(world.CORE_TILE + Vector2i(int(ceil(radius)) + 1, 0)),
		"Dungeon centre is safe and the area past the radius is not")
	var inside := 0
	for enemy in world.enemy_container.get_children():
		if world.is_safe_cell(world.world_to_tile(enemy.global_position)):
			inside += 1
	_check(world.enemy_container.get_child_count() > 0 and inside == 0, "No dungeon monster spawns inside the safe zone")
	world._clear_container(world.enemy_container)
	game._replenish_enemies()
	inside = 0
	for enemy in world.enemy_container.get_children():
		if world.is_safe_cell(world.world_to_tile(enemy.global_position)):
			inside += 1
	_check(world.enemy_container.get_child_count() > 0 and inside == 0, "Replenished dungeon monsters stay outside the safe zone")
	var kings := {}
	for boss in world.boss_container.get_children():
		if boss.get_script() == slime_king_script:
			kings[boss.boss_id] = world.world_to_tile(boss.global_position)
	_check(kings.has("dungeon_king") and kings.has("sky_king"), "Both slime kings spawn in the dungeon")
	if kings.size() == 2:
		var a: Vector2i = kings.dungeon_king
		var b: Vector2i = kings.sky_king
		var sep := float(_cfg().get_section("world").dungeon_population.boss_min_separation_tiles)
		_check(not world.is_safe_cell(a) and not world.is_safe_cell(b), "Slime kings spawn outside the safe zone")
		_check(a.distance_to(b) >= sep, "The two slime kings keep their configured distance apart")

	_check_wild_boss_zone()

func _check_wild_boss_zone() -> void:
	var original_level: int = player.level
	var original_radius: float = world._safe_zone_radius
	player.level = 10
	world._clear_container(world.boss_container)
	game._spawn_boss_for_scene(Registry.SCENE_DUNGEON)
	_check(world.boss_container.get_children().any(func(b: Node2D) -> bool:
		return b.get_script() != slime_king_script and not world.is_safe_cell(world.world_to_tile(b.global_position))),
		"An unlocked wild boss spawns outside the default safe zone")
	world._clear_container(world.boss_container)
	world._safe_zone_radius = 59.0
	game._spawn_boss_for_scene(Registry.SCENE_DUNGEON)
	_check(world.boss_container.get_child_count() == 0, "No boss spawns when the zone covers all candidates")
	world._safe_zone_radius = original_radius
	player.level = original_level

func _check_monsters_stay_out() -> void:
	world._clear_container(world.enemy_container)
	world._clear_container(world.boss_container)
	game._hunt_timer.stop()
	for bot in game.active_bots:
		bot.set_physics_process(false)
	var radius: float = world.get_safe_zone_radius()
	# A player standing in the safe zone, a slime waiting just outside it.
	player.global_position = world.tile_to_world(world.CORE_TILE + Vector2i(0, 2))
	var edge_cell: Vector2i = world.CORE_TILE + Vector2i(0, int(ceil(radius)) + 1)
	var slime := CharacterBody2D.new()
	slime.set_script(load("res://scripts/slime.gd"))
	slime.setup("green", world.tile_to_world(edge_cell), world)
	world.enemy_container.add_child(slime)
	var entered := false
	for _i in range(120):
		await physics_frame
		if not is_instance_valid(slime):
			break
		entered = entered or world.is_safe_cell(world.world_to_tile(slime.global_position))
	_check(is_instance_valid(slime) and not entered, "A slime never walks into the safe zone")
	_check(is_instance_valid(slime) and not slime.is_targeting(player), "A slime does not chase a player inside the safe zone")
	if is_instance_valid(slime):
		slime.queue_free()
	for bot in game.active_bots:
		bot.set_physics_process(true)

func _check_npcs_inside_safe_zone() -> void:
	var outside: Array[String] = []
	for cell: Vector2i in world.placed_props:
		var kind := str(world.placed_props[cell].get("kind", ""))
		if kind in ["shop_npc", "travel_npc"] and not world.is_safe_cell(cell):
			outside.append(kind)
	_check(_count_props(["shop_npc", "travel_npc"]) == 2 and outside.is_empty(),
		"Dungeon merchant and travel NPC both stand inside the safe zone")

func _count_props(kinds: Array) -> int:
	var n := 0
	for cell: Vector2i in world.placed_props:
		if str(world.placed_props[cell].get("kind", "")) in kinds:
			n += 1
	return n

func _cfg() -> Node:
	return root.get_node("/root/GameConfig")
