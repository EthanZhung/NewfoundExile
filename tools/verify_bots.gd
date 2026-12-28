extends SceneTree

var game: Node2D
var world: Node2D
var player: CharacterBody2D
var hud: CanvasLayer
var saves: GDScript
var slime_script: GDScript
var checks := 0
var failures := 0
const SWITCH_TIMEOUT_MS := 60000
var _switch_timed_out := false

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	await process_frame
	saves = load("res://scripts/save_manager.gd")
	slime_script = load("res://scripts/slime.gd")
	saves.save_path = "user://verify_bots_%s.json" % Time.get_ticks_usec()
	_open_game()
	game.switch_scene("dungeon")
	_check(game.active_bots.size() == 5, "Initial dungeon spawns five bots")
	if game.active_bots.size() != 5:
		quit(1)
		return
	await _check_roster_and_saves()
	if _switch_timed_out:
		saves.delete_save()
		print("VERIFY_BOTS %d checks, %d failures (切場逾時，提前停止)" % [checks, failures])
		quit(1)
		return
	await _check_battle()
	await _check_navigation()
	saves.delete_save()
	print("VERIFY_BOTS %d checks, %d failures" % [checks, failures])
	quit(1 if failures else 0)

func _open_game() -> void:
	game = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	root.add_child(game)
	world = game.get_node("World")
	player = game.get_node("Player")
	hud = game.get_node("HUD")

func _check(value: bool, message: String) -> void:
	checks += 1
	if not value:
		failures += 1
		printerr("[FAIL] ", message)

func _check_roster() -> Array[String]:
	var ids: Array[String] = []
	for bot in game.active_bots:
		ids.append(bot.bot_id)
	var unique := {}
	for id in ids:
		unique[id] = true
	_check(unique.size() == 5 and world.bot_container.get_child_count() == 5 and get_nodes_in_group("bots").size() == 5,
		"Exactly five unique, attached bots on %s" % world.current_scene)
	return ids

