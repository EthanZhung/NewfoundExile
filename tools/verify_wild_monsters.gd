extends SceneTree

## WILD-MON-01: wild monsters and bosses. Data, level and rarity formulas, spawn rules in the dungeon,
## and live fights in a real scene: wind-up and dodge, ranged shots, knockback, freeze, loot, corpse,
## and the timing, area and clean-up of the three boss ultimates.

const EnemyDataScript = preload("res://scripts/enemies/enemy_data.gd")
const EnemyStatus = preload("res://scripts/skills/enemy_skill_status.gd")
const Saves = preload("res://scripts/save_manager.gd")
const STEP := 1.0 / 60.0

## Stands somewhere and counts the hits it takes.
class HitCounter extends Node2D:
	var hp := 100
	var level := 40
	var hits := 0
	func take_combat_hit(_stats: Dictionary, _mult: float, _push: Vector2, _source: Node = null) -> void:
		hits += 1

# Loaded at run time: these scripts use autoloads, which do not exist yet when this file compiles.
var WildSpawner: GDScript
var WildEnemyScript: GDScript
var WildBossScript: GDScript
var game: Node2D
var world: Node2D
var player: CharacterBody2D
var home := Vector2.ZERO
var _checks := 0
var _failures := 0

func _initialize() -> void:
	_run.call_deferred()
	create_timer(240.0).timeout.connect(func() -> void:
		printerr("[FAIL] verify_wild_monsters timed out")
		quit(1))

func _check(ok: bool, context: String) -> void:
	_checks += 1
	if ok:
		print("  ok  %s" % context)
	else:
		_failures += 1
		printerr("[FAIL] %s" % context)

func _run() -> void:
	var stamp := Time.get_ticks_usec()
	Saves.save_path = "user://verify_wild_%d.json" % stamp
	Saves.account_path = "user://verify_wild_account_%d.json" % stamp
	game = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	root.add_child(game)
	world = game.get_node("World")
	player = game.get_node("Player")
	await process_frame
	await physics_frame
	WildSpawner = load("res://scripts/enemies/wild_spawner.gd")
	WildEnemyScript = load("res://scripts/enemies/wild_enemy.gd")
	WildBossScript = load("res://scripts/enemies/wild_boss.gd")
	_test_data()
	_test_formulas()
	await _test_spawning()
	await _enter_arena()
	await _test_melee()
	await _test_ranged()
	await _test_walk_frames()
	await _test_frame_groups()
	await _test_control_and_knockback()
	await _test_death()
	await _test_gorilla()
	await _test_bear()
	await _test_samurai()
	await _test_bandit()
	await _test_titan()
	await _test_every_species()
	game.free()
	Saves.delete_save()
	Saves.delete_account_save()
	print("VERIFY_WILD_MONSTERS %d checks, %d failures" % [_checks, _failures])
	quit(0 if _failures == 0 else 1)

# --- Data ----------------------------------------------------------------------------------------

func _test_data() -> void:
	var gc := root.get_node("GameConfig")
	_check(not gc.is_using_fallback("enemies"), "enemies_config.json loads and validates")
	_check(EnemyDataScript.monsters().size() == 11 and EnemyDataScript.bosses().size() == 6, "11 monsters and 6 bosses are defined")
	var names := {}
	for region: Dictionary in gc.get_section("world")["regions"]:
		for n: String in region["normal_monsters"]:
			names[n] = region["id"]
	var bad: Array[String] = []
	for id: String in EnemyDataScript.monsters():
		var def := EnemyDataScript.definition(id)
		if names.get(def["name"], "") != def["region"]:
			bad.append(id + " name/region")
	for id: String in EnemyDataScript.bosses():
		if EnemyDataScript.boss_spec(id).is_empty():
			bad.append(id + " spec")
	for id: String in EnemyDataScript.monsters().keys() + EnemyDataScript.bosses().keys():
		var clip := EnemyDataScript.clip(id)
		var tex := EnemyDataScript.sheet(id)
		if clip.is_empty() or tex == null or tex.get_size() != Vector2(clip["cell"][0] * clip["cols"], clip["cell"][1] * clip["rows"]):
			bad.append(id + " sheet")
	_check(bad.is_empty(), "names match the world plan and every sheet matches its grid %s" % str(bad))
	var broken: Dictionary = gc.get_section("enemies").duplicate(true)
	broken["monsters"]["moving_statue"]["hp_mult"] = -1
	broken["encounters"]["dungeon"]["bosses"].append("nobody")
	_check(gc._validate_enemies(broken).size() == 2, "a negative value and an unknown boss are both rejected")

