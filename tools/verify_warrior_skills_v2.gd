extends SceneTree

## WAR-SK-V2 (DEC-426): Comprehensive automated verification for the Royal Swordsman v2 4-skill kit:
##   1. Dual-version switch (new kit by default, old kit still there) & cooldowns
##   2. Input buffer (0.12 s) & Q1 -> Q2 recast boundary (CD starts at Q1, Q2 never resets CD, R cancels Q2)
##   3. W 8-dir wall safety (zero-space refund, no clipping, no hitting behind walls, world-space 3 slashes)
##   4. Exact damage math (Q 460%, W 390%, E 720%), E 40% slow & boss immunity, 3 combos (E->Q1, E->Q1->Q2, W->Q1)
##   8. R 雷神劍: tap, three charge levels, auto release, turning, walls, shapes, super-armor, cancel, 30/60/120 FPS
##   5. Death / scene_change cleanup vs normal chaining survival
##   6. 30 / 60 / 120 FPS identical hit counts and total damage
##   7. Auto-battle safety (never wastes Q2 into empty air; never W-dashes outside anchor leash)

const JobSystem = preload("res://scripts/core/job_system.gd")
const SkillData = preload("res://scripts/skills/skill_data.gd")
const EnemyStatus = preload("res://scripts/skills/enemy_skill_status.gd")
const Saves = preload("res://scripts/save_manager.gd")

const DT60 := 1.0 / 60.0

const DUMMY_SRC := """extends CharacterBody2D
var hp: int = 1000000
var max_hp: int = 1000000
var hits: int = 0
var total_damage: int = 0
var last_damage: int = 0
var fixed_level: int = 100
func _ready() -> void:
	add_to_group("enemies")
	collision_layer = 0
	collision_mask = 0
func get_combat_stats(_lv: int = -1) -> Dictionary:
	return {"level": fixed_level, "defense": 0, "evasion": 0, "crit_resist": 1.0, "hp": hp}
func take_damage(amount: int, _kb: Vector2, _crit: bool = false, _attacker: Node = null) -> void:
	hits += 1
	last_damage = amount
	total_damage += amount
	hp = maxi(1, hp - amount)
"""

var game: Node2D
var world: Node2D
var player: CharacterBody2D
var dummy_script: GDScript
var _open_center := Vector2.ZERO
var _checks := 0
var _failures := 0

func _initialize() -> void:
	_run.call_deferred()
	create_timer(240.0).timeout.connect(func():
		printerr("[FAIL] verify_warrior_skills_v2 timed out")
		_cleanup()
		quit(1)
	)

func _check(ok: bool, msg: String) -> void:
	_checks += 1
	if ok:
		print("  ok  %s" % msg)
	else:
		_failures += 1
		printerr("[FAIL] %s" % msg)

func _cleanup() -> void:
	SkillData.warrior_kit_override = ""
	if is_instance_valid(player) and player.skill_executor != null:
		player.skill_executor.reset()
	if is_instance_valid(game):
		game.free()
	game = null
	Saves.delete_save()
	Saves.delete_account_save()

func _run() -> void:
	await process_frame
	var stamp := Time.get_ticks_usec()
	Saves.save_path = "user://verify_warrior_skills_v2_%d.json" % stamp
	Saves.account_path = "user://verify_warrior_skills_v2_acc_%d.json" % stamp
	dummy_script = GDScript.new()
	dummy_script.source_code = DUMMY_SRC
	dummy_script.reload()

	game = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	root.add_child(game)
	world = game.get_node("World")
	player = game.get_node("Player")
	for i in range(4):
		await physics_frame
	var rt: Variant = game.get("_respawn_timer")
	if rt is Timer:
		(rt as Timer).stop()
	game.call("switch_scene", "wild_red_rock_1")
	for i in range(4):
		await physics_frame
	for e in (world.get("enemy_container") as Node).get_children():
		e.free()
	player.set_physics_process(false)
	_open_center = await _find_open_arena()

	_test_presets_and_switch()
	await _test_q_recast_and_buffer()
	await _test_review_fixes()
	await _test_w_dash_and_walls()
	await _test_exact_damage_and_combos()
	await _test_interrupts()
	await _test_fps_determinism()
	await _test_auto_battle_v2()
	await _test_r_thunder()
	await _test_art()

	_cleanup()
	await process_frame
	print("VERIFY_WARRIOR_SKILLS_V2 %d checks, %d failures" % [_checks, _failures])
	quit(0 if _failures == 0 else 1)

# ---------------------------------------------------------------------------------------------
# Helpers
# ---------------------------------------------------------------------------------------------

func _setup_warrior() -> void:
	SkillData.warrior_kit_override = "v2"
	player.call("set_character", "warrior", "male")
	player.level = 100
	player.job_tier = 4
	player.unlocked_skill_ids = JobSystem.expected_unlocked_skills("warrior", 4)
	player.call("recalculate_stats")
	# Pin deterministic attack = 100, crit = 0% for exact multiplier math.
	player.computed_stats["attack"] = 100
	player.computed_stats["crit_rate"] = 0.0
	player.computed_stats["hit"] = 99999
	player.hp = player.max_hp
	player.skill_caster.reset_all()
	player.skill_executor.reset()
	player.skill_input_buffer.clear()
	player.skill_aim_override = Vector2.INF
	player.skill_hold_override = false
	player.base_shield.refill(false)
	player.call("teleport_to", _open_center)
	_clear_dummies()

func _clear_dummies() -> void:
	for n in get_nodes_in_group("enemies"):
		if is_instance_valid(n):
			n.free()

func _spawn_dummy(pos: Vector2, is_boss: bool = false) -> CharacterBody2D:
	var d := dummy_script.new() as CharacterBody2D
	d.global_position = pos
	d.set("fixed_level", player.level)
	(world.get("enemy_container") as Node).add_child(d)
	if is_boss:
		d.add_to_group("bosses")
	return d

func _find_open_arena() -> Vector2:
	var start_cell: Vector2i = world.call("world_to_tile", player.global_position)
	for r in range(0, 55):
		for dy in range(-r, r + 1):
			for dx in range(-r, r + 1):
				if abs(dx) != r and abs(dy) != r:
					continue
				var c := start_cell + Vector2i(dx, dy)
				if not bool(world.call("is_cell_walkable_for_bot", c)):
					continue
				# Fast tile precheck: +X clear for 240 px (8 tiles) and -120 px (-4 tiles) walkable.
				var ok := true
				for ox in range(-4, 9):
					if not bool(world.call("is_cell_walkable_for_bot", c + Vector2i(ox, 0))):
						ok = false
						break
				if not ok:
					continue
				var p: Vector2 = world.call("tile_to_world", c)
				if not player.skill_executor.is_walkable_point(p + Vector2(-120, 0)):
					continue
				player.call("teleport_to", p)
				await physics_frame
				var plan_r: Dictionary = player.skill_executor.plan_dash(Vector2.RIGHT, 210.0, false, 16.0)
				if float(plan_r.get("dist", 0.0)) >= 205.0 and player.skill_executor.body_fits(p + Vector2(105, 0)):
					print("  arena found at tile %s world %s (plan_r=%.1f)" % [str(c), str(p), float(plan_r.get("dist", 0.0))])
					return p
	print("  WARNING: fallback arena at %s" % str(player.global_position))
	return player.global_position

