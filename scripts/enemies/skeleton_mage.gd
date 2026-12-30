extends "res://scripts/enemies/wild_boss.gd"

## 不死的骷髏魔法師. One skill at a time:
##   basic     a magic bolt from the empty hand (the ranged attack of wild_enemy.gd)
##   beam      charges while a lane is shown; the direction is locked when the charge starts
##   summon    calls apprentices; with a full crowd the oldest ones flash, explode and are replaced
## The apprentices and all shots are gone as soon as the boss is.

const ID := "boss_skeleton_mage"
const ApprenticeScript = preload("res://scripts/enemies/skeleton_apprentice.gd")
const EnemyBeam = preload("res://scripts/enemies/enemy_beam.gd")

var _beam: Dictionary = {}
var _beam_cd := 0.0
var _beam_from := Vector2.ZERO
var _beam_line := Vector2.RIGHT
## Living apprentices, oldest first.
var _apprentices: Array[CharacterBody2D] = []
## Apprentices about to explode, and the time until they do and the new ones come.
var _primed: Array[CharacterBody2D] = []
var _fuse_left := 0.0
var _spots: Array[Vector2] = []
var _markers: Array[TelegraphOverlay] = []

func setup_boss(id: String, p_level: int, pos: Vector2, p_world: Node2D) -> void:
	super.setup_boss(id, p_level, pos, p_world)
	_beam = definition.get("beam", {})
	_beam_cd = float(_beam.get("interval_sec", 8.0))

func apprentices() -> Array[CharacterBody2D]:
	_apprentices = _apprentices.filter(_still_there)
	return _apprentices

static func _still_there(a: Variant) -> bool:
	return is_instance_valid(a) and not a.is_queued_for_deletion() and a.hp > 0

## The fuse runs on even while the boss is frozen: the red circles are already on the ground.
func _physics_process(delta: float) -> void:
	if _fuse_left > 0.0 and not _is_dead:
		_fuse_left -= delta
		if _fuse_left <= 0.0:
			_replace_primed()
	super._physics_process(delta)

func _think(delta: float) -> Vector2:
	_beam_cd = maxf(0.0, _beam_cd - delta)
	if _beam_cd <= 0.0 and _ult_cd > delta and not is_casting() and not is_weak() and not _weak_pending and _attack_time < 0.0 and _target != null \
			and not EnemySkillStatus.is_rooted(self) \
			and global_position.distance_to(_target.global_position) <= float(_beam.get("start_range", 260.0)) \
			and _has_clear_shot(_target.global_position):
		_start_beam()
		return Vector2.ZERO
	return super._think(delta)

func _land_attack() -> void:
	if is_instance_valid(_target):
		_shoot(_target.global_position - global_position)

# --- Beam ----------------------------------------------------------------------------------------

func _start_beam() -> void:
	_cast_anim = "beam"
	_charge_total = float(_beam.get("charge_sec", 1.0))
	_charge_left = _charge_total
	_beam_cd = float(_beam.get("interval_sec", 8.0))
	var offset := _target.global_position - global_position
	var dir := offset.normalized() if offset.length() > 0.1 else Vector2(_facing_x, 0)
	if absf(dir.x) > 0.05:
		_facing_x = signf(dir.x)
	_beam_from = global_position
	_beam_line = dir * _open_length(dir, float(_beam.get("length_px", 340.0)))
	_telegraph = TelegraphOverlay.create_line(self, _beam_from, _beam_line, float(_beam.get("half_width_px", 20.0)), _charge_total)
	_announce(str(_beam.get("name", "")))

## Distance to the first wall in this direction, at most `max_px`.
func _open_length(dir: Vector2, max_px: float) -> float:
	var query := PhysicsRayQueryParameters2D.create(global_position, global_position + dir * max_px, EnemyProjectile.WALL_MASK)
	var wall := get_world_2d().direct_space_state.intersect_ray(query)
	return max_px if wall.is_empty() else maxf(1.0, global_position.distance_to(wall["position"]))

## Hits everyone inside the lane that was shown.
func _fire_beam() -> void:
	_clear_telegraph()
	_release_left = float(_beam.get("release_sec", 0.32))
	_atk_cd = maxf(_atk_cd, _release_left)
	var half_width := float(_beam.get("half_width_px", 20.0))
	var ray := EnemyBeam.new()
	ray.setup(self, _beam_from, _beam_line, half_width, muzzle_offset("beam"), _beam)
	world_ref.projectile_container.add_child(ray)
	var dir := _beam_line.normalized()
	for actor: Node2D in hostile_actors():
		var offset := actor.global_position - _beam_from
		var along := offset.dot(dir)
		if along >= 0.0 and along <= _beam_line.length() and absf(offset.cross(dir)) <= half_width:
			_strike_ultimate(actor, float(_beam.get("hp_share", 0.35)), float(_beam.get("damage_mult", 2.2)), dir * float(_beam.get("knockback", 300.0)))

