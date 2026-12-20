extends SceneTree

## MOTION-2 (DEC-355): the lancer's four skills on the motion timeline.
## - Q 突刺 lunges up to 40 px toward the aim (stopping in front of the first enemy) before the
##   thrust lands at 120 ms; W 霸王槍 crouches in two steps while charging, lands at 1000 ms, then
##   lunges up to 28 px; E 龍捲風 floats 10 px around its 100 ms column; R 槍連擊 leans left and right
##   in turn and never moves the feet.
## - Hit times are those of DEC-347; auto-battle reach of the four is unchanged.
## - The thrust of Q starts where the cast started, so the lunge does not lengthen it (120 / 135 px
##   hit, 145 / 175 px miss, as before the motion). Walking is locked exactly as before: never by Q
##   and E, by W only while it charges (1000 ms); the W lunge after the blow does not lock it.
## - An opened window, death or a scene change puts BodyRoot, the dash and the camera back at once.

const JobSystem = preload("res://scripts/core/job_system.gd")
const SkillData = preload("res://scripts/skills/skill_data.gd")
const Saves = preload("res://scripts/save_manager.gd")

const DT := 0.005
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
var spot := Vector2.INF
var _now := 0.0
var _checks := 0
var _failures := 0

func _initialize() -> void:
	_run.call_deferred()
	create_timer(240.0).timeout.connect(func():
		printerr("[FAIL] verify_lancer_motion timed out")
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

func _run() -> void:
	await process_frame
	var stamp := Time.get_ticks_usec()
	Saves.save_path = "user://verify_lancer_motion_%d.json" % stamp
	Saves.account_path = "user://verify_lancer_motion_account_%d.json" % stamp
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
	for i in range(4):
		await physics_frame
	for bot in get_nodes_in_group("bots"):
		(bot as Node).set_physics_process(false)
	player.set_physics_process(false)
	Engine.time_scale = DT * Engine.physics_ticks_per_second
	spot = _open_spot(200.0)
	_check(spot != Vector2.INF, "found 200 px of open ground east of the spawn")

	_test_config()
	await _test_q()
	await _test_q_range()
	await _test_locks()
	await _test_w()
	await _test_e()
	await _test_r()
	await _test_cancel()

	Engine.time_scale = 1.0
	_cleanup()
	print("VERIFY_LANCER_MOTION %d checks, %d failures" % [_checks, _failures])
	quit(0 if _failures == 0 else 1)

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

func _setup(gender: String = "male") -> void:
	for e in get_nodes_in_group("enemies"):
		e.free()
	player.ui_modal_open = false
	player.call("set_character", "lancer", gender)
	player.level = 100
	player.job_tier = 4
	player.unlocked_skill_ids = JobSystem.expected_unlocked_skills("lancer", 4)
	player.equipment_slots["weapon"] = null
	player.call("select_slot", 0)
	player.call("recalculate_stats")
	player.hp = player.max_hp
	player.set("_is_dead", false)
	player.call("_apply_character_frames", true)
	player.call("teleport_to", spot)
	player.skill_caster.reset_all()
	_now = 0.0

func _dummy(offset: Vector2) -> Node2D:
	var d := CharacterBody2D.new()
	d.set_script(dummy_script)
	(world.get("enemy_container") as Node).add_child(d)
	d.global_position = player.global_position + offset
	return d

func _cast(slot: String, at: Vector2) -> bool:
	player.skill_aim_override = at
	_now = 0.0
	return bool(player.call("try_cast_engine_slot", slot))

func _body() -> Node2D:
	return player.get("_body_root")

func _at_rest() -> bool:
	var b := _body()
	return b.position == Vector2.ZERO and b.scale == Vector2.ONE and b.rotation == 0.0 \
		and player.get("_skill_motion_vel") == Vector2.ZERO and (player.get_node("Camera2D") as Camera2D).offset == Vector2.ZERO

func _hits(d: Node2D) -> int:
	return (d.get("hits") as Array).size()

func _test_config() -> void:
	var auto: Node = player.get("auto_battle")
	var basic := float(player.call("get_primary_attack_range"))
	var reach := {"SK-LAN-01": 130.0, "SK-LAN-02": 150.0, "SK-LAN-03": 300.0, "SK-LAN-04": 120.0}
	for sid: String in reach:
		var sk := SkillData.get_skill(sid)
		var m: Variant = SkillData.get_mech(sk, "motion", null)
		_check(m is Dictionary and SkillData.validate_motion(m).is_empty(), "%s has a valid motion block" % sid)
		var got := float(auto.call("_skill_reach", sk))
		_check(is_equal_approx(got, maxf(float(reach[sid]), basic)), "%s auto-battle reach unchanged (%.0f)" % [sid, got])

## Q: squash, lunge 40 px with a lean and afterimages, the thrust lands at 120 ms from the new spot,
## a small shake; then rest. An enemy close in front stops the lunge 22 px short of it.
func _test_q() -> void:
	_setup()
	var from := player.global_position
	var far := _dummy(Vector2(120, 0))
	_check(_cast("q", far.global_position), "Q casts")
	await _tick_to(0.08)
	var leaning := _body().rotation > 0.0 and _body().scale.x > 1.0
	await _tick_to(0.115)
	var early := _hits(far)
	await _tick_to(0.125)
	var shaking := (player.get_node("Camera2D") as Camera2D).offset != Vector2.ZERO
	_check(leaning, "Q: leans toward the aim and stretches during the lunge")
	_check(early == 0 and _hits(far) == 1 and shaking, "Q: the thrust lands at 120 ms (not before), the camera shakes on it")
	await _tick_to(0.4)
	var moved := player.global_position - from
	_check(absf(moved.x - 40.0) <= 0.6 and absf(moved.y) < 0.5, "Q: the lunge moves the feet 40 px east (%s)" % str(moved))
	_check(_at_rest(), "Q: BodyRoot and camera at rest after the motion")

	_setup()
	from = player.global_position
	var near := _dummy(Vector2(40, 0))
	_cast("q", near.global_position)
	await _tick_to(0.4)
	moved = player.global_position - from
	_check(moved.x <= 18.0 + 0.6 and _hits(near) == 1, "Q: an enemy 40 px ahead stops the lunge in front of it (moved %.1f px) and is hit" % moved.x)

## Q hits along the line from where it was cast: 120 and 135 px east are hit, 145 and 175 px are not.
func _test_q_range() -> void:
	var got: Array = []
	for dist: float in [120.0, 135.0, 145.0, 175.0]:
		_setup()
		var d := _dummy(Vector2(dist, 0))
		_cast("q", d.global_position)
		await _tick_to(0.4)
		got.append(_hits(d))
	_check(got == [1, 1, 0, 0], "Q: an enemy 120 / 135 / 145 / 175 px east takes %s hits (want [1, 1, 0, 0], as before the lunge)" % str(got))

## Walking lock of each cast sampled every step, as before the motion: Q and E never, W while charging.
func _test_locks() -> void:
	for spec: Array in [["q", 0.0, 0.4], ["e", 0.0, 0.5], ["w", 1.0, 1.4]]:
		_setup()
		var t := _dummy(Vector2(100, 0))
		_cast(str(spec[0]), t.global_position)
		var bad: Array = []
		while _now < float(spec[2]) - 0.0001:
			var want := _now < float(spec[1]) - 0.0001
			if bool(player.skill_executor.call("locks_movement")) != want:
				bad.append("%.3f" % _now)
			await _tick_to(_now + DT)
		_check(bad.is_empty(), "%s: walking locked %s (wrong at %s)" % [str(spec[0]).to_upper(), "never" if float(spec[1]) == 0.0 else "until %d ms" % int(float(spec[1]) * 1000.0), str(bad.slice(0, 4))])
		player.skill_executor.interrupt("reset")

## W: the body crouches in two steps while charging (overlordcharge frames 1 and 2), the blow lands
## at 1000 ms, then a lunge that stops in front of the target.
func _test_w() -> void:
	_setup()
	var from := player.global_position
	var t := _dummy(Vector2(100, 0))
	var sprite: AnimatedSprite2D = player.get("_sprite")
	_check(_cast("w", t.global_position), "W casts")
	await _tick_to(0.4)
	var first := [String(sprite.animation), sprite.frame, _body().scale.y]
	await _tick_to(0.8)
	var second := [String(sprite.animation), sprite.frame, _body().scale.y]
	_check(first[0] == "overlordcharge_e" and first[1] == 0 and second[0] == "overlordcharge_e" and second[1] == 1
		and float(second[2]) < float(first[2]) and float(first[2]) < 1.0,
		"W: two crouch steps while charging, lower each time (%s, %s)" % [str(first), str(second)])
	_check(player.global_position == from, "W: the feet stay put while charging")
	await _tick_to(0.995)
	var early := _hits(t)
	await _tick_to(1.005)
	_check(early == 0 and _hits(t) == 1, "W: the blow lands at 1000 ms")
	await _tick_to(1.4)
	var moved := player.global_position - from
	_check(moved.x > 4.0 and moved.x <= 28.6 and _at_rest(), "W: lunges up to 28 px toward the target after the blow, then rests (moved %.1f px)" % moved.x)

## E: tornadosummon -> tornadofloat while the body floats 10 px; the column still rises at 100 ms.
func _test_e() -> void:
	_setup("female")
	var from := player.global_position
	var t := _dummy(Vector2(80, 0))
	var sprite: AnimatedSprite2D = player.get("_sprite")
	_check(_cast("e", t.global_position), "E casts")
	await _tick_to(0.03)
	var summon := String(sprite.animation)
	await _tick_to(0.095)
	var before := _tornadoes()
	await _tick_to(0.105)
	var after := _tornadoes()
	await _tick_to(0.19)
	var lift := -_body().position.y
	var floating := String(sprite.animation)
	_check(summon == "tornadosummon_e" and floating == "tornadofloat_e" and lift >= 9.5 and lift <= 10.01,
		"E: raises the spear (%s), then floats %.1f px (%s)" % [summon, lift, floating])
	_check(before == 0 and after == 1, "E: the column rises at 100 ms")
	await _tick_to(0.5)
	_check(_at_rest() and player.global_position == from, "E: lands where it stood, BodyRoot and camera at rest")
	player.skill_executor.interrupt("reset")

func _tornadoes() -> int:
	return (world.get("projectile_container") as Node).get_children().filter(func(c: Node) -> bool:
		return str(c.get("mode")) == "tornado" and not c.is_queued_for_deletion()).size()

## R: each stab leans the other way, the feet never move, every second round takes the rushalt pose;
## the second press stops it and the body rests.
func _test_r() -> void:
	_setup()
	var from := player.global_position
	var t := _dummy(Vector2(90, 0))
	var sprite: AnimatedSprite2D = player.get("_sprite")
	_check(_cast("r", t.global_position), "R casts")
	await _tick_to(0.08)
	var lean1 := _body().rotation
	var anim1 := String(sprite.animation)
	await _tick_to(0.26)
	var lean2 := _body().rotation
	var anim2 := String(sprite.animation)
	_check(lean1 * lean2 < 0.0, "R: the stabs lean one way, then the other (%.3f, %.3f)" % [lean1, lean2])
	_check(anim1 == "rush_e" and anim2 == "rushalt_e", "R: the second round stabs with the other pose (%s, %s)" % [anim1, anim2])
	player.call("try_cast_engine_slot", "r")
	await _tick_to(0.6)
	_check(_hits(t) == 2 and player.global_position == from and _at_rest() and not bool(player.skill_executor.call("is_channeling")),
		"R: the second press stops it, the feet never moved and the body rests (%d stabs)" % _hits(t))

## An opened window, death or a scene change in the middle of a motion puts everything back at once.
func _test_cancel() -> void:
	for how: String in ["ui", "death", "scene_change"]:
		for slot: String in ["q", "w", "e"]:
			_setup()
			var t := _dummy(Vector2(120, 0))
			_cast(slot, t.global_position)
			await _tick_to({"q": 0.08, "w": 0.5, "e": 0.19}[slot])
			var b := _body()
			var busy := b.position != Vector2.ZERO or b.scale != Vector2.ONE or b.rotation != 0.0
			match how:
				"ui":
					player.ui_modal_open = true
					await _tick_to(_now + DT)
				"death":
					player.call("_apply_hp_loss", 99999999, Vector2.ZERO, null)
				"scene_change":
					player.call("on_scene_changing")
			var rest := _at_rest()
			var at := player.global_position
			var dealt := _hits(t)
			await _tick_to(_now + 1.0)
			# Q and W are cut before their blow; E's column has risen, and like before only death ends it.
			var want_hits := dealt if slot != "e" or how == "death" else _hits(t)
			_check(busy and rest and player.global_position.distance_to(at) < 0.01 and _at_rest() and _hits(t) == want_hits and (slot == "e" or dealt == 0),
				"%s during %s: BodyRoot, dash and camera back at once, nothing moves after, no damage after it (%d then %d)" % [how, slot.to_upper(), dealt, _hits(t)])
			player.ui_modal_open = false
			if how == "death":
				player.call("_respawn_at_core")
			player.skill_executor.interrupt("reset")
