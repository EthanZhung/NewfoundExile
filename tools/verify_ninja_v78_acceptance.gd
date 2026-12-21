extends SceneTree

## v78 acceptance items not covered by verify_ninja_skills: the numbers of the spec's quick
## reference table, the reduced-effects mode and a low frame rate leaving damage, drain and timing
## untouched, and each landed ninja blow drawing its approved hit art instead of the generic spark.

const JobSystem = preload("res://scripts/core/job_system.gd")
const Saves = preload("res://scripts/save_manager.gd")
const SkillData = preload("res://scripts/skills/skill_data.gd")
const HitSpark = preload("res://scripts/combat/hit_spark.gd")
const EquipmentInstance = preload("res://scripts/equipment/equipment_instance.gd")
const DUMMY_SRC := """extends CharacterBody2D
var max_hp := 1000000
var hp: int = 1000000
var hits: Array[int] = []
var _sprite := Sprite2D.new()
func _ready() -> void:
	add_to_group("enemies")
	add_child(_sprite)
	collision_layer = 0
	collision_mask = 0
func get_combat_stats(_lv: int = -1) -> Dictionary:
	return {"level": 1, "defense": 0, "evasion": 0, "crit_resist": 0.0, "hp": hp, "max_hp": max_hp}
func take_damage(amount: int, _kb: Vector2, crit: bool = false, _attacker: Node = null) -> void:
	hits.append(amount)
	hp = maxi(0, hp - amount)
	preload("res://scripts/combat/hit_feedback.gd").show_hit(self, _sprite, get_tree().get_first_node_in_group("world"), amount, crit, true)
"""

var game: Node2D
var world: Node2D
var player: CharacterBody2D
var dummy_script: GDScript
var _checks := 0
var _failures := 0

func _initialize() -> void:
	_run.call_deferred()
	create_timer(90.0).timeout.connect(func() -> void:
		printerr("[FAIL] verify_ninja_v78_acceptance timed out")
		quit(1))

func _check(ok: bool, context: String) -> void:
	_checks += 1
	if ok:
		print("  ok  %s" % context)
	else:
		_failures += 1
		printerr("[FAIL] %s" % context)

func _run() -> void:
	await process_frame
	var stamp := Time.get_ticks_usec()
	Saves.save_path = "user://verify_ninja_v78_%d.json" % stamp
	Saves.account_path = "user://verify_ninja_v78_account_%d.json" % stamp
	dummy_script = GDScript.new()
	dummy_script.source_code = DUMMY_SRC
	dummy_script.reload()
	game = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	root.add_child(game)
	world = game.get_node("World")
	player = game.get_node("Player")
	for i in 3:
		await physics_frame
	(game.get("_respawn_timer") as Timer).stop()
	game.call("switch_scene", "village_warrior")
	for i in 3:
		await physics_frame
	player.set_physics_process(false)
	for bot in get_nodes_in_group("bots"):
		(bot as Node).set_physics_process(false)
	if not world.is_in_group("world"):
		world.add_to_group("world")
	_test_quick_reference()
	_test_reduced_effects_and_frame_rate()
	_test_hit_art()
	game.free()
	Saves.delete_save()
	Saves.delete_account_save()
	print("VERIFY_NINJA_V78_ACCEPTANCE %d checks, %d failures" % [_checks, _failures])
	quit(0 if _failures == 0 else 1)

func _setup() -> void:
	for e in get_nodes_in_group("enemies"):
		e.free()
	for c in (world.get("props_container") as Node).get_children():
		c.free()
	player.ui_modal_open = false
	player.call("set_character", "ninja", "male")
	player.skill_executor.reset()
	player.skill_executor.ninja_log.clear()
	player.level = 100
	player.job_tier = 4
	player.unlocked_skill_ids = JobSystem.expected_unlocked_skills("ninja", 4)
	player.call("recalculate_stats")
	player.computed_stats.merge({"crit_rate": 0.0, "lifesteal": 0.05, "attack": 1000}, true)
	player.hp = 1
	player.call("teleport_to", world.call("get_spawn_world_pos"))

func _dummy(offset: Vector2) -> Node2D:
	var d := CharacterBody2D.new()
	d.set_script(dummy_script)
	(world.get("enemy_container") as Node).add_child(d)
	d.global_position = player.global_position + offset
	return d

