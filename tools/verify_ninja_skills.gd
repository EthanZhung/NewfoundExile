extends SceneTree

## v78: when the four ninja skills deal their damage, what the shadow repeats, and what an
## interruption takes back. The player is stepped by hand at 60 steps per second.

const JobSystem = preload("res://scripts/core/job_system.gd")
const Saves = preload("res://scripts/save_manager.gd")
const DT := 1.0 / 60.0
const DUMMY_SRC := """extends CharacterBody2D
var max_hp := 1000000
var hp: int = 1000000
var evasion: int = 0
var invincible := false
var hits: Array[int] = []
func _ready() -> void:
	add_to_group("enemies")
	collision_layer = 0
	collision_mask = 0
func get_combat_stats(_lv: int = -1) -> Dictionary:
	return {"level": 1, "defense": 0, "evasion": evasion, "crit_resist": 0.0, "hp": hp, "max_hp": max_hp, "invincible": invincible}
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

func _setup(gender: String = "male") -> void:
	for e in get_nodes_in_group("enemies"):
		e.free()
	for c in (world.get("projectile_container") as Node).get_children():
		c.free()
	player.ui_modal_open = false
	player.call("set_character", "ninja", gender)
	player.skill_executor.ninja_log.clear()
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
	await _scenarios()
	game.free()
	Saves.delete_save()
	Saves.delete_account_save()
	print("%s %d checks, %d failures" % [get_script().resource_path.get_file().get_basename().to_upper(), _checks, _failures])
	quit(0 if _failures == 0 else 1)

func _scenarios() -> void:
	await _test_q()
	await _test_shadow_rules()
	await _test_e()
	await _test_r()
	_test_basic()
	_test_healing()
	_test_echo_crit()

func _test_q() -> void:
	_setup()
	var d := _dummy(Vector2(50, 0))
	_check(_cast("q", d.global_position) and _n(d) == 0, "Q: no damage at the cast")
	await _tick_to(0.05)
	_check(_n(d) == 0, "Q: nothing before 0.09 s")
	player.call("trigger_jump")
	player.call("select_slot", 3)
	_check(float(player.get("_jump_timer")) <= 0.0 and int(player.selected_slot) == 0 and not bool(player.call("try_cast_engine_slot", "e")), "Q: no jump, slot change or skill during the motion")
	await _tick_to(0.10)
	_check(_n(d) == 1, "Q: first stab at 0.09 s")
	player.auto_battle.toggle()
	await _tick_to(0.21)
	_check(_n(d) == 1, "Q: second stab not before 0.33 s")
	player.auto_battle.toggle()
	await _tick_to(0.30)
	player.call("teleport_to", player.global_position) # auto-battle walked: stand still again
	d.global_position = player.global_position + Vector2(70, 0)
	await _tick_to(0.35)
	_check(_n(d) == 2, "Q: second stab reaches 70 px")
	await _tick_to(0.47)
	_check(not bool(player.skill_executor.strike_locks_actions()), "Q: switching auto-battle does not leave the motion stuck")
	d.global_position = player.global_position + Vector2(73, 0)
	_cast("q", d.global_position)
	_check(not bool(player.skill_executor.is_combo_active()), "Q: no target beyond 72 px, nothing starts")

	_setup()
	d = _dummy(Vector2(50, 0))
	_cast("q", d.global_position)
	await _tick_to(0.30) # after the second step, just before the 0.33 s stab
	d.global_position = player.global_position + Vector2(75, 0)
	await _tick_to(0.4)
	_check(_n(d) == 1, "Q: second stab misses beyond 72 px")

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
	for at: float in [0.10, 0.22, 0.34, 0.46]:
		await _tick_to(at)
		counts.append(_n(d))
	_check(str(counts) == "[1, 2, 3, 4]", "Q + W: body, shadow, body, shadow (%s)" % str(counts))
	var h: Array = d.get("hits")
	_check(h.size() == 4 and int(h[1]) == maxi(1, int(h[0]) / 2) and int(h[3]) == maxi(1, int(h[2]) / 2), "W: half of each landed stab, rounded down (%s)" % str(h))
	await _tick_to(0.6)
	_check(_n(d) == 4, "W: shadow blows are not repeated again")

	_setup()
	d = _dummy(Vector2(50, 0))
	_shadow(0.25)
	_cast("q", d.global_position)
	await _tick_to(0.5)
	_check(_n(d) == 4, "W expires after 250 ms but completes the 450 ms echo")
	_check(_cast("q", d.global_position), "cast Q after expiry")
	await _tick_to(0.50)
	_check(_n(d) == 6, "expired W accepts no more echoes")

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
	await _tick_to(1.3)
	_check(_n(d) == 12, "W does not repeat R")

func _test_e() -> void:
	_setup()
	var a := _dummy(Vector2(50, 0))
	var b := _dummy(Vector2(70, 20))
	var c := _dummy(Vector2(70, -90))
	a.set("invincible", true)
	_check(_cast("e", a.global_position), "E: a protected target does not block the dash")
	await _tick_to(0.28)
	_check(_n(a) == 0 and _n(b) == 0, "E: no damage during travel")
	await _tick_to(0.6)
	_check(_n(a) == 0 and _n(b) == 1 and _n(c) == 0, "E: respects invulnerability and does not bounce off the line")

	_setup()
	a = _dummy(Vector2(50, 0))
	b = _dummy(Vector2(70, 20))
	_cast("e", a.global_position)
	await _tick_to(0.2)
	a.set("hp", 0)
	await _tick_to(0.6)
	_check(_n(a) == 0 and _n(b) == 1, "E: skip a dead target but still cut the survivor")

	_setup()
	a = _dummy(Vector2(50, 0))
	_cast("e", a.global_position)
	await _tick_to(0.15)
	var stop := player.global_position
	player.ui_modal_open = true
	await _tick_to(0.6)
	_check(_n(a) == 0 and player.global_position.distance_to(stop) < 0.5, "E: an opened panel stops motion and cancels pending damage")
	_check(player.skill_executor.ninja_fx.effects.is_empty(), "E: interruption clears the trail")

func _test_r() -> void:
	_setup()
	var d := _dummy(Vector2(120, 0))
	player.computed_stats["crit_rate"] = 0.0
	_check(_cast("r", d.global_position) and _n(d) == 0, "R starts without instant damage")
	_check(player.has_skill_invincibility() and player.skill_executor.locks_movement(), "R protects and roots on cast")
	await _tick_to(0.20)
	_check(_n(d) == 0, "R opening flash is harmless")
	d.global_position += Vector2(-100, 32)
	await _tick_to(1.15)
	_check(_n(d) == 10, "R tracks a teleport and deals ten cuts")
	await _tick_to(1.25)
	_check(_n(d) == 11 and player.has_skill_invincibility() and player.skill_executor.locks_movement(), "R remains protected through landing")
	var times := [220,310,380,470,530,620,690,780,840,930,1160]
	var log: Array = player.skill_executor.ninja_log
	_check(log.size() == 11, "R records all hits")
	for i in range(mini(11, log.size())):
		_check(roundi(log[i].t * 1000) == times[i] and log[i].crit == (i == 10), "R timing and crit at hit %d" % (i + 1))
	await _tick_to(1.27)
	_check(not player.has_skill_invincibility() and not player.skill_executor.strike_locks_actions(), "R released by 1.27 s")
	_check(player.global_position.distance_to(d.global_position) < 45.0, "R lands by the moved target")

	_setup()
	d = _dummy(Vector2(60, 0))
	d.hp = 1
	var low := _dummy(Vector2(110, 0))
	low.hp = 1
	var near := _dummy(Vector2(90, 0))
	near.hp = 300000
	var high := _dummy(Vector2(80, 0))
	high.hp = 600000
	var immune := _dummy(Vector2(70, 0))
	immune.invincible = true
	immune.hp = 1
	var far := _dummy(Vector2(170, 0))
	far.hp = 300000
	_check(_cast("r", d.global_position), "start a transfer sequence")
	player.skill_executor.physics_tick(1.3, false)
	_check(_n(d) == 1 and _n(low) == 1 and _n(near) == 9 and _n(far) + _n(high) + _n(immune) == 0, "R carries the budget across two kills, ranking by percent then proximity in one tick")

	_setup()
	d = _dummy(Vector2(60, 0))
	d.hp = 1
	_cast("r", d.global_position)
	player.skill_executor.physics_tick(0.319, false)
	_check(player.has_skill_invincibility(), "early landing holds 100 ms")
	player.skill_executor.physics_tick(0.002, false)
	_check(not player.has_skill_invincibility() and not player.skill_executor.strike_locks_actions(), "early recovery ends at 320 ms")

	_setup()
	d = _dummy(Vector2(50, 0))
	d.hp = 480
	low = _dummy(Vector2(100, 0))
	low.hp = 100000
	high = _dummy(Vector2(80, 0))
	high.hp = 600000
	player.computed_stats.merge({"attack":1000, "crit_rate":0.0}, true)
	_cast("r", d.global_position)
	player.skill_executor.physics_tick(0.48, false)
	_check(_n(d) == 4 and d.hp == 0 and _n(low) + _n(high) == 0, "fourth strike kills without adding transfer damage")
	player.skill_executor.physics_tick(0.06, false)
	_check(_n(low) == 1 and _n(high) == 0, "fifth strike prefers the lower HP ratio")
	player.skill_executor.physics_tick(0.75, false)
	_check(_n(low) == 7 and _n(high) == 0, "six cuts and the finisher remain after the fourth strike")

func _test_basic() -> void:
	for cycle: float in [1.0, 0.8, 0.6, 0.30]:
		_setup()
		var d := _dummy(Vector2(40, 0))
		_shadow(1.0)
		player.computed_stats["attack"] = 1000
		player.computed_stats["crit_rate"] = 0
		player.skill_executor.begin_ninja_basic(Vector2.RIGHT, 62.0, 0.15, cycle)
		player.skill_executor.physics_tick(cycle, false)
		var log: Array = player.skill_executor.ninja_log
		_check(_n(d) == 6 and log.size() == 6, "cycle %.2f completes all six blows in one tick" % cycle)
		var prev := 0.0
		for event: Dictionary in log:
			var i := int(event.index)
			var expected := float([0.22, 0.46, 0.7][i]) * minf(1.0, (cycle - 0.1) / 0.7)
			if event.echo:
				expected += 0.1
			_check(event.t >= prev and absf(event.t - expected) < 0.001, "chronological contact at %.3f" % expected)
			_check(event.damage == int([300, 300, 400][i]) * (0.5 if event.echo else 1.0), "basic damage at %.3f" % expected)
			prev = event.t

	_setup()
	var target := _dummy(Vector2(40, 0))
	var other := _dummy(Vector2(25, 10))
	_shadow(5)
	player.skill_executor.begin_ninja_basic(Vector2.RIGHT, 62.0, 0.15, 1.0)
	player.skill_executor.physics_tick(0.35, false)
	target.global_position.x += 200
	player.skill_executor.physics_tick(0.19, false)
	target.global_position.x -= 200
	player.skill_executor.physics_tick(0.5, false)
	_check(_n(target) == 4 and _n(other) == 0, "missed middle blow cannot echo or retarget")

func _test_healing() -> void:
	for rate: float in [0.05, 0.0]:
		_setup()
		var d := _dummy(Vector2(40, 0))
		_shadow(5)
		player.hp = 1
		player.computed_stats.merge({"lifesteal":rate, "attack":1053, "crit_rate":0.0}, true)
		_cast("q", d.global_position)
		player.skill_executor.physics_tick(0.22, false)
		_check(str(d.hits) == "[1000, 500]" and player.hp == (56 if rate > 0 else 1), "Q lifesteal at %.2f, hits %s hp %d" % [rate, str(d.hits), player.hp])
		d.hp = 20
		player.skill_executor.physics_tick(0.25, false)
		_check(player.hp == (57 if rate > 0 else 1), "overkill excluded")

func _test_echo_crit() -> void:
	for basic: bool in [false, true]:
		_setup()
		var d := _dummy(Vector2(40, 0))
		_shadow(2.0)
		player.computed_stats["crit_rate"] = 0.0
		var ex: RefCounted = player.skill_executor
		if basic:
			ex.begin_ninja_basic(Vector2.RIGHT, 62, 0.15, 1.0)
		else:
			_cast("q", d.global_position)
		ex.physics_tick(0.35 if basic else 0.23, false)
		ex._combo.attack.guaranteed_crit = true
		ex.physics_tick(0.13 if basic else 0.11, false)
		ex._combo.attack.guaranteed_crit = false
		ex.physics_tick(0.6, false)
		var log: Array = ex.ninja_log
		_check(log.size() == (6 if basic else 4), "one echo per body blow")
		for i in range(log.size()):
			_check(log[i].crit == (i in [2, 3]) and log[i].echo == (i % 2 == 1), "only second blow and its echo crit, index %d" % i)
