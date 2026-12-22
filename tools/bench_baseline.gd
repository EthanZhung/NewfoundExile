extends SceneTree

const Saves = preload("res://scripts/save_manager.gd")

const RUNS := 5
const PHYSICS_FRAMES_PER_RUN := 120
const TIMEOUT_SEC := 120.0

var game: Node2D
var world: Node2D
var errors := 0

func _initialize() -> void:
	_run.call_deferred()
	create_timer(TIMEOUT_SEC).timeout.connect(func() -> void:
		printerr("[FAIL] bench_baseline timed out after %.0fs" % TIMEOUT_SEC)
		if is_instance_valid(game):
			game.free()
		Saves.delete_save()
		quit(1)
	)

func _run() -> void:
	await process_frame
	Saves.save_path = "user://bench_baseline_%d.json" % Time.get_ticks_usec()
	_open_game()
	game.switch_scene("dungeon")
	await process_frame

	var init_enemies: int = world.enemy_container.get_child_count()
	var init_bosses: int = world.boss_container.get_child_count()
	var init_bots: int = game.active_bots.size()
	_expect(world.current_scene == "dungeon", "Initial switch reaches dungeon")
	_expect(init_enemies >= 35, "Dungeon spawns at least 35 enemies (got %d)" % init_enemies)
	_expect(init_bosses == 2, "Dungeon spawns both slime kings (got %d)" % init_bosses)
	_expect(init_bots == 5 and world.bot_container.get_child_count() == 5,
		"Dungeon spawns 5 bots (got %d/%d)" % [init_bots, world.bot_container.get_child_count()])

	await _sample_dungeon_physics_run()
	var physics_samples: Array[float] = []
	var confirmed_enemies := 0
	var confirmed_bots := 0
	var confirmed_bosses := 0
	var total_moved := 0
	for _i in range(RUNS):
		var run_data := await _sample_dungeon_physics_run()
		physics_samples.append(run_data.mean_ms)
		confirmed_enemies = run_data.enemies
		confirmed_bots = run_data.bots
		confirmed_bosses = run_data.bosses
		total_moved += run_data.moved
		_expect(run_data.enemies >= 35, "Physics run enemy count >= 35 (got %d)" % run_data.enemies)
		_expect(run_data.bosses == 2, "Physics run boss count == 2 (got %d)" % run_data.bosses)
		_expect(run_data.bots == 5, "Physics run bot count == 5 (got %d)" % run_data.bots)
		_expect(run_data.moved > 0, "Physics run observed moving entities (got %d)" % run_data.moved)

	await _sample_scene_switch_pair()
	var switch_samples: Array[float] = []
	var to_sky_samples: Array[float] = []
	var to_dungeon_samples: Array[float] = []
	for _i in range(RUNS):
		var pair := await _sample_scene_switch_pair()
		switch_samples.append(pair.total_ms)
		to_sky_samples.append(pair.to_sky_ms)
		to_dungeon_samples.append(pair.to_dungeon_ms)

	await _sample_village_switch_pair()
	var village_samples: Array[float] = []
	var warrior_samples: Array[float] = []
	var mage_samples: Array[float] = []
	for _i in range(RUNS):
		var pair := await _sample_village_switch_pair()
		village_samples.append(pair.total_ms)
		warrior_samples.append(pair.warrior_ms)
		mage_samples.append(pair.mage_ms)

	var step_stats := _summarize(physics_samples)
	var switch_stats := _summarize(switch_samples)
	switch_stats["to_sky_median"] = _summarize(to_sky_samples).median
	switch_stats["to_dungeon_median"] = _summarize(to_dungeon_samples).median
	var village_stats := _summarize(village_samples)
	village_stats["warrior_median"] = _summarize(warrior_samples).median
	village_stats["mage_median"] = _summarize(mage_samples).median

	var result := {
		"godot_version": Engine.get_version_info().string,
		"runs": RUNS,
		"errors": errors,
		"work_confirmed": {
			"dungeon_enemies": confirmed_enemies,
			"dungeon_bots": confirmed_bots,
			"dungeon_bosses": confirmed_bosses,
			"moved_entities": total_moved,
		},
		"metrics": {
			"dungeon_physics_step_ms": step_stats,
			"scene_switch_ms": switch_stats,
			"village_switch_ms": village_stats,
		},
	}

	if is_instance_valid(game):
		game.free()
	Saves.delete_save()

	print("BENCH_BASELINE_JSON " + JSON.stringify(result))
	print("BENCH_BASELINE errors=%d step_p50=%.3fms switch_p50=%.3fms village_p50=%.3fms" % [
		errors,
		step_stats.median,
		switch_stats.median,
		village_stats.median,
	])
	quit(0 if errors == 0 else 1)

