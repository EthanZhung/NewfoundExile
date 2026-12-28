extends SceneTree

## PROG-001 / BOSS-RWD-001: the EXP curve and what bosses give.
## Run: godot --headless --path . --script res://tools/verify_leveling_rewards.gd

const Saves = preload("res://scripts/save_manager.gd")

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
	Saves.save_path = "user://verify_leveling_%d.json" % stamp
	Saves.account_path = "user://verify_leveling_account_%d.json" % stamp
	game = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	root.add_child(game)
	world = game.get_node("World")
	player = game.get_node("Player")
	await physics_frame
	game.set("_autosave_enabled", false)
	_test_curve()
	_test_min_rarity()
	await _test_wild_boss()
	await _test_slime_king()
	game.free()
	Saves.delete_save()
	Saves.delete_account_save()
	print("VERIFY_LEVELING_REWARDS %d checks, %d failures" % [_checks, _failures])
	quit(0 if _failures == 0 else 1)

func _test_curve() -> void:
	var curve: GDScript = load("res://scripts/core/exp_curve.gd")
	var bots: GDScript = load("res://scripts/bot_roster.gd")
	var cfg: Dictionary = root.get_node("GameConfig").get_section("combat")["exp_curve"]
	_check(player.get_exp_to_next(1) == roundi(int(cfg["base"]) * float(cfg["early_mult"])), "Lv.1 needs the base amount with the early discount")
	_check(player.get_exp_to_next(11) == int(cfg["base"]) + 10 * int(cfg["linear_per_level"]) + 100 * int(cfg["quad_per_level"]), "the formula reads all three numbers")
	var rising := true
	var same := true
	var slower := true
	for lv in range(1, 149):
		rising = rising and player.get_exp_to_next(lv + 1) > player.get_exp_to_next(lv)
		same = same and bots.exp_to_next(lv) == player.get_exp_to_next(lv)
		# Same-level monster kills per level: 28 EXP x level each.
		slower = slower and (lv < 10 or player.get_exp_to_next(lv + 1) / float(lv + 1) > player.get_exp_to_next(lv) / float(lv))
	_check(rising, "every level needs more EXP than the one before")
	_check(same, "AI adventurers use the player's curve")
	_check(slower, "from Lv.10 on every level takes more kills than the one before")
	_check(curve.to_next(5, {"base": 7, "linear_per_level": 0, "quad_per_level": 0, "early_mult": 1.0}) == 7, "a given curve wins over the config")
	_check(curve.to_next(0) == curve.to_next(1) and curve.to_next(9223372036854775807) > 0, "odd levels stay in range")
	# An old save keeps its level and EXP: every step is larger than before (60 + 35 per level, + 4 x over² past Lv.30).
	var never_smaller := true
	for lv in range(1, 150):
		never_smaller = never_smaller and player.get_exp_to_next(lv) >= 60 + (lv - 1) * 35 + (4 * (lv - 30) * (lv - 30) if lv > 30 else 0)
	_check(never_smaller, "no level needs less than before, so stored EXP never overflows a level")

func _test_min_rarity() -> void:
	var gen: GDScript = load("res://scripts/equipment/equipment_generator.gd")
	var order: Array = root.get_node("GameConfig").get_section("equipment")["rarities"].map(func(r: Dictionary) -> String: return r["id"])
	var rng := RandomNumberGenerator.new()
	rng.seed = 4
	var counts := {}
	for i in range(4000):
		var id: String = gen.generate_random_equipment(20, "", "", rng, {}, {}, "rare")["rarity"]
		counts[id] = int(counts.get(id, 0)) + 1
	_check(not counts.has("common") and not counts.has("uncommon"), "a lowest quality is respected (%s)" % counts)
	_check(absf(counts["rare"] / 4000.0 - 0.60) < 0.04 and absf(counts["epic"] / 4000.0 - 0.25) < 0.04, "the qualities above keep their weights")
	_check(counts.keys().all(func(id: String) -> bool: return order.find(id) >= 2) and counts.has("legendary"), "the best qualities can still come up")
	rng.seed = 9
	var a: Dictionary = gen.generate_random_equipment(20, "", "", rng)
	rng.seed = 9
	var b: Dictionary = gen.generate_random_equipment(20, "", "", rng, {}, {}, "common")
	_check(a["rarity"] == b["rarity"] and a["id"] == b["id"], "without a lowest quality the roll is unchanged")

## Everything on the ground: item id -> amount, "gear" -> list of qualities.
func _loot() -> Dictionary:
	var out := {"gear": []}
	for drop: Node in world.loot_container.get_children():
		if drop.is_queued_for_deletion():
			continue
		var gear: Dictionary = drop.item_instance
		if not gear.is_empty():
			out["gear"].append(gear)
		else:
			out[str(drop.get("item_id"))] = int(out.get(str(drop.get("item_id")), 0)) + int(drop.get("amount"))
	return out

