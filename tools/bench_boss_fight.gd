extends "res://tools/bench_leveling.gd"

## BOSS-FIGHT-001 reference bench (no pass threshold, not in the unit suite; DEC-414): one real fight
## against one boss, with auto-battle doing the hitting. With dodge=1 the script also steps out of red
## warnings after a reaction time, as a player would; dodge=0 is auto-battle alone.
##
##   godot --headless --fixed-fps 60 --path . --script res://tools/bench_boss_fight.gd -- \
##       out=/tmp/fight.jsonl job=warrior from=60 start_rarity=epic start_enhance=30 boss_id=boss_gorilla
## Options besides those of bench_leveling.gd: boss_id (dungeon_king / sky_king too), dodge, react
## (seconds), party (AI adventurers that join), limit (seconds), keep_hp (1 = the boss cannot die, only measures),
## potential (0 = gear without potentials).
## A fall counts and the fight goes on, as in the atlas dungeon. Output: one JSON row.

const PARTY := ["dg_01", "dg_02", "dg_05", "dg_06", "dg_09"]

func _initialize() -> void:
	_opt.merge({"boss_id": "boss_gorilla", "dodge": "1", "react": "0.4", "party": "0", "limit": "1200", "keep_hp": "0", "potential": "1"})
	super._initialize()

func _play(f: FileAccess) -> void:
	var level := int(_opt["from"])
	_opt["enhance"] = "0"
	if str(_opt["potential"]) == "1": # what appraised drops of this quality have
		var rng := RandomNumberGenerator.new()
		rng.seed = int(_opt["seed"]) * 7919 + level
		for slot: String in player.equipment_slots:
			var item: Dictionary = player.call("get_equipped_item", slot)
			if not item.is_empty():
				player.equipment_slots[slot]["affixes"] = _appraisal.roll_affixes(int(item["affix_slots"]), level, rng)
		player.call("recalculate_stats")
	_chores() # spends the stat points
	player.hp = player.max_hp
	var scene := "dungeon" if int(_opt["party"]) > 0 else "wild_emerald_boss" # no adventurers elsewhere
	game.call("switch_scene", scene)
	for i in range(5):
		await physics_frame
	for e: Node in get_nodes_in_group("enemies"):
		e.free()
	var room := player.global_position
	if scene == "dungeon":
		(game.get("_respawn_timer") as Timer).stop()
		room = _open_spot()
		for body: Node2D in world.find_children("*", "StaticBody2D", true, false):
			if body.collision_layer == 16 and body.global_position.distance_to(room) < 260.0: # rocks and ore
				body.free()
		player.call("teleport_to", room)
	_add_party(int(_opt["party"]), level, room)
	var id := str(_opt["boss_id"])
	var boss: CharacterBody2D
	if id.begins_with("boss_"):
		boss = (load("res://scripts/enemies/wild_spawner.gd") as GDScript).call("spawn_boss", world, id, level, room + Vector2(90, 0))
	else:
		boss = (load("res://scripts/slime_king.gd") as GDScript).new()
		boss.call("setup", id, room + Vector2(90, 0), world)
		world.boss_container.add_child(boss)
	for i in range(3):
		await physics_frame
	var row := {"job": _opt["job"], "level": level, "boss": id, "party": int(_opt["party"]), "dodge": _opt["dodge"], "seed": _opt["seed"],
		"boss_hp": boss.max_hp, "bots": get_nodes_in_group("bots").filter(func(b: Node) -> bool: return b.get("in_party") == true).map(func(b: Node) -> int: return int(b.get("level"))), "max_hp": player.max_hp, "attack": player.computed_stats["attack"]}
	var names: Array = [boss.get("boss_name")]
	var full: int = boss.max_hp
	if str(_opt["keep_hp"]) == "1":
		full = 2000000000
		boss.max_hp = full
		boss.hp = full
	var ab: Node = player.get("auto_battle")
	var potions: int = player.call("get_item_count", "high_potion")
	var last_hp: int = player.hp
	var lost := 0
	var big_hits := 0
	var deaths := 0
	var was_dead := false
	var t := 0.0
	var phase_at := []
	var still := 0.0
	var boss_hp := boss.hp as int
	while t < float(_opt["limit"]):
		await physics_frame
		t += STEP
		if not is_instance_valid(boss) or bool(boss.get("_is_dead")):
			break
		if "phase" in boss and int(boss.get("phase")) > phase_at.size():
			phase_at.append(snappedf(t, 0.1))
		if player.hp < last_hp:
			lost += last_hp - player.hp
			if last_hp - player.hp >= roundi(player.max_hp * 0.34):
				big_hits += 1
		last_hp = player.hp
		if player.is_dead():
			if not was_dead:
				deaths += 1
			was_dead = true
			_steer(Vector2.ZERO)
			continue
		if was_dead or world.current_scene != scene:
			was_dead = false
			player.call("teleport_to", boss.global_position + Vector2(-120, 0))
			last_hp = player.hp
		if not ab.enabled:
			ab.call("set_enabled", true)
		ab.anchor = boss.global_position
		if str(_opt["dodge"]) == "1":
			_dodge(ab)
		still = 0.0 if boss.hp != boss_hp else still + STEP
		boss_hp = boss.hp
		if still > STUCK_SEC: # caught on a rock
			still = 0.0
			player.call("teleport_to", boss.global_position + Vector2(-70, 0))
	_steer(Vector2.ZERO)
	var done := not is_instance_valid(boss) or bool(boss.get("_is_dead"))
	row.merge({"won": done, "sec": snappedf(t, 0.1), "dps": roundi((full if done else full - boss.hp) / t), "deaths": deaths,
		"lost_per_min": roundi(lost * 60.0 / t), "big_hits": big_hits, "phases": phase_at,
		"potions": potions - int(player.call("get_item_count", "high_potion"))})
	f.store_line(JSON.stringify(row))
	print(JSON.stringify(row))

