extends SceneTree

## BOSS-FIGHT-001 (DEC-414): length and course of a boss fight.
## Run: godot --headless --path . --script res://tools/verify_boss_fight.gd

const Saves = preload("res://scripts/save_manager.gd")
var BossFight: GDScript
var EnemyData_: GDScript
var Spawner: GDScript

var _checks := 0
var _failures := 0
var game: Node2D
var world: Node2D
var player: CharacterBody2D

func _initialize() -> void:
	_run.call_deferred()

func _check(ok: bool, what: String) -> void:
	_checks += 1
	if not ok:
		_failures += 1
		printerr("[FAIL] ", what)

func _run() -> void:
	var stamp := Time.get_ticks_usec()
	Saves.save_path = "user://verify_boss_fight_%d.json" % stamp
	Saves.account_path = "user://verify_boss_fight_account_%d.json" % stamp
	BossFight = load("res://scripts/enemies/boss_fight.gd")
	EnemyData_ = load("res://scripts/enemies/enemy_data.gd")
	Spawner = load("res://scripts/enemies/wild_spawner.gd")
	game = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	root.add_child(game)
	world = game.get_node("World")
	player = game.get_node("Player")
	await physics_frame
	game.set("_autosave_enabled", false)
	game.call("switch_scene", "wild_emerald_boss")
	await physics_frame
	(game.get("_respawn_timer") as Timer).stop()
	_test_config()
	await _test_hp_follows_side()
	await _test_phases()
	await _test_ultimate()
	await _test_mage()
	await _test_king()
	game.free()
	Saves.delete_save()
	Saves.delete_account_save()
	print("VERIFY_BOSS_FIGHT %d checks, %d failures" % [_checks, _failures])
	quit(0 if _failures == 0 else 1)

func _boss(id: String, offset := Vector2(70, 0)) -> CharacterBody2D:
	for e: Node in get_nodes_in_group("enemies"):
		e.free()
	for s: Node in world.projectile_container.get_children():
		s.free()
	player.level = 40
	player.call("recalculate_stats")
	player.hp = player.max_hp
	player.skill_invincible_timer = 0.0
	player._invuln_timer = 0.0
	player.base_shield.refill(false)
	var b: CharacterBody2D = Spawner.spawn_boss(world, id, 40, player.global_position + offset)
	b.move_speed = 0.0
	b.collision_mask = 0
	return b

func _seconds(sec: float) -> void:
	for i in range(roundi(sec * Engine.physics_ticks_per_second)):
		await physics_frame

func _circles(b: Node) -> Array:
	return b.find_children("*", "TelegraphOverlay", true, false).filter(func(t: Node) -> bool: return not t.is_queued_for_deletion())

func _test_config() -> void:
	var gc: Node = root.get_node("GameConfig")
	_check(not gc.is_using_fallback("enemies"), "enemies_config.json with boss_fight is valid")
	_check(BossFight.at_level([[10, 2.0], [20, 4.0]], 15, 1.0) == 3.0 and BossFight.at_level([[10, 2.0], [20, 4.0]], 1, 1.0) == 2.0
		and BossFight.at_level([[10, 2.0], [20, 4.0]], 99, 1.0) == 4.0 and BossFight.at_level(null, 5, 1.0) == 1.0, "level tables interpolate and stay flat outside")
	for broken: Array in [["hp_mult_by_level", []], ["hp_mult_by_level", [[10, 0]]], ["hp_mult_by_level", [[20, 1], [10, 1]]], ["party_hp_by_level", [[10, -1]]],
			["ultimate_hp_share", 1.5], ["weak_damage_mult", 0.0], ["job_hp_mult", {"ninja": 0}], ["job_hp_mult", {"druid": [[30, 1], [13, 1]]}], ["phases", [{"hp_below": 0.3}, {"hp_below": 0.7}]], ["circle_telegraph_sec", -1]]:
		var data: Dictionary = gc.get_section("enemies").duplicate(true)
		data["runtime"]["boss_fight"][broken[0]] = broken[1]
		_check(gc._validate_enemies(data).size() > 0, "config check rejects %s = %s" % broken)
	_check(BossFight.side_mult_for(30, "druid", 0) > BossFight.side_mult_for(13, "druid", 0) and BossFight.side_mult_for(30, "mage", 0) == 1.0, "the job factor can depend on the level")
	var bad: Dictionary = gc.get_section("enemies").duplicate(true)
	bad["bosses"]["boss_bandit_chief"]["fight_hp_mult"] = [[30, 1], [13, 1]]
	_check(gc._validate_enemies(bad).size() > 0, "config check rejects a broken fight_hp_mult table")
	var rising := true
	for lv in range(10, 150):
		for id: String in EnemyData_.bosses():
			rising = rising and BossFight.boss_hp(id, lv + 1) > BossFight.boss_hp(id, lv)
	_check(rising, "a boss one level higher always has more HP")

