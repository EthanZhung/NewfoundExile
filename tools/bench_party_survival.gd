extends SceneTree

## SHIELD-001 reference balance bench (no pass threshold, not in the unit suite; DEC-371).
## A party (player on auto-battle + five AI adventurers) or a lone player fights in the real dungeon
## scene with the real AI, movement, skills and damage. The same fights are repeated with different
## `shield` values (VARIANTS), so only those differ. Nothing is written to config: the values are
## changed on the characters' own shield objects while the bench runs.
##
##   godot --headless --fixed-fps 60 --path . --script res://tools/bench_party_survival.gd -- \
##       out=/tmp/rows.jsonl jobs=warrior,mage levels=10,30 seeds=6
## Options (key=value after `--`): out, jobs, levels, gears, encounters, variants, seeds, seed_from, potions.
## Isolate the save folder (APPDATA on Windows, XDG_DATA_HOME on Linux) like every other bench.
## Output: one JSON row per fight; tools/bench_party_survival_report.py turns them into tables.
##
## Assumptions, all reported with the results:
## - A fight ends when the player falls (a real player would restart from the map entrance), when
##   every wave is cleared, or after LIMIT_SEC. Adventurers get up again after 6 s as in the game.
## - Stat points: 40 % attack, 40 % HP, 20 % defense. Adventurers are at the player's level, at most 30.
## - EXP is discarded, so nobody levels up (and is healed) in the middle of a fight.

const Saves = preload("res://scripts/save_manager.gd")
const JobSystem = preload("res://scripts/core/job_system.gd")

const STEP := 1.0 / 60.0
const LIMIT_SEC := 240.0
const WAVE_GAP_SEC := 4.0
## Auto-battle walks straight and can hang on a rock. After this long without any damage on either
## side the player is put next to the closest monster, as a person would walk around the rock.
## Known limit: while adventurers still trade hits the player is not moved, so a stuck player can run
## into LIMIT_SEC. Compare such fights only after leaving out every seed with a time-out.
const STUCK_SEC := 6.0
const PARTY := ["dg_01", "dg_02", "dg_05", "dg_06", "dg_09"] # 2 swordsmen, 2 scouts, 1 wind mage
const BOSSES := ["boss_gorilla", "boss_corrupted_bear", "boss_cursed_samurai"]
## bots: how many adventurers join. waves x count monsters of the player's level, or one boss.
const ENCOUNTERS := {
	"party_pack6": {"bots": 5, "waves": 4, "count": 6},
	"party_pack12": {"bots": 5, "waves": 3, "count": 12},
	"party_boss": {"bots": 5, "waves": 1, "count": 0},
	"solo_pack4": {"bots": 0, "waves": 4, "count": 4},
	"solo_boss": {"bots": 0, "waves": 1, "count": 0},
}
## All seven slots at the player's level. potential: with the affixes a drop of that quality has.
const GEARS := {
	"uncommon": {"rarity": "uncommon", "potential": false},
	"uncommon_potential": {"rarity": "uncommon", "potential": true},
	"epic": {"rarity": "epic", "potential": false},
	"epic_potential": {"rarity": "epic", "potential": true},
}
## What each variant changes in `shield` of combat_config.json. Everything not named keeps its config value.
const VARIANTS := {
	"current": {},
	"no_shield": {"enabled": false},
	"invuln_0": {"absorbed_hit_grants_invuln": false},
	"invuln_0.36": {"absorbed_hit_invuln_sec": 0.36},
	"layers_3": {"max_layers": 3},
	"layers_5": {"max_layers": 5}, # the config until DEC-388; "current" in the LOG-100 tables
	"regen_20": {"regen_after_break_sec": 20.0},
	"layers_3_regen_20": {"max_layers": 3, "regen_after_break_sec": 20.0},
}

## Loaded in _run(): these scripts name autoloads, which do not exist yet when this one compiles.
var _generator: GDScript
var _appraisal: GDScript
var _spawner: GDScript
var _enemy_data: GDScript
var _items: GDScript