func _test_quick_reference() -> void:
	var q := SkillData.get_skill("SK-NIN-01")
	var w := SkillData.get_skill("SK-NIN-02")
	var e := SkillData.get_skill("SK-NIN-03")
	var r := SkillData.get_skill("SK-NIN-04")
	var basic: Dictionary = SkillData.get_runtime()["ninja_basic"]
	_check(basic.ratios == [0.3, 0.3, 0.4] and basic.hit_times_sec == [0.22, 0.46, 0.7], "basic: 30/30/40 % at 220/460/700 ms")
	_check(is_equal_approx(SkillData.rt_float("shadow.hit_delay_sec", 0.0), 0.1) and is_equal_approx(SkillData.rt_float("shadow.lifesteal_cap", 0.0), 0.01), "W echo 100 ms later, drain capped at 1 %")
	_check(is_equal_approx(q.range_px, 72.0) and is_equal_approx(q.cooldown_sec, 1.25) and is_equal_approx(q.damage_mult, 0.95) and q.mechanics.hit_times_sec == [0.09, 0.33] and is_equal_approx(q.mechanics.echo_delay_sec, 0.12), "Q: 72 px, 1.25 s, 95 % at 90/330 ms, echoes 120 ms later")
	_check(is_equal_approx(w.duration_sec, 300.0) and is_equal_approx(w.cooldown_sec, 7.5) and is_equal_approx(w.mechanics.shadow_damage_ratio, 0.5), "W: 300 s, 7.5 s, 50 %")
	_check(is_equal_approx(e.range_px, 220.0) and is_equal_approx(e.radius_px * 2.0, 88.0) and is_equal_approx(e.cooldown_sec, 2.5) and is_equal_approx(e.damage_mult, 1.8) and is_equal_approx(e.mechanics.sheathe_sec, 0.12), "E: 220 px, 88 px wide, 2.5 s, 180 %, 120 ms sheathe")
	var times: Array = r.mechanics.hit_times_sec
	var approved := [220, 310, 380, 470, 530, 620, 690, 780, 840, 930, 1160]
	var same := times.size() == approved.size()
	for i in mini(times.size(), approved.size()):
		same = same and roundi(float(times[i]) * 1000.0) == approved[i]
	_check(same, "R: hits at approved.r.hitTimesMs")
	_check(is_equal_approx(r.range_px, 240.0) and is_equal_approx(r.mechanics.transfer_radius_px, 180.0) and is_equal_approx(r.cooldown_sec, 4.5), "R: 240 px lock, 180 px transfer, 4.5 s")
	_check(int(r.hits) == 11 and is_equal_approx(r.damage_mult, 0.12) and is_equal_approx(r.mechanics.finisher_mult, 1.4) and bool(r.mechanics.finisher_crit), "R: 12 % x 10 + 140 % sure crit = 260 %")
	_check(is_equal_approx(r.mechanics.recover_sec, 1.26) and is_equal_approx(r.mechanics.brace_sec, 0.1), "R: lands at 1.16 s, released at 1.26 s")

## Same cast, three ways: normal at 60 FPS, reduced effects, and 15 FPS. Damage, drain and the
## moment of every blow must not change.
func _test_reduced_effects_and_frame_rate() -> void:
	var runs := {}
	for mode: String in ["normal", "reduced", "15fps"]:
		_setup()
		EquipmentInstance.reduced_ancient_vfx = mode == "reduced"
		var d := _dummy(Vector2(40, 0))
		player.skill_executor.shadow_left = 30.0
		var step := 1.0 / (15.0 if mode == "15fps" else 60.0)
		var log: Array = []
		player.skill_executor.begin_ninja_basic(Vector2.RIGHT, 62.0, 0.15, 1.0)
		var t := 0.0
		while t < 1.2:
			player.skill_executor.physics_tick(step, false)
			t += step
		for event: Dictionary in player.skill_executor.ninja_log:
			log.append([event.index, event.echo, snappedf(event.t, 0.001), event.damage, event.heal])
		runs[mode] = {"log": log, "hits": d.hits.duplicate(), "hp": player.hp}
		EquipmentInstance.reduced_ancient_vfx = false
	_check(runs.normal.hits.size() == 6, "basic + W: six blows land (%s)" % str(runs.normal.hits))
	_check(str(runs.normal.hits) == str([300, 150, 300, 150, 400, 200]), "basic + W: 30/15/30/15/40/20 % of attack")
	_check(runs.normal.hp == 1 + 50 + 5, "drain: 5 % of 1000 body + min(5 %, 1 %) of 500 echo = 55")
	_check(str(runs.reduced) == str(runs.normal), "reduced effects keep damage, drain and timing")
	_check(str(runs["15fps"]) == str(runs.normal), "15 FPS keeps damage, drain and the blow order")

## Every landed blow plays 擊中.png once; the generic gold spark stays away from ninja hits.
func _test_hit_art() -> void:
	_setup()
	var d := _dummy(Vector2(40, 0))
	player.skill_executor.shadow_left = 30.0
	player.skill_executor.begin_ninja_basic(Vector2.RIGHT, 62.0, 0.15, 1.0)
	var hit_art := 0
	var seen := {}
	for i in 60:
		player.skill_executor.physics_tick(1.0 / 60.0, false)
		for fx: Dictionary in player.skill_executor.ninja_fx.effects:
			if fx.id == "hit" and not seen.has(fx.sprite.get_instance_id()):
				seen[fx.sprite.get_instance_id()] = true
				hit_art += 1
	var sparks: Array = (world.get("props_container") as Node).get_children().filter(func(n: Node) -> bool: return n.get_script() == HitSpark)
	_check(d.hits.size() == 6 and hit_art == 6, "six landed blows draw 擊中.png six times (%d)" % hit_art)
	_check(sparks.is_empty(), "no generic spark on ninja blows (%d)" % sparks.size())
	_check(not preload("res://scripts/combat/hit_feedback.gd").own_spark, "the spark switch is released after the blow")
	_setup()
	d = _dummy(Vector2(400, 0))
	player.skill_executor.begin_ninja_basic(Vector2.RIGHT, 62.0, 0.15, 1.0)
	player.skill_executor.physics_tick(1.0, false)
	var whiffs: Array = player.skill_executor.ninja_fx.effects.filter(func(fx: Dictionary) -> bool: return fx.id == "hit")
	_check(d.hits.is_empty() and whiffs.is_empty(), "a swing that whiffs shows no hit art")
