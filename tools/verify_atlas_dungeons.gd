extends SceneTree

## DUN-001..004: atlas drops, the random dungeon generator (100 seeds), opening and spending,
## the level lock, and every way out.
##   godot --headless --path . --script res://tools/verify_atlas_dungeons.gd

const Saves = preload("res://scripts/save_manager.gd")
const Registry = preload("res://scripts/world_registry.gd")
const Generator = preload("res://scripts/dungeon/atlas_generator.gd")
const AccountSave = preload("res://scripts/core/account_save.gd")
const SEEDS := 100
const AVG_LIMIT_MS := 40.0
const WORST_LIMIT_MS := 120.0

# Loaded at run time: these reach scripts that need the autoloads.
var Atlas: GDScript
var Spawner: GDScript
var EnemyDataScript: GDScript
var AutoBattle: GDScript

var game: Node2D
var world: Node2D
var player: CharacterBody2D
var hud: CanvasLayer
var toasts: Array[String] = []
var _checks := 0
var _failures := 0

func _initialize() -> void:
	var prefix := "user://verify_atlas_%d_%d_" % [OS.get_process_id(), Time.get_ticks_usec()]
	Saves.save_path = prefix + "savegame.json"
	Saves.account_path = prefix + "account_save_v3.json"
	_run.call_deferred()
	create_timer(150.0).timeout.connect(func() -> void:
		_check(false, "Atlas verification timed out")
		_finish())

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
	print("VERIFY_ATLAS_DUNGEONS %d checks, %d failures" % [_checks, _failures])
	quit(0 if _failures == 0 else 1)

func _run() -> void:
	Atlas = load("res://scripts/dungeon/atlas_instance.gd")
	Spawner = load("res://scripts/enemies/wild_spawner.gd")
	EnemyDataScript = load("res://scripts/enemies/enemy_data.gd")
	AutoBattle = load("res://scripts/combat/auto_battle_controller.gd")
	_check_generator()
	_check_themes()

	var account := AccountSave.create_empty_account()
	account["characters"][0] = AccountSave.create_character(0, "輿圖測試", "female")
	account["characters"][0]["tutorial_completed"] = true
	_check(Saves.save_account(account), "The test account is written")
	var packed := load("res://scenes/main.tscn") as PackedScene
	game = packed.instantiate()
	game.set("pending_account_slot", 0) # static on main.gd
	root.add_child(game)
	world = game.get_node("World")
	player = game.get_node("Player")
	hud = game.get_node("HUD")
	await process_frame
	await physics_frame
	_check(game.active_account_slot == 0, "Runs on an account slot, like the real game")

	_check_drops()
	game.switch_scene(Registry.SCENE_HUB)
	await _check_refusals()
	await _check_open_and_clear()
	await _check_leave_early()
	await _check_death()
	await _check_save_inside()
	_finish()

func _cfg() -> Dictionary:
	return Atlas.config()

func _plan(p_seed: int, cfg: Dictionary = {}) -> Dictionary:
	return Generator.generate(p_seed, _cfg() if cfg.is_empty() else cfg, {"normal": 80.0, "magic": 16.0, "rare": 4.0}, Vector2i(60, 60))

func _check_generator() -> void:
	var total_ms := 0.0
	var worst_ms := 0.0
	var layouts := {}
	var themes := {}
	var most_attempts := 0
	var counts := Vector2i(999, 0)
	for p_seed in range(1, SEEDS + 1):
		var t0 := Time.get_ticks_usec()
		var plan := _plan(p_seed)
		var ms := float(Time.get_ticks_usec() - t0) / 1000.0
		total_ms += ms
		worst_ms = maxf(worst_ms, ms)
		_check(not plan.is_empty(), "Seed %d gives a dungeon" % p_seed)
		if plan.is_empty():
			continue
		var found := _independent_problems(plan)
		_check(found.is_empty(), "Seed %d is playable: %s" % [p_seed, "; ".join(found)])
		layouts[hash([plan.floor.keys(), plan.spawn, plan.boss])] = true
		themes[plan.theme.id] = true
		most_attempts = maxi(most_attempts, int(plan.attempts))
		counts = Vector2i(mini(counts.x, plan.monsters.size()), maxi(counts.y, plan.monsters.size()))
	print("atlas_gen_100_seeds_avg_ms=%.2f worst_ms=%.2f most_attempts=%d monsters=%d..%d themes=%d" % [
		total_ms / SEEDS, worst_ms, most_attempts, counts.x, counts.y, themes.size()])
	_check(total_ms / SEEDS <= AVG_LIMIT_MS and worst_ms <= WORST_LIMIT_MS, "Generation is fast enough")
	_check(layouts.size() == SEEDS, "Every seed gives its own layout (%d)" % layouts.size())
	_check(themes.size() == (_cfg()["themes"] as Array).size(), "Every theme turns up")
	for p_seed: int in [1, 42, 99]:
		seed(p_seed * 7) # the global generator must not matter
		var a := _plan(p_seed)
		randi()
		_check(a == _plan(p_seed), "Seed %d can be reproduced exactly" % p_seed)
	var impossible := _cfg().duplicate(true)
	impossible["min_boss_path_tiles"] = 100000
	_check(_plan(5, impossible).is_empty(), "A layout that never works out stops after the retries")

