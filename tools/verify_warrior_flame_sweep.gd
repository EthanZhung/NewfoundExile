extends SceneTree

## Verification for SK-WAR-02 270-degree flame sweep (4-dir body art + 270-deg flame VFX + 420 ms shared clock).
## Deterministic fixed-data checks stepped manually by physics delta (no randomness, no playtest window).

const JobSystem = preload("res://scripts/core/job_system.gd")
const SkillData = preload("res://scripts/skills/skill_data.gd")
const SkillVfx = preload("res://scripts/skills/skill_vfx.gd")
const Saves = preload("res://scripts/save_manager.gd")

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

const DIRS4: Array[String] = ["e", "w", "s", "n"]
const DIAG_DIRS: Array[String] = ["ne", "nw", "se", "sw"]
const SWEEP_MS: Array[int] = [22, 21, 22, 22, 21, 22, 43, 44, 43, 33, 34, 33, 32, 32, 32, 32, 32, 19, 19, 18, 19, 19, 18, 19, 19, 16, 16, 17, 16, 16, 17, 16, 16]
const STARTS_MS: Array[int] = [0, 90, 170, 260, 320, 380, 420]

var game: Node2D
var world: Node2D
var player: CharacterBody2D
var dummy_script: GDScript
var _checks := 0
var _failures := 0