func _test_formulas() -> void:
	_check(EnemyDataScript.compute_hp("masked_swordsman", 10) == roundi(38.0 * 2.35 * pow(1.03, 10)), "monster HP follows the spec formula")
	_check(EnemyDataScript.compute_hp("boss_gorilla", 46) == roundi(680.0 * 7.75 * pow(1.03, 46)), "boss HP follows the spec formula")
	var base := EnemyDataScript.compute_hp("masked_swordsman", 60)
	_check(absi(EnemyDataScript.compute_hp("masked_swordsman", 60, "magic") - roundi(base * 1.2)) <= 1 \
		and absi(EnemyDataScript.compute_hp("masked_swordsman", 60, "rare") - roundi(base * 1.4)) <= 1, "blue is 1.2x and yellow is 1.4x")
	var counts := {"normal": 0, "magic": 0, "rare": 0}
	for i in range(4000):
		counts[EnemyDataScript.roll_rarity()] += 1
	_check(counts["normal"] > 3050 and counts["magic"] > 520 and counts["rare"] > 90 and counts["rare"] < 260, "rarity rolls follow the weights %s" % str(counts))

func _wild_count() -> int:
	return world.enemy_container.get_children().filter(func(e: Node) -> bool: return e.get_script() == WildEnemyScript).size()

func _test_spawning() -> void:
	player.level = 9
	game.switch_scene("dungeon")
	_check(_wild_count() == 0 and world.boss_container.get_child_count() == 2, "below Lv.10 the dungeon keeps only its two slime kings")
	game.switch_scene("village_warrior")
	player.level = 40
	game.switch_scene("dungeon")
	var wild := _wild_count()
	var total: int = world.enemy_container.get_child_count()
	_check(wild >= 4 and wild <= 24 and total == 52, "from Lv.10 wild monsters share the deep area (%d of %d)" % [wild, total])
	var levels_ok := true
	for e: Node in world.enemy_container.get_children():
		if e.get_script() == WildEnemyScript:
			levels_ok = levels_ok and absi(int(e.level) - 40) <= 1
	_check(levels_ok, "wild monsters spawn at the player's level")
	var bosses: Array = world.boss_container.get_children()
	_check(bosses.size() == 3 and bosses[2].get_script() == WildBossScript, "one wild boss joins the two slime kings")
	var gap: float = minf((bosses[0] as Node2D).global_position.distance_to((bosses[2] as Node2D).global_position),
		(bosses[1] as Node2D).global_position.distance_to((bosses[2] as Node2D).global_position))
	_check(gap >= 15.0 * 32.0, "the wild boss stays far from both slime kings (%.0f px)" % gap)
	var wb: CharacterBody2D = bosses[2]
	_check(not wb.test_move(wb.global_transform, Vector2.ZERO), "the wild boss does not spawn inside a wall")
	player.global_position = wb.global_position + Vector2(150, 0)
	_check(game.get_node("HUD")._find_active_boss() == wb, "the boss bar shows the nearest boss")
	world.enemy_container.get_child(0).free()
	game._replenish_enemies()
	_check(world.enemy_container.get_child_count() == 52, "monsters are replenished to 52")
	await physics_frame

# --- Live fights ---------------------------------------------------------------------------------

func _enter_arena() -> void:
	game.switch_scene("village_warrior")
	await physics_frame
	home = _open_spot()
	player.set_physics_process(false)
	_reset_player()

## Centre of the largest open square of the village, so fights do not touch walls.
func _open_spot() -> Vector2:
	var best := Vector2i.ZERO
	var best_r := -1
	for cell: Vector2i in world.get_open_spawn_cells(0.0, 24.0):
		var r := 0
		while r < 9 and _ring_open(cell, r + 1):
			r += 1
		if r > best_r:
			best_r = r
			best = cell
	_check(best_r >= 3, "the arena has an open square (radius %d tiles)" % best_r)
	return world.tile_to_world(best)

func _ring_open(c: Vector2i, r: int) -> bool:
	for y in range(-r, r + 1):
		for x in range(-r, r + 1):
			if maxi(absi(x), absi(y)) == r:
				var cell := c + Vector2i(x, y)
				if not world.floor_layer.get_used_rect().has_point(cell) or world.floor_layer.get_cell_source_id(cell) == -1 \
						or world.has_wall(cell) or world.has_barrier(cell) or world.placed_props.has(cell):
					return false
	return true

func _reset_player() -> void:
	player.level = 40
	player.recalculate_stats()
	player.max_hp = 1000000
	player.hp = 1000000
	player._is_dead = false
	player._invuln_timer = 0.0
	player.base_shield.drain() # SHIELD-001: these checks measure monster damage on HP
	player._knock_vel = Vector2.ZERO
	player.enemy_slow_timer = 0.0
	player.global_position = home

