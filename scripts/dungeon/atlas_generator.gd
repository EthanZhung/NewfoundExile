extends RefCounted

## DUN-002: builds one random dungeon as plain data; nothing here touches the scene tree.
## The same seed, config and RULES_VERSION always give the same plan. All randomness comes from
## the seeded generator, so never call randi()/randf()/shuffle() here.
##
## Plan: floor {cell: true}, walls [cell], rooms [Rect2i] (0 = entrance, last = boss), spawn,
## entrance and exit (portal cells), boss, boss_id, monsters [{cell, id, rarity}],
## decor [{cell, kind}], theme, seed, attempts.

const RULES_VERSION := 1
const DIRS: Array[Vector2i] = [Vector2i.RIGHT, Vector2i.LEFT, Vector2i.DOWN, Vector2i.UP]

## {} when no valid layout came out of `max_gen_retries` tries. `rarity_weights` as in
## enemies_config.json; `center` is the map cell the dungeon is built around.
static func generate(p_seed: int, cfg: Dictionary, rarity_weights: Dictionary, center: Vector2i) -> Dictionary:
	var themes: Array = cfg.get("themes", [])
	if themes.is_empty():
		return {}
	var rng := RandomNumberGenerator.new()
	rng.seed = p_seed
	var theme: Dictionary = themes[rng.randi() % themes.size()]
	for attempt in range(1, maxi(1, int(cfg.get("max_gen_retries", 20))) + 1):
		var plan := _build(rng, cfg, theme, rarity_weights, center)
		if not plan.is_empty() and problems(plan, cfg).is_empty():
			plan["theme"] = theme
			plan["seed"] = p_seed
			plan["attempts"] = attempt
			return plan
	return {}

static func _build(rng: RandomNumberGenerator, cfg: Dictionary, theme: Dictionary, weights: Dictionary, center: Vector2i) -> Dictionary:
	var size := _vec(cfg.get("area_tiles", [64, 48]))
	var area := Rect2i(center - size / 2, size)
	var boss_size := _vec(cfg.get("boss_room_tiles", [15, 11]))
	var rooms: Array[Rect2i] = [_place(rng, area, boss_size)]
	var wanted := _roll(rng, cfg.get("rooms", [7, 9]))
	var gap := int(cfg.get("room_gap_tiles", 3))
	for i in range(200):
		if rooms.size() >= wanted:
			break
		var room := _place(rng, area, Vector2i(_roll(rng, cfg.get("room_width_tiles", [8, 12])), _roll(rng, cfg.get("room_height_tiles", [7, 10]))))
		if rooms.all(func(other: Rect2i) -> bool: return not other.grow(gap).intersects(room)):
			rooms.append(room)
	if rooms.size() < wanted:
		return {}

	var floor_cells := {}
	for room: Rect2i in rooms:
		_carve(floor_cells, room)
	_connect_rooms(rng, floor_cells, rooms, float(cfg.get("loop_chance", 0.15)), int(cfg.get("corridor_width_tiles", 3)))

	# The entrance is the room with the longest walk to the boss.
	var boss: Vector2i = rooms[0].get_center()
	var steps := distances(floor_cells, boss)
	var far := 1
	for i in range(1, rooms.size()):
		if int(steps.get(rooms[i].get_center(), -1)) > int(steps.get(rooms[far].get_center(), -1)):
			far = i
	var boss_room: Rect2i = rooms.pop_front()
	var start_room: Rect2i = rooms.pop_at(far - 1)
	rooms.push_front(start_room)
	rooms.push_back(boss_room)

	var start := start_room.get_center()
	var plan := {
		"rooms": rooms, "floor": floor_cells, "boss": boss,
		"spawn": start + Vector2i(0, 1), "entrance": start + Vector2i(0, -1),
		"exit": Vector2i(boss.x, boss_room.position.y + 1),
		"boss_id": str(_pick(rng, theme.get("bosses", []))),
		"monsters": [] as Array[Dictionary], "decor": [] as Array[Dictionary],
	}
	var taken := {}
	for room: Rect2i in rooms.slice(1, rooms.size() - 1):
		_furnish(rng, plan, room, taken, cfg, theme, weights)
	for corner: Vector2i in _corners(start_room):
		_add_decor(plan, taken, corner, "torch")
	for corner: Vector2i in _corners(boss_room):
		_add_decor(plan, taken, corner, "torch")
	plan["walls"] = _walls_around(floor_cells)
	return plan

