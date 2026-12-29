extends SceneTree

## MOTION-1 (DEC-348): skill motion tracks (scripts/skills/skill_motion.gd).
## - validate_motion() rejects unknown types / phases / keys, bad numbers and values over the
##   runtime.motion limits, and a skill carrying such a block cannot be cast.
## - plan_dash(): stops 2 px short of a wall, in front of the first cell nobody can stand on (sky
##   bridge edge, also with no collider at all) and, with stop_before_enemy, in front of the first enemy.
## - interrupt / death / scene change put BodyRoot, the dash velocity and the camera back at once.
## - auto-battle reach adds the forward dash, auto_range_px wins; move lock / slow are kept.
## - 躍擊 lifts the body on its own clock and lands with a squash and a shake; 雙重打擊 steps
##   forward twice, before each stab.

const JobSystem = preload("res://scripts/core/job_system.gd")
const SkillData = preload("res://scripts/skills/skill_data.gd")
const SkillMotion = preload("res://scripts/skills/skill_motion.gd")
const Saves = preload("res://scripts/save_manager.gd")

const DT := 0.005
const EAST := Vector2.RIGHT
const DUMMY_SRC := """extends CharacterBody2D
var hp: int = 1000000
var hits: Array[int] = []
func _ready() -> void:
	add_to_group("enemies")
	collision_layer = 0
	collision_mask = 0
func get_combat_stats(_lv: int = -1) -> Dictionary:
	return {"level": 1, "defense": 0, "evasion": 0, "crit_resist": 0.0, "hp": hp, "invincible": false}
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
	preload("res://scripts/skills/skill_data.gd").warrior_kit_override = "legacy" # covers the old kit; the shipped one has verify_warrior_skills_v2.gd
	_run.call_deferred()
	create_timer(180.0).timeout.connect(func():
		printerr("[FAIL] verify_skill_motion timed out")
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

func _step(sec: float) -> void:
	var t := 0.0
	while t < sec - 0.0001:
		await physics_frame
		player._physics_process(DT)
		t += DT

func _run() -> void:
	await process_frame
	var stamp := Time.get_ticks_usec()
	Saves.save_path = "user://verify_skill_motion_%d.json" % stamp
	Saves.account_path = "user://verify_skill_motion_account_%d.json" % stamp
	dummy_script = GDScript.new()
	dummy_script.source_code = DUMMY_SRC
	dummy_script.reload()

	_test_validation()

	game = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	root.add_child(game)
	world = game.get_node("World")
	player = game.get_node("Player")
	for i in range(3):
		await physics_frame
	var rt: Variant = game.get("_respawn_timer")
	if rt is Timer:
		(rt as Timer).stop()
	await _switch("village_warrior")
	player.set_physics_process(false)
	Engine.time_scale = DT * Engine.physics_ticks_per_second

	_test_body_root()
	await _test_wall()
	await _test_enemy()
	_test_auto_reach()
	await _test_move_modes()
	await _test_cancel()
	await _test_leap()
	await _test_double_strike()
	await _test_diagonal_double()
	await _test_last_step_lock()
	await _test_obstacle_changes()
	await _test_dash_budget()
	await _test_ui_leap()
	await _test_camera_follow()
	await _switch("sky_city")
	player.set_physics_process(false)
	await _test_sky_bridge()
	await _test_bridge_corner()
	await _test_release()

	Engine.time_scale = 1.0
	_cleanup()
	print("VERIFY_SKILL_MOTION %d checks, %d failures" % [_checks, _failures])
	quit(0 if _failures == 0 else 1)

func _switch(scene_id: String) -> void:
	game.call("switch_scene", scene_id)
	for i in range(4):
		await physics_frame
	for bot in get_nodes_in_group("bots"):
		(bot as Node).set_physics_process(false)
	for e in get_nodes_in_group("enemies"):
		e.free()

func _setup(job: String) -> void:
	for e in get_nodes_in_group("enemies"):
		e.free()
	player.ui_modal_open = false
	player.call("set_character", job, "male")
	player.level = 100
	player.job_tier = 4
	player.unlocked_skill_ids = JobSystem.expected_unlocked_skills(job, 4)
	player.equipment_slots["weapon"] = null
	player.call("select_slot", 0)
	player.call("recalculate_stats")
	player.hp = player.max_hp
	player.skill_caster.reset_all()

func _dummy(at: Vector2) -> Node2D:
	var d := CharacterBody2D.new()
	d.set_script(dummy_script)
	(world.get("enemy_container") as Node).add_child(d)
	d.global_position = at
	return d

func _walkable(p: Vector2) -> bool:
	return bool(world.call("is_cell_walkable_for_bot", world.call("world_to_tile", p)))

## A spot with `span` px of open ground to the east (and 40 px around), near the spawn.
func _open_spot(span: float) -> Vector2:
	var spawn: Vector2 = world.call("get_spawn_world_pos")
	for r in range(0, 30):
		for k in range(8):
			var p := spawn + Vector2(32.0 * r, 0).rotated(TAU * k / 8.0)
			var ok := true
			var x := -40.0
			while x <= span + 40.0 and ok:
				for y: float in [-40.0, 0.0, 40.0]:
					ok = ok and _walkable(p + Vector2(x, y))
				x += 8.0
			if ok:
				return p
	return Vector2.INF

func _motion_skill(motion: Dictionary, extra: Dictionary = {}) -> Dictionary:
	var sk := {"id": "SK-TEST", "name": "test", "range_px": 100.0, "mechanics": {"shape": "single_target", "motion": motion}}
	(sk["mechanics"] as Dictionary).merge(extra, true)
	return sk

func _body() -> Node2D:
	return player.get("_body_root")

func _at_rest() -> bool:
	var b := _body()
	var cam := player.get_node("Camera2D") as Camera2D
	return b.position == Vector2.ZERO and b.scale == Vector2.ONE and b.rotation == 0.0 \
		and player.get("_skill_motion_vel") == Vector2.ZERO and cam.offset == Vector2.ZERO

# ---------------------------------------------------------------------------------------------

func _test_validation() -> void:
	# The four lancer skills got theirs in MOTION-2 (DEC-361).
	for sid: String in ["SK-WAR-03", "SK-NIN-01", "SK-LAN-01", "SK-LAN-02", "SK-LAN-03", "SK-LAN-04"]:
		var sk := SkillData.get_skill(sid)
		var m: Variant = SkillData.get_mech(sk, "motion", null)
		_check(m is Dictionary and SkillData.validate_motion(m).is_empty(), "%s motion block is valid" % sid)
	_check(SkillData.validate_all().is_empty(), "all 26 skills still validate (%s)" % str(SkillData.validate_all()))
	var bad := {
		"unknown type": {"tracks": [{"on": "cast", "type": "teleport", "dur": 0.1}]},
		"unknown phase": {"tracks": [{"on": "landing", "type": "shake", "amp_px": 1.0, "dur": 0.1}]},
		"unknown track key": {"tracks": [{"on": "cast", "type": "shake", "amp_px": 1.0, "dur": 0.1, "speed": 3}]},
		"unknown top key": {"airborne_invuln": true, "tracks": []},
		"NaN": {"tracks": [{"on": "cast", "type": "dash", "dist_px": NAN, "dur": 0.1}]},
		"infinite": {"tracks": [{"on": "cast", "type": "lift", "height_px": INF, "dur": 0.1}]},
		"negative": {"tracks": [{"on": "cast", "type": "dash", "dist_px": -10.0, "dur": 0.1}]},
		"negative t": {"tracks": [{"on": "cast", "t": -0.1, "type": "shake", "amp_px": 1.0, "dur": 0.1}]},
		"string number": {"tracks": [{"on": "cast", "type": "dash", "dist_px": "20", "dur": 0.1}]},
		"zero dur": {"tracks": [{"on": "cast", "type": "lean", "deg": 5.0, "dur": 0.0}]},
		"dash total over max": {"tracks": [{"on": "cast", "type": "dash", "dist_px": 60.0, "dur": 0.1}, {"on": "hit", "type": "dash", "dist_px": 60.0, "dur": 0.1}]},
		"lean over 12": {"tracks": [{"on": "cast", "type": "lean", "deg": 15.0, "dur": 0.1}]},
		"squash under 0.85": {"tracks": [{"on": "cast", "type": "squash", "sx": 1.0, "sy": 0.8, "dur": 0.1}]},
		"squash over 1.2": {"tracks": [{"on": "cast", "type": "squash", "sx": 1.3, "sy": 1.0, "dur": 0.1}]},
		"lift over max": {"tracks": [{"on": "cast", "type": "lift", "height_px": 50.0, "dur": 0.1}]},
		"shake over max": {"tracks": [{"on": "cast", "type": "shake", "amp_px": 9.0, "dur": 0.1}]},
		"bad ease": {"tracks": [{"on": "cast", "type": "dash", "dist_px": 10.0, "dur": 0.1, "ease": "bounce"}]},
		"bad dir": {"tracks": [{"on": "cast", "type": "dash", "dist_px": 10.0, "dur": 0.1, "dir": "up"}]},
		"bad curve": {"tracks": [{"on": "cast", "type": "lift", "height_px": 10.0, "dur": 0.1, "curve": "zigzag"}]},
		"dirs 6": {"tracks": [{"on": "cast", "type": "spin_facing", "turns": 1, "dirs": 6, "dur": 0.1}]},
		"every 0": {"tracks": [{"on": "cast", "type": "shake", "amp_px": 1.0, "dur": 0.1, "every": 0}]},
		"bad tint": {"tracks": [{"on": "cast", "type": "afterimage", "count": 1, "interval": 0.0, "tint": "nope"}]},
		"bad move": {"move": "crawl", "tracks": []},
		"slow over 1": {"move": "slow:1.5", "tracks": []},
		"tracks not array": {"tracks": {}},
		"not an object": [1, 2],
	}
	for what: String in bad.keys():
		_check(not SkillData.validate_motion(bad[what]).is_empty(), "validate_motion rejects %s" % what)
	var good := {"move": "slow:0.5", "lock_sec": 0.2, "tracks": [
		{"on": "cast", "t": 0.0, "type": "dash", "dist_px": 40.0, "dur": 0.1, "ease": "out", "dir": "aim", "stop_before_enemy": true, "min_px": 4.0},
		{"on": "charge", "type": "squash", "sx": 1.08, "sy": 0.86, "dur": 0.2},
		{"on": "release", "type": "lean", "deg": 12.0, "dur": 0.1, "alt": true},
		{"on": "stab", "type": "afterimage", "count": 2, "interval": 0.03, "tint": "#7dd3fc", "every": 3},
		{"on": "hit", "type": "shake", "amp_px": 3.0, "dur": 0.1, "hz": 26.0},
		{"on": "end", "type": "spin_facing", "turns": 1, "dirs": 8, "dur": 0.3},
		{"on": "cast", "type": "lift", "height_px": 10.0, "dur": 0.4, "curve": "hold"},
	]}
	_check(SkillData.validate_motion(good).is_empty(), "every type, phase and option passes when in range (%s)" % str(SkillData.validate_motion(good)))
	var sk := SkillData.get_skill("SK-NIN-01")
	(sk["mechanics"] as Dictionary)["motion"] = bad["lean over 12"]
	_check(not SkillData.validate_skill(sk).is_empty(), "validate_skill() refuses a skill whose motion is invalid, so it cannot be cast")

## BodyRoot holds the body art, weapon and off-hand; shadow, light and the shadow partner stay out.
func _test_body_root() -> void:
	var b := _body()
	_check(b != null and b.get_parent() == player and b.name == "BodyRoot", "Player has a BodyRoot child")
	var inside := (player.get("_sprite") as Node).get_parent() == b and (player.get("_tool_pivot") as Node).get_parent() == b \
		and (player.get("_offhand_sprite") as Node).get_parent() == b
	_check(inside, "body sprite, weapon pivot and off-hand are inside BodyRoot")
	var outside := (player.get("_shadow") as Node).get_parent() == player and (player.get("_shadow_clone") as Node).get_parent() == player \
		and player.get_node("CollisionShape2D").get_parent() == player
	_check(outside, "shadow, shadow partner and collision stay on the player (on the ground)")
	_check(_at_rest(), "BodyRoot starts at rest")

## A wall east of a walkable strip in the village.
func _wall_east() -> Vector2i:
	var spawn: Vector2i = world.call("world_to_tile", world.call("get_spawn_world_pos"))
	for r in range(0, 40):
		for dy in range(-r, r + 1):
			for dx: int in [-r, r]:
				var c := spawn + Vector2i(dx, dy)
				if bool(world.call("has_wall", c + Vector2i(1, 0))) and _walkable(world.call("tile_to_world", c)) \
						and _walkable(world.call("tile_to_world", c - Vector2i(1, 0))) and _walkable(world.call("tile_to_world", c - Vector2i(2, 0))) \
						and _walkable(world.call("tile_to_world", c - Vector2i(2, 1))) and _walkable(world.call("tile_to_world", c - Vector2i(2, -1))):
					return c
	return Vector2i(-999, -999)

func _test_wall() -> void:
	_setup("warrior")
	var c := _wall_east()
	_check(c.x > -999, "found a wall east of open ground in village_warrior (%s)" % str(c))
	if c.x <= -999:
		return
	var start: Vector2 = world.call("tile_to_world", c - Vector2i(2, 0))
	player.call("teleport_to", start)
	await _step(0.02)
	var wall_x := float((c.x + 1) * 32)
	var plan: Dictionary = player.skill_executor.plan_dash(EAST, 90.0)
	var end_x := start.x + float(plan["dist"])
	_check(str(plan["stop"]) == "wall" and absf(end_x + 10.0 - (wall_x - 2.0)) <= 1.0,
		"plan_dash stops the body 2 px short of the wall (end %.1f, wall %.1f, %s)" % [end_x + 10.0, wall_x, str(plan)])
	var mask := player.collision_mask
	player.collision_mask = 0
	var cell_plan: Dictionary = player.skill_executor.plan_dash(EAST, 90.0)
	player.collision_mask = mask
	_check(str(cell_plan["stop"]) == "cell" and start.x + float(cell_plan["dist"]) + 10.0 <= wall_x + 0.01,
		"with no collider in the way the wall cell itself still stops it (%s)" % str(cell_plan))
	# The real thing: a 90 px dash played through move_and_slide.
	var sk := _motion_skill({"move": "lock", "tracks": [{"on": "cast", "type": "dash", "dist_px": 90.0, "dur": 0.1, "ease": "out"}]})
	player.skill_executor.motion.start(sk, EAST)
	var furthest := 0.0
	for i in range(40):
		await _step(DT)
		furthest = maxf(furthest, player.global_position.x)
	_check(furthest + 10.0 <= wall_x + 0.01 and absf(player.global_position.x - end_x) <= 1.0,
		"the dash runs into the wall and stops in front of it (x %.1f, planned %.1f, wall %.1f)" % [player.global_position.x, end_x, wall_x])
	_check(_at_rest(), "after the dash the body is back at rest")

func _test_enemy() -> void:
	_setup("warrior")
	var spot := _open_spot(120.0)
	_check(spot != Vector2.INF, "found 120 px of open ground for the enemy test")
	player.call("teleport_to", spot)
	await _step(0.02)
	var d := _dummy(spot + Vector2(50, 0))
	var plan: Dictionary = player.skill_executor.plan_dash(EAST, 60.0, true)
	_check(str(plan["stop"]) == "enemy" and is_equal_approx(float(plan["dist"]), 50.0 - 22.0),
		"stop_before_enemy stops 22 px (enemy body 12 + player 10) before the first enemy (%s)" % str(plan))
	_check(is_equal_approx(float(player.skill_executor.plan_dash(EAST, 60.0, false)["dist"]), 60.0), "without stop_before_enemy the dash passes through")
	d.global_position = spot + Vector2(50, 30)
	_check(is_equal_approx(float(player.skill_executor.plan_dash(EAST, 60.0, true)["dist"]), 60.0), "an enemy 30 px off the line does not stop it")
	d.global_position = spot + Vector2(24, 0)
	var short: Dictionary = player.skill_executor.plan_dash(EAST, 60.0, true, 4.0)
	_check(float(short["dist"]) == 0.0 and str(short["stop"]) == "short", "an enemy closer than min_px leaves no dash at all (%s)" % str(short))
	d.free()

func _test_auto_reach() -> void:
	var auto: Node = player.get("auto_battle")
	var sk := _motion_skill({"tracks": [
		{"on": "cast", "type": "dash", "dist_px": 30.0, "dur": 0.1},
		{"on": "hit", "type": "dash", "dist_px": 10.0, "dur": 0.1, "dir": "back"},
	]}, {"shape": "line_pierce"})
	_check(is_equal_approx(float(auto.call("_skill_reach", sk)), 130.0), "auto-battle reach = range 100 + forward dash 30 (a back step does not count)")
	_check(is_equal_approx(float(auto.call("_skill_reach", _motion_skill(sk["mechanics"]["motion"]))), maxf(100.0, float(player.call("get_primary_attack_range")))),
		"a skill that picks its target within range_px first gets no dash bonus")
	_check(is_equal_approx(float(auto.call("_skill_reach", _motion_skill({"tracks": []}, {"auto_range_px": 80.0}))) * 0.95, 80.0), "auto_range_px wins over range + dash")
	_setup("ninja")
	var basic := float(player.call("get_primary_attack_range"))
	_check(is_equal_approx(float(auto.call("_skill_reach", SkillData.get_skill("SK-NIN-01"))), maxf(72.0, basic)),
		"雙重打擊 auto reach is the old max(72, basic %.0f) (its target is picked before the steps)" % basic)
	_check(is_equal_approx(float(auto.call("_skill_reach", SkillData.get_skill("SK-WAR-03"))), 220.0), "躍擊 auto reach unchanged (220 px, no dash)")

func _test_move_modes() -> void:
	_setup("warrior")
	player.call("teleport_to", _open_spot(80.0))
	await _step(0.02)
	var ex: RefCounted = player.skill_executor
	ex.motion.start(_motion_skill({"move": "lock", "tracks": [{"on": "cast", "type": "dash", "dist_px": 20.0, "dur": 0.2}]}), EAST)
	await _step(0.1)
	_check(bool(ex.locks_movement()), "move: lock stops walking while the dash runs")
	await _step(0.15)
	_check(not bool(ex.locks_movement()), "walking is free again once the dash is over")
	ex.motion.start(_motion_skill({"move": "slow:0.5", "lock_sec": 0.2, "tracks": [{"on": "cast", "type": "shake", "amp_px": 1.0, "dur": 0.05}]}), EAST)
	await _step(0.1)
	_check(is_equal_approx(float(ex.motion.move_speed_mult()), 0.5) and not bool(ex.locks_movement()), "move: slow:0.5 halves walking speed until lock_sec")
	await _step(0.15)
	_check(is_equal_approx(float(ex.motion.move_speed_mult()), 1.0), "full speed after lock_sec")
	ex.motion.start(_motion_skill({"move": "free", "tracks": [{"on": "cast", "type": "dash", "dist_px": 20.0, "dur": 0.2}]}), EAST)
	await _step(0.1)
	_check(not bool(ex.locks_movement()), "move: free never locks")
	ex.motion.cancel()

const ALL_TRACKS := {"move": "lock", "tracks": [
	{"on": "cast", "type": "lift", "height_px": 20.0, "dur": 1.0, "curve": "hold"},
	{"on": "cast", "type": "squash", "sx": 1.1, "sy": 0.9, "dur": 1.0, "ease": "in"},
	{"on": "cast", "type": "lean", "deg": 10.0, "dur": 1.0, "ease": "in"},
	{"on": "cast", "type": "dash", "dist_px": 60.0, "dur": 1.0},
	{"on": "cast", "type": "shake", "amp_px": 3.0, "dur": 1.0},
]}

func _test_cancel() -> void:
	_setup("warrior")
	var spot := _open_spot(80.0)
	for how: String in ["ui", "death", "scene_change", "reset", "next cast"]:
		player.call("teleport_to", spot)
		await _step(0.02)
		player.skill_executor.motion.start(_motion_skill(ALL_TRACKS), EAST)
		await _step(0.2)
		var b := _body()
		var moving := b.position.y < -19.0 and b.scale != Vector2.ONE and b.rotation != 0.0 \
			and (player.get("_skill_motion_vel") as Vector2).x > 0.0 and (player.get_node("Camera2D") as Camera2D).offset != Vector2.ZERO
		_check(moving, "%s: before it the body is lifted, squashed, tilted, dashing and the camera shakes" % how)
		match how:
			"ui", "reset":
				player.skill_executor.interrupt(how)
			"death":
				player.call("_apply_hp_loss", 99999999, Vector2.ZERO, null)
			"scene_change":
				player.call("on_scene_changing")
			"next cast":
				player.skill_executor.motion.start(_motion_skill({"tracks": []}), EAST)
		_check(_at_rest(), "%s: BodyRoot, dash velocity and camera are back at once" % how)
		var at := player.global_position
		await _step(0.1)
		_check(player.global_position.distance_to(at) < 0.01 and _at_rest(), "%s: nothing moves afterwards" % how)
		if how == "death":
			player.call("_respawn_at_core")
			_setup("warrior")
	# A real cast cut short: 躍擊 in mid-air when the scene changes.
	player.call("teleport_to", spot)
	await _step(0.02)
	var d := _dummy(spot + Vector2(120, 0))
	player.skill_aim_override = d.global_position
	_check(bool(player.call("try_cast_engine_slot", "e")), "躍擊 casts for the scene-change test")
	await _step(0.15)
	_check(_body().position.y < -10.0, "躍擊 is in the air")
	player.call("on_scene_changing")
	_check(_at_rest() and not bool(player.skill_executor.is_leaping()), "a scene change in mid-air puts the body down at once")
	await _step(0.02)
	_check((player.get("_shadow") as Node2D).scale == Vector2.ONE, "and the shadow is full size again")
	d.free()
	# Swapping the body art (a weapon change) also resets it.
	player.skill_executor.motion.start(_motion_skill(ALL_TRACKS), EAST)
	await _step(0.1)
	player.call("_apply_character_frames", true)
	_check(_at_rest(), "new body art: BodyRoot back at rest")
	# The camera shake follows runtime.motion.shake_scale.
	var rtm: Dictionary = SkillData.get_runtime().get("motion", {})
	var was := float(rtm.get("shake_scale", 1.0))
	rtm["shake_scale"] = 0.0
	player.skill_executor.motion.start(_motion_skill({"tracks": [{"on": "cast", "type": "shake", "amp_px": 3.0, "dur": 0.5}]}), EAST)
	await _step(0.1)
	_check((player.get_node("Camera2D") as Camera2D).offset == Vector2.ZERO, "shake_scale 0 turns the camera shake off")
	rtm["shake_scale"] = was
	player.skill_executor.motion.cancel()

## 躍擊: lift on its own clock (0.38 s), peak at the middle, landing squash + shake, then rest.
func _test_leap() -> void:
	_setup("warrior")
	var spot := _open_spot(170.0)
	player.call("teleport_to", spot)
	await _step(0.02)
	var d := _dummy(spot + Vector2(150, 0))
	var sk := SkillData.get_skill("SK-WAR-03")
	var lift_tr: Dictionary = {}
	for tr: Dictionary in (sk["mechanics"]["motion"]["tracks"] as Array):
		if tr["type"] == "lift":
			lift_tr = tr
	_check(is_equal_approx(float(lift_tr.get("dur", 0.0)), SkillData.rt_float("leap_duration_sec", 0.0)), "the lift lasts exactly the leap flight (runtime.leap_duration_sec)")
	player.skill_aim_override = d.global_position
	_check(bool(player.call("try_cast_engine_slot", "e")), "躍擊 casts")
	var peak := 0.0
	var peak_t := 0.0
	var min_shadow := 1.0
	var t := 0.0
	var jump_timer_used := false
	var landed_t := -1.0
	var land_squash := false
	var land_shake := false
	while t < 0.8:
		await _step(DT)
		t += DT
		var lift := -_body().position.y
		if lift > peak:
			peak = lift
			peak_t = t
		min_shadow = minf(min_shadow, (player.get("_shadow") as Node2D).scale.x)
		jump_timer_used = jump_timer_used or float(player.get("_jump_timer")) > 0.0
		if landed_t < 0.0 and not bool(player.skill_executor.is_leaping()):
			landed_t = t
		if landed_t >= 0.0 and t - landed_t < 0.06:
			land_squash = land_squash or _body().scale.y < 0.95
			land_shake = land_shake or (player.get_node("Camera2D") as Camera2D).offset != Vector2.ZERO
	_check(absf(peak - 22.0) < 0.3 and absf(peak_t - 0.19) < 0.02, "the body peaks 22 px up halfway through the flight (%.1f px at %.3f s)" % [peak, peak_t])
	_check(min_shadow < 0.75, "the shadow on the ground shrinks while the body is up (%.2f)" % min_shadow)
	_check(not jump_timer_used, "the leap no longer runs the 0.48 s jump timer (it was out of step with the 0.38 s flight)")
	_check(absf(landed_t - 0.38) < 0.011, "it lands at 0.38 s (%.3f)" % landed_t)
	_check(land_squash and land_shake, "landing squashes the body and shakes the camera")
	_check(_at_rest() and d.get("hits").size() == 1, "0.8 s after the cast the body is at rest; the slam hit once")
	d.free()

## 雙重打擊: two small steps toward the enemy, each before its stab.
func _test_double_strike() -> void:
	_setup("ninja")
	var spot := _open_spot(100.0)
	for case: Array in [[60.0, 12.0, 20.0], [30.0, 8.0, 8.0]]:
		player.call("teleport_to", spot)
		await _step(0.02)
		var d := _dummy(spot + Vector2(float(case[0]), 0))
		player.skill_caster.reset_all()
		player.skill_aim_override = d.global_position
		_check(bool(player.call("try_cast_engine_slot", "q")), "雙重打擊 casts at an enemy %d px away" % int(case[0]))
		var x0 := spot.x
		await _step(0.085)
		var first := player.global_position.x - x0
		var leaned := _body().rotation != 0.0
		await _step(0.1)
		var between := player.global_position.x - x0
		await _step(0.14)
		var second := player.global_position.x - x0
		await _step(0.18)
		_check(absf(first - float(case[1])) < 0.3 and absf(between - first) < 0.01,
			"%d px: first step %.1f px before the 0.06 s stab, then still (%.1f)" % [int(case[0]), first, between])
		_check(absf(second - float(case[2])) < 0.3, "%d px: second step to %.1f px before the 0.22 s stab (%.1f)" % [int(case[0]), float(case[2]), second])
		_check(d.global_position.x - player.global_position.x >= 22.0 - 0.3, "%d px: never closer than 22 px to the enemy" % int(case[0]))
		_check(leaned and (d.get("hits") as Array).size() == 2, "%d px: the body leans in and both stabs land" % int(case[0]))
		_check(_at_rest(), "%d px: at rest after the motion" % int(case[0]))
		d.free()

## Sky city: a bridge edge has no floor beyond it. With or without a collider the dash stays on it.
func _test_sky_bridge() -> void:
	_setup("warrior")
	var cells: Dictionary = world.get("sky_walkable_cells")
	var edge := Vector2i(-999, -999)
	for c: Vector2i in cells.keys():
		if not cells.has(c + Vector2i(1, 0)) and not bool(world.call("has_wall", c + Vector2i(1, 0))) \
				and _walkable(world.call("tile_to_world", c)) and _walkable(world.call("tile_to_world", c - Vector2i(1, 0))) \
				and _walkable(world.call("tile_to_world", c - Vector2i(2, 0))):
			edge = c
			break
	_check(edge.x > -999, "found a sky-city walkway edge with open sky to the east (%s)" % str(edge))
	if edge.x <= -999:
		return
	var start: Vector2 = world.call("tile_to_world", edge - Vector2i(1, 0))
	player.call("teleport_to", start)
	await _step(0.02)
	var edge_x := float((edge.x + 1) * 32)
	var plan: Dictionary = player.skill_executor.plan_dash(EAST, 90.0)
	_check(start.x + float(plan["dist"]) + 10.0 <= edge_x + 0.01 and str(plan["stop"]) != "", "the dash stops at the walkway edge (%s)" % str(plan))
	var mask := player.collision_mask
	player.collision_mask = 0 # as if the void had no barrier collider
	var bare: Dictionary = player.skill_executor.plan_dash(EAST, 90.0)
	_check(str(bare["stop"]) == "cell" and start.x + float(bare["dist"]) + 10.0 <= edge_x + 0.01 and start.x + float(bare["dist"]) + 10.0 > edge_x - 4.5,
		"with no collider it stops in front of the first cell with no floor (%s)" % str(bare))
	var sk := _motion_skill({"tracks": [{"on": "cast", "type": "dash", "dist_px": 90.0, "dur": 0.1}]})
	player.skill_executor.motion.start(sk, EAST)
	await _step(0.2)
	player.collision_mask = mask
	# Touching the edge exactly is fine; 0.01 px absorbs float rounding, as in the check beside it.
	_check(_walkable(player.global_position + Vector2(10.0 - 0.01, 0)) and player.global_position.x + 10.0 <= edge_x + 0.01,
		"played out, the body is still on the walkway (x %.1f, edge %.1f)" % [player.global_position.x, edge_x])
	# Off the map: the first cell outside the map stops it the same way.
	var map_w := int(world.get("MAP_W")) if world.get("MAP_W") != null else 121
	_check(not bool(world.call("is_cell_walkable_for_bot", Vector2i(map_w, 5))), "cells outside the map count as not walkable for the dash")

## The step in which a dash moves for the last time is still locked: walking and knock-back added in
## that step would never have been planned.
func _test_last_step_lock() -> void:
	_setup("warrior")
	var spot := _open_spot(80.0)
	player.call("teleport_to", spot)
	await _step(0.02)
	player.skill_executor.motion.start(_motion_skill({"move": "lock", "tracks": [{"on": "cast", "type": "dash", "dist_px": 40.0, "dur": 0.1}]}), EAST)
	var last_locked := true
	while not bool(player.skill_executor.motion.is_idle()):
		player.set("_knock_vel", Vector2(0, 600)) # hit from above in every step of the dash
		var prev := player.global_position
		await _step(DT)
		if player.global_position.distance_to(prev) > 0.0001: # this step moved: it was locked
			last_locked = last_locked and bool(player.skill_executor.locks_movement())
	_check(last_locked, "walking stays locked in the step of the last dash movement")
	_check(absf(player.global_position.y - spot.y) < 0.01 and absf(player.global_position.x - spot.x - 40.0) < 0.3,
		"knock-back in every step, the last one too, never adds to the dash (moved %s)" % str(player.global_position - spot))
	player.set("_knock_vel", Vector2.ZERO)
	await _step(0.02)

## Something appears in the way after the dash was planned: a new wall stops it like move_and_slide
## does; a cell that loses its floor (no collider) stops it as well, checked every step.
func _test_obstacle_changes() -> void:
	_setup("warrior")
	var spot := _open_spot(120.0)
	var sk := _motion_skill({"move": "lock", "tracks": [{"on": "cast", "type": "dash", "dist_px": 90.0, "dur": 0.3}]})
	player.call("teleport_to", spot)
	await _step(0.02)
	player.skill_executor.motion.start(sk, EAST)
	await _step(0.05)
	var wall := StaticBody2D.new()
	wall.collision_layer = 1
	var shape := CollisionShape2D.new()
	var rect := RectangleShape2D.new()
	rect.size = Vector2(16, 64)
	shape.shape = rect
	wall.add_child(shape)
	world.add_child(wall)
	wall.global_position = spot + Vector2(60, 0)
	await _step(0.35)
	_check(player.global_position.x + 10.0 <= spot.x + 52.0 + 0.5 and player.global_position.x > spot.x + 30.0,
		"a wall put in the way during the dash stops it in front (body edge %.1f, wall %.1f)" % [player.global_position.x + 10.0 - spot.x, 52.0])
	wall.free()
	player.call("teleport_to", spot)
	await _step(0.02)
	var cells: Dictionary = world.get("water_cells")
	var cell: Vector2i = world.call("world_to_tile", spot + Vector2(64, 0))
	var edge_x := float(cell.x * 32)
	player.skill_executor.motion.start(sk, EAST)
	await _step(0.05)
	cells[cell] = true
	var always_fits := true
	for i in range(70):
		await _step(DT)
		always_fits = always_fits and bool(player.skill_executor.body_fits(player.global_position))
	cells.erase(cell)
	_check(always_fits and player.global_position.x + 10.0 <= edge_x + 0.01 and player.global_position.x + 10.0 > edge_x - 4.0,
		"a cell that turns to water mid-dash (no collider) stops it at its edge (body edge %.1f, cell %.1f)" % [player.global_position.x + 10.0, edge_x])

## The dash budget is for the whole cast: a dash on every hit, or two at once, stop at max_dash_px.
func _test_dash_budget() -> void:
	_setup("warrior")
	var spot := _open_spot(200.0)
	var limit := SkillData.rt_float("motion.max_dash_px", 96.0)
	for case: Array in [["hit", [{"on": "hit", "type": "dash", "dist_px": 60.0, "dur": 0.05}]],
			["parallel", [{"on": "cast", "type": "dash", "dist_px": 60.0, "dur": 0.05}, {"on": "cast", "type": "dash", "dist_px": 60.0, "dur": 0.05}]]]:
		player.call("teleport_to", spot)
		await _step(0.02)
		player.skill_executor.motion.start(_motion_skill({"tracks": case[1]}), EAST)
		if case[0] == "hit":
			player.skill_executor.motion.emit("hit")
			player.skill_executor.motion.emit("hit")
		await _step(0.15)
		_check(absf(player.global_position.x - spot.x - limit) < 0.3, "%s: dashes of one cast stop at %.0f px together (%.1f)" % [case[0], limit, player.global_position.x - spot.x])

## Opening a panel the step before the leap lands: the real UI path drops the leap before it moves.
func _test_ui_leap() -> void:
	for flag: String in ["ui_modal_open", "transition_locked"]:
		_setup("warrior")
		var spot := _open_spot(170.0)
		player.call("teleport_to", spot)
		await _step(0.02)
		var d := _dummy(spot + Vector2(150, 0))
		player.skill_aim_override = d.global_position
		_check(bool(player.call("try_cast_engine_slot", "e")), "%s: 躍擊 casts" % flag)
		await _step(0.375)
		var before := player.global_position
		player.set(flag, true)
		await _step(DT)
		_check((d.get("hits") as Array).is_empty() and player.global_position.distance_to(before) < 0.01 and not bool(player.skill_executor.is_leaping()) and _at_rest(),
			"%s one step before landing: no landing move, no damage, body at rest" % flag)
		player.set(flag, false)
		await _step(0.1)
		_check((d.get("hits") as Array).is_empty(), "%s: the dropped leap never lands later" % flag)
		d.free()

## The pixel camera (DEC-350) is carried along by a leap or a dash instead of trailing behind it, so
## the landing snap of teleport_to() does not pop the view; the landing shake stays on whole units.
func _test_camera_follow() -> void:
	var cam := player.get_node("Camera2D") as Camera2D
	for case: String in ["leap", "dash"]:
		_setup("warrior")
		var spot := _open_spot(170.0)
		player.call("teleport_to", spot)
		await _step(0.05)
		var d: Node2D = null
		if case == "leap":
			d = _dummy(spot + Vector2(150, 0))
			player.skill_aim_override = d.global_position
			_check(bool(player.call("try_cast_engine_slot", "e")), "camera: 躍擊 casts")
		else:
			player.skill_executor.motion.start(_motion_skill({"move": "lock", "tracks": [{"on": "cast", "type": "dash", "dist_px": 90.0, "dur": 0.15}]}), EAST)
		var max_lag := 0.0
		var whole_shake := true
		var shook := false
		var t := 0.0
		while t < 0.8:
			await _step(DT)
			t += DT
			max_lag = maxf(max_lag, (cam.get("_lag") as Vector2).length())
			whole_shake = whole_shake and cam.offset == cam.offset.round()
			shook = shook or cam.offset != Vector2.ZERO
		_check(player.global_position.x - spot.x > 80.0, "camera %s: the body moved (%.1f px)" % [case, player.global_position.x - spot.x])
		_check(max_lag < 1.0, "camera %s: the view moves with the body, no trailing to pop at the end (lag up to %.2f px)" % [case, max_lag])
		_check(whole_shake and (shook or case == "dash"), "camera %s: the shake offset stays on whole world units" % case)
		_check(not bool(cam.get("follow_tight")), "camera %s: trailing is back on after the move" % case)
		if d != null:
			d.free()

## Diagonal 雙重打擊: the exact steps along the 45 degree line.
func _test_diagonal_double() -> void:
	_setup("ninja")
	var aim := Vector2(1, 1).normalized()
	var spot := _open_spot(100.0)
	_check(_walkable(spot + aim * 90.0) and _walkable(spot + aim * 45.0), "open ground on the 45 degree line")
	player.call("teleport_to", spot)
	await _step(0.02)
	var d := _dummy(spot + aim * 60.0)
	player.skill_caster.reset_all()
	player.skill_aim_override = d.global_position
	_check(bool(player.call("try_cast_engine_slot", "q")), "雙重打擊 casts at an enemy 60 px away at 45 degrees")
	await _step(0.085)
	var first := player.global_position - spot
	await _step(0.24)
	var second := player.global_position - spot
	await _step(0.18)
	_check(first.distance_to(aim * 12.0) < 0.3 and second.distance_to(aim * 20.0) < 0.3,
		"45 degrees: 12 px then 20 px exactly along the aim (%s, %s)" % [str(first), str(second)])
	_check((d.get("hits") as Array).size() == 2 and _at_rest(), "45 degrees: both stabs land, body at rest after")
	d.free()

## Sky city: dash diagonally into the corner of a walkway with the arrow keys held and no colliders:
## every step and every landing keeps the whole body on the walkway.
func _test_bridge_corner() -> void:
	_setup("warrior")
	var cells: Dictionary = world.get("sky_walkable_cells")
	var corner := Vector2i(-999, -999)
	for c: Vector2i in cells.keys():
		var off := func(d: Vector2i) -> bool: return not _walkable(world.call("tile_to_world", c + d))
		if off.call(Vector2i(1, 0)) and off.call(Vector2i(0, 1)) and off.call(Vector2i(1, 1)) and off.call(Vector2i(2, 2)) \
				and _walkable(world.call("tile_to_world", c - Vector2i(1, 1))) and _walkable(world.call("tile_to_world", c - Vector2i(1, 0))) \
				and _walkable(world.call("tile_to_world", c - Vector2i(0, 1))) and _walkable(world.call("tile_to_world", c)):
			corner = c
			break
	_check(corner.x > -999, "found a south-east walkway corner over open sky (%s)" % str(corner))
	if corner.x <= -999:
		return
	player.call("teleport_to", world.call("tile_to_world", corner - Vector2i(1, 1)))
	await _step(0.02)
	var mask := player.collision_mask
	player.collision_mask = 0 # as if the void had no barrier collider
	Input.action_press("move_right")
	Input.action_press("move_down")
	player.skill_executor.motion.start(_motion_skill({"move": "free", "tracks": [{"on": "cast", "type": "dash", "dist_px": 90.0, "dur": 0.2}]}), Vector2(1, 1).normalized())
	var fits := true
	for i in range(80):
		await _step(DT)
		fits = fits and bool(player.skill_executor.body_fits(player.global_position))
		if player.skill_executor.motion.is_idle():
			break
	var stop := player.global_position
	Input.action_release("move_right")
	Input.action_release("move_down")
	player.collision_mask = mask
	await _step(0.05)
	var corner_px := Vector2((corner + Vector2i(1, 1)) * 32)
	_check(fits and stop.x + 9.0 <= corner_px.x + 0.01 and stop.y + 9.0 <= corner_px.y + 0.01 and stop.x + 9.0 >= corner_px.x - 2.5,
		"diagonal dash with the keys held stops inside the corner, the body on the walkway every step (%s, corner %s)" % [str(stop), str(corner_px)])

## The executor and its motion are freed with the player (no strong cycle between them).
func _test_release() -> void:
	var p: CharacterBody2D = (load("res://scenes/player.tscn") as PackedScene).instantiate()
	root.add_child(p)
	await process_frame
	var ex: WeakRef = weakref(p.get("skill_executor"))
	var mo: WeakRef = weakref((p.get("skill_executor") as RefCounted).get("motion"))
	(p.get("skill_executor") as RefCounted).get("motion").call("start", _motion_skill(ALL_TRACKS), EAST)
	p.free()
	await process_frame
	_check(ex.get_ref() == null and mo.get_ref() == null, "freeing the player frees its skill executor and motion")
