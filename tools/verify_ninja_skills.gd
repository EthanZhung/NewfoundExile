extends SceneTree

## DEC-338: when the four ninja skills deal their damage, what the shadow repeats, and what an
## interruption takes back. The player is stepped by hand at 60 steps per second.

const JobSystem = preload("res://scripts/core/job_system.gd")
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
var _checks := 0
var _failures := 0

func _initialize() -> void:
	_run.call_deferred()
	create_timer(90.0).timeout.connect(func():
		printerr("[FAIL] verify_ninja_skills timed out")
		quit(1)
	)

func _check(ok: bool, context: String) -> void:
	_checks += 1
	if ok:
		print("  ok  %s" % context)
	else:
		_failures += 1
		printerr("[FAIL] %s" % context)

func _tick_to(sec: float) -> void:
	while _now < sec - 0.0001:
		await physics_frame
		player._physics_process(DT)
		_now += DT

var _now := 0.0

func _setup() -> void:
	for e in get_nodes_in_group("enemies"):
		e.free()
	for c in (world.get("projectile_container") as Node).get_children():
		c.free()
	player.ui_modal_open = false
	player.call("set_character", "ninja")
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

func _n(d: Node2D) -> int:
	return (d.get("hits") as Array).size()

func _shadow(sec: float) -> void:
	player.skill_executor.shadow_left = sec

func _run() -> void:
	await process_frame
	var stamp := Time.get_ticks_usec()
	Saves.save_path = "user://verify_ninja_skills_%d.json" % stamp
	Saves.account_path = "user://verify_ninja_skills_account_%d.json" % stamp
	dummy_script = GDScript.new()
	dummy_script.source_code = DUMMY_SRC
	dummy_script.reload()
	game = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	root.add_child(game)
	world = game.get_node("World")
	player = game.get_node("Player")
	for i in range(3):
		await physics_frame
	(game.get("_respawn_timer") as Timer).stop()
	game.call("switch_scene", "village_warrior")
	for i in range(3):
		await physics_frame
	player.set_physics_process(false)
	for bot in get_nodes_in_group("bots"):
		(bot as Node).set_physics_process(false)
	await _test_q()
	await _test_shadow_rules()
	await _test_e()
	await _test_r()
	game.free()
	Saves.delete_save()
	Saves.delete_account_save()
	print("VERIFY_NINJA_SKILLS %d checks, %d failures" % [_checks, _failures])
	quit(0 if _failures == 0 else 1)

func _test_q() -> void:
	_setup()
	var d := _dummy(Vector2(50, 0))
	_check(_cast("q", d.global_position) and _n(d) == 0, "Q: no damage at the cast")
	await _tick_to(0.05)
	_check(_n(d) == 0, "Q: nothing before 0.06 s")
	player.call("trigger_jump")
	player.call("select_slot", 3)
	_check(float(player.get("_jump_timer")) <= 0.0 and int(player.selected_slot) == 0 and not bool(player.call("try_cast_engine_slot", "e")), "Q: no jump, slot change or skill during the motion")
	await _tick_to(0.07)
	_check(_n(d) == 1, "Q: first stab at 0.06 s")
	player.auto_battle.toggle()
	await _tick_to(0.21)
	_check(_n(d) == 1, "Q: second stab not before 0.22 s")
	player.auto_battle.toggle()
	await _tick_to(0.216) # MOTION-1: the second 8 px step lands by 0.215 s; reach counts from there
	player.call("teleport_to", player.global_position) # auto-battle walked: stand still again
	d.global_position = player.global_position + Vector2(107, 0)
	await _tick_to(0.24)
	_check(_n(d) == 2, "Q: second stab reaches 108 px")
	await _tick_to(0.32)
	_check(not bool(player.skill_executor.strike_locks_actions()), "Q: switching auto-battle does not leave the motion stuck")
	d.global_position = player.global_position + Vector2(85, 0)
	_cast("q", d.global_position)
	_check(not bool(player.skill_executor.is_combo_active()), "Q: no target beyond 84 px, nothing starts")

	_setup()
	d = _dummy(Vector2(50, 0))
	_cast("q", d.global_position)
	await _tick_to(0.216) # after the second step, just before the 0.22 s stab
	d.global_position = player.global_position + Vector2(109, 0)
	await _tick_to(0.4)
	_check(_n(d) == 1, "Q: second stab misses beyond 108 px")

	_setup()
	d = _dummy(Vector2(50, 0))
	var other := _dummy(Vector2(50, 20))
	d.set("hp", 1)
	_cast("q", d.global_position)
	await _tick_to(0.4)
	_check(_n(d) == 1 and _n(other) == 0, "Q: a kill drops the second stab, no other enemy is hit")