func _clear() -> void:
	for group: String in ["enemies", "projectiles", "enemy_corpses"]:
		for n in get_nodes_in_group(group):
			n.free()
	world._clear_container(world.loot_container) # picked-up gear would recalculate the test HP
	_reset_player()

func _monster(id: String, offset: Vector2, rarity: String = "normal") -> CharacterBody2D:
	var e: CharacterBody2D = WildSpawner.spawn_monster(world, id, 40, rarity, home + offset)
	e.set_physics_process(false)
	return e

func _boss(id: String, offset: Vector2) -> CharacterBody2D:
	var b: CharacterBody2D = WildSpawner.spawn_boss(world, id, 40, home + offset)
	b.set_physics_process(false)
	return b

## Runs the enemy for `sec` of game time, one physics step at a time.
func _simulate(e: CharacterBody2D, sec: float) -> void:
	for i in range(roundi(sec / STEP)):
		if not is_instance_valid(e) or e.is_queued_for_deletion():
			return
		await physics_frame
		if is_instance_valid(e) and not e.is_queued_for_deletion():
			e._physics_process(STEP)

func _hits(before: int) -> bool:
	return player.hp < before

func _force_hit_stats(e: CharacterBody2D) -> void:
	e._base_combat_stats["hit"] = 100000000

func _hit_counter(at: Vector2) -> HitCounter:
	var c := HitCounter.new()
	c.add_to_group("player_summons")
	world.add_child(c)
	c.global_position = at
	return c

func _test_melee() -> void:
	_clear()
	var e := _monster("masked_swordsman", Vector2(40, 0))
	_force_hit_stats(e)
	await _simulate(e, 0.3)
	_check(e._attack_time >= 0.0 and player.hp == 1000000, "a melee attack winds up before it hurts")
	await _simulate(e, 0.12)
	_check(_hits(1000000) and e._attack_frame() == 2, "the hit lands on the strike pose")
	_clear()
	e = _monster("masked_swordsman", Vector2(40, 0))
	_force_hit_stats(e)
	await _simulate(e, 0.2)
	player.global_position = home + Vector2(-90, 0)
	await _simulate(e, 0.25)
	_check(not _hits(1000000), "stepping away during the wind-up avoids the hit")
	_clear()
	e = _monster("masked_swordsman", Vector2(150, 0))
	await _simulate(e, 0.8)
	_check(e.global_position.x < home.x + 100.0 and e._facing_x < 0.0 and e._sprite.scale.x < 0.0, "it walks to the player and faces left")

func _test_ranged() -> void:
	_clear()
	var e := _monster("rogue_robot", Vector2(120, 0))
	_force_hit_stats(e)
	await _simulate(e, 0.6)
	var shots := get_nodes_in_group("projectiles")
	_check(shots.size() == 1 and not _hits(1000000), "a ranged monster fires a visible shot")
	_check(e.global_position.distance_to(home) > 100.0, "it keeps its distance")
	if shots.is_empty():
		_clear()
		return
	_check(shots[0].target_spot().distance_to(home) < 1.0 and _telegraphs(e) == 1, "its rocket is meant for the player's spot, which is marked")
	for i in range(110):
		await physics_frame
	_check(_hits(1000000) and get_nodes_in_group("projectiles").is_empty() and _telegraphs(e) == 0, "the rocket explodes once and disappears")
	_clear()
	e = _monster("rogue_robot", Vector2(120, 0))
	_force_hit_stats(e)
	await _simulate(e, 0.6)
	player.global_position = home + Vector2(0, 60)
	for i in range(110):
		await physics_frame
	_check(not _hits(1000000), "walking away from the marked spot avoids the rocket")
	_clear()
	e = _monster("rogue_robot", Vector2(120, 0))
	_force_hit_stats(e)
	await _simulate(e, 0.6)
	e._die(null)
	for i in range(110):
		await physics_frame
	_check(not _hits(1000000) and get_nodes_in_group("projectiles").is_empty(), "a rocket whose robot fell only leaves the picture of a blast")
	_clear()
	var wall := StaticBody2D.new()
	wall.collision_layer = 1
	var box := CollisionShape2D.new()
	box.shape = RectangleShape2D.new()
	box.shape.size = Vector2(6, 120)
	wall.add_child(box)
	wall.position = home + Vector2(18, 0)
	world.add_child(wall)
	e = _monster("rogue_robot", Vector2(120, 0))
	_force_hit_stats(e)
	await physics_frame
	await physics_frame
	e._shoot(home - e.global_position)
	shots = get_nodes_in_group("projectiles")
	var stopped: Vector2 = shots[0].target_spot() if not shots.is_empty() else Vector2.ZERO
	for i in range(110):
		await physics_frame
	_check(stopped.x > home.x + 20.0 and not _hits(1000000), "a wall stops the rocket and shelters whoever stands behind it")
	wall.free()
	_clear()
	e = _monster("rogue_robot", Vector2(120, 0))
	var counters: Array[HitCounter] = [_hit_counter(home), _hit_counter(home + Vector2(0, 20)), _hit_counter(home + Vector2(0, 45))]
	e._shoot(home - e.global_position)
	for i in range(110):
		await physics_frame
	_check(counters.map(func(c: HitCounter) -> int: return c.hits) == [1, 1, 0], "one rocket hits everyone in its circle exactly once")
	for fall: String in ["_die", "vanish"]:
		_clear()
		e = _monster("rogue_robot", Vector2(120, 0)) if fall == "_die" else _called_robot(Vector2(120, 0))
		e._shoot(home - e.global_position)
		shots = get_nodes_in_group("projectiles")
		_check(shots.size() == 1, "it fires (%s)" % fall)
		counters[0].hits = 0
		if fall == "_die":
			e._die(null)
		else:
			e.vanish()
		for shot in shots:
			shot._gone = 9999.0
			shot._physics_process(STEP)
		_check(counters[0].hits == 0, "a rocket landing in the frame its robot falls hurts nobody (%s)" % fall)
	_clear()
	e = _monster("rogue_robot", Vector2(120, 0))
	e._shoot(Vector2(-320, 0))
	shots = get_nodes_in_group("projectiles")
	_check(shots.size() == 1 and shots[0].target_spot().distance_to(e.global_position + Vector2(-320, 0)) < 1.0, "it flies to where the target stood, also when that is far")
	for c in counters:
		c.free()
	_clear()

