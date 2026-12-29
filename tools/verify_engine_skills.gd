extends SceneTree

## SK-CORE-01 + skill wiring: data validation, shared cast gate / cooldown rules, and a live cast
## of every job skill in a real game scene against fixed-stat dummies: Q/W/E/R for all 6 jobs
## (24 skills) plus the two 0-tier basic-attack skills (SK-DRU-01 魔法彈 / SK-MAG-01 冰霜彈).

const JobSystem = preload("res://scripts/core/job_system.gd")
const SkillData = preload("res://scripts/skills/skill_data.gd")
const SkillCasterScript = preload("res://scripts/skills/skill_caster.gd")
const EnemyStatus = preload("res://scripts/skills/enemy_skill_status.gd")
const Saves = preload("res://scripts/save_manager.gd")
const Registry = preload("res://scripts/world_registry.gd")

const DUMMY_SRC := """extends CharacterBody2D
var hp: int = 1000000
var max_hp: int = 1000000
var events: Array = []
func _ready() -> void:
	add_to_group("enemies")
	collision_layer = 0
	collision_mask = 0
func get_combat_stats(_lv: int = -1) -> Dictionary:
	return {"level": 1, "defense": 0, "evasion": 0, "crit_resist": 0.0, "hp": hp}
func take_damage(amount: int, _kb: Vector2, is_crit: bool = false, attacker: Node = null) -> void:
	if hp <= 0:
		return
	events.append({"amount": amount, "crit": is_crit, "attacker": attacker})
	hp = maxi(0, hp - amount)
"""

var game: Node2D
var world: Node2D
var player: CharacterBody2D
var hud: CanvasLayer
var dummy_script: GDScript
var _messages: Array[String] = []
var _cast_signals: Array[String] = []
var _dir: Vector2 = Vector2.RIGHT
var _perp: Vector2 = Vector2.DOWN
var _checks := 0
var _failures := 0

var shipped_sweep_off := false

