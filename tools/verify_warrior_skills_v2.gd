extends SceneTree

## WAR-SK-V2 (DEC-422): Comprehensive automated verification for the Royal Swordsman v2 4-skill kit:
##   1. Dual-version switch (new kit by default, old kit still there) & cooldowns
##   2. Input buffer (0.12 s) & Q1 -> Q2 recast boundary (CD starts at Q1, Q2 never resets CD, R cancels Q2)
##   3. W 8-dir wall safety (zero-space refund, no clipping, no hitting behind walls, world-space 3 slashes)
##   4. Exact damage math (Q 460%, W 390%, E 720%), E 40% slow & boss immunity, 3 combos (E->Q1, E->Q1->Q2, W->Q1)
##   8. R 破軍反斬: tap / hold timing, block windows, front arc, walls, super-armor, shield, cancel, 30/60/120 FPS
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
	await _test_w_dash_and_walls()
	await _test_exact_damage_and_combos()
	await _test_interrupts()
	await _test_fps_determinism()
	await _test_auto_battle_v2()
	await _test_r_counter()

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
	_check(str(SkillData.get_skill("SK-WAR-04")["name"]) == "破軍反斬", "v2 R is 破軍反斬")
	for row: Array in [["SK-WAR-02", 5.0], ["SK-WAR-01", 7.0], ["SK-WAR-03", 12.0], ["SK-WAR-04", 32.0]]:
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
	var d_er := _spawn_dummy(_open_center + Vector2(150, 0))
	player.skill_aim_override = _open_center + Vector2(150, 0)
	player.call("try_cast_engine_slot", "e")
	_step_sec(0.30)
	player.call("try_cast_engine_slot", "r")
	_step_sec(3.2)
	_check(int(d_er.get("total_damage")) == 720 + 800 and player.skill_executor.warrior_v2.combo_log.is_empty(), "E then R is 720 + 800 with no combo bonus (got %d)" % int(d_er.get("total_damage")))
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
	player.call("take_damage", 999999, Vector2(10, 0), d) # from behind: the stance does not catch it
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
# 8. R 破軍反斬
# ---------------------------------------------------------------------------------------------

## Casts R to the east and holds the key. Time is stepped in whole frames of `dt`.
func _begin_r(aim: Vector2 = Vector2.RIGHT, held := true) -> void:
	player.skill_aim_override = player.global_position + aim * 100.0
	player.skill_hold_override = held
	if not bool(player.call("try_cast_engine_slot", "r")):
		_check(false, "R casts")
	if not held:
		_kit_to(DT60) # the first frame sees that the key is already up

func _hurt(from_dir: Vector2, source: Node = null, amount := 200) -> int:
	player._invuln_timer = 0.0
	player.base_shield.layers = 0
	player.hp = player.max_hp
	player.call("take_damage", amount, -from_dir * 300.0, source)
	return player.max_hp - player.hp

## Frame-exact: moves the kit clock to `sec` from the press.
func _kit_to(sec: float) -> void:
	var kit: RefCounted = player.skill_executor.warrior_v2
	kit.physics_tick(sec - float(kit._active["t"]), false)

