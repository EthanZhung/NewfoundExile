extends SceneTree

## AUTO-005..007 (DEC-419): auto-battle walks around walls, skips what it cannot reach, looks for the
## next monster in dungeons, and monsters no longer ride along on a moving player.
## Played in the real dungeon scene on a cleared 26 x 18 tile field with fixed-stat dummies.

const Saves = preload("res://scripts/save_manager.gd")
const FIELD := Rect2i(20, 20, 26, 18)
const PLAYER_CELL := Vector2i(26, 28)

const DUMMY_SRC := """extends CharacterBody2D
var hp: int = 1000000
var level := 1
var hits := 0
func _ready() -> void:
	add_to_group("enemies")
	collision_layer = 0
	collision_mask = 0
func get_combat_stats(_lv: int = -1) -> Dictionary:
	return {"level": level, "defense": 0, "evasion": 0, "crit_resist": 0.0, "hp": hp}
func is_targeting(_actor: Node) -> bool:
	return false
func is_engaged_with_player_side() -> bool:
	return false
func take_damage(amount: int, _kb: Vector2, _crit: bool = false, _attacker: Node = null) -> void:
	hits += 1
	hp = maxi(0, hp - amount)
"""

var game: Node2D
var world: Node2D
var player: CharacterBody2D
var ab: Node
var dummy_script := GDScript.new()
var Spawner: GDScript # loaded late: it needs the autoloads
var _checks := 0
var _failures := 0

func _initialize() -> void:
	_run.call_deferred()
	create_timer(300.0).timeout.connect(func() -> void:
		printerr("[FAIL] verify_auto_battle_walls timed out")
		quit(1))

func _check(ok: bool, context: String) -> void:
	_checks += 1
	if ok:
		print("  ok  ", context)
	else:
		_failures += 1
		printerr("[FAIL] ", context)

func _wait(sec: float) -> void:
	for i in range(int(sec * 60.0)):
		await physics_frame

func _run() -> void:
	var stamp := Time.get_ticks_usec()
	Saves.save_path = "user://verify_auto_walls_%d.json" % stamp
	Saves.account_path = "user://verify_auto_walls_account_%d.json" % stamp
	Spawner = load("res://scripts/enemies/wild_spawner.gd")
	dummy_script.source_code = DUMMY_SRC
	dummy_script.reload()
	game = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	root.add_child(game)
	world = game.get_node("World")
	player = game.get_node("Player")
	await _wait(0.05)
	game.set("_autosave_enabled", false)
	(game.get("_respawn_timer") as Timer).stop()
	game.call("switch_scene", "dungeon")
	await _wait(0.05)
	ab = player.auto_battle

	for job: String in ["warrior", "mage"]:
		await _test_wall(job)
	await _test_choice()
	await _test_stuck_skip()
	await _test_pickup()
	await _test_seek()
	await _test_no_ride()

	print("verify_auto_battle_walls: %d checks, %d failures" % [_checks, _failures])
	game.free()
	Saves.delete_save()
	Saves.delete_account_save()
	quit(1 if _failures > 0 else 0)

## Empty walled field, the player at PLAYER_CELL, `walls` put back in.
func _setup(walls: Array[Vector2i], job: String = "warrior") -> void:
	ab.call("set_enabled", false)
	for group: String in ["enemies", "loot_drops"]:
		for node in get_nodes_in_group(group):
			node.free()
	for cell: Vector2i in world.placed_props.keys():
		if FIELD.has_point(cell):
			var node: Variant = world.placed_props[cell].get("node")
			if is_instance_valid(node):
				node.free()
			world.placed_props.erase(cell)
	for y in range(FIELD.position.y, FIELD.end.y):
		for x in range(FIELD.position.x, FIELD.end.x):
			var cell := Vector2i(x, y)
			world.water_cells.erase(cell)
			world.barrier_layer.erase_cell(cell)
			world.wall_layer.erase_cell(cell)
			if x == FIELD.position.x or y == FIELD.position.y or x == FIELD.end.x - 1 or y == FIELD.end.y - 1 or cell in walls:
				world._set_wall(cell, world.TileIdx.WALL_DIRT)
	world.rebuild_navigation()
	player.call("set_character", job)
	player.level = 20
	player.call("recalculate_stats")
	player.hp = player.max_hp
	player.call("teleport_to", _at(PLAYER_CELL))
	await _wait(0.1)

func _at(cell: Vector2i) -> Vector2:
	return world.tile_to_world(cell)

func _dummy(cell: Vector2i, boss: bool = false, level: int = 1) -> CharacterBody2D:
	var d := CharacterBody2D.new()
	d.set_script(dummy_script)
	d.level = level
	d.position = _at(cell)
	world.enemy_container.add_child(d)
	if boss:
		d.add_to_group("bosses")
	return d

static func _wall_line(x: int, from_y: int, to_y: int) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	for y in range(from_y, to_y + 1):
		out.append(Vector2i(x, y))
	return out

static func _ring(center: Vector2i) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	for y in range(-1, 2):
		for x in range(-1, 2):
			if x != 0 or y != 0:
				out.append(center + Vector2i(x, y))
	return out

func _test_wall(job: String) -> void:
	await _setup(_wall_line(28, 25, 31), job)
	var d := _dummy(Vector2i(31, 28))
	ab.call("set_enabled", true)
	await _wait(6.0)
	_check(d.hits > 0, "%s walks around the wall and hits the target" % job)