func _find_wall_probe() -> Dictionary:
	var start_cell: Vector2i = world.call("world_to_tile", _open_center)
	for r in range(1, 55):
		for dy in range(-r, r + 1):
			for dx in range(-r, r + 1):
				var c := start_cell + Vector2i(dx, dy)
				if bool(world.call("is_cell_walkable_for_bot", c)):
					continue
				# Found a blocked cell; check if 4 cells to its west are open and 1 cell east is open/behind wall.
				var open_west := true
				for k in range(1, 5):
					if not bool(world.call("is_cell_walkable_for_bot", c + Vector2i(-k, 0))):
						open_west = false
						break
				if open_west:
					return {
						"wall_cell": c,
						"adjacent_pos": world.call("tile_to_world", c + Vector2i(-1, 0)),
						"approach_pos": world.call("tile_to_world", c + Vector2i(-3, 0)),
						"behind_pos": world.call("tile_to_world", c + Vector2i(1, 0)),
						"dir": Vector2.RIGHT,
					}
	return {}

func _step_sec(sec: float, dt: float = DT60) -> void:
	var steps := int(ceil(sec / dt))
	for i in range(steps):
		player._physics_process(dt)

func _step_exact(n: int, dt: float = DT60) -> void:
	for i in range(n):
		player._physics_process(dt)

# ---------------------------------------------------------------------------------------------
# 1. Presets & Dual-version Switch
# ---------------------------------------------------------------------------------------------

func _test_presets_and_switch() -> void:
	print("[1] Presets & dual-version switch")
	SkillData.warrior_kit_override = ""
	_check(SkillData.is_warrior_v2_active(), "the game ships with the new warrior kit")
	SkillData.warrior_kit_override = "legacy"
	_check(SkillData.get_behaviour(SkillData.get_skill("SK-WAR-01")) == "hold_spin", "the old kit can still be switched back")
	SkillData.warrior_kit_override = "v2"
	_check(SkillData.is_warrior_v2_active(), "v2 override activates warrior v2 kit")
	_check(str(SkillData.get_skill("SK-WAR-02")["name"]) == "炎龍斬", "v2 Q is 炎龍斬")
	_check(str(SkillData.get_skill("SK-WAR-01")["name"]) == "次元裂斬", "v2 W is 次元裂斬")
	_check(str(SkillData.get_skill("SK-WAR-03")["name"]) == "聖劍裁決", "v2 E is 聖劍裁決")
	_check(str(SkillData.get_skill("SK-WAR-04")["name"]) == "雷神劍", "v2 R is 雷神劍")
	for row: Array in [["SK-WAR-02", 5.0], ["SK-WAR-01", 7.0], ["SK-WAR-03", 12.0], ["SK-WAR-04", 30.0]]:
		_check(is_equal_approx(float(SkillData.get_skill(row[0])["cooldown_sec"]), row[1]), "%s cooldown is %.0f s" % row)
	for sid: String in ["SK-WAR-01", "SK-WAR-02", "SK-WAR-03", "SK-WAR-04"]:
		_check(not SkillData.is_disabled(SkillData.get_skill(sid)) and SkillData.validate_skill(SkillData.get_skill(sid)).is_empty(), "%s is switched on and its data is valid" % sid)

# ---------------------------------------------------------------------------------------------
# 2. Input Buffer & Q1/Q2 Recast Boundaries
# ---------------------------------------------------------------------------------------------

func _test_q_recast_and_buffer() -> void:
	print("[2] Input buffer & Q1/Q2 recast boundaries")
	_setup_warrior()
	var d := _spawn_dummy(_open_center + Vector2(180, 0))
	player.skill_aim_override = _open_center + Vector2(200, 0)

	var ok_q1 := bool(player.call("try_cast_engine_slot", "q"))
	_check(ok_q1, "Q1 casts cleanly")
	_check(player.skill_caster.has_recast("SK-WAR-02"), "Q1 opens 2.0 s Q2 recast window")
	var cd_after_q1: float = float(player.skill_caster.get_cooldown_remaining("SK-WAR-02"))
	_check(is_equal_approx(cd_after_q1, 5.0), "Q CD starts immediately at Q1 (5.0 s)")
	var hud_st: Dictionary = player.call("get_engine_slot_state", "q")
	_check(str(hud_st.get("state", "")) == "recast" and str(hud_st.get("recast_name", "")) == "炎龍追擊", "HUD slot state exposes recast 炎龍追擊")

	# Press Q at 0.44 s (0.08 s before 0.52 s unlock -> inside 0.12 s input buffer).
	_step_exact(26, DT60) # 0.433 s
	var pressed_early := bool(player.call("try_cast_engine_slot", "q"))
	_check(not pressed_early, "Q pressed at 0.43 s does not interrupt Q1 windup")
	_check(player.skill_input_buffer.has_entry(), "Q pressed at 0.43 s is stored in 0.12 s buffer")

	# Step across 0.52 s unlock -> buffered Q2 should fire automatically right on unlock!
	_step_exact(7, DT60) # total 33 ticks = 0.55 s
	_check(not player.skill_input_buffer.has_entry(), "buffered Q2 consumed exactly once")
	_check(not player.skill_caster.has_recast("SK-WAR-02"), "Q2 consumes recast window")
	var cd_after_q2: float = float(player.skill_caster.get_cooldown_remaining("SK-WAR-02"))
	_check(cd_after_q2 < 4.65 and cd_after_q2 > 4.25, "Q2 does NOT reset Q cooldown (rem=%.2f s)" % cd_after_q2)

	# Finish Q2 dragon flight and confirm hit.
	_step_sec(0.8)
	_check(d.get("hits") == 1 and d.get("total_damage") == 280, "buffered Q2 dragon hits 180 px dummy for 280 (got %d)" % int(d.get("total_damage")))

	# Recast expiry (> 2.0 s): pressing Q after 2.1 s fails with cooldown.
	_setup_warrior()
	player.skill_aim_override = _open_center + Vector2(100, 0)
	_check(bool(player.call("try_cast_engine_slot", "q")), "Q1 for expiry test")
	_step_sec(2.15)
	_check(not player.skill_caster.has_recast("SK-WAR-02"), "Q2 recast expires after 2.0 s")
	_check(not bool(player.call("try_cast_engine_slot", "q")), "Q after recast expiry blocked by remaining CD")

	# R cancels Q2 recast window immediately.
	_setup_warrior()
	player.skill_aim_override = _open_center + Vector2(100, 0)
	_check(bool(player.call("try_cast_engine_slot", "q")), "Q1 before R")
	_step_sec(0.56)
	_check(player.skill_caster.has_recast("SK-WAR-02"), "recast active before R")
	_check(bool(player.call("try_cast_engine_slot", "r")), "R casts after Q1 unlock")
	_check(not player.skill_caster.has_recast("SK-WAR-02"), "R immediately cancels Q2 recast window")

	# Buffer expiry (> 0.12 s): stale buffer never fires.
	_setup_warrior()
	player.skill_input_buffer.push_skill("e", _open_center + Vector2(80, 0), Vector2.RIGHT, 0.12)
	player.skill_input_buffer.tick(0.15)
	_check(not player.skill_input_buffer.has_entry(), "expired input buffer (> 0.12 s) clears automatically")
	await process_frame