# --- Summon --------------------------------------------------------------------------------------

func _cap() -> int:
	return int(_spec.get("summon_cap", 15))

func _start_ultimate() -> void:
	_cast_anim = "ultimate"
	_charge_total = float(_spec.get("telegraph_sec", 1.0))
	_charge_left = _charge_total
	_ult_cd = _ultimate_cd()
	_spots.clear()
	if apprentices().size() < _cap():
		_mark_spots(_charge_total)
	_announce(str(_spec.get("ultimate_name", "亡靈召喚")))

func _release_ultimate() -> void:
	_charge_left = 0.0
	if _cast_anim == "beam":
		_fire_beam()
		return
	_weak_pending = true
	_release_left = float(_ult.get("release_sec", 0.6))
	_atk_cd = maxf(_atk_cd, _release_left)
	if apprentices().size() < _cap():
		_summon()
		return
	_fuse_left = float(_spec.get("self_destruct_delay_sec", 2.0))
	_primed = _apprentices.slice(0, int(_spec.get("self_destruct_count", 5)))
	_apprentices = _apprentices.slice(_primed.size())
	for a in _primed:
		a.prime(_fuse_left, float(_spec.get("self_destruct_radius_px", 72.0)))
	_mark_spots(_fuse_left)

func _replace_primed() -> void:
	for a: Variant in _primed:
		if _still_there(a):
			a.explode(float(_ult.get("explosion_mult", 1.0)), float(_ult.get("explosion_knockback", 220.0)))
	_primed.clear()
	_summon()

## Open places in a ring around the boss, each with a harmless marker until the apprentice comes.
func _mark_spots(sec: float) -> void:
	_clear_markers()
	_spots.clear()
	var count := int(_spec.get("summon_count", 5))
	var turn := randf() * TAU
	for i in range(count):
		var dir := Vector2.RIGHT.rotated(turn + TAU * i / count)
		var reach := float(_ult.get("ring_px", 78.0))
		# Keeps the whole body out of the wall.
		_spots.append(global_position + dir * maxf(0.0, minf(reach, _open_length(dir, reach + 16.0) - 16.0)))
		_markers.append(TelegraphOverlay.create_marker(self, _spots[i], float(_ult.get("marker_px", 16.0)), sec,
			Color(str(_ult.get("marker_color", "#a78bfa")))))

func _summon() -> void:
	if _spots.is_empty():
		_mark_spots(0.05)
	for i in range(mini(_spots.size(), _cap() - apprentices().size())):
		var a: CharacterBody2D = ApprenticeScript.new()
		a.setup_apprentice(str(_ult.get("monster", "apprentice_skeleton")), self, float(_spec.get("summon_stat_ratio", 0.5)), _spots[i])
		world_ref.enemy_container.add_child(a)
		_apprentices.append(a)
	_clear_markers()
	_spots.clear()

func _clear_markers() -> void:
	for m in _markers:
		if is_instance_valid(m):
			m.queue_free()
	_markers.clear()

# --- Clean-up ------------------------------------------------------------------------------------

func _announce(text: String) -> void:
	if is_instance_valid(world_ref) and _player_within(EFFECT_RADIUS):
		world_ref.spawn_floating_text(global_position + Vector2(0, -70), text + "！", Color("#fb923c"), 17)

## A cancelled beam must not touch the cooldown of the summon.
func _cancel_actions() -> void:
	var beam := _charge_left > 0.0 and _cast_anim == "beam"
	var summon := _charge_left > 0.0 and not beam
	var ult_cd := _ult_cd
	super._cancel_actions()
	if beam:
		_ult_cd = ult_cd
		_beam_cd = CANCELLED_COOLDOWN_SEC
	elif summon:
		_clear_markers()
		_spots.clear()

func _die(killer: Node) -> void:
	for a: Variant in _apprentices + _primed:
		if _still_there(a):
			a.vanish()
	super._die(killer)

## Also covers leaving the map.
func _exit_tree() -> void:
	for a: Variant in _apprentices + _primed:
		if is_instance_valid(a):
			a.queue_free()
	if is_instance_valid(world_ref) and is_instance_valid(world_ref.projectile_container):
		for shot: Node in world_ref.projectile_container.get_children():
			if shot.has_method("belongs_to") and (shot.belongs_to(self) or (_apprentices + _primed).any(shot.belongs_to)):
				shot.queue_free()