var game: Node2D
var world: Node2D
var player: CharacterBody2D
var _opt := {"out": "user://bench_party_survival.jsonl", "jobs": "warrior,druid,mage", "levels": "10,30,60,100",
	"gears": "uncommon,uncommon_potential", "encounters": "party_pack6,party_pack12,party_boss,solo_pack4,solo_boss",
	"variants": "no_shield,invuln_0,invuln_0.36,current,layers_3,regen_20,layers_3_regen_20", "seeds": "6", "seed_from": "1", "potions": "0"}
var _arena := Vector2.ZERO
var _seen_combat_time := -999.0
var _combat_age := 999.0

func _initialize() -> void:
	_run.call_deferred()

func _list(key: String) -> PackedStringArray:
	return str(_opt[key]).split(",", false)

func _run() -> void:
	for arg: String in OS.get_cmdline_user_args():
		var kv := arg.split("=", true, 1)
		if kv.size() != 2 or not _opt.has(kv[0]):
			printerr("[FAIL] unknown option ", arg)
			quit(1)
			return
		_opt[kv[0]] = kv[1]
	for check: Array in [["gears", GEARS.keys()], ["encounters", ENCOUNTERS.keys()], ["variants", VARIANTS.keys()]]:
		for v: String in _list(check[0]):
			if v not in check[1]:
				printerr("[FAIL] unknown value ", v, " in ", check[0])
				quit(1)
				return
	_generator = load("res://scripts/equipment/equipment_generator.gd")
	_appraisal = load("res://scripts/equipment/appraisal.gd")
	_spawner = load("res://scripts/enemies/wild_spawner.gd")
	_enemy_data = load("res://scripts/enemies/enemy_data.gd")
	_items = load("res://scripts/item_db.gd")
	var stamp := Time.get_ticks_usec()
	Saves.save_path = "user://bench_party_%d.json" % stamp
	Saves.account_path = "user://bench_party_account_%d.json" % stamp
	game = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	root.add_child(game)
	world = game.get_node("World")
	player = game.get_node("Player")
	for i in range(3):
		await physics_frame
	game.set("_autosave_enabled", false)
	var f := FileAccess.open(str(_opt["out"]), FileAccess.WRITE)
	if f == null:
		printerr("[FAIL] cannot write ", _opt["out"])
		quit(1)
		return
	var failed := false
	for level: String in _list("levels"):
		for job: String in _list("jobs"):
			for gear: String in _list("gears"):
				for enc: String in _list("encounters"):
					for i in range(int(_opt["seeds"])):
						for variant: String in _list("variants"):
							var row: Dictionary = await _fight(job, int(level), gear, enc, int(_opt["seed_from"]) + i, variant)
							failed = failed or row.has("error")
							f.store_line(JSON.stringify(row))
							f.flush()
	f.close()
	game.free()
	Saves.delete_save()
	Saves.delete_account_save()
	quit(1 if failed else 0)