## Written apart from the generator: a flood fill of its own over the finished plan.
func _independent_problems(plan: Dictionary) -> Array[String]:
	var out: Array[String] = []
	var open: Dictionary = plan.floor
	var walls := {}
	for cell: Vector2i in plan.walls:
		walls[cell] = true
		if open.has(cell):
			out.append("wall on floor")
		if not Rect2i(1, 1, 119, 119).has_point(cell):
			out.append("outside the map")
	var seen := {plan.spawn: true}
	var todo: Array[Vector2i] = [plan.spawn]
	while not todo.is_empty():
		var cell: Vector2i = todo.pop_back()
		for step: Vector2i in [Vector2i.UP, Vector2i.DOWN, Vector2i.LEFT, Vector2i.RIGHT]:
			var next := cell + step
			if walls.has(next) or seen.has(next) or next == plan.entrance or next == plan.exit:
				continue
			if not open.has(next):
				out.append("a way out of the map at %s" % next)
				return out
			seen[next] = true
			todo.append(next)
	for goal: Vector2i in [plan.boss, plan.exit + Vector2i.DOWN, plan.entrance + Vector2i.DOWN]:
		if not seen.has(goal):
			out.append("cannot reach %s" % goal)
	if seen.size() != open.size() - 2:
		out.append("closed-off floor")
	var used := {}
	for row: Dictionary in plan.monsters:
		if not seen.has(row.cell) or used.has(row.cell) or Vector2(row.cell - plan.spawn).length() < 9.0:
			out.append("bad monster cell %s" % row.cell)
		used[row.cell] = true
	return out

func _check_themes() -> void:
	var art := root.get_node("PixelArt")
	for theme: Dictionary in _cfg()["themes"]:
		for id: String in theme.monsters:
			_check(EnemyDataScript.monsters().has(id), "%s: monster %s exists" % [theme.id, id])
		for id: String in theme.bosses:
			_check(EnemyDataScript.is_boss(id) and not EnemyDataScript.boss_spec(id).is_empty(), "%s: boss %s exists" % [theme.id, id])
		for key: String in theme.floor + theme.wall:
			_check(art.call("get_tex", key) != null, "%s: tile %s exists" % [theme.id, key])

func _atlases_on_ground() -> int:
	var found := 0
	for drop: Node in world.loot_container.get_children():
		if not drop.is_queued_for_deletion() and str(drop.get("item_id")) == Atlas.ITEM_ID:
			found += int(drop.get("amount"))
	return found

func _clear_loot() -> void:
	for drop: Node in world.loot_container.get_children():
		world.loot_container.remove_child(drop)
		drop.free()

func _kill(enemy: Node) -> void:
	enemy.take_damage(int(enemy.get("max_hp")) * 10, Vector2.ZERO, false, player)

func _check_drops() -> void:
	_check(is_equal_approx(Atlas.drop_chance(), 0.02), "Ordinary monsters drop an atlas 2% of the time")
	_check(is_equal_approx(Atlas.drop_chance("rare"), 0.10) and is_equal_approx(Atlas.drop_chance("normal", 1.5), 0.03),
		"Yellow monsters and the item drop bonus raise the chance")
	_check(AutoBattle.classify_drop(Atlas.ITEM_ID, {}) == "atlas", "Auto pickup files it under 輿圖")
	game.switch_scene(Registry.SCENE_DUNGEON)
	for forced: float in [1.0, 0.0]:
		Atlas.set_drop_chance_override(forced)
		var at: Vector2 = world.tile_to_world(world.get_open_spawn_cells(20.0, 40.0)[0])
		var king := CharacterBody2D.new()
		king.set_script(load("res://scripts/slime_king.gd"))
		king.setup("dungeon_king", at, world)
		world.boss_container.add_child(king)
		var slime := CharacterBody2D.new()
		slime.set_script(load("res://scripts/slime.gd"))
		slime.setup("green", at, world)
		world.enemy_container.add_child(slime)
		for enemy: Node in [king, slime, Spawner.spawn_monster(world, "smiling_monkey", 10, "rare", at), Spawner.spawn_boss(world, "boss_gorilla", 10, at)]:
			_clear_loot()
			_kill(enemy)
			_check(_atlases_on_ground() == int(forced), "%s drops %d atlas at chance %d" % [enemy.get_script().resource_path.get_file(), int(forced), int(forced)])
	_clear_loot()
	Atlas.set_drop_chance_override(-1.0)