## Pillars, decoration and monsters of an ordinary room.
static func _furnish(rng: RandomNumberGenerator, plan: Dictionary, room: Rect2i, taken: Dictionary, cfg: Dictionary, theme: Dictionary, weights: Dictionary) -> void:
	var floor_cells: Dictionary = plan["floor"]
	var middle := room.get_center()
	for i in range(_roll(rng, cfg.get("pillars_per_room", [0, 3]))):
		# Two free tiles on every side: a pillar never narrows a door or a corridor mouth.
		var cell := _random_cell(rng, room.grow(-2))
		if Vector2(cell - middle).length() < 2.0 or _any_near(taken, cell, 2):
			continue
		floor_cells.erase(cell)
		taken[cell] = true
	var kinds: Array = theme.get("decor", [])
	for corner: Vector2i in _corners(room):
		var roll := rng.randf()
		if roll < 0.35:
			_add_decor(plan, taken, corner, "torch")
		elif roll < 0.8 and not kinds.is_empty():
			_add_decor(plan, taken, corner, str(_pick(rng, kinds)))
	var wanted := _roll(rng, cfg.get("monsters_per_room", [3, 5]))
	for i in range(60):
		if wanted <= 0:
			break
		var cell := _random_cell(rng, room.grow(-1))
		if not floor_cells.has(cell) or _any_near(taken, cell, int(cfg.get("monster_gap_tiles", 2)) - 1):
			continue
		taken[cell] = true
		plan["monsters"].append({"cell": cell, "id": str(_pick(rng, theme.get("monsters", []))), "rarity": _roll_rarity(rng, weights)})
		wanted -= 1

## Shortest links first until every ordinary room is reachable, then a few extra ones for loops.
## The boss room (index 0) hangs on the closest room only, so nothing lies behind the boss.
static func _connect_rooms(rng: RandomNumberGenerator, floor_cells: Dictionary, rooms: Array[Rect2i], loop_chance: float, width: int) -> void:
	var joined: Array[int] = [1]
	var linked := {}
	while joined.size() < rooms.size() - 1:
		var best := Vector2i(-1, -1)
		var best_len := INF
		for a: int in joined:
			for b in range(1, rooms.size()):
				if joined.has(b):
					continue
				var length := Vector2(rooms[a].get_center() - rooms[b].get_center()).length()
				if length < best_len:
					best_len = length
					best = Vector2i(a, b)
		joined.append(best.y)
		linked[Vector2i(mini(best.x, best.y), maxi(best.x, best.y))] = true
		_carve_corridor(rng, floor_cells, rooms[best.x].get_center(), rooms[best.y].get_center(), width)
	for a in range(1, rooms.size()):
		for b in range(a + 1, rooms.size()):
			if not linked.has(Vector2i(a, b)) and rng.randf() < loop_chance:
				_carve_corridor(rng, floor_cells, rooms[a].get_center(), rooms[b].get_center(), width)
	var nearest := 1
	for b in range(2, rooms.size()):
		if Vector2(rooms[b].get_center() - rooms[0].get_center()).length() < Vector2(rooms[nearest].get_center() - rooms[0].get_center()).length():
			nearest = b
	_carve_corridor(rng, floor_cells, rooms[nearest].get_center(), rooms[0].get_center(), width)

static func _carve_corridor(rng: RandomNumberGenerator, floor_cells: Dictionary, a: Vector2i, b: Vector2i, width: int) -> void:
	var corner := Vector2i(b.x, a.y) if rng.randf() < 0.5 else Vector2i(a.x, b.y)
	for leg: Array in [[a, corner], [corner, b]]:
		var from := Vector2i(mini(leg[0].x, leg[1].x), mini(leg[0].y, leg[1].y))
		var to := Vector2i(maxi(leg[0].x, leg[1].x), maxi(leg[0].y, leg[1].y))
		_carve(floor_cells, Rect2i(from - Vector2i.ONE * (width / 2), to - from + Vector2i.ONE * width))

static func _carve(floor_cells: Dictionary, rect: Rect2i) -> void:
	for y in range(rect.position.y, rect.end.y):
		for x in range(rect.position.x, rect.end.x):
			floor_cells[Vector2i(x, y)] = true

static func _walls_around(floor_cells: Dictionary) -> Array[Vector2i]:
	var walls := {}
	for cell: Vector2i in floor_cells:
		for y in range(-1, 2):
			for x in range(-1, 2):
				var side := cell + Vector2i(x, y)
				if not floor_cells.has(side):
					walls[side] = true
	var out: Array[Vector2i] = []
	out.assign(walls.keys())
	return out

