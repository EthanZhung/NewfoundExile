extends SceneTree

## Keep the registered runner path for compatibility. SK-NIN-03 now uses Shadow Blade Dash.
const JobSystem = preload("res://scripts/core/job_system.gd")
const SkillData = preload("res://scripts/skills/skill_data.gd")
const Saves = preload("res://scripts/save_manager.gd")

const DT := 1.0 / 60.0
const DUMMY_SRC := """extends CharacterBody2D
var hp: int = 1000000
var evasion: int = 0
var invincible := false
var hits: Array[int] = []
func _ready() -> void:
	add_to_group("enemies")
	collision_layer = 0
	collision_mask = 0
func get_combat_stats(_lv: int = -1) -> Dictionary:
	return {"level": 1, "defense": 0, "evasion": evasion, "crit_resist": 0.0, "hp": hp, "invincible": invincible}
func take_damage(amount: int, _kb: Vector2, _crit: bool = false, _attacker: Node = null) -> void:
	hits.append(amount)
	hp = maxi(0, hp - amount)
"""

var game: Node2D
var world: Node2D
var player: CharacterBody2D
var dummy_script: GDScript
var _now := 0.0
var _checks := 0
var _failures := 0

func _initialize() -> void:
	_run.call_deferred()
	create_timer(90.0).timeout.connect(func():
		printerr("[FAIL] verify_ninja_shuriken_art timed out")
		_cleanup()
		quit(1)
	)

func _check(ok: bool, context: String) -> void:
	_checks += 1
	if ok:
		print("  ok  %s" % context)
	else:
		_failures += 1
		printerr("[FAIL] %s" % context)

func _cleanup() -> void:
	if is_instance_valid(game):
		game.free()
	game = null
	Saves.delete_save()
	Saves.delete_account_save()

func _tick_to(sec: float) -> void:
	while _now < sec - 0.0001:
		await physics_frame
		player._physics_process(DT)
		_now += DT

func _setup(gender: String = "male") -> void:
	for e in get_nodes_in_group("enemies"):
		e.free()
	for c in (world.get("projectile_container") as Node).get_children():
		c.free()
	player.ui_modal_open = false
	player.call("set_character", "ninja", gender)
	player.level = 100
	player.job_tier = 4
	player.unlocked_skill_ids = JobSystem.expected_unlocked_skills("ninja", 4)
	player.equipment_slots["weapon"] = null
	player.call("select_slot", 0)
	player.call("recalculate_stats")
	player.hp = player.max_hp
	player.call("teleport_to", world.call("get_spawn_world_pos"))
	_now = 0.0

func _dummy(offset: Vector2) -> Node2D:
	var d := CharacterBody2D.new()
	d.set_script(dummy_script)
	(world.get("enemy_container") as Node).add_child(d)
	d.global_position = player.global_position + offset
	return d

func _cast(slot: String, at: Vector2) -> bool:
	player.skill_caster.reset_all()
	player.skill_aim_override = at
	_now = 0.0
	return bool(player.call("try_cast_engine_slot", slot))

func _projectiles() -> Array:
	return (world.get("projectile_container") as Node).get_children().filter(func(c: Node) -> bool:
		return not c.is_queued_for_deletion() and str(c.get("mode")) == "projectile")

func _run() -> void:
	await process_frame
	var stamp := Time.get_ticks_usec()
	Saves.save_path = "user://verify_ninja_shuriken_art_%d.json" % stamp
	Saves.account_path = "user://verify_ninja_shuriken_art_account_%d.json" % stamp
	dummy_script = GDScript.new()
	dummy_script.source_code = DUMMY_SRC
	dummy_script.reload()

	_test_config()

	game = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	root.add_child(game)
	world = game.get_node("World")
	player = game.get_node("Player")
	for i in range(3):
		await physics_frame
	var rt: Variant = game.get("_respawn_timer")
	if rt is Timer:
		(rt as Timer).stop()
	game.call("switch_scene", "village_warrior")
	for i in range(3):
		await physics_frame
	player.set_physics_process(false)
	for bot in get_nodes_in_group("bots"):
		(bot as Node).set_physics_process(false)

	for gender: String in ["male", "female"]:
		await _test_dash(gender)
	await _test_blocker()
	await _test_auto()

	_cleanup()
	print("VERIFY_NINJA_SHADOW_DASH %d checks, %d failures" % [_checks, _failures])
	quit(0 if _failures == 0 else 1)

func _test_config() -> void:
	var sk := SkillData.get_skill("SK-NIN-03")
	var m: Dictionary = sk["mechanics"]
	_check(sk["name"] == "影刃突襲" and sk["slot"] == "E" and int(sk["unlock_tier"]) == 3 and m["shape"] == "shadow_dash", "tier 3 E is Shadow Blade Dash")
	_check(float(sk["range_px"]) == 220.0 and float(sk["radius_px"]) == 44.0 and float(sk["damage_mult"]) == 1.8, "220 px by 88 px, damage x1.8")
	_check(float(sk["cooldown_sec"]) == 2.5 and int(sk["chain_max_bounces"]) == 0, "2.5 s cooldown, no bounces")

