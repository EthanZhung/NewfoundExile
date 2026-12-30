extends SceneTree

const Registry = preload("res://scripts/world_registry.gd")

var saves: GDScript
var slime_script: GDScript
var slime_king_script: GDScript
var bot_roster_script: GDScript
var game: Node2D
var world: Node2D
var player: CharacterBody2D
var hud: CanvasLayer
var _case_checks := 0
var _case_failures := 0
var _current_id := ""

func _initialize() -> void:
	_run.call_deferred()
	create_timer(90.0).timeout.connect(func():
		printerr("[FAIL] Base regression verification timed out")
		if saves != null:
			saves.delete_save()
		quit(1)
	)

func _run() -> void:
	await process_frame
	saves = load("res://scripts/save_manager.gd")
	slime_script = load("res://scripts/slime.gd")
	slime_king_script = load("res://scripts/slime_king.gd")
	bot_roster_script = load("res://scripts/bot_roster.gd")
	saves.save_path = "user://verify_base_regression_%d.json" % Time.get_ticks_usec()
	var registry: Array[Dictionary] = [
		{"id": "BASE-01", "name": "Leveling and monster growth", "fn": _check_base_01},
		{"id": "BASE-02", "name": "Party system", "fn": _check_base_02},
		{"id": "BASE-03", "name": "AI roster and active bots", "fn": _check_base_03},
		{"id": "BASE-04", "name": "Boss combat and rewards", "fn": _check_base_04},
		{"id": "BASE-05", "name": "Loot drops and full inventory", "fn": _check_base_05},
		{"id": "BASE-06", "name": "Jobs and advancement", "fn": _check_base_06},
		{"id": "BASE-07", "name": "Map design and spawns", "fn": _check_base_07},
		{"id": "BASE-08", "name": "Normal monsters and kill rewards", "fn": _check_base_08},
		{"id": "BASE-09", "name": "Inventory slots and save/load", "fn": _check_base_09},
		{"id": "BASE-10", "name": "Minimap rendering and updates", "fn": _check_base_10},
		{"id": "BASE-11", "name": "Buy and sell NPC", "fn": _check_base_11},
		{"id": "BASE-12", "name": "PR-02 subtraction contract", "fn": _check_base_12},
	]
	var total_checks := 0
	var total_failures := 0
	for entry: Dictionary in registry:
		_current_id = str(entry["id"])
		_case_checks = 0
		_case_failures = 0
		saves.delete_save()
		_open_game()
		var fn: Callable = entry["fn"]
		await fn.call()
		_close_game()
		total_checks += _case_checks
		total_failures += _case_failures
		var verdict := "PASS" if _case_failures == 0 else "FAIL"
		print("BASE_CHECK %s %s (checks=%d, failures=%d)" % [_current_id, verdict, _case_checks, _case_failures])
	saves.delete_save()
	print("VERIFY_BASE_REGRESSION %d checks, %d failures" % [total_checks, total_failures])
	quit(0 if total_failures == 0 else 1)

func _open_game() -> void:
	game = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	root.add_child(game)
	world = game.get_node("World")
	player = game.get_node("Player")
	hud = game.get_node("HUD")

func _close_game() -> void:
	if is_instance_valid(game):
		game.free()
	game = null
	world = null
	player = null
	hud = null

func _check(ok: bool, context: String) -> void:
	_case_checks += 1
	if not ok:
		_case_failures += 1
		printerr("[FAIL][%s] %s" % [_current_id, context])

func _total_exp(actor: Node) -> int:
	var total: int = actor.exp
	for lv in range(1, actor.level):
		total += int(bot_roster_script.exp_to_next(lv))
	return total

func _level_player_to(target_level: int) -> void:
	while player.level < target_level and player.level < player.MAX_LEVEL:
		player.gain_exp(player.get_exp_to_next() - player.exp)