# ---------------------------------------------------------------------------------------------
# 3. W Direction, Wall Collision & World-Space Delayed Slashes
# ---------------------------------------------------------------------------------------------

## Cases found by the code review (DEC-426).
func _test_review_fixes() -> void:
	print("[2b] Buffer, menus and late cleanup")
	_check(JobSystem.get_skill_display_name("SK-WAR-02") == "炎龍斬" and JobSystem.get_skill_display_name("SK-WAR-04") == "雷神劍", "the job screen names the skills in use")
	SkillData.warrior_kit_override = "legacy"
	_check(JobSystem.get_skill_display_name("SK-WAR-01") == "旋風斬" and JobSystem.get_skill_display_name("SK-WAR-02") == "", "and the old kit's names with the old kit")
	SkillData.warrior_kit_override = "v2"

	# A locked target repeats basic attacks by itself; that may not replace a buffered skill.
	_setup_warrior()
	var d := _spawn_dummy(_open_center + Vector2(40, 0))
	player.skill_aim_override = _open_center + Vector2(200, 0)
	player.call("try_cast_engine_slot", "q")
	_step_exact(26)
	player.call("try_cast_engine_slot", "q")
	player.call("command_attack_target", d)
	player.set("_action_cd", 0.0)
	_step_exact(2) # the locked target asks for its attack every tick
	_check(str((player.skill_input_buffer.peek() as Dictionary).get("slot", "")) == "q", "a locked target does not overwrite the buffered Q")
	player.call("_do_primary_action", d.global_position)
	_check(str((player.skill_input_buffer.peek() as Dictionary).get("kind", "")) == "basic", "a real click still does")

	# Menus: nothing may land after they open, even with no tick between open and close (pause menu).
	for row: Array in [["q", 0.35], ["q2", 0.13], ["e", 0.16]]:
		_setup_warrior()
		var hurt := _spawn_dummy(_open_center + Vector2(60, 0))
		player.skill_aim_override = _open_center + Vector2(60, 0)
		player.call("try_cast_engine_slot", str(row[0])[0])
		if row[0] == "q2":
			_step_sec(0.56)
			player.call("try_cast_engine_slot", "q")
		var hits0 := int(hurt.get("hits"))
		_step_sec(row[1])
		player.set("ui_modal_open", true)
		_step_sec(0.5)
		_check(int(hurt.get("hits")) == hits0, "%s stopped by a menu just before its blow does not hit" % row[0])
		player.set("ui_modal_open", false)
		_check(not player.skill_caster.has_recast("SK-WAR-02"), "%s: no second Q is left over" % row[0])
	_setup_warrior()
	var target := _spawn_dummy(_open_center + Vector2(80, 0))
	_begin_r()
	_step_sec(1.0)
	player.set("ui_modal_open", true)
	player.set("ui_modal_open", false)
	_step_sec(1.0)
	_check(int(target.get("hits")) == 0 and not player.skill_caster.has_active_timers(), "the pause menu cancels a 雷神劍 charge without cooldown")
	_setup_warrior()
	player.skill_aim_override = _open_center + Vector2(100, 0)
	Input.action_press("skill_r")
	player.call("try_cast_engine_slot", "r")
	_step_sec(0.7)
	player.notification(Node.NOTIFICATION_APPLICATION_FOCUS_OUT)
	Input.action_release("skill_r")
	_step_sec(0.5)
	_check(not player.skill_executor.warrior_v2.is_thunder_blade() and not player.skill_caster.has_active_timers(), "leaving the window cancels the charge")

	# The end of Q1 must not cut a basic attack that started after its unlock.
	_setup_warrior()
	var near := _spawn_dummy(_open_center + Vector2(40, 0))
	player.skill_aim_override = _open_center + Vector2(100, 0)
	player.call("try_cast_engine_slot", "q")
	_step_sec(0.7)
	player.set("_action_cd", 0.0)
	player.call("_do_primary_action", near.global_position)
	var clip := str(player.get("_skill_swing_clip"))
	_step_sec(0.15)
	_check(clip.begins_with("combo") and str(player.get("_skill_swing_clip")) == clip and bool(player.call("is_skill_swinging")), "a basic attack in Q1's recovery keeps its motion (%s)" % clip)

	# Other jobs do not get the buffer.
	player.call("set_character", "mage", "male")
	player.level = 100
	player.job_tier = 4
	player.unlocked_skill_ids = JobSystem.expected_unlocked_skills("mage", 4)
	player.call("recalculate_stats")
	_spawn_dummy(_open_center + Vector2(60, 0))
	player.skill_aim_override = _open_center + Vector2(60, 0)
	var mage_q := bool(player.call("try_cast_engine_slot", "q"))
	_step_exact(1)
	var mage_w := bool(player.call("try_cast_engine_slot", "w"))
	_check(mage_q and not mage_w and not player.skill_input_buffer.has_entry(), "the input buffer is the warrior's alone")
	_setup_warrior()
	var kit: RefCounted = player.skill_executor.warrior_v2
	for i in 200:
		kit._emit_sfx("test", Vector2.ZERO)
	_check(kit.sfx_log.size() == kit.LOG_MAX, "the event record stays short")
	await process_frame