func _held() -> int:
	return player.get_item_count(Atlas.ITEM_ID)

func _set_level(target: int) -> void:
	while player.level < target:
		player.gain_exp(player.get_exp_to_next() - player.exp)

func _wait_trip() -> void:
	for i in range(600):
		if not game._is_transitioning:
			break
		await process_frame
	await physics_frame

func _check_refusals() -> void:
	_check(world.current_scene == Registry.SCENE_HUB, "At the city")
	player.pickup_item(Atlas.ITEM_ID, 5)
	_check(game.open_atlas_dungeon() == "level" and _held() == 5, "Below the level limit nothing is spent")
	_set_level(10)
	world.try_interact_prop(world.get_scene_landmark_cell("atlas"), player)
	var btn := hud.find_child("TravelTo_" + Registry.SCENE_ATLAS, true, false) as Button
	_check(hud._travel_panel.visible and btn != null and not btn.disabled, "The portal offers to open a dungeon")
	hud.close_panels()
	var cfg := _cfg()
	var keep: Variant = cfg["min_boss_path_tiles"]
	cfg["min_boss_path_tiles"] = 100000
	_check(game.open_atlas_dungeon() == "generation_failed" and _held() == 5 and not game._is_transitioning
		and world.current_scene == Registry.SCENE_HUB, "A failed dungeon costs nothing")
	cfg["min_boss_path_tiles"] = keep
	player.consume_item(Atlas.ITEM_ID, 5)
	_check(game.open_atlas_dungeon() == "no_atlas", "Without an atlas nothing opens")
	_check(not world.load_scene(Registry.SCENE_ATLAS) and world.current_scene == Registry.SCENE_HUB, "The dungeon cannot be loaded without an instance")
	# The atlas is gone by the time the screen is black: no dungeon either.
	player.pickup_item(Atlas.ITEM_ID, 1)
	_check(game.open_atlas_dungeon() == "", "Opens with one atlas")
	player.consume_item(Atlas.ITEM_ID, 1)
	await _wait_trip()
	_check(world.current_scene == Registry.SCENE_HUB and world.atlas_instance == null and _held() == 0, "Losing the atlas on the way cancels the trip")

func _levels() -> Dictionary:
	var out := {}
	for enemy: Node in world.enemy_container.get_children() + world.boss_container.get_children():
		if not enemy.is_queued_for_deletion():
			out[int(enemy.get("level"))] = true
	return out

func _check_open_and_clear() -> void:
	player.pickup_item(Atlas.ITEM_ID, 3)
	_check(game.open_atlas_dungeon(11) == "" and game.open_atlas_dungeon(12) == "busy", "A second click while opening does nothing")
	await _wait_trip()
	_check(world.current_scene == Registry.SCENE_ATLAS and _held() == 2, "Inside, and exactly one atlas is gone")
	var inst: RefCounted = world.atlas_instance
	_check(inst.seed_value == 11 and inst.instance_id.begins_with("dng_") and inst.level == 10, "The instance keeps id, seed and level")
	_check(game.open_atlas_dungeon() == "busy" and _held() == 2, "Cannot be opened from inside")
	_check(world.world_to_tile(player.global_position) == inst.plan.spawn, "The player stands at the entrance")
	_check(world.enemy_container.get_child_count() == inst.plan.monsters.size() and world.boss_container.get_child_count() == 1,
		"All monsters and one boss are there")
	_check(_levels().keys() == [10], "Everything is Lv.10")
	var from: Vector2 = player.global_position
	for goal: Vector2i in [inst.plan.boss, inst.plan.exit + Vector2i.DOWN]:
		_check(not world.find_bot_path(from, world.tile_to_world(goal)).is_empty(), "There is a real path to %s with every prop in place" % goal)
	var hp_before: int = world.boss_container.get_child(0).max_hp
	_set_level(11)
	_check(player.level == 11 and _levels().keys() == [10] and world.boss_container.get_child(0).max_hp == hp_before,
		"Levelling up inside changes no monster")
	var alive: int = world.enemy_container.get_child_count()
	_kill(world.enemy_container.get_child(0))
	await process_frame
	game._replenish_enemies()
	_check(world.enemy_container.get_child_count() == alive - 1, "Killed monsters do not come back")

	world.try_interact_prop(inst.plan.exit, player)
	_check(not game._is_transitioning and not inst.cleared, "The portal in the boss room is shut before the boss falls")
	_kill(world.boss_container.get_child(0))
	_check(inst.cleared and hud._toast_lbl.text.contains("副本完成"), "Beating the boss clears the dungeon")
	world.try_interact_prop(inst.plan.exit, player)
	_check(game._is_transitioning, "The boss room portal is open now")
	await _wait_trip()
	_check(world.current_scene == Registry.SCENE_HUB and world.atlas_instance == null and _held() == 2, "Back in the city, the instance is closed")

	var first: Dictionary = inst.plan
	_check(game.open_atlas_dungeon(12) == "", "The next atlas opens")
	await _wait_trip()
	_check(_levels().keys() == [11] and world.atlas_instance.plan.floor != first.floor and world.atlas_instance.instance_id != inst.instance_id and _held() == 1,
		"The next dungeon is Lv.11, looks different and costs one more atlas")