func _check_base_01() -> void:
	_check(player.MAX_LEVEL == 150 and player.get_max_level() == 150, "Player MAX_LEVEL is 150")
	_check(player.level == 1 and player.exp == 0 and player.max_hp == 100
		and int(player.computed_stats.get("attack", -1)) == 12 and player.unspent_stat_points == 0,
		"Fresh player starts at Lv.1 with initial StatCalculator stats")
	var first_needed: int = player.get_exp_to_next()
	player.gain_exp(first_needed)
	_check(player.level == 2 and player.exp == 0 and player.max_hp == 106 and player.hp == 106
		and player.unspent_stat_points == 5,
		"gain_exp advances to Lv.2, raises HP by the novice level growth and grants 5 free stat points")
	player.gain_exp(1000000000)
	_check(player.level == 150 and player.exp == 0 and player.unspent_stat_points == 745,
		"gain_exp caps cleanly at Lv.150 with zero overflow EXP and 745 total points")
	player.gain_exp(1000000)
	_check(player.level == 150 and player.exp == 0 and player.unspent_stat_points == 745,
		"Further EXP at MAX_LEVEL stays capped with zero extra points")
	var tiers: Dictionary = slime_script.TIERS
	_check(tiers.has("green") and tiers.has("orange") and tiers.has("purple"),
		"SlimeScript.TIERS defines green, orange, and purple")
	var g: Dictionary = tiers["green"]
	var o: Dictionary = tiers["orange"]
	var p: Dictionary = tiers["purple"]
	_check(int(g.level) < int(o.level) and int(o.level) < int(p.level), "Slime tier levels strictly increase")
	_check(int(g.hp) < int(o.hp) and int(o.hp) < int(p.hp), "Slime tier HP strictly increases")
	_check(int(g.damage) < int(o.damage) and int(o.damage) < int(p.damage), "Slime tier damage strictly increases")
	_check(int(g.exp) < int(o.exp) and int(o.exp) < int(p.exp), "Slime tier EXP strictly increases")

func _check_base_02() -> void:
	game.switch_scene(Registry.SCENE_DUNGEON)
	_check(game.active_bots.size() == 5 and game.get_party_bots().is_empty(),
		"Dungeon spawns 5 active bots with empty party")
	var bot0: CharacterBody2D = game.active_bots[0]
	var bot1: CharacterBody2D = game.active_bots[1]
	_check(game.can_invite_bot(bot0) and player.can_invite_bot_level(bot0.level),
		"Lv.1 player meets dungeon bot invite level precondition")
	_check(game.invite_bot(bot0.bot_id) and game.get_party_bots().size() == 1 and bot0.in_party,
		"invite_bot adds eligible bot to party")
	_check(not game.invite_bot(bot0.bot_id) and game.get_party_bots().size() == 1,
		"Duplicate invite for existing party member is rejected")
	_check(game.invite_bot(bot1.bot_id) and game.get_party_bots().size() == 2,
		"Second bot joins party")
	_check(game.remove_bot_from_party(bot0.bot_id) and not bot0.in_party and game.get_party_bots().size() == 1,
		"remove_bot_from_party removes target member")
	_check(not game.remove_bot_from_party(bot0.bot_id), "Removing non-member returns false")
	game.disband_party()
	_check(game.get_party_bots().is_empty() and not bot1.in_party, "disband_party clears all members")
	game.switch_scene(Registry.SCENE_SKY_CITY)
	var sky_bot: CharacterBody2D = game.active_bots[0]
	_check(not player.can_invite_bot_level(sky_bot.level) and not game.can_invite_bot(sky_bot) and not game.invite_bot(sky_bot.bot_id),
		"Lv.1 player cannot invite high-level sky_city bots")
	_level_player_to(10)
	_check(player.can_invite_bot_level(sky_bot.level) and game.can_invite_bot(sky_bot)
		and game.invite_bot(sky_bot.bot_id) and game.get_party_bots().size() == 1,
		"Lv.10 player can invite sky_city bots")

