extends SceneTree

## Basic melee attacks and hit feedback (DEC-334): damage, number, flash, spark and slash arc all
## start on the contact frame of the swing. Player, adventurers and numbers are stepped by hand, so
## the "before / at the hit" checks are exact and do not depend on the speed of this machine.

const JobSystem = preload("res://scripts/core/job_system.gd")
const DelayedHit = preload("res://scripts/combat/delayed_hit.gd")
const HitFeedback = preload("res://scripts/combat/hit_feedback.gd")
const HitSpark = preload("res://scripts/combat/hit_spark.gd")
const Tuning = preload("res://scripts/combat/hit_feedback_tuning.gd")
const EquipmentInstance = preload("res://scripts/equipment/equipment_instance.gd")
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
func is_engaged_with_player_side() -> bool:
	return false
func is_targeting(_a: Node) -> bool:
	return false
func take_damage(amount: int, _kb: Vector2, _crit: bool = false, _attacker: Node = null) -> void:
	hits += 1
	last_damage = amount
"""
## job -> [attack interval, contact time]; intervals are the ones from before this change.
const MELEE := {"novice": [0.30, 0.10], "warrior": [0.42, 0.15], "ninja": [0.20, 0.08], "lancer": [0.27, 0.10]}
const CONTACT := 3

var game: Node2D
var world: Node2D
var player: CharacterBody2D
var dummy_script: GDScript
var _checks := 0
var _failures := 0

func _initialize() -> void:
	_run.call_deferred()
	create_timer(240.0).timeout.connect(func():
		printerr("[FAIL] verify_basic_attacks timed out")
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
	EquipmentInstance.reduced_ancient_vfx = false
	if is_instance_valid(game):
		game.free()
	game = null
	Saves.delete_save()
	Saves.delete_account_save()

func _run() -> void:
	await process_frame
	JobSystem._get_skills_config()["skills"]["SK-WAR-02"]["disabled"] = false # off in game (DEC-407); its mechanics stay covered
	var stamp := Time.get_ticks_usec()
	Saves.save_path = "user://verify_basic_attacks_%d.json" % stamp
	Saves.account_path = "user://verify_basic_attacks_account_%d.json" % stamp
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
	for bot in get_nodes_in_group("bots"):
		(bot as Node).set_physics_process(false)

	for job: String in MELEE:
		if job == "ninja": # Player uses a three-hit cycle, bots retain the original swing.
			await _test_bot(job)
			await _test_interrupts(job)
			await _test_ninja_chain()
			continue
		await _test_contact(job)
		await _test_rate(job)
		await _test_interrupts(job)
		await _test_bot(job)
		await _test_hotbar_switch(job)
	await _test_hotbar_weapon()
	await _test_previous_swing_is_kept()
	await _test_aim_and_positions()
	await _test_skill_right_after()
	await _test_moving()
	await _test_auto_battle()
	await _test_shadow()
	await _test_ranged_number_on_contact()
	await _test_feedback_same_step()
	await _test_numbers()
	await _test_number_pile_up()
	await _test_texts_step_aside()
	await _test_flash_and_spark()
	await _test_reduced_effects()

	_cleanup()
	print("VERIFY_BASIC_ATTACKS %d checks, %d failures" % [_checks, _failures])
	quit(0 if _failures == 0 else 1)

# -------------------------------------------------------------------------------------------
# Helpers
# -------------------------------------------------------------------------------------------

func _tick(n: int = 1) -> void:
	for i in range(n):
		await physics_frame
		player._physics_process(DT)

static func _ticks(sec: float) -> int:
	return int(ceil(sec / DT - 0.001))

func _setup(job: String, gender: String = "male") -> void:
	for e in get_nodes_in_group("enemies"):
		e.free()
	for holder: String in ["projectile_container", "loot_container"]:
		for c in (world.get(holder) as Node).get_children():
			c.free()
	for c in _stacks() + _sparks():
		c.free()
	player.set("_is_dead", false)
	player.ui_modal_open = false
	player.transition_locked = false
	player.call("set_character", job, gender)
	player.level = 100 if job != "novice" else 5
	player.job_tier = 4 if job != "novice" else 0
	player.unlocked_skill_ids = JobSystem.expected_unlocked_skills(job, player.job_tier)
	player.equipment_slots["weapon"] = null
	player.call("select_slot", 0)
	player.call("recalculate_stats")
	player.hp = player.max_hp
	player.set("_invuln_timer", 0.0)
	player.set("_action_cd", 0.0)
	player.call("clear_mouse_move_target")
	player.call("teleport_to", world.call("get_spawn_world_pos"))
	await _tick(2)

func _dummy(offset: Vector2) -> Node2D:
	var d := CharacterBody2D.new()
	d.set_script(dummy_script)
	(world.get("enemy_container") as Node).add_child(d)
	d.global_position = player.global_position + offset
	return d

func _monster(offset: Vector2, id: String = "masked_swordsman", boss: bool = false) -> Node2D:
	var m: Node2D = (load("res://scripts/enemies/wild_%s.gd" % ("boss" if boss else "enemy")) as GDScript).new()
	if boss:
		m.call("setup_boss", id, 30, player.global_position + offset, world)
	else:
		m.call("setup_wild", id, 1, "normal", player.global_position + offset, world)
	(world.get("enemy_container") as Node).add_child(m)
	m.set_physics_process(false)
	m.set("max_hp", 1000000)
	m.set("hp", 1000000)
	return m

func _swing(dir: Vector2 = Vector2.RIGHT) -> void:
	player.call("_do_primary_action", player.global_position + dir * 50.0)

func _props(group_script: String) -> Array:
	return (world.get("props_container") as Node).get_children().filter(func(c: Node) -> bool:
		return not c.is_queued_for_deletion() and c.get_script() != null and (c.get_script() as Script).resource_path.ends_with(group_script))

func _stacks() -> Array:
	return _props("hit_numbers.gd")

func _sparks() -> Array:
	return _props("hit_spark.gd")

func _arcs() -> int:
	var tex: Texture2D = root.get_node("PixelArt").get_tex("swing_arc")
	return player.get_children().filter(func(c: Node) -> bool: return c is Sprite2D and (c as Sprite2D).texture == tex).size()

func _sprite() -> AnimatedSprite2D:
	return player.get("_sprite")

func _in_contact(sprite: AnimatedSprite2D) -> bool:
	var anim := String(sprite.animation)
	if anim.begins_with("attack_"):
		return sprite.frame == CONTACT
	if anim.begins_with("combo1_") or anim.begins_with("combo1back_"):
		return sprite.frame == (5 if player.gender == "male" else 2)
	if anim.begins_with("combo2_"):
		return sprite.frame == (7 if player.gender == "male" else 1)
	if anim.begins_with("combo3_"):
		return sprite.frame == (5 if player.gender == "male" else 3)
	return false

static func _is_basic_attack_anim(anim: String) -> bool:
	return anim.begins_with("attack_") or anim.begins_with("combo1_") or anim.begins_with("combo1back_") or anim.begins_with("combo2_") or anim.begins_with("combo3_")

# -------------------------------------------------------------------------------------------
# Timing
# -------------------------------------------------------------------------------------------

func _test_contact(job: String) -> void:
	for gender: String in ["male", "female"]:
		var tag := "%s (%s)" % [job, gender]
		await _setup(job, gender)
		var d := _dummy(Vector2(40, 0))
		var n := _ticks(MELEE[job][1])
		var arcs := _arcs()
		_swing()
		_check(is_equal_approx(player.get("_action_cd"), MELEE[job][0]), "%s: attack interval is unchanged (%.2f s)" % [tag, player.get("_action_cd")])
		_check(d.get("hits") == 0 and _arcs() == arcs and not _in_contact(_sprite()), "%s: nothing lands on the key press" % tag)
		var early := false
		for i in range(n - 1):
			await _tick()
			early = early or d.get("hits") > 0 or _arcs() != arcs or _in_contact(_sprite())
		_check(not early, "%s: no damage, arc or contact pose before %.3f s" % [tag, n * DT])
		await _tick()
		_check(d.get("hits") == 1 and _in_contact(_sprite()), "%s: damage lands on the first step of the contact frame" % tag)
		_check(_arcs() - arcs == (0 if job in ["lancer", "warrior"] or _bare_hands() else 1), "%s: the slash arc starts on the same step" % tag)
		await _tick(45)
		_check(d.get("hits") == 1, "%s: one swing lands once" % tag)

func _bare_hands() -> bool:
	return (player.get("_armed_set") as Dictionary).is_empty()

## Holding the attack on one target for three seconds: same number of swings as the interval gives,
## one hit each, and the contact pose is drawn in every one of them.
func _test_rate(job: String) -> void:
	await _setup(job)
	var d := _dummy(Vector2(40, 0))
	player.call("command_attack_target", d)
	var contacts := 0
	var before := false
	var steps := 180
	for i in range(steps):
		await _tick()
		var now := _in_contact(_sprite())
		if now and not before:
			contacts += 1
		before = now
	var expected := 0
	if job == "warrior":
		# 3-hit combo: swings 1 & 2 use normal interval, swing 3 has heavier hit_sec and recovery beat.
		var hit_ticks_12 := _ticks(MELEE[job][1])
		var hit_ticks_3 := _ticks(DelayedHit.warrior_combo3_hit_sec(MELEE[job][1]))
		var normal_cd := float(MELEE[job][0])
		var finish_cd := maxf(normal_cd, DelayedHit.warrior_combo_finish_cd_sec())
		var sim_cd := 0.0
		var combo_idx := 0
		for s in range(1, steps + 1):
			if sim_cd > 0.0:
				sim_cd -= DT
			if sim_cd <= 0.0:
				var ht := hit_ticks_3 if combo_idx == 2 else hit_ticks_12
				if s + ht <= steps:
					expected += 1
				sim_cd = finish_cd if combo_idx == 2 else normal_cd
				combo_idx = (combo_idx + 1) % 3
	else:
		var period := 0
		var cd := float(MELEE[job][0])
		while cd > 0.0:
			cd -= DT
			period += 1
		# The first swing starts on step 1 and lands `n` steps later.
		expected = int(float(steps - 1 - _ticks(MELEE[job][1])) / period) + 1
	_check(d.get("hits") == expected, "%s: %d hits in 3 s, expected %d" % [job, d.get("hits"), expected])
	_check(contacts == expected, "%s: every swing shows its contact pose (%d)" % [job, contacts])
	player.call("clear_mouse_move_target")

func _test_interrupts(job: String) -> void:
	var cases := {
		"an opened window": func() -> void: player.ui_modal_open = true,
		"a scene change": func() -> void: player.call("on_scene_changing"),
		"a transition": func() -> void: player.transition_locked = true,
		# SHIELD-001: drain the base shield first so the blow kills instead of taking a layer.
		"death": func() -> void: player.base_shield.drain(); player.call("take_damage", 10000000, Vector2.ZERO),
	}
	for what: String in cases:
		await _setup(job)
		var d := _dummy(Vector2(40, 0))
		_swing()
		await _tick(2)
		(cases[what] as Callable).call()
		await _tick(2)
		player.ui_modal_open = false
		player.transition_locked = false
		await _tick(20)
		_check(d.get("hits") == 0, "%s: %s cancels a swing that has not landed" % [job, what])
	player.set("_is_dead", false)

func _test_hotbar_weapon() -> void:
	await _setup("warrior")
	player.slots[2] = {"id": "novice_dagger", "count": 1}
	player.call("select_slot", 2)
	await _tick()
	var d := _dummy(Vector2(40, 0))
	_swing()
	var cd: float = player.get("_action_cd")
	_check(is_equal_approx(cd, 0.22), "a hotbar dagger keeps its own interval (%.2f s)" % cd)
	var n := _ticks(DelayedHit.basic_hit_sec("warrior", cd))
	await _tick(n - 1)
	_check(d.get("hits") == 0, "a hotbar weapon deals nothing before contact")
	await _tick()
	_check(d.get("hits") == 1 and _in_contact(_sprite()), "a hotbar weapon lands on the contact frame")
	for interval: float in [0.10, 0.18, 0.30, 0.60]:
		_check(DelayedHit.basic_hit_sec("warrior", interval) <= interval * 0.5 + 0.0001, "contact stays in the first half of a %.2f s interval" % interval)
	player.slots[2] = {}

## Damage and body art of a swing belong to the weapon held when it started.
func _test_hotbar_switch(job: String) -> void:
	# The weapon of another class always has another attack value than the job's own one.
	var other := "weapon_lancer_lance" if job != "lancer" else "weapon_warrior_greatsword"
	var items := {"nothing": {}, "another weapon": {"id": other, "count": 1}, "a potion": {"id": "hp_potion", "count": 1}, "an empty slot": {}}
	var want := 0
	for what: String in items:
		await _setup(job)
		player.slots[2] = items[what]
		var attack: int = player.get_combat_stats()["attack"]
		var d := _dummy(Vector2.RIGHT * 40.0)
		_swing()
		var frames := _sprite().sprite_frames
		var tool_shown: bool = (player.get("_tool_sprite") as Node2D).visible
		var ok := true
		var step := 0
		while bool(player.call("is_skill_swinging")) and step < 60:
			step += 1
			if step == 3 and what != "nothing":
				player.call("select_slot", 2)
				# The switch itself is real (a novice without a weapon attacks like one holding a potion).
				ok = ok and (int(player.get_combat_stats()["attack"]) != attack) == (what == "another weapon" or (what == "a potion" and job != "novice"))
			await physics_frame
			seed(4242) # same rolls for every item, so equal stats give equal damage
			player._physics_process(DT)
			if bool(player.call("is_skill_swinging")):
				ok = ok and _sprite().sprite_frames == frames and _is_basic_attack_anim(String(_sprite().animation)) and (player.get("_tool_sprite") as Node2D).visible == tool_shown
		if what == "nothing":
			want = d.get("last_damage")
			_check(ok and d.get("hits") == 1 and want > 0, "%s: reference damage %d" % [job, want])
			continue
		_check(d.get("hits") == 1 and d.get("last_damage") == want, "%s: switching to %s before the contact keeps the damage (%d, expected %d)" % [job, what, d.get("last_damage"), want])
		_check(ok and step > 8, "%s: switching to %s keeps the swing until it ends" % [job, what])
		await _tick(20) # the male warrior first lowers his sword (combat_config.json basic_attack.combo_flow)
		_check(String(_sprite().animation).begins_with("idle_") and bool(player.call("_is_using_default_weapon")) == (what == "an empty slot") \
			and bool(player.get("_using_unarmed_frames")) == (what != "an empty slot"), "%s: the look of %s appears after the swing" % [job, what])
	# The next attack may start before the swing has faded out and must use the new weapon.
	await _setup(job)
	player.slots[2] = items["another weapon"]
	_dummy(Vector2.RIGHT * 40.0)
	_swing()
	await _tick(3)
	player.call("select_slot", 2)
	await _tick(_ticks(MELEE[job][0]) - 3)
	_swing()
	_check(bool(player.get("_using_unarmed_frames")), "%s: the next attack already uses the new weapon" % job)
	player.slots[2] = {}
	player.call("select_slot", 0)

func _test_previous_swing_is_kept() -> void:
	await _setup("warrior")
	var d := _dummy(Vector2(40, 0))
	_swing()
	await _tick(2)
	_swing()
	_check(d.get("hits") == 1, "a new swing settles the one still in the air instead of replacing it")
	await _tick(30)
	_check(d.get("hits") == 2, "both swings land exactly once")

func _test_aim_and_positions() -> void:
	await _setup("lancer")
	var left_behind := _dummy(Vector2(60, 0))
	var arrives := _dummy(Vector2(300, 0))
	var above := _dummy(Vector2(300, 300))
	_swing()
	await _tick(2)
	left_behind.global_position = player.global_position + Vector2(300, 0)
	arrives.global_position = player.global_position + Vector2(60, 0)
	above.global_position = player.global_position + Vector2(0, -60)
	player.set("_facing", "n")
	await _tick(10)
	_check(left_behind.get("hits") == 0 and arrives.get("hits") == 1, "who is hit is decided by the positions at contact")
	_check(above.get("hits") == 0, "the direction stays the one from the start of the swing")

func _test_skill_right_after() -> void:
	await _setup("warrior")
	var d := _dummy(Vector2(40, 0))
	_swing()
	await _tick(2)
	player.skill_aim_override = d.global_position
	_check(bool(player.call("try_use_skill_slot", "q")), "a skill can follow a swing right away")
	await _tick(30)
	_check(d.get("hits") == 2, "the swing and the skill both land (%d hits)" % d.get("hits"))

func _test_moving() -> void:
	await _setup("warrior")
	var d := _dummy(Vector2(60, 0))
	var from := player.global_position
	Input.action_press("move_right")
	_swing()
	await _tick(_ticks(0.15))
	Input.action_release("move_right")
	_check(player.global_position.x > from.x + 1.0 and d.get("hits") == 1, "a swing lands while walking (%.1f px)" % (player.global_position.x - from.x))

func _test_auto_battle() -> void:
	await _setup("warrior")
	var d := _dummy(Vector2(50, 0))
	for slot: String in ["Q", "W", "E", "R"]: # a slow skill such as 震地 leaves no time for swings here
		player.auto_battle.call("set_filter", "skill_slots", slot, false)
	player.auto_battle.call("set_enabled", true)
	await _tick(90)
	player.auto_battle.call("set_enabled", false)
	for slot: String in ["Q", "W", "E", "R"]:
		player.auto_battle.call("set_filter", "skill_slots", slot, true)
	_check(d.get("hits") >= 3, "auto-battle swings land (%d hits in 1.5 s)" % d.get("hits"))
	player.call("clear_mouse_move_target")

func _test_ninja_chain() -> void:
	for gender: String in ["male", "female"]:
		await _setup("ninja", gender)
		var d := _dummy(Vector2.RIGHT * 40.0)
		player.slots[2] = {"id": "weapon_lancer_lance", "count": 1}
		for combo in range(2):
			_swing()
			await _tick(3)
			player.call("select_slot", 2)
			_check(player.selected_slot == 0, "%s: hotbar cannot replace an active ninja combo" % gender)
			await _tick(10)
			_check(d.hits == combo * 3, "no damage before 220 ms")
			await _tick(1)
			_check(d.hits == combo * 3 + 1, "ninja makes contact at 220 ms")
			await _tick(46)
			_check(d.hits == (combo + 1) * 3, "%s: three contacts per second" % gender)

func _test_shadow() -> void:
	await _setup("ninja")
	player.skill_executor.set("shadow_left", 60.0)
	player.skill_executor.set("shadow_sync_slots", ["BASIC", "Q"] as Array[String])
	var d := _dummy(Vector2(40, 0))
	_swing()
	await _tick(_ticks(0.22) - 1)
	_check(d.get("hits") == 0, "the shadow does not strike before contact either")
	await _tick()
	_check(d.get("hits") == 1, "the ninja's own blow lands first")
	await _tick(_ticks(0.10))
	_check(d.get("hits") == 2, "the shadow echoes that blow once (%d hits)" % d.get("hits"))
	await _tick(_ticks(0.50))
	_check(d.get("hits") == 6, "the third echo lands by 0.82 s")
	player.skill_executor.set("shadow_left", 0.0)

func _test_bot(job: String) -> void:
	await _setup("warrior")
	var bot: CharacterBody2D = (load("res://scripts/bot_adventurer.gd") as GDScript).new()
	var roster: RefCounted = game.get("bot_roster")
	var bot_id: String = (roster.get("active_by_scene") as Dictionary).values().filter(func(ids: Variant) -> bool: return not (ids as Array).is_empty())[0][0]
	bot.call("setup", bot_id, roster, world, player, player.global_position)
	(world.get("bot_container") as Node).add_child(bot)
	bot.set_physics_process(false)
	bot.set("job_id", job)
	bot.call("_update_stats")
	bot.call("_apply_character_frames")
	bot.set("in_party", true)
	bot.set("hp", bot.get("max_hp"))
	bot.global_position = player.global_position + Vector2(0, 30)
	var d := _dummy(Vector2(40, 30))
	var n := _ticks(MELEE[job][1])
	bot.call("_attack", d)
	_check(is_equal_approx(bot.get("_next_attack"), MELEE[job][0]), "adventurer %s: attack interval is unchanged" % job)
	var sprite: AnimatedSprite2D = bot.get("_sprite")
	var early := false
	for i in range(n - 1):
		await _bot_tick(bot)
		early = early or d.get("hits") > 0 or _in_contact(sprite)
	_check(not early, "adventurer %s: no damage or contact pose before contact" % job)
	await _bot_tick(bot)
	_check(d.get("hits") == 1 and _in_contact(sprite), "adventurer %s: damage lands on the contact frame" % job)
	bot.set("_next_attack", 99.0)
	for i in range(30):
		await _bot_tick(bot)
	_check(d.get("hits") == 1, "adventurer %s: one swing lands once" % job)
	bot.call("_attack", d)
	await _bot_tick(bot)
	bot.base_shield.drain() # SHIELD-001: one blow must down the adventurer
	bot.call("take_damage", 10000000, Vector2.ZERO)
	_check(bot.call("is_downed"), "adventurer %s goes down during the swing" % job)
	var fell_at := bot.global_position
	for i in range(_ticks(8.0)):
		await _bot_tick(bot)
		if not bot.call("is_downed"):
			break
	# Back at the same place and without a new swing: only a forgotten blow could still land.
	bot.global_position = fell_at
	bot.set("_next_attack", 99.0)
	await _bot_tick(bot)
	for i in range(30):
		bot.global_position = fell_at
		await _bot_tick(bot)
	_check(not bot.call("is_downed") and d.get("hits") == 1, "adventurer %s: after the revival the cancelled swing still deals nothing" % job)

	# The teleport back to a leader who is too far away drops the swing as well.
	bot.set("_rejoin_cooldown", 0.0)
	bot.set("_next_attack", 0.0)
	bot.call("_attack", d)
	await _bot_tick(bot)
	bot.global_position = player.global_position + Vector2(float(bot.get("FOLLOW_LIMIT")) + 200.0, 0)
	await _bot_tick(bot)
	var back := bot.global_position.distance_to(player.global_position) < 120.0
	bot.set("_next_attack", 99.0)
	bot.set("_rejoin_cooldown", 99.0)
	for i in range(30): # back at the same place: only a forgotten blow could still land
		bot.global_position = fell_at
		await _bot_tick(bot)
	_check(back and d.get("hits") == 1, "adventurer %s: the teleport back to the leader cancels the swing (%d hits)" % [job, d.get("hits")])
	bot.free()

func _bot_tick(bot: Node) -> void:
	await physics_frame
	bot.call("_physics_process", DT)

## Projectiles already settled on contact; this only confirms that the number appears there.
func _test_ranged_number_on_contact() -> void:
	for job: String in ["mechanist", "druid", "mage"]:
		await _setup(job)
		var m := _monster(Vector2(150, 0))
		var hp0: int = m.get("hp")
		# 100% hit chance is not possible against real monsters: shoot until one lands.
		var landed := false
		for shot in range(12):
			player.set("_action_cd", 0.0)
			_swing()
			for i in range(40):
				await physics_frame
				var bolts := (world.get("projectile_container") as Node).get_children()
				if m.get("hp") < hp0 and not landed:
					landed = true
					var near := bolts.filter(func(b: Node) -> bool: return b is Node2D and (b as Node2D).global_position.distance_to(m.global_position) < 40.0)
					_check(_stacks().size() == 1 and not near.is_empty() or bolts.is_empty(), "%s: the number appears when the shot touches the monster" % job)
				if landed:
					break
			if landed:
				break
		_check(landed, "%s: a shot landed" % job)

# -------------------------------------------------------------------------------------------
# Feedback
# -------------------------------------------------------------------------------------------

func _test_feedback_same_step() -> void:
	await _setup("warrior")
	var a := _monster(Vector2(45, 0))
	var b := _monster(Vector2(30, 35))
	player.computed_stats["hit"] = 1000000
	_swing()
	await _tick(_ticks(0.15) - 1)
	_check(_stacks().is_empty() and _sparks().is_empty() and not HitFeedback.is_flashing(a.get("_sprite")), "no number, spark or flash before contact")
	await _tick()
	_check(a.get("hp") < a.get("max_hp") and b.get("hp") < b.get("max_hp"), "both monsters in reach are hurt")
	_check(_stacks().size() == 2 and _sparks().size() == 2, "each monster gets its own number and spark on the same step (%d / %d)" % [_stacks().size(), _sparks().size()])
	_check(HitFeedback.is_flashing(a.get("_sprite")) and HitFeedback.is_flashing(b.get("_sprite")), "both flash on the same step")
	_check((a.get("_knock_vel") as Vector2).length() > 1.0, "knockback starts on the same step")

## A stack that is only moved by this test.
func _stack_of(m: Node2D) -> Node2D:
	var s: Node2D = m.get_meta("hit_numbers")
	s.set_process(false)
	return s

func _test_numbers() -> void:
	await _setup("warrior")
	var m := _monster(Vector2(45, 0))
	m.call("take_damage", 100, Vector2.ZERO, false, player)
	var s := _stack_of(m)
	s.call("_process", DT)
	var big: Rect2 = (s.call("get_rects") as Array)[0]
	for i in range(_ticks(Tuning.num("number_pop_sec"))):
		s.call("_process", DT)
	var normal: Rect2 = (s.call("get_rects") as Array)[0]
	_check(big.size.y > normal.size.y * 1.5, "a number starts large (%.0f px) and shrinks to normal (%.0f px) in 0.12 s" % [big.size.y, normal.size.y])
	for i in range(20):
		s.call("_process", DT)
	var later: Rect2 = (s.call("get_rects") as Array)[0]
	_check(later.position.y < normal.position.y - 4.0, "then it floats up")

	m.call("take_damage", 100, Vector2.ZERO, true, player)
	s.call("_process", DT)
	for i in range(_ticks(Tuning.num("number_pop_sec"))):
		s.call("_process", DT)
	var crit: Rect2 = (s.call("get_rects") as Array)[-1]
	var label: Label = ((s.get("_lines") as Array)[-1]["node"] as Node).get_child(0)
	var col := label.get_theme_color("font_color")
	_check(crit.size.y > normal.size.y * 1.2, "a crit is larger (%.0f vs %.0f px)" % [crit.size.y, normal.size.y])
	_check(col.r > 0.9 and col.g > 0.7 and col.b < 0.4, "a crit is yellow (%s)" % col.to_html())

	# Fastest melee interval, mixed crits, two monsters, and five hits of one skill at once.
	var other := _monster(Vector2(45, 60))
	var overlap := 0
	var under_name := 0
	var most := 0
	for step in range(170):
		if step % 11 == 0 and step < 110:
			m.call("take_damage", 1000 + step, Vector2.ZERO, step % 3 == 0, player)
		if step == 40:
			for i in range(5):
				other.call("take_damage", 77, Vector2.ZERO, i == 2, player)
			_stack_of(other)
		for mon: Node2D in [m, other]:
			if not mon.has_meta("hit_numbers") or not is_instance_valid(mon.get_meta("hit_numbers")):
				continue
			var stack := _stack_of(mon)
			if stack.is_queued_for_deletion():
				continue
			stack.call("_process", DT)
			var rects: Array = stack.call("get_rects")
			most = maxi(most, rects.size())
			for i in range(rects.size()):
				under_name += 1 if (rects[i] as Rect2).end.y > mon.global_position.y + float(mon.get("nameplate_top")) else 0
				for j in range(i):
					overlap += 1 if (rects[i] as Rect2).intersects(rects[j]) else 0
	_check(most == int(Tuning.num("number_max_lines")) and overlap == 0, "up to %d numbers on one monster never overlap (%d overlaps)" % [most, overlap])
	_check(under_name == 0 and s.z_index > 6, "numbers stay above the name and in front of it")
	await _tick(3)
	_check(_stacks().is_empty(), "finished stacks are removed")

## Hits that come faster than the numbers fade: every line still lives 0.9 s and the stack is capped.
func _test_number_pile_up() -> void:
	var cap := int(Tuning.num("number_max_lines"))
	var life := Tuning.num("number_life_sec")
	for case: Array in [[12, "5 hits a second"], [3, "a hit every 3 frames"], [1, "a hit every frame"]]:
		await _setup("warrior")
		var m := _monster(Vector2(45, 0))
		var most := 0
		var highest := INF
		var ages: Array[float] = []
		var born := {}
		for step in range(300 + _ticks(life) + 3):
			if step < 300 and step % int(case[0]) == 0:
				m.call("take_damage", 1000, Vector2.ZERO, step % 4 == 0, player)
			if not is_instance_valid(m.get_meta("hit_numbers")) or (m.get_meta("hit_numbers") as Node).is_queued_for_deletion():
				continue
			var s := _stack_of(m)
			for line: Dictionary in s.get("_lines"):
				if not born.has(line["node"]):
					born[line["node"]] = step
			s.call("_process", DT)
			var lines: Array = s.get("_lines")
			most = maxi(most, lines.size())
			var rects: Array = s.call("get_rects")
			for i in range(rects.size()):
				if (lines[i]["node"] as Node2D).modulate.a >= 0.5: # fainter ones may leave the screen
					highest = minf(highest, (rects[i] as Rect2).position.y - m.global_position.y)
			var now := lines.map(func(l: Dictionary) -> Variant: return l["node"])
			for node: Variant in born.keys():
				if not now.has(node):
					ages.append((step - int(born[node])) * DT)
					born.erase(node)
		_check(most <= cap, "%s: at most %d lines on one monster (%d)" % [case[1], cap, most])
		if int(case[0]) == 12:
			_check(ages.size() == 25 and ages.all(func(a: float) -> bool: return absf(a - life) < 0.04), "%s: every line is gone after %.1f s (%.2f-%.2f s)" % [case[1], life, ages.min(), ages.max()])
		_check(ages.max() < life + 0.04 and born.is_empty(), "%s: no line outlives %.1f s (longest %.2f s)" % [case[1], life, ages.max()])
		_check(highest > -230.0, "%s: the readable lines fit between the middle and the top of the screen, 225 px (%.0f px)" % [case[1], -highest])

## Calls `look` at the end of every frame, when everything else has been updated.
func _probe(look: Callable) -> Node:
	var script := GDScript.new()
	script.source_code = "extends Node\nvar look: Callable\nfunc _process(_delta: float) -> void:\n\tlook.call()\n"
	script.reload()
	var node := Node.new()
	node.set_script(script)
	node.set("look", look)
	node.process_priority = 1000
	root.add_child(node)
	return node

func _test_texts_step_aside() -> void:
	await _setup("warrior")
	for kind: String in ["masked_swordsman", "green"]:
		var m: Node2D
		if kind == "green":
			m = (load("res://scripts/slime.gd") as GDScript).new()
			m.call("setup", "green", player.global_position + Vector2(30, 0), world)
			(world.get("enemy_container") as Node).add_child(m)
			m.set_physics_process(false)
		else:
			m = _monster(Vector2(30, 0), kind)
		m.set("max_hp", 1000000)
		m.set("hp", 1000000)
		m.call("take_damage", 5, Vector2.ZERO, true, player)
		player.call("_float_message", "+精良回復藥水 ×1", Color.WHITE, 15)
		var seen := {"exp": false, "overlap": 0, "pairs": 0}
		# Looks at what is about to be drawn: after the numbers (priority 0) and the texts (10) moved.
		var probe := _probe(func() -> void:
			for t: Node in _props("floating_text.gd"):
				seen["exp"] = seen["exp"] or str((t.get("label") as Label).text).contains("EXP")
				for st: Node in _stacks():
					for r: Rect2 in st.call("get_rects"):
						seen["pairs"] += 1
						seen["overlap"] += 1 if r.intersects(t.call("get_rect")) else 0)
		for i in range(60):
			if i in [6, 12, 18]: # pushes the older numbers up into the text
				m.call("take_damage", 5, Vector2.ZERO, false, player)
			elif i == 24:
				m.call("take_damage", 10000000, Vector2.ZERO, false, player)
			await process_frame
		probe.free()
		_check(seen["exp"] and seen["pairs"] > 60 and seen["overlap"] == 0, "%s: +EXP and loot text keep clear of the numbers in every drawn frame (%d overlaps in %d pairs)" % [kind, seen["overlap"], seen["pairs"]])
		for c in _stacks() + _props("floating_text.gd"):
			c.free()

func _test_flash_and_spark() -> void:
	await _setup("warrior")
	var m := _monster(Vector2(45, 0))
	var body: Sprite2D = m.get("_sprite")
	var own: Material = body.material
	m.call("take_damage", 10, Vector2.ZERO, false, player)
	_check(HitFeedback.is_flashing(body), "a hit flashes the body")
	await create_timer(Tuning.num("flash_sec") + 0.1).timeout
	_check(body.material == own and body.modulate == Color.WHITE, "the body gets its own colours back")
	_check(Tuning.num("flash_sec") <= 0.1, "the flash is short (%.2f s)" % Tuning.num("flash_sec"))

	for crit: bool in [false, true]:
		m.call("take_damage", 10, Vector2.ZERO, crit, player)
		var sp: Node2D = m.get_meta("hit_spark")
		sp.set_process(false)
		var tag := "crit" if crit else "normal"
		_check(sp.get("_tex") != null and int(sp.call("frame")) == 0, "%s spark shows its first frame with the hit" % tag)
		sp.call("_process", 0.033)
		_check(int(sp.call("frame")) == 0, "%s spark: the first frame is drawn even at 30 FPS" % tag)
		var box: Rect2 = m.call("get_body_box")
		var clip: Dictionary = HitSpark.clip(crit)
		_check(is_equal_approx(float(sp.get("_width")), box.size.x * 1.6), "%s spark canvas is 1.6x the monster (%.0f of %.0f px)" % [tag, sp.get("_width"), box.size.x])
		_check(int(clip["frames"]) == 12 and is_equal_approx(float(sp.call("length_sec")), 0.36), "%s spark: 12 frames in 0.36 s" % tag)
		_check(sp.global_position.distance_to(m.global_position + Vector2(0, box.get_center().y)) < 0.1, "%s spark sits on the middle of the body" % tag)
		_check(sp.z_index > 6 and sp.z_index < (m.get_meta("hit_numbers") as Node2D).z_index, "%s spark is in front of the monster and behind the number" % tag)
		sp.call("_process", 0.35)
		_check(int(sp.call("frame")) == 11 and not sp.is_queued_for_deletion(), "%s spark reaches its last frame" % tag)
		sp.call("_process", 0.02)
		_check(sp.is_queued_for_deletion(), "%s spark goes away after one play" % tag)
		await _tick()

	var boss := _monster(Vector2(90, 0), "boss_gorilla", true)
	boss.call("take_damage", 10, Vector2.ZERO, true, player)
	var big: Rect2 = boss.call("get_body_box")
	var width: float = (boss.get_meta("hit_spark") as Node2D).get("_width")
	_check(big.size.x * 1.6 > Tuning.num("spark_max_px") and is_equal_approx(width, Tuning.num("spark_max_px")), "a large boss caps the spark at %.0f px (body %.0f px)" % [width, big.size.x])

	var before := _sparks().size()
	await _tick()
	for i in range(4):
		m.call("take_damage", 10, Vector2.ZERO, i == 1, player)
	_check(_sparks().size() <= before + 1 and bool((m.get_meta("hit_spark") as Node).get("is_crit")), "hits on the same step share one spark, the crit one")

	# Missing art: a plain star instead.
	var kept: Dictionary = HitSpark._clips
	HitSpark._clips = {}
	await _tick()
	m.call("take_damage", 10, Vector2.ZERO, false, player)
	var plain: Node2D = m.get_meta("hit_spark")
	_check(plain.get("_tex") == null and float(plain.call("length_sec")) > 0.0, "without the art a plain spark is drawn")
	HitSpark._clips = kept

func _test_reduced_effects() -> void:
	await _setup("warrior")
	EquipmentInstance.reduced_ancient_vfx = true
	var m := _monster(Vector2(45, 0))
	m.call("take_damage", 10, Vector2.ZERO, true, player)
	var s := _stack_of(m)
	var first: Rect2 = (s.call("get_rects") as Array)[0]
	for i in range(10):
		s.call("_process", DT)
	_check(is_equal_approx(first.size.y, ((s.call("get_rects") as Array)[0] as Rect2).size.y), "reduced effects: the number does not pop")
	var mat := (m.get("_sprite") as Sprite2D).material as ShaderMaterial
	_check(mat != null and float(mat.get_shader_parameter("strength")) < 0.5, "reduced effects: the flash is faint")
	var sp: Node2D = m.get_meta("hit_spark")
	sp.set_process(false)
	var f0: int = sp.call("frame")
	sp.call("_process", DT)
	sp.call("_process", 0.1)
	_check(int(sp.call("frame")) == f0, "reduced effects: the spark is a still picture")
	EquipmentInstance.reduced_ancient_vfx = false