## The bear's walk strip has its own speed: all ten frames are shown, no hop.
func _test_walk_frames() -> void:
	for id: String in ["boss_corrupted_bear"]:
		_clear()
		var e := _boss(id, Vector2.ZERO) if id.begins_with("boss") else _monster(id, Vector2.ZERO)
		var move: Dictionary = e._clip["anims"]["move"]
		_check(int(move["frames"]) == 10 and float(move.get("fps", 0)) == 10.0, "%s has ten walk frames at 10 fps" % id)
		var row := int(move["row"]) * int(e._clip["cols"])
		var seen := {}
		var level := true
		e.set_physics_process(false)
		e._attack_time = -1.0
		e._hit_pose = 0.0
		e.velocity = Vector2(50, 0)
		e._anim_time = 0.0
		for i in range(60):
			e._animate(1.0 / 60.0)
			seen[e._sprite.frame - row] = true
			level = level and is_equal_approx(e._sprite.position.y, e._feet) and is_zero_approx(e._sprite.rotation)
		seen.erase(-row)
		_check(seen.size() == 10 and seen.has(0) and seen.has(9) and level, "%s walks through all frames without hopping" % id)
		e.velocity = Vector2.ZERO
		e._animate(0.0)
		_check(e._sprite.frame < row, "%s stands still in its idle picture" % id)
	_clear()