func _test_w_dash_and_walls() -> void:
	print("[3] W direction, wall safety & world-space delayed slashes")
	_setup_warrior()
	# 8-direction open dash stays walkable (even if a direction hits an obstacle, never leaves walkable cells).
	var dirs := [Vector2.RIGHT, Vector2(1, 1).normalized(), Vector2.DOWN, Vector2(-1, 1).normalized(),
		Vector2.LEFT, Vector2(-1, -1).normalized(), Vector2.UP, Vector2(1, -1).normalized()]
	var all_ok := true
	for d: Vector2 in dirs:
		_setup_warrior()
		await physics_frame
		player.skill_aim_override = _open_center + d * 240.0
		var cast_ok := bool(player.call("try_cast_engine_slot", "w"))
		if cast_ok:
			_step_sec(0.30)
		if not player.skill_executor.body_fits(player.global_position):
			all_ok = false
			break
	_check(all_ok, "W 8-direction dash always stays on walkable cells")

	# Wall collision tests: 0 space refund, wall stop, and no hitting enemy behind wall.
	var wall := _find_wall_probe()
	_check(not wall.is_empty(), "located walkable->wall probe in wild_red_rock_1")
	if not wall.is_empty():
		_setup_warrior()
		# Stand pressed against wall (right edge of adjacent cell).
		var adj: Vector2 = wall["adjacent_pos"]
		var wdir: Vector2 = wall["dir"]
		var pressed := adj
		for step_px in range(1, 20):
			var cand := adj + wdir * float(step_px)
			if player.skill_executor.body_fits(cand):
				pressed = cand
			else:
				break
		player.call("teleport_to", pressed)
		await physics_frame
		player.skill_aim_override = pressed + wdir * 200.0
		var blocked_cast := bool(player.call("try_cast_engine_slot", "w"))
		_check(not blocked_cast, "W against wall with zero space cancels cleanly")
		_check(player.skill_caster.get_cooldown_remaining("SK-WAR-01") <= 0.0, "cancelled zero-space W does not spend cooldown")

		# Approach wall from 3 tiles away with a dummy behind the wall.
		_setup_warrior()
		var start_p: Vector2 = wall["approach_pos"]
		var behind_p: Vector2 = wall["behind_pos"]
		player.call("teleport_to", start_p)
		await physics_frame
		var behind_dummy := _spawn_dummy(behind_p)
		player.skill_aim_override = start_p + wdir * 260.0
		var ok_approach := bool(player.call("try_cast_engine_slot", "w"))
		_check(ok_approach, "W toward wall from 3 tiles away executes partial dash")
		_step_sec(0.65)
		_check(player.skill_executor.body_fits(player.global_position), "W stops cleanly in front of wall without clipping")
		_check(behind_dummy.get("hits") == 0, "W dash and delayed slashes never hit enemy behind wall (hits=%d)" % int(behind_dummy.get("hits")))

	# World-space delayed slashes stay on original path even if player turns around immediately after stopping.
	_setup_warrior()
	await physics_frame
	var orig_dummy := _spawn_dummy(_open_center + Vector2(105, 0))
	var back_dummy := _spawn_dummy(_open_center + Vector2(310, 0))
	player.skill_aim_override = _open_center + Vector2(210, 0)
	_check(bool(player.call("try_cast_engine_slot", "w")), "W casts along +X")
	_step_sec(0.22) # dash finishes around 0.20 s
	var hits_after_dash := int(orig_dummy.get("hits"))
	_check(hits_after_dash == 1, "W dash hits dummy once on pass (got %d)" % hits_after_dash)
	# Immediately turn west and move slightly west; slashes must stay on original +X segment.
	player.call("_face_dir", Vector2.LEFT)
	_step_sec(0.40)
	_check(int(orig_dummy.get("hits")) == 4, "3 delayed slashes stay on original world path (total hits=%d)" % int(orig_dummy.get("hits")))
	_check(int(back_dummy.get("hits")) == 0, "delayed slashes never hit outside original path")
	await process_frame

# ---------------------------------------------------------------------------------------------
# 4. Exact Damage Math, Slow & the 3 Combos
# ---------------------------------------------------------------------------------------------

func _test_exact_damage_and_combos() -> void:
	print("[4] Exact damage math, slow & 3 cross-skill combos")
	# Q = 180 + 280 = 460
	_setup_warrior()
	var dq := _spawn_dummy(_open_center + Vector2(90, 0))
	player.skill_aim_override = _open_center + Vector2(140, 0)
	player.call("try_cast_engine_slot", "q")
	_step_sec(0.55)
	_check(int(dq.get("total_damage")) == 180, "Q1 exact damage = 180 (180%%), got %d" % int(dq.get("total_damage")))
	player.call("try_cast_engine_slot", "q")
	_step_sec(0.70)
	_check(int(dq.get("total_damage")) == 460, "Q1+Q2 exact total = 460 (460%%), got %d" % int(dq.get("total_damage")))

	# W = 150 + 3*80 = 390
	_setup_warrior()
	var dw := _spawn_dummy(_open_center + Vector2(105, 0))
	player.skill_aim_override = _open_center + Vector2(210, 0)
	player.call("try_cast_engine_slot", "w")
	_step_sec(0.75)
	_check(int(dw.get("hits")) == 4 and int(dw.get("total_damage")) == 390, "W exact total = 390 (150 + 3x80), got %d (%d hits)" % [int(dw.get("total_damage")), int(dw.get("hits"))])

	# E = 6*70 + 300 = 720, plus 40% slow & boss slow immunity
	_setup_warrior()
	var de := _spawn_dummy(_open_center + Vector2(120, 0))
	var boss := _spawn_dummy(_open_center + Vector2(120, 12), true)
	player.skill_aim_override = _open_center + Vector2(120, 0)
	player.call("try_cast_engine_slot", "e")
	_step_sec(0.30) # established at 0.18 s
	_check(is_equal_approx(EnemyStatus.get_speed_mult(de), 0.60), "E applies 40%% slow (speed mult 0.60, got %.2f)" % EnemyStatus.get_speed_mult(de))
	_check(is_equal_approx(EnemyStatus.get_speed_mult(boss), 1.0), "boss is immune to E 40%% slow")
	# Move normal dummy outside -> slow clears immediately on next tick; move back for damage count.
	de.global_position = _open_center + Vector2(360, 0)
	_step_exact(2, DT60)
	_check(is_equal_approx(EnemyStatus.get_speed_mult(de), 1.0), "E slow clears immediately when enemy exits array")
	de.global_position = _open_center + Vector2(120, 0)
	_step_sec(3.2)
	_check(int(boss.get("hits")) == 7 and int(boss.get("total_damage")) == 720, "E exact total = 720 (6x70 + 300), got %d (%d hits)" % [int(boss.get("total_damage")), int(boss.get("hits"))])

	# Combo 1 & 2: E -> Q1 (聖炎裁決 +60% once) & E -> Q1 -> Q2 (聖焰炎龍 width 76 -> 100 px, no double-hit)
	_setup_warrior()
	var dc_mid := _spawn_dummy(_open_center + Vector2(180, 0))
	var dc_edge := _spawn_dummy(_open_center + Vector2(290, 56)) # outside E array (dist 141 > 124), outside 76 px Q2 (56 > 50), inside 100 px empowered Q2 (56 <= 62)!
	player.skill_aim_override = _open_center + Vector2(160, 0)
	player.call("try_cast_engine_slot", "e")
	_step_sec(0.30)
	player.call("try_cast_engine_slot", "q") # Q1 sweep reaches edge of E array at 160 px (145 + 112 >= 160)
	_step_sec(0.55)
	var clog: Array = player.skill_executor.warrior_v2.combo_log
	_check(clog.has("聖炎裁決！"), "Combo E->Q1 triggers 聖炎裁決！")
	# Now fire Q2 through ignited array!
	player.skill_aim_override = _open_center + Vector2(280, 0)
	player.call("try_cast_engine_slot", "q")
	_step_sec(3.1)
	_check(clog.has("聖焰炎龍！"), "Combo E->Q1->Q2 triggers 聖焰炎龍！")
	_check(int(dc_edge.get("hits")) == 1 and int(dc_edge.get("total_damage")) == 280, "Empowered Q2 dragon (100 px width) hits side dummy at y=56 once (hits=%d, dmg=%d)" % [int(dc_edge.get("hits")), int(dc_edge.get("total_damage"))])
	# dc_mid sits inside E array (180 px, within 160+112) & Q2 path (180 px), outside Q1 145 px: E(720) + fire_burst(60) + Q2(280) = 1060!
	_check(int(dc_mid.get("total_damage")) == 1060, "E->Q1 fire burst adds +60%% ONCE and Q2 does not double-hit (expected 1060, got %d)" % int(dc_mid.get("total_damage")))

	# Combo 3: W -> Q1 (裂空炎斬)
	_setup_warrior()
	player.skill_aim_override = _open_center + Vector2(210, 0)
	player.call("try_cast_engine_slot", "w")
	_step_sec(0.24)
	player.call("try_cast_engine_slot", "q")
	_check(player.skill_executor.warrior_v2.combo_log.has("裂空炎斬！"), "Combo W->Q1 triggers 裂空炎斬！")

	# R takes no part in combos: no multiplier, and the W -> Q1 window is not used up by it.
	_setup_warrior()
	var d_er := _spawn_dummy(_open_center + Vector2(90, 0)) # inside the 100 px slash
	player.skill_aim_override = _open_center + Vector2(150, 0)
	player.call("try_cast_engine_slot", "e")
	_step_sec(0.30)
	player.call("try_cast_engine_slot", "r")
	_step_sec(3.2)
	_check(int(d_er.get("total_damage")) == 720 + 600 and player.skill_executor.warrior_v2.combo_log.is_empty(), "E then R is 720 + 600 with no combo bonus (got %d)" % int(d_er.get("total_damage")))
	_check(player.skill_executor.warrior_v2.sfx_log.size() >= 3, "SFX hook records events cleanly (%d events)" % player.skill_executor.warrior_v2.sfx_log.size())
	await process_frame

