extends SceneTree

## WILD-002B: the skeleton mage in its arena. Damage of the three skills, the crowd limit with the
## explosion of the oldest apprentices, and the clean-up on death and on leaving the map.

const Saves = preload("res://scripts/save_manager.gd")
const STEP := 1.0 / 60.0
const ARENA := "wild_starlight_boss"

var game: Node2D
var world: Node2D
var player: CharacterBody2D
var boss: CharacterBody2D
var _checks := 0
var _failures := 0

func _initialize() -> void:
	_run.call_deferred()
	create_timer(120.0).timeout.connect(func() -> void:
		printerr("[FAIL] verify_skeleton_mage timed out")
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
	Saves.save_path = "user://verify_mage_%d.json" % stamp
	Saves.account_path = "user://verify_mage_account_%d.json" % stamp
	game = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	root.add_child(game)
	world = game.get_node("World")
	player = game.get_node("Player")
	await process_frame
	await physics_frame
	_check(not root.get_node("GameConfig").is_using_fallback("enemies"), "enemies_config.json loads and validates")
	player.level = 100
	player.set_physics_process(false)
	for bot: Node in get_nodes_in_group("bots"):
		bot.queue_free()
	_enter()
	_check(boss != null and boss.boss_id == "boss_skeleton_mage" and boss.level == 75, "the mage waits in its arena")
	await _test_bolt_and_beam()
	await _test_summon()
	await _test_clean_up()
	game.free()
	Saves.delete_save()
	Saves.delete_account_save()
	print("VERIFY_SKELETON_MAGE %d checks, %d failures" % [_checks, _failures])
	quit(0 if _failures == 0 else 1)

func _enter() -> void:
	game._boss_back_at_ms.clear()
	game.switch_scene(ARENA)
	boss = world.boss_container.get_child(0) if world.boss_container.get_child_count() > 0 else null
	boss.set_physics_process(false)
	boss._base_combat_stats["hit"] = 100000000
	boss._base_combat_stats["crit_rate"] = 0.0
	_stand(Vector2(150, 0))

func _stand(offset: Vector2) -> void:
	player.global_position = boss.global_position + offset
	player.max_hp = 100000000
	player.hp = player.max_hp
	player._invuln_timer = 0.0
	player.base_shield.drain() # SHIELD-001: these checks measure monster damage on HP

func _simulate(sec: float) -> void:
	for i in range(roundi(sec / STEP)):
		await physics_frame
		boss._physics_process(STEP)

func _loss() -> int:
	return player.max_hp - player.hp

## Damage of one hit of `mult`, measured through the same formula (no crit, so at most +-1 off).
func _expected(mult: float) -> int:
	_stand(player.global_position - boss.global_position)
	boss.strike(player, mult, Vector2.ZERO)
	var out := _loss()
	_stand(player.global_position - boss.global_position)
	return out

func _idle_boss() -> void:
	boss._ult_cd = 99.0
	boss._beam_cd = 99.0
	boss._atk_cd = 99.0
	boss._weak_left = 0.0 # the weak time after an ultimate has its own test (verify_boss_fight.gd)
	boss._weak_pending = false

func _test_bolt_and_beam() -> void:
	var one := _expected(1.0)
	_idle_boss()
	boss._atk_cd = 0.0
	await _simulate(0.4)
	var shots := get_nodes_in_group("projectiles")
	_check(shots.size() == 1 and shots[0].muzzle.x > 30.0 and is_equal_approx(shots[0].global_position.y, boss.global_position.y), "the bolt is drawn at the palm but flies the old route")
	await _simulate(1.0)
	_check(_near(_loss(), one), "the bolt deals 1.0x (%d, expected %d)" % [_loss(), one])
	_check(is_equal_approx(boss._interval, 2.0), "one bolt every 2 s")
	_stand(Vector2(150, 0))
	_idle_boss()
	boss._beam_cd = 0.0
	await _simulate(0.9)
	_check(boss.is_casting() and boss._telegraph != null and boss._telegraph.line.length() > 150.0 and _loss() == 0, "the beam charges and shows its lane")
	await _simulate(0.2)
	_check(_near(_loss(), roundi(player.max_hp * 0.35)), "the beam costs 35 %% of the maximum HP (%d)" % _loss())
	await _simulate(0.5)
	_stand(Vector2(150, 0))
	_idle_boss()
	boss._beam_cd = 0.0
	await _simulate(0.5)
	_stand(Vector2(150, 60))
	await _simulate(1.0)
	_check(_loss() == 0, "stepping out of the lane avoids the beam")

func _near(a: int, b: int) -> bool:
	return absi(a - b) <= maxi(1, roundi(b * 0.01))

func _cast_summon() -> void:
	_idle_boss()
	boss._ult_cd = 0.0
	await _simulate(1.1)

func _test_summon() -> void:
	for i in range(3):
		await _cast_summon()
		_check(boss.apprentices().size() == 5 * (i + 1), "summon %d: %d apprentices" % [i + 1, boss.apprentices().size()])
		for a: Node in boss.apprentices():
			a.set_physics_process(false)
		await _simulate(0.7)
	var first: CharacterBody2D = boss.apprentices()[0]
	var stats: Dictionary = first.get_combat_stats()
	var own: Dictionary = boss.get_combat_stats()
	_check(first.max_hp == roundi(load("res://scripts/enemies/enemy_data.gd").compute_hp(boss.boss_id, boss.level) * 0.5) and stats["attack"] == roundi(own["attack"] * 0.5) and stats["defense"] == roundi(own["defense"] * 0.5), "apprentices have half of the mage's attack and defense and of its HP without the fight length factor")
	first.hp -= 1
	first._shoot(Vector2(50, 0))
	_check(get_nodes_in_group("projectiles").size() == 1, "apprentices shoot bolts")
	var oldest: Array = boss.apprentices().slice(0, 5)
	await _cast_summon()
	_check(oldest.all(func(a: Node) -> bool: return a.is_primed()) and world.enemy_container.get_child_count() == 15, "with 15 the oldest five flash first")
	player.global_position = first.global_position + Vector2(20, 0)
	player._invuln_timer = 0.0
	await _simulate(1.7)
	_check(is_instance_valid(first) and world.enemy_container.get_child_count() == 15, "they flash for 2 s")
	_stand(player.global_position - boss.global_position)
	for a: Node in oldest:
		a._base_combat_stats["hit"] = 100000000
	await _simulate(0.4)
	await process_frame
	_check(oldest.all(func(a: Variant) -> bool: return not is_instance_valid(a)) and _loss() > 0, "then they explode and hurt")
	_check(boss.apprentices().size() == 15 and world.enemy_container.get_child_count() == 15, "five new ones keep the limit of 15")

func _leftovers() -> Array:
	var all: Array = world.enemy_container.get_children() + world.projectile_container.get_children() \
		+ root.find_children("*", "TelegraphOverlay", true, false)
	return all.map(func(n: Node) -> String: return n.get_class() + (n.get_script().resource_path.get_file() if n.get_script() else ""))

## Fills the arena again, with shots in the air and a beam being charged.
func _busy() -> void:
	boss.apprentices()[0]._shoot(Vector2(0, 50))
	boss._shoot(Vector2(0, 50))
	_idle_boss()
	boss._beam_cd = 0.0
	_stand(Vector2(150, 0))
	await _simulate(0.1)

func _test_clean_up() -> void:
	await create_timer(0.5).timeout # the explosion flashes are only pictures and fade by themselves
	await _busy()
	_check(_leftovers().size() >= 18, "the arena is full before the end (%d)" % _leftovers().size())
	boss.take_damage(boss.max_hp * 10, Vector2.ZERO, false, player)
	await physics_frame
	await physics_frame
	await process_frame
	_check(_leftovers().is_empty(), "the mage's death clears apprentices, shots and warnings %s" % str(_leftovers()))
	game.switch_scene("village_mage")
	_enter()
	await _cast_summon()
	await _simulate(0.7)
	await _busy()
	game.switch_scene("village_mage")
	await physics_frame
	await process_frame
	_check(_leftovers().is_empty(), "leaving the map clears them too %s" % str(_leftovers()))