func _initialize() -> void:
	_run.call_deferred()
	create_timer(120.0).timeout.connect(func():
		printerr("[FAIL] verify_warrior_flame_sweep timed out")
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
	SkillVfx.set_enabled(true)
	if is_instance_valid(game):
		game.free()
	game = null
	Saves.delete_save()
	Saves.delete_account_save()

func _run() -> void:
	await process_frame
	JobSystem._get_skills_config()["skills"]["SK-WAR-02"]["disabled"] = false # off in game (DEC-407); its mechanics stay covered
	var stamp := Time.get_ticks_usec()
	Saves.save_path = "user://verify_warrior_flame_sweep_%d.json" % stamp
	Saves.account_path = "user://verify_warrior_flame_sweep_account_%d.json" % stamp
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

	_test_group1_assets_mapping_and_vfx_transform()
	await _test_group2_frame_boundaries_and_step_over()
	await _test_group3_arc_radius_and_stats()
	await _test_group4_move_interrupts_and_vfx_disabled()

	_cleanup()
	print("VERIFY_WARRIOR_FLAME_SWEEP %d checks, %d failures" % [_checks, _failures])
	quit(0 if _failures == 0 else 1)

# -------------------------------------------------------------------------------------------
# Helpers
# -------------------------------------------------------------------------------------------

func _setup(gender: String = "male") -> void:
	for a: String in ["move_left", "move_right", "move_up", "move_down"]:
		Input.action_release(a)
	for e in get_nodes_in_group("enemies"):
		e.free()
	for c in (world.get("projectile_container") as Node).get_children():
		c.free()
	SkillVfx.set_enabled(true)
	player.set("_is_dead", false)
	player.ui_modal_open = false
	player.transition_locked = false
	player.call("set_character", "warrior", gender)
	player.level = 100
	player.job_tier = 4
	player.unlocked_skill_ids = JobSystem.expected_unlocked_skills("warrior", 4)
	player.equipment_slots["weapon"] = null
	player.call("recalculate_stats")
	player.hp = player.max_hp
	player.set("_invuln_timer", 0.0)
	player.call("clear_mouse_move_target")
	player.call("teleport_to", world.call("get_spawn_world_pos"))
	player._physics_process(1.0 / 60.0)

func _dummy(offset: Vector2) -> Node2D:
	var d := CharacterBody2D.new()
	d.set_script(dummy_script)
	(world.get("enemy_container") as Node).add_child(d)
	d.global_position = player.global_position + offset
	return d

func _cast_q(aim_dir: Vector2) -> bool:
	player.skill_aim_override = player.global_position + aim_dir * 80.0
	return bool(player.call("try_use_skill_slot", "q"))

func _hints() -> Array:
	return (world.get("projectile_container") as Node).get_children().filter(func(c: Node) -> bool:
		return not c.is_queued_for_deletion() and str(c.get("mode")) == "strike")

func _arts() -> Array:
	return (world.get("projectile_container") as Node).get_children().filter(func(c: Node) -> bool:
		return not c.is_queued_for_deletion() and c is SkillVfx)

# -------------------------------------------------------------------------------------------
# Group 1: Assets, 4-dir mapping, unquantized theta, no-flip transform, 270-deg clip
# -------------------------------------------------------------------------------------------

func _test_group1_assets_mapping_and_vfx_transform() -> void:
	# Slot & config preservation (Q=SK-WAR-02, W=SK-WAR-01)
	_check(SkillData.get_skill_id_for_slot("warrior", "Q") == "SK-WAR-02" \
		and SkillData.get_skill_id_for_slot("warrior", "W") == "SK-WAR-01",
		"warrior Q stays SK-WAR-02 and W stays SK-WAR-01")
	var sk := SkillData.get_skill("SK-WAR-02")
	var mech: Dictionary = sk["mechanics"]
	_check(not mech.has("hits_behind") and is_equal_approx(float(mech["arc_degrees"]), 270.0) \
		and is_equal_approx(float(sk["radius_px"]), 145.0) and is_equal_approx(float(sk["damage_mult"]), 2.0) \
		and is_equal_approx(float(sk["cooldown_sec"]), 1.5),
		"SK-WAR-02 config: 270 deg, radius 145, 2.0x, CD 1.5s, hits_behind removed")

	# Male/Female 4-direction x 6 frames (110x99, 90/80/90/60/60/40 ms, no diagonal sweep clips)
	var art_mgr: Node = root.get_node("PixelArt")
	# This checks the files of the normal set; verify_hd_character compares the 2x set with it (DEC-386).
	art_mgr.hd_art = {"characters": false}
	var cfg: Dictionary = (load("res://scripts/equipment/weapon_hold_styles.gd") as GDScript).armed_set_for("warrior", "weapon_warrior_greatsword")
	for g: String in ["male", "female"]:
		var sf: SpriteFrames = art_mgr.get_armed_sprite_frames(cfg["frames"], g, cfg["skill_frames"])
		var bad: Array[String] = []
		for d: String in DIRS4:
			var anim := "sweep_" + d
			if not sf.has_animation(anim) or sf.get_frame_count(anim) != 33 or sf.get_animation_loop(anim):
				bad.append(anim)
				continue
			for i in range(33):
				var tex := sf.get_frame_texture(anim, i)
				var ms := roundi(sf.get_frame_duration(anim, i) / sf.get_animation_speed(anim) * 1000.0)
				var want_path := "res://assets/characters/v2/warrior/%s_sword_sweep/%s_%d.png" % [g, anim, i]
				if tex == null or tex.get_size() != Vector2(110, 99) or ms != SWEEP_MS[i] or tex.resource_path != want_path:
					bad.append("%s_%d(sz=%s,ms=%d)" % [anim, i, str(tex.get_size() if tex != null else Vector2.ZERO), ms])
		for diag: String in DIAG_DIRS:
			if sf.has_animation("sweep_" + diag):
				bad.append("stale_diag_" + diag)
		_check(bad.is_empty(), "%s: 4 cardinal sweep dirs x 33 continuous frames, 110x99, 800 ms total, no diagonal clips (bad=%s)" % [g, str(bad)])
	art_mgr.hd_art = {} # as configured

	# 8-dir center mapping table & zero-vector fallback
	var expected_map := {"e": "e", "ne": "e", "se": "e", "w": "w", "nw": "w", "sw": "w", "n": "n", "s": "s"}
	var map_ok := true
	for d8: String in expected_map:
		var want4: String = expected_map[d8]
		map_ok = map_ok and (player.dir8_to_dir4(d8) == want4) and (player.vec_to_dir4(Vector2.ZERO, d8) == want4)
	_check(map_ok, "8-dir center table & zero-vector fallback: e/ne/se->e, w/nw/sw->w, n->n, s->s")

	# Continuous 44/45/46 boundary across all four diagonal borders
	var boundary_cases := [
		[44.0, "e"], [45.0, "e"], [46.0, "s"],
		[-44.0, "e"], [-45.0, "e"], [-46.0, "n"],
		[134.0, "s"], [135.0, "w"], [136.0, "w"],
		[-134.0, "n"], [-135.0, "w"], [-136.0, "w"],
	]
	var bound_bad: Array[String] = []
	for bc: Array in boundary_cases:
		var v := Vector2.RIGHT.rotated(deg_to_rad(float(bc[0])))
		var got: String = player.vec_to_dir4(v, "n")
		if got != str(bc[1]):
			bound_bad.append("%s->%s(want %s)" % [str(bc[0]), got, str(bc[1])])
	_check(bound_bad.is_empty(), "44/45/46 deg cardinal boundaries (exact 45 deg ties resolve horizontally) bad=%s" % str(bound_bad))

	# VFX transform: no Y-flip in all 4 cardinal + 4 diagonal directions (det > 0, clockwise), other skills still flip
	var host := Node2D.new()
	root.add_child(host)
	var xform_bad: Array[String] = []
	var clip_bad: Array[String] = []
	for deg: float in [0.0, 45.0, 46.0, 90.0, 135.0, 180.0, 225.0, 270.0, 315.0]:
		var dir := Vector2.RIGHT.rotated(deg_to_rad(deg))
		var fx: Node2D = SkillVfx.play(host, "SK-WAR-02", "once", Vector2.ZERO, {"size": 145.0, "dir": dir, "clip_arc_deg": 270.0})
		if fx == null:
			xform_bad.append("null@%d" % int(deg))
			continue
		var m: Transform2D = fx.get("_matrix")
		var origin_pt: Vector2 = m * Vector2(160.0, 160.0)
		var front_pt: Vector2 = m * Vector2(305.0, 160.0) # 160 + 145 along +X
		var cw_pt: Vector2 = m * Vector2(160.0, 305.0)    # 160 + 145 along +Y (90 deg CW on screen)
		if m.determinant() <= 0.0 or not is_equal_approx(m.determinant(), 1.0) \
				or origin_pt.length() > 0.01 \
				or front_pt.distance_to(dir * 145.0) > 0.05 \
				or cw_pt.distance_to(dir.rotated(PI * 0.5) * 145.0) > 0.05:
			xform_bad.append("deg=%d(det=%.2f)" % [int(deg), m.determinant()])
		# 270-deg concave clip: back 90-deg notch must stay empty, front/sides included, triangulable
		var end_pt: Vector2 = fx.get("_origin") + fx.get("_cell")
		var o: Vector2 = fx.get("_origin")
		var quad: PackedVector2Array = m * PackedVector2Array([o, Vector2(end_pt.x, o.y), end_pt, Vector2(o.x, end_pt.y)])
		var clip_poly: PackedVector2Array = fx.get("_clip")
		var pieces: Array[PackedVector2Array] = Geometry2D.intersect_polygons(quad, clip_poly)
		var front_in := false
		var side_in := false
		var back_in := false
		var tri_ok := not pieces.is_empty()
		for poly: PackedVector2Array in pieces:
			if Geometry2D.triangulate_polygon(poly).is_empty():
				tri_ok = false
			if Geometry2D.is_point_in_polygon(dir * 80.0, poly):
				front_in = true
			if Geometry2D.is_point_in_polygon(dir.rotated(deg_to_rad(120.0)) * 80.0, poly):
				side_in = true
			for bad_ang: float in [180.0, 140.0, -140.0]:
				if Geometry2D.is_point_in_polygon(dir.rotated(deg_to_rad(bad_ang)) * 60.0, poly):
					back_in = true
		if not tri_ok or not front_in or not side_in or back_in:
			clip_bad.append("deg=%d(tri=%s,f=%s,s=%s,back=%s)" % [int(deg), str(tri_ok), str(front_in), str(side_in), str(back_in)])
	_check(xform_bad.is_empty(), "SK-WAR-02 VFX has no Y-flip (det=1, clockwise, radius=145) across all angles (bad=%s)" % str(xform_bad))
	_check(clip_bad.is_empty(), "SK-WAR-02 270-deg concave clip excludes back 90-deg notch and triangulates cleanly (bad=%s)" % str(clip_bad))

	# Other directional skills keep Y-flip when dir.x < 0
	var other_left: Node2D = SkillVfx.play(host, "SK-LAN-01", "once", Vector2.ZERO, {"size": 130.0, "dir": Vector2.LEFT})
	_check(other_left != null and (other_left.get("_matrix") as Transform2D).determinant() < 0.0,
		"other directional skills (SK-LAN-01) retain default Y-flip for dir.x < 0")

	# Schedule starts_ms preserved verbatim (even if hit_times or fit are passed)
	var fx_ht: Node2D = SkillVfx.play(host, "SK-WAR-02", "once", Vector2.ZERO, {"size": 145.0, "dir": Vector2.RIGHT, "hit_times": [0.17]})
	var fx_fit: Node2D = SkillVfx.play(host, "SK-WAR-02", "once", Vector2.ZERO, {"size": 145.0, "dir": Vector2.RIGHT, "fit": 0.42})
	var got_ht: Array[int] = []
	var got_fit: Array[int] = []
	for t: float in fx_ht.get("_starts"):
		got_ht.append(roundi(t * 1000.0))
	for t: float in fx_fit.get("_starts"):
		got_fit.append(roundi(t * 1000.0))
	_check(got_ht == STARTS_MS and got_fit == STARTS_MS,
		"VFX starts_ms stays [0,90,170,260,320,380,420] (first two frames stay 90/80 ms, not 85/85) got=%s/%s" % [str(got_ht), str(got_fit)])
	host.free()

	# Selecting 4-dir body clip does NOT quantize theta & stays locked mid-swing; no basic-attack swing arc
	_setup("female")
	var aim46 := Vector2.RIGHT.rotated(deg_to_rad(46.0))
	_cast_q(aim46)
	var sprite: AnimatedSprite2D = player.get("_sprite")
	var arts := _arts()
	var hints := _hints()
	var arc_children := player.get_children().filter(func(c: Node) -> bool:
		return c is Sprite2D and (c as Sprite2D).texture == root.get_node("PixelArt").get_tex("swing_arc"))
	_check(sprite.animation == &"sweep_s" and arts.size() == 1 and hints.size() == 1,
		"46 deg cast picks cardinal body clip sweep_s (got %s)" % str(sprite.animation))
	_check((hints[0].get("cone_dir") as Vector2).is_equal_approx(aim46) \
		and (arts[0].get("_starts") as Array).size() - 1 == 33,
		"body clip quantization keeps unquantized hint angle theta (46 deg) and plays 33-frame body-aligned sweep VFX")
	_check(bool(player.get("_swing_arc_spawned")) and arc_children.is_empty(),
		"SK-WAR-02 does not spawn an extra basic-attack swing arc")
	# Walking west mid-swing must not switch sweep_s to another direction
	Input.action_press("move_left")
	player._physics_process(0.10)
	_check(sprite.animation == &"sweep_s", "body clip stays sweep_s when walking west mid-swing (got %s)" % str(sprite.animation))
	Input.action_release("move_left")

# -------------------------------------------------------------------------------------------
# Group 2: Exact frame boundaries (169/170/259/260/419/420 ms) & single-step crossing
# -------------------------------------------------------------------------------------------

func _test_group2_frame_boundaries_and_step_over() -> void:
	_setup("male")
	var d := _dummy(Vector2(80.0, 0.0))
	var sprite: AnimatedSprite2D = player.get("_sprite")
	_check(_cast_q(Vector2.RIGHT), "SK-WAR-02 casts")
	var art: Node2D = _arts()[0]
	_check(sprite.animation == &"sweep_e" and sprite.frame == 0 and art.get_frame() == 0 and d.get("hits") == 0,
		"0 ms: F1 (frame 0) body & 33f sweep VFX, 0 damage")
	_check(is_equal_approx(player.skill_caster.get_cooldown_remaining("SK-WAR-02"), 1.5),
		"cooldown 1.5 s starts immediately on cast")

	# 129 ms -> frame 5; 130 ms -> frame 6 (crouch grip -> draw sword from scabbard)
	player._physics_process(0.129)
	_check(sprite.frame == 5 and art.get_frame() == 5 and d.get("hits") == 0, "129 ms: frame 5 body & VFX 1:1 synced, 0 damage")
	player._physics_process(0.001)
	_check(sprite.frame == 6 and art.get_frame() == 6 and d.get("hits") == 0, "130 ms: frame 6 crouch-grip body & VFX 1:1 synced, 0 damage")

	# 260 ms -> frame 9 (half-drawn -> unsheathing), 0 damage
	player._physics_process(0.130)
	_check(sprite.frame == 9 and art.get_frame() == 9 and d.get("hits") == 0, "260 ms: frame 9 draw-out body & VFX 1:1 synced, 0 damage")

	# 359 ms -> frame 11 (coiled whip windup), 0 damage
	player._physics_process(0.099)
	_check(sprite.frame == 11 and art.get_frame() == 11 and d.get("hits") == 0 \
		and bool(player.skill_executor.is_strike_pending()),
		"359 ms: frame 11, 0 damage, strike still pending")

	# 360 ms -> frame 12 (slash launch), exactly 1 hit
	player._physics_process(0.001)
	_check(sprite.frame == 12 and art.get_frame() == 12 and d.get("hits") == 1 \
		and not bool(player.skill_executor.is_strike_pending()),
		"360 ms: frame 12 body & VFX 1:1 synced, exactly 1 hit (hits=%d)" % d.get("hits"))

	# 519 ms -> frame 16 (mid-slash sweep), still 1 hit
	player._physics_process(0.159)
	_check(sprite.frame == 16 and art.get_frame() == 16 and d.get("hits") == 1,
		"519 ms: frame 16 body & VFX 1:1 synced, still 1 hit")

	# 520 ms -> frame 17 (follow-through)
	player._physics_process(0.001)
	_check(sprite.frame == 17 and art.get_frame() == 17 and d.get("hits") == 1,
		"520 ms: frame 17 body & VFX 1:1 synced, still 1 hit")

	# 670 ms -> frame 25 (guard settle)
	player._physics_process(0.150)
	_check(sprite.frame == 25 and art.get_frame() == 25, "670 ms: frame 25 body & VFX 1:1 synced")

	# 799 ms -> still locked (no basic attack, skill, jump, or hotbar cancel)
	player._physics_process(0.129)
	var locked_before: bool = bool(player.skill_executor.strike_locks_actions())
	player.call("trigger_jump")
	player.call("_do_primary_action", d.global_position)
	var blocked_skill := bool(player.call("try_use_skill_slot", "r"))
	player.call("select_slot", 2)
	_check(locked_before and sprite.animation == &"sweep_e" and sprite.frame == 32 and art.get_frame() == 32 \
		and not blocked_skill and float(player.get("_jump_timer")) <= 0.0 and d.get("hits") == 1,
		"799 ms: still frame 32 & locked (body & VFX 1:1); jump/basic/skill/hotbar cannot cancel")
	player.call("select_slot", 0)

	# 800 ms -> unlocked & cleared
	player._physics_process(0.001)
	await process_frame
	_check(not bool(player.skill_executor.strike_locks_actions()) and _arts().is_empty() and _hints().is_empty() \
		and not String(sprite.animation).begins_with("sweep_") and d.get("hits") == 1,
		"800 ms: unlocked, VFX/hint cleared, body returned to %s, still 1 hit" % str(sprite.animation))
	player.call("trigger_jump")
	_check(float(player.get("_jump_timer")) > 0.0, "800 ms+: jump is allowed immediately after unlock")

	# Single-step crossing 360 ms (0 -> 450 ms -> 900 ms) neither misses nor double-hits
	_setup("male")
	var d2 := _dummy(Vector2(80.0, 0.0))
	_cast_q(Vector2.RIGHT)
	player._physics_process(0.450)
	_check(d2.get("hits") == 1 and sprite.frame == 14, "single 450 ms step crossing 360 ms hits exactly once (frame 14 mid-slash)")
	player._physics_process(0.450)
	await process_frame
	_check(d2.get("hits") == 1 and not bool(player.skill_executor.strike_locks_actions()) and _arts().is_empty(),
		"continuing past 800 ms does not double-hit and clears VFX")

	# Single giant step crossing both 360 ms and 800 ms (0 -> 900 ms) hits once and clears
	_setup("male")
	var d3 := _dummy(Vector2(80.0, 0.0))
	_cast_q(Vector2.RIGHT)
	player._physics_process(0.900)
	await process_frame
	_check(d3.get("hits") == 1 and not bool(player.skill_executor.strike_locks_actions()) and _arts().is_empty(),
		"single 900 ms step crossing both 360 ms and 800 ms hits once and cleans up")

# -------------------------------------------------------------------------------------------
# Group 3: 270-deg arc boundaries (+-135 in, +-136 & 180 out), 157/158 px reach, 2.0x mult
# -------------------------------------------------------------------------------------------

func _test_group3_arc_radius_and_stats() -> void:
	for aim_deg: float in [0.0, 46.0, 180.0, 270.0]:
		_setup("male")
		var aim := Vector2.RIGHT.rotated(deg_to_rad(aim_deg))
		var ang_cases := {0.0: 1, 135.0: 1, -135.0: 1, 136.0: 0, -136.0: 0, 180.0: 0}
		var ds := {}
		for rel: float in ang_cases:
			ds[rel] = _dummy(aim.rotated(deg_to_rad(rel)) * 100.0)
		var r157 := _dummy(aim * 157.0)
		var r158 := _dummy(aim * 158.0)
		var same := _dummy(Vector2.ZERO)
		var back5 := _dummy(-aim * 5.0)
		_cast_q(aim)
		player._physics_process(0.360)
		var bad: Array[String] = []
		for rel: float in ang_cases:
			if ds[rel].get("hits") != ang_cases[rel]:
				bad.append("ang=%s(got %d)" % [str(rel), ds[rel].get("hits")])
		_check(bad.is_empty(), "aim=%d deg at r=100: +-135 deg hit, +-136 & 180 excluded (bad=%s)" % [int(aim_deg), str(bad)])
		_check(r157.get("hits") == 1 and r158.get("hits") == 0,
			"aim=%d deg reach: 157 px hit (%d), 158 px excluded (%d)" % [int(aim_deg), r157.get("hits"), r158.get("hits")])
		_check(same.get("hits") == 1 and back5.get("hits") == 0,
			"aim=%d deg point-blank: 0 px hit (%d), 5 px behind excluded (%d)" % [int(aim_deg), same.get("hits"), back5.get("hits")])

	# Damage multiplier 2.0x verification (no defense, guaranteed non-crit or crit check)
	_setup("male")
	var atk := int(player.get_combat_stats()["attack"])
	var dmg_dummy := _dummy(Vector2(60.0, 0.0))
	seed(4242)
	_cast_q(Vector2.RIGHT)
	player._physics_process(0.360)
	var base2x := int(floor(float(atk) * 2.0))
	var dealt := int(dmg_dummy.get("last_damage"))
	_check(dealt == base2x or dealt >= int(floor(float(base2x) * 1.5)),
		"SK-WAR-02 deals 2.0x attack damage (dealt=%d, base2x=%d)" % [dealt, base2x])

# -------------------------------------------------------------------------------------------
# Group 4: Moving before hit, interrupts before/after hit, VFX disabled parity
# -------------------------------------------------------------------------------------------

func _test_group4_move_interrupts_and_vfx_disabled() -> void:
	# Move during windup: settles at new feet + locked original theta, flame pins there
	_setup("male")
	var locked_aim := Vector2.UP # aim North while walking East!
	# Enemy far east+north: only in range after walking East
	var d_east_front := _dummy(Vector2(25.0, -155.0))
	# Enemy behind original aim (south of start+walk)
	var d_behind := _dummy(Vector2(25.0, 90.0))
	Input.action_press("move_right")
	for i in range(15):
		player._physics_process(1.0 / 60.0)
	var cast_pos := player.global_position
	# At 161 px the target starts outside the 157 px reach. Walking East brings it inside.
	d_east_front.global_position = cast_pos + Vector2(130.0, -110.0)
	d_behind.global_position = cast_pos + Vector2(30.0, 80.0) # straight behind North aim (180 deg)
	_cast_q(locked_aim)
	# Change mouse aim to South after cast — must NOT turn locked North aim!
	player.skill_aim_override = cast_pos + Vector2(0.0, 120.0)
	var art: Node2D = _arts()[0]
	for i in range(21): # 21 * 1/60 = 350 ms
		player._physics_process(1.0 / 60.0)
	var body_off: Vector2 = (player.get("_sprite") as Node2D).position
	var before_hit_pos := player.global_position
	_check(cast_pos.distance_to(d_east_front.global_position) > 157.0 \
		and before_hit_pos.distance_to(d_east_front.global_position) < 157.0 \
		and before_hit_pos.x > cast_pos.x + 15.0 and art.global_position.x > cast_pos.x + 15.0 and art.global_position.distance_to(before_hit_pos + body_off) < 12.0 and d_east_front.get("hits") == 0,
		"during windup player walks freely and sweep VFX follows body (moved %.1f px)" % (before_hit_pos.x - cast_pos.x))
	# Cross 360 ms
	player._physics_process(1.0 / 60.0)
	var hit_feet := before_hit_pos # _tick_engine_skills settles at feet at start of the hit step
	_check(d_east_front.get("hits") == 1 and d_behind.get("hits") == 0 \
		and art.global_position.distance_to(hit_feet + body_off) < 0.1,
		"360 ms settles at new feet + original locked aim and pins sweep VFX there")
	# Sample at 700 ms, before the 800 ms animation ends.
	for i in range(20):
		player._physics_process(1.0 / 60.0)
	_check(player.global_position.x > hit_feet.x + 15.0 and art.global_position.distance_to(hit_feet + body_off) < 0.1,
		"after 360 ms sweep VFX remains pinned while walking (moved %.2f px, drift %.3f px)" % [player.global_position.x - hit_feet.x, art.global_position.distance_to(hit_feet + body_off)])
	Input.action_release("move_right")

	# Interrupt BEFORE 360 ms (ui, transition, death, scene): 0 damage, clears residual VFX/hint, no CD refund
	for reason: String in ["ui", "transition", "death", "scene"]:
		_setup("male")
		var d := _dummy(Vector2(60.0, 0.0))
		_cast_q(Vector2.RIGHT)
		player._physics_process(0.350)
		match reason:
			"ui":
				player.ui_modal_open = true
			"transition":
				player.transition_locked = true
			"death":
				player.call("_apply_hp_loss", 99999999, Vector2.ZERO, null)
			"scene":
				player.call("on_scene_changing")
		player._physics_process(0.020)
		player.ui_modal_open = false
		player.transition_locked = false
		player._physics_process(0.500)
		await process_frame
		_check(d.get("hits") == 0 and _arts().is_empty() and _hints().is_empty() \
			and player.skill_caster.get_cooldown_remaining("SK-WAR-02") > 0.55,
			"interrupt (%s) before 360 ms: 0 damage, clears VFX/hint, keeps cooldown" % reason)

	# Interrupt AFTER 360 ms (at 400 ms, before 800 ms): keeps the 1 landed hit, no double-hit, clears residual VFX, keeps CD
	for reason: String in ["ui", "death", "scene"]:
		_setup("male")
		var d := _dummy(Vector2(60.0, 0.0))
		_cast_q(Vector2.RIGHT)
		player._physics_process(0.400)
		_check(d.get("hits") == 1, "post-hit setup (%s): already hit once at 400 ms" % reason)
		match reason:
			"ui":
				player.ui_modal_open = true
			"death":
				player.call("_apply_hp_loss", 99999999, Vector2.ZERO, null)
			"scene":
				player.call("on_scene_changing")
		player._physics_process(0.020)
		player.ui_modal_open = false
		player._physics_process(0.500)
		await process_frame
		_check(d.get("hits") == 1 and _arts().is_empty() and _hints().is_empty() \
			and player.skill_caster.get_cooldown_remaining("SK-WAR-02") > 0.50,
			"interrupt (%s) after 360 ms: keeps 1 hit (no rollback/double-hit), clears lingering VFX/hint, keeps CD" % reason)

	# VFX disabled: identical hit judgment and 270-deg ground hint
	_setup("male")
	SkillVfx.set_enabled(false)
	var d_in := _dummy(Vector2.RIGHT.rotated(deg_to_rad(135.0)) * 100.0)
	var d_out := _dummy(Vector2.RIGHT.rotated(deg_to_rad(136.0)) * 100.0)
	var d_r157 := _dummy(Vector2(157.0, 0.0))
	var d_r158 := _dummy(Vector2(158.0, 0.0))
	_cast_q(Vector2.RIGHT)
	var hints_off := _hints()
	_check(_arts().is_empty() and hints_off.size() == 1 \
		and hints_off[0].get("flash_shape") == "cone" \
		and is_equal_approx(float(hints_off[0].get("radius")), 145.0) \
		and is_equal_approx(float(hints_off[0].get("cone_half_angle")), deg_to_rad(135.0)),
		"VFX disabled: no SkillVfx spawned, 270-deg r=145 ground hint shown")
	player._physics_process(0.359)
	_check(d_in.get("hits") == 0 and d_r157.get("hits") == 0, "VFX disabled: 0 damage at 359 ms")
	player._physics_process(0.001)
	_check(d_in.get("hits") == 1 and d_out.get("hits") == 0 and d_r157.get("hits") == 1 and d_r158.get("hits") == 0,
		"VFX disabled: identical 270-deg & 157/158 px hit result at 360 ms")
	SkillVfx.set_enabled(true)