func _check_leave_early() -> void:
	var entrance: Vector2i = world.atlas_instance.plan.entrance
	world.try_interact_prop(entrance, player)
	_check(not game._is_transitioning and hud._toast_lbl.text.contains("再按一次"), "The first press only warns")
	world.try_interact_prop(entrance, player)
	await _wait_trip()
	_check(world.current_scene == Registry.SCENE_HUB and world.atlas_instance == null and _held() == 1, "The second press leaves")
	game.switch_scene(Registry.SCENE_DUNGEON)
	_check(world.enemy_container.get_child_count() > 0, "The normal dungeon still fills up")
	game.switch_scene(Registry.SCENE_HUB)

func _check_death() -> void:
	_check(game.open_atlas_dungeon(21) == "", "Opens for the death check")
	await _wait_trip()
	# DEC-414: two falls start again at the entrance; what happened to the boss stays.
	var inst: RefCounted = world.atlas_instance
	_check(inst.revives_left == 2, "A dungeon starts with two revivals")
	var boss: CharacterBody2D = world.boss_container.get_child(0)
	@warning_ignore("integer_division")
	boss.hp = boss.max_hp / 3
	var boss_hp: int = boss.hp
	for left in [1, 0]:
		player._invuln_timer = 0.0
		player._apply_hp_loss(player.max_hp * 5, Vector2.ZERO, null)
		for i in range(600):
			await process_frame
			if not player.is_dead():
				break
		await process_frame
		_check(world.current_scene == Registry.SCENE_ATLAS and world.atlas_instance == inst and inst.revives_left == left and not game._is_transitioning
			and player.hp == player.max_hp and hud._toast_lbl.text.contains("還能復活 %d 次" % left), "A fall uses one revival, %d left" % left)
		_check(player.global_position.distance_to(world.get_spawn_world_pos()) < 40.0 and boss.hp == boss_hp, "It starts again at the entrance and the boss keeps its HP")
	player._invuln_timer = 0.0
	player._apply_hp_loss(player.max_hp * 5, Vector2.ZERO, null)
	_check(player.is_dead(), "The player falls")
	for i in range(600):
		await process_frame
		if world.current_scene == Registry.SCENE_HUB and not game._is_transitioning:
			break
	_check(world.current_scene == Registry.SCENE_HUB and world.atlas_instance == null and not player.is_dead() and player.hp == player.max_hp,
		"The third fall closes the dungeon and brings the player to the city")
	_check(_held() == 0 and not player.transition_locked, "Nothing extra is spent and the player can move")

func _check_save_inside() -> void:
	player.pickup_item(Atlas.ITEM_ID, 2)
	game.open_atlas_dungeon(31)
	await _wait_trip()
	_check(world.current_scene == Registry.SCENE_ATLAS and game.save_active_account_slot(), "Saving works inside")
	var saved := Saves.load_account()
	var ch: Dictionary = saved["characters"][0]
	_check(ch["current_scene"] == Registry.SCENE_HUB, "A save made inside names the city")
	var count := 0
	for slot: Variant in ch["inventory"]:
		if slot is Dictionary and slot.get("id", "") == Atlas.ITEM_ID:
			count += int(slot["count"])
	_check(count == 1, "The spent atlas is gone from the save too")
	_check(game.load_account_slot(0) and world.current_scene == Registry.SCENE_HUB and _held() == 1, "Loading it starts in the city")