## Nine monsters with full sprite sheets: every group plays with the times of the delivery notes,
## and the hit lands exactly on the strike pose (the third attack frame).
func _test_frame_groups() -> void:
	var attacks := {"rogue_robot": [250, 250, 80, 180], "masked_assassin": [150, 150, 80, 160]}
	# frames and ms per frame of [idle, walk]; the others have 30 of 100 ms
	var loops := {"corrupted_deer": [[24, 100], [16, 60]], "corrupted_cub": [[20, 100], [23, 45]]}
	for id: String in ["rogue_robot", "masked_assassin", "smiling_monkey", "fierce_monkey", "wild_spellbook", "angry_sprite", "apprentice_skeleton",
			"corrupted_deer", "corrupted_cub"]:
		var rounds: Array = []
		for round: Array in loops.get(id, [[30, 100], [30, 100]]):
			var times := []
			times.resize(int(round[0]))
			times.fill(int(round[1]))
			rounds.append(times)
		_clear()
		var e := _monster(id, Vector2.ZERO)
		var groups: Dictionary = e._clip["anims"]
		_check(int(groups["attack"]["frames"]) == 4 and e._has_anim("die"), "%s attack and death groups" % id)
		_check(_play(e, "idle", func(_t: float) -> void: pass) == rounds[0], "%s idle at 10 fps" % id)
		e.velocity = Vector2(e.move_speed, 0)
		_check(_play(e, "move", func(_t: float) -> void: pass) == rounds[1], "%s walk at full speed" % id)
		e.velocity *= 0.5
		_check(_play(e, "move", func(_t: float) -> void: pass) == rounds[1].map(func(v: int) -> int: return v * 2), "%s takes slower steps at half speed" % id)
		e.velocity = Vector2.ZERO
		if not attacks.has(id):
			var moments := [0.0, e._windup * 0.75, e._windup, e._windup + e._recover * 0.9]
			for index in range(moments.size()):
				e._attack_time = moments[index]
				e._animate(0.0)
				_check(e._sprite.frame_coords == Vector2i(index, int(groups["attack"]["row"])), "%s attack %d" % [id, index])
			e._attack_time = -1.0
			for index in range(3):
				e._hit_pose = e._hit_pose_sec() * (1.0 - (index + 0.5) / 3.0)
				e._animate(0.0)
				_check(e._sprite.frame_coords == Vector2i(index, int(groups["hit"]["row"])), "%s hit reaction %d" % [id, index])
			# Six frames: the fall, the burst of energy, the still body.
			e.take_damage(e.max_hp * 10, Vector2.ZERO, false, player)
			var body: Sprite2D = get_nodes_in_group("enemy_corpses")[0]
			var fall := int(groups["die"]["row"])
			_check(int(groups["die"]["frames"]) == 6 and body.frame_coords == Vector2i(0, fall), "%s starts its fall" % id)
			await create_timer(0.95).timeout
			_check(is_instance_valid(body) and body.frame_coords == Vector2i(5, fall), "%s ends lying down" % id)
			continue
		var expected := {"attack": attacks[id], "hit": [50, 80, 110, 120], "die": [90, 110, 120, 550]}
		for anim: String in expected:
			var clip: Dictionary = groups[anim]
			_check(int(clip["frames"]) == 4 and clip["ms"].map(func(v: float) -> int: return int(v)) == expected[anim], "%s keeps %s timing" % [id, anim])
		_check(is_equal_approx(e._windup, (attacks[id][0] + attacks[id][1]) / 1000.0), "%s strikes when the third attack frame starts" % id)
		_check(_play(e, "attack", func(t: float) -> void: e._attack_time = t) == attacks[id], "%s plays the attack group in time" % id)
		e._attack_time = -1.0
		e.take_damage(1, Vector2.ZERO, false, player)
		var flinch: float = e._hit_pose
		_check(_play(e, "hit", func(t: float) -> void: e._hit_pose = maxf(0.0001, flinch - t)) == [50, 80, 110, 120], "%s plays the hit group in time" % id)
		# In a real fight the damage (or the shot) comes in the very step that shows the strike pose.
		_clear()
		e = _monster(id, Vector2(36, 0))
		_force_hit_stats(e)
		var struck := -1
		for i in range(90):
			await physics_frame
			e._physics_process(STEP)
			if e._attack_landed:
				struck = e._sprite.frame - int(e._clip["anims"]["attack"]["row"]) * int(e._clip["cols"])
				break
		_check(struck == 2 and (_hits(1000000) or e.is_ranged()), "%s hits on the strike pose in a fight" % id)
		e.take_damage(e.max_hp * 10, Vector2.ZERO, false, player)
		var corpse: Sprite2D = get_nodes_in_group("enemy_corpses")[0]
		var die_row := corpse.frame / corpse.hframes
		_check(corpse.frame % corpse.hframes == 0 and die_row == int(e._clip["anims"]["die"]["row"]), "%s starts its fall" % id)
		await create_timer(0.6).timeout
		_check(is_instance_valid(corpse) and corpse.frame == die_row * corpse.hframes + 3, "%s ends lying down" % id)
	_clear()

## Runs one round of a group in 5 ms steps and returns how many ms each frame was shown.
func _play(e: CharacterBody2D, anim: String, set_time: Callable) -> Array:
	var row := int(e._clip["anims"][anim]["row"])
	var shown := []
	shown.resize(int(e._clip["anims"][anim]["frames"]))
	shown.fill(0)
	e._anim_time = -0.0025
	e._walk_time = -0.0025 * e.velocity.length() / e.move_speed
	var total := 0
	for v: float in e._clip["anims"][anim]["ms"]:
		total += int(v)
	if anim == "move":
		total = roundi(total * e.move_speed / e.velocity.length())
	for i in range(total / 5):
		set_time.call(i * 0.005 + 0.0025)
		e._animate(0.005)
		if e._sprite.frame / e._sprite.hframes == row:
			shown[e._sprite.frame % e._sprite.hframes] += 5
	return shown