## Walking steps from `from` to every floor cell that can be reached.
static func distances(floor_cells: Dictionary, from: Vector2i, blocked: Dictionary = {}) -> Dictionary:
	var steps := {}
	if not floor_cells.has(from) or blocked.has(from):
		return steps
	steps[from] = 0
	var queue: Array[Vector2i] = [from]
	var head := 0
	while head < queue.size():
		var cell := queue[head]
		head += 1
		for dir: Vector2i in DIRS:
			var next := cell + dir
			if floor_cells.has(next) and not blocked.has(next) and not steps.has(next):
				steps[next] = int(steps[cell]) + 1
				queue.append(next)
	return steps

## Everything that makes a plan unplayable; empty = good. generate() only returns good plans.
static func problems(plan: Dictionary, cfg: Dictionary) -> Array[String]:
	var out: Array[String] = []
	var floor_cells: Dictionary = plan["floor"]
	var spawn: Vector2i = plan["spawn"]
	var boss: Vector2i = plan["boss"]
	var portals := {plan["entrance"]: true, plan["exit"]: true}
	for cell: Vector2i in portals:
		if not floor_cells.has(cell):
			out.append("portal %s is not on the floor" % cell)
	var steps := distances(floor_cells, spawn, portals)
	if steps.size() != floor_cells.size() - portals.size():
		out.append("only %d of %d floor cells can be reached" % [steps.size(), floor_cells.size() - portals.size()])
	for cell: Vector2i in portals:
		if not DIRS.any(func(dir: Vector2i) -> bool: return steps.has(cell + dir)):
			out.append("portal %s cannot be reached" % cell)
	if int(steps.get(boss, -1)) < int(cfg.get("min_boss_path_tiles", 30)):
		out.append("the boss is too close to the entrance")
	for y in range(-1, 2):
		for x in range(-1, 2):
			if not steps.has(boss + Vector2i(x, y)):
				out.append("the boss has no room")
	var walls := {}
	for wall: Vector2i in plan["walls"]:
		walls[wall] = true
		if floor_cells.has(wall):
			out.append("wall %s is on the floor" % wall)
	for cell: Vector2i in floor_cells:
		for dir: Vector2i in DIRS:
			if not floor_cells.has(cell + dir) and not walls.has(cell + dir):
				out.append("the edge at %s is open" % cell)
	var boss_room := {}
	_carve(boss_room, (plan["rooms"] as Array[Rect2i]).back())
	var before_boss := distances(floor_cells, spawn, boss_room)
	var safe := float(cfg.get("spawn_safe_tiles", 9))
	for monster: Dictionary in plan["monsters"]:
		if not before_boss.has(monster["cell"]) or Vector2(monster["cell"] - spawn).length() < safe:
			out.append("monster at %s is unreachable, behind the boss or too close to the entrance" % monster["cell"])
	if (plan["monsters"] as Array).is_empty() or str(plan["boss_id"]).is_empty():
		out.append("no monsters or no boss")
	return out

static func _add_decor(plan: Dictionary, taken: Dictionary, cell: Vector2i, kind: String) -> void:
	if (plan["floor"] as Dictionary).has(cell) and not taken.has(cell):
		taken[cell] = true
		plan["decor"].append({"cell": cell, "kind": kind})

static func _corners(room: Rect2i) -> Array[Vector2i]:
	var last := room.end - Vector2i.ONE
	return [room.position, Vector2i(last.x, room.position.y), Vector2i(room.position.x, last.y), last]

static func _any_near(taken: Dictionary, cell: Vector2i, reach: int) -> bool:
	for y in range(-reach, reach + 1):
		for x in range(-reach, reach + 1):
			if taken.has(cell + Vector2i(x, y)):
				return true
	return false

static func _place(rng: RandomNumberGenerator, area: Rect2i, size: Vector2i) -> Rect2i:
	return Rect2i(area.position + Vector2i(rng.randi_range(0, maxi(0, area.size.x - size.x)), rng.randi_range(0, maxi(0, area.size.y - size.y))), size)

static func _random_cell(rng: RandomNumberGenerator, rect: Rect2i) -> Vector2i:
	return rect.position + Vector2i(rng.randi_range(0, rect.size.x - 1), rng.randi_range(0, rect.size.y - 1))

static func _roll(rng: RandomNumberGenerator, span: Array) -> int:
	return rng.randi_range(int(span[0]), int(span[1]))

static func _vec(pair: Array) -> Vector2i:
	return Vector2i(int(pair[0]), int(pair[1]))

static func _pick(rng: RandomNumberGenerator, pool: Array) -> Variant:
	return "" if pool.is_empty() else pool[rng.randi() % pool.size()]

static func _roll_rarity(rng: RandomNumberGenerator, weights: Dictionary) -> String:
	var total := 0.0
	for weight: Variant in weights.values():
		total += float(weight)
	var roll := rng.randf() * total
	for id: String in weights:
		roll -= float(weights[id])
		if roll < 0.0:
			return id
	return "normal"
