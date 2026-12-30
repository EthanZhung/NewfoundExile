extends SceneTree

## SK-WAR-02 / 04 hit timing (DEC-333; the timed spin SK-WAR-01 has verify_warrior_whirlwind.gd): damage lands when the sword does, not on the key press.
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
var last_damage: int = 0
func _ready() -> void:
	add_to_group("enemies")
	collision_layer = 0
	collision_mask = 0
func get_combat_stats(_lv: int = -1) -> Dictionary:
	return {"level": 1, "defense": 0, "evasion": 0, "crit_resist": 0.0, "hp": hp}
func take_damage(amount: int, _kb: Vector2, _crit: bool = false, _attacker: Node = null) -> void:
	hits += 1
	last_damage = amount
"""
## slot -> [skill id, hit_sec, recover_sec, action_unlock_sec, cooldown, radius, rooted]
const SPEC := {
	"q": ["SK-WAR-02", 0.36, 0.80, 0.80, 1.5, 145.0, false],
	"r": ["SK-WAR-04", 1.0, 1.46, 1.24, 6.0, 170.0, true],
}

## Body animation of each skill (WP-008 / DEC-341).
const BODY := {"q": "sweep_", "r": "slam_"}
const DIRS8: Array[String] = ["e", "se", "s", "sw", "w", "nw", "n", "ne"]
const DIRS4: Array[String] = ["e", "w", "s", "n"]
const SWEEP_MS: Array[int] = [22, 21, 22, 22, 21, 22, 43, 44, 43, 33, 34, 33, 32, 32, 32, 32, 32, 19, 19, 18, 19, 19, 18, 19, 19, 16, 16, 17, 16, 16, 17, 16, 16]
## Start of F1-F33 in the game: continuous 33-frame draw-sword sweep over 800 ms, hit on frame 12 at 360 ms (DEC-357).
const SWEEP_AT: Array[float] = [0.0, 0.022, 0.043, 0.065, 0.087, 0.108, 0.130, 0.173, 0.217, 0.260, 0.293, 0.327, 0.360, 0.392, 0.424, 0.456, 0.488, 0.520, 0.539, 0.558, 0.576, 0.595, 0.614, 0.632, 0.651, 0.670, 0.686, 0.702, 0.719, 0.735, 0.751, 0.768, 0.784]

var game: Node2D
var world: Node2D
var player: CharacterBody2D
var dummy_script: GDScript
var _dir := Vector2.RIGHT
var _checks := 0
var _failures := 0

func _initialize() -> void:
	preload("res://scripts/skills/skill_data.gd").warrior_kit_override = "legacy" # covers the old kit; the shipped one has verify_warrior_skills_v2.gd
	_run.call_deferred()
	create_timer(300.0).timeout.connect(func():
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
	JobSystem._get_skills_config()["skills"]["SK-WAR-02"]["disabled"] = false # off in game (DEC-407); its mechanics stay covered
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
		await _test_hotbar_switch(slot)
		await _test_enemy_gone(slot)
		await _test_job_change(slot)
		await _test_kill_and_level_up(slot)
	await _test_quake_waits_for_leap()
	await _test_quake_root_and_followup()
	await _test_quake_pictures()
	await _test_quake_without_art()
	await _test_quake_auto_range()
	await _test_sweep_angles()
	_test_shared_arc_unchanged()
	await _test_hint_and_art()
	await _test_auto_battle()
	_test_sweep_frames()
	await _test_sweep_body()
	await _test_sweep_only()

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
		_check(is_equal_approx(sk["cooldown_sec"], s[4]) and is_equal_approx(sk["radius_px"], s[5]) and int(sk["hits"]) == 1, "%s cooldown, radius and hit count match the spec" % s[0])
	_check(is_equal_approx(SkillData.get_skill("SK-WAR-02")["mechanics"]["arc_degrees"], 270.0), "橫掃 covers 270 degrees")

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
	elif slot == "q":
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
	_check(anim.begins_with(BODY[slot]) and str(player.get("_sprite").animation) == anim and d.get("hits") == 0, "%s: jump, basic attack and hotbar keys do not break the swing" % s[0])
	await _tick(_ticks(s[1]) - 2)
	_check(d.get("hits") == 1, "%s still lands once after those inputs" % s[0])
	player.call("select_slot", 0)

## Damage and body art of a strike belong to the weapon held at the key press (DEC-333).
func _test_hotbar_switch(slot: String) -> void:
	var s: Array = SPEC[slot]
	var sprite: AnimatedSprite2D = player.get("_sprite")
	# An empty slot means the default weapon, so only there attack and looks stay the same afterwards.
	var items := {"nothing": {}, "another weapon": {"id": "starter_warrior", "count": 1}, "a potion": {"id": "hp_potion", "count": 1}, "an empty slot": {}}
	var hotbar: Array = player.slots
	var old: Dictionary = hotbar[2]
	var want := 0
	for what: String in items:
		await _setup()
		hotbar[2] = items[what]
		player.call("select_slot", 0)
		var attack: int = player.get_combat_stats()["attack"]
		var d := _dummy(_dir * 60.0)
		_cast(slot)
		var frames := sprite.sprite_frames
		var ok := true
		for i in range(1, _ticks(s[2])):
			if i == 3 and what != "nothing":
				player.call("select_slot", 2)
				ok = ok and (int(player.get_combat_stats()["attack"]) != attack) == (what != "an empty slot") # the switch itself is real
			await physics_frame
			seed(4242) # same rolls for every item, so equal stats give equal damage
			player._physics_process(DT)
			ok = ok and sprite.sprite_frames == frames and String(sprite.animation).begins_with(BODY[slot]) and not (player.get("_tool_sprite") as Node2D).visible
		if what == "nothing":
			want = d.get("last_damage")
			_check(ok and d.get("hits") == 1 and want > 0, "%s reference damage %d" % [s[0], want])
			continue
		_check(d.get("hits") == 1 and d.get("last_damage") == want, "%s: switching to %s before the hit keeps the damage (%d, expected %d)" % [s[0], what, d.get("last_damage"), want])
		_check(ok, "%s: switching to %s keeps the sword swing until it ends" % [s[0], what])
		await _tick(2)
		_check((sprite.sprite_frames != frames) == (what != "an empty slot") and (player.get("_tool_sprite") as Node2D).visible == (what == "a potion"), "%s: the look of %s appears after the swing" % [s[0], what])
	hotbar[2] = old
	player.call("select_slot", 0)
	await _setup()

func _test_enemy_gone(slot: String) -> void:
	var s: Array = SPEC[slot]
	await _setup()
	var freed := _dummy(_dir * 50.0)
	var leaving := _dummy(_dir * 55.0)
	var dead := _dummy(_dir * 60.0)
	var alive := _dummy(_dir * 65.0)
	_cast(slot)
	await _tick(_ticks(s[1]) - 1)
	freed.free()
	leaving.queue_free()
	dead.set("hp", 0)
	player._physics_process(DT) # no frame in between, so `leaving` is still in the tree
	_check(dead.get("hits") == 0 and leaving.get("hits") == 0 and alive.get("hits") == 1, "%s skips enemies that died or were removed before the hit and still hits the others" % s[0])

func _test_job_change(slot: String) -> void:
	var s: Array = SPEC[slot]
	await _setup()
	var d := _dummy(_dir * 60.0)
	_cast(slot)
	await _tick(_ticks(s[1]) - 1)
	player.call("set_character", "ninja")
	await _tick(30)
	var anim := String((player.get("_sprite") as AnimatedSprite2D).animation)
	_check(d.get("hits") == 0 and _hints().is_empty() and _arts().is_empty(), "%s: a job change before the hit cancels damage, hint and art" % s[0])
	_check(not bool(player.call("is_skill_swinging")) and anim.begins_with("idle_"), "%s: the new job stands normally (%s)" % [s[0], anim])

func _test_kill_and_level_up(slot: String) -> void:
	var s: Array = SPEC[slot]
	await _setup()
	player.level = 60
	player.exp = int(player.call("get_exp_to_next")) - 1
	player.call("recalculate_stats")
	var slime := (load("res://scripts/slime.gd") as GDScript).new() as Node2D
	(world.get("enemy_container") as Node).add_child(slime)
	slime.call("setup", "green", player.global_position + _dir * 50.0, world)
	slime.set_physics_process(false)
	slime.set("hp", 1)
	var d := _dummy(_dir * 60.0)
	_cast(slot)
	for i in range(_ticks(s[1]) - 1):
		await _tick()
	_check(player.level == 60 and int(slime.get("hp")) == 1, "%s: no kill before the hit" % s[0])
	# Evasion is a real roll on a slime; pick rolls that hit.
	seed(4242)
	await _tick()
	await _tick(40)
	_check(player.level == 61 and (not is_instance_valid(slime) or int(slime.get("hp")) <= 0), "%s: the hit kills the enemy and levels the player up once (Lv.%d)" % [s[0], player.level])
	_check(d.get("hits") == 1 and not bool(player.skill_executor.is_strike_pending()) and not bool(player.call("is_skill_swinging")), "%s: the level-up neither repeats nor breaks the strike" % s[0])

## The leap moves the player, so 震地 could not root it.
func _test_quake_waits_for_leap() -> void:
	await _setup()
	_dummy(_dir * 120.0)
	_check(_cast("e"), "躍擊 casts")
	await _tick(5)
	_check(not _cast("r") and not bool(player.skill_executor.is_strike_pending()), "震地 cannot start during the leap")
	# Up to here the 0.3 s cast lock blocks it too; from step 19 only the leap does.
	var late := 0
	var refused := 0
	for step in range(6, 23):
		await _tick()
		if step >= 19 and bool(player.skill_executor.is_leaping()):
			late += 1
			refused += 0 if _cast("r") or bool(player.skill_executor.is_strike_pending()) else 1
	_check(late == 4 and refused == 4, "震地 is still refused in steps 19-22, after the cast lock (%d of %d)" % [refused, late])
	_check(is_zero_approx(player.skill_caster.get_cooldown_remaining("SK-WAR-04")), "the refused 震地 costs no cooldown")
	for i in range(60):
		if not bool(player.skill_executor.is_leaping()):
			break
		await _tick()
	_check(_cast("r"), "震地 is allowed as soon as the leap has landed")
	await _tick(_ticks(1.0))

## DEC-336: hit at 1.00 s, rooted and busy until 1.24 s, standing again at 1.46 s.
func _test_quake_root_and_followup() -> void:
	await _setup()
	var d := _dummy(_dir * 40.0)
	var sprite: AnimatedSprite2D = player.get("_sprite")
	_move_key(true)
	var p0 := player.global_position
	_cast("r")
	await _tick(_ticks(1.24) - 1)
	_check(player.global_position.distance_to(p0) < 0.01 and d.get("hits") == 1, "震地 roots the player until 1.24 s, also after the hit")
	_check(not _cast("q"), "震地 allows no other skill before 1.24 s")
	player.call("_do_primary_action", d.global_position)
	player.call("trigger_jump")
	_check(String(sprite.animation).begins_with("slam_"), "震地 allows no basic attack or jump before 1.24 s")
	await _tick(4)
	_check(player.global_position.distance_to(p0) > 1.0 and String(sprite.animation).begins_with("walk_"), "from 1.24 s the player walks (%.1f px, %s)" % [player.global_position.distance_to(p0), sprite.animation])
	_move_key(false)
	_check(d.get("hits") == 1, "震地 hit once so far")
	_check(_cast("q"), "橫掃 can follow from 1.24 s")
	await _setup()
	d = _dummy(_dir * 40.0)
	_cast("r")
	await _tick(_ticks(1.24))
	player.call("_do_primary_action", d.global_position)
	await _tick(_ticks(0.15) + 1)
	_check(d.get("hits") == 2 and (String(sprite.animation).begins_with("attack_") or String(sprite.animation).begins_with("combo")), "a basic attack can follow from 1.24 s")
	await _setup()
	_cast("r")
	await _tick(_ticks(1.46) - 1)
	_check(String(sprite.animation).begins_with("slam_") and sprite.frame == 10, "standing still, the last picture stays until 1.46 s")
	await _tick(2)
	_check(String(sprite.animation).begins_with("idle_"), "then the player stands normally")

## Every direction and gender: nothing but sparks on the fist before the hit, cracks where the fist
## meets the ground in the very step that deals the damage, and they stay there.
func _test_quake_pictures() -> void:
	const BODY_AT := [0.0, 0.18, 0.36, 0.54, 0.72, 0.90, 1.0, 1.06, 1.24, 1.31, 1.39]
	const ART_AT := [0.0, 0.18, 0.36, 0.54, 0.72, 0.90]
	var sprite: AnimatedSprite2D = player.get("_sprite")
	for g: String in ["male", "female"]:
		for dir: String in DIRS8:
			await _setup()
			player.call("set_character", "warrior", g)
			player.level = 100
			player.job_tier = 4
			player.unlocked_skill_ids = JobSystem.expected_unlocked_skills("warrior", 4)
			player.set("_facing", dir)
			var d := _dummy(Vector2(20, 10))
			_cast("r")
			var arts := _arts()
			var hint: Node2D = _hints()[0]
			var fist := SkillVfx.get_fist_points("SK-WAR-04", g, dir)
			var bad: Array[String] = []
			if arts.size() != 2 or arts[0].z_index >= 3 or arts[1].z_index <= 5 or (fist["charge"] as Array).size() != 6:
				bad.append("layers")
			var feet := player.global_position
			var hit_at: Vector2 = feet + Vector2(fist["hit"][0], fist["hit"][1])
			for step in range(1, _ticks(1.46)):
				await _tick()
				var t := step * DT + 0.0001
				var want := 0
				for i in range(BODY_AT.size()):
					want = i if t >= BODY_AT[i] else want
				if sprite.animation != "slam_" + dir or sprite.frame != want:
					bad.append("%.3f body %s %d" % [t, sprite.animation, sprite.frame])
				if step < 60:
					var f := 0
					for i in range(ART_AT.size()):
						f = i if t >= ART_AT[i] else f
					var at: Vector2 = feet + Vector2(fist["charge"][f][0], fist["charge"][f][1])
					if arts.any(func(a: Node2D) -> bool: return a.get_frame() != f or a.global_position.distance_to(at) > 0.01) or d.get("hits") != 0 or bool(hint.call("has_struck")):
						bad.append("%.3f charge" % t)
				elif step == 60:
					if arts.any(func(a: Node2D) -> bool: return a.get_frame() != 6 or not a.visible or a.global_position.distance_to(hit_at) > 0.01) or d.get("hits") != 1:
						bad.append("hit")
				for a: Variant in arts:
					if step > 60 and is_instance_valid(a) and (a as Node2D).global_position.distance_to(hit_at) > 0.01:
						bad.append("%.3f cracks moved" % t)
			_check(bad.is_empty(), "%s %s: sparks on the fist, cracks and damage only when it lands (bad %s)" % [g, dir, str(bad.slice(0, 4))])
	player.call("set_character", "warrior", "male")
	# The back layer holds the ground: it must be empty in all six charging pictures.
	var sheet := SkillVfx.get_sheet("SK-WAR-04", "slam_back").get_image()
	var clip := SkillVfx.get_clip("SK-WAR-04", "slam_back")
	var cell := Vector2i(clip["cell"][0], clip["cell"][1])
	var empty := true
	for i in range(6):
		empty = empty and sheet.get_region(Rect2i(Vector2i(i % int(clip["cols"]), i / int(clip["cols"])) * cell, cell)).is_invisible()
	_check(empty, "no cracks or ring in the pictures before the hit")
	_check(Array(clip["starts_ms"]).slice(0, 8) == [0.0, 180.0, 360.0, 540.0, 720.0, 900.0, 1000.0, 1060.0], "the art keeps the delivered times")

## Without the slam art the old swing plays with the new timing.
func _test_quake_without_art() -> void:
	await _setup()
	var sprite: AnimatedSprite2D = player.get("_sprite")
	var whole := sprite.sprite_frames
	sprite.sprite_frames = _plain_sword_frames("male")
	SkillVfx.set_enabled(false)
	var d := _dummy(_dir * 60.0)
	_cast("r")
	await _tick(59)
	var ok: bool = d.get("hits") == 0 and String(sprite.animation).begins_with("attack_") and sprite.frame < 4
	await _tick()
	_check(ok and d.get("hits") == 1 and sprite.frame == 4, "without its art 震地 uses the sword swing and still lands at 1.00 s")
	SkillVfx.set_enabled(true)
	sprite.sprite_frames = whole
	await _tick(40)

## Auto-battle uses the slow 震地 only on targets that cannot leave the circle within the second.
func _test_quake_auto_range() -> void:
	var ab: Object = player.get("auto_battle")
	for case: Array in [[100.0, false], [66.0, true]]:
		await _setup()
		for slot: String in ["Q", "W", "E"]:
			ab.call("set_filter", "skill_slots", slot, false)
		var d := _dummy(_dir * case[0])
		ab.call("_tick_skills", d, DT)
		var pending: bool = player.skill_executor.is_strike_pending()
		_check(pending == case[1], "auto-battle %s 震地 on a target %.0f px away" % ["uses" if case[1] else "keeps", case[0]])
		if pending:
			for i in range(60):
				d.global_position += _dir * 108.0 * DT # the fastest monster, running straight away
				await _tick()
			_check(d.get("hits") == 1, "and it still hits when that target runs away at once")
		for slot: String in ["Q", "W", "E"]:
			ab.call("set_filter", "skill_slots", slot, true)

func _test_sweep_angles() -> void:
	# Diagonal and odd aims included; distance is fixed well inside the radius.
	for aim_deg: float in [0.0, 45.0, 135.0, 200.0, 270.0, 333.0]:
		await _setup()
		var aim := Vector2.RIGHT.rotated(deg_to_rad(aim_deg))
		var expect := {135.0: 1, -135.0: 1, 136.0: 0, -136.0: 0, 0.0: 1, 180.0: 0}
		var ds := {}
		for a: float in expect:
			ds[a] = _dummy(aim.rotated(deg_to_rad(a)) * 90.0)
		var back5 := _dummy(-aim * 5.0)
		var back6 := _dummy(-aim * 6.0)
		var same := _dummy(Vector2.ZERO)
		_cast("q", aim)
		# Turning the mouse after the key press must not turn the sweep.
		player.skill_aim_override = player.global_position - aim * 80.0
		await _tick(_ticks(0.36))
		var bad: Array = []
		for a: float in expect:
			if ds[a].get("hits") != expect[a]:
				bad.append(a)
		_check(bad.is_empty(), "橫掃 aimed at %d deg hits 135 deg on both sides, not 136 deg or straight behind (wrong: %s)" % [int(aim_deg), str(bad)])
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
	ab.call("set_filter", "skill_slots", "W", false) # the held spin has its own test
	ab.call("set_enabled", true)
	await _tick(400)
	ab.call("set_enabled", false)
	ab.call("set_filter", "skill_slots", "E", true)
	ab.call("set_filter", "skill_slots", "W", true)
	player.engine_skill_cast.disconnect(on_cast)
	player.status_message.disconnect(on_msg)
	var ok := log.size() >= 4
	for i in range(log.size()):
		ok = ok and log[i].begins_with("cast " if i % 2 == 0 else "land ")
	_check(ok and d.get("hits") > 3, "auto-battle casts Q / R and each one lands before the next (%s)" % ", ".join(log))

func _test_hint_and_art() -> void:
	for slot: String in SPEC:
		var s: Array = SPEC[slot]
		await _setup()
		var aim := Vector2(1, -1).normalized()
		_move_key(true)
		_cast(slot, aim)
		var hints := _hints()
		var arts := _arts()
		_check(hints.size() == 1 and arts.size() == (2 if slot == "r" else 1), "%s has one range hint and its art" % s[0])
		if hints.size() != 1 or arts.is_empty():
			continue
		var hint: Node2D = hints[0]
		var art: Node2D = arts[0]
		var bright := 6 if slot == "r" else 12
		_check(is_equal_approx(art.frame_time(bright), s[1]), "%s: the bright frame of the art is pinned to %.2f s" % [s[0], s[1]])
		_check(is_equal_approx(hint.get("radius"), s[5]), "%s hint uses the hit radius" % s[0])
		if slot == "q":
			_check(hint.get("flash_shape") == "cone" and (hint.get("cone_dir") as Vector2).is_equal_approx(aim) and is_equal_approx(hint.get("cone_half_angle"), deg_to_rad(135.0)), "橫掃 hint is the same 270 degree fan as the hit test")
			_check((art.get("_starts") as Array).size() - 1 == 33 and art.z_index == 6, "橫掃 art uses the 33-frame body-aligned sweep VFX")
		else:
			_check(hint.get("flash_shape") == "ring", "%s hint is a full circle" % s[0])
		await _tick(_ticks(s[1]) - 1)
		if slot == "q":
			_check(art.get_frame() < 12, "橫掃 art stays before the hit frame before 170 ms (frame %d)" % art.get_frame())
		elif slot == "r":
			_check(bool(hint.get("quiet")), "震地 shows no range circle before the hit")
		_check(not bool(hint.call("has_struck")), "%s hint has not flashed before the hit" % s[0])
		var at := player.global_position # the next step lands the hit before it moves the player
		var body_off: Vector2 = (player.get("_sprite") as Node2D).position
		await _tick()
		_check(bool(hint.call("has_struck")) and hint.global_position.distance_to(at) < 0.01 and (slot == "r" or art.global_position.distance_to(at + body_off) < 0.01), "%s hint and art flash at the hit centre" % s[0])
		_check(is_equal_approx(art.get("_windup_alpha"), 1.0), "%s art is at full brightness on the damage step" % s[0])
		var sprite: AnimatedSprite2D = player.get("_sprite")
		_check(String(sprite.animation).begins_with(BODY[slot]) and sprite.frame == int(SkillData.get_skill(s[0])["mechanics"]["body_clip_hit_frame"]), "%s: the sword-down body frame shows at the hit (frame %d)" % [s[0], sprite.frame])
		_move_key(false)
		await _tick(_ticks(s[2]) - _ticks(s[1]) + 1)
		_check(not String(sprite.animation).begins_with(BODY[slot]), "%s: the body swing is over after %.2f s" % [s[0], s[2]])

# -------------------------------------------------------------------------------------------
# 橫掃 body clip (WP-008)
# -------------------------------------------------------------------------------------------

func _sweep_config() -> Dictionary:
	return (load("res://scripts/equipment/weapon_hold_styles.gd") as GDScript).armed_set_for("warrior", "weapon_warrior_greatsword")

## The armed set as it is on disk, without the sweep clips.
func _plain_sword_frames(g: String) -> SpriteFrames:
	return ResourceLoader.load(str(_sweep_config()["frames"]) % g, "", ResourceLoader.CACHE_MODE_IGNORE) as SpriteFrames

func _test_sweep_frames() -> void:
	var art: Node = root.get_node("PixelArt")
	var cfg := _sweep_config()
	# This checks the files of the normal set; verify_hd_character compares the 2x set with it (DEC-386).
	art.hd_art = {"characters": false}
	for g: String in ["male", "female"]:
		var sf: SpriteFrames = art.get_armed_sprite_frames(cfg["frames"], g, cfg["skill_frames"])
		var plain := _plain_sword_frames(g)
		var bad: Array = []
		for d: String in DIRS4:
			var anim := "sweep_" + d
			if not sf.has_animation(anim) or sf.get_frame_count(anim) != 33 or sf.get_animation_loop(anim):
				bad.append(anim)
				continue
			for i in range(33):
				var tex := sf.get_frame_texture(anim, i)
				var ms := roundi(sf.get_frame_duration(anim, i) / sf.get_animation_speed(anim) * 1000.0)
				if tex == null or tex.get_size() != Vector2(110, 99) or ms != SWEEP_MS[i] \
						or tex.resource_path != "res://assets/characters/v2/warrior/%s_sword_sweep/%s_%d.png" % [g, anim, i]:
					bad.append("%s_%d" % [anim, i])
		for diag: String in ["ne", "nw", "se", "sw"]:
			if sf.has_animation("sweep_" + diag):
				bad.append("stale_" + diag)
		_check(bad.is_empty(), "%s: 4 sweep directions x 33 continuous frames, 110x99, 800 ms total (bad: %s)" % [g, str(bad)])
		var same := not plain.has_animation("sweep_e") and Array(sf.get_animation_names()).filter(func(n: String) -> bool: return not n.begins_with("whirl") and not n.begins_with("slam") and not n.begins_with("combo") and not n.begins_with("art_")).size() == plain.get_animation_names().size() + 4
		for anim: StringName in plain.get_animation_names():
			for i in range(plain.get_frame_count(anim)):
				same = same and sf.get_frame_texture(anim, i) == plain.get_frame_texture(anim, i)
		_check(same, "%s: every other armed animation is untouched" % g)
		# The drawn boots, not the lowest pixel: a lowered sword tip reaches below them.
		var off: Array = []
		for d: String in DIRS4:
			var rest := _boot_row(sf.get_frame_texture("attack_" + d, 0))
			for i in range(33):
				if absi(_boot_row(sf.get_frame_texture("sweep_" + d, i)) - rest) > 2:
					off.append("%s_%d" % [d, i])
		_check(off.is_empty(), "%s: boots stand on the same line as the normal swing across all 33 frames (off: %s)" % [g, str(off)])
	art.hd_art = {} # as configured

## Lowest row with several boot-brown pixels.
func _boot_row(tex: Texture2D) -> int:
	var img := tex.get_image()
	for y in range(img.get_height() - 1, 0, -1):
		var n := 0
		for x in range(img.get_width()):
			var c := img.get_pixel(x, y)
			if c.a > 0.7 and c.r > c.b + 0.08 and c.r < 0.6:
				n += 1
		if n >= 4:
			return y
	return 0

func _test_sweep_body() -> void:
	for g: String in ["male", "female"]:
		var bad: Array = []
		for k in range(8):
			await _setup()
			player.call("set_character", "warrior", g)
			player.job_tier = 4
			player.unlocked_skill_ids = JobSystem.expected_unlocked_skills("warrior", 4)
			player.call("recalculate_stats")
			var d := _dummy(Vector2.RIGHT.rotated(TAU * k / 8.0) * 60.0)
			var moving := k % 2 == 1 # odd directions are cast on the run, with another walk direction
			if moving:
				_move_key(true)
				await _tick(5)
				d.global_position = player.global_position + Vector2.RIGHT.rotated(TAU * k / 8.0) * 60.0
			var sprite: AnimatedSprite2D = player.get("_sprite")
			var aim_vec := Vector2.RIGHT.rotated(TAU * k / 8.0)
			var want: String = "sweep_" + str(player.call("vec_to_dir4", aim_vec, DIRS8[k]))
			_cast("q", aim_vec)
			var seen: Array[int] = [sprite.frame]
			var ok := sprite.animation == want and sprite.frame == 0
			for i in range(1, 48):
				await _tick()
				var t := i * DT + 0.00001
				var expect := 0
				for f in range(33):
					if t >= SWEEP_AT[f]:
						expect = f
				ok = ok and sprite.animation == want and sprite.frame == expect and (sprite.frame >= 12) == (d.get("hits") == 1)
				if not seen.has(sprite.frame):
					seen.append(sprite.frame)
			await _tick(2)
			ok = ok and seen.size() >= 32 and seen.has(0) and seen.has(12) and seen.has(31) and String(sprite.animation).begins_with("walk_" if moving else "idle_") and sprite.is_playing()
			_move_key(false)
			if not ok:
				bad.append("%s %s" % [want, str(seen)])
		_check(bad.is_empty(), "%s: all 8 aims map to 4 cardinal 33f continuous sweeps over 800 ms, frame 12 hits at 360 ms with no freeze, then idle / walk (bad: %s)" % [g, str(bad)])
	await _setup()
	player.call("set_character", "warrior", "male")

func _test_sweep_only() -> void:
	var sprite: AnimatedSprite2D = player.get("_sprite")
	for slot: String in ["w", "r", "e", "basic"]:
		await _setup()
		var d := _dummy(_dir * 60.0)
		if slot == "basic":
			player.call("_do_primary_action", d.global_position)
		else:
			_check(_cast(slot), "%s casts" % slot.to_upper())
		var used := false
		for i in range(45):
			await _tick()
			used = used or String(sprite.animation).begins_with("sweep_")
		_check(not used, "%s never plays the sweep clip" % slot)
	var owners: Array = SkillData.get_all_skills().keys().filter(func(sid: Variant) -> bool:
		return str(SkillData.get_mech(SkillData.get_skill(str(sid)), "body_clip", "")) != "")
	owners.sort()
	_check(owners == ["SK-DRU-02", "SK-DRU-03", "SK-DRU-04", "SK-DRU-05", "SK-LAN-01", "SK-LAN-02", "SK-LAN-03", "SK-LAN-04", "SK-NIN-01", "SK-NIN-03", "SK-NIN-04", "SK-WAR-01", "SK-WAR-02", "SK-WAR-04"], "only the four druid and four lancer skills, 雙重打擊, 連鎖手里劍, 閃現打擊, 旋風斬, 橫掃 and 震地 ask for their own body clip (%s)" % str(owners))
	# A basic attack right after the sweep starts from the first swing frame.
	await _setup()
	_cast("q")
	await _tick(_ticks(0.80) + 1)
	player.call("_do_primary_action", player.global_position + _dir * 50.0)
	_check((String(sprite.animation).begins_with("combo1_") and sprite.frame == 0) or (String(sprite.animation).begins_with("attack_") and sprite.frame == 1), "a basic attack after the sweep starts with its wind-up")
	# Missing art: the normal swing is used and the hit still lines up.
	await _setup()
	var full := sprite.sprite_frames
	sprite.sprite_frames = _plain_sword_frames("male")
	var d2 := _dummy(_dir * 60.0)
	_cast("q")
	await _tick(_ticks(0.36))
	_check(String(sprite.animation).begins_with("attack_") and sprite.frame == 3 and d2.get("hits") == 1, "without sweep art 橫掃 falls back to the normal swing")
	sprite.sprite_frames = full
	_check(root.get_node("PixelArt").get_armed_sprite_frames(_sweep_config()["frames"], "male", "res://no_such/%s.tres") != null, "a missing clip file does not break the armed set")