# ---------------------------------------------------------------------------------------------
# 5. Interrupts & Cleanup vs Normal Chaining
# ---------------------------------------------------------------------------------------------

func _test_interrupts() -> void:
	print("[5] Death / scene-change cleanup vs normal chaining")
	# Death during the R stance cancels the slash, active arrays, slows and recast.
	_setup_warrior()
	var d := _spawn_dummy(_open_center + Vector2(150, 0))
	player.skill_aim_override = _open_center + Vector2(150, 0)
	player.call("try_cast_engine_slot", "e")
	_step_sec(0.30)
	player.call("try_cast_engine_slot", "q")
	_step_sec(0.55)
	player.call("try_cast_engine_slot", "r")
	player.skill_hold_override = true
	_step_sec(0.10) # stance held, slash pending
	var hits_before_death := int(d.get("hits"))
	player.base_shield.layers = 0
	player.call("take_damage", 999999, Vector2.ZERO, d)
	_check(player.call("is_dead"), "player enters dead state")
	_check(not player.call("is_super_armor"), "death clears super-armor")
	_check(not player.skill_caster.has_recast("SK-WAR-02"), "death clears recast window")
	_check(is_equal_approx(EnemyStatus.get_speed_mult(d), 1.0), "death clears active E slow immediately")
	_step_sec(2.0)
	_check(int(d.get("hits")) == hits_before_death, "death stops the R slash and the remaining E waves (before=%d, after=%d)" % [hits_before_death, int(d.get("hits"))])

	# Scene change clears everything cleanly.
	player._respawn_at_core()
	_setup_warrior()
	var d2 := _spawn_dummy(_open_center + Vector2(120, 0))
	player.skill_aim_override = _open_center + Vector2(120, 0)
	player.call("try_cast_engine_slot", "e")
	_step_sec(0.30)
	player.call("on_scene_changing")
	_check(player.skill_executor.warrior_v2.get_active_arrays().is_empty(), "scene change clears active sword arrays")
	_check(is_equal_approx(EnemyStatus.get_speed_mult(d2), 1.0), "scene change clears E slow")

	# Normal chaining keeps independent flying Q2 dragon alive when casting E right after unlock.
	_setup_warrior()
	var d3 := _spawn_dummy(_open_center + Vector2(260, 0))
	player.skill_aim_override = _open_center + Vector2(260, 0)
	player.call("try_cast_engine_slot", "q")
	_step_sec(0.55)
	player.call("try_cast_engine_slot", "q") # Q2 dragon spawns at 0.14 s
	_step_sec(0.26) # unlock at 0.24 s while dragon is mid-flight (~96 px)
	player.skill_aim_override = _open_center + Vector2(-120, 0)
	_check(bool(player.call("try_cast_engine_slot", "e")), "E chains cleanly right after Q2 unlock")
	_step_sec(0.60)
	_check(int(d3.get("total_damage")) == 280, "chained E preserves flying Q2 dragon to hit distant enemy (dmg=%d)" % int(d3.get("total_damage")))
	await process_frame

# ---------------------------------------------------------------------------------------------
# 6. 30 / 60 / 120 FPS Determinism
# ---------------------------------------------------------------------------------------------

func _run_kit_at_fps(fps: float) -> Dictionary:
	var dt := 1.0 / fps
	var res := {}
	# Q1 + Q2
	_setup_warrior()
	var dq := _spawn_dummy(_open_center + Vector2(90, 0))
	player.skill_aim_override = _open_center + Vector2(140, 0)
	player.call("try_cast_engine_slot", "q")
	_step_sec(0.56, dt)
	player.call("try_cast_engine_slot", "q")
	_step_sec(0.70, dt)
	res["q"] = [int(dq.get("hits")), int(dq.get("total_damage"))]

	# W
	_setup_warrior()
	var dw := _spawn_dummy(_open_center + Vector2(105, 0))
	player.skill_aim_override = _open_center + Vector2(210, 0)
	player.call("try_cast_engine_slot", "w")
	_step_sec(0.75, dt)
	res["w"] = [int(dw.get("hits")), int(dw.get("total_damage"))]

	# E
	_setup_warrior()
	var de := _spawn_dummy(_open_center + Vector2(120, 0))
	player.skill_aim_override = _open_center + Vector2(120, 0)
	player.call("try_cast_engine_slot", "e")
	_step_sec(3.40, dt)
	res["e"] = [int(de.get("hits")), int(de.get("total_damage"))]

	# R
	_setup_warrior()
	var dr := _spawn_dummy(_open_center + Vector2(150, 0))
	player.skill_aim_override = _open_center + Vector2(180, 0)
	player.call("try_cast_engine_slot", "r")
	_step_sec(0.70, dt)
	res["r"] = [int(dr.get("hits")), int(dr.get("total_damage"))]
	return res

