extends Node2D

const SkillVfxScript = preload("res://scripts/skills/skill_vfx.gd")

var direction: Vector2 = Vector2.RIGHT
var speed: float = 430.0
var max_range: float = 235.0
var damage: int = 26
var knockback_force: float = 265.0
var is_crit: bool = false
var pierce_left: int = 2
var skill_mult: float = 1.0
## Optional: called as on_hit.call(enemy, result) after a hit that landed (basic-attack skills
## use it for on-hit effects such as SK-MAG-01's freeze roll).
var on_hit: Callable = Callable()
## Basic-attack skill whose sprite art replaces the wind bolt ("" = wind bolt). Set before _ready.
var vfx_id: String = ""
var world_ref: Node2D = null
var visual_offset := Vector2.ZERO

var _traveled: float = 0.0
var _hit_ids: Dictionary = {}
var _sprite: Sprite2D = null
var _attacker: WeakRef
var _enable_light := true

func setup(start_pos: Vector2, p_dir: Vector2, p_damage: int, p_is_crit: bool, p_world: Node2D, p_speed: float = 430.0, p_range: float = 235.0, p_kb: float = 265.0, p_attacker: Node = null, p_enable_light: bool = true, p_skill_mult: float = 1.0) -> void:
	global_position = start_pos
	reset_physics_interpolation()
	direction = p_dir.normalized() if p_dir.length() > 0.01 else Vector2.DOWN
	damage = p_damage
	is_crit = p_is_crit
	world_ref = p_world
	speed = p_speed
	max_range = p_range
	knockback_force = p_kb
	_attacker = weakref(p_attacker) if is_instance_valid(p_attacker) else null
	_enable_light = p_enable_light
	skill_mult = p_skill_mult

func _ready() -> void:
	add_to_group("projectiles")
	z_index = 1 if is_instance_valid(world_ref) and get_parent() == world_ref.projectile_container else 7
	_sprite = Sprite2D.new()
	_sprite.position = visual_offset
	_sprite.texture = PixelArt.get_tex("wind_bolt")
	_sprite.scale = Vector2(1.25, 1.25) if is_crit else Vector2(1.0, 1.0)
	_sprite.modulate = Color("#fde047") if is_crit else Color("#7dd3fc")
	var unshaded := CanvasItemMaterial.new()
	unshaded.light_mode = CanvasItemMaterial.LIGHT_MODE_UNSHADED
	_sprite.material = unshaded
	add_child(_sprite)
	if SkillVfxScript.has_entry(vfx_id, "missile"):
		_sprite.visible = false
		var art := SkillVfxScript.play(self, vfx_id, "missile", visual_offset, {"loop": true, "dir": direction})
		if is_crit:
			art.scale = Vector2(1.25, 1.25)

	if _enable_light:
		var light := PointLight2D.new()
		light.position = visual_offset
		light.texture = PixelArt.get_light_texture()
		light.color = Color("#7dd3fc")
		light.energy = 0.42
		light.texture_scale = 1.2
		add_child(light)

	_check_hits()

func _physics_process(delta: float) -> void:
	var step := speed * delta
	var next_position := global_position + direction * step
	if is_instance_valid(world_ref) and world_ref.has_method("allows_sky_combat") and not world_ref.allows_sky_combat(global_position, next_position):
		_burst_and_free()
		return
	if not _enable_light:
		var query := PhysicsRayQueryParameters2D.create(global_position, next_position, 1 | 16)
		if not get_world_2d().direct_space_state.intersect_ray(query).is_empty():
			_burst_and_free()
			return
	global_position = next_position
	_traveled += step
	if is_instance_valid(_sprite):
		_sprite.rotation += delta * 14.0

	if _check_hits():
		return

	if is_instance_valid(world_ref) and world_ref.has_method("world_to_tile") and world_ref.has_method("has_wall"):
		var cell: Vector2i = world_ref.world_to_tile(global_position)
		if world_ref.has_wall(cell):
			_burst_and_free()
			return

	if _traveled >= max_range:
		_burst_and_free()

func _check_hits() -> bool:
	if not is_inside_tree():
		return false
	var attacker: Node = _attacker.get_ref() if _attacker != null else null
	for enemy in get_tree().get_nodes_in_group("enemies"):
		if not is_instance_valid(enemy) or enemy.is_queued_for_deletion() or not enemy.has_method("take_damage"):
			continue
		var eid := enemy.get_instance_id()
		if _hit_ids.has(eid):
			continue
		if global_position.distance_to(enemy.global_position) <= 22.0:
			if is_instance_valid(attacker) and attacker.has_method("can_attack_enemy") and not attacker.can_attack_enemy(enemy):
				continue
			_hit_ids[eid] = true
			if is_instance_valid(attacker) and attacker.has_method("resolve_attack_against") and attacker.has_method("apply_attack_result"):
				var res: Dictionary = attacker.resolve_attack_against(enemy, skill_mult)
				attacker.apply_attack_result(enemy, res, direction * knockback_force)
				if on_hit.is_valid() and bool(res.get("hit", false)) and not bool(res.get("invincible_blocked", false)) \
						and is_instance_valid(enemy) and not enemy.is_queued_for_deletion():
					on_hit.call(enemy, res)
			else:
				if is_instance_valid(attacker) and attacker.has_method("record_combat_hit"):
					attacker.record_combat_hit(enemy)
				enemy.take_damage(damage, direction * knockback_force, is_crit, attacker)
			pierce_left -= 1
			if pierce_left <= 0:
				_burst_and_free()
				return true
	return false

func _burst_and_free() -> void:
	var player := get_tree().get_first_node_in_group("player") as Node2D
	var show_particles := _enable_light or (is_instance_valid(player) and player.global_position.distance_to(global_position) <= 450.0)
	if show_particles and is_instance_valid(world_ref) and world_ref.has_method("_spawn_hit_particles"):
		world_ref._spawn_hit_particles(global_position, Color("#7dd3fc"))
	if not vfx_id.is_empty():
		SkillVfxScript.play(get_parent(), vfx_id, "impact", global_position + visual_offset, {"dir": direction})
	queue_free()
