extends SceneTree

## PROG-001 reference bench (no pass threshold, not in the unit suite; DEC-411): how long does levelling take?
## One character plays the real game: real maps, walking, respawns, drops, potions, deaths and EXP.
## The game's own auto-battle fights; this script only does what a player does around it: walk to the
## next monster, wear better gear, spend stat points, change jobs, enhance, clear the bag, change map.
##
##   godot --headless --fixed-fps 60 --path . --script res://tools/bench_leveling.gd -- \
##       out=/tmp/rows.jsonl job=warrior seed=1 from=1 to=20 max_min=120
## Options: out, job, seed, from (start level; above 1 it starts in gear of that level), to,
## max_min (game minutes), travel_sec (added per map change), enhance (0 = never), scene (stay on this
## map), boss (1 = fight bosses too; use with scene=wild_..._boss), sample (1 = keep the start level and only measure).
## start_enhance and start_rarity (the starting gear, when `from` continues where another run ended).
## Isolate the save folder (APPDATA on Windows, XDG_DATA_HOME on Linux).
## Output: one JSON row per finished level, then a "total" row.

const Saves = preload("res://scripts/save_manager.gd")
const JobSystem = preload("res://scripts/core/job_system.gd")
const STEP := 1.0 / 60.0
const CHORE_SEC := 5.0
const STUCK_SEC := 8.0
const WEIGHTS := {"attack": 10.0, "max_hp": 1.0, "defense": 4.0, "hit": 1.0, "evasion": 1.0}

var _opt := {"out": "user://bench_leveling.jsonl", "job": "warrior", "seed": "1", "from": "1", "to": "20",
	"max_min": "120", "travel_sec": "45", "enhance": "1", "sample": "0", "scene": "", "boss": "0", "start_enhance": "0", "start_rarity": "rare"}
var _generator: GDScript
var _appraisal: GDScript
var _items: GDScript
var _enhance: GDScript
var _enemy_data: GDScript
var game: Node2D
var world: Node2D
var player: CharacterBody2D
var _kills := 0
var _boss_kills := 0
var _deaths := 0
var _equip_drops := 0
var _t := 0.0
var _boss_wait := 0.0

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	for arg: String in OS.get_cmdline_user_args():
		var kv := arg.split("=", true, 1)
		if kv.size() != 2 or not _opt.has(kv[0]):
			printerr("[FAIL] unknown option ", arg)
			quit(1)
			return
		_opt[kv[0]] = kv[1]
	_generator = load("res://scripts/equipment/equipment_generator.gd")
	_appraisal = load("res://scripts/equipment/appraisal.gd")
	_items = load("res://scripts/item_db.gd")
	_enhance = load("res://scripts/equipment/enhancement.gd")
	_enemy_data = load("res://scripts/enemies/enemy_data.gd")
	var stamp := "%d_%d" % [Time.get_ticks_usec(), OS.get_process_id()]
	Saves.save_path = "user://bench_level_%s.json" % stamp
	Saves.account_path = "user://bench_level_account_%s.json" % stamp
	seed(int(_opt["seed"]))
	game = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	root.add_child(game)
	world = game.get_node("World")
	player = game.get_node("Player")
	for i in range(3):
		await physics_frame
	game.set("_autosave_enabled", false)
	world.enemy_container.child_exiting_tree.connect(_on_gone.bind(false))
	world.boss_container.child_exiting_tree.connect(_on_gone.bind(true))
	var f := FileAccess.open(str(_opt["out"]), FileAccess.WRITE)
	await _setup(int(_opt["from"]))
	await _play(f)
	f.close()
	game.free()
	Saves.delete_save()
	Saves.delete_account_save()
	quit(0)

func _on_gone(e: Node, boss: bool) -> void:
	if not bool(e.get("_is_dead")) or not bool(e.get("_damaged_by_player_side")):
		return
	if boss:
		_boss_kills += 1
		_boss_wait = 120.0 # boss_respawn_sec; the game counts it in real time, the bench runs faster
	else:
		_kills += 1