func _test_fps_determinism() -> void:
	print("[6] 30 / 60 / 120 FPS determinism")
	var r30 := _run_kit_at_fps(30.0)
	var r60 := _run_kit_at_fps(60.0)
	var r120 := _run_kit_at_fps(120.0)
	_check(r30 == r60 and r60 == r120, "30/60/120 FPS produce identical hits & damage (%s)" % str(r60))
	await process_frame

# ---------------------------------------------------------------------------------------------
# 7. Auto-Battle Safety
# ---------------------------------------------------------------------------------------------

func _test_auto_battle_v2() -> void:
	print("[7] Auto-battle safety")
	_setup_warrior()
	player.auto_battle.set_enabled(true)
	player.auto_battle.anchor = _open_center
	# Open Q2 recast with NO enemy nearby -> auto-battle must NOT waste Q2.
	player.skill_caster.open_recast("SK-WAR-02", 2.0, "炎龍追擊", "SK-WAR-02-Q2")
	player.auto_battle.tick(DT60)
	_check(player.skill_caster.has_recast("SK-WAR-02"), "auto-battle never wastes Q2 into empty air")

	# Enemy near farm perimeter (240 px east) -> W 210 px dash from 180 px east would land at 390 px > 300 px leash -> skipped.
	player.call("teleport_to", _open_center + Vector2(180, 0))
	var edge_dummy := _spawn_dummy(_open_center + Vector2(240, 0))
	var w_skill := SkillData.get_skill("SK-WAR-01")
	_check(player.auto_battle._skip_warrior_v2_auto_cast(w_skill, edge_dummy), "auto-battle skips W when dash would exceed anchor leash")
	player.auto_battle.set_enabled(false)
	await process_frame

# ---------------------------------------------------------------------------------------------
# 8. R 雷神劍
# ---------------------------------------------------------------------------------------------

## Casts R and holds the key. `_kit_to` moves the kit clock to `sec` after the press.
func _begin_r(aim: Vector2 = Vector2.RIGHT) -> void:
	player.skill_aim_override = player.global_position + aim * 100.0
	player.skill_hold_override = true
	if not bool(player.call("try_cast_engine_slot", "r")):
		_check(false, "R casts")

func _kit_to(sec: float) -> void:
	var kit: RefCounted = player.skill_executor.warrior_v2
	if kit.is_thunder_blade():
		kit.physics_tick(sec - float(kit._active["t"]), false)