func _initialize() -> void:
	preload("res://scripts/skills/skill_data.gd").warrior_kit_override = "legacy" # covers the old kit; the shipped one has verify_warrior_skills_v2.gd
	_run.call_deferred()
	create_timer(240.0).timeout.connect(func():
		printerr("[FAIL] verify_engine_skills timed out")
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
	Engine.time_scale = 1.0
	if is_instance_valid(game):
		game.free()
	game = null
	Saves.delete_save()
	Saves.delete_account_save()

func _run() -> void:
	await process_frame
	shipped_sweep_off = SkillData.is_disabled(SkillData.get_skill("SK-WAR-02"))
	JobSystem._get_skills_config()["skills"]["SK-WAR-02"]["disabled"] = false # off in game (DEC-407); its mechanics stay covered
	var stamp := Time.get_ticks_usec()
	Saves.save_path = "user://verify_engine_skills_%d.json" % stamp
	Saves.account_path = "user://verify_engine_skills_account_%d.json" % stamp
	Saves.delete_save()
	Saves.delete_account_save()
	dummy_script = GDScript.new()
	dummy_script.source_code = DUMMY_SRC
	dummy_script.reload()

	_test_data()
	_test_caster_rules()
	await _open_game()
	await _test_gates()
	await _test_warrior()
	await _test_ninja()
	await _test_lancer()
	await _test_mechanist()
	await _test_druid()
	await _test_mage()
	await _test_q_skills()
	await _test_basic_attack_skills()
	await _test_novice_legacy_q()
	await _test_slime_status_integration()
	await _test_interrupts_and_scene_change()
	await _test_hud()

	_cleanup()
	print("VERIFY_ENGINE_SKILLS %d checks, %d failures" % [_checks, _failures])
	quit(0 if _failures == 0 else 1)

# -------------------------------------------------------------------------------------------
# Pure data / rules
# -------------------------------------------------------------------------------------------

func _test_data() -> void:
	var gc: Node = root.get_node("GameConfig")
	_check(not bool(gc.call("is_using_fallback", "skills")), "skills_config.json still validates with the runtime block (no fallback)")
	var report: Dictionary = SkillData.validate_all()
	_check(report.is_empty(), "all 26 configured skills pass SkillData.validate_skill (%s)" % str(report))
	_check(SkillData.get_engine_slots() == ["Q", "W", "E", "R"], "engine slots are Q/W/E/R")
	var mapped := 0
	for job: String in JobSystem.ADVANCED_JOBS:
		for slot: String in ["Q", "W", "E", "R"]:
			var sid := SkillData.get_skill_id_for_slot(job, slot)
			var sk := SkillData.get_skill(sid)
			if not sk.is_empty() and str(sk.get("job_id", "")) == job and str(sk.get("slot", "")) == slot \
					and int(sk.get("unlock_tier", 0)) == SkillData.get_slot_tier(slot):
				mapped += 1
	_check(mapped == 24, "6 jobs x Q/W/E/R resolve to their own tier-1/2/3/4 skills (%d/24)" % mapped)
	_check(SkillData.get_skill_id_for_slot("novice", "W") == "" and SkillData.get_skill_id_for_slot("novice", "Q") == "", "novice has no engine Q/W skill")
	var basics := 0
	for job: String in ["druid", "mage"]:
		var bsk := SkillData.get_skill(JobSystem.get_basic_skill_id(job))
		if str(bsk.get("slot", "")) == "basic" and int(bsk.get("unlock_tier", -1)) == 0 and SkillData.get_behaviour(bsk) == "ranged_projectile":
			basics += 1
	_check(basics == 2, "druid / mage basic attacks map to their 0-tier ranged skills (%d/2)" % basics)
	var configured := 0
	for job: String in JobSystem.ADVANCED_JOBS:
		for slot: String in ["Q", "W", "E", "R"]:
			if not SkillData.get_skill_id_for_slot(job, slot).is_empty():
				configured += 1
	_check(configured + basics == 26, "all 26 configured skills are reachable from a key or the basic attack (%d)" % (configured + basics))
	var bad := SkillData.get_skill("SK-WAR-02")
	bad["cooldown_sec"] = -1.0
	_check(not SkillData.validate_skill(bad).is_empty(), "negative cooldown is rejected")
	var bad2 := SkillData.get_skill("SK-WAR-02")
	bad2["mechanics"] = {"shape": "unknown_shape"}
	_check(not SkillData.validate_skill(bad2).is_empty(), "unknown behaviour is rejected")
	var bad3 := SkillData.get_skill("SK-WAR-02")
	bad3["damage_mult"] = INF
	_check(not SkillData.validate_skill(bad3).is_empty(), "non-finite damage multiplier is rejected")
	_check(is_equal_approx(SkillData.rt_float("summon.attack_interval_sec", -1.0), 1.2), "runtime values read through dot paths")
	_check(is_equal_approx(SkillData.rt_float("missing.value", 7.5), 7.5), "missing runtime values fall back to defaults")

func _ctx(job: String, unlocked: Array) -> Dictionary:
	return {"job_id": job, "job_tier": 4, "unlocked_skill_ids": unlocked, "dead": false, "input_locked": false, "weapon_ok": true, "live_summons": 0}

func _test_caster_rules() -> void:
	var c: SkillCasterScript = SkillCasterScript.new()
	var sweep := SkillData.get_skill("SK-WAR-02")
	var all_war: Array = JobSystem.expected_unlocked_skills("warrior", 4)
	var ctx := _ctx("warrior", all_war)
	_check(bool(c.check_cast(sweep, ctx)["ok"]), "unlocked skill with a job weapon can be cast")
	var dead := ctx.duplicate()
	dead["dead"] = true
	_check(str(c.check_cast(sweep, dead)["reason"]) == "dead", "dead caster is rejected first")
	var locked_ui := ctx.duplicate()
	locked_ui["input_locked"] = true
	_check(str(c.check_cast(sweep, locked_ui)["reason"]) == "input_locked", "modal / transition lock blocks casting")
	_check(str(c.check_cast(sweep, _ctx("ninja", all_war))["reason"]) == "job_mismatch", "another job's skill is rejected")
	_check(str(c.check_cast(sweep, _ctx("warrior", ["SK-WAR-01"]))["reason"]) == "locked", "skill not yet unlocked is rejected")
	var noweap := ctx.duplicate()
	noweap["weapon_ok"] = false
	_check(str(c.check_cast(sweep, noweap)["reason"]) == "weapon", "missing job weapon is rejected")
	c.commit_cast(sweep)
	_check(is_equal_approx(c.get_cooldown_total("SK-WAR-02"), 1.5), "on_cast cooldown starts at the configured 1.5 s")
	_check(str(c.check_cast(sweep, ctx)["reason"]) in ["cooldown", "cast_lock"], "immediate recast is blocked")
	c.tick(0.31)
	_check(str(c.check_cast(sweep, ctx)["reason"]) == "cooldown", "cooldown blocks recast after the cast lock")
	c.tick(0.5)
	_check(is_equal_approx(c.get_cooldown_remaining("SK-WAR-02"), 1.5 - 0.81), "cooldown counts down with tick()")
	c.tick(3.0)
	_check(c.get_state("SK-WAR-02") == "ready" and bool(c.check_cast(sweep, ctx)["ok"]), "skill is ready again after its cooldown")
	c.tick(NAN)
	c.tick(-1.0)
	_check(c.get_state("SK-WAR-02") == "ready", "invalid delta values are ignored")
	# on_release
	var thrusts := SkillData.get_skill("SK-LAN-04")
	c.commit_cast(thrusts)
	_check(c.is_pending("SK-LAN-04") and c.get_cooldown_remaining("SK-LAN-04") == 0.0, "on_release skill waits for release before cooling down")
	_check(c.resolve_pending(thrusts, "release") and is_equal_approx(c.get_cooldown_total("SK-LAN-04"), 3.0), "release starts the 3 s cooldown")
	_check(not c.resolve_pending(thrusts, "release"), "a second release never restarts the cooldown")
	# on_all_summons_dead
	var bots := SkillData.get_skill("SK-MEC-03")
	var mctx := _ctx("mechanist", JobSystem.expected_unlocked_skills("mechanist", 4))
	c.commit_cast(bots)
	c.tick(1.0)
	_check(c.get_state("SK-MEC-03") == "summon_active" and str(c.check_cast(bots, mctx)["reason"]) == "summon_alive", "summon skill cannot be recast while waiting for its summons")
	var live := mctx.duplicate()
	live["live_summons"] = 1
	_check(str(c.check_cast(bots, live)["reason"]) == "summon_alive", "live summons block recast")
	_check(c.resolve_pending(bots, "summons") and is_equal_approx(c.get_cooldown_total("SK-MEC-03"), 10.0), "last summon gone starts the 10 s cooldown")
	_check(not c.resolve_pending(bots, "summons"), "summon cooldown starts only once")
	# busy + charge refund
	var charge := SkillData.get_skill("SK-LAN-02")
	c.begin_busy("SK-LAN-02", "charging")
	_check(str(c.check_cast(sweep, ctx)["reason"]) == "busy", "a running charge blocks other casts")
	c.cancel_charge(charge)
	_check(c.busy_skill_id == "" and c.get_cooldown_remaining("SK-LAN-02") == 0.0, "interrupted charge is refunded (no cooldown)")
	c.reset_all()
	_check(not c.has_active_timers(), "reset_all clears every timer and pending trigger")

# -------------------------------------------------------------------------------------------
# Live scene helpers
# -------------------------------------------------------------------------------------------

func _open_game() -> void:
	game = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	root.add_child(game)
	world = game.get_node("World")
	player = game.get_node("Player")
	hud = game.get_node("HUD")
	await _frames(3)
	var rt: Variant = game.get("_respawn_timer")
	if rt is Timer:
		(rt as Timer).stop()
	game.call("switch_scene", "village_warrior")
	await _frames(3)
	player.status_message.connect(func(t: String): _messages.append(t))
	player.engine_skill_cast.connect(func(slot: String, sid: String): _cast_signals.append("%s:%s" % [slot, sid]))
	_pick_open_direction()

func _frames(n: int) -> void:
	for i in range(n):
		await physics_frame

## Waits `sec` of simulated time (Engine.time_scale aware).
func _wait(sec: float) -> void:
	var per_tick := Engine.time_scale / float(Engine.physics_ticks_per_second)
	await _frames(int(ceil(sec / per_tick)) + 1)

func _pick_open_direction() -> void:
	var best := Vector2.RIGHT
	for k in range(8):
		var d := Vector2.RIGHT.rotated(TAU * float(k) / 8.0)
		var ok := true
		for step in range(0, 13):
			var p: Vector2 = player.global_position + d * (step * 25.0)
			if not bool(world.call("is_cell_walkable_for_bot", world.call("world_to_tile", p))):
				ok = false
				break
		if ok:
			best = d
			break
	_dir = best
	_perp = best.rotated(PI * 0.5)

func _clear_field() -> void:
	for e in get_nodes_in_group("enemies"):
		e.free()
	var pc: Node = world.get("projectile_container")
	for c in pc.get_children():
		c.free()
	_messages.clear()
	_cast_signals.clear()

func _setup_job(job: String, tier: int = 4) -> void:
	_clear_field()
	player.set("_is_dead", false)
	player.ui_modal_open = false
	player.transition_locked = false
	player.call("set_character", job)
	player.level = 100
	player.job_tier = tier
	player.unlocked_skill_ids = JobSystem.expected_unlocked_skills(job, tier)
	player.equipment_slots["weapon"] = null
	player.call("recalculate_stats")
	player.hp = player.max_hp
	player.set("_invuln_timer", 0.0)
	player.skill_hold_override = false
	player.skill_aim_override = Vector2.INF
	Engine.time_scale = 1.0
	var spawn: Vector2 = world.call("get_spawn_world_pos")
	player.call("teleport_to", spawn)
	await _frames(2)

func _dummy(offset: Vector2) -> Node2D:
	var d := CharacterBody2D.new()
	d.set_script(dummy_script)
	d.global_position = player.global_position + offset
	(world.get("enemy_container") as Node).add_child(d)
	return d

func _events(d: Node) -> Array:
	return d.get("events") as Array if is_instance_valid(d) else []

func _cast(slot: String, aim_offset: Vector2) -> bool:
	player.skill_aim_override = player.global_position + aim_offset
	return bool(player.call("try_use_skill_slot", slot))

func _atk() -> int:
	return int((player.call("get_combat_stats") as Dictionary).get("attack", 1))

func _cd(sid: String) -> float:
	return float(player.skill_caster.get_cooldown_remaining(sid))

func _cd_total(sid: String) -> float:
	return float(player.skill_caster.get_cooldown_total(sid))

func _last_msg() -> String:
	return _messages[-1] if not _messages.is_empty() else ""

# -------------------------------------------------------------------------------------------
# Cast gates in the live game
# -------------------------------------------------------------------------------------------

func _test_gates() -> void:
	await _setup_job("novice", 0)
	_check(not _cast("w", _dir * 60.0) and _last_msg().contains("解鎖"), "novice W explains it unlocks with the second advancement")
	await _setup_job("warrior", 1)
	var d := _dummy(_dir * 60.0)
	_check(not _cast("w", _dir * 60.0) and _events(d).is_empty(), "tier-1 warrior cannot cast the tier-2 W skill")
	_check(_last_msg().contains("二轉"), "locked W message names the required advancement")
	await _setup_job("warrior", 4)
	d = _dummy(_dir * 60.0)
	player.equipment_slots["weapon"] = {"id": "weapon_ninja_dagger", "slot": "weapon", "instance_id": "verify_wrong_weapon"}
	_check(not _cast("w", _dir * 60.0) and _last_msg().contains("專屬武器"), "a cross-job weapon blocks job skills")
	player.equipment_slots["weapon"] = null
	player.ui_modal_open = true
	_check(not _cast("w", _dir * 60.0), "an open UI blocks job skills")
	player.ui_modal_open = false
	await _frames(1)
	player.selected_slot = 3
	_check(_cast("w", _dir * 60.0), "W casts with the default job weapon even while another hotbar slot is selected")
	player.selected_slot = 0
	_check(_cast_signals.has("w:SK-WAR-01"), "engine_skill_cast reports slot and skill id")
	_check(_cast("w", _dir * 60.0) and _cast_signals.count("w:SK-WAR-01") == 1, "second W requests stop without recasting")
	await _wait(0.7)
	_check(_events(d).size() == 1, "the double press dealt damage only once")
	player.set("_is_dead", true)
	player.skill_caster.reset_all()
	_check(not _cast("e", _dir * 60.0), "a dead player cannot cast")
	player.set("_is_dead", false)

# -------------------------------------------------------------------------------------------
# Warrior
# -------------------------------------------------------------------------------------------

func _test_warrior() -> void:
	await _setup_job("warrior")
	var atk := _atk()
	var front := _dummy(_dir * 70.0)
	var back := _dummy(-_dir * 70.0)
	_check(_cast("q", _dir * 120.0), "SK-WAR-02 橫掃 casts")
	_check(_events(front).is_empty(), "橫掃 deals no damage on the key press")
	await _wait(0.42)
	_check(_events(front).size() == 1 and _events(back).is_empty(), "橫掃 hits the front only (front %d, back %d)" % [_events(front).size(), _events(back).size()])
	var first: Dictionary = _events(front)[0] if not _events(front).is_empty() else {}
	var expect := int(floor(atk * 2.0))
	_check(int(first.get("amount", 0)) == expect or int(first.get("amount", 0)) >= int(floor(expect * 1.5)), "橫掃 deals 2.0x attack (%d vs %d)" % [int(first.get("amount", 0)), expect])
	_check(is_equal_approx(_cd_total("SK-WAR-02"), 1.5), "橫掃 cooldown 1.5 s")

	await _setup_job("warrior")
	var far := _dummy(_dir * 400.0)
	_check(not _cast("e", _dir * 400.0) and _cd("SK-WAR-03") == 0.0, "躍擊 with no target in 220 px is cancelled without cooldown")
	far.free()
	var tgt := _dummy(_dir * 170.0)
	var start: Vector2 = player.global_position
	_check(_cast("e", _dir * 170.0), "SK-WAR-03 躍擊 casts")
	_check(bool(player.skill_executor.is_leaping()), "躍擊 is in flight")
	await _wait(0.55)
	_check(not bool(player.skill_executor.is_leaping()), "躍擊 lands")
	_check(player.global_position.distance_to(tgt.global_position) <= 40.0 and player.global_position.distance_to(start) > 100.0, "躍擊 lands next to the target (%.1f px)" % player.global_position.distance_to(tgt.global_position))
	_check(_events(tgt).size() == 1, "躍擊 slam hits the target once")
	_check(bool(world.call("is_cell_walkable_for_bot", world.call("world_to_tile", player.global_position))), "躍擊 landing cell is walkable")
	_check(is_equal_approx(_cd_total("SK-WAR-03"), 3.5), "躍擊 cooldown 3.5 s")

	await _setup_job("warrior")
	var in1 := _dummy(_dir * 100.0)
	var in2 := _dummy(-_dir * 160.0)
	var out := _dummy(_perp * 260.0)
	_check(_cast("r", _dir * 50.0), "SK-WAR-04 震地 casts")
	_check(_events(in1).is_empty(), "震地 deals no damage on the key press")
	await _wait(1.05)
	_check(_events(in1).size() == 1 and _events(in2).size() == 1 and _events(out).is_empty(), "震地 hits all around within 170 px only")
	_check(is_equal_approx(_cd_total("SK-WAR-04"), 6.0), "震地 cooldown 6 s")

# -------------------------------------------------------------------------------------------
# Ninja
# -------------------------------------------------------------------------------------------

func _test_ninja() -> void:
	await _setup_job("ninja")
	_check(_cast("w", _dir * 50.0), "SK-NIN-02 分身斬 casts")
	_check(is_equal_approx(float(player.call("get_shadow_buff_left")), 300.0), "分身斬 buff lasts 300 s")
	_check(is_equal_approx(_cd_total("SK-NIN-02"), 7.5), "分身斬 cooldown 7.5 s")
	await _wait(0.25) # SK-NIN-02 recovery (0.20 s)
	var d := _dummy(_dir * 36.0)
	player.call("_do_primary_action", d.global_position)
	await _wait(1.05)
	var ev := _events(d)
	_check(ev.size() == 6, "basic attack is echoed by the shadow (%d hits)" % ev.size())
	if ev.size() == 6:
		var a0 := int((ev[0] as Dictionary)["amount"])
		var a1 := int((ev[1] as Dictionary)["amount"])
		_check(a1 == maxi(1, int(floor(a0 * 0.5))), "shadow deals 50%% of the landed damage (%d -> %d)" % [a0, a1])
	_check(bool((player.skill_executor.ninja_fx.clone as CanvasItem).visible), "shadow partner sprite is shown")
	player.skill_caster.reset_all()
	player.set("skill_cd", 0.0)
	await _frames(2)
	_check(_cast("w", _dir * 50.0) and is_equal_approx(float(player.call("get_shadow_buff_left")), 300.0), "recasting refreshes the 300 s buff")
	await _wait(0.25) # SK-NIN-02 recovery (0.20 s)
	var before := _events(d).size()
	player.skill_caster.reset_all()
	_check(_cast("q", d.global_position - player.global_position), "engine Q 雙重打擊 casts with the shadow up")
	await _wait(0.55)
	_check(_events(d).size() - before == 4, "Q 雙重打擊 is echoed too (2 strikes + 2 shadow strikes, got %d)" % (_events(d).size() - before))
	before = _events(d).size()
	player.skill_caster.reset_all()
	await _frames(1)
	_cast("r", d.global_position - player.global_position)
	await _wait(1.3)
	_check(_events(d).size() - before == 11, "W/E/R skills are not echoed by the shadow")

	await _setup_job("ninja")
	var a := _dummy(_dir * 120.0)
	var b := _dummy(_dir * 60.0 + _perp * 25.0)
	var c := _dummy(_dir * 120.0 - _perp * 90.0)
	_check(_cast("e", _dir * 120.0), "SK-NIN-03 影刃突襲 casts")
	await _wait(0.8)
	_check(_events(a).size() == 1 and _events(b).size() == 1 and _events(c).is_empty(), "影刃突襲 hits both enemies along the dash only (a %d, b %d, c %d)" % [_events(a).size(), _events(b).size(), _events(c).size()])
	_check(is_equal_approx(_cd_total("SK-NIN-03"), 2.5), "影刃突襲 cooldown 2.5 s")
	await _setup_job("ninja")
	var solo := _dummy(_dir * 120.0)
	_cast("e", _dir * 120.0)
	await _wait(0.8)
	_check(_events(solo).size() == 1, "a lone target is never hit twice by the dash")

	await _setup_job("ninja")
	var t := _dummy(_dir * 200.0)
	_check(_cast("r", _dir * 200.0), "SK-NIN-04 閃現打擊 casts")
	await _wait(1.3)
	_check(player.global_position.distance_to(t.global_position) <= 40.0, "閃現打擊 blinks in front of the target")
	_check(_events(t).size() == 11 and bool((_events(t)[10] as Dictionary)["crit"]), "閃現打擊 finisher always crits")
	_check(is_equal_approx(_cd_total("SK-NIN-04"), 4.5), "閃現打擊 cooldown 4.5 s")

# -------------------------------------------------------------------------------------------
# Lancer
# -------------------------------------------------------------------------------------------

func _test_lancer() -> void:
	await _setup_job("lancer")
	var d := _dummy(_dir * 100.0)
	_check(_cast("w", _dir * 100.0), "SK-LAN-02 霸王槍 starts charging")
	_check(player.skill_caster.get_state("SK-LAN-02") == "charging" and _cd("SK-LAN-02") == 0.0, "no cooldown while charging")
	_check(not _cast("e", _dir * 100.0), "other skills are blocked during the charge")
	await _wait(0.5)
	_check(_events(d).is_empty() and player.velocity.length() < 1.0, "charge deals no damage yet and roots the player")
	await _wait(0.65)
	_check(_events(d).size() == 1 and bool((_events(d)[0] as Dictionary)["crit"]), "霸王槍 fires once after 1 s and always crits")
	_check(is_equal_approx(_cd_total("SK-LAN-02"), 4.0), "霸王槍 cooldown 4 s starts when it fires")
	await _setup_job("lancer")
	d = _dummy(_dir * 100.0)
	_cast("w", _dir * 100.0)
	await _frames(2)
	player.ui_modal_open = true
	await _frames(2)
	player.ui_modal_open = false
	await _wait(1.2)
	_check(_events(d).is_empty() and _cd("SK-LAN-02") == 0.0 and player.skill_caster.get_state("SK-LAN-02") == "ready", "an interrupted charge deals nothing and refunds the cooldown")

	await _setup_job("lancer")
	var near := _dummy(_dir * 80.0)
	var far := _dummy(-_dir * 900.0)
	Engine.time_scale = 4.0
	_check(_cast("e", _dir * 80.0), "SK-LAN-03 龍捲風 casts")
	_check(is_equal_approx(_cd_total("SK-LAN-03"), 5.5), "龍捲風 cooldown 5.5 s starts on cast")
	await _wait(10.8)
	Engine.time_scale = 1.0
	_check(_events(near).size() == 20, "龍捲風 ticks exactly 20 times in 10 s (%d)" % _events(near).size())
	_check(_events(far).is_empty(), "龍捲風 does not reach targets outside its seek radius")

	await _setup_job("lancer")
	var line := _dummy(_dir * 90.0)
	_check(_cast("r", _dir * 90.0), "SK-LAN-04 槍連擊 starts on one press")
	await _wait(0.95)
	var n := _events(line).size()
	_check(n >= 5 and n <= 7, "槍連擊 stabs every 0.18 s with no key held (%d in ~0.95 s)" % n)
	_check(player.skill_caster.get_state("SK-LAN-04") == "channeling" and _cd("SK-LAN-04") == 0.0, "no cooldown while channeling")
	_check(bool(player.call("try_use_skill_slot", "r")), "a second R press is taken")
	await _frames(2)
	_check(player.skill_caster.get_state("SK-LAN-04") == "cooldown" and is_equal_approx(_cd_total("SK-LAN-04"), 3.0), "the second press stops 槍連擊 and starts the 3 s cooldown")
	var after := _events(line).size()
	await _wait(0.4)
	_check(_events(line).size() == after, "no stabs after the second press")
	await _setup_job("lancer")
	line = _dummy(_dir * 90.0)
	Engine.time_scale = 4.0
	_cast("r", _dir * 90.0)
	await _wait(5.6)
	Engine.time_scale = 1.0
	_check(not bool(player.skill_executor.is_channeling()) and _cd("SK-LAN-04") > 0.0, "槍連擊 left on stops by itself after 5 s")
	_check(_events(line).size() >= 26 and _events(line).size() <= 30, "槍連擊 capped at ~28 stabs (%d)" % _events(line).size())

# -------------------------------------------------------------------------------------------
# Mechanist
# -------------------------------------------------------------------------------------------

func _test_mechanist() -> void:
	await _setup_job("mechanist")
	var hit := _dummy(_dir * 150.0)
	var miss := _dummy(_dir * 150.0 + _perp * 130.0)
	_check(_cast("w", _dir * 150.0), "SK-MEC-02 手榴彈 casts")
	_check(_events(hit).is_empty(), "手榴彈 explodes after its flight, not instantly")
	await _wait(0.7)
	_check(_events(hit).size() == 1 and _events(miss).is_empty(), "手榴彈 hits inside 88 px only")
	_check(is_equal_approx(_cd_total("SK-MEC-02"), 1.0), "手榴彈 cooldown 1 s")

	await _setup_job("mechanist")
	var stats: Dictionary = player.call("get_combat_stats")
	var mhp: int = player.max_hp
	var target := _dummy(_dir * 150.0)
	_check(_cast("e", _dir * 60.0), "SK-MEC-03 小型機器人 casts")
	var bots: Array[Node] = player.skill_executor.get_summons("SK-MEC-03")
	_check(bots.size() == 2, "exactly 2 robots are summoned")
	if bots.size() == 2:
		var s0: Dictionary = bots[0].call("get_combat_stats")
		_check(int(s0["attack"]) == int(floor(float(stats["attack"]) * 0.5)) and int(bots[0].get("max_hp")) == int(floor(float(mhp) * 0.5)), "robots snapshot 50%% attack / HP (%d atk, %d hp)" % [int(s0["attack"]), int(bots[0].get("max_hp"))])
	_check(_cd("SK-MEC-03") == 0.0 and player.skill_caster.get_state("SK-MEC-03") == "summon_active", "no cooldown while robots are alive")
	_check(not _cast("e", _dir * 60.0) and player.skill_executor.get_summons("SK-MEC-03").size() == 2, "cannot resummon while robots are alive")
	await _wait(2.2)
	var by_summon := 0
	for ev: Dictionary in _events(target):
		var att: Variant = ev.get("attacker")
		if att is Node and is_instance_valid(att) and (att as Node).is_in_group("player_summons"):
			by_summon += 1
	_check(by_summon >= 2, "robots attack nearby enemies with double shots (%d hits)" % by_summon)
	if bots.size() == 2:
		bots[0].call("die")
		await _frames(2)
		_check(_cd("SK-MEC-03") == 0.0 and player.skill_executor.count_live_summons("SK-MEC-03") == 1, "one robot down: still no cooldown")
		bots[1].call("die")
		await _frames(2)
		_check(is_equal_approx(_cd_total("SK-MEC-03"), 10.0) and _cd("SK-MEC-03") > 9.5, "both robots down: 10 s cooldown starts")
		await _wait(0.5)
		_check(_cd("SK-MEC-03") < 9.6, "summon cooldown is started only once")

	await _setup_job("mechanist")
	var zone := _dummy(_dir * 150.0)
	_check(_cast("r", _dir * 150.0), "SK-MEC-04 呼叫支援轟炸 casts")
	await _wait(0.35)
	_check(_events(zone).is_empty(), "轟炸 waits for the 0.5 s warning circle")
	await _wait(1.0)
	_check(_events(zone).size() == 3, "轟炸 lands 3 waves (%d)" % _events(zone).size())
	_check(is_equal_approx(_cd_total("SK-MEC-04"), 15.0), "轟炸 cooldown 15 s")

# -------------------------------------------------------------------------------------------
# Druid
# -------------------------------------------------------------------------------------------

func _test_druid() -> void:
	await _setup_job("druid")
	_check(_cast("e", Vector2.ZERO), "SK-DRU-04 神聖守護 casts")
	_check(is_equal_approx(float(player.skill_invincible_timer), 3.0), "神聖守護 grants 3 s invincibility")
	var hp_before: int = player.hp
	player.base_shield.drain() # SHIELD-001: the invincibility must block, not the shield
	player.call("take_damage", 50, Vector2.ZERO, null)
	var res: Dictionary = player.call("take_combat_hit", {"attack": 500, "hit": 9999, "level": 100}, 1.0, Vector2.ZERO, null)
	_check(player.hp == hp_before and bool(res.get("invincible_blocked", false)), "invincible player takes no damage")
	await _wait(3.2)
	_check(float(player.skill_invincible_timer) == 0.0, "invincibility expires")
	_check(is_equal_approx(_cd_total("SK-DRU-04"), 10.0), "神聖守護 cooldown 10 s")

	await _setup_job("druid")
	var stats: Dictionary = player.call("get_combat_stats")
	var mhp: int = player.max_hp
	_check(_cast("w", _dir * 60.0), "SK-DRU-03 召喚野狼 casts")
	var wolves: Array[Node] = player.skill_executor.get_summons("SK-DRU-03")
	_check(wolves.size() == 3, "three wolves are summoned")
	if wolves.size() == 3:
		var s0: Dictionary = wolves[0].call("get_combat_stats")
		_check(int(s0["attack"]) == int(floor(float(stats["attack"]) * 0.8)) and int(wolves[0].get("max_hp")) == int(floor(float(mhp) * 5.0)), "wolf snapshots 80% attack / 500% HP")
		_check(is_equal_approx(_cd_total("SK-DRU-03"), 10.0) and not _cast("w", _dir * 60.0), "the 10 s cooldown starts on cast")

	await _setup_job("druid")
	var center := _dummy(_dir * 150.0)
	var edge := _dummy(_dir * 150.0 + _perp * 150.0)
	var outside := _dummy(_dir * 150.0 + _perp * 240.0)
	_check(_cast("r", _dir * 150.0), "SK-DRU-05 神聖之光 casts")
	await _wait(0.5)
	_check(_events(center).size() == 1 and _events(edge).size() == 1 and _events(outside).is_empty(), "神聖之光 hits within 165 px")
	_check(is_equal_approx(_cd_total("SK-DRU-05"), 2.5), "神聖之光 cooldown 2.5 s")

# -------------------------------------------------------------------------------------------
# Mage
# -------------------------------------------------------------------------------------------

func _test_mage() -> void:
	await _setup_job("mage")
	var atk := _atk()
	var inside := _dummy(_dir * 150.0)
	var late := _dummy(_dir * 150.0 + _perp * 300.0)
	_check(_cast("w", _dir * 150.0), "SK-MAG-03 蔓藤地獄 casts")
	_check(is_equal_approx(_cd_total("SK-MAG-03"), 6.0), "蔓藤地獄 cooldown 6 s starts on cast")
	_check(EnemyStatus.is_rooted(inside) and not EnemyStatus.is_rooted(late), "蔓藤地獄 roots enemies inside the 120 px area")
	late.global_position = inside.global_position + _perp * 20.0
	Engine.time_scale = 4.0
	await _wait(10.6)
	Engine.time_scale = 1.0
	_check(_events(inside).size() == 10, "蔓藤地獄 deals 10 ticks in 10 s (%d)" % _events(inside).size())
	var tick_amt := int((_events(inside)[0] as Dictionary)["amount"]) if not _events(inside).is_empty() else 0
	_check(tick_amt == maxi(1, int(floor(atk * 0.5))), "each tick is 0.5x attack (%d vs %d)" % [tick_amt, int(floor(atk * 0.5))])
	_check(_events(late).is_empty() and not EnemyStatus.is_rooted(late), "enemies entering later are not affected")
	_check(not EnemyStatus.is_rooted(inside), "the root wears off after 10 s")

	await _setup_job("mage")
	var tgt := _dummy(_dir * 150.0)
	_check(_cast("e", _dir * 150.0), "SK-MAG-04 三重攻擊 casts")
	_check(_events(tgt).size() == 3, "三重攻擊 opens with 3 strikes")
	_check(is_equal_approx(_cd_total("SK-MAG-04"), 5.0), "三重攻擊 cooldown 5 s starts on cast")
	var opening := 0
	for ev: Dictionary in _events(tgt):
		opening += int(ev["amount"])
	_check(opening >= int(floor(_atk() * 1.8)) - 3, "三重攻擊 opening strikes total ~1.8x attack (%d)" % opening)
	_check(EnemyStatus.is_frozen(tgt), "三重攻擊 freezes the target")
	Engine.time_scale = 4.0
	await _wait(5.4)
	Engine.time_scale = 1.0
	_check(_events(tgt).size() == 13, "burn 5 + poison 5 ticks follow (%d total events)" % _events(tgt).size())
	_check(not EnemyStatus.is_frozen(tgt), "freeze ends after 5 s")
	await _setup_job("mage")
	var boss := _dummy(_dir * 150.0)
	boss.add_to_group("bosses")
	_cast("e", _dir * 150.0)
	var st := EnemyStatus.get_status(boss)
	_check(st != null and is_equal_approx(float(st.get("freeze_left")), 2.5), "bosses are frozen for half as long (2.5 s)")

	await _setup_job("mage")
	var m := _dummy(_dir * 150.0)
	var m_out := _dummy(_dir * 150.0 + _perp * 240.0)
	_check(_cast("r", _dir * 150.0), "SK-MAG-05 火隕石 casts")
	await _wait(0.4)
	_check(_events(m).is_empty(), "火隕石 falls for 0.6 s before exploding")
	await _wait(0.5)
	_check(_events(m).size() == 1 and _events(m_out).is_empty(), "火隕石 hits inside 155 px only")
	_check(is_equal_approx(_cd_total("SK-MAG-05"), 2.5), "火隕石 cooldown 2.5 s")

# -------------------------------------------------------------------------------------------
# Q (tier-1) skills through the engine
# -------------------------------------------------------------------------------------------

func _test_q_skills() -> void:
	# Warrior Q 橫掃 (the details are in _test_warrior and verify_warrior_strikes.gd).
	await _setup_job("warrior", 1)
	_check(bool(player.call("uses_engine_q")), "advanced jobs run Q through the skill engine")
	_check(_cast("q", _dir * 80.0), "SK-WAR-02 橫掃 casts on Q")
	_check(_cast_signals.has("q:SK-WAR-02"), "engine_skill_cast reports q:SK-WAR-02")
	_check(float(player.get("skill_cd")) == 0.0, "the legacy Q cooldown is not used by engine Q")
	_check(not _cast("q", _dir * 80.0), "pressing Q again during the cooldown does nothing")

	# Warrior W 旋風斬, stop during the first lap, 108 px, 1.8x, CD 1.5 s from the stop.
	await _setup_job("warrior", 2)
	var atk := _atk()
	var in_front := _dummy(_dir * 80.0)
	var in_back := _dummy(-_dir * 80.0)
	var outside := _dummy(_perp * 150.0)
	_check(_cast("w", _dir * 80.0), "SK-WAR-01 旋風斬 casts on W")
	_check(_cd("SK-WAR-01") == 0.0, "旋風斬 has no cooldown while it turns")
	_check(_cast("w", _dir * 80.0), "second W stops after one lap")
	await _wait(0.75)
	_check(is_equal_approx(_cd_total("SK-WAR-01"), 1.5) and _cd("SK-WAR-01") > 1.0, "旋風斬 cooldown 1.5 s from the stop")
	_check(_events(in_front).size() == 1 and _events(in_back).size() == 1 and _events(outside).is_empty(), "旋風斬 hits all around within 108 px only")
	var amt := int((_events(in_front)[0] as Dictionary)["amount"]) if not _events(in_front).is_empty() else 0
	var expect := int(floor(atk * 1.8))
	_check(amt == expect or amt >= int(floor(expect * 1.5)), "旋風斬 deals 1.8x attack (%d vs %d)" % [amt, expect])

	# Ninja Q 雙重打擊: one target in 72 px, 2 strikes x 0.95, CD 1.25 s.
	await _setup_job("ninja", 1)
	var far := _dummy(_dir * 200.0)
	_check(not _cast("q", _dir * 200.0) and _cd("SK-NIN-01") == 0.0 and _events(far).is_empty(), "雙重打擊 with no target in 72 px is cancelled without cooldown")
	far.free()
	var n1 := _dummy(_dir * 50.0)
	var n2 := _dummy(_dir * 50.0 + _perp * 30.0)
	_check(_cast("q", _dir * 50.0), "SK-NIN-01 雙重打擊 casts")
	await _wait(0.5)
	_check(_events(n1).size() == 2 and _events(n2).is_empty(), "雙重打擊 strikes its one target twice (%d / %d)" % [_events(n1).size(), _events(n2).size()])
	_check(is_equal_approx(_cd_total("SK-NIN-01"), 1.25), "雙重打擊 cooldown 1.25 s")

	# Lancer Q 突刺: 130 x 44 line in front, 1.5x, CD 1.25 s.
	await _setup_job("lancer", 1)
	var l_near := _dummy(_dir * 40.0)
	var l_tip := _dummy(_dir * 125.0)
	var l_side := _dummy(_dir * 80.0 + _perp * 70.0)
	var l_back := _dummy(-_dir * 60.0)
	_check(_cast("q", _dir * 120.0), "SK-LAN-01 突刺 casts")
	await _wait(0.15) # the thrust lands 120 ms into the motion (DEC-347)
	_check(_events(l_near).size() == 1 and _events(l_tip).size() == 1 and _events(l_side).is_empty() and _events(l_back).is_empty(),
		"突刺 pierces every enemy on the 130 px line only (near %d, tip %d, side %d, back %d)" % [_events(l_near).size(), _events(l_tip).size(), _events(l_side).size(), _events(l_back).size()])
	_check(is_equal_approx(_cd_total("SK-LAN-01"), 1.25), "突刺 cooldown 1.25 s")

	# Mechanist Q 雙重射擊: 2 shots x 0.9 at a target in 300 px, CD 1 s.
	await _setup_job("mechanist", 1)
	var m_far := _dummy(_dir * 420.0)
	_check(not _cast("q", _dir * 420.0) and _cd("SK-MEC-01") == 0.0, "雙重射擊 with no target in 300 px is cancelled without cooldown")
	m_far.free()
	var m_t := _dummy(_dir * 220.0)
	_check(_cast("q", _dir * 220.0), "SK-MEC-01 雙重射擊 casts")
	_check(_events(m_t).is_empty(), "雙重射擊 shots travel before hitting")
	await _wait(0.7)
	_check(_events(m_t).size() == 2, "雙重射擊 lands 2 shots (%d)" % _events(m_t).size())
	_check(is_equal_approx(_cd_total("SK-MEC-01"), 1.0), "雙重射擊 cooldown 1 s")

	# Druid Q 治療術: heal self + party in 220 px by 1.0x attack, capped at max HP, CD 1.5 s.
	await _setup_job("druid", 1)
	var heal := _atk()
	player.hp = maxi(1, player.max_hp - heal - 20)
	var hp0: int = player.hp
	_check(_cast("q", Vector2.ZERO), "SK-DRU-02 治療術 casts without a target")
	_check(player.hp - hp0 == heal, "治療術 heals 1.0x attack (+%d, expected %d)" % [player.hp - hp0, heal])
	player.skill_caster.reset_all()
	await _frames(1)
	player.hp = player.max_hp - 3
	_cast("q", Vector2.ZERO)
	_check(player.hp == player.max_hp, "治療術 never overheals past max HP")
	_check(is_equal_approx(_cd_total("SK-DRU-02"), 1.5), "治療術 cooldown 1.5 s")

	# Mage Q 連鎖閃電: target in 280 px + one jump within 160 px, 1.8x, instant, CD 1.75 s.
	await _setup_job("mage", 1)
	var a := _dummy(_dir * 150.0)
	var b := _dummy(_dir * 150.0 + _perp * 110.0)
	var c := _dummy(_dir * 150.0 - _perp * 290.0)
	_check(_cast("q", _dir * 150.0), "SK-MAG-02 連鎖閃電 casts")
	_check(_events(a).size() == 1 and _events(b).size() == 1 and _events(c).is_empty(), "連鎖閃電 hits the target and jumps once, instantly (a %d, b %d, c %d)" % [_events(a).size(), _events(b).size(), _events(c).size()])
	_check(is_equal_approx(_cd_total("SK-MAG-02"), 1.75), "連鎖閃電 cooldown 1.75 s")

	# Q is gated like W/E/R.
	await _setup_job("warrior", 1)
	player.equipment_slots["weapon"] = {"id": "weapon_ninja_dagger", "slot": "weapon", "instance_id": "verify_wrong_weapon_q"}
	_check(not _cast("q", _dir * 60.0) and _last_msg().contains("專屬武器"), "a cross-job weapon blocks Q too")
	player.equipment_slots["weapon"] = null
	player.ui_modal_open = true
	_check(not _cast("q", _dir * 60.0), "an open UI blocks Q")
	player.ui_modal_open = false

# -------------------------------------------------------------------------------------------
# 0-tier basic-attack skills
# -------------------------------------------------------------------------------------------

## Waits until `d` records a hit (or `timeout` seconds pass).
func _wait_hit(d: Node, timeout: float) -> void:
	var per_tick := Engine.time_scale / float(Engine.physics_ticks_per_second)
	var n := int(ceil(timeout / per_tick))
	for i in range(n):
		if not _events(d).is_empty():
			return
		await physics_frame

func _basic_shot(target: Node2D) -> void:
	player.set("_action_cd", 0.0)
	player.selected_slot = 0
	player.call("_do_primary_action", target.global_position)

func _test_basic_attack_skills() -> void:
	# Druid 魔法彈: 280 px range (class spec alone would stop at 260 px), 1.0x.
	await _setup_job("druid", 1)
	var bskill: Dictionary = player.call("get_basic_attack_skill")
	_check(str(bskill.get("id", "")) == "SK-DRU-01", "druid basic attack is SK-DRU-01 魔法彈")
	# 16 px spawn offset + 22 px hit radius: the old 260 px class range ends at 298 px, 280 px at 318 px.
	var reach := _dummy(_dir * 308.0)
	_basic_shot(reach)
	var class_cd := float((root.get_node("ItemDB").call("get_class_spec", "druid") as Dictionary).get("atk_cd", -1.0))
	_check(is_equal_approx(float(player.get("_action_cd")), class_cd), "魔法彈 keeps the class attack interval (%.2f s)" % class_cd)
	await _wait_hit(reach, 1.2)
	_check(_events(reach).size() == 1, "魔法彈 reaches 280 px (+hit radius) per skill data")
	reach.free()
	# The bolt spawns 16 px ahead and hits within 22 px, so 280 px of travel ends ~318 px out.
	var beyond := _dummy(_dir * 345.0)
	_basic_shot(beyond)
	await _wait(1.0)
	_check(_events(beyond).is_empty(), "魔法彈 stops at its 280 px range")
	beyond.free()
	var plain := _dummy(_dir * 120.0)
	player.skill_executor.roll_override = 0.0
	_basic_shot(plain)
	await _wait_hit(plain, 1.0)
	_check(_events(plain).size() == 1 and not EnemyStatus.is_frozen(plain), "魔法彈 never freezes")
	player.skill_executor.roll_override = -1.0

	# Mage 冰霜彈: 10% freeze for 2 s, halved on bosses.
	await _setup_job("mage", 1)
	bskill = player.call("get_basic_attack_skill")
	_check(str(bskill.get("id", "")) == "SK-MAG-01", "mage basic attack is SK-MAG-01 冰霜彈")
	var t1 := _dummy(_dir * 150.0)
	player.skill_executor.roll_override = 0.05
	_basic_shot(t1)
	await _wait_hit(t1, 1.0)
	await _frames(1)
	var st1 := EnemyStatus.get_status(t1)
	var fl1 := float(st1.get("freeze_left")) if st1 != null else 0.0
	_check(_events(t1).size() == 1 and EnemyStatus.is_frozen(t1) and fl1 > 1.8 and fl1 <= 2.0, "冰霜彈 roll under 10%% freezes for 2 s (%.2f s left)" % fl1)
	t1.free()
	var t2 := _dummy(_dir * 150.0)
	player.skill_executor.roll_override = 0.10
	_basic_shot(t2)
	await _wait_hit(t2, 1.0)
	await _frames(1)
	_check(_events(t2).size() == 1 and not EnemyStatus.is_frozen(t2), "冰霜彈 roll at or above 10% does not freeze")
	t2.free()
	var boss := _dummy(_dir * 150.0)
	boss.add_to_group("bosses")
	player.skill_executor.roll_override = 0.0
	_basic_shot(boss)
	await _wait_hit(boss, 1.0)
	await _frames(1)
	var stb := EnemyStatus.get_status(boss)
	var flb := float(stb.get("freeze_left")) if stb != null else 0.0
	_check(flb > 0.8 and flb <= 1.0, "冰霜彈 freezes bosses for half as long (%.2f s left)" % flb)
	player.skill_executor.roll_override = -1.0
	boss.free()
	var trials := 0
	var frozen := 0
	var ex: RefCounted = player.skill_executor
	for i in range(400):
		var t := _dummy(_dir * 150.0 + _perp * float(i % 5))
		var r: Dictionary = ex.call("apply_basic_on_hit", bskill, t)
		trials += 1
		if bool(r.get("frozen", false)):
			frozen += 1
		t.free()
	_check(frozen > 15 and frozen < 70, "冰霜彈 freeze chance is about 10%% (%d / %d)" % [frozen, trials])

	# A job without a basic skill keeps its old attack.
	await _setup_job("warrior", 1)
	_check((player.call("get_basic_attack_skill") as Dictionary).is_empty(), "warrior has no basic-attack skill (melee attack unchanged)")

# -------------------------------------------------------------------------------------------
# Novice keeps the legacy Q
# -------------------------------------------------------------------------------------------

func _test_novice_legacy_q() -> void:
	await _setup_job("novice", 0)
	_check(not bool(player.call("uses_engine_q")), "novice has no engine Q")
	player.set("skill_cd", 0.0)
	player.hp = maxi(1, player.max_hp - 40)
	var hp0: int = player.hp
	_check(_cast("q", _dir * 60.0), "novice Q still casts the legacy 鼓舞衝刺")
	_check(float(player.get("skill_cd")) > 0.0 and player.hp > hp0, "鼓舞衝刺 starts its legacy cooldown and heals")
	_check(not _cast("q", _dir * 60.0), "legacy Q respects its cooldown")

# -------------------------------------------------------------------------------------------
# Real slime: root/freeze and summon EXP credit
# -------------------------------------------------------------------------------------------

func _test_slime_status_integration() -> void:
	await _setup_job("mage")
	var slime_script: GDScript = load("res://scripts/slime.gd")
	var slime := CharacterBody2D.new()
	slime.set_script(slime_script)
	slime.call("setup", "green", player.global_position + _dir * 150.0, world)
	(world.get("enemy_container") as Node).add_child(slime)
	await _frames(2)
	slime.set("hp", 1000000)
	slime.set("max_hp", 1000000)
	var free_slime := CharacterBody2D.new()
	free_slime.set_script(slime_script)
	free_slime.call("setup", "green", player.global_position - _dir * 150.0, world)
	(world.get("enemy_container") as Node).add_child(free_slime)
	await _frames(2)
	_cast("w", _dir * 150.0)
	var p0: Vector2 = slime.global_position
	var f0: Vector2 = free_slime.global_position
	await _wait(0.6)
	_check(slime.global_position.distance_to(p0) < 2.0, "a rooted slime cannot walk toward the player (moved %.2f px)" % slime.global_position.distance_to(p0))
	_check(free_slime.global_position.distance_to(f0) > 10.0, "control: a slime outside the vines keeps chasing (moved %.2f px)" % free_slime.global_position.distance_to(f0))
	EnemyStatus.get_or_create(free_slime).call("add_freeze", 1.0)
	var hp_before: int = player.hp
	free_slime.global_position = player.global_position + _dir * 10.0
	await _wait(0.5)
	_check(player.hp == hp_before, "a frozen slime does not attack the player in contact range")
	await _setup_job("mechanist")
	var s2 := CharacterBody2D.new()
	s2.set_script(slime_script)
	s2.call("setup", "green", player.global_position + _dir * 120.0, world)
	(world.get("enemy_container") as Node).add_child(s2)
	await _frames(2)
	var exp_before: int = player.exp
	var lvl_before: int = player.level
	_cast("e", _dir * 60.0)
	var bots: Array[Node] = player.skill_executor.get_summons("SK-MEC-03")
	if not bots.is_empty():
		s2.call("take_damage", 999999, Vector2.ZERO, false, bots[0])
	await _frames(2)
	_check(not is_instance_valid(s2) or s2.is_queued_for_deletion(), "a summon can kill a slime")
	_check(player.exp > exp_before or player.level > lvl_before, "the summon's kill credits EXP to its owner")

# -------------------------------------------------------------------------------------------
# Death / scene change
# -------------------------------------------------------------------------------------------

func _test_interrupts_and_scene_change() -> void:
	await _setup_job("lancer")
	var d := _dummy(_dir * 90.0)
	_cast("r", _dir * 90.0)
	await _wait(0.3)
	player.call("_apply_hp_loss", 999999, Vector2.ZERO, null)
	await _frames(2)
	_check(not bool(player.skill_executor.is_channeling()) and _cd("SK-LAN-04") > 0.0, "death stops 槍連擊 and starts its cooldown")
	player.call("_respawn_at_core")
	await _frames(2)
	d.free()

	await _setup_job("mechanist")
	_cast("e", _dir * 60.0)
	_check(player.skill_executor.count_live_summons("SK-MEC-03") == 2, "robots summoned before the scene change")
	game.call("switch_scene", "village_ninja")
	await _frames(3)
	_check(player.skill_executor.count_live_summons("SK-MEC-03") == 0 and is_equal_approx(_cd_total("SK-MEC-03"), 10.0), "scene change dismisses summons and starts their cooldown")
	game.call("switch_scene", "village_warrior")
	await _frames(3)
	_pick_open_direction()

	await _setup_job("warrior")
	_cast("q", _dir * 60.0)
	player.call("set_character", "warrior")
	_check(_cd("SK-WAR-02") == 0.0, "changing character / job clears engine cooldowns")

# -------------------------------------------------------------------------------------------
# HUD
# -------------------------------------------------------------------------------------------

func _test_hud() -> void:
	await _setup_job("warrior", 2)
	# process_frame fires before the HUD runs its own _process, so one frame is not enough.
	await process_frame
	await process_frame
	var ui: Dictionary = hud.get("_engine_slot_ui")
	_check(ui.has("w") and ui.has("e") and ui.has("r"), "HUD builds W/E/R skill slots")
	if not ui.has("w"):
		return
	var w_name := ((ui["w"] as Dictionary)["name"] as Label).text
	var e_status := ((ui["e"] as Dictionary)["status"] as Label).text
	_check(w_name == "旋風斬", "HUD W slot shows the warrior's W skill name (%s)" % w_name)
	_check(e_status.contains("60") and e_status.contains("解鎖"), "HUD E slot shows its Lv.60 unlock requirement (%s)" % e_status)
	_check(((ui["w"] as Dictionary)["icon"] as TextureRect).texture != null, "HUD W slot shows the imported skill icon")
	_cast("w", _dir * 60.0)
	_cast("w", _dir * 60.0)
	await _wait(0.95) # one lap and the recovery (0.18 + 0.48 + 0.22 = 0.88 s)
	await process_frame
	var w_status := ((ui["w"] as Dictionary)["status"] as Label).text
	_check(w_status.contains("冷卻"), "HUD W slot shows the running cooldown (%s)" % w_status)
	var btn := (ui["e"] as Dictionary)["btn"] as Button
	player.skill_caster.reset_all()
	btn.emit_signal("pressed")
	_check(_last_msg().contains("解鎖"), "clicking a locked HUD slot explains the unlock requirement")

	var q_name: Label = hud.get("_skill_name_lbl")
	var q_status: Label = hud.get("_skill_status_lbl")
	player.skill_caster.reset_all()
	await process_frame
	_check(q_name.text == "橫掃" and q_status.text.contains("就緒"), "HUD Q panel shows the engine Q skill (%s / %s)" % [q_name.text, q_status.text])
	_cast("q", _dir * 60.0)
	await process_frame
	await process_frame
	_check(q_status.text.contains("冷卻"), "HUD Q panel shows the engine Q cooldown (%s)" % q_status.text)
	var q_btn: Button = hud.get("_skill_btn")
	await _wait(0.86) # Q recovery (0.80 s)
	player.skill_caster.reset_all()
	await process_frame
	q_btn.emit_signal("pressed")
	_check(_cd("SK-WAR-02") > 0.0, "clicking the HUD Q panel casts the engine Q skill")
	# DEC-407: with 橫掃 switched off, Q does nothing (no legacy skill either) and the HUD says so.
	_check(shipped_sweep_off, "skills_config.json ships with SK-WAR-02 switched off")
	JobSystem._get_skills_config()["skills"]["SK-WAR-02"]["disabled"] = true
	player.skill_caster.reset_all()
	await _wait(0.86)
	var casts_before := _cast_signals.size()
	_check(not _cast("q", _dir * 60.0) and _cast_signals.size() == casts_before and _cd("SK-WAR-02") == 0.0 and player.skill_cd <= 0.0,
		"a switched-off Q casts nothing and starts no cooldown")
	_check(_last_msg().contains("改版中"), "a switched-off Q explains itself (%s)" % _last_msg())
	await process_frame
	await process_frame
	_check(q_name.text == "Q技能" and q_status.text.contains("改版中"), "HUD Q panel shows the empty slot (%s / %s)" % [q_name.text, q_status.text])
	_check(player.unlocked_skill_ids.has("SK-WAR-02"), "the saved unlock is kept while the skill is off")
	_check(_cast("w", _dir * 60.0), "W still casts while Q is off")
	JobSystem._get_skills_config()["skills"]["SK-WAR-02"]["disabled"] = false
	await _wait(0.95)
	await _setup_job("novice", 0)
	await process_frame
	await process_frame
	_check(q_name.text == "鼓舞衝刺", "HUD Q panel falls back to the legacy skill for a novice (%s)" % q_name.text)