func _clear() -> void:
	for node: Node in world.loot_container.get_children() + get_nodes_in_group("enemies"):
		node.free()

func _set_level(level: int) -> void:
	player.level = level
	player.exp = 0
	player.recalculate_stats()

func _test_wild_boss() -> void:
	game.switch_scene("dungeon")
	await physics_frame
	player.set_physics_process(false)
	var spawner: GDScript = load("res://scripts/enemies/wild_spawner.gd")
	var data: GDScript = load("res://scripts/enemies/enemy_data.gd")
	var rt: Dictionary = data.runtime()
	_clear()
	_set_level(40)
	var boss: CharacterBody2D = spawner.spawn_boss(world, "boss_gorilla", 40, player.global_position + Vector2(40, 0))
	_check(boss.max_hp == load("res://scripts/enemies/boss_fight.gd").boss_hp("boss_gorilla", 40) and is_equal_approx(float(root.get_node("GameConfig").get_section("combat")["monster_growth"]["boss_base_hp"]), 680.0), "boss HP is the growth formula times the fight length factor")
	boss.take_damage(boss.max_hp * 2, Vector2.ZERO, false, player)
	var loot := _loot()
	var boss_exp: int = player.exp
	_check(player.level == 40 and boss_exp == int(rt["boss_exp_per_level"]) * 40, "the boss gives its EXP once (%d)" % boss_exp)
	var kills: float = boss_exp / (float(rt["monster_exp_per_level"]) * 40)
	_check(kills >= 140.0 and kills <= 170.0, "five minutes against a boss pay about as much as five minutes of hunting (%.0f kills)" % kills)
	_check(int(loot.get("gold_coin", 0)) >= 60 * 40, "gold follows the config (%s)" % loot.get("gold_coin", 0))
	_check(int(loot.get("enhancement_stone", 0)) >= int(rt["boss_drops"]["enhancement_stone"]) and int(loot.get("magnifier", 0)) >= 1, "stones and a magnifier are guaranteed")
	var gear: Array = loot["gear"]
	_check(gear.size() == (rt["boss_equipment_min_rarity"] as Array).size() and gear.all(func(g: Dictionary) -> bool: return int(g["level"]) == 40), "it drops one item per entry at the boss's level")
	_check(gear.any(func(g: Dictionary) -> bool: return str(g["rarity"]) not in ["common", "uncommon"]), "one of them is 稀有 or better")
	if is_instance_valid(boss):
		boss.take_damage(99999999, Vector2.ZERO, false, player)
	_check(player.exp == boss_exp and _loot()["gear"].size() == gear.size(), "a second hit on the dead boss pays nothing")
	await physics_frame

func _test_slime_king() -> void:
	var king_script: GDScript = load("res://scripts/slime_king.gd")
	var rewards: GDScript = load("res://scripts/enemies/boss_rewards.gd")
	var cfg: Dictionary = rewards.slime_king("dungeon_king")
	var low := {}
	for level: int in [12, 60]:
		var plain := 0
		for i in range(12):
			_clear()
			_set_level(level)
			var king := CharacterBody2D.new()
			king.set_script(king_script)
			king.setup("dungeon_king", player.global_position + Vector2(40, 0), world)
			world.boss_container.add_child(king)
			var before: int = player.exp
			king.take_damage(99999, Vector2.ZERO, false, player)
			if i == 0:
				_check(player.exp - before == int(cfg["exp"]) and player.level == level, "the king gives %d EXP at Lv.%d (%d)" % [cfg["exp"], level, player.exp - before])
			var gear: Array = _loot()["gear"]
			if not gear.any(func(g: Dictionary) -> bool: return str(g["rarity"]) not in ["common", "uncommon"]):
				plain += 1
		low[level] = plain
	# The guaranteed good item is never a weapon for another job.
	player.set_character("warrior")
	var items: GDScript = load("res://scripts/item_db.gd")
	var weapons := 0
	var foreign := 0
	for i in range(200):
		_clear()
		rewards.drop(world, player.global_position, 20, player)
		var first: Dictionary = _loot()["gear"][0]
		if str(items.ITEMS[first["id"]].get("slot", "")) == "weapon":
			weapons += 1
			foreign += int(str(items.ITEMS[first["id"]].get("job_limit", "")) not in ["", "warrior"])
	_clear()
	_check(weapons > 0 and foreign == 0, "a guaranteed weapon fits the player's job (%d weapons, %d for others)" % [weapons, foreign])
	_check(low[12] == 0, "at its own level the king guarantees 稀有 or better")
	_check(low[60] > 0, "a Lv.60 player gets no guarantee from a Lv.12 king (%d of 12 without)" % low[60])
