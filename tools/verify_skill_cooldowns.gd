extends SceneTree

## SK-CD-HALF-02 (DEC-370): the cooldown of every one of the 26 job skills.
## - Config: cooldown_sec and cooldown_trigger of all 26 skills match one fixed table. The 16
##   lancer / mechanist / druid / mage skills are exactly half their cbef52bc value (槍連擊 6 -> 3),
##   the 8 warrior / ninja skills keep their master value, 魔法彈 / 冰霜彈 stay 0. No global
##   cooldown multiplier exists (it would halve warrior / ninja a second time).
## - Caster rules: every skill through a fresh SkillCaster with its own start rule (on_cast,
##   on_release, on_all_summons_dead) starts at the table value, exactly once, and ends on time.
## - Live game: slot state / HUD tooltip / summon-gone message show the new values, each of the 16
##   changed skills is blocked until its new cooldown ends and can be cast again right after.
## - Overlap (Q5): two 龍捲風 and two 蔓藤地獄 now live at once; both deal their full ticks, death
##   stops both tornadoes, and every effect is cleared afterwards. 三重攻擊 recast back to back.

const JobSystem = preload("res://scripts/core/job_system.gd")
const SkillData = preload("res://scripts/skills/skill_data.gd")
const SkillCasterScript = preload("res://scripts/skills/skill_caster.gd")
const EnemyStatus = preload("res://scripts/skills/enemy_skill_status.gd")
const Saves = preload("res://scripts/save_manager.gd")

## [cooldown_sec, cooldown_trigger, value at cbef52bc]
const TABLE := {
	"SK-WAR-01": [1.5, "on_release", 3.0],
	"SK-WAR-02": [1.5, "on_cast", 5.0],
	"SK-WAR-03": [3.5, "on_cast", 7.0],
	"SK-WAR-04": [6.0, "on_cast", 12.0],
	"SK-NIN-01": [1.25, "on_cast", 2.5],
	"SK-NIN-02": [7.5, "on_cast", 15.0],
	"SK-NIN-03": [2.5, "on_cast", 5.0],
	"SK-NIN-04": [4.5, "on_cast", 9.0],
	"SK-LAN-01": [1.25, "on_cast", 2.5],
	"SK-LAN-02": [4.0, "on_cast", 8.0],
	"SK-LAN-03": [5.5, "on_cast", 11.0],
	"SK-LAN-04": [3.0, "on_release", 6.0],
	"SK-MEC-01": [1.0, "on_cast", 2.0],
	"SK-MEC-02": [1.0, "on_cast", 2.0],
	"SK-MEC-03": [10.0, "on_all_summons_dead", 20.0],
	"SK-MEC-04": [15.0, "on_cast", 30.0],
	"SK-DRU-01": [0.0, "on_cast", 0.0],
	"SK-DRU-02": [1.5, "on_cast", 3.0],
	"SK-DRU-03": [10.0, "on_cast", 20.0],
	"SK-DRU-04": [10.0, "on_all_summons_dead", 20.0],
	"SK-DRU-05": [2.5, "on_cast", 5.0],
	"SK-MAG-01": [0.0, "on_cast", 0.0],
	"SK-MAG-02": [1.75, "on_cast", 3.5],
	"SK-MAG-03": [6.0, "on_cast", 12.0],
	"SK-MAG-04": [5.0, "on_cast", 10.0],
	"SK-MAG-05": [2.5, "on_cast", 5.0],
}
## The 16 skills halved by this task (the rest keep their master value).
const CHANGED: Array[String] = ["SK-LAN-01", "SK-LAN-02", "SK-LAN-03", "SK-LAN-04", "SK-MEC-01", "SK-MEC-02",
	"SK-MEC-03", "SK-MEC-04", "SK-DRU-02", "SK-DRU-03", "SK-DRU-04", "SK-DRU-05", "SK-MAG-02", "SK-MAG-03",
	"SK-MAG-04", "SK-MAG-05"]