func _test_r_thunder() -> void:
	print("[8] R 雷神劍")
	var kit: RefCounted = player.skill_executor.warrior_v2
	# [released at, slash starts at, multiplier]
	for row: Array in [[0.02, 0.16, 1.0], [0.599, 0.599, 1.0], [0.6, 0.6, 1.5], [1.199, 1.199, 1.5], [1.2, 1.2, 2.0], [1.799, 1.799, 2.0], [1.8, 1.8, 3.0], [3.7, 3.7, 3.0]]:
		_setup_warrior()
		var d := _spawn_dummy(_open_center + Vector2(100, 0)) # slash and thunder
		_begin_r()
		_kit_to(row[0])
		_check(float(kit._active["release_at"]) < 0.0 and player.skill_caster.get_cooldown_remaining("SK-WAR-04") <= 0.0, "held for %.3f s: still charging, no cooldown yet" % row[0])
		player.skill_hold_override = false
		if row[1] > row[0]:
			_kit_to(row[1] - 0.001)
			_check(float(kit._active["release_at"]) < 0.0, "a tap finishes drawing the sword first")
		var s: float = row[1]
		_kit_to(s + 0.0001) # the frame that sees the key up
		s = kit._active["release_at"]
		_check(absf(s - row[1]) < 0.001 and is_equal_approx(player.skill_caster.get_cooldown_total("SK-WAR-04"), 30.0), "the slash starts at the release and the 30 s cooldown with it")
		_kit_to(s + 0.139)
		_check(int(d.get("hits")) == 0, "no hit before the slash contact")
		_kit_to(s + 0.14)
		_check(int(d.get("total_damage")) == roundi(200 * row[2]), "slash at +140 ms for %d (got %d)" % [roundi(200 * row[2]), int(d.get("total_damage"))])
		_check(player.call("is_super_armor"), "super-armor until the thunder")
		_kit_to(s + 0.26)
		_check(int(d.get("total_damage")) == roundi(600 * row[2]) and int(d.get("hits")) == 2, "with the thunder at +260 ms %d in all (got %d)" % [roundi(600 * row[2]), int(d.get("total_damage"))])
		_check(not player.call("is_super_armor") and kit.locks_movement(), "then only the movement lock is left")
		_kit_to(s + 0.48)
		_check(not kit.locks_movement(), "free to move at +480 ms")
		_kit_to(s + 0.64)
		_check(not kit.is_thunder_blade(), "idle at +640 ms")

	# Red held for two more seconds goes off by itself, key still down.
	_setup_warrior()
	var d_auto := _spawn_dummy(_open_center + Vector2(100, 0))
	_begin_r()
	_kit_to(3.799)
	_check(float(kit._active["release_at"]) < 0.0, "still held at 3.799 s")
	_kit_to(3.8)
	_check(is_equal_approx(float(kit._active["release_at"]), 3.8), "releases by itself at 3.8 s")
	_kit_to(4.44)
	_check(int(d_auto.get("total_damage")) == 1800, "and deals the full 1800 (got %d)" % int(d_auto.get("total_damage")))

	# Shapes: slash 120 degrees / 100 px, thunder 120 px around a point 150 px ahead.
	_setup_warrior()
	var past_slash := _spawn_dummy(_open_center + Vector2(130, 0))
	var only_thunder := _spawn_dummy(_open_center + Vector2(230, 0))
	var out := _spawn_dummy(_open_center + Vector2(290, 0))
	var behind := _spawn_dummy(_open_center + Vector2(-60, 0))
	_begin_r()
	_kit_to(0.17)
	player.skill_hold_override = false
	_kit_to(0.18)
	_kit_to(0.6)
	_check(int(past_slash.get("total_damage")) == 400, "130 px ahead is past the slash: thunder only (got %d)" % int(past_slash.get("total_damage")))
	_check(int(only_thunder.get("total_damage")) == 400 and int(out.get("hits")) == 0 and int(behind.get("hits")) == 0, "230 px ahead: thunder only (400); 290 px ahead and behind: nothing (%s)" % str([only_thunder.get("total_damage"), out.get("hits"), behind.get("hits")]))
	var wall := _find_wall_probe()
	_check(not wall.is_empty(), "found a wall")
	if not wall.is_empty():
		_setup_warrior()
		player.call("teleport_to", wall["adjacent_pos"])
		var hidden := _spawn_dummy(wall["behind_pos"])
		_begin_r(wall["dir"])
		_kit_to(0.17)
		player.skill_hold_override = false
		_kit_to(0.18)
		_kit_to(0.6)
		_check(kit._active.get("thunder_done", false) and int(hidden.get("hits")) == 0, "neither the slash nor the thunder reaches behind a wall")

	# While charging: rooted, turns to the cursor, takes damage without being pushed or slowed.
	_setup_warrior()
	_begin_r()
	Input.action_press("move_down")
	_step_sec(0.4)
	Input.action_release("move_down")
	_check(player.global_position.distance_to(_open_center) < 0.5, "cannot walk while charging")
	player.skill_aim_override = _open_center + Vector2(0, -100)
	_step_exact(1)
	_check(str(player._facing) == "n" and (kit._active["dir"] as Vector2).is_equal_approx(Vector2.UP), "but can still turn to aim")
	player.base_shield.layers = 0
	player._invuln_timer = 0.0
	var hp0: int = player.hp
	player.call("take_damage", 15, Vector2(-300, 0), null)
	player.call("apply_enemy_slow", 0.5, 3.0)
	_check(player.hp < hp0 and player._knock_vel == Vector2.ZERO and player.enemy_slow_timer <= 0.0 and kit.is_thunder_blade(), "a hit hurts but does not push, slow or stop the charge")
	_check(str((player.call("get_engine_slot_state", "r") as Dictionary)["state"]) == "charging", "the HUD shows R charging")
	_check(not bool(player.call("try_cast_engine_slot", "q")), "no other skill during the charge")

	# Cancelled before the release: nothing happens and nothing is spent.
	for how: String in ["ui", "scene", "death"]:
		_setup_warrior()
		var target := _spawn_dummy(_open_center + Vector2(80, 0))
		_begin_r()
		_step_sec(0.7)
		if how == "ui":
			player.set("ui_modal_open", true)
			_step_exact(1)
			player.set("ui_modal_open", false)
		elif how == "scene":
			player.call("on_scene_changing")
		else:
			player.base_shield.layers = 0
			player._invuln_timer = 0.0
			player.call("take_damage", 999999, Vector2.ZERO, target)
		_check(not kit.is_thunder_blade() and not player.skill_input_buffer.has_entry() and not player.skill_caster.has_active_timers(), "%s cancels the charge without cooldown" % how)
		_step_sec(1.0)
		_check(int(target.get("hits")) == 0, "a cancelled 雷神劍 never strikes (%s)" % how)
		if how == "death":
			player._respawn_at_core()

	# The real key.
	_setup_warrior()
	player.skill_aim_override = _open_center + Vector2(100, 0)
	Input.action_press("skill_r")
	player.call("try_cast_engine_slot", "r")
	_step_sec(0.7)
	_check(int(kit._active["level"]) == 1 and float(kit._active["release_at"]) < 0.0, "holding the R key charges to blue")
	Input.action_release("skill_r")
	_step_exact(1)
	_check(float(kit._active["release_at"]) > 0.0, "letting go of the R key strikes")

	# Auto-battle: a tap on a normal monster, a full charge on a boss.
	for boss: bool in [false, true]:
		_setup_warrior()
		var d := _spawn_dummy(_open_center + Vector2(100, 0), boss)
		player.skill_aim_override = d.global_position
		player.call("try_cast_engine_slot", "r", true)
		player.skill_aim_override = Vector2.INF
		_step_sec(2.6)
		_check(int(d.get("total_damage")) == (1800 if boss else 600), "auto-battle on a %s: %d" % ["boss" if boss else "monster", int(d.get("total_damage"))])

	# Same result at 30 / 60 / 120 FPS, ten times each.
	var seen := {}
	for fps: float in [30.0, 60.0, 120.0]:
		for i in range(10):
			_setup_warrior()
			var d := _spawn_dummy(_open_center + Vector2(100, 0))
			_begin_r()
			_step_exact(roundi(1.3 * fps), 1.0 / fps)
			player.skill_hold_override = false
			_step_exact(roundi(0.7 * fps), 1.0 / fps)
			seen["%d/%d" % [int(d.get("hits")), int(d.get("total_damage"))]] = true
	_check(seen.keys() == ["2/1200"], "30 runs at 30/60/120 FPS all give the same yellow hit (%s)" % str(seen.keys()))
	await process_frame

# ---------------------------------------------------------------------------------------------
# Body and effect pictures (WAR-V2-ART)
# ---------------------------------------------------------------------------------------------

const Vfx = preload("res://scripts/skills/warrior_v2_vfx.gd")
const ART_CLIPS := {"q1": 16, "q2": 8, "w": 8, "e": 8, "r": 22}

func _live_fx() -> int:
	var n := 0
	for c in (world.get("projectile_container") as Node).get_children():
		n += 1 if c is Vfx and not c.is_queued_for_deletion() else 0
	return n

## The picture `clip`_<dir> shown right now, -1 when another clip is on the body.
func _shown(clip: String, d: String) -> int:
	player.call("_show_skill_swing_frame")
	var spr: AnimatedSprite2D = player.get("_sprite")
	return spr.frame if String(spr.animation) == "art_%s_%s" % [clip, d] else -1

func _cast_art(slot: String, dir: Vector2) -> void:
	_setup_warrior()
	player.skill_aim_override = _open_center + dir * 100.0
	_check(bool(player.call("try_cast_engine_slot", slot)), "%s casts toward %s" % [slot, dir])