func _test_control_and_knockback() -> void:
	_clear()
	var e := _monster("moving_statue", Vector2(60, 0))
	e.take_damage(1, Vector2(300, 0), false, player)
	var x0 := e.global_position.x
	await _simulate(e, 0.2)
	_check(e.global_position.x > x0 + 15.0, "knockback pushes monsters (%.0f px)" % (e.global_position.x - x0))
	e.global_position = home + Vector2(40, 0)
	await _simulate(e, 0.1)
	EnemyStatus.get_or_create(e).add_freeze(5.0)
	await _simulate(e, 0.8)
	_check(not _hits(1000000) and e.velocity == Vector2.ZERO, "a frozen monster neither moves nor attacks")

func _test_death() -> void:
	_clear()
	world._clear_container(world.loot_container)
	var e := _monster("blade_statue", Vector2(50, 0), "rare")
	_check(is_equal_approx(e._scale, 0.84 * 1.4) and (e.get_node("Title") as Label).get_theme_color("font_color").is_equal_approx(Color("#F2C84B")), "a yellow monster is 1.4x larger with a yellow name")
	player.exp = 0
	var got := [0]
	var lv0: int = player.level
	e.take_damage(e.max_hp, Vector2.ZERO, false, player)
	got[0] = player.exp
	await process_frame
	_check(not is_instance_valid(e) and get_nodes_in_group("enemies").is_empty(), "a dead monster stops being an enemy at once")
	_check(got[0] > 0 or player.level > lv0, "the kill gives EXP")
	_check(world.loot_container.get_child_count() >= 1, "the kill drops loot")
	_check(get_nodes_in_group("enemy_corpses").size() == 1, "its fall animation stays behind")
	await create_timer(2.2).timeout
	_check(get_nodes_in_group("enemy_corpses").is_empty(), "the body fades away")

func _telegraphs(b: Node) -> int:
	return b.get_children().filter(func(c: Node) -> bool: return c is TelegraphOverlay and not c.is_queued_for_deletion()).size()

func _cast(b: CharacterBody2D) -> void:
	b._atk_cd = 99.0
	b._ult_cd = 0.0
	await _simulate(b, STEP)

func _test_gorilla() -> void:
	_clear()
	var b := _boss("boss_gorilla", Vector2(100, 0))
	_force_hit_stats(b)
	await _cast(b)
	_check(b.is_casting() and _telegraphs(b) == 1 and is_equal_approx(b.ultimate_radius(), 180.0), "震盪大地 shows a 180 px circle")
	var at := b.global_position
	b.take_damage(1, Vector2(500, 0), false, player)
	await _simulate(b, 2.85)
	_check(not _hits(1000000) and b.global_position.distance_to(at) < 1.0, "it charges 3 s in place and cannot be pushed off its circle")
	await _simulate(b, 0.2)
	var loss: int = 1000000 - player.hp
	_check(loss > 0 and _telegraphs(b) == 0, "the slam hurts and the circle is gone (%d damage)" % loss)
	_check(b._ult_cd > 16.5 and b._ult_cd < 20.0, "its cooldown is 20 s from the start of the cast")
	_clear()
	b = _boss("boss_gorilla", Vector2(100, 0))
	_force_hit_stats(b)
	await _cast(b)
	player.global_position = b.global_position + Vector2(-200, 0)
	await _simulate(b, 3.1)
	_check(not _hits(1000000), "leaving the circle avoids the slam")
	_clear()
	b = _boss("boss_gorilla", Vector2(100, 0))
	await _cast(b)
	EnemyStatus.get_or_create(b).add_freeze(1.0)
	await _simulate(b, 0.1)
	_check(not b.is_casting() and _telegraphs(b) == 0, "freezing the boss cancels the cast and the circle")
	_clear()
	b = _boss("boss_gorilla", Vector2(100, 0))
	await _cast(b)
	var names: Array[String] = []
	b.boss_defeated.connect(func(n: String) -> void: names.append(n))
	b.take_damage(b.max_hp, Vector2.ZERO, false, player)
	await process_frame
	var left := root.find_children("*", "TelegraphOverlay", true, false).size()
	_check(names == ["巨大肌肉黑猩猩"] and left == 0, "a boss killed while casting leaves no circle")

