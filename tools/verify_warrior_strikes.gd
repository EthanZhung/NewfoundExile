extends SceneTree

## SK-WAR-01 / 02 / 04 hit timing (DEC-333): damage lands when the sword does, not on the key press.
## The player is stepped by hand at 60 Hz, so every "before / at the hit" check is exact. Dummies
## have no evasion and damage amounts are not compared, so nothing here depends on a dice roll.

const JobSystem = preload("res://scripts/core/job_system.gd")
const SkillData = preload("res://scripts/skills/skill_data.gd")
const SkillVfx = preload("res://scripts/skills/skill_vfx.gd")
const Saves = preload("res://scripts/save_manager.gd")

const DT := 1.0 / 60.0
const DUMMY_SRC := """extends CharacterBody2D
var hp: int = 1000000
var max_hp: int = 1000000
var hits: int = 0
func _ready() -> void:
	add_to_group("enemies")
	collision_layer = 0
	collision_mask = 0
func get_combat_stats(_lv: int = -1) -> Dictionary:
	return {"level": 1, "defense": 0, "evasion": 0, "crit_resist": 0.0, "hp": hp}
func take_damage(_amount: int, _kb: Vector2, _crit: bool = false, _attacker: Node = null) -> void:
	hits += 1
"""
## slot -> [skill id, hit_sec, recover_sec, action_unlock_sec, cooldown, radius, rooted]
const SPEC := {
	"q": ["SK-WAR-01", 0.08, 0.28, 0.28, 4.0, 108.0, false],
	"w": ["SK-WAR-02", 0.12, 0.30, 0.30, 5.0, 125.0, false],
	"r": ["SK-WAR-04", 0.24, 0.50, 0.30, 12.0, 170.0, true],
}

var game: Node2D
var world: Node2D
var player: CharacterBody2D
var dummy_script: GDScript
var _dir := Vector2.RIGHT
var _checks := 0
var _failures := 0