func _fight(job: String, level: int, gear: String, enc_id: String, s: int, variant: String) -> Dictionary:
	var enc: Dictionary = ENCOUNTERS[enc_id]
	var row := {"job": job, "level": level, "gear": gear, "encounter": enc_id, "seed": s, "variant": variant}
	await _open_arena(job, level, gear, s, int(enc["bots"]))
	var bots: Array[CharacterBody2D] = game.call("get_party_bots")
	if bots.size() != int(enc["bots"]):
		row["error"] = "party has %d adventurers" % bots.size()
		return row
	var actors: Array[CharacterBody2D] = [player]
	actors.append_array(bots)
	for a in actors:
		_apply_variant(a, variant)
	var stats: Dictionary = player.call("get_combat_stats")
	for key: String in ["max_hp", "attack", "defense", "evasion", "lifesteal"]:
		row["player_" + key] = stats[key]
	var hp_last := {}
	var layers_last := {}
	var down_last := {}
	for a in actors:
		hp_last[a] = int(a.get("hp"))
		layers_last[a] = int(a.base_shield.layers)
		down_last[a] = false
	var ab: Node = player.get("auto_battle")
	ab.call("set_setting", "auto_potion_enabled", int(_opt["potions"]) > 0)
	ab.call("set_setting", "auto_pickup_enabled", false)
	ab.call("set_setting", "auto_target_radius_px", 480.0)
	ab.call("set_enabled", true)
	var t := 0.0
	var fight_t := 0.0
	var wave := 0
	var gap := 0.0
	var downs := 0
	var blocked := {"player": 0, "bots": 0}
	var breaks := {"player": 0, "bots": 0}
	var hp_lost := {"player": 0, "bots": 0}
	var bot_down_t := 0.0
	var low := 1.0
	var all_down_t := 0.0
	var outcome := "timeout"
	var quiet := 0.0
	var nudges := 0
	var enemy_hp_last := 0
	while t < LIMIT_SEC:
		if _alive_enemies() == 0:
			if wave == int(enc["waves"]):
				outcome = "win"
				break
			gap -= STEP
			if wave == 0 or gap <= 0.0:
				wave += 1
				gap = WAVE_GAP_SEC
				if not _spawn_wave(int(enc["count"]), level, s, wave):
					row["error"] = "no room for the monsters"
					return row
		else:
			fight_t += STEP
		await physics_frame
		t += STEP
		_sync_combat_clock()
		_discard_exp()
		var down_now := 0
		for a in actors:
			var who := "player" if a == player else "bots"
			var down: bool = player.is_dead() if a == player else a.is_downed()
			var hp := int(a.get("hp"))
			if hp < int(hp_last[a]):
				hp_lost[who] += int(hp_last[a]) - hp
			hp_last[a] = hp
			var layers := int(a.base_shield.layers)
			if down and not down_last[a]:
				if a != player:
					downs += 1
			elif not down and not down_last[a] and layers < int(layers_last[a]):
				blocked[who] += int(layers_last[a]) - layers
				if layers == 0:
					breaks[who] += 1
			layers_last[a] = layers
			down_last[a] = down
			if down and a != player:
				down_now += 1
				bot_down_t += STEP
		if bots.size() > 0 and down_now == bots.size():
			all_down_t += STEP
		if player.is_dead():
			outcome = "player_down"
			break
		low = minf(low, float(player.hp) / float(player.max_hp))
		var enemy_hp := _enemy_hp()
		var state: int = enemy_hp * 31 + hp_lost["player"] + hp_lost["bots"] + 7 * (blocked["player"] + blocked["bots"])
		quiet = 0.0 if state != enemy_hp_last or enemy_hp == 0 else quiet + STEP
		enemy_hp_last = state
		if quiet >= STUCK_SEC:
			quiet = 0.0
			nudges += 1
			_step_to_nearest_enemy()
	ab.call("set_enabled", false)
	if outcome == "timeout": # which monster was left, to tell a hard fight from a stuck one
		for e: Node2D in get_nodes_in_group("enemies"):
			print("timeout %s %s s%d %s: %s hp %d/%d, %.0f px from the player, %.0f px from the arena, path %d" % [enc_id, job, s, variant,
				e.get("monster_id"), e.hp, e.max_hp, e.global_position.distance_to(player.global_position),
				e.global_position.distance_to(_arena), world.find_bot_path(player.global_position, e.global_position).size()])
	row.merge({"outcome": outcome, "sec": snappedf(t, 0.01), "fight_sec": snappedf(fight_t, 0.01), "waves_cleared": wave if outcome == "win" else wave - 1,
		"bot_downs": downs, "bot_down_ratio": snappedf(bot_down_t / maxf(STEP, t * maxi(1, bots.size())), 0.0001),
		"all_bots_down_sec": snappedf(all_down_t, 0.01), "player_low_hp": snappedf(low if outcome != "player_down" else 0.0, 0.001),
		"blocked_player": blocked["player"], "blocked_bots": blocked["bots"], "breaks_player": breaks["player"], "breaks_bots": breaks["bots"],
		"nudges": nudges, "hp_lost_player": hp_lost["player"], "hp_lost_bots": hp_lost["bots"]})
	return row

