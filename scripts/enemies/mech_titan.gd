extends "res://scripts/enemies/wild_boss.gd"

## 不受控的多功能大型機器人. The basic attack is a slow bullet. 機群與飛彈齊射 in three parts:
##   open    the hatches open; markers show where the robots will stand
##   salvo   robots come (never more than `summon_count` alive) and missiles go up one after another;
##           each comes down on its own red circle near the target
##   vent    he closes the hatches and lets off steam: the weak time of every boss
## Freezing him stops the missiles that are not in the air yet. His robots fall together with him.
## Every missile costs its share of the maximum HP past the shield; standing still takes about as much
## as one ultimate of the other bosses (DEC-414).

const ID := "boss_mech_titan"
const DroneScript = preload("res://scripts/enemies/mech_drone.gd")
const MissileScript = preload("res://scripts/enemies/mech_missile.gd")
const SALVO_FPS := 10.0
const VENT_FPS := 2.5

var _to_launch := 0
var _launch_cd := 0.0
var _drones: Array[CharacterBody2D] = []
var _spots: Array[Vector2] = []
var _markers: Array[TelegraphOverlay] = []

func is_casting() -> bool:
	return super.is_casting() or is_launching()

func is_launching() -> bool:
	return _to_launch > 0

func drones() -> Array[CharacterBody2D]:
	_drones = _drones.filter(func(d: Variant) -> bool:
		return is_instance_valid(d) and not d.is_queued_for_deletion() and d.hp > 0)
	return _drones

func _land_attack() -> void:
	if is_instance_valid(_target):
		_shoot(_target.global_position - global_position)

func _start_ultimate() -> void:
	super._start_ultimate()
	_clear_telegraph() # the danger is around the target, not around him
	_mark_spots()

## Open places in a ring around him for the robots that are missing.
func _mark_spots() -> void:
	_clear_markers()
	var count := int(_spec.get("summon_count", 5)) - drones().size()
	var turn := randf() * TAU
	var reach := float(_ult.get("ring_px", 95.0))
	for i in range(count):
		var dir := Vector2.RIGHT.rotated(turn + TAU * i / count)
		var query := PhysicsRayQueryParameters2D.create(global_position, global_position + dir * (reach + 16.0), EnemyProjectile.WALL_MASK)
		var wall := get_world_2d().direct_space_state.intersect_ray(query)
		var open := reach if wall.is_empty() else maxf(0.0, global_position.distance_to(wall["position"]) - 16.0)
		_spots.append(global_position + dir * minf(reach, open))
		_markers.append(TelegraphOverlay.create_marker(self, _spots[i], float(_ult.get("marker_px", 16.0)), _charge_total,
			Color(str(_ult.get("marker_color", "#fb923c")))))

func _clear_markers() -> void:
	for m in _markers:
		if is_instance_valid(m):
			m.queue_free()
	_markers.clear()
	_spots.clear()

func _release_ultimate() -> void:
	_charge_left = 0.0
	for spot: Vector2 in _spots:
		var d: CharacterBody2D = DroneScript.new()
		d.setup_drone(str(_ult.get("monster", "rogue_robot")), self, spot)
		world_ref.enemy_container.add_child(d)
		_drones.append(d)
	_clear_markers()
	_to_launch = int(_spec.get("missile_count", 10))
	_launch_cd = 0.0

## The cooldown waits for the end of the salvo, or the last phase would have no pause between two.
func _think(delta: float) -> Vector2:
	if not is_launching():
		return super._think(delta)
	_launch_cd -= delta
	if _launch_cd <= 0.0:
		_launch_cd += float(_ult.get("missile_interval_sec", 0.25))
		_launch()
		_to_launch -= 1
		if _to_launch <= 0:
			_release_left = float(_ult.get("release_sec", 0.9))
			_atk_cd = maxf(_atk_cd, _release_left)
			_weak_pending = true
	return Vector2.ZERO

## The first missile and every third one go for the spot where the target stands, the others land around it.
func _launch() -> void:
	var center := _target.global_position if is_instance_valid(_target) else _ult_center
	_ult_center = center
	var index := int(_spec.get("missile_count", 10)) - _to_launch
	if index % 3 != 0:
		center += Vector2.RIGHT.rotated(randf() * TAU) * randf_range(0.35, 1.0) * float(_ult.get("missile_spread_px", 170.0))
	var missile := MissileScript.new()
	missile.setup(self, center, float(_spec.get("telegraph_sec", 1.2)), float(_spec.get("missile_radius_px", 76.0)),
		float(_ult.get("damage_mult", 1.0)), float(_ult.get("knockback", 180.0)))
	world_ref.projectile_container.add_child(missile)

func _cancel_actions() -> void:
	super._cancel_actions()
	_to_launch = 0
	_clear_markers()

func _animate(delta: float) -> void:
	super._animate(delta)
	if is_launching():
		_set_loop_frame("salvo", SALVO_FPS)
	elif _release_left > 0.0:
		_set_frame("vent", 0)
	elif is_weak():
		_set_loop_frame("vent", VENT_FPS)

func _die(killer: Node) -> void:
	for d in drones():
		d.vanish()
	super._die(killer)

## Also covers leaving the map.
func _exit_tree() -> void:
	for d: Variant in _drones:
		if is_instance_valid(d):
			d.queue_free()
	if is_instance_valid(world_ref) and is_instance_valid(world_ref.projectile_container):
		for shot: Node in world_ref.projectile_container.get_children():
			if shot.has_method("belongs_to") and (shot.belongs_to(self) or _drones.any(shot.belongs_to)):
				shot.queue_free()