func _check_base_03() -> void:
	_check(game.bot_roster.roster.size() == 22, "Bot roster contains 22 persistent identities")
	for scene_id: String in [Registry.SCENE_DUNGEON, Registry.SCENE_SKY_CITY]:
		game.switch_scene(scene_id)
		var unique := {}
		var attached := true
		for bot in game.active_bots:
			unique[bot.bot_id] = true
			attached = attached and is_instance_valid(bot) and bot.is_inside_tree() and bot.get_parent() == world.bot_container
		_check(game.active_bots.size() == 5 and unique.size() == 5 and world.bot_container.get_child_count() == 5 and attached,
			"5 unique active bots attached in bot_container on " + scene_id)
	var test_id := "dg_01"
	var initial: Dictionary = game.bot_roster.get_bot_record(test_id)
	var xp_to_9 := 0
	for lv in range(int(initial.level), 9):
		xp_to_9 += int(bot_roster_script.exp_to_next(lv))
	var r9: Dictionary = game.bot_roster.apply_bot_exp(test_id, xp_to_9)
	_check(int(r9.get("new_level", 0)) == 9 and str(r9.get("new_job", "")) == "novice" and not bool(r9.get("auto_advanced", true)),
		"Bot remains novice at Lv.9")
	var r10: Dictionary = game.bot_roster.apply_bot_exp(test_id, int(bot_roster_script.exp_to_next(9)))
	_check(int(r10.get("new_level", 0)) == 10 and bool(r10.get("auto_advanced", false))
		and str(r10.get("new_job", "")) == str(initial.target_job),
		"apply_bot_exp auto-advances bot at Lv.10")
	var r30: Dictionary = game.bot_roster.apply_bot_exp(test_id, 100000000)
	_check(int(r30.get("new_level", 0)) == 30 and int(r30.get("exp", -1)) == 0,
		"apply_bot_exp caps bot at Lv.30 with zero overflow EXP")
	var r_extra: Dictionary = game.bot_roster.apply_bot_exp(test_id, 500)
	var rec30: Dictionary = game.bot_roster.get_bot_record(test_id)
	_check(r_extra.is_empty() and int(rec30.level) == 30 and int(rec30.exp) == 0,
		"apply_bot_exp ignores further EXP at Lv.30")

func _check_base_04() -> void:
	game.switch_scene(Registry.SCENE_DUNGEON)
	var kings := {}
	for b in world.boss_container.get_children():
		if b.get_script() == slime_king_script:
			kings[b.boss_id] = b
	_check(kings.size() == 2 and kings.has("dungeon_king") and kings.has("sky_king"),
		"Dungeon spawns both slime kings (dungeon_king + sky_king moved from Sky City, DEC-345)")
	var rewards: GDScript = load("res://scripts/enemies/boss_rewards.gd")
	var sky_boss: CharacterBody2D = kings.get("sky_king")
	_check(sky_boss != null and sky_boss.hp == rewards.slime_king("sky_king")["hp"] and sky_boss.max_hp == sky_boss.hp and not sky_boss.is_enraged,
		"sky_king starts in the dungeon with full HP")
	var boss: CharacterBody2D = kings.get("dungeon_king")
	_check(boss.get_script() == slime_king_script and boss.boss_id == "dungeon_king"
		and boss.hp == rewards.slime_king("dungeon_king")["hp"] and boss.max_hp == boss.hp and not boss.is_enraged,
		"Dungeon boss is initialized as dungeon_king with full HP")
	player.global_position = boss.global_position + Vector2(32, 0)
	world._clear_container(world.loot_container)
	var full: int = boss.max_hp
	boss.take_damage(100, Vector2.ZERO, false, player)
	_check(boss.hp == full - 100 and not boss.is_enraged, "take_damage reduces boss HP without early enrage")
	@warning_ignore("integer_division")
	var half := full / 2
	boss.take_damage(half, Vector2.ZERO, false, player)
	_check(boss.hp == full - 100 - half and boss.is_enraged and boss.has_summoned_minions,
		"Boss triggers enrage below 50% HP and summons minions")
	var defeated_names: Array[String] = []
	boss.boss_defeated.connect(func(bname: String): defeated_names.append(bname))
	boss.take_damage(full, Vector2.ZERO, false, player)
	var expected_drop_count: int = slime_king_script.BOSS_CONFIGS["dungeon_king"]["drops"].size() + 1
	_check(defeated_names.size() == 1 and defeated_names[0] == boss.boss_name,
		"Killing boss emits boss_defeated with boss name")
	_check(world.loot_container.get_child_count() >= expected_drop_count,
		"Killing boss spawns gold and guaranteed drop items")
	game.switch_scene(Registry.SCENE_SKY_CITY)
	_check(world.boss_container.get_child_count() == 0 and world.enemy_container.get_child_count() > 0,
		"Sky City has training monsters and no boss")

func _check_base_05() -> void:
	game.switch_scene(Registry.SCENE_DUNGEON)
	world._clear_container(world.loot_container)
	var drop: Area2D = world.spawn_loot("berry", 3, player.global_position + Vector2(64, 0), 10.0)
	_check(drop != null and drop.get_parent() == world.loot_container and world.loot_container.get_child_count() == 1
		and drop.item_id == "berry" and drop.amount == 3,
		"world.spawn_loot adds configured LootDrop node into loot_container")
	_check(player.pickup_item("berry", 3) and player.get_item_count("berry") == 3,
		"player.pickup_item inserts items into inventory")
	var filled := 0
	while filled < 300 and player.pickup_item("novice_club", 1):
		filled += 1
	var occupied := 0
	for slot: Dictionary in player.slots:
		if not slot.is_empty():
			occupied += 1
	_check(occupied == 248, "All 248 slots can be filled")
	_check(not player.can_pickup_item("novice_club", 1) and not player.pickup_item("novice_club", 1)
		and not player.pickup_item("slime_gel", 1),
		"player.pickup_item rejects new items when all 248 slots are full")
	var gold_before: int = player.gold
	_check(player.pickup_item("gold_coin", 25) and player.gold == gold_before + 25,
		"Currency pickup still succeeds when all 248 slots are full")