func _test_shadow_rules() -> void:
	_setup()
	_check(_cast("w", player.global_position) and player.skill_executor.shadow_left > 299.0, "W: active at the cast")
	await _tick_to(0.35)
	var d := _dummy(Vector2(50, 0))
	_cast("q", d.global_position)
	var counts: Array[int] = []
	for at: float in [0.07, 0.17, 0.24, 0.34]:
		await _tick_to(at)
		counts.append(_n(d))
	_check(str(counts) == "[1, 2, 3, 4]", "Q + W: body, shadow, body, shadow (%s)" % str(counts))
	var h: Array = d.get("hits")
	_check(h.size() == 4 and int(h[1]) == maxi(1, int(h[0]) / 2) and int(h[3]) == maxi(1, int(h[2]) / 2), "W: half of each landed stab, rounded down (%s)" % str(h))
	await _tick_to(0.6)
	_check(_n(d) == 4, "W: shadow blows are not repeated again")

	_setup()
	d = _dummy(Vector2(50, 0))
	_shadow(0.1)
	_cast("q", d.global_position)
	await _tick_to(0.5)
	_check(_n(d) == 3, "W running out: the blow already on its way still lands, the next stab has none (%d)" % _n(d))

	_setup()
	d = _dummy(Vector2(50, 0))
	_shadow(60.0)
	_cast("q", d.global_position)
	await _tick_to(0.12)
	player.ui_modal_open = true
	await _tick_to(0.15)
	player.ui_modal_open = false
	await _tick_to(0.5)
	_check(_n(d) == 1, "an opened panel at 0.12 s drops the second stab and every shadow blow")

	_setup()
	d = _dummy(Vector2(50, 0))
	_shadow(60.0)
	_cast("e", d.global_position)
	await _tick_to(0.7)
	_check(_n(d) == 1, "W does not repeat E, and a lone enemy is hit once")
	_cast("r", d.global_position)
	await _tick_to(0.4)
	_check(_n(d) == 2, "W does not repeat R")

func _test_e() -> void:
	_setup()
	var a := _dummy(Vector2(120, 0))
	var b := _dummy(Vector2(120, 161))
	var c := _dummy(Vector2(120, -163))
	a.set("evasion", 1000000)
	a.set("invincible", true)
	_cast("e", a.global_position)
	await _tick_to(0.2)
	_check(_n(a) == 0, "E: no damage while it flies")
	await _tick_to(0.9)
	_check(_n(a) == 0 and _n(b) == 1 and _n(c) == 0, "E: bounces off an unharmed enemy to one within 162 px only (%d %d %d)" % [_n(a), _n(b), _n(c)])

	_setup()
	a = _dummy(Vector2(160, 0))
	b = _dummy(Vector2(160, 40))
	_cast("e", a.global_position)
	await _tick_to(0.2)
	a.set("hp", 0)
	await _tick_to(0.8)
	_check(_n(a) == 0 and _n(b) == 0, "E: the shuriken vanishes when its target dies in flight")

	_setup()
	a = _dummy(Vector2(160, 0))
	_cast("e", a.global_position)
	await _tick_to(0.2)
	player.ui_modal_open = true
	await _tick_to(0.8)
	_check(_n(a) == 0, "E: an opened panel removes a flying shuriken")

func _test_r() -> void:
	_setup()
	var d := _dummy(Vector2(120, 0))
	_check(_cast("r", d.global_position) and player.global_position.distance_to(d.global_position) <= 84.0 and _n(d) == 0, "R: blinks at once, no damage yet")
	_check(bool(player.skill_executor.locks_movement()), "R: rooted until the hit")
	await _tick_to(0.1)
	_check(_n(d) == 1 and not bool(player.skill_executor.locks_movement()), "R: one hit at 0.08 s, then free to walk")

	_setup()
	d = _dummy(Vector2(120, 0))
	_cast("r", d.global_position)
	await _tick_to(0.04)
	d.global_position = player.global_position + Vector2(85, 0)
	await _tick_to(0.4)
	_check(_n(d) == 0 and player.skill_caster.get_cooldown_remaining("SK-NIN-04") > 8.0, "R: misses an enemy beyond 84 px, the cooldown stays")