func _test_bear() -> void:
	_clear()
	var b := _boss("boss_corrupted_bear", Vector2(60, 0))
	_force_hit_stats(b)
	await _cast(b)
	await _simulate(b, 2.1)
	_check(player.enemy_slow_timer > 4.5 and is_equal_approx(player.enemy_slow_ratio, 0.5) and 1000000 - player.hp == 500000, "狂暴威嚇 slows by 50%% for 5 s and costs half of the maximum HP (timer %.2f, ratio %.2f, hp loss %d)" % [player.enemy_slow_timer, player.enemy_slow_ratio, 1000000 - player.hp])
	_check(b.is_enraged, "the bear enters its frenzy")
	b._atk_cd = 0.0
	await _simulate(b, 0.6)
	var swings := 0
	for i in range(18):
		var before: float = b._atk_cd
		await _simulate(b, 0.1)
		if b._atk_cd > before:
			swings += 1
	_check(swings >= 3, "it attacks about every 0.5 s (%d swings in 1.8 s)" % swings)
	await _simulate(b, 1.6)
	_check(not b.is_enraged, "the frenzy ends")
	player.set_physics_process(true)
	for i in range(320):
		await physics_frame
	player.set_physics_process(false)
	_check(player.enemy_slow_timer <= 0.0, "the slow wears off")

func _test_samurai() -> void:
	_clear()
	var b := _boss("boss_cursed_samurai", Vector2(130, 0))
	_force_hit_stats(b)
	await _cast(b)
	var locked: Vector2 = b._ult_center
	_check(locked.distance_to(home) < 1.0 and _telegraphs(b) == 1, "居合瞬身斬 locks the player's spot")
	player.global_position = home + Vector2(0, 125)
	await _simulate(b, 2.1)
	_check(not _hits(1000000) and b._ult_center == locked, "it does not follow: leaving the spot avoids it")
	_check(b.global_position.distance_to(locked) < 30.0, "it appears at the locked spot (%.0f px away)" % b.global_position.distance_to(locked))
	_clear()
	b = _boss("boss_cursed_samurai", Vector2(130, 0))
	_force_hit_stats(b)
	await _cast(b)
	await _simulate(b, 2.1)
	_check(_hits(1000000), "standing still gets hit")

## 狂風陀螺斬: roar 2 s, four hits in 4 s of spinning, then 3 s of weakness.
func _test_bandit() -> void:
	_clear()
	var b := _boss("boss_bandit_chief", Vector2(60, 0))
	_force_hit_stats(b)
	var attack: int = b.contact_dmg
	var speed: float = b.move_speed
	var defense: int = b.get_combat_stats()["defense"]
	await _cast(b)
	_check(b.is_casting() and not b.is_spinning() and _telegraphs(b) == 1, "狂風陀螺斬 starts with a roar and a warning circle")
	_check(b.contact_dmg == roundi(attack * 1.3) and is_equal_approx(b.move_speed, speed * 0.7), "the roar gives attack +30 %% and speed -30 %%")
	await _simulate(b, 1.85)
	_check(not _hits(1000000), "the roar itself does not hurt")
	await _simulate(b, 0.3)
	_check(b.is_spinning(), "he spins 2 s after the roar")
	var hits := 0
	var hp: int = player.hp
	for i in range(41):
		# The player does not run here, so the 0.72 s of safety after a hit have to be ended by hand.
		player._invuln_timer = 0.0
		_force_hit_stats(b)
		await _simulate(b, 0.1)
		if player.hp < hp:
			hits += 1
		hp = player.hp
	_check(hits == 4, "the spin hits once a second for 4 s (%d hits)" % hits)
	_check(b.is_weak() and not b.is_casting() and _telegraphs(b) == 0, "then he is weak and the ring is gone")
	_check(b.get_combat_stats()["defense"] == roundi(defense * 0.7), "weak: defense -30 %%")
	var at := b.global_position
	await _simulate(b, 2.6)
	_check(b.is_weak() and b.global_position.distance_to(at) < 1.0, "he gasps on the spot")
	await _simulate(b, 0.6)
	_check(not b.is_weak() and b.contact_dmg == attack and is_equal_approx(b.move_speed, speed) \
		and b.get_combat_stats()["defense"] == defense, "after that he is back to normal")
	_clear()
	b = _boss("boss_bandit_chief", Vector2(60, 0))
	_force_hit_stats(b)
	await _cast(b)
	await _simulate(b, 2.2)
	player.global_position = b.global_position + Vector2(-400, 0)
	await _simulate(b, 1.0)
	_check(b.is_spinning() and not _hits(1000000), "running away from the spin avoids it")
	b.receive_shield_shockwave(Vector2.RIGHT, 0.0)
	_check(b.is_spinning() and _telegraphs(b) == 1, "a breaking shield does not stop the spin")
	EnemyStatus.get_or_create(b).add_freeze(1.0)
	await _simulate(b, 0.1)
	_check(not b.is_casting() and not b.is_weak() and _telegraphs(b) == 0, "freezing him ends the spin")
	_clear()

