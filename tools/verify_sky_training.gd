extends SceneTree

const Saves = preload("res://scripts/save_manager.gd")
const Account = preload("res://scripts/core/account_save.gd")
const Evidence = preload("res://tools/evidence_paths.gd")
var game: Node2D
var world: Node2D
var player: CharacterBody2D
var checks := 0
var failures := 0
var output := ""

func _initialize() -> void:
	var prefix := "user://training_%d_" % Time.get_ticks_usec()
	Saves.account_path = prefix + "account.json"
	Saves.save_path = prefix + "legacy.json"
	create_timer(45).timeout.connect(func() -> void: quit(1))
	_run.call_deferred()

func _check(ok: bool, detail: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		printerr("[FAIL] ", detail)

func _login(slot: int) -> void:
	var main_script = load("res://scripts/main.gd")
	main_script.pending_account_slot = slot
	game = load("res://scenes/main.tscn").instantiate()
	root.add_child(game)
	current_scene = game
	world = game.world
	player = game.player
	if world.current_scene != "sky_city":
		game.switch_scene("sky_city")
	game._respawn_timer.stop()

func _enemy(region: int, elite: bool) -> CharacterBody2D:
	for e in world.enemy_container.get_children():
		if not e.is_queued_for_deletion() and e.sky_region == region and e.is_sky_elite == elite:
			return e
	return null

func _population() -> void:
	var counts := {}
	for e in world.enemy_container.get_children():
		if e.is_queued_for_deletion():
			continue
		var cell: Vector2i = world.world_to_tile(e.home)
		var offset: Vector2i = (cell - world.CORE_TILE).abs()
		_check(world.sky_regions.get(cell) == e.sky_region and not world.is_safe_cell(cell), "region")
		_check(offset.x + offset.y >= 34 or absi(offset.x - offset.y) > 6, "clear entrance")
		var key: int = -e.sky_region if e.is_sky_elite else e.sky_region
		counts[key] = counts.get(key, 0) + 1
	for region in range(5, 9):
		_check(counts.get(-region) == 1 and counts.get(region, 0) > 0, "one elite and normals per island")

func _capture(label: String) -> void:
	if output.is_empty():
		return
	player.get_node("Camera2D").reset_smoothing()
	await process_frame
	await RenderingServer.frame_post_draw
	_check(root.get_texture().get_image().save_png(output.path_join(label + ".png")) == OK, label)

func _kill(region: int, count: int, summoned := false) -> void:
	var e := _enemy(region, true)
	player.teleport_to(e.home + Vector2(40, 0))
	if summoned:
		var summon = load("res://scripts/skills/skill_summon.gd").new()
		summon.setup(player, "mechanist_bot", "", {}, 1, player.global_position, 0.0)
		game.add_child(summon)
		e.take_damage(e.max_hp, Vector2.ZERO, false, summon)
		summon.free()
	else:
		e.take_damage(e.max_hp, Vector2.ZERO, false, player)
	_check(e.is_queued_for_deletion(), "player defeats elite")
	_check(Account.sky_elite_regions(Saves.load_account()).size() == count, "saved progress %d" % count)
	game._replenish_enemies()
	_check(_enemy(region, true) == null, "no respawn beside player")
	player.teleport_to(world.tile_to_world(world.CORE_TILE) + Vector2.DOWN * 80)
	game._replenish_enemies()
	_check(_enemy(region, true) != null, "replenished after leaving")

func _run() -> void:
	if OS.get_environment("SKY_DUAL_CAPTURE") == "1":
		output = Evidence.new_run_dir("sky_training_04")
		print("VERIFY_SKY_EVIDENCE ", output)
	var account := Account.create_empty_account()
	account.characters[0] = Account.create_character(0, "Astra", "female")
	account.characters[1] = Account.create_character(1, "Bram", "male")
	account.active_slot = 0
	_check(Saves.save_account(account), "create account")
	_login(0)
	await physics_frame
	await physics_frame
	_population()
	var elite := _enemy(5, true)
	var normal := _enemy(5, false)
	var bridge: Vector2 = world.tile_to_world(world.CORE_TILE - Vector2i(9, 9))
	player.teleport_to(bridge)
	elite.take_damage(10, Vector2.ZERO, false, player)
	_check(elite.hp == elite.max_hp, "bridge blocks damage")
	elite.max_hp = 1000
	elite.hp = 400
	for i in 300:
		elite.sky_regen(1.0 / 60.0)
	_check(elite.hp == 650, "elite 40% to 65% after five seconds")
	player.teleport_to(elite.home + Vector2(40, 0))
	await physics_frame
	elite.sky_regen(2.0)
	_check(elite.is_targeting(player) and elite.hp == 650, "aggro stops healing")
	await _capture("island")
	player.teleport_to(bridge)
	normal.global_position = normal.home + Vector2(10, 0)
	normal.hp = 1
	await physics_frame
	await physics_frame
	_check(not elite.is_targeting(player), "retreat breaks aggro")
	for i in 60:
		if normal.hp == normal.max_hp:
			break
		await physics_frame
	_check(normal.hp == normal.max_hp and normal.global_position.distance_to(normal.home) < 1, "return and heal")
	player.teleport_to(normal.home + Vector2(40, 0))
	normal.take_damage(normal.max_hp, Vector2.ZERO, false, player)
	_check(Account.sky_elite_regions(game._account_data).is_empty(), "normal does not count")
	var bot: CharacterBody2D = game.active_bots[0]
	var other := _enemy(8, true)
	var original := bot.global_position
	bot.global_position = other.home
	other.take_damage(other.max_hp, Vector2.ZERO, false, bot)
	bot.global_position = original
	_check(other.is_queued_for_deletion() and Account.sky_elite_regions(game._account_data).is_empty(), "AI does not earn credit")
	_kill(5, 1)
	_kill(5, 1)
	_kill(6, 2)
	_population()
	_check(world.interact_nearest(player), "wind crystal interaction")
	var msg: String = game.hud._toast_lbl.text
	_check("2/4" in msg and "西南、東南" in msg and "Lv.60" in msg, "remaining directions and level")
	await _capture("crystal")
	game.free()
	_login(1)
	await physics_frame
	_check(Account.sky_elite_regions(game._account_data).size() == 2, "second character resumes")
	_kill(5, 2)
	_kill(7, 3, true)
	_kill(8, 4)
	game.free()
	_login(0)
	_check(Account.sky_city_2_unlocked(game._account_data), "first character reloads unlock")
	player.teleport_to(world.tile_to_world(world.CORE_TILE) + Vector2.DOWN * 80)
	world.interact_nearest(player)
	_check("永久解鎖" in game.hud._toast_lbl.text and world.current_scene == "sky_city", "unlock hint only")
	await _capture("unlocked")
	game.free()
	Saves.delete_account_save()
	print("VERIFY_SKY_TRAINING %d checks, %d failures" % [checks, failures])
	quit(1 if failures else 0)