func _check_roster_and_saves() -> void:
	_check(game.bot_roster.roster.size() == 22, "22 persistent identities")
	var first := _check_roster()
	var before: CharacterBody2D = game.active_bots[0]
	var before_id: String = before.bot_id
	var first_records := {}
	for bot in game.active_bots:
		bot.gain_exp(7)
		first_records[bot.bot_id] = game.bot_roster.get_bot_record(bot.bot_id)
	_check(game.invite_all_eligible() == 5 and game.get_party_bots().size() == 5, "All starting dungeon bots are eligible")
	var record: Dictionary = game.bot_roster.get_bot_record(before_id)
	var stray := Node2D.new()
	stray.set_script(load("res://scripts/wind_projectile.gd"))
	stray.setup(Vector2.ZERO, Vector2.RIGHT, 1, false, world, 430.0, 235.0, 0.0, null, false)
	game.add_child(stray)
	var travel_cell: Vector2i = world.CORE_TILE + world.TRAVEL_NPC_OFFSET
	_check(world.try_interact_prop(travel_cell, player) and hud._travel_panel.visible,
		"Travel NPC opens TravelPanel in dungeon")
	var sky_btn := hud.find_child("TravelTo_sky_city", true, false) as Button
	_check(sky_btn != null, "Travel NPC provides Sky City option")
	if sky_btn != null:
		sky_btn.pressed.emit()
		# The switch takes 1.1-1.5 s, but several times longer while Windows throttles the CPU. Going
		# on before it ends would fail every later check, so wait for the real end.
		var t_limit := Time.get_ticks_msec() + SWITCH_TIMEOUT_MS
		while game._is_transitioning and Time.get_ticks_msec() < t_limit:
			await process_frame
		if game._is_transitioning:
			_switch_timed_out = true
			_check(false, "切場逾時：%d 秒內沒有切換完成，後面的檢查不執行" % (SWITCH_TIMEOUT_MS / 1000))
			return
		await process_frame
	_check(world.current_scene == "sky_city", "Travel NPC uses the normal switch flow")
	_check_roster()
	_check(world.enemy_container.get_child_count() > 0, "Sky City has training monsters")
	_check(game.get_party_bots().is_empty() and (not is_instance_valid(before) or not before.is_inside_tree()), "Switch removes old actors and dissolves party")
	_check(not is_instance_valid(stray) or not stray.is_inside_tree(), "Switch removes even projectiles outside their container")
	_check(game.invite_all_eligible() == 0, "Lv.1 cannot invite Lv.8–11 sky candidates")
	_to_level_10(player)
	_check(player.level >= 10 and game.invite_all_eligible() == 5, "Lv.10+ can invite every sky candidate")
	game.switch_scene("dungeon")
	_check(world.current_scene == "dungeon", "Switch returns cleanly to dungeon")
	var second := _check_roster()
	for id in first:
		_check(id not in second, "Returned roster excludes prior bot " + id)
	var key := InputEventKey.new()
	key.keycode = KEY_M
	key.pressed = true
	Input.parse_input_event(key)
	await process_frame
	_check(world.current_scene == "dungeon", "M key does not bypass travel NPC inside dungeon")
	game.switch_scene("sky_city")
	game.switch_scene("dungeon")
	var third := _check_roster()
	for id in second:
		_check(id not in third, "Third roster excludes previous visit " + id)
	var returning := 0
	var kept_progress := true
	for bot in game.active_bots:
		if first_records.has(bot.bot_id):
			returning += 1
			kept_progress = kept_progress and bot.level == first_records[bot.bot_id].level and bot.exp == first_records[bot.bot_id].exp
	_check(returning >= 4 and kept_progress, "Reappearing bots are spawned with their own progression")
	_check(game.bot_roster.get_bot_record(before_id) == record, "Inactive bot retains progression")
	_check(saves.save_game(player, world, game.bot_roster), "Write v2 save")
	var stored: Dictionary = saves._read(saves.save_path)
	_check(stored.get("version") == 2, "v2 file reads back")
	var broken: Dictionary = stored.bots.duplicate(true)
	broken.active_by_scene.dungeon[1] = broken.active_by_scene.dungeon[0]
	_check(not game.bot_roster.deserialize(broken), "Duplicate IDs rejected without replacing roster")
	_check(_check_roster() == third and game.bot_roster.active_by_scene.dungeon == third, "Rejected data leaves active roster intact")
	game.invite_all_eligible()
	game.free()
	_open_game()
	_check(_check_roster() == third and game.get_party_bots().is_empty(), "Reopening loads the same five with an empty party")
	_check(game.bot_roster.get_bot_record(before_id) == record, "v2 reload keeps inactive progression")
	_check(saves.save_game(player, world), "Legacy API can write v1 fixture")
	_check(saves._read(saves.save_path).get("version") == 1, "Legacy file is v1")
	game.free()
	_open_game()
	_check_roster()
	_check(game.bot_roster.get_bot_record(before_id).exp == 0, "v1 load initializes bot progress")
	_check(saves.save_game(player, world, game.bot_roster) and saves._read(saves.save_path).get("version") == 2, "v1 migrates on save")
	game.active_bots[0].gain_exp(11)
	game.restart_adventure()
	_check(game.bot_roster.get_bot_record(before_id).exp == 0 and game.get_party_bots().is_empty(), "Restart resets progress and party")
	_check(world.current_scene == "star_ring_origin" and not game.tutorial_completed and game.active_bots.is_empty(), "Restart safely returns to onboarding")
	game.switch_scene("dungeon")
	_check_roster()