func _check_base_06() -> void:
	var item_db: Node = root.get_node("ItemDB")
	var advanced_jobs: Array = item_db.ADVANCED_JOBS
	_check(advanced_jobs.size() == 6 and "warrior" in advanced_jobs and "ninja" in advanced_jobs
		and "lancer" in advanced_jobs and "mechanist" in advanced_jobs
		and "druid" in advanced_jobs and "mage" in advanced_jobs,
		"ItemDB.ADVANCED_JOBS lists all 6 V2 jobs")
	_check(not player.can_advance_job() and not player.advance_job("warrior") and player.job_id == "novice",
		"advance_job is blocked at Lv.1")
	_level_player_to(9)
	_check(not player.can_advance_job() and not player.advance_job("warrior") and player.job_id == "novice",
		"advance_job is blocked at Lv.9")
	var expected_weapons := {
		"warrior": "class_greatsword",
		"ninja": "class_ninja_dagger",
		"lancer": "class_lancer_lance",
		"mechanist": "class_mechanist_pistol",
		"druid": "class_druid_staff",
		"mage": "class_mage_grimoire",
	}
	var seen_skills := {}
	for job: String in advanced_jobs:
		player.reset_new_character()
		_level_player_to(10)
		_check(player.can_advance_job() and player.advance_job(job) and player.job_id == job,
			"advance_job succeeds at Lv.10 for " + job)
		_check(str(player.slots[0].get("id", "")) == expected_weapons[job]
			and player.get_default_weapon_id(job) == expected_weapons[job],
			"Slot 0 updates to class default weapon for " + job)
		var skill: Dictionary = item_db.get_active_skill(job)
		var skill_name := str(skill.get("name", ""))
		seen_skills[skill_name] = true
		_check(not skill.is_empty() and skill == player.get_active_skill_spec()
			and skill_name != "" and float(skill.get("cooldown", 0.0)) > 0.0,
			"ItemDB.get_active_skill provides active skill spec for " + job)
	_check(seen_skills.size() == 6, "Each advanced job maps to a distinct active skill")
	_check(not player.can_advance_job() and not player.advance_job("warrior"),
		"Cannot advance a second time after leaving novice")

func _check_base_07() -> void:
	var expected_scenes: Array[String] = [
		"star_ring_origin",
		"star_ring_city",
		"village_warrior",
		"village_ninja",
		"village_lancer",
		"village_mechanist",
		"village_druid",
		"village_mage",
		"dungeon",
		"sky_city",
		"sky_city_2",
	]
	_check(Registry.SCENES.size() == 12 + Registry.WILD_MAPS.size(), "WorldRegistry.SCENES defines 12 scenes and the wild maps")
	for scene_id: String in expected_scenes:
		_check(Registry.SCENES.has(scene_id) and Registry.is_valid_scene(scene_id),
			"WorldRegistry.SCENES contains " + scene_id)
		var loaded: bool = world.load_scene(scene_id)
		var spawn: Vector2i = world.get_spawn_tile()
		var in_bounds: bool = spawn.x >= 0 and spawn.x < int(world.MAP_W) and spawn.y >= 0 and spawn.y < int(world.MAP_H)
		_check(loaded and world.current_scene == scene_id and in_bounds,
			"world.load_scene loads valid spawn tile for " + scene_id)
		_check(world.is_cell_walkable_for_bot(spawn) and not world.has_wall(spawn)
			and not world.has_barrier(spawn) and not world.placed_props.has(spawn)
			and world.get_floor_type(spawn) >= 0,
			"Spawn tile is walkable and unobstructed in " + scene_id)