func _setup(level: int) -> void:
	player.call("reset_new_character")
	if level <= 1:
		return
	var job := str(_opt["job"])
	if level >= 10:
		player.call("set_character", job)
		player.job_tier = [10, 30, 60, 100].filter(func(lv: int) -> bool: return level >= lv).size()
		player.unlocked_skill_ids = JobSystem.expected_unlocked_skills(job, player.job_tier)
	player.level = level
	player.unspent_stat_points = (level - 1) * 5
	for id: String in Array(_items.V2_WEAPON_IDS) + Array(_items.V2_ARMOR_ACCESSORY_IDS):
		var info: Dictionary = _items.ITEMS[id]
		if str(info.get("job_limit", "")) in ["", job] and (str(info["slot"]) != "weapon" or level >= 10):
			var item: Dictionary = _generator.create_instance(id, level, str(_opt["start_rarity"]))
			if not player.equipment_slots.get(str(item["slot"])):
				player.equipment_slots[str(item["slot"])] = item
	player.call("pickup_item", "enhancement_stone", 900000)
	player.gold = 900000000
	for slot: String in player.equipment_slots:
		for n in range(int(_opt["start_enhance"])):
			if int(player.call("get_item_count", "enhancement_stone")) < 900: # one stack holds 999
				player.call("pickup_item", "enhancement_stone", 999)
			player.call("enhance_equipment", "equipped", slot, n)
	player.call("consume_item", "enhancement_stone", int(player.call("get_item_count", "enhancement_stone")))
	player.gold = 0
	player.call("recalculate_stats")
	player.hp = player.max_hp
	player.call("pickup_item", "high_potion", 20)
	await physics_frame

## The map a sensible player hunts on: the wild map with the highest start level that still fits.
func _best_scene() -> String:
	if str(_opt["scene"]) != "":
		return str(_opt["scene"])
	var best := "dungeon"
	var best_min := 0
	for id: String in _enemy_data._dict(_enemy_data._section("enemies"), "encounters"):
		var enc: Dictionary = _enemy_data.encounter(id)
		if id.begins_with("wild_") and not (enc["monsters"] as Array).is_empty() and player.level >= int(enc["level_min"]) \
				and player.level <= int(enc["level_max"]) and int(enc["level_min"]) > best_min:
			best = id
			best_min = int(enc["level_min"])
	return best