func _check_battle() -> void:
	# These checks cover bot combat mechanics in the dungeon centre, where the fixture has always
	# fought. Monsters ignore anyone inside the safe zone (DEC-345, covered by verify_safe_zones.gd),
	# so the zone is switched off for this block and restored at its end.
	world._safe_zone_radius = 0.0
	_clear_enemies()
	player.set_physics_process(false)
	game._hunt_timer.stop()
	var arena: Vector2 = world.tile_to_world(world.CORE_TILE + Vector2i(-2, 2))
	player.global_position = arena + Vector2(0, 600)
	var bot: CharacterBody2D = game.active_bots[0]
	bot.global_position = arena
	bot.hunt_allowed = true
	bot.set_physics_process(true)
	var green := _spawn_slime(arena + Vector2(16, 0))
	green.hp = 1
	_check(green._choose_target() == bot, "Monster picks nearest bot instead of remote player")
	var player_exp: int = player.exp
	var previous_total := _total_exp(bot)
	await _frames(45)
	_check(not is_instance_valid(green) and _total_exp(bot) - previous_total == 55, "Autonomous melee kill awards bot 55 EXP")
	_check(player.exp == player_exp and world.loot_container.get_child_count() == 0, "Solo bot kill awards player neither XP nor drops")
	var xp_needed := 0
	for level in range(bot.level, 10):
		xp_needed += game.bot_roster.exp_to_next(level)
	bot.gain_exp(xp_needed - bot.exp - 1)
	_check(bot.level == 9 and bot.job_id == "novice", "Level 9 bot is still novice")
	bot.gain_exp(1)
	_check(bot.level == 10 and bot.job_id == game.bot_roster.get_bot_record(bot.bot_id).target_job, "Lv.10 bot auto-advances")
	_check(not game._bot_save_timer.is_stopped(), "Bot experience schedules a deferred save")
	await _frames(161)
	_check(game._bot_save_timer.is_stopped() and saves._read(saves.save_path).bots.roster[bot.bot_id].level == 10, "Bot save fires after idle and stores progress")

	for attempt in range(2):
		if game.active_bots.any(func(b: CharacterBody2D) -> bool: return game.bot_roster.get_bot_record(b.bot_id).target_job == "wind_mage"):
			break
		game.switch_scene("sky_city")
		game.switch_scene("dungeon")
	world._safe_zone_radius = 0.0  # reloading the dungeon restored the zone
	_clear_enemies()
	game._hunt_timer.stop()
	player.global_position = arena + Vector2(0, 600)
	var mage: CharacterBody2D
	for candidate in game.active_bots:
		if game.bot_roster.get_bot_record(candidate.bot_id).target_job == "wind_mage":
			mage = candidate
			break
	_check(mage != null, "Wind Mage candidate available in at most two visits")
	if mage != null:
		_to_level_10(mage)
		mage.global_position = arena
		mage.hunt_allowed = true
		mage.set_physics_process(true)
		var ranged := _spawn_slime(arena + Vector2(-72, 0))
		ranged.hp = 1
		previous_total = _total_exp(mage)
		var saw_bolt := false
		var had_light := false
		for i in range(70):
			await physics_frame
			for bolt in world.projectile_container.get_children():
				saw_bolt = true
				had_light = had_light or bolt.get_children().any(func(child: Node) -> bool: return child is PointLight2D)
			if not is_instance_valid(ranged):
				break
		_check(saw_bolt and not had_light, "Bot wind bolt has no light")
		_check(saw_bolt and not is_instance_valid(ranged) and _total_exp(mage) - previous_total == 55, "Autonomous ranged kill credits the caster")
		mage.set_physics_process(false)

	_to_level_10(player)
	player.global_position = arena + Vector2(0, 50)
	_check(game.invite_all_eligible() == 5, "Party fills with five bots")
	var party: Array = game.get_party_bots()
	for member in party:
		member.global_position = arena
	_check(player.collision_layer == 2 and player.collision_mask == 17 and party[0].collision_layer == 32 and party[0].collision_mask == 17,
		"Player and bot physics masks permit passing")
	party[1].global_position = arena + Vector2(321, 0)
	party[2].base_shield.drain() # SHIELD-001: one blow must down the bot, not take a shield layer
	party[2].take_damage(10000, Vector2.ZERO)
	_check(party[2].is_downed() and party[2].collision_layer == 0 and party[2].in_party, "Downed bot retains slot and party with no collision")
	var before: Array[int] = []
	for member in party:
		before.append(_total_exp(member))
	player_exp = _total_exp(player)
	var target := _spawn_slime(arena)
	_check(target.collision_mask == (1 | 2 | 4 | 32), "Slime collides with player and bots")
	target.take_damage(10000, Vector2.ZERO, false, party[0])
	var drops: int = world.loot_container.get_child_count()
	target.take_damage(10000, Vector2.ZERO, false, player)
	_check(drops >= 2 and world.loot_container.get_child_count() == drops, "Party kill drops loot exactly once")
	_check(_total_exp(player) - player_exp == 26, "Nearby player gets augmented share without attacking")
	_check(_total_exp(party[0]) - before[0] == 27, "Killer receives the integer remainder")
	_check(_total_exp(party[1]) == before[1] and _total_exp(party[2]) == before[2], "Far and downed members get no XP")
	_check(_total_exp(party[3]) - before[3] == 26 and _total_exp(party[4]) - before[4] == 26, "Nearby non-attacking teammates share XP")
	var claimed := _spawn_slime(arena)
	claimed.take_damage(1, Vector2.ZERO, false, player)
	game.remove_bot_from_party(party[0].bot_id)
	party[0].hunt_allowed = true
	_check(claimed.is_engaged_with_player_side() and not party[0].can_attack_enemy(claimed), "Solo hunter avoids player-engaged target")
	world._clear_container(world.enemy_container)
	_check(game.invite_bot(party[0].bot_id), "A removed bot can rejoin")
	party[2].set_physics_process(true)
	await _frames(366)
	_check(not party[2].is_downed() and party[2].in_party and party[2].hp == party[2].max_hp, "Revival after six seconds restores HP and party")
	party[2].base_shield.drain() # SHIELD-001: the recovery check needs real HP damage
	party[2].take_damage(45, Vector2.ZERO)
	var damaged: int = party[2].hp
	await _frames(295)
	_check(party[2].hp == damaged, "Five-second out-of-combat threshold")
	await _frames(80)
	_check(party[2].hp == damaged + roundi(party[2].max_hp * 0.08), "Out-of-combat recovery tick heals eight percent")
	_check(game.remove_bot_from_party(party[2].bot_id) and game.get_party_bots().size() == 4, "Removing a member releases its slot")
	game.disband_party()
	_check(game.get_party_bots().is_empty(), "Disband clears all party membership")
	_clear_enemies()
	player.reset_new_character()
	_to_level_10(player)
	player.allocate_stat("hit", 45)
	player.advance_job("wind_mage")
	player.global_position = arena
	player.select_slot(0)
	party[0].global_position = arena + Vector2(96, 60)
	var crossing := _spawn_slime(arena + Vector2(96, 0), "purple")
	crossing.set_physics_process(true)
	_check(crossing._choose_target() == party[0], "Test monster pursues the bot across the intended shot")
	seed(42)
	player._action_cd = 0.0
	player._do_primary_action(crossing.global_position)
	await _frames(24)
	_check(crossing.hp < crossing.max_hp and crossing.is_engaged_with_player_side(),
		"Player wind still hits a monster that moves toward a nearby bot")
	world._safe_zone_radius = world.get_safe_zone_radius()