func _check_base_08() -> void:
	game.switch_scene(Registry.SCENE_DUNGEON)
	var kinds := {}
	for enemy in world.enemy_container.get_children():
		if enemy.get_script() == slime_script:
			kinds[str(enemy.kind)] = true
	_check(world.enemy_container.get_child_count() > 0
		and kinds.has("green") and kinds.has("orange") and kinds.has("purple"),
		"Dungeon spawns green, orange, and purple slimes in enemy_container")
	world._clear_container(world.enemy_container)
	world._clear_container(world.loot_container)
	game._hunt_timer.stop()
	for bot in game.active_bots:
		bot.set_physics_process(false)
		bot.hunt_allowed = false
	var arena: Vector2 = world.tile_to_world(world.CORE_TILE + Vector2i(-2, 2))
	player.global_position = arena
	var slime := CharacterBody2D.new()
	slime.set_script(slime_script)
	slime.setup("green", arena + Vector2(36, 0), world)
	world.enemy_container.add_child(slime)
	slime.set_physics_process(false)
	var exp_before := _total_exp(player)
	slime.take_damage(10, Vector2.ZERO, false, player)
	_check(slime.hp == int(slime_script.TIERS["green"].hp) - 10, "Slime take_damage reduces HP")
	slime.take_damage(999, Vector2.ZERO, false, player)
	var gained := _total_exp(player) - exp_before
	var dropped_ids := {}
	for item in world.loot_container.get_children():
		dropped_ids[str(item.item_id)] = true
	_check(gained == int(slime_script.TIERS["green"].exp), "Killing slime grants player expected EXP")
	_check(world.loot_container.get_child_count() >= 2 and dropped_ids.has("slime_gel") and dropped_ids.has("gold_coin"),
		"Killing slime spawns slime_gel and gold_coin drops")

func _check_base_09() -> void:
	_check(player.slots.size() == 248 and player.TOTAL_SLOTS == 248 and player.get_backpack_capacity() == 240, "Player has 8 hotbar and 240 bag slots")
	_check(player.pickup_item("slime_gel", 5) and player.get_item_count("slime_gel") == 5,
		"pickup_item adds stackable items")
	_check(player.pickup_item("slime_gel", 7) and player.get_item_count("slime_gel") == 12,
		"pickup_item merges into existing stack")
	var gel_slots := 0
	for i in range(1, player.slots.size()):
		if str(player.slots[i].get("id", "")) == "slime_gel":
			gel_slots += 1
	_check(gel_slots == 1, "Stackable pickups occupy a single slot")
	_check(player.consume_item("slime_gel", 4) and player.get_item_count("slime_gel") == 8,
		"consume_item deducts requested amount")
	_check(not player.consume_item("slime_gel", 20) and player.get_item_count("slime_gel") == 8,
		"consume_item rejects amount exceeding stock")
	game.switch_scene(Registry.SCENE_DUNGEON)
	_level_player_to(12)
	_check(player.advance_job("ninja"), "Setup job advance before save")
	player.gold = 345
	_check(player.pickup_item("berry", 3), "Setup secondary item before save")
	_check(saves.save_game(player, world, game.bot_roster), "Saves.save_game persists state")
	_close_game()
	_open_game()
	_check(player.slots.size() == 248 and player.get_item_count("slime_gel") == 8 and player.get_item_count("berry") == 3,
		"Reload into fresh main.tscn preserves inventory slots and counts")
	_check(player.gold == 345 and player.level == 12 and player.job_id == "ninja"
		and world.current_scene == Registry.SCENE_DUNGEON,
		"Reload preserves gold, level, job, and current scene")

func _check_base_10() -> void:
	_check(hud._minimap_img != null and hud._minimap_img.get_size() == Vector2i(121, 121)
		and hud._minimap_img.get_format() == Image.FORMAT_RGBA8,
		"HUD minimap image is 121x121 RGBA8")
	_check(hud._minimap_tex != null and hud._minimap_tex.get_size() == Vector2(121, 121),
		"HUD minimap texture is non-null and 121x121")
	game.switch_scene(Registry.SCENE_DUNGEON)
	_check(hud._minimap_dirty, "Switching to dungeon marks _minimap_dirty")
	await physics_frame
	await process_frame
	await process_frame
	_check(not hud._minimap_dirty, "Dungeon minimap updates and clears _minimap_dirty")
	var dungeon_pc: Vector2i = world.world_to_tile(player.global_position)
	_check(hud._minimap_img.get_pixel(dungeon_pc.x, dungeon_pc.y).is_equal_approx(Color("#fde047")),
		"Dungeon minimap draws player marker at player tile")
	var dungeon_bytes: PackedByteArray = hud._minimap_img.get_data()
	game.switch_scene("village_warrior")
	_check(hud._minimap_dirty, "Switching to village_warrior marks _minimap_dirty")
	await physics_frame
	await process_frame
	await process_frame
	_check(not hud._minimap_dirty, "village_warrior minimap updates and clears _minimap_dirty")
	_check(hud._minimap_img.get_pixel(60, 60).is_equal_approx(Color("#fef08a")),
		"village_warrior minimap centers player marker")
	var village_bytes: PackedByteArray = hud._minimap_img.get_data()
	_check(village_bytes != dungeon_bytes, "Minimap rendered pixels change between dungeon and village_warrior")

