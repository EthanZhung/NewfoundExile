extends SceneTree

## SK-WAR-01 旋風斬 as a timed spin on W, and 橫掃 on Q. The player is stepped by hand, so every
## time is exact; the important tests run with 60 and 144 steps per second.

const JobSystem = preload("res://scripts/core/job_system.gd")
const SkillData = preload("res://scripts/skills/skill_data.gd")
const SkillVfx = preload("res://scripts/skills/skill_vfx.gd")
const Saves = preload("res://scripts/save_manager.gd")

const SID := "SK-WAR-01"
const WINDUP := 0.18
const LAP := 0.48
const STEP := 0.06
const RECOVER := 0.22
const SPIN_SEC := 7.0
const LONGEST := WINDUP + SPIN_SEC
const COOLDOWN := 1.5
const DIRS: Array[String] = ["s", "sw", "w", "nw", "n", "ne", "e", "se"]
const DUMMY_SRC := """extends CharacterBody2D
var hp: int = 100000000
var max_hp: int = 100000000
var hits: Array = []
var clock: Callable
func _ready() -> void:
	add_to_group("enemies")
	collision_layer = 0
	collision_mask = 0
func get_combat_stats(_lv: int = -1) -> Dictionary:
	return {"level": 1, "defense": 0, "evasion": 0, "crit_resist": 10.0, "hp": hp}
func take_damage(amount: int, kb: Vector2, crit: bool = false, _attacker: Node = null) -> void:
	hits.append({"t": clock.call(), "amount": amount, "kb": kb.length(), "crit": crit})
"""

var game: Node2D
var world: Node2D
var player: CharacterBody2D
var dummy_script: GDScript
var _dt := 1.0 / 60.0
var _t := 0.0
var _dir := Vector2.RIGHT
var _checks := 0
var _failures := 0