const CAST_LOCK_SEC := 0.3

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
var _dir: Vector2 = Vector2.RIGHT
var _perp: Vector2 = Vector2.DOWN
var _checks := 0
var _failures := 0

func _initialize() -> void:
	_run.call_deferred()
	create_timer(300.0).timeout.connect(func():
		printerr("[FAIL] verify_skill_cooldowns timed out")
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
	var stamp := Time.get_ticks_usec()
	Saves.save_path = "user://verify_skill_cooldowns_%d.json" % stamp
	Saves.account_path = "user://verify_skill_cooldowns_account_%d.json" % stamp
	Saves.delete_save()
	Saves.delete_account_save()
	dummy_script = GDScript.new()
	dummy_script.source_code = DUMMY_SRC
	dummy_script.reload()

	_test_config()
	_test_every_skill()
	_test_cast_lock()
	await _open_game()
	await _test_slot_state_and_hud()
	await _test_summon_messages()
	await _test_live_recast()
	await _test_tornado_overlap()
	await _test_vine_overlap()
	await _test_tri_element_back_to_back()

	_cleanup()
	print("VERIFY_SKILL_COOLDOWNS %d checks, %d failures" % [_checks, _failures])
	quit(0 if _failures == 0 else 1)

# -------------------------------------------------------------------------------------------
# Config and caster rules
# -------------------------------------------------------------------------------------------

func _test_config() -> void:
	var gc: Node = root.get_node("GameConfig")
	_check(not bool(gc.call("is_using_fallback", "skills")), "skills_config.json validates (no fallback)")
	var all := SkillData.get_all_skills()
	_check(all.size() == 26 and TABLE.size() == 26, "26 skills configured and tabled (%d)" % all.size())
	var bad: Array = []
	var trig_bad: Array = []
	for sid: String in TABLE.keys():
		var sk := SkillData.get_skill(sid)
		var want: Array = TABLE[sid]
		if sk.is_empty() or not is_equal_approx(float(sk.get("cooldown_sec", -1.0)), float(want[0])):
			bad.append("%s=%s (want %s)" % [sid, str(sk.get("cooldown_sec")), str(want[0])])
		if str(sk.get("cooldown_trigger", "on_cast")) != str(want[1]):
			trig_bad.append("%s=%s" % [sid, str(sk.get("cooldown_trigger"))])
	_check(bad.is_empty(), "the 26 cooldown_sec match the table (bad: %s)" % str(bad))
	_check(trig_bad.is_empty(), "cooldown_trigger unchanged: 2 on_release, 2 on_all_summons_dead, 22 on_cast (bad: %s)" % str(trig_bad))
	var half_bad: Array = []
	for sid: String in CHANGED:
		if not is_equal_approx(float(SkillData.get_skill(sid).get("cooldown_sec", -1.0)), float(TABLE[sid][2]) * 0.5):
			half_bad.append(sid)
	_check(CHANGED.size() == 16 and half_bad.is_empty(), "the 16 lancer / mechanist / druid / mage skills are half their cbef52bc value (bad: %s)" % str(half_bad))
	var kept := 0
	for sid: String in TABLE.keys():
		if sid.begins_with("SK-WAR") or sid.begins_with("SK-NIN"):
			kept += 1 if not CHANGED.has(sid) else 0
	_check(kept == 8, "warrior / ninja keep their 8 master values (1.5/1.5/3.5/6, 1.25/7.5/2.5/4.5)")
	_check(float(SkillData.get_skill("SK-DRU-01").get("cooldown_sec", -1.0)) == 0.0 and float(SkillData.get_skill("SK-MAG-01").get("cooldown_sec", -1.0)) == 0.0,
		"魔法彈 / 冰霜彈 stay at 0")
	var rt := SkillData.get_runtime()
	_check(not rt.has("skill_cooldown_mult") and not rt.has("cooldown_mult"), "no global cooldown multiplier in runtime (would halve warrior / ninja twice)")
	_check(is_equal_approx(float(rt.get("cast_lock_sec", -1.0)), CAST_LOCK_SEC), "cast_lock_sec stays 0.3 s (not a cooldown, not halved)")

## Each skill through a fresh caster with its own start rule: live total = table value, it starts
## exactly once and ends on time; 0 stays ready.
func _test_every_skill() -> void:
	var wrong: Array = []
	var rule_wrong: Array = []
	for sid: String in TABLE.keys():
		var sk := SkillData.get_skill(sid)
		var c: SkillCasterScript = SkillCasterScript.new()
		var trig := str(TABLE[sid][1])
		var expect := float(TABLE[sid][0])
		c.commit_cast(sk)
		match trig:
			"on_cast":
				if c.is_pending(sid):
					rule_wrong.append(sid + " pending")
			"on_release":
				if not c.is_pending(sid) or c.get_cooldown_remaining(sid) != 0.0 or c.get_state(sid) == "cooldown":
					rule_wrong.append(sid + " started before release")
				c.tick(1.0)
				if c.get_cooldown_remaining(sid) != 0.0 or c.resolve_pending(sk, "summons"):
					rule_wrong.append(sid + " wrong trigger resolved")
				if not c.resolve_pending(sk, "release") or c.resolve_pending(sk, "release"):
					rule_wrong.append(sid + " release not exactly once")
			"on_all_summons_dead":
				if c.get_state(sid) != "summon_active" or c.get_cooldown_remaining(sid) != 0.0:
					rule_wrong.append(sid + " started while summons live")
				c.tick(5.0)
				if c.get_cooldown_remaining(sid) != 0.0 or c.resolve_pending(sk, "release"):
					rule_wrong.append(sid + " wrong trigger resolved")
				if not c.resolve_pending(sk, "summons") or c.resolve_pending(sk, "summons"):
					rule_wrong.append(sid + " summons not exactly once")
		var total := float(c.get_cooldown_total(sid))
		var remaining := float(c.get_cooldown_remaining(sid))
		if not is_equal_approx(total, expect) or not is_equal_approx(remaining, expect):
			wrong.append("%s %.2f/%.2f (want %.2f)" % [sid, remaining, total, expect])
		if expect == 0.0 and c.get_state(sid) != "ready":
			wrong.append(sid + " not ready")
		if expect > 0.0:
			c.tick(expect - 0.05)
			if c.get_state(sid) != "cooldown":
				wrong.append(sid + " ended early")
			c.tick(0.06)
			if c.get_state(sid) != "ready":
				wrong.append(sid + " ran past its cooldown")
	_check(wrong.is_empty(), "26 skills: caster cooldown = table value and ends on time, 魔法彈 / 冰霜彈 stay 0 (bad: %s)" % str(wrong))
	_check(rule_wrong.is_empty(), "on_cast / on_release / on_all_summons_dead start exactly once, as before (bad: %s)" % str(rule_wrong))
	# Charge refund: an interrupted 霸王槍 never starts its (now 4 s) cooldown.
	var c2: SkillCasterScript = SkillCasterScript.new()
	c2.begin_busy("SK-LAN-02", "charging")
	c2.cancel_charge(SkillData.get_skill("SK-LAN-02"))
	_check(c2.get_cooldown_remaining("SK-LAN-02") == 0.0 and c2.get_state("SK-LAN-02") == "ready", "interrupted 霸王槍 charge is refunded (no cooldown)")

func _test_cast_lock() -> void:
	var c: SkillCasterScript = SkillCasterScript.new()
	var bolt := SkillData.get_skill("SK-DRU-01")
	var ctx := {"job_id": "druid", "job_tier": 4, "unlocked_skill_ids": JobSystem.expected_unlocked_skills("druid", 4), "dead": false,
		"input_locked": false, "weapon_ok": true, "live_summons": 0}
	c.commit_cast(bolt)
	c.tick(0.29)
	_check(str(c.check_cast(bolt, ctx)["reason"]) == "cast_lock", "the shared cast lock still blocks at 0.29 s")
	c.tick(0.02)
	_check(bool(c.check_cast(bolt, ctx)["ok"]), "cast lock ends after 0.3 s; 魔法彈 has no cooldown")

# -------------------------------------------------------------------------------------------
# Live game helpers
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
	_pick_open_direction()

func _frames(n: int) -> void:
	for i in range(n):
		await physics_frame

## Waits `sec` of simulated time (Engine.time_scale aware).
func _wait(sec: float) -> void:
	var per_tick := Engine.time_scale / float(Engine.physics_ticks_per_second)
	await _frames(int(ceil(sec / per_tick)) + 1)

## A new time scale only applies from the next main-loop turn (physics steps still owed by a slow
## turn run at the old one), so wait for that before counting simulated time.
func _speed(scale: float) -> void:
	Engine.time_scale = scale
	await process_frame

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

func _fx_container() -> Node:
	return world.get("projectile_container")

func _clear_field() -> void:
	for e in get_nodes_in_group("enemies"):
		e.free()
	for c in _fx_container().get_children():
		c.free()
	_messages.clear()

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

func _damage(d: Node) -> int:
	var total := 0
	for ev: Dictionary in _events(d):
		total += int(ev["amount"])
	return total

func _cast(slot: String, aim_offset: Vector2) -> bool:
	player.skill_aim_override = player.global_position + aim_offset
	return bool(player.call("try_use_skill_slot", slot))

func _state(sid: String) -> String:
	return str(player.skill_caster.get_state(sid))

func _cd(sid: String) -> float:
	return float(player.skill_caster.get_cooldown_remaining(sid))

func _cd_total(sid: String) -> float:
	return float(player.skill_caster.get_cooldown_total(sid))

func _job_of(sid: String) -> String:
	return {"WAR": "warrior", "NIN": "ninja", "LAN": "lancer", "MEC": "mechanist", "DRU": "druid", "MAG": "mage"}[sid.substr(3, 3)]

## The Q/W/E/R slot the skill sits on for the current job ("" when none).
func _slot_of(sid: String) -> String:
	for slot: String in ["q", "w", "e", "r"]:
		if str((player.call("get_engine_slot_state", slot) as Dictionary).get("skill_id", "")) == sid:
			return slot
	return ""

## "normal / crit" amounts per hit; crits are random, so totals are compared through these.
func _hit_amounts(events: Array) -> Dictionary:
	var out := {"normal": {}, "crit": {}}
	for ev: Dictionary in events:
		(out["crit" if bool(ev["crit"]) else "normal"] as Dictionary)[int(ev["amount"])] = true
	return out

func _live_tornadoes() -> int:
	var n := 0
	for t: Variant in player.skill_executor.get("_tornadoes"):
		if is_instance_valid((t as Array)[0]):
			n += 1
	return n

func _effects_left() -> int:
	var n := 0
	for c in _fx_container().get_children():
		if not c.is_queued_for_deletion():
			n += 1
	return n

func _dots(target: Node, sid: String) -> int:
	var st: Node = EnemyStatus.get_status(target)
	if st == null:
		return 0
	var n := 0
	for d: Dictionary in st.get("dots"):
		if str(d.get("skill_id", "")) == sid and int(d.get("ticks_left", 0)) > 0:
			n += 1
	return n

# -------------------------------------------------------------------------------------------
# Slot state, HUD tooltip, summon message
# -------------------------------------------------------------------------------------------

func _test_slot_state_and_hud() -> void:
	var bad: Array = []
	for job: String in JobSystem.ADVANCED_JOBS:
		await _setup_job(job)
		for slot: String in ["Q", "W", "E", "R"]:
			var st: Dictionary = player.call("get_engine_slot_state", slot)
			var sid := str(st.get("skill_id", ""))
			if not TABLE.has(sid) or not is_equal_approx(float(st.get("cooldown_sec", -1.0)), float(TABLE[sid][0])):
				bad.append("%s %s=%s" % [job, slot, str(st.get("cooldown_sec"))])
	_check(bad.is_empty(), "6 jobs x Q/W/E/R slot state reports the table cooldown to the HUD (bad: %s)" % str(bad))
	var tips := {"lancer": "冷卻 1.25 秒", "mechanist": "冷卻 1 秒", "druid": "冷卻 1.5 秒", "mage": "冷卻 1.75 秒", "ninja": "冷卻 1.25 秒", "warrior": "冷卻 1.5 秒"}
	for job: String in tips.keys():
		await _setup_job(job)
		await process_frame
		await process_frame
		var tip := (hud.get("_skill_btn") as Button).tooltip_text
		_check(tip.contains(str(tips[job])), "HUD Q tooltip of %s reads「%s」(%s)" % [job, tips[job], tip.replace("\n", " / ")])
	await _setup_job("lancer")
	var d := _dummy(_dir * 100.0)
	_cast("e", _dir * 100.0)
	await process_frame
	await process_frame
	var ui: Dictionary = hud.get("_engine_slot_ui")
	var e_status := ((ui["e"] as Dictionary)["status"] as Label).text if ui.has("e") else ""
	_check(e_status.contains("冷卻") and (e_status.contains("5.5") or e_status.contains("5.4")), "HUD E slot counts down from 5.5 s after 龍捲風 (%s)" % e_status)
	d.free()

## The summon-gone message shows one decimal (Q4) and the cooldown starts at 10 s, once.
func _test_summon_messages() -> void:
	for pair: Array in [["druid", "SK-DRU-04", "天使長"], ["mechanist", "SK-MEC-03", "小型機器人"]]:
		await _setup_job(str(pair[0]))
		_check(_cast("e", _dir * 60.0), "%s %s summons" % [pair[0], pair[2]])
		var sid := str(pair[1])
		for s: Node in player.skill_executor.get_summons(sid):
			if s.has_method("die"):
				s.call("die")
			else:
				s.call("take_damage", 99999999, Vector2.ZERO, null)
		await _frames(3)
		var msg := _messages[-1] if not _messages.is_empty() else ""
		_check(msg.contains("【%s】的召喚物全數離場，開始冷卻 10.0 秒" % pair[2]), "summon-gone message says 10.0 s (%s)" % msg)
		_check(is_equal_approx(_cd_total(sid), 10.0) and _cd(sid) > 9.9, "%s cooldown starts at 10 s when the last summon is gone" % pair[2])
		await _wait(0.5)
		_check(_cd(sid) < 9.6, "%s cooldown is started only once" % pair[2])

# -------------------------------------------------------------------------------------------
# Live: each changed skill is blocked until its new cooldown ends, then casts again
# -------------------------------------------------------------------------------------------

func _test_live_recast() -> void:
	var bad: Array = []
	for sid: String in CHANGED:
		var res := await _live_one(sid)
		if not res.is_empty():
			bad.append(res)
	_check(bad.is_empty(), "16 changed skills: live total = new value, still blocked just before it ends, cast again right after (bad: %s)" % str(bad))

## "" when the skill behaved; otherwise what went wrong.
func _live_one(sid: String) -> String:
	var expect := float(TABLE[sid][0])
	await _setup_job(_job_of(sid))
	var slot := _slot_of(sid)
	if slot.is_empty():
		return sid + " is on no slot"
	var aim := _dir * 100.0
	_dummy(aim)
	if not _cast(slot, aim):
		return sid + " did not cast (%s)" % (_messages[-1] if not _messages.is_empty() else "")
	match sid:
		"SK-LAN-04":
			await _wait(0.4)
			if _cd(sid) != 0.0:
				return sid + " cooled down while channeling"
			player.call("try_use_skill_slot", "r")
			await _frames(2)
		"SK-MEC-03", "SK-DRU-04":
			if _cd(sid) != 0.0:
				return sid + " cooled down with summons alive"
			for s: Node in player.skill_executor.get_summons(sid):
				if s.has_method("die"):
					s.call("die")
				else:
					s.call("take_damage", 99999999, Vector2.ZERO, null)
			await _frames(2)
	# 霸王槍 charges 1 s before it fires and starts its cooldown.
	var waited := 0.0
	while _state(sid) != "cooldown" and waited < 2.0:
		await _frames(1)
		waited += 1.0 / float(Engine.physics_ticks_per_second)
	if _state(sid) != "cooldown":
		return sid + " never cooled down (%s)" % _state(sid)
	var total := _cd_total(sid)
	if not is_equal_approx(total, expect):
		return "%s total %.2f (want %.2f)" % [sid, total, expect]
	var left := _cd(sid)
	await _speed(4.0)
	await _wait(maxf(0.0, left - 0.25))
	await _speed(1.0)
	if _state(sid) != "cooldown" or _cast(slot, aim):
		return "%s ready too early (%.2f left)" % [sid, _cd(sid)]
	await _wait(0.4)
	# Effects of the first cast may still be running (tornado, vine); only the cooldown matters here.
	if _state(sid) != "ready":
		return "%s still %s after %.2f s" % [sid, _state(sid), expect]
	if not _cast(slot, aim):
		return "%s not castable after its cooldown (%s)" % [sid, _messages[-1] if not _messages.is_empty() else ""]
	if sid == "SK-LAN-04":
		player.call("try_use_skill_slot", "r")
		await _frames(2)
	return ""

# -------------------------------------------------------------------------------------------
# Overlap (Q5): two tornadoes / two vine fields at once
# -------------------------------------------------------------------------------------------

func _test_tornado_overlap() -> void:
	# Reference: one tornado alone.
	await _setup_job("lancer")
	var solo := _dummy(_dir * 80.0)
	await _speed(4.0)
	_cast("e", _dir * 80.0)
	await _wait(10.8)
	await _speed(1.0)
	var solo_hits := _events(solo).size()
	var solo_dmg := _damage(solo)
	var solo_amounts := _hit_amounts(_events(solo))

	await _setup_job("lancer")
	var base_fx := _effects_left()
	var d := _dummy(_dir * 80.0)
	await _speed(4.0)
	_check(_cast("e", _dir * 80.0), "龍捲風 #1 casts")
	await _wait(5.6)
	_check(_cast("e", _dir * 80.0), "龍捲風 #2 casts 5.5 s later, while #1 still turns")
	await _wait(0.3)
	_check(_live_tornadoes() == 2, "two tornadoes are up at once (%d)" % _live_tornadoes())
	await _wait(10.8)
	await _speed(1.0)
	var hits := _events(d).size()
	var dmg := _damage(d)
	_check(solo_hits == 20 and hits == 40, "each tornado ticks its own 20 times, no lost or double tick (alone %d, two %d)" % [solo_hits, hits])
	var amounts := _hit_amounts(_events(d))
	var normal: Array = (amounts["normal"] as Dictionary).keys()
	_check(normal.size() == 1 and normal == (solo_amounts["normal"] as Dictionary).keys() and (amounts["crit"] as Dictionary).size() <= 1,
		"every tick of two tornadoes deals the same as a single one's, so 40 ticks = twice the damage apart from random crits (alone %s, two %s)" % [str(solo_amounts), str(amounts)])
	print("VERIFY_SKILL_COOLDOWNS overlap 龍捲風 one=%d dmg (%d ticks) two=%d dmg (%d ticks)" % [solo_dmg, solo_hits, dmg, hits])
	_check(_live_tornadoes() == 0, "both tornadoes are gone after their 10 s")
	await _wait(0.6)
	_check(_effects_left() <= base_fx, "no tornado effect or art is left (%d left, %d before)" % [_effects_left(), base_fx])

	# Death with two tornadoes up stops both at once.
	await _setup_job("lancer")
	d = _dummy(_dir * 80.0)
	await _speed(4.0)
	_cast("e", _dir * 80.0)
	await _wait(5.6)
	_cast("e", _dir * 80.0)
	await _wait(0.6)
	await _speed(1.0)
	_check(_live_tornadoes() == 2, "two tornadoes up before the death")
	player.call("_apply_hp_loss", 999999, Vector2.ZERO, null)
	await _frames(2)
	var at_death := _events(d).size()
	_check(_live_tornadoes() == 0, "death ends both tornadoes")
	await _wait(1.2)
	_check(_events(d).size() == at_death, "no tornado tick after the death (%d -> %d)" % [at_death, _events(d).size()])
	player.call("_respawn_at_core")
	await _frames(2)

func _test_vine_overlap() -> void:
	await _setup_job("mage")
	var atk := int((player.call("get_combat_stats") as Dictionary).get("attack", 1))
	var base_fx := _effects_left()
	var d := _dummy(_dir * 150.0)
	_check(_cast("w", _dir * 150.0), "蔓藤地獄 #1 casts")
	await _speed(4.0)
	await _wait(6.1)
	await _speed(1.0)
	var first_ticks := _events(d).size()
	_check(_cast("w", _dir * 150.0), "蔓藤地獄 #2 casts 6 s later, while #1 still holds")
	_check(_dots(d, "SK-MAG-03") == 2 and EnemyStatus.is_rooted(d), "two vine DoTs run on the target and it stays rooted (%d)" % _dots(d, "SK-MAG-03"))
	var st: Node = EnemyStatus.get_status(d)
	_check(st != null and float(st.get("root_left")) > 9.5, "the root is held to the later field's 10 s, not added up (%.2f)" % (float(st.get("root_left")) if st != null else -1.0))
	await _speed(4.0)
	await _wait(5.0)
	await _speed(1.0)
	_check(EnemyStatus.is_rooted(d), "still rooted 11 s after #1 (held by #2)")
	await _speed(4.0)
	await _wait(5.6)
	await _speed(1.0)
	var ticks := _events(d).size()
	var tick_amt := maxi(1, int(floor(atk * 0.5)))
	var all_same := true
	for ev: Dictionary in _events(d):
		if int(ev["amount"]) != tick_amt:
			all_same = false
	_check(ticks == 20 and all_same, "two fields deal 10 + 10 ticks of 0.5x attack (%d ticks, %d each, before #2: %d)" % [ticks, tick_amt, first_ticks])
	print("VERIFY_SKILL_COOLDOWNS overlap 蔓藤地獄 one=%d dmg (10 ticks) two=%d dmg (%d ticks)" % [tick_amt * 10, _damage(d), ticks])
	_check(not EnemyStatus.is_rooted(d) and _dots(d, "SK-MAG-03") == 0, "root and DoTs end after the later field")
	await _wait(0.6)
	_check(_effects_left() <= base_fx, "no vine zone or art is left (%d left, %d before)" % [_effects_left(), base_fx])

func _test_tri_element_back_to_back() -> void:
	await _setup_job("mage")
	var d := _dummy(_dir * 150.0)
	_check(_cast("e", _dir * 150.0), "三重攻擊 #1 casts")
	await _speed(4.0)
	await _wait(5.1)
	await _speed(1.0)
	_check(_cast("e", _dir * 150.0), "三重攻擊 #2 casts 5 s later")
	await _speed(4.0)
	await _wait(5.4)
	await _speed(1.0)
	_check(_events(d).size() == 26, "two casts: 2 x (3 strikes + 5 burn + 5 poison) = 26 events (%d)" % _events(d).size())
	_check(_dots(d, "SK-MAG-04") == 0 and not EnemyStatus.is_frozen(d), "DoTs and freeze end after the second cast")