func _test_art() -> void:
	print("[9] Body and effect pictures")
	_setup_warrior()
	for clip: String in ART_CLIPS:
		for d: String in ["e", "w", "n", "s"]:
			var spr: AnimatedSprite2D = player.get("_sprite")
			var anim := "art_%s_%s" % [clip, d]
			_check(spr.sprite_frames.has_animation(anim) and spr.sprite_frames.get_frame_count(anim) == ART_CLIPS[clip], "%s has %d pictures" % [anim, ART_CLIPS[clip]])
	var broken := 0
	for skill: String in ["q1", "q2", "w", "e"]:
		for e: Dictionary in Vfx.effects_for(skill, "press"):
			broken += _bad_pictures(e)
	for color: String in ["none", "blue", "yellow", "red"]:
		var parts := Vfx.effects_for("r", "release", color)
		_check(not parts.is_empty() and not Vfx.effects_for("r", "hit", color).is_empty(), "thunder has its %s pictures" % color)
		for e: Dictionary in parts + Vfx.effects_for("r", "press", color):
			broken += _bad_pictures(e)
	_check(broken == 0, "every effect picture lies on its sheet (%d do not)" % broken)

	# The blow and its picture fall together, in every direction.
	for row: Array in [["e", Vector2.RIGHT], ["w", Vector2.LEFT], ["n", Vector2.UP], ["s", Vector2.DOWN]]:
		_cast_art("q", row[1])
		_step_sec(0.35)
		_check(_shown("q1", row[0]) == 9, "Q1 %s is still winding up at 0.35 s (picture %d)" % [row[0], _shown("q1", row[0])])
		_step_sec(1.0 / 60.0)
		_check(_shown("q1", row[0]) == 10 and _live_fx() >= 1, "Q1 %s shows the hit picture and its fire at 0.36 s (picture %d)" % [row[0], _shown("q1", row[0])])
		_cast_art("r", row[1])
		player.skill_hold_override = true
		_step_sec(0.7)
		var held := _shown("r", row[0])
		_check(held >= 5 and held <= 8, "R %s keeps the charge pose (picture %d)" % [row[0], held])
		player.skill_hold_override = false
		_step_sec(0.16)
		_check(_shown("r", row[0]) >= 12, "R %s swings up after the release (picture %d)" % [row[0], _shown("r", row[0])])

	# Turning while charging keeps the aura and turns the body.
	_cast_art("r", Vector2.RIGHT)
	player.skill_hold_override = true
	_step_sec(0.7)
	player.skill_aim_override = _open_center + Vector2(0, 100)
	_step_sec(0.05)
	_check(_shown("r", "s") >= 5, "R turns to the south charge pose while held")
	player.skill_hold_override = false

	# A cast that is cut short leaves nothing behind.
	for slot: String in ["q", "e", "r"]:
		_setup_warrior()
		for c in (world.get("projectile_container") as Node).get_children():
			c.free() # the test steps physics only, so played-out pictures are still there
		_cast_art(slot, Vector2.RIGHT)
		player.skill_hold_override = true
		_step_sec(0.1)
		_check(_live_fx() >= 1, "%s starts its pictures" % slot)
		player.call("on_scene_changing")
		player.skill_hold_override = false
		_check(_live_fx() == 0, "scene change removes the pictures of %s (%d left)" % [slot, _live_fx()])

	# After the short dash the body finishes its pictures without locking the player.
	_cast_art("w", Vector2.RIGHT)
	_step_sec(0.24)
	_check(_shown("w", "e") >= 5 and not player.skill_executor.locks_movement(), "W plays its last pictures while the player is free (picture %d)" % _shown("w", "e"))
	_step_sec(0.3)
	_check(not player.call("is_skill_swinging"), "W ends its body motion by itself")

	# The female warrior has her own body pictures, picture for picture on the same clock.
	var his: SpriteFrames = load("res://assets/characters/v2/warrior/male_sword_skills/sprite_frames.tres")
	var hers: SpriteFrames = load("res://assets/characters/v2/warrior/female_sword_skills/sprite_frames.tres") if ResourceLoader.exists("res://assets/characters/v2/warrior/female_sword_skills/sprite_frames.tres") else null
	_check(hers != null, "the female warrior has skill pictures")
	if hers != null:
		for clip in his.get_animation_names():
			_check(hers.has_animation(clip) and hers.get_frame_count(clip) == his.get_frame_count(clip), "female %s has as many pictures as the male one" % clip)
	# Her effects are his, only the glow on the blade follows her own sword tip.
	for ask: Array in [["r", "press", "blue"], ["r", "press", "yellow"], ["r", "press", "red"], ["r", "release", "blue"], ["r", "release", "yellow"], ["r", "release", "red"], ["q2", "press", ""]]:
		var of_him: Array = Vfx.effects_for(ask[0], ask[1], ask[2], "male")
		var of_her: Array = Vfx.effects_for(ask[0], ask[1], ask[2], "female")
		_check(not of_him.is_empty() and of_her.size() == of_him.size(), "female %s has as many effects as the male one (%d, %d)" % [ask, of_her.size(), of_him.size()])
		var moved := 0
		for e: Dictionary in of_her:
			var twin: Array = of_him.filter(func(o: Dictionary) -> bool: return o["id"] == e["id"] and o["dirs"] == e["dirs"])
			_check(twin.size() == 1 and (twin[0]["pictures"] as Array).size() == (e["pictures"] as Array).size() and _bad_pictures(e) == 0, "female effect %s matches the male one" % e["id"])
			for i in range((e["pictures"] as Array).size() if twin.size() == 1 else 0):
				var by := Vector2(e["pictures"][i][4] - twin[0]["pictures"][i][4], e["pictures"][i][5] - twin[0]["pictures"][i][5]) * 0.5
				moved += 1 if by.length() > 0.0 else 0
				_check(by.length() < 15.0, "female effect %s picture %d stays near his place (%s)" % [e["id"], i, by])
				if e["sheet"] == twin[0]["sheet"]: # his sheet was packed again without running her import after it
					_check((e["pictures"][i] as Array).slice(0, 4) == (twin[0]["pictures"][i] as Array).slice(0, 4), "female effect %s picture %d is cut from the same place on the shared sheet" % [e["id"], i])
		_check(moved > 0, "female %s follows her blade" % [ask])
	# The after-images of W show her own figure.
	var ghosts: Array = Vfx.effects_for("w", "press", "", "female").filter(func(e: Dictionary) -> bool: return str(e["id"]).begins_with("w_ghost"))
	_check(ghosts.size() == 6, "the female W has its six after-images (%d)" % ghosts.size())
	for e: Dictionary in ghosts:
		_check(str(e["sheet"]).begins_with("warrior_v2_female/") and _bad_pictures(e) == 0, "female after-image %s is her own figure" % e["id"])
	for cast: Array in [["q", "q1"], ["w", "w"], ["e", "e"], ["r", "r"]]:
		_setup_warrior()
		player.call("set_character", "warrior", "female")
		player.skill_aim_override = _open_center + Vector2(100, 0)
		_check(bool(player.call("try_cast_engine_slot", cast[0])), "the female warrior casts %s" % cast[0])
		_step_sec(0.1)
		_check(player.call("is_skill_swinging") and _shown(cast[1], "e") >= 0, "the female warrior shows her own %s pictures" % cast[1])
	player.call("set_character", "warrior", "male")
	_setup_warrior()
	await process_frame

func _bad_pictures(e: Dictionary) -> int:
	var tex := Vfx.sheet(str(e["sheet"]))
	if tex == null:
		return 1
	var bad := 0
	for p: Array in e["pictures"]:
		bad += 0 if Rect2(Vector2.ZERO, tex.get_size()).encloses(Rect2(p[0], p[1], p[2], p[3])) else 1
	return bad