func _check_base_11() -> void:
	game.switch_scene(Registry.SCENE_DUNGEON)
	player.gold = 10
	var slots_before: Array = player.slots.duplicate(true)
	_check(not player.buy_shop_item("berry", 1, 15) and player.gold == 10 and player.slots == slots_before,
		"buy_shop_item rejects insufficient gold without changing gold or slots")
	player.gold = 50
	_check(player.buy_shop_item("berry", 2, 30) and player.gold == 20 and player.get_item_count("berry") == 2,
		"buy_shop_item debits gold and adds purchased items")
	var filled := 0
	while filled < 300 and player.pickup_item("novice_club", 1):
		filled += 1
	player.gold = 500
	var full_slots: Array = player.slots.duplicate(true)
	_check(not player.buy_shop_item("novice_dagger", 1, 75) and player.gold == 500 and player.slots == full_slots,
		"buy_shop_item rejects purchase when inventory is full without changing gold or slots")
	var berry_slot := -1
	for i in range(1, player.slots.size()):
		if str(player.slots[i].get("id", "")) == "berry":
			berry_slot = i
			break
	var item_db: Node = root.get_node("ItemDB")
	var expected_price: int = item_db.get_sell_price("berry")
	_check(berry_slot >= 1 and player.sell_slot_item(berry_slot, false) == expected_price
		and player.gold == 500 + expected_price and player.get_item_count("berry") == 1,
		"sell_slot_item adds gold and deducts sold item")
	var locked_weapon := str(player.slots[0].get("id", ""))
	_check(player.sell_slot_item(0, false) == 0 and player.sell_slot_item(0, true) == 0
		and player.gold == 500 + expected_price and str(player.slots[0].get("id", "")) == locked_weapon,
		"sell_slot_item refuses to sell locked slot 0")

func _check_base_12() -> void:
	var item_db: Node = root.get_node("ItemDB")
	var pixel_art: Node = root.get_node("PixelArt")
	var removed_items: Array[String] = [
		"wood_pickaxe", "copper_pickaxe", "iron_pickaxe", "workbench",
		"torch", "dirt", "stone", "wood_floor", "wood_wall", "copper_ore", "iron_ore",
	]
	for rid: String in removed_items:
		_check(not item_db.ITEMS.has(rid), "ItemDB.ITEMS excludes removed item " + rid)
	_check(not ("RECIPES" in item_db) and item_db.get("RECIPES") == null, "ItemDB has no RECIPES constant")
	_check(not InputMap.has_action("toggle_craft"), "InputMap excludes toggle_craft action")
	_check(not world.has_method("damage_wall") and not world.has_method("try_place_item")
		and not world.has_method("is_near_workbench") and not world.has_method("try_pickup_prop"),
		"World removes mining, placement, prop pickup, and workbench methods")
	_check(not player.has_method("craft_recipe") and player.slots[1].is_empty(),
		"Player removes craft_recipe and starts with empty slot 1")
	var swordsman_weapons: Array[String] = [
		"class_sword", "copper_sword", "iron_sword", "scimitar", "battle_axe", "round_shield",
	]
	for wid: String in swordsman_weapons:
		var tex := pixel_art.call("get_tex", wid) as Texture2D
		_check(item_db.ITEMS.has(wid) and tex != null and tex.get_width() > 0,
			"Swordsman weapon/shield preserved in ItemDB and PixelArt: " + wid)
	game.switch_scene(Registry.SCENE_DUNGEON)
	var has_ambient_torch := false
	var has_workbench := false
	for prop: Dictionary in world.placed_props.values():
		var kind := str(prop.get("kind", ""))
		if kind == "torch":
			has_ambient_torch = true
		elif kind == "workbench":
			has_workbench = true
	_check(has_ambient_torch and not has_workbench, "Dungeon preserves ambient torches without workbenches")