func _open_game() -> void:
	game = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	root.add_child(game)
	world = game.get_node("World")

func _expect(ok: bool, message: String) -> void:
	if not ok:
		errors += 1
		printerr("[FAIL] ", message)

func _snapshot_entity_positions() -> Dictionary:
	var positions := {}
	for container: Node in [world.enemy_container, world.boss_container, world.bot_container]:
		for node in container.get_children():
			if node is Node2D:
				positions[node.get_instance_id()] = (node as Node2D).global_position
	return positions

func _count_moved_entities(before: Dictionary) -> int:
	var moved := 0
	for container: Node in [world.enemy_container, world.boss_container, world.bot_container]:
		for node in container.get_children():
			if node is Node2D:
				var id := node.get_instance_id()
				if before.has(id) and (node as Node2D).global_position.distance_squared_to(before[id]) > 0.0001:
					moved += 1
	return moved

func _sample_dungeon_physics_run() -> Dictionary:
	var before := _snapshot_entity_positions()
	var sum_ms := 0.0
	for _frame in range(PHYSICS_FRAMES_PER_RUN):
		await physics_frame
		sum_ms += Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS) * 1000.0
	return {
		"mean_ms": sum_ms / float(PHYSICS_FRAMES_PER_RUN),
		"enemies": world.enemy_container.get_child_count(),
		"bots": world.bot_container.get_child_count(),
		"bosses": world.boss_container.get_child_count(),
		"moved": _count_moved_entities(before),
	}

func _sample_scene_switch_pair() -> Dictionary:
	var t0 := Time.get_ticks_usec()
	game.switch_scene("sky_city")
	var to_sky_ms := float(Time.get_ticks_usec() - t0) / 1000.0
	_expect(world.current_scene == "sky_city" and world.enemy_container.get_child_count() > 0 and world.boss_container.get_child_count() == 0,
		"Sky City has training monsters (scene=%s enemies=%d bosses=%d)" % [world.current_scene, world.enemy_container.get_child_count(), world.boss_container.get_child_count()])
	await process_frame

	var t1 := Time.get_ticks_usec()
	game.switch_scene("dungeon")
	var to_dungeon_ms := float(Time.get_ticks_usec() - t1) / 1000.0
	_expect(world.current_scene == "dungeon" and world.enemy_container.get_child_count() > 0,
		"Switch to dungeon populated scene (scene=%s enemies=%d)" % [world.current_scene, world.enemy_container.get_child_count()])
	await process_frame

	return {
		"to_sky_ms": to_sky_ms,
		"to_dungeon_ms": to_dungeon_ms,
		"total_ms": to_sky_ms + to_dungeon_ms,
	}

func _sample_village_switch_pair() -> Dictionary:
	var t0 := Time.get_ticks_usec()
	game.switch_scene("village_warrior")
	var warrior_ms := float(Time.get_ticks_usec() - t0) / 1000.0
	_expect(world.current_scene == "village_warrior" and world.floor_layer.get_used_cells().size() > 0,
		"Village switch updated to village_warrior (scene=%s)" % world.current_scene)
	await process_frame

	var t1 := Time.get_ticks_usec()
	game.switch_scene("village_mage")
	var mage_ms := float(Time.get_ticks_usec() - t1) / 1000.0
	_expect(world.current_scene == "village_mage" and world.floor_layer.get_used_cells().size() > 0,
		"Village switch updated to village_mage (scene=%s)" % world.current_scene)
	await process_frame

	return {
		"warrior_ms": warrior_ms,
		"mage_ms": mage_ms,
		"total_ms": warrior_ms + mage_ms,
	}

func _summarize(samples: Array[float]) -> Dictionary:
	var rounded: Array[float] = []
	for value in samples:
		rounded.append(snappedf(value, 0.001))
	var ordered := rounded.duplicate()
	ordered.sort()
	var n := ordered.size()
	var median := 0.0
	if n > 0:
		median = ordered[n / 2] if n % 2 == 1 else snappedf((ordered[n / 2 - 1] + ordered[n / 2]) * 0.5, 0.001)
	return {
		"median": median,
		"min": ordered[0] if n > 0 else 0.0,
		"max": ordered[n - 1] if n > 0 else 0.0,
		"samples": rounded,
	}