func _test_choice() -> void:
	var shut := PLAYER_CELL + Vector2i(3, 0)
	await _setup(_ring(shut))
	var locked_in := _dummy(shut)
	ab.call("set_enabled", true)
	var start := player.global_position
	await _wait(1.5)
	_check(ab.call("get_current_target") == null and player.global_position.distance_to(start) < 2.0, "a walled-in monster is not chased")
	var open := _dummy(PLAYER_CELL + Vector2i(-4, 3))
	await _wait(2.0)
	_check(open.hits > 0 and locked_in.hits == 0, "the reachable monster is chosen over the closer one behind walls")
	# Far around the wall: more than the search radius times max_walk_ratio.
	await _setup(_wall_line(28, 22, 33))
	_dummy(Vector2i(30, 31))
	_check(ab.call("find_target") != null, "a short detour is accepted")
	ab.get("_pathing")["max_walk_ratio"] = 0.5
	_check(ab.call("find_target") == null, "a detour longer than the limit is not")
	ab.get("_pathing")["max_walk_ratio"] = 2.0

func _test_stuck_skip() -> void:
	await _setup([])
	# Something solid the tile grid does not know about, all around the player.
	var cage: Array[Node] = []
	for side: Vector2 in [Vector2.LEFT, Vector2.RIGHT, Vector2.UP, Vector2.DOWN]:
		var body := StaticBody2D.new()
		body.collision_layer = 1
		var col := CollisionShape2D.new()
		var box := RectangleShape2D.new()
		box.size = Vector2(8, 70) if side.x != 0.0 else Vector2(70, 8)
		col.shape = box
		body.add_child(col)
		body.position = _at(PLAYER_CELL) + side * 30.0
		world.props_container.add_child(body)
		cage.append(body)
	var d := _dummy(PLAYER_CELL + Vector2i(6, 0))
	await _wait(0.1)
	ab.call("set_enabled", true)
	await _wait(1.0)
	_check(ab.call("get_current_target") == d, "target taken before the way turns out blocked")
	await _wait(2.5)
	_check(ab.call("get_current_target") == null, "a target without progress is given up")
	for body in cage:
		body.free()
	await _wait(8.0)
	_check(d.hits > 0, "and tried again later")

func _test_pickup() -> void:
	await _setup(_wall_line(28, 26, 30))
	var before: int = player.call("get_item_count", "slime_gel")
	var drop: Area2D = world.spawn_loot("slime_gel", 1, _at(PLAYER_CELL + Vector2i(4, 0)), 0.0)
	drop.set("_vel", Vector2.ZERO)
	ab.call("set_enabled", true)
	await _wait(4.0)
	_check(int(player.call("get_item_count", "slime_gel")) == before + 1, "a drop behind a wall is walked to and picked up")

func _test_seek() -> void:
	var far := PLAYER_CELL + Vector2i(15, 0)
	await _setup(_wall_line(34, 24, 32))
	var d := _dummy(far)
	ab.call("set_enabled", true)
	await _wait(8.0)
	_check(d.hits > 0, "dungeon: walks to a monster far outside the search radius")

	await _setup([])
	var boss := _dummy(far, true)
	ab.call("set_enabled", true)
	await _wait(3.0)
	_check(boss.hits == 0 and player.global_position.distance_to(_at(PLAYER_CELL)) < 2.0, "a boss is never sought out")

	await _setup([])
	_dummy(far, false, 26)
	_check(ab.call("find_seek_target") == null, "monsters more than 5 levels above are not sought")
	var ok := _dummy(far, false, 25)
	_check(ab.call("find_seek_target") == ok, "monsters up to 5 levels above are")

	await _setup([])
	_dummy(far)
	var scenes: Array = ab.get("_pathing")["seek_scenes"]
	ab.get("_pathing")["seek_scenes"] = []
	ab.call("set_enabled", true)
	await _wait(2.0)
	_check(player.global_position.distance_to(_at(PLAYER_CELL)) < 2.0, "scenes not on the list: stays at the spot")
	ab.get("_pathing")["seek_scenes"] = scenes

	# A boss passed while seeking is left alone; one next to where the player chose to stand is fought.
	await _setup([])
	var near := _dummy(PLAYER_CELL + Vector2i(5, 0), true)
	ab.set("_seek_moved", true)
	_check(ab.call("find_target") == null, "a boss met on the way is not attacked first")
	ab.set("_seek_moved", false)
	_check(ab.call("find_target") == near, "a boss at the player's own spot is a normal target")

func _test_no_ride() -> void:
	for kind: String in ["slime", "slime king", "wild monster", "wild boss"]:
		await _setup([])
		player.call("teleport_to", _at(Vector2i(24, 28)))
		var pos := player.global_position + Vector2(0, -34)
		var e: CharacterBody2D
		match kind:
			"slime":
				game.call("_spawn_slime", "green", pos)
				e = world.enemy_container.get_child(-1)
			"slime king":
				e = CharacterBody2D.new()
				e.set_script(load("res://scripts/slime_king.gd"))
				e.setup("dungeon_king", pos, world)
				world.boss_container.add_child(e)
			"wild monster":
				e = Spawner.spawn_monster(world, "corrupted_cub", 5, "normal", pos)
			"wild boss":
				e = Spawner.spawn_boss(world, "boss_gorilla", 5, pos)
		e.move_speed = 40.0
		e.set("_charge_cd", 99.0)
		await _wait(0.5)
		var from := e.global_position
		var start := player.global_position
		Input.action_press("move_right")
		await _wait(1.5)
		Input.action_release("move_right")
		var ran := player.global_position.x - start.x
		_check(ran > 200.0 and e.global_position.x - from.x < 90.0, "%s stays behind when the player runs (%d vs %d px)" % [kind, e.global_position.x - from.x, ran])