func _test_hp_follows_side() -> void:
	player.job_id = "mage"
	var b := _boss("boss_gorilla")
	await physics_frame
	var solo: int = BossFight.boss_hp("boss_gorilla", 40)
	_check(b.max_hp == solo and b.hp == solo and solo > EnemyData_.compute_hp("boss_gorilla", 40) * 10, "alone the boss has its solo HP")
	@warning_ignore("integer_division")
	b.hp = b.max_hp / 2
	var bot := Node2D.new()
	bot.set_script(_fake_bot())
	bot.add_to_group("bots")
	root.add_child(bot)
	await _seconds(0.7)
	var want := roundi(solo * BossFight.side_mult_for(40, "mage", 1))
	_check(absi(b.max_hp - want) <= 1 and want > solo and absf(float(b.hp) / b.max_hp - 0.5) < 0.001, "a party member raises the HP, the share left stays")
	bot.free()
	await _seconds(0.7)
	_check(absi(b.max_hp - solo) <= 1 and absf(float(b.hp) / b.max_hp - 0.5) < 0.001 and b._health_bar.max_value == b.max_hp, "leaving lowers it again")
	player.job_id = "ninja"
	await _seconds(0.7)
	_check(absi(b.max_hp - roundi(solo * BossFight.side_mult_for(40, "ninja", 0))) <= 1 and b.max_hp < solo, "the job of the player counts")
	player.job_id = "mage"

func _fake_bot() -> GDScript:
	var s := GDScript.new()
	s.source_code = "extends Node2D\nvar in_party := true\nvar hp := 0\nvar level := 40\n"
	s.reload()
	return s

func _test_phases() -> void:
	var b := _boss("boss_gorilla")
	await physics_frame
	b._ult_cd = 10.0
	b._atk_cd = 99.0
	b.take_damage(roundi(b.max_hp * 0.29), Vector2.ZERO, false, player)
	_check(b.phase == 0, "no phase change above 70 %")
	b.take_damage(roundi(b.max_hp * 0.02), Vector2.ZERO, false, player)
	_check(b.phase == 1 and is_equal_approx(b._ultimate_cd(), 20.0 * 0.8), "below 70 % ultimates come faster")
	await _seconds(2.1)
	_check(_circles(b).size() == 1 and _circles(b)[0].global_position.distance_to(player.global_position) < 1.0, "a red circle appears under the player")
	var layers: int = player.base_shield.layers
	await _seconds(1.3)
	for i in range(6): # a circle can MISS like any other hit
		if player.base_shield.layers < layers:
			break
		b._drop_circles()
		await _seconds(1.3)
	_check(player.base_shield.layers == layers - 1 and player.hp == player.max_hp and _circles(b).is_empty(), "standing in it costs one shield layer")
	b._ult_cd = 99.0
	b._circle_cd = 0.0
	b._atk_cd = 99.0
	await physics_frame
	await physics_frame
	var at := player.global_position
	player.call("teleport_to", at + Vector2(0, 90))
	layers = player.base_shield.layers
	await _seconds(1.3)
	_check(player.base_shield.layers == layers, "stepping out avoids it")
	player.call("teleport_to", at)
	b.take_damage(roundi(b.max_hp * 0.5), Vector2.ZERO, false, player)
	_check(b.phase == 2 and is_equal_approx(b._ultimate_cd(), 20.0 * 0.6), "the last phase is faster still")
	b._atk_cd = 99.0
	await _seconds(2.1)
	_check(_circles(b).size() == 4, "and drops four circles")
	b.hp = b.max_hp
	b.take_damage(1, Vector2.ZERO, false, player)
	_check(b.phase == 2, "a phase never goes back")
	game.get_node("HUD")._refresh_boss_bar()
	_check("第 3 階段" in game.get_node("HUD")._boss_name_lbl.text, "the boss bar names the phase")

