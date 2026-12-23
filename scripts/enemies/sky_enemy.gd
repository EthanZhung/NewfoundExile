extends "res://scripts/enemies/wild_enemy.gd"

signal elite_defeated(region: int)

var sky_region: int
var is_sky_elite: bool
var home: Vector2
var _regen_rate: float
var _regen_fraction := 0.0
var _home_timeout: float
var _return_time := 0.0

func setup_island(world: Node2D, origin: Vector2, region: int, elite: bool,
		id: String, spawn_level: int, enc: Dictionary) -> void:
	sky_region = region
	is_sky_elite = elite
	home = origin
	_regen_rate = float(enc["elite_regen_per_second"])
	_home_timeout = float(enc["home_timeout_sec"])
	setup_wild(id, spawn_level, "rare" if elite else "normal", origin, world)
	if elite:
		monster_name = "【精英】" + monster_name

func _in_safe_zone(pos: Vector2) -> bool:
	return world_ref.sky_regions.get(world_ref.world_to_tile(pos), -1) != sky_region

func _can_target(actor: Node2D) -> bool:
	return super._can_target(actor) and world_ref.allows_sky_hit(actor, self)

func _physics_process(delta: float) -> void:
	if _is_dead:
		return
	var previous := global_position
	if EnemySkillStatus.is_frozen(self):
		_target = _choose_target()
	super._physics_process(delta)
	if _in_safe_zone(global_position):
		global_position = previous
	if is_sky_elite:
		sky_regen(delta)

func _think(delta: float) -> Vector2:
	if _target != null:
		_return_time = 0.0
		return super._think(delta)
	_cancel_actions()
	_knock_vel = Vector2.ZERO
	if is_sky_elite:
		return Vector2.ZERO
	var offset := home - global_position
	_return_time += delta
	if offset.length() > move_speed * delta and _return_time < _home_timeout:
		return offset.normalized() * move_speed
	global_position = home
	_return_time = 0.0
	hp = max_hp
	_health_bar.value = hp
	_attackers.clear()
	_last_attacker = null
	_damaged_by_player_side = false
	return Vector2.ZERO

func sky_regen(delta: float) -> void:
	if _is_dead or not is_sky_elite or _target != null or hp >= max_hp:
		_regen_fraction = 0.0
		return
	_regen_fraction += max_hp * _regen_rate * delta
	var points := floori(_regen_fraction + 0.000001)
	_regen_fraction -= points
	hp = mini(max_hp, hp + points)
	_health_bar.value = hp
	_health_timer = 1.0

func _die(killer: Node) -> void:
	super._die(killer)
	if is_instance_valid(killer) and killer.has_method("get_summon_owner"):
		killer = killer.get_summon_owner()
	if is_sky_elite and is_instance_valid(killer) and killer == _player_ref:
		elite_defeated.emit(sky_region)