func _test_r_counter() -> void:
	print("[8] R 破軍反斬")
	_setup_warrior()
	player.max_hp = 5000
	var full := _hurt(Vector2.RIGHT)
	# Edges of the block windows, in ms from the press: [ms, share of damage taken, counter damage]
	for row: Array in [[59, 1.0, 800], [60, 0.0, 1400], [180, 0.0, 1400], [239, 0.0, 1400], [240, 0.3, 1050], [599, 0.3, 1050], [600, 1.0, 800]]:
		_setup_warrior()
		player.max_hp = 5000
		var d := _spawn_dummy(_open_center + Vector2(100, 0))
		_begin_r()
		_kit_to(row[0] / 1000.0)
		var lost := _hurt(Vector2.RIGHT, d)
		var kit: RefCounted = player.skill_executor.warrior_v2
		var caught: bool = row[1] < 1.0
		_check(lost == (0 if row[1] == 0.0 else roundi(full * row[1])), "a hit at %d ms costs %.0f%% (%d of %d)" % [row[0], row[1] * 100.0, lost, full])
		if caught:
			var at: float = row[0] / 1000.0
			_check(player._knock_vel == Vector2.ZERO and player.call("is_super_armor"), "the block at %d ms does not stagger and starts the slash" % row[0])
			_check(_hurt(Vector2.RIGHT, d) == full, "only one hit is caught (%d ms)" % row[0])
			_kit_to(at + 0.139)
			_check(int(d.get("hits")) == 0, "no counter before %d ms" % (row[0] + 140))
			_kit_to(at + 0.14)
			_check(int(d.get("total_damage")) == row[2] and int(d.get("hits")) == 1, "the counter lands at %d ms for %d (got %d)" % [row[0] + 140, row[2], int(d.get("total_damage"))])
			_check(not player.call("is_super_armor") and kit.locks_movement(), "super-armor ends with the hit, movement is still locked")
			_kit_to(at + 0.319)
			_check(kit.locks_movement(), "locked until %d ms" % (row[0] + 320))
			_kit_to(at + 0.32)
			_check(not kit.locks_movement() and kit.is_countering(), "free to move at %d ms" % (row[0] + 320))
			_kit_to(at + 0.50)
			_check(not kit.is_countering(), "back to idle at %d ms" % (row[0] + 500))
		else:
			player.skill_hold_override = false
			_step_sec(0.6)
			_check(int(d.get("total_damage")) == row[2], "an uncaught hit at %d ms leaves the slash at %d" % [row[0], row[2]])

	# Tap: slash 120, hit 260, move 440, idle 620. Full hold: 600 / 740 / 920.
	for row: Array in [[false, 0.12], [true, 0.60]]:
		_setup_warrior()
		var d := _spawn_dummy(_open_center + Vector2(170, 0))
		_begin_r(Vector2.RIGHT, row[0])
		var kit: RefCounted = player.skill_executor.warrior_v2
		var s: float = row[1]
		_kit_to(s - 0.001)
		_check(not player.call("is_super_armor"), "slash has not started before %d ms" % roundi(s * 1000))
		_kit_to(s)
		_check(player.call("is_super_armor"), "slash starts at %d ms" % roundi(s * 1000))
		_kit_to(s + 0.139)
		_check(int(d.get("hits")) == 0, "no hit yet")
		_kit_to(s + 0.14)
		_check(int(d.get("total_damage")) == 800, "hits at %d ms for 800" % roundi((s + 0.14) * 1000))
		_kit_to(s + 0.32)
		_check(not kit.locks_movement(), "moves at %d ms" % roundi((s + 0.32) * 1000))
		_kit_to(s + 0.50)
		_check(not kit.is_countering(), "idle at %d ms" % roundi((s + 0.5) * 1000))
		_check(is_equal_approx(player.skill_caster.get_cooldown_total("SK-WAR-04"), 32.0), "cooldown 32 s from the press")

	# Releasing and being hit in the same frame: the release counts first.
	_setup_warrior()
	player.max_hp = 5000
	_begin_r()
	_kit_to(0.15)
	player.skill_hold_override = false
	_check(_hurt(Vector2.RIGHT) == full, "a hit in the frame of the release is not caught")

	# Front arc 120 degrees in all four directions, the back, a DoT tick and an unblockable attack.
	for dir: Vector2 in [Vector2.RIGHT, Vector2.DOWN, Vector2.LEFT, Vector2.UP]:
		for row: Array in [[0.0, true], [59.0, true], [-59.0, true], [61.0, false], [-61.0, false], [180.0, false]]:
			_setup_warrior()
			player.max_hp = 5000
			_begin_r(dir.rotated(0.3))
			_kit_to(0.1)
			var got := _hurt(dir.rotated(deg_to_rad(row[0])))
			if (got == 0) != bool(row[1]):
				_check(false, "facing %s, a hit from %.0f degrees: caught should be %s" % [dir, row[0], row[1]])
	_check(true, "blocks only the front 120 degrees, in all four directions")
	_setup_warrior()
	player.max_hp = 5000
	_begin_r()
	_kit_to(0.1)
	player.hp = player.max_hp
	player.base_shield.layers = 0
	player._invuln_timer = 0.0
	player.call("take_damage", 100, Vector2(-1, 0), null, true)
	_check(player.hp < player.max_hp and str(player.skill_executor.warrior_v2._active["block"]) == "", "damage over time goes through and does not use the block")
	var brute := _spawn_dummy(_open_center + Vector2(60, 0))
	var brute_script := GDScript.new()
	brute_script.source_code = DUMMY_SRC + "var attack_unblockable := true\n"
	brute_script.reload()
	brute.set_script(brute_script)
	brute.set("fixed_level", player.level)
	_check(_hurt(Vector2.RIGHT, brute) == full, "an unblockable attack goes through")

	# Real monster hit path: a perfect block keeps every shield layer, a normal one costs one as usual.
	for row: Array in [[0.10, 3], [0.40, 2]]:
		_setup_warrior()
		var d := _spawn_dummy(_open_center + Vector2(60, 0))
		_begin_r()
		_kit_to(row[0])
		player._invuln_timer = 0.0
		var hp0: int = player.hp
		var res: Dictionary = player.call("take_combat_hit", {"level": 100, "attack": 500, "hit": 99999, "crit_rate": 0.0}, 1.0, Vector2(-260, 0), d, {"hit_roll": 0.0})
		_check(bool(res.get("guarded", false)) and player.hp == hp0 and player.base_shield.layers == row[1], "a block at %d ms leaves %d shield layers" % [roundi(row[0] * 1000), player.base_shield.layers])

	# Slash shape: 120 degrees, 175 px, never through a wall.
	_setup_warrior()
	var inside := _spawn_dummy(_open_center + Vector2.RIGHT.rotated(deg_to_rad(55)) * 120.0)
	var outside := _spawn_dummy(_open_center + Vector2.RIGHT.rotated(deg_to_rad(70)) * 120.0)
	var far := _spawn_dummy(_open_center + Vector2(200, 0))
	var clear: bool = player.skill_executor.warrior_v2._line_clear_of_walls(_open_center, inside.global_position)
	_begin_r(Vector2.RIGHT, false)
	_kit_to(0.3)
	_check((int(inside.get("hits")) == 1) == clear and int(outside.get("hits")) == 0 and int(far.get("hits")) == 0, "the slash covers 120 degrees and 175 px (%s)" % str([inside.get("hits"), clear, outside.get("hits"), far.get("hits")]))
	var wall := _find_wall_probe()
	if not wall.is_empty():
		_setup_warrior()
		player.call("teleport_to", wall["adjacent_pos"])
		var hidden := _spawn_dummy(wall["behind_pos"])
		_begin_r(wall["dir"], false)
		_kit_to(0.3)
		_check(int(hidden.get("hits")) == 0, "the slash does not go through a wall")

	# Locked in place and direction while holding; other skills wait; an opened window or death cancels without refund.
	_setup_warrior()
	_begin_r()
	Input.action_press("move_down")
	_step_sec(0.3)
	Input.action_release("move_down")
	_check(player.global_position.distance_to(_open_center) < 0.5 and str(player._facing) == "e", "cannot move or turn in the stance")
	_check(not bool(player.call("try_cast_engine_slot", "q")) and player.skill_input_buffer.has_entry(), "other skills wait in the input buffer")
	var target := _spawn_dummy(_open_center + Vector2(80, 0))
	player.set("ui_modal_open", true)
	_step_exact(1)
	player.set("ui_modal_open", false)
	_check(not player.skill_executor.is_v2_countering() and not player.skill_input_buffer.has_entry() and player.skill_caster.get_cooldown_remaining("SK-WAR-04") > 30.0, "opening a window cancels R, clears the buffered key and keeps the cooldown")
	_step_sec(1.0)
	_check(int(target.get("hits")) == 0, "a cancelled R never slashes")

	# The real key: down holds the stance, up releases it.
	_setup_warrior()
	player.skill_aim_override = _open_center + Vector2(100, 0)
	Input.action_press("skill_r")
	player.call("try_cast_engine_slot", "r")
	_step_sec(0.3)
	_check(bool(player.skill_executor.warrior_v2._active["held"]), "holding the R key keeps the stance")
	Input.action_release("skill_r")
	_step_exact(1)
	_check(player.call("is_super_armor"), "letting go of the R key starts the slash")

	# Same result at 30 / 60 / 120 FPS, ten times each.
	var seen := {}
	for fps: float in [30.0, 60.0, 120.0]:
		for i in range(10):
			_setup_warrior()
			player.max_hp = 5000
			var d := _spawn_dummy(_open_center + Vector2(100, 0))
			_begin_r()
			_step_exact(roundi(0.2 * fps), 1.0 / fps)
			var lost := _hurt(Vector2.RIGHT, d)
			_step_exact(roundi(0.6 * fps), 1.0 / fps)
			seen["%d/%d/%d" % [lost, int(d.get("hits")), int(d.get("total_damage"))]] = true
	_check(seen.keys() == ["0/1/1400"], "30 runs at 30/60/120 FPS all give the same perfect block and counter (%s)" % str(seen.keys()))
	player.skill_hold_override = false
	await process_frame