## The player outlives the fight, so its shield starts from the config again every time.
func _apply_variant(actor: Node, variant: String) -> void:
	var shield: RefCounted = actor.base_shield
	var cfg: Dictionary = shield.cfg()
	cfg.merge(shield.get_script().config(), true)
	cfg.merge(VARIANTS[variant], true)
	shield.max_layers = int(cfg["max_layers"])
	shield.layers = 0
	shield.refill(false)

## The dungeon without its monsters, everybody next to the roomiest spot outside the safe zone.
func _open_arena(job: String, level: int, gear: String, s: int, bot_count: int) -> void:
	seed(s)
	game.call("switch_scene", "village_warrior")
	await physics_frame
	_setup_player(job, level, gear, s)
	var roster: RefCounted = game.get("bot_roster")
	roster.call("reset_defaults")
	for id: String in PARTY:
		var record: Dictionary = roster.roster[id]
		record["level"] = mini(30, level)
		record["job_id"] = roster.call("get_bot_record", id)["target_job"] if level >= 10 else "novice"
	seed(1) # the same dungeon in every fight
	game.call("switch_scene", "dungeon")
	(game.get("_respawn_timer") as Timer).stop()
	game.call("_clear_adventurers")
	for node: Node in world.bot_container.get_children() + get_nodes_in_group("enemies"):
		node.free()
	_arena = _find_arena()
	player.call("teleport_to", _arena)
	if bot_count > 0:
		roster.active_by_scene["dungeon"] = PARTY.slice(0, bot_count)
		game.call("_spawn_adventurers", "dungeon")
		game.call("invite_all_eligible")
		(game.get("_hunt_timer") as Timer).stop()
		var i := 0
		for bot: Node2D in game.call("get_party_bots"):
			bot.global_position = _arena + Vector2(58, 0).rotated(TAU * i / bot_count)
			bot.reset_physics_interpolation()
			i += 1
	_seen_combat_time = -999.0
	_combat_age = 999.0
	player.last_combat_time = -999.0
	await physics_frame

func _setup_player(job: String, level: int, gear: String, s: int) -> void:
	player.set("_is_dead", false)
	player.ui_modal_open = false
	player.transition_locked = false
	player.call("reset_new_character")
	player.call("set_character", job)
	player.level = level
	player.job_tier = [10, 30, 60, 100].filter(func(lv: int) -> bool: return level >= lv).size()
	player.unlocked_skill_ids = JobSystem.expected_unlocked_skills(job, player.job_tier)
	var points := (level - 1) * 5
	player.allocated_stats = {"attack": roundi(points * 0.4), "max_hp": roundi(points * 0.4),
		"defense": points - 2 * roundi(points * 0.4), "hit": 0, "evasion": 0}
	var rng := RandomNumberGenerator.new()
	rng.seed = s * 7919 + level
	var spec: Dictionary = GEARS[gear]
	var weapon := ""
	for id: String in _items.V2_WEAPON_IDS:
		if weapon == "" and str(_items.ITEMS[id].get("job_limit", "")) == job:
			weapon = id
	for id: String in [weapon] + Array(_items.V2_ARMOR_ACCESSORY_IDS):
		var item: Dictionary = _generator.create_instance(id, level, str(spec["rarity"]))
		if bool(spec["potential"]):
			item["affixes"] = _appraisal.roll_affixes(int(item["affix_slots"]), level, rng)
		player.equipment_slots[str(item["slot"])] = item
	player.call("recalculate_stats")
	player.hp = player.max_hp
	if int(_opt["potions"]) > 0:
		player.call("pickup_item", "high_potion", int(_opt["potions"]))
	player.skill_caster.reset_all()
	player.skill_hold_override = false
	player.skill_aim_override = Vector2.INF