func _play(f: FileAccess) -> void:
	var ab: Node = player.get("auto_battle")
	var sample := str(_opt["sample"]) == "1"
	var mark := {"t": 0.0, "kills": 0, "boss": 0, "deaths": 0, "exp": 0}
	var level: int = player.level
	var earned := 0
	var last_level: int = player.level
	var last_exp: int = player.exp
	var chore := 0.0
	var idle := 0.0
	var last_pos := player.global_position
	var was_dead := false
	var wall := Time.get_ticks_msec()
	while _t < float(_opt["max_min"]) * 60.0 and player.level < int(_opt["to"]):
		await physics_frame
		_t += STEP
		if _boss_wait > 0.0:
			_boss_wait -= STEP
			(game.get("_boss_back_at_ms") as Dictionary)[world.current_scene] = 0 if _boss_wait <= 0.0 else Time.get_ticks_msec() + 600000
		if player.level != last_level or player.exp != last_exp:
			var gained: int = player.exp - last_exp
			for lv in range(last_level, player.level):
				gained += int(player.call("get_exp_to_next", lv))
			earned += gained
			if sample and player.level > last_level: # keep the level: a sample measures one level
				player.level = last_level
				player.exp = 0
				player.unspent_stat_points = 0
				player.call("recalculate_stats")
			last_level = player.level
			last_exp = player.exp
		if player.level > level:
			f.store_line(JSON.stringify(_row(level, mark, earned)))
			f.flush()
			mark = {"t": _t, "kills": _kills, "boss": _boss_kills, "deaths": _deaths, "exp": earned}
			level = player.level
		var dead: bool = player.is_dead()
		if dead and not was_dead:
			_deaths += 1
		was_dead = dead
		if dead:
			continue
		chore -= STEP
		if chore <= 0.0:
			chore = CHORE_SEC
			_chores()
			if player.level >= 10 and player.job_id == "novice":
				player.call("advance_job", str(_opt["job"]))
				_t += float(_opt["travel_sec"]) * 2.0
			elif player.job_id != "novice" and player.call("can_advance_job"):
				player.call("advance_job", player.job_id)
				_t += float(_opt["travel_sec"]) * 2.0
			var want := _best_scene()
			if world.current_scene != want:
				game.call("switch_scene", want)
				_t += float(_opt["travel_sec"])
				last_pos = player.global_position
				continue
		if not ab.enabled:
			ab.call("set_enabled", true)
		# Nothing in reach and nothing to pick up: walk to the closest monster and hunt there.
		if ab.call("get_current_target") == null and ab.call("get_pickup_target") == null:
			_walk_to_next()
		if player.global_position.distance_to(last_pos) > 6.0 or _hurting(ab):
			idle = 0.0
			last_pos = player.global_position
		else:
			idle += STEP
			if idle > STUCK_SEC: # caught on a rock: step aside as a player would
				idle = 0.0
				ab.call("set_enabled", false)
				var cell: Vector2i = world.find_safe_bot_cell(player.global_position + Vector2(randf_range(-70, 70), randf_range(-70, 70)), 2)
				if cell != world.INVALID_BOT_CELL:
					player.call("teleport_to", world.tile_to_world(cell))
	var total := _row(level, mark, earned)
	total["total"] = true
	total["minutes"] = snappedf(_t / 60.0, 0.01)
	total["all_kills"] = _kills
	total["all_boss_kills"] = _boss_kills
	total["all_deaths"] = _deaths
	total["all_exp"] = earned
	total["wall_sec"] = (Time.get_ticks_msec() - wall) / 1000.0
	total["gear"] = []
	for slot: String in player.equipment_slots:
		var it: Dictionary = player.call("get_equipped_item", slot)
		if not it.is_empty():
			total["gear"].append("%s %s Lv%d +%d" % [slot, it["rarity"], it["level"], it["enhance_level"]])
	f.store_line(JSON.stringify(total))
	print(JSON.stringify(total))

var _last_enemy_hp := 0
func _hurting(ab: Node) -> bool:
	var tgt: Node2D = ab.call("get_current_target")
	var now: int = int(tgt.get("hp")) if tgt != null else 0
	var changed := now != _last_enemy_hp
	_last_enemy_hp = now
	return changed

func _row(level: int, mark: Dictionary, earned: int) -> Dictionary:
	var sec: float = _t - float(mark["t"])
	return {"job": _opt["job"], "seed": _opt["seed"], "level": level, "scene": world.current_scene, "sec": snappedf(sec, 0.1),
		"kills": _kills - int(mark["kills"]), "boss_kills": _boss_kills - int(mark["boss"]), "deaths": _deaths - int(mark["deaths"]),
		"exp": earned - int(mark["exp"]), "exp_per_min": snappedf((earned - int(mark["exp"])) * 60.0 / maxf(1.0, sec), 0.1), "gold": player.gold,
		"stones": player.call("get_item_count", "enhancement_stone"), "attack": player.computed_stats["attack"], "max_hp": player.max_hp,
		"defense": player.computed_stats["defense"], "weapon": str((player.call("get_equipped_item", "weapon") as Dictionary).get("enhance_level", 0)),
		"potions": int(player.call("get_item_count", "hp_potion")) + int(player.call("get_item_count", "high_potion"))}

func _walk_to_next() -> void:
	var best: Node2D = null
	var best_d := INF
	for e: Node2D in get_nodes_in_group("enemies"):
		if e.is_queued_for_deletion() or int(e.get("hp")) <= 0 or (e.is_in_group("bosses") and str(_opt["boss"]) != "1"):
			continue
		# Low levels keep away from the orange and purple slimes.
		if player.level < 5 and str(e.get("kind")) in ["orange", "purple"]:
			continue
		var d := e.global_position.distance_to(player.global_position)
		if d < best_d:
			best_d = d
			best = e
	if best == null:
		return
	var ab: Node = player.get("auto_battle")
	if best_d < 230.0:
		ab.anchor = player.global_position
		return
	if Engine.get_physics_frames() % 15 != 0:
		return
	var path: PackedVector2Array = world.find_bot_path(player.global_position, best.global_position)
	if path.size() > 1:
		player.call("command_move_to", path[mini(3, path.size() - 1)])
	ab.anchor = player.global_position