## Use a clear strip so the arena layout cannot shorten the intended 220 px test.
func _lane(gender: String) -> bool:
	_setup(gender)
	var spawn := player.global_position
	for r in range(30):
		for k in range(8):
			var spot := spawn + Vector2(32.0 * r, 0).rotated(TAU * k / 8.0)
			if not player.skill_executor.body_fits(spot):
				continue
			player.call("teleport_to", spot)
			if float(player.skill_executor.plan_dash(Vector2.RIGHT, 220.0)["dist"]) >= 219.99:
				return true
	_check(false, "find a clear eastward test lane")
	return false

func _hits(enemy: Node2D) -> int:
	return (enemy.get("hits") as Array).size()

func _test_dash(gender: String) -> void:
	if not _lane(gender):
		return
	var start := player.global_position
	var a := _dummy(Vector2(40, 0))
	var b := _dummy(Vector2(100, -42))
	var c := _dummy(Vector2(200, 30))
	var outside := _dummy(Vector2(120, 68))
	var behind := _dummy(Vector2(-60, 0))
	var beyond := _dummy(Vector2(270, 0))
	_check(_cast("e", a.global_position), "%s E starts" % gender)
	await _tick_to(0.15)
	var progress := player.global_position.x - start.x
	_check(progress > 0.0 and progress < 220.0 and _projectiles().is_empty(), "%s moves through the line without projectiles" % gender)
	_check(player.has_skill_invincibility() and not player.skill_executor.ninja_fx.body.visible, "%s invisible and protected during the dash" % gender)
	await _tick_to(17.0 * DT)
	_check(_hits(a) + _hits(b) + _hits(c) == 0, "no early hit through step 17")
	await _tick_to(0.30)
	a.global_position += Vector2(0, 160)
	var finish := player.global_position
	await _tick_to(0.415)
	_check(_hits(a) + _hits(b) + _hits(c) == 0 and player.has_skill_invincibility() and player.skill_executor.locks_movement(), "hold for 120 ms without cutting early")
	_check(finish.distance_to(player.global_position) < 0.5, "sheathe in place")
	await _tick_to(0.43)
	_check(not player.has_skill_invincibility() and not player.skill_executor.strike_locks_actions(), "release both movement and immunity on contact")
	_check(_hits(a) == 1 and _hits(b) == 1 and _hits(c) == 1, "all three crossed enemies hit on step 26 including the teleported one")
	_check(player.skill_executor.ninja_fx.effects.filter(func(f: Dictionary) -> bool: return f.id == "X_cut").size() == 3, "one cross cut per target")
	await _tick_to(0.95)
	_check(player.global_position.distance_to(start + Vector2(220, 0)) < 1.0, "lands at 220 px (actual %s)" % str(player.global_position - start))
	_check(_hits(a) + _hits(b) + _hits(c) == 3 and _hits(outside) + _hits(behind) + _hits(beyond) == 0, "single hit per crossed target, no hits outside the lane")
	_check(not player.call("try_cast_engine_slot", "e"), "cannot recast during cooldown")
	_check(player.skill_executor.ninja_fx.effects.is_empty(), "trail and cuts expire")

func _test_blocker() -> void:
	if not _lane("male"):
		return
	var start := player.global_position
	var a := _dummy(Vector2(45, 0))
	var b := _dummy(Vector2(175, 0))
	var wall := StaticBody2D.new()
	var shape := CollisionShape2D.new()
	var rect := RectangleShape2D.new()
	rect.size = Vector2(16, 100)
	shape.shape = rect
	wall.add_child(shape)
	world.add_child(wall)
	wall.global_position = start + Vector2(120, 0)
	await physics_frame
	_check(_cast("e", a.global_position), "partial lane casts")
	await _tick_to(0.20)
	var release := 0.20 + (player.global_position.x - start.x) / 1000.0
	await _tick_to(release - 0.019)
	_check(_hits(a) == 0 and player.has_skill_invincibility(), "wall shortens travel but preserves 120 ms sheathe")
	await _tick_to(release + 0.003)
	_check(not player.has_skill_invincibility(), "wall releases immunity at actual stop plus 120 ms")
	var length := player.global_position.x - start.x
	_check(length > 45.0 and length < 112.0 and _hits(a) == 1 and _hits(b) == 0, "wall clips both path and damage (%.1f px)" % length)
	player.call("teleport_to", start)
	a.hp = 1
	b.hp = 1
	var same := _dummy(Vector2(80, 0))
	same.hp = 300000
	_check(_cast("r", a.global_position), "R transfer test starts")
	await _tick_to(0.35)
	_check(_hits(same) == 1 and _hits(b) == 0, "R rejects the lower HP target behind a wall")
	same.hp = 1
	await _tick_to(0.5)
	_check(_hits(b) == 0 and not player.has_skill_invincibility(), "R lands early when only a walled target remains")
	wall.free()

func _test_auto() -> void:
	if not _lane("female"):
		return
	player.skill_caster.reset_all()
	player.skill_aim_override = player.global_position + Vector2(120, 0)
	_check(not player.call("try_cast_engine_slot", "e", true), "auto skips an empty lane")
	_check(player.skill_caster.get_cooldown_remaining("SK-NIN-03") <= 0.0, "empty auto dash spends no cooldown")
	var target := _dummy(Vector2(120, 0))
	player.skill_aim_override = target.global_position
	_check(player.call("try_cast_engine_slot", "e", true), "auto casts toward a reachable enemy")
	await _tick_to(0.6)
	_check(_hits(target) == 1, "automatic dash also hits once")