func _check_navigation() -> void:
	var door: Vector2i = world.CORE_TILE + Vector2i(6, 0)
	_check(not world.is_cell_walkable_for_bot(door), "Closed wooden door blocks grid")
	_check(world.try_interact_prop(door, player) and world.is_cell_walkable_for_bot(door), "Opened door updates its grid cell")
	_check(world.try_interact_prop(door, player) and not world.is_cell_walkable_for_bot(door), "Closing the door restores blocking")
	game.switch_scene("sky_city")
	_check_roster()
	_check(game.active_bots.filter(func(bot: CharacterBody2D) -> bool: return bot.hunt_allowed).is_empty(), "Solo Sky City sends no bot hunting")
	world._clear_container(world.enemy_container)
	game._replenish_enemies()
	_check(world.enemy_container.get_child_count() > 0, "Sky City replenishes training monsters")
	_to_level_10(player)
	game.invite_all_eligible()
	var follower: CharacterBody2D = game.get_party_bots()[0]
	var start: Vector2 = world.tile_to_world(world.CORE_TILE + Vector2i(5, 5))
	var finish: Vector2 = world.tile_to_world(world.CORE_TILE + Vector2i(14, 14))
	var path: PackedVector2Array = world.find_bot_path(start, finish)
	_check(path.has(world.tile_to_world(world.CORE_TILE + Vector2i(8, 8))), "Path uses the southeast bridge")
	follower.global_position = start
	for member in game.get_party_bots():
		member.set_physics_process(member == follower)
	for step in range(1, 4):
		player.global_position = start.lerp(finish, step / 3.0)
		await _frames(90)
	_check(world.world_to_tile(follower.global_position).x >= world.CORE_TILE.x + 12,
		"Follower physically crosses the diagonal bridge within the snap-back range")
	follower.global_position = finish + Vector2(500, 0)
	await _frames(3)
	_check(follower.global_position.distance_to(finish) <= 64.0, "Distant follower safely rejoins")
	for member in game.get_party_bots():
		member.global_position = finish
	var earned := _total_exp(player)
	var xp_bug_target := _spawn_slime(finish)
	xp_bug_target.take_damage(999, Vector2.ZERO, false, player)
	_check(_total_exp(player) - earned == 23, "Full party kill rounds pool to 138 and awards 23 EXP each")

func _clear_enemies() -> void:
	world._clear_container(world.enemy_container)
	world._clear_container(world.loot_container)
	for bot in game.active_bots:
		bot.set_physics_process(false)
		bot.hunt_allowed = false

func _spawn_slime(pos: Vector2, kind: String = "green") -> CharacterBody2D:
	var slime := CharacterBody2D.new()
	slime.set_script(slime_script)
	slime.setup(kind, pos, world)
	world.enemy_container.add_child(slime)
	slime.set_physics_process(false)
	return slime

func _to_level_10(actor: Node) -> void:
	var need: int = -int(actor.exp)
	for lv in range(int(actor.level), 10):
		need += int(player.get_exp_to_next(lv))
	actor.gain_exp(maxi(1, need))

func _total_exp(actor: Node) -> int:
	var total: int = actor.exp
	for level in range(1, actor.level):
		total += game.bot_roster.exp_to_next(level)
	return total

func _frames(count: int) -> void:
	for i in range(count):
		await physics_frame