## Better right now, or clearly better once both are enhanced as far as their level allows (DEC-412).
func _worth_wearing(item: Dictionary, worn: Dictionary) -> bool:
	if worn.is_empty() or _score(item) > _score(worn):
		return true
	var starter: bool = root.get_node("ItemDB").is_starter_weapon(str(worn["id"]))
	return starter or _best_score(item) > _best_score(worn) * 1.25

func _best_score(item: Dictionary) -> float:
	var top := maxi(int(item["enhance_level"]), _enhance.level_cap(item))
	return _score({"base_stats": _enhance.enhanced_base_stats(item, top)})

func _score(item: Dictionary) -> float:
	var s := 0.0
	for key: String in item.get("base_stats", {}):
		s += float(WEIGHTS.get(key, 0.0)) * float(item["base_stats"][key])
	return s

func _chores() -> void:
	while player.unspent_stat_points > 0:
		var i: int = player.unspent_stat_points % 5
		if not player.call("allocate_stat", ["attack", "max_hp", "attack", "max_hp", "defense"][i], 1):
			break
	# Wear what is better. The bag has at most a few new pieces at a time.
	for i in range(1, player.slots.size()):
		var item: Dictionary = player.slots[i]
		if not item.has("base_stats") or not bool(player.call("can_equip_entry", item).get("ok", false)):
			continue
		if _worth_wearing(item, player.call("get_equipped_item", str(item["slot"]))):
			player.call("equip_from_inventory", i)
			break
	for slot: String in player.equipment_slots:
		var worn: Dictionary = player.call("get_equipped_item", slot)
		if not worn.is_empty() and _appraisal.needs_appraisal(worn) and int(player.call("get_item_count", "magnifier")) > 0:
			player.call("appraise_equipment", "equipped", slot, str(worn["instance_id"]))
	# Potions pile up (20 per slot) and fill the bag; keep 60 of each and sell the rest.
	for id: String in ["hp_potion", "high_potion"]:
		for i in range(1, player.slots.size()):
			if str(player.slots[i].get("id", "")) == id and int(player.call("get_item_count", id)) >= 80:
				player.call("sell_slot_item", i, true)
	var used: int = player.call("get_backpack_used_count")
	if used > int(player.call("get_backpack_capacity")) * 0.7:
		_clear_bag()
	if str(_opt["enhance"]) == "1":
		_spend_stones()

func _clear_bag() -> void:
	var ids := []
	for i in range(1, player.slots.size()):
		var item: Dictionary = player.slots[i]
		if item.has("base_stats"):
			ids.append(str(item["instance_id"]))
		elif not item.is_empty() and str(item["id"]) not in ["hp_potion", "high_potion", "enhancement_stone", "magnifier", "reforge_stone"]:
			player.call("sell_slot_item", i, true)
	for id: String in ids:
		player.call("dismantle_equipment", [id])

## Lowest level first, the weapon three levels ahead.
func _spend_stones() -> void:
	for n in range(40):
		var pick := ""
		var low := 9999
		for slot: String in player.equipment_slots:
			var worn: Dictionary = player.call("get_equipped_item", slot)
			if worn.is_empty() or int(worn["enhance_level"]) >= _enhance.level_cap(worn) or root.get_node("ItemDB").is_starter_weapon(str(worn["id"])):
				continue
			var at := int(worn["enhance_level"]) - (3 if slot == "weapon" else 0)
			if at < low:
				low = at
				pick = slot
		if pick == "":
			return
		var item: Dictionary = player.call("get_equipped_item", pick)
		if not bool(player.call("enhance_equipment", "equipped", pick, int(item["enhance_level"])).get("ok", false)):
			return