func _called_robot(offset: Vector2) -> CharacterBody2D:
	var b := _boss("boss_mech_titan", Vector2(200, 0))
	b._spots = [home + offset] as Array[Vector2]
	b._release_ultimate()
	b._to_launch = 0
	var d: CharacterBody2D = b.drones()[0]
	d.set_physics_process(false)
	return d

func _missiles() -> Array:
	return world.projectile_container.get_children().filter(func(n: Node) -> bool: return n.has_method("_land") and not n.is_queued_for_deletion())

## 機群與飛彈齊射: hatches open, five robots, ten missiles on their own circles, then steam.
func _test_titan() -> void:
	_clear()
	var b := _boss("boss_mech_titan", Vector2(150, 0))
	_force_hit_stats(b)
	b._atk_cd = 0.0
	await _simulate(b, 0.6)
	_check(world.projectile_container.get_child_count() == 1 and not _hits(1000000), "the basic attack is a rocket that has to fly")
	for i in range(110):
		await physics_frame
	_check(_hits(1000000) and world.projectile_container.get_child_count() == 0, "it explodes at the player's spot")
	_clear()
	b = _boss("boss_mech_titan", Vector2(150, 0))
	_force_hit_stats(b)
	await _cast(b)
	_check(b.is_casting() and b.drones().is_empty() and _telegraphs(b) == 5, "five markers show where the robots will come")
	await _simulate(b, 1.25)
	_check(b.drones().size() == 5 and b.is_launching(), "five robots come (%d) and the salvo starts" % b.drones().size())
	for d in b.drones():
		d.set_physics_process(false)
	b.receive_shield_shockwave(Vector2.RIGHT, 0.0)
	_check(b.is_launching(), "a breaking shield does not stop the salvo")
	var fired := {}
	var first: Vector2 = _missiles()[0].position if not _missiles().is_empty() else Vector2.INF
	_check(first.distance_to(player.global_position) < 1.0 and not _hits(1000000), "the first missile goes for the player's spot, with a warning")
	for i in range(30):
		await _simulate(b, 0.1)
		for m in _missiles():
			fired[m.get_instance_id()] = m.position.distance_to(home)
	_check(fired.size() == 10 and fired.values().max() < 171.0, "ten missiles near the player (%d)" % fired.size())
	_check(not b.is_launching() and b.is_weak(), "the salvo ends and he lets off steam, open to attack")
	for i in range(90):
		await physics_frame
	_check(_missiles().is_empty() and _hits(1000000), "they land and hurt")
	await _simulate(b, 3.5)
	_check(not b.is_weak(), "the weakness ends")
	b._ult_cd = 0.0
	b._atk_cd = 99.0
	for d in b.drones().slice(0, 1):
		d._die(null)
	await _simulate(b, 1.4)
	_check(b.drones().size() == 5, "the next cast only replaces the missing robot (%d)" % b.drones().size())
	EnemyStatus.get_or_create(b).add_freeze(1.0)
	await _simulate(b, 0.1)
	_check(not b.is_casting(), "freezing him ends the salvo")
	var exp_before: int = player.exp
	var robots: Array = b.drones().duplicate()
	for d in robots.slice(0, 1):
		d._die(player)
	_check(robots.size() == 5 and player.exp == exp_before, "a called robot gives no EXP")
	b.take_damage(b.hp + 1, Vector2.ZERO, false, player)
	for i in range(3):
		await physics_frame
	_check(robots.all(func(d: Variant) -> bool: return not is_instance_valid(d) or d.is_queued_for_deletion()) and _missiles().is_empty(), "robots and missiles go with him")
	_clear()
	b = _boss("boss_mech_titan", Vector2(150, 0))
	for i in range(4):
		var missile: Node2D = load("res://scripts/enemies/mech_missile.gd").new()
		missile.setup(b, home, 0.05 * (i + 1), 76.0, 1.0, 0.0)
		world.projectile_container.add_child(missile)
	for i in range(30):
		await physics_frame
	_check(player.hp == 1000000 - 4 * roundi(player.max_hp * 0.125), "each of four missiles takes an eighth of the maximum HP (%d)" % player.hp)
	_clear()

## Every monster runs its whole behaviour without script errors and can hurt the player.
func _test_every_species() -> void:
	for id: String in EnemyDataScript.monsters():
		_clear()
		var e := _monster(id, Vector2(30, 0))
		_force_hit_stats(e)
		for i in range(150):
			await physics_frame
			if not is_instance_valid(e):
				break
			e._physics_process(STEP)
			if _hits(1000000):
				break
		_check(_hits(1000000), "%s attacks" % id)
	_clear()