func _initialize() -> void:
	_run.call_deferred()
	create_timer(180.0).timeout.connect(func():
		printerr("[FAIL] verify_warrior_strikes timed out")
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

func _run() -> void:
	await process_frame
	var stamp := Time.get_ticks_usec()
	Saves.save_path = "user://verify_warrior_strikes_%d.json" % stamp
	Saves.account_path = "user://verify_warrior_strikes_account_%d.json" % stamp
	dummy_script = GDScript.new()
	dummy_script.source_code = DUMMY_SRC
	dummy_script.reload()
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
	_pick_open_direction()

	_test_config()
	for slot: String in SPEC:
		await _test_timing(slot)
		await _test_moving_centre(slot)
		await _test_interrupts(slot)
		await _test_no_manual_cancel(slot)
	await _test_quake_root_and_followup()
	await _test_sweep_angles()
	_test_shared_arc_unchanged()
	await _test_hint_and_art()
	await _test_auto_battle()

	_cleanup()
	print("VERIFY_WARRIOR_STRIKES %d checks, %d failures" % [_checks, _failures])
	quit(0 if _failures == 0 else 1)

# -------------------------------------------------------------------------------------------
# Helpers
# -------------------------------------------------------------------------------------------

## One of the four walk keys with a clear path.
func _pick_open_direction() -> void:
	for d: Vector2 in [Vector2.RIGHT, Vector2.LEFT, Vector2.DOWN, Vector2.UP]:
		var ok := true
		for step in range(0, 9):
			var p: Vector2 = player.global_position + d * (step * 16.0)
			ok = ok and bool(world.call("is_cell_walkable_for_bot", world.call("world_to_tile", p)))
		if ok:
			_dir = d
			return

func _move_key(on: bool) -> void:
	var action: String = {Vector2.RIGHT: "move_right", Vector2.LEFT: "move_left", Vector2.DOWN: "move_down", Vector2.UP: "move_up"}[_dir]
	if on:
		Input.action_press(action)
	else:
		Input.action_release(action)

func _tick(n: int = 1) -> void:
	for i in range(n):
		await physics_frame
		player._physics_process(DT)

## Number of 60 Hz steps after which `sec` has been reached.
static func _ticks(sec: float) -> int:
	return int(ceil(sec / DT - 0.001))

func _setup() -> void:
	_move_key(false)
	for e in get_nodes_in_group("enemies"):
		e.free()
	for c in (world.get("projectile_container") as Node).get_children():
		c.free()
	player.set("_is_dead", false)
	player.ui_modal_open = false
	player.transition_locked = false
	player.call("set_character", "warrior")
	player.level = 100
	player.job_tier = 4
	player.unlocked_skill_ids = JobSystem.expected_unlocked_skills("warrior", 4)
	player.equipment_slots["weapon"] = null
	player.call("recalculate_stats")
	player.hp = player.max_hp
	player.set("_invuln_timer", 0.0)
	player.call("clear_mouse_move_target")
	player.call("teleport_to", world.call("get_spawn_world_pos"))
	await _tick(2)

func _dummy(offset: Vector2) -> Node2D:
	var d := CharacterBody2D.new()
	d.set_script(dummy_script)
	(world.get("enemy_container") as Node).add_child(d)
	d.global_position = player.global_position + offset
	return d

func _cast(slot: String, aim: Vector2 = _dir) -> bool:
	player.skill_aim_override = player.global_position + aim * 80.0
	return bool(player.call("try_use_skill_slot", slot))

func _hints() -> Array:
	return (world.get("projectile_container") as Node).get_children().filter(func(c: Node) -> bool:
		return not c.is_queued_for_deletion() and str(c.get("mode")) == "strike")

func _arts() -> Array:
	return (world.get("projectile_container") as Node).get_children().filter(func(c: Node) -> bool:
		return not c.is_queued_for_deletion() and c is SkillVfx)

# -------------------------------------------------------------------------------------------
# Tests
# -------------------------------------------------------------------------------------------

func _test_config() -> void:
	for slot: String in SPEC:
		var s: Array = SPEC[slot]
		var sk := SkillData.get_skill(s[0])
		var m: Dictionary = sk["mechanics"]
		_check(is_equal_approx(m["hit_sec"], s[1]) and is_equal_approx(m["recover_sec"], s[2]) and is_equal_approx(m["action_unlock_sec"], s[3]),
			"%s timing is configured (%s / %s / %s)" % [s[0], m["hit_sec"], m["recover_sec"], m["action_unlock_sec"]])
		_check(is_equal_approx(sk["cooldown_sec"], s[4]) and is_equal_approx(sk["radius_px"], s[5]) and int(sk["hits"]) == 1, "%s cooldown, radius and hit count are unchanged" % s[0])
	_check(is_equal_approx(SkillData.get_skill("SK-WAR-02")["mechanics"]["arc_degrees"], 135.0), "橫掃 covers 135 degrees")

func _test_timing(slot: String) -> void:
	var s: Array = SPEC[slot]
	await _setup()
	var d := _dummy(_dir * 60.0)
	_check(_cast(slot), "%s casts" % s[0])
	_check(d.get("hits") == 0, "%s deals no damage on the key press" % s[0])
	_check(is_equal_approx(player.skill_caster.get_cooldown_remaining(s[0]), s[4]), "%s cooldown starts in full on the key press" % s[0])
	var n := _ticks(s[1])
	await _tick(n - 1)
	_check(d.get("hits") == 0 and bool(player.skill_executor.is_strike_pending()), "%s: no damage yet at %.3f s" % [s[0], (n - 1) * DT])
	await _tick()
	_check(d.get("hits") == 1, "%s: damage lands at %.3f s (hits %d)" % [s[0], n * DT, d.get("hits")])
	await _tick(60)
	_check(d.get("hits") == 1, "%s hits each enemy exactly once (%d)" % [s[0], d.get("hits")])
	_check(absf(float(player.skill_caster.get_cooldown_remaining(s[0])) - (s[4] - (n + 60) * DT)) < 0.001, "%s: the cooldown kept running from the key press" % s[0])

func _test_moving_centre(slot: String) -> void:
	var s: Array = SPEC[slot]
	var reach: float = s[5] + 12.0
	await _setup()
	_move_key(true)
	await _tick(20) # up to full speed
	var start := player.global_position
	var ahead := _dummy(_dir * (reach + 4.0)) # out of range at the key press
	var behind := _dummy(-_dir * (reach - 1.0)) # in range at the key press
	_cast(slot)
	await _tick(_ticks(s[1]))
	var moved := player.global_position.distance_to(start)
	if s[6]:
		_check(ahead.get("hits") == 0 and behind.get("hits") == 1, "%s stays centred on the rooted player" % s[0])
	elif slot == "w":
		_check(moved > 6.0 and ahead.get("hits") == 1, "%s is centred where the player stands at the hit (moved %.1f px)" % [s[0], moved])
	else:
		_check(moved > 6.0 and ahead.get("hits") == 1 and behind.get("hits") == 0, "%s is centred where the player stands at the hit (moved %.1f px)" % [s[0], moved])
	_move_key(false)

func _test_interrupts(slot: String) -> void:
	var s: Array = SPEC[slot]
	for reason: String in ["ui", "transition", "death", "scene"]:
		await _setup()
		var d := _dummy(_dir * 60.0)
		_cast(slot)
		await _tick(_ticks(s[1]) - 1)
		match reason:
			"ui":
				player.ui_modal_open = true
			"transition":
				player.transition_locked = true
			"death":
				player.call("_apply_hp_loss", 99999999, Vector2.ZERO, null)
			"scene":
				player.call("on_scene_changing")
		await _tick()
		player.ui_modal_open = false
		player.transition_locked = false
		await _tick(30)
		_check(d.get("hits") == 0, "%s: %s one step before the hit cancels the damage for good" % [s[0], reason])
		_check(_hints().is_empty() and _arts().is_empty(), "%s: %s clears the ground hint and the art" % [s[0], reason])
		if reason != "death": # cooldowns do not tick while down
			_check(absf(float(player.skill_caster.get_cooldown_remaining(s[0])) - (s[4] - (_ticks(s[1]) + 30) * DT)) < 0.001, "%s: %s does not refund the cooldown" % [s[0], reason])
		else:
			_check(float(player.skill_caster.get_cooldown_remaining(s[0])) > 0.0, "%s: death does not refund the cooldown" % s[0])
	await _setup()

func _test_no_manual_cancel(slot: String) -> void:
	var s: Array = SPEC[slot]
	await _setup()
	var d := _dummy(_dir * 60.0)
	_cast(slot)
	await _tick()
	var anim := str(player.get("_sprite").animation)
	player.call("trigger_jump")
	player.call("_do_primary_action", d.global_position)
	player.call("select_slot", 2)
	for other: String in SPEC:
		_check(not _cast(other), "%s cannot be replaced by %s before the hit" % [s[0], other.to_upper()])
	await _tick()
	_check(anim.begins_with("attack_") and str(player.get("_sprite").animation) == anim and d.get("hits") == 0, "%s: jump, basic attack and hotbar keys do not break the swing" % s[0])
	await _tick(_ticks(s[1]) - 2)
	_check(d.get("hits") == 1, "%s still lands once after those inputs" % s[0])
	player.call("select_slot", 0)

func _test_quake_root_and_followup() -> void:
	await _setup()
	var d := _dummy(_dir * 40.0)
	_move_key(true)
	var p0 := player.global_position
	_cast("r")
	await _tick(_ticks(0.24) - 1)
	_check(player.global_position.distance_to(p0) < 0.01, "震地 roots the player until the hit")
	await _tick(4)
	_check(player.global_position.distance_to(p0) > 1.0, "震地 lets the player walk after the hit (%.1f px)" % player.global_position.distance_to(p0))
	_move_key(false)
	_check(d.get("hits") == 1, "震地 hit once so far")
	# 18 steps in total = 0.30 s.
	player.call("_do_primary_action", d.global_position)
	_check(_ticks(0.24) + 3 == 18 and d.get("hits") == 2, "a basic attack is allowed from 0.30 s")
	await _setup()
	_cast("r")
	await _tick(17)
	d = _dummy(_dir * 40.0)
	player.call("_do_primary_action", d.global_position)
	_check(d.get("hits") == 0 and not _cast("w"), "no basic attack or skill before 0.30 s")
	await _tick(2)
	_check(_cast("w"), "the next skill is allowed right after 0.30 s")
	await _tick(_ticks(0.12))
	_check(d.get("hits") == 1, "the follow-up 橫掃 lands normally")

func _test_sweep_angles() -> void:
	# Diagonal and odd aims included; distance is fixed well inside the radius.
	for aim_deg: float in [0.0, 45.0, 135.0, 200.0, 270.0, 333.0]:
		await _setup()
		var aim := Vector2.RIGHT.rotated(deg_to_rad(aim_deg))
		var expect := {67.0: 1, -67.0: 1, 68.0: 0, -68.0: 0, 0.0: 1, 180.0: 0}
		var ds := {}
		for a: float in expect:
			ds[a] = _dummy(aim.rotated(deg_to_rad(a)) * 90.0)
		var back5 := _dummy(-aim * 5.0)
		var back6 := _dummy(-aim * 6.0)
		var same := _dummy(Vector2.ZERO)
		_cast("w", aim)
		# Turning the mouse after the key press must not turn the sweep.
		player.skill_aim_override = player.global_position - aim * 80.0
		await _tick(_ticks(0.12))
		var bad: Array = []
		for a: float in expect:
			if ds[a].get("hits") != expect[a]:
				bad.append(a)
		_check(bad.is_empty(), "橫掃 aimed at %d deg hits 67 deg on both sides, not 68 deg or straight behind (wrong: %s)" % [int(aim_deg), str(bad)])
		_check(back5.get("hits") == 0 and back6.get("hits") == 0, "橫掃 aimed at %d deg misses enemies 5 and 6 px behind" % int(aim_deg))
		_check(same.get("hits") == 1, "橫掃 hits an enemy on exactly the same point")

func _test_shared_arc_unchanged() -> void:
	for e in get_nodes_in_group("enemies"):
		e.free()
	var near := _dummy(-_dir * 5.0)
	var found: Array = player.skill_executor.enemies_in_arc(player.global_position, _dir, 100.0, 135.0)
	_check(found.has(near), "the shared arc helper keeps its 6 px point-blank rule by default")

## Auto-battle casts through the same path: every cast it makes must also land.
func _test_auto_battle() -> void:
	await _setup()
	var d := _dummy(_dir * 60.0)
	var log: Array[String] = []
	var on_cast := func(_slot: String, sid: String) -> void: log.append("cast " + sid)
	var on_msg := func(text: String) -> void:
		if text.ends_with("命中 1 次！"):
			log.append("land " + text)
	player.engine_skill_cast.connect(on_cast)
	player.status_message.connect(on_msg)
	var ab: Object = player.get("auto_battle")
	ab.call("set_filter", "skill_slots", "E", false)
	ab.call("set_enabled", true)
	await _tick(150)
	ab.call("set_enabled", false)
	ab.call("set_filter", "skill_slots", "E", true)
	player.engine_skill_cast.disconnect(on_cast)
	player.status_message.disconnect(on_msg)
	var ok := log.size() >= 6
	for i in range(log.size()):
		ok = ok and log[i].begins_with("cast " if i % 2 == 0 else "land ")
	_check(ok and d.get("hits") > 3, "auto-battle casts Q / W / R and each one lands before the next (%s)" % ", ".join(log))

func _test_hint_and_art() -> void:
	for slot: String in SPEC:
		var s: Array = SPEC[slot]
		await _setup()
		var aim := Vector2(1, -1).normalized()
		_move_key(true)
		_cast(slot, aim)
		var hints := _hints()
		var arts := _arts()
		_check(hints.size() == 1 and arts.size() == 1, "%s shows one ground hint and its art" % s[0])
		if hints.size() != 1 or arts.size() != 1:
			continue
		var hint: Node2D = hints[0]
		var art: Node2D = arts[0]
		var layout := SkillVfx.get_layout(s[0], "once")
		_check(is_equal_approx(art.frame_time(int(layout["hits"][0])), s[1]), "%s: the bright frame of the art is pinned to %.2f s" % [s[0], s[1]])
		_check(is_equal_approx(hint.get("radius"), s[5]), "%s hint uses the hit radius" % s[0])
		if slot == "w":
			_check(hint.get("flash_shape") == "cone" and (hint.get("cone_dir") as Vector2).is_equal_approx(aim) and is_equal_approx(hint.get("cone_half_angle"), deg_to_rad(67.5)), "橫掃 hint is the same 135 degree fan as the hit test")
			var inside := true
			for p: Vector2 in art.get("_clip"):
				inside = inside and (p.length() < 0.01 or absf(p.angle_to(aim)) <= deg_to_rad(67.5) + 0.001)
			_check(inside and not (art.get("_clip") as PackedVector2Array).is_empty(), "橫掃 art is cut to the same fan")
		else:
			_check(hint.get("flash_shape") == "ring", "%s hint is a full circle" % s[0])
		await _tick(_ticks(s[1]) - 1)
		_check(not bool(hint.call("has_struck")), "%s hint has not flashed before the hit" % s[0])
		var at := player.global_position # the next step lands the hit before it moves the player
		await _tick()
		_check(bool(hint.call("has_struck")) and hint.global_position.distance_to(at) < 0.01 and art.global_position.distance_to(at) < 0.01, "%s hint and art flash at the hit centre" % s[0])
		var sprite: AnimatedSprite2D = player.get("_sprite")
		_check(String(sprite.animation).begins_with("attack_") and sprite.frame == int(SkillData.get_skill(s[0])["mechanics"]["anim_hit_frame"]), "%s: the sword-down body frame shows at the hit (frame %d)" % [s[0], sprite.frame])
		_move_key(false)
		await _tick(_ticks(s[2]) - _ticks(s[1]) + 1)
		_check(not String(sprite.animation).begins_with("attack_"), "%s: the body swing is over after %.2f s" % [s[0], s[2]])
	var quake := SkillVfx.get_layout("SK-WAR-04", "once")
	var fx := SkillVfx.play(root, "SK-WAR-04", "once", Vector2.ZERO, {"size": 170.0, "hit_times": [0.24]})
	_check(fx.frame_time(int(quake["burst"][0])) >= 0.2199, "震地 cracks do not show early (%.3f s)" % fx.frame_time(int(quake["burst"][0])))
	fx.free()