## Walkable cell outside the safe zone with the most walkable cells around it.
func _find_arena() -> Vector2:
	var best := Vector2i.ZERO
	var best_open := -1
	for cell: Vector2i in world.get_open_spawn_cells(20.0, 50.0):
		if world.is_safe_cell(cell) or cell.x % 2 != 0 or cell.y % 2 != 0:
			continue
		var open := 0
		for y in range(-6, 7):
			for x in range(-6, 7):
				if world.is_cell_walkable_for_bot(cell + Vector2i(x, y)) and not world.is_safe_cell(cell + Vector2i(x, y)):
					open += 1
		if open > best_open:
			best = cell
			best_open = open
	return world.tile_to_world(best)

## Monsters 110 to 230 px around the arena, on cells an adventurer can walk to. count 0 = one boss.
func _spawn_wave(count: int, level: int, s: int, wave: int) -> bool:
	seed(s * 1000 + wave) # the same monsters in every variant
	var center: Vector2i = world.world_to_tile(_arena)
	var cells: Array[Vector2i] = []
	for y in range(-9, 10):
		for x in range(-9, 10):
			var cell := center + Vector2i(x, y)
			var dist: float = world.tile_to_world(cell).distance_to(_arena)
			if dist >= 110.0 and dist <= 230.0 and world.is_cell_walkable_for_bot(cell) and not world.is_safe_cell(cell) \
					and (count > 0 or _spawner._has_room(world, cell)) \
					and not world.find_bot_path(_arena, world.tile_to_world(cell)).is_empty():
				cells.append(cell)
	if cells.size() < maxi(1, count):
		return false
	cells.shuffle()
	if count == 0:
		var boss: Node = _spawner.spawn_boss(world, BOSSES[s % BOSSES.size()], level, world.tile_to_world(cells[0]))
		boss.set("_damaged_by_player_side", true) # it does not wait for the player's first hit
		return true
	var pool: Array = _enemy_data.encounter("dungeon")["monsters"]
	for i in range(count):
		_spawner.spawn_monster(world, str(pool.pick_random()), level, _enemy_data.roll_rarity(), world.tile_to_world(cells[i]))
	return true

func _alive_enemies() -> int:
	return get_nodes_in_group("enemies").filter(func(e: Node) -> bool: return not e.is_queued_for_deletion() and int(e.get("hp")) > 0).size()

func _enemy_hp() -> int:
	var total := 0
	for e: Node in get_nodes_in_group("enemies"):
		total += maxi(0, int(e.get("hp")))
	return total

func _step_to_nearest_enemy() -> void:
	var nearest: Node2D = null
	for e: Node2D in get_nodes_in_group("enemies"):
		if nearest == null or e.global_position.distance_to(player.global_position) < nearest.global_position.distance_to(player.global_position):
			nearest = e
	var cell: Vector2i = world.find_safe_bot_cell(nearest.global_position, 2)
	if cell != world.INVALID_BOT_CELL:
		player.call("teleport_to", world.tile_to_world(cell))
		player.auto_battle.anchor = player.global_position

## Adventurers follow the player's target for 3 s of real time. The bench runs faster than real
## time, so the time stamp is moved to keep those 3 s in game time (and the runs repeatable).
func _sync_combat_clock() -> void:
	if player.last_combat_time != _seen_combat_time:
		_combat_age = 0.0
	else:
		_combat_age += STEP
	player.last_combat_time = Time.get_ticks_msec() / 1000.0 - _combat_age
	_seen_combat_time = player.last_combat_time

func _discard_exp() -> void:
	player.exp = 0
	for bot: Node in world.bot_container.get_children():
		bot.exp = 0
		(game.get("bot_roster") as RefCounted).roster[bot.bot_id]["exp"] = 0