func _test_ultimate() -> void:
	for id: String in ["boss_gorilla", "boss_corrupted_bear", "boss_cursed_samurai"]:
		var b := _boss(id, Vector2(90, 0)) # out of reach of the basic attack
		await physics_frame
		await physics_frame
		b._atk_cd = 99.0
		b._ult_cd = 0.0
		await physics_frame
		await physics_frame
		_check(b.is_casting(), "%s charges" % id)
		b.receive_shield_shockwave(Vector2.RIGHT, 0.0)
		_check(b.is_casting() and _circles(b).size() == 1, "%s: a shield shockwave does not stop it" % id)
		await _seconds(b._charge_left + 0.05)
		_check(player.max_hp - player.hp == roundi(player.max_hp * 0.5) and player.base_shield.layers == 3, "%s: the hit costs half of the maximum HP past a full shield (%d of %d)" % [id, player.max_hp - player.hp, player.max_hp])
		b._atk_cd = 99.0
		player.hp = player.max_hp
		while b._release_left > 0.0 or b._frenzy_left > 0.0:
			b._atk_cd = 99.0
			await physics_frame
		await physics_frame
		await physics_frame
		_check(b.is_weak() and "虛弱" in _bar(), "%s: weak afterwards" % id)
		var hp: int = b.hp
		b.take_damage(1000, Vector2.ZERO, false, player)
		_check(hp - b.hp == 1500, "%s: a weak boss takes half more damage" % id)
		b._atk_cd = 0.0
		b._ult_cd = 0.0
		await _seconds(2.7)
		_check(b.is_weak() and not b.is_casting() and b._attack_time < 0.0, "%s: it does nothing while it is weak" % id)
		await _seconds(0.5)
		_check(not b.is_weak(), "%s: the weak time ends" % id)
	var c := _boss("boss_gorilla")
	await physics_frame
	player.skill_invincible_timer = 5.0
	_check(not player.take_unblockable_hit(0.5, Vector2.ZERO, c) and player.hp == player.max_hp, "skill invincibility still stops an ultimate")
	player.skill_invincible_timer = 0.0
	player._invuln_timer = 0.5
	player.base_shield.absorb_hit()
	player.base_shield.tick(6.0)
	_check(player.take_unblockable_hit(0.5, Vector2.ZERO, c) and is_equal_approx(player.base_shield.regen_left, 10.0), "the short invulnerability does not, and the hit restarts the shield's wait")

func _bar() -> String:
	game.get_node("HUD")._refresh_boss_bar()
	return game.get_node("HUD")._boss_name_lbl.text

func _test_mage() -> void:
	var b := _boss("boss_skeleton_mage", Vector2(120, 0))
	await physics_frame
	await physics_frame
	b._start_beam()
	await _seconds(b._charge_left + 0.05)
	_check(player.max_hp - player.hp == roundi(player.max_hp * 0.35) and not b._weak_pending, "the beam costs its own share and leaves no weak time")
	b._release_left = 0.0
	b._start_ultimate()
	b._charge_left = 0.0
	b._release_ultimate()
	_check(b.apprentices().size() == 5 and b._weak_pending, "summoning is followed by the weak time")
	_check(b.apprentices()[0].max_hp == roundi(EnemyData_.compute_hp("boss_skeleton_mage", 40) * 0.5), "apprentices do not get the longer fight's HP")

func _test_king() -> void:
	var b := _boss("boss_gorilla")
	b.free()
	var king: CharacterBody2D = (load("res://scripts/slime_king.gd") as GDScript).new()
	king.setup("dungeon_king", player.global_position + Vector2(200, 0), world)
	world.boss_container.add_child(king)
	var hp: int = load("res://scripts/enemies/boss_rewards.gd").slime_king("dungeon_king")["hp"]
	_check(king.max_hp == hp and king.hp == hp, "slime king HP comes from the config")
	player.job_id = "warrior"
	await _seconds(0.7)
	_check(king.max_hp == roundi(hp * BossFight.side_mult_for(12, "warrior", 0)), "the job counts for slime kings too")