func _initialize() -> void:
	preload("res://scripts/skills/skill_data.gd").warrior_kit_override = "legacy" # covers the old kit; the shipped one has verify_warrior_skills_v2.gd
	_run.call_deferred()
	create_timer(400.0).timeout.connect(func():
		printerr("[FAIL] verify_warrior_whirlwind timed out")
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
	Saves.save_path = "user://verify_whirlwind_%d.json" % stamp
	Saves.account_path = "user://verify_whirlwind_account_%d.json" % stamp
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
	_pick_open_direction()

	_test_config()
	_test_old_saves()
	for fps: int in [60, 144]:
		_dt = 1.0 / fps
		print("--- %d steps per second" % fps)
		await _test_tap()
		await _test_start_directions()
		await _test_toggle()
		await _test_stop_moments()
		await _test_full_hold()
		await _test_moving()
		await _test_full_loop()
	_dt = 1.0 / 60.0
	await _test_interrupts()
	await _test_focus_loss()
	await _test_blocked_actions()
	await _test_leap()
	await _test_hotbar_switch()
	_test_pictures()
	await _test_body_and_art()
	await _test_missing_art()
	await _test_auto_battle()
	await _test_real_monsters()

	_cleanup()
	print("VERIFY_WARRIOR_WHIRLWIND %d checks, %d failures" % [_checks, _failures])
	quit(0 if _failures == 0 else 1)

# -------------------------------------------------------------------------------------------
# Helpers
# -------------------------------------------------------------------------------------------

func _pick_open_direction() -> void:
	for d: Vector2 in [Vector2.RIGHT, Vector2.LEFT, Vector2.DOWN, Vector2.UP]:
		var ok := true
		for step in range(0, 14):
			ok = ok and bool(world.call("is_cell_walkable_for_bot", world.call("world_to_tile", player.global_position + d * (step * 16.0))))
		if ok:
			_dir = d
			return

func _move_key(on: bool) -> void:
	var action: String = {Vector2.RIGHT: "move_right", Vector2.LEFT: "move_left", Vector2.DOWN: "move_down", Vector2.UP: "move_up"}[_dir]
	if on:
		Input.action_press(action)
	else:
		Input.action_release(action)

## One step of the game, `_t` = time since the cast.
func _tick(n: int = 1) -> void:
	for i in range(n):
		_t += _dt
		player._physics_process(_dt)
	await physics_frame

func _tick_until(t: float) -> void:
	while _t < t - 0.0001:
		await _tick(mini(12, ceili((t - _t - 0.0001) / _dt)))

func _setup(gender: String = "male", tier: int = 4) -> void:
	_move_key(false)
	for e in get_nodes_in_group("enemies"):
		e.free()
	for c in (world.get("projectile_container") as Node).get_children():
		c.free()
	player.set("_is_dead", false)
	player.ui_modal_open = false
	player.transition_locked = false
	player.skill_hold_override = false
	player.skill_aim_override = Vector2.INF
	player.call("set_character", "warrior", gender)
	player.level = 100
	player.job_tier = tier
	player.unlocked_skill_ids = JobSystem.expected_unlocked_skills("warrior", tier)
	player.equipment_slots["weapon"] = null
	player.call("select_slot", 0)
	player.call("recalculate_stats")
	player.hp = player.max_hp
	player.set("_invuln_timer", 0.0)
	player.set("_action_cd", 0.0)
	player.skill_caster.reset_all()
	player.call("clear_mouse_move_target")
	player.call("teleport_to", world.call("get_spawn_world_pos"))
	player.set("_facing", "s")
	await _tick(2)

func _dummy(offset: Vector2) -> Node2D:
	var d := CharacterBody2D.new()
	d.set_script(dummy_script)
	d.set("clock", func() -> float: return _t)
	(world.get("enemy_container") as Node).add_child(d)
	d.global_position = player.global_position + offset
	return d

## Direction `i` of DIRS as a vector (clockwise on screen).
static func _vec(i: int) -> Vector2:
	return Vector2.DOWN.rotated(TAU * i / 8.0)

func _press() -> bool:
	_t = 0.0
	return bool(player.call("try_use_skill_slot", "w"))

func _stop_manual() -> void:
	if _spinning():
		_check(bool(player.call("try_use_skill_slot", "w")), "manual W accepts a second press")

func _spinning() -> bool:
	return not (player.skill_executor.get_channel_skill() as Dictionary).is_empty()

## Steps until the sword stops and returns that time.
func _wait_stop() -> float:
	while _spinning() and _t < 12.0:
		await _tick()
	return _t

func _cd() -> float:
	return float(player.skill_caster.get_cooldown_remaining(SID))

func _sprite() -> AnimatedSprite2D:
	return player.get("_sprite")

# -------------------------------------------------------------------------------------------
# Data
# -------------------------------------------------------------------------------------------

func _test_config() -> void:
	var w := SkillData.get_skill(SID)
	var q := SkillData.get_skill("SK-WAR-02")
	_check(SkillData.get_skill_id_for_slot("warrior", "Q") == "SK-WAR-02" and SkillData.get_skill_id_for_slot("warrior", "W") == SID, "Q is 橫掃 and W is 旋風斬")
	_check(int(q["unlock_tier"]) == 1 and int(w["unlock_tier"]) == 2 and SkillData.validate_all().is_empty(), "橫掃 unlocks first, 旋風斬 second; all skill data is valid (%s)" % str(SkillData.validate_all()))
	_check(is_equal_approx(q["damage_mult"], 2.0) and is_equal_approx(q["cooldown_sec"], 1.5) and is_equal_approx(q["mechanics"]["arc_degrees"], 270.0) \
		and is_equal_approx(q["mechanics"]["hit_sec"], 0.36) and is_equal_approx(q["mechanics"]["recover_sec"], 0.80), "橫掃 uses the new cooldown and preserves damage, angle and slowed timing")
	_check(is_equal_approx(SkillData.get_skill("SK-WAR-03")["cooldown_sec"], 3.5) and is_equal_approx(SkillData.get_skill("SK-WAR-04")["cooldown_sec"], 6.0), "E and R cooldowns are halved")
	var m: Dictionary = w["mechanics"]
	_check(is_equal_approx(w["damage_mult"], 1.8) and is_equal_approx(m["repeat_damage_mult"], 0.7) and is_equal_approx(w["radius_px"], 108.0), "旋風斬: 1.8x first lap, 0.7x later laps, 108 px")
	_check(is_equal_approx(w["tick_interval_sec"], LAP) and is_equal_approx(m["windup_sec"], WINDUP) and is_equal_approx(m["recover_sec"], RECOVER) \
		and is_equal_approx(w["max_channel_sec"], SPIN_SEC) and is_equal_approx(w["cooldown_sec"], COOLDOWN) and w["cooldown_trigger"] == "on_release", "旋風斬 timing is configured")

func _test_old_saves() -> void:
	var cases := [[1, ["SK-WAR-01"], ["SK-WAR-02"]], [2, ["SK-WAR-01", "SK-WAR-02"], ["SK-WAR-01", "SK-WAR-02"]], [4, ["SK-WAR-01", "SK-WAR-02", "SK-WAR-03", "SK-WAR-04"], ["SK-WAR-01", "SK-WAR-02", "SK-WAR-03", "SK-WAR-04"]]]
	for c: Array in cases:
		var out: Array = JobSystem.sanitize_job_state("warrior", c[0], c[1])["unlocked_skill_ids"]
		out.sort()
		_check(out == c[2], "an old tier %d save gets the new order (%s)" % [c[0], str(out)])
	# Through the real load path of the player.
	player.call("set_character", "warrior")
	player.level = 10
	player.job_tier = 1
	player.unlocked_skill_ids.assign(["SK-WAR-02"])
	var data: Dictionary = player.call("export_account_character", {"name": "x", "gender": "male"})
	data["unlocked_skill_ids"] = ["SK-WAR-01"] # as an older version wrote it
	player.call("apply_account_character", data)
	_check(player.unlocked_skill_ids.has("SK-WAR-02") and not player.unlocked_skill_ids.has(SID) and player.job_tier == 1, "loading an old one-advancement save swaps the skill at once (%s)" % str(player.unlocked_skill_ids))
	# Auto-battle checkboxes of version 1 follow the skill, not the key.
	var ab: Object = player.get("auto_battle")
	data["auto_battle"] = {"settings_version": 1, "skill_slots": {"Q": false, "W": true, "E": true, "R": true}}
	player.call("apply_account_character", data)
	var flags: Dictionary = ab.get("settings")["skill_slots"]
	_check(flags["Q"] and not flags["W"], "an old warrior save keeps 旋風斬 unticked on its new key")
	data = player.call("export_account_character", data)
	player.call("apply_account_character", data)
	flags = ab.get("settings")["skill_slots"]
	_check(flags["Q"] and not flags["W"], "saving and loading again does not swap the checkboxes back")
	ab.call("load_from_save", {"settings_version": 1, "skill_slots": {"Q": false, "W": true}}, "lancer")
	flags = ab.get("settings")["skill_slots"]
	_check(not flags["Q"] and flags["W"], "other jobs keep their checkboxes")
	ab.call("load_from_save", null)
	player.level = 30
	_check(bool(player.call("advance_job", "warrior", 2)) and player.unlocked_skill_ids.has(SID), "the second advancement then unlocks 旋風斬")

# -------------------------------------------------------------------------------------------
# Timing and damage
# -------------------------------------------------------------------------------------------

func _test_tap() -> void:
	await _setup()
	var ds: Array = []
	for i in range(8):
		ds.append(_dummy(_vec(i) * 80.0))
	var edge := _dummy(Vector2.UP * 119.0)
	var outside := _dummy(Vector2.UP * 122.0)
	_check(_press(), "W casts 旋風斬")
	_stop_manual()
	_check(player.skill_caster.get_state(SID) == "channeling" and _cd() == 0.0, "no cooldown while the sword turns")
	await _tick_until(WINDUP)
	_check(ds.all(func(d: Node2D) -> bool: return d.get("hits").is_empty()), "nothing is hit during the 0.10 s wind-up")
	var stop := await _wait_stop()
	_check(stop >= WINDUP + LAP - 0.0001 and stop < WINDUP + LAP + _dt, "a second press during wind-up completes one lap and stops at %.3f s" % stop)
	_check(absf(_cd() - COOLDOWN) < 0.0001, "the 1.5 s cooldown starts when the sword stops (%.3f)" % _cd())
	var bad: Array = []
	for i in range(8):
		var hits: Array = ds[i].get("hits")
		# The sword is drawn towards direction i from WINDUP + i * STEP on, for one STEP.
		var from := WINDUP + i * STEP
		if hits.size() != 1 or hits[0]["t"] < from - 0.0001 or hits[0]["t"] > from + STEP + _dt:
			bad.append("%s %s" % [DIRS[i], str(hits)])
	_check(bad.is_empty(), "each enemy is hit once, while the sword points at it (bad: %s)" % str(bad))
	_check(edge.get("hits").size() == 1 and outside.get("hits").is_empty(), "the range stays 108 px plus the body")
	_check(bool(player.skill_executor.is_spinning()) and not bool(player.call("try_use_skill_slot", "q")), "the 0.14 s recovery still blocks other skills")
	await _tick_until(WINDUP + LAP + RECOVER + _dt)
	_check(not bool(player.skill_executor.is_spinning()) and String(_sprite().animation).begins_with("idle_"), "the player stands normally after the recovery")
	_check(not _press(), "W is refused during the cooldown")
	_stop_manual()
	player.skill_caster.tick(COOLDOWN)
	_check(_press(), "W works again after 1.5 s")
	_stop_manual()
	await _wait_stop()

func _test_start_directions() -> void:
	var bad: Array = []
	for start in range(8):
		await _setup()
		player.set("_facing", DIRS[start])
		var ds: Array = []
		for i in range(8):
			ds.append(_dummy(_vec(i) * 70.0))
		_press()
		_stop_manual()
		await _wait_stop()
		var order: Array = range(8)
		order.sort_custom(func(a: int, b: int) -> bool: return ds[a].get("hits")[0]["t"] < ds[b].get("hits")[0]["t"])
		if order.map(func(i: int) -> int: return posmod(i - start, 8)) != range(8) or player.get("_facing") != DIRS[start]:
			bad.append([DIRS[start], order, player.get("_facing")])
	_check(bad.is_empty(), "the turn starts and ends at the way the player faces, clockwise S-SW-W-NW-N-NE-E-SE (bad: %s)" % str(bad))

func _test_toggle() -> void:
	await _setup()
	var ds := [_dummy(Vector2.DOWN * 60.0), _dummy(Vector2.RIGHT * 60.0), _dummy(Vector2(0, 0)), _dummy(Vector2(-50, -50))]
	var atk := int(player.get_combat_stats()["attack"])
	_press()
	await _tick_until(2.0)
	_check(_spinning() and _cd() == 0.0, "a tap without holding still spins after 2 s")
	_stop_manual()
	var stop := await _wait_stop()
	_check(stop <= 2.0 + STEP + _dt + 0.0001, "the sword stops at most one direction after the second press (%.3f s)" % (stop - 2.0))
	var laps := (stop - WINDUP) / LAP
	var ok := true
	for d: Node2D in ds:
		var hits: Array = d.get("hits")
		ok = ok and hits.size() >= int(laps) and hits.size() <= ceili(laps)
		for i in range(hits.size()):
			var lap_t: float = hits[i]["t"] - WINDUP - i * LAP
			ok = ok and lap_t > -0.0001 and lap_t < LAP + _dt
			var expect := int(floor(atk * (1.8 if i == 0 else 0.7)))
			ok = ok and not hits[i]["crit"] and absi(hits[i]["amount"] - expect) <= 1
			ok = ok and (hits[i]["kb"] < 60.0 or i == 0)
	_check(ok, "one hit per lap: 1.8x, then 0.7x with a weak push (%.2f laps, hits %s)" % [laps, str(ds.map(func(d: Node2D) -> int: return d.get("hits").size()))])
	var counts := ds.map(func(d: Node2D) -> int: return d.get("hits").size())
	await _tick(60)
	_check(counts == ds.map(func(d: Node2D) -> int: return d.get("hits").size()), "no hits after the stop")

func _test_stop_moments() -> void:
	var bad: Array = []
	for r: float in [0.05, 0.2, 0.43, 0.5, 0.75, 0.9, 1.13]:
		await _setup()
		_press()
		await _tick_until(r)
		var at := _t
		_stop_manual()
		var stop := await _wait_stop()
		var want := WINDUP + maxf(LAP, ceilf((at - WINDUP) / STEP - 0.001) * STEP)
		if stop < want - 0.0001 or stop > want + _dt + 0.0001:
			bad.append([r, stop, want])
	_check(bad.is_empty(), "every second press finishes at the next direction, never before one lap (bad: %s)" % str(bad))

func _test_full_hold() -> void:
	await _setup()
	var first := _dummy(Vector2.DOWN * 60.0)
	var last := _dummy(_vec(7) * 60.0)
	Input.action_press("skill_w")
	_press()
	var stop := await _wait_stop()
	_check(absf(stop - LONGEST) < _dt + 0.0001, "a held key gives seven full seconds after wind-up (%.3f)" % stop)
	_check(absf(_cd() - COOLDOWN) < 0.0001, "the cooldown starts at that moment")
	_check(first.get("hits").size() == 15 and last.get("hits").size() == 14, "7 s are 14.583 laps (%d / %d hits)" % [first.get("hits").size(), last.get("hits").size()])
	await _tick_until(LONGEST + 3.5)
	_check(not _spinning() and first.get("hits").size() == 15, "the key still held does not start a new spin")
	Input.action_release("skill_w")

func _test_moving() -> void:
	await _setup()
	_move_key(true)
	await _tick_until(_t + 0.4)
	var from := player.global_position
	_t = 0.0
	await _tick_until(0.5)
	var plain := player.global_position.distance_to(from)
	await _setup()
	_move_key(true)
	await _tick_until(_t + 0.4)
	var ahead := _dummy(_dir * 200.0)
	var behind := _dummy(-_dir * 100.0)
	from = player.global_position
	_press()
	await _tick_until(0.5)
	var spun := player.global_position.distance_to(from)
	_check(absf(spun - plain) < 1.0 and plain > 40.0, "walking speed is unchanged while turning (%.1f px, normal %.1f px)" % [spun, plain])
	while player.global_position.distance_to(from) < 110.0 and _t < 3.0:
		await _tick()
	await _tick_until(_t + LAP)
	var n: int = behind.get("hits").size()
	await _tick_until(_t + LAP)
	_check(ahead.get("hits").size() >= 1 and behind.get("hits").size() == n and n <= 2, "the hit circle moves with the player's feet (ahead %d, behind %d)" % [ahead.get("hits").size(), n])
	_move_key(false)
	_stop_manual()
	await _wait_stop()

# -------------------------------------------------------------------------------------------
# Interruptions
# -------------------------------------------------------------------------------------------

func _test_interrupts() -> void:
	for reason: String in ["ui", "transition", "death", "scene", "job"]:
		for at: float in [0.05, 0.6]:
			await _setup()
			var d := _dummy(Vector2.DOWN * 60.0)
			_press()
			await _tick_until(at)
			var n: int = d.get("hits").size()
			match reason:
				"ui":
					player.ui_modal_open = true
				"transition":
					player.transition_locked = true
				"death":
					player.call("_apply_hp_loss", 99999999, Vector2.ZERO, null)
				"scene":
					player.call("on_scene_changing")
				"job":
					player.call("set_character", "ninja")
			if reason in ["ui", "transition"]:
				await _tick()
			var cd := _cd()
			_check(not bool(player.skill_executor.is_spinning()) and absf(cd - COOLDOWN) < 0.0001, "%s at %.2f s stops the spin and starts the cooldown (%.2f)" % [reason, at, cd])
			player.ui_modal_open = false
			player.transition_locked = false
			await _tick(40)
			var left := (world.get("projectile_container") as Node).get_children().filter(func(c: Node) -> bool: return not c.is_queued_for_deletion() and (c is SkillVfx and (c as Node2D).visible and float(c.get("duration")) <= 0.0 or str(c.get("mode")) == "strike"))
			_check(d.get("hits").size() == n and left.is_empty(), "%s at %.2f s: no later hits, no art left behind" % [reason, at])
			_stop_manual()
	await _setup()

func _test_focus_loss() -> void:
	await _setup()
	Input.action_press("skill_w")
	_check(_press(), "manual W starts")
	Input.action_release("skill_w")
	await _tick_until(1.0)
	_check(_spinning() and _cd() == 0.0, "key up does not stop a manual cast")
	player.notification(Node.NOTIFICATION_APPLICATION_FOCUS_OUT)
	await _tick(6)
	_check(_spinning(), "focus changes do not count as a second press")
	_stop_manual()
	await _wait_stop()

func _test_blocked_actions() -> void:
	await _setup()
	var far := _dummy(Vector2.RIGHT * 140.0) # outside the spin, inside 震地 and 躍擊
	_press()
	for t: float in [0.05, 0.3, 0.8]:
		await _tick_until(t)
		player.call("_do_primary_action", player.global_position + Vector2.RIGHT * 40.0)
		player.call("trigger_jump")
		var cast := false
		for slot: String in ["q", "e", "r"]:
			cast = cast or bool(player.call("try_use_skill_slot", slot))
		_check(not cast and not bool(player.skill_executor.is_basic_hit_pending()) and float(player.get("_jump_timer")) <= 0.0, "no basic attack, jump or other skill at %.2f s" % t)
	_stop_manual()
	await _wait_stop()
	await _tick(16)
	_check(far.get("hits").is_empty() and bool(player.call("try_use_skill_slot", "r")), "everything is allowed again after the recovery")
	await _tick(40)

func _test_leap() -> void:
	await _setup()
	_dummy(Vector2.RIGHT * 140.0)
	player.skill_aim_override = player.global_position + Vector2.RIGHT * 140.0
	_check(bool(player.call("try_use_skill_slot", "e")), "躍擊 casts")
	player.skill_caster.tick(0.31) # only the short shared lock
	_check(not _press() and _cd() == 0.0, "旋風斬 waits for the landing and costs no cooldown")
	_stop_manual()
	await _tick(60)

func _test_hotbar_switch() -> void:
	var items := {"another weapon": {"id": "starter_warrior", "count": 1}, "a potion": {"id": "hp_potion", "count": 1}, "an empty slot": {}}
	for what: String in items:
		await _setup()
		player.slots[2] = items[what]
		var atk := int(player.get_combat_stats()["attack"])
		var d := _dummy(Vector2.DOWN * 60.0)
		_press()
		var frames := _sprite().sprite_frames
		await _tick_until(0.2)
		player.call("select_slot", 2)
		var ok := true
		while _t < 1.8:
			await _tick()
			ok = ok and _sprite().sprite_frames == frames and String(_sprite().animation).begins_with("whirl") and not (player.get("_tool_sprite") as Node2D).visible
		_stop_manual()
		await _wait_stop()
		var hits: Array = d.get("hits")
		for i in range(hits.size()):
			ok = ok and absi(hits[i]["amount"] - int(floor(atk * (1.8 if i == 0 else 0.7)))) <= 1
		_check(ok and hits.size() >= 3, "switching to %s changes neither damage nor body for the whole spin" % what)
		await _tick(16)
		_check((player.get("_tool_sprite") as Node2D).visible == (what == "a potion"), "the look of %s appears after the recovery" % what)
		player.slots[2] = {}
	player.call("select_slot", 0)

# -------------------------------------------------------------------------------------------
# Art
# -------------------------------------------------------------------------------------------

func _arts() -> Array:
	return (world.get("projectile_container") as Node).get_children().filter(func(c: Node) -> bool: return c is SkillVfx and not c.is_queued_for_deletion())

## Both genders, 8 directions: wind-up, 12-angle clockwise spin + dual-layer outer/gold VFX, finish, idle.
func _test_body_and_art() -> void:
	for g: String in ["male", "female"]:
		for start in range(8):
			await _setup(g)
			player.set("_facing", DIRS[start])
			_press()
			var arts := _arts()
			var spin_arts := arts.filter(func(a: Node2D) -> bool: return a.z_index in [2, 12])
			var gold_arts := arts.filter(func(a: Node2D) -> bool: return a.z_index in [3, 6])
			var layers: bool = arts.size() == 4 and spin_arts.size() == 2 and gold_arts.size() == 2
			var bad: Array[String] = []
			var seen: Array[String] = [String(_sprite().animation)]
			var start12: int = int(player.skill_executor._channel["start12"])
			var last_gframe := 0
			while _spinning() and _t < 3.0:
				if _t > WINDUP + LAP * 1.5 and _t <= WINDUP + LAP * 1.5 + _dt:
					_stop_manual()
				await _tick()
				if not _spinning():
					break
				if seen.back() != String(_sprite().animation):
					seen.append(String(_sprite().animation))
				var step := int((_t - WINDUP) / STEP + 0.01)
				var dir := (start + step) % 8
				var want_spin := -1 if _t < WINDUP - 0.001 else (dir * 2 + step if step < 2 else 16 + dir)
				_check_art(spin_arts, want_spin, bad)
				var step12 := int((_t - WINDUP) / (LAP / 12.0) + 0.001)
				var want_gold := -1 if _t < WINDUP - 0.001 else (start12 + step12) % 24
				if want_gold >= 0:
					last_gframe = want_gold
				_check_art(gold_arts, want_gold, bad)
			var last := DIRS.find(str(player.get("_facing")))
			var stop := _t
			while bool(player.skill_executor.is_spinning()) and _t < stop + 1.0:
				if _sprite().animation != "whirlend_" + DIRS[last]:
					bad.append("finish %s" % _sprite().animation)
				var since: float = player.skill_executor._spin_end["t"]
				_check_art(spin_arts, 24 + last * 2 + int(since / STEP + 0.001) if since < STEP * 2.0 - 0.0001 else -1, bad)
				_check_art(gold_arts, last_gframe if since < STEP - 0.0001 else -1, bad)
				await _tick()
			_check(_t - stop <= RECOVER + 0.0001 + _dt and _arts().is_empty(), "%s %s: the art is gone with the recovery" % [g, DIRS[start]])
			await _tick(2)
			var order: Array[String] = ["whirlready_" + DIRS[start]]
			for i in range(seen.size() - 1):
				order.append("whirl12_%d" % ((start12 + i) % 12))
			_check(layers and bad.is_empty() and seen == order and String(_sprite().animation) == "idle_" + DIRS[last],
				"%s %s: wind-up, 12-angle clockwise turn, finish and idle with dual outer/gold VFX (%d poses, then %s, bad %s)" % [g, DIRS[start], seen.size(), _sprite().animation, str(bad.slice(0, 4))])

func _check_art(arts: Array, want: int, bad: Array[String]) -> void:
	for a: Variant in arts:
		if not is_instance_valid(a):
			bad.append("%.3f s: art freed" % _t)
		elif (a as Node2D).visible != (want >= 0) or (want >= 0 and int(a.call("get_frame")) != want):
			bad.append("%.3f s: frame %d visible %s, want %d" % [_t, a.call("get_frame"), a.visible, want])

## The boots stay on one line (y 87 of the 99 px picture) and every picture keeps the same canvas.
func _test_pictures() -> void:
	var sizes := {}
	var feet := {}
	for g: String in ["male", "female"]:
		for anim: String in ["whirlready_", "whirl_", "whirlend_"]:
			for d: String in DIRS:
				var img := (load("res://assets/characters/v2/warrior/%s_sword_whirl/%s%s.png" % [g, anim, d]) as Texture2D).get_image()
				sizes[img.get_size()] = true
				# No sword hangs lower than the boots in these pictures.
				var low := 0
				for y in range(70, 99):
					for x in range(110):
						if img.get_pixel(x, y).a > 0.5:
							low = y
				feet["%s %s%s" % [g, anim, d]] = low
	var off := feet.keys().filter(func(k: String) -> bool: return absi(int(feet[k]) - 87) > 1)
	_check(sizes.keys() == [Vector2i(110, 99)], "48 spin pictures share the 110x99 canvas")
	_check(off.is_empty(), "their boots stand on the same line (off: %s)" % str(off.map(func(k: String) -> String: return "%s=%d" % [k, feet[k]])))

## The full timed loop: always one picture, never longer than its 40 ms 12-angle step.
func _test_full_loop() -> void:
	await _setup()
	_press()
	var arts := _arts()
	var spin_arts := arts.filter(func(a: Node2D) -> bool: return a.z_index in [2, 12])
	var gold_arts := arts.filter(func(a: Node2D) -> bool: return a.z_index in [3, 6])
	var bad: Array[String] = []
	var shown := -1
	var since := 0.0
	var changes := 0
	var longest := 0.0
	var step12 := LAP / 12.0
	while _spinning() and _t < 11.0:
		await _tick()
		if not _spinning() or _t < WINDUP - 0.001:
			continue
		if not spin_arts[0].visible or not spin_arts[1].visible or spin_arts[0].get_frame() != spin_arts[1].get_frame() \
				or not gold_arts[0].visible or not gold_arts[1].visible or gold_arts[0].get_frame() != gold_arts[1].get_frame():
			bad.append("%.3f" % _t)
		if gold_arts[0].get_frame() != shown:
			longest = maxf(longest, _t - since if shown >= 0 else 0.0)
			changes += 1
			since = _t
			shown = gold_arts[0].get_frame()
		if _sprite().animation != "whirl12_%d" % (shown % 12):
			bad.append("%.3f body(%s!=whirl12_%d)" % [_t, _sprite().animation, shown % 12])
	_stop_manual()
	_check(bad.is_empty() and changes in [174, 175] and longest < step12 + _dt + 0.0001,
		"7 s loop: %d pictures, none longer than %.0f ms, none missing, 12-angle body and dual vortex agree (bad %s)" % [changes, longest * 1000.0, str(bad.slice(0, 4))])

func _test_missing_art() -> void:
	await _setup()
	var whole: SpriteFrames = _sprite().sprite_frames
	var bare := whole.duplicate() as SpriteFrames
	for anim in bare.get_animation_names():
		if anim.begins_with("whirl"):
			bare.remove_animation(anim)
	_sprite().sprite_frames = bare
	player.set("_facing", "e")
	_press()
	_check(_sprite().animation == &"attack_e" and _sprite().frame == 1, "a wind-up without art uses the normal swing")
	var ok := true
	while _t < 1.0:
		await _tick()
		ok = ok and bare.has_animation(_sprite().animation) and (_sprite().frame == 3 or _t < WINDUP)
	_stop_manual()
	await _wait_stop()
	_check(ok and String(_sprite().animation).begins_with("attack_"), "the whole spin plays without its body art")
	_sprite().sprite_frames = whole
	SkillVfx.set_enabled(false)
	await _setup()
	var d := _dummy(Vector2.DOWN * 60.0)
	_press()
	_stop_manual()
	await _wait_stop()
	SkillVfx.set_enabled(true)
	_check(d.get("hits").size() == 1, "without any skill art the spin still works")

# -------------------------------------------------------------------------------------------
# Auto-battle and real monsters
# -------------------------------------------------------------------------------------------

func _test_auto_battle() -> void:
	await _setup("male", 2)
	var ab: Object = player.get("auto_battle")
	var casts: Array = []
	var on_cast := func(_slot: String, sid: String) -> void: casts.append(sid)
	player.engine_skill_cast.connect(on_cast)
	ab.call("set_enabled", true)
	(ab as Node).set_physics_process(false)
	var d := _dummy(_dir * 60.0)
	_t = 0.0
	while not _spinning() and _t < 3.0:
		ab.call("tick", _dt)
		await _tick()
	_check(casts == ["SK-WAR-02", SID], "auto-battle uses 橫掃 then 旋風斬 on a single target (%s)" % str(casts))
	var from := _t - _dt
	while _t < from + 3.5:
		ab.call("tick", _dt)
		await _tick()
	_check(_spinning() and d.get("hits").size() > 6, "auto-battle keeps turning past the default channel limit")
	_check(not bool(player.call("try_use_skill_slot", "w")), "manual W cannot cancel an automatic spin")
	player.notification(Node.NOTIFICATION_APPLICATION_FOCUS_OUT)
	ab.call("tick", _dt)
	await _tick(6)
	_check(_spinning(), "auto-battle keeps spinning without focus")
	var origin := player.global_position
	d.global_position = origin + _dir * 170.0
	while _t < from + 4.5:
		ab.call("tick", _dt)
		await _tick()
	_check(_spinning() and player.global_position.distance_to(origin) > 5.0, "auto-battle moves toward a distant enemy while spinning")
	d.free()
	while _spinning() and _t < from + LONGEST + 0.2:
		ab.call("tick", _dt)
		await _tick()
	_check(not _spinning() and absf(_t - from - LONGEST) < _dt + 0.0001 and is_equal_approx(_cd(), COOLDOWN),
		"even without targets auto-battle finishes seven seconds and starts cooldown (%.3f s)" % (_t - from))
	_check(casts == ["SK-WAR-02", SID], "no other skill cast interrupts auto spin")
	_dummy(_dir * 60.0)
	while casts.size() < 3 and _t < from + LONGEST + 1.0:
		ab.call("tick", _dt)
		await _tick()
	_check(casts.size() == 3 and casts[2] == "SK-WAR-02", "auto-battle resumes 橫掃 after recovery")
	await _setup("male", 2)
	_dummy(_dir * 60.0)
	_t = 0.0
	while not _spinning() and _t < 3.0:
		ab.call("tick", _dt)
		await _tick()
	ab.call("set_setting", "auto_skill_enabled", false)
	ab.call("tick", _dt)
	await _tick(40)
	_check(_spinning() and not player.skill_hold_override, "disabling future auto casts does not stop the active timed spin")
	await _tick(ceili(LONGEST / _dt))
	_check(not _spinning(), "automatic spin ends without a held key")
	ab.call("set_setting", "auto_skill_enabled", true)
	ab.call("set_enabled", false)
	(ab as Node).set_physics_process(true)
	player.engine_skill_cast.disconnect(on_cast)

## 16 real monsters for the full 7 s: nobody is pushed out of the circle or shaken.
func _test_real_monsters() -> void:
	await _setup()
	var ms: Array[Node2D] = []
	for i in range(16):
		var m := (load("res://scripts/enemies/wild_enemy.gd") as GDScript).new() as Node2D
		m.call("setup_wild", "masked_swordsman", 1, "normal", player.global_position + Vector2.RIGHT.rotated(TAU * i / 16.0) * (55.0 if i % 2 == 0 else 85.0), world)
		(world.get("enemy_container") as Node).add_child(m)
		m.set("max_hp", 100000000)
		m.set("hp", 100000000)
		ms.append(m)
	player.set("_invuln_timer", 1000.0)
	_press()
	var inside := 0
	var total := 0
	var jump := 0.0
	var before: Array = ms.map(func(m: Node2D) -> Vector2: return m.global_position)
	var most_numbers := 0
	while _spinning() and _t < 11.0:
		player.set("_invuln_timer", 1000.0)
		await _tick()
		for i in range(16):
			var p := ms[i].global_position
			if _t > WINDUP + LAP:
				total += 1
				inside += 1 if p.distance_to(player.global_position) <= 120.0 else 0
			if _t > 1.2: # the strong push of the first lap has died down by then
				jump = maxf(jump, p.distance_to(before[i]))
			before[i] = p
		var n := 0
		for s in get_nodes_in_group("hit_numbers"):
			n += (s.get("_lines") as Array).size() if s.get("_lines") is Array else 1
		most_numbers = maxi(most_numbers, n)
	_stop_manual()
	print("  real monsters: inside %.1f %%, largest step %.2f px, most numbers %d" % [100.0 * inside / maxi(1, total), jump, most_numbers])
	_check(inside >= total * 0.97, "16 monsters stay inside the circle from the second lap on (%d of %d)" % [inside, total])
	_check(jump < 3.0, "later laps do not shake them (largest step %.2f px)" % jump)
	for m in ms:
		m.free()