## The first place outside the safe zone with open ground all around.
func _open_spot() -> Vector2:
	for cell: Vector2i in world.get_open_spawn_cells(20, 50):
		var ok := true
		for y in range(-5, 6):
			for x in range(-6, 7):
				ok = ok and world.is_cell_walkable_for_bot(cell + Vector2i(x, y)) and not world.is_safe_cell(cell + Vector2i(x, y))
		if ok:
			return world.tile_to_world(cell)
	return player.global_position

## Adventurers at the player's level, at most 30, as in bench_party_survival.gd.
func _add_party(count: int, level: int, room: Vector2) -> void:
	var roster: RefCounted = game.get("bot_roster")
	game.call("_clear_adventurers")
	for node: Node in world.bot_container.get_children():
		node.free()
	for id: String in PARTY:
		var record: Dictionary = roster.roster[id]
		record["level"] = mini(30, level)
		record["job_id"] = roster.call("get_bot_record", id)["target_job"] if level >= 10 else "novice"
	roster.active_by_scene[world.current_scene] = PARTY.slice(0, count)
	if count > 0:
		game.call("_spawn_adventurers", world.current_scene)
		game.call("invite_all_eligible")
	(game.get("_hunt_timer") as Timer).stop()
	for bot: Node2D in game.call("get_party_bots"):
		bot.global_position = room + Vector2(randf_range(-50, 50), randf_range(-50, 50))

## Leaves every red warning the player stands in, and does not walk back in before it is over.
func _dodge(ab: Node) -> void:
	var away := Vector2.ZERO
	for t: Node2D in root.find_children("*", "TelegraphOverlay", true, false):
		if t.edge != TelegraphOverlay.EDGE or t.elapsed < float(_opt["react"]):
			continue
		var offset: Vector2 = player.global_position - t.global_position
		var margin := 14.0
		var gap := 0.0
		var out := offset.normalized() if offset.length() > 1.0 else Vector2.LEFT
		if t.line != Vector2.ZERO:
			var side: float = t.line.normalized().cross(offset)
			gap = absf(side) - t.radius
			out = t.line.normalized().orthogonal() * (-1.0 if side >= 0.0 else 1.0)
			if offset.dot(t.line.normalized()) < -margin:
				continue
		else:
			gap = offset.length() - t.radius
		if gap < margin:
			away += out
		elif gap < 60.0:
			ab._manual_pause = maxf(ab._manual_pause, 0.1)
	_steer(_free_way(away))
	if away != Vector2.ZERO:
		ab._manual_pause = 0.2

## The direction closest to `away` that does not run into a wall or a rock.
func _free_way(away: Vector2) -> Vector2:
	if away.length() < 0.01:
		return Vector2.ZERO
	for i in range(9):
		for side: float in [1.0, -1.0]:
			var dir := away.normalized().rotated(side * i * PI / 8.0)
			if not player.test_move(player.global_transform, dir * 70.0):
				return dir
	return away

func _steer(dir: Vector2) -> void:
	for a: Array in [["move_left", -dir.x], ["move_right", dir.x], ["move_up", -dir.y], ["move_down", dir.y]]:
		if float(a[1]) > 0.3:
			Input.action_press(a[0], minf(1.0, float(a[1])))
		else:
			Input.action_release(a[0])
