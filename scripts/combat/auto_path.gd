extends RefCounted

## AUTO-005: walking and sight checks for the player's auto-battle. Routes come from the world's
## shared tile grid (the one the AI adventurers use); the player still walks with move_and_slide.

const BLOCK_MASK := 1 | 16 # what stops the player: walls and solid props
const BODY_RADIUS := 9.0 # a little under the player's 10, so a wall being touched does not block
const LOOK_AHEAD := 8 # path cells checked for a straight shortcut

var player: CharacterBody2D
var world: Node2D

var _route := PackedVector2Array()
var _route_goal := Vector2.INF
var _route_left := 0.0
var _shape := CircleShape2D.new()

func _init() -> void:
	_shape.radius = BODY_RADIUS

func reset() -> void:
	_route = PackedVector2Array()
	_route_goal = Vector2.INF
	_route_left = 0.0

func tick(delta: float) -> void:
	_route_left = maxf(0.0, _route_left - delta)

## Nothing solid between two points, so a shot or a blow gets through.
func sees(from: Vector2, to: Vector2) -> bool:
	var query := PhysicsRayQueryParameters2D.create(from, to, BLOCK_MASK)
	return player.get_world_2d().direct_space_state.intersect_ray(query).is_empty()

## The player's body fits along the straight line.
func can_walk_straight(from: Vector2, to: Vector2) -> bool:
	if not sees(from, to):
		return false
	var query := PhysicsShapeQueryParameters2D.new()
	query.shape = _shape
	query.transform = Transform2D(0.0, from)
	query.motion = to - from
	query.collision_mask = BLOCK_MASK
	return player.get_world_2d().direct_space_state.cast_motion(query)[0] >= 1.0

## Walking distance from the player around walls; INF when there is no way.
func walk_distance(to: Vector2) -> float:
	var from := player.global_position
	if not _has_grid() or can_walk_straight(from, to):
		return from.distance_to(to)
	var path: PackedVector2Array = world.call("find_bot_path", from, to)
	if path.is_empty():
		return INF
	var total := path[path.size() - 1].distance_to(to)
	for i in range(1, path.size()):
		total += path[i].distance_to(path[i - 1])
	return maxf(total, from.distance_to(to))

## One step of a walk to `goal`. Returns false when no route exists.
func walk_to(goal: Vector2, repath_sec: float) -> bool:
	var here := player.global_position
	if not _has_grid() or can_walk_straight(here, goal):
		player.call("command_move_to", goal)
		return true
	if _route_left <= 0.0 or _route_goal.distance_squared_to(goal) > 64.0 * 64.0:
		_route = world.call("find_bot_path", here, goal)
		_route_goal = goal
		_route_left = repath_sec
	if _route.is_empty():
		return false
	var near := 0
	for i in range(_route.size()):
		if here.distance_squared_to(_route[i]) < here.distance_squared_to(_route[near]):
			near = i
	var next := mini(near + 1, _route.size() - 1)
	for i in range(mini(near + LOOK_AHEAD, _route.size() - 1), next, -1):
		if can_walk_straight(here, _route[i]):
			next = i
			break
	if not can_walk_straight(here, _route[next]):
		next = near # not past the corner yet
	player.call("command_move_to", _route[next])
	return true

func _has_grid() -> bool:
	return is_instance_valid(world) and world.has_method("find_bot_path")
