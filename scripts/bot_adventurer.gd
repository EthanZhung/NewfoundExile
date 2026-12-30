extends CharacterBody2D

signal progression_changed

enum State { PATROL, HUNT, FOLLOW, ASSIST, DOWNED }

const SmoothPixels = preload("res://scripts/core/smooth_pixels.gd")
const WindProjectileScript = preload("res://scripts/wind_projectile.gd")
const DelayedHit = preload("res://scripts/combat/delayed_hit.gd")
const WeaponHoldStyles = preload("res://scripts/equipment/weapon_hold_styles.gd")
const BaseShieldScript = preload("res://scripts/combat/base_shield.gd")
const Sfx = preload("res://scripts/core/sfx.gd")
const DIRS: Array[String] = ["e", "se", "s", "sw", "w", "nw", "n", "ne"]
const BOT_LAYER := 32
const SOLID_MASK := 1 | 16
const PATH_INTERVAL := 0.35
const FOLLOW_LIMIT := 480.0
const STUCK_LIMIT := 3.0
const RECOVERY_DELAY := 5.0
const RESPAWN_DELAY := 6.0
const VISIBLE_EFFECT_RANGE := 450.0

var bot_id: String
var display_name: String
var gender: String
var job_id: String
var level: int
var exp: int
var hp: int
var max_hp: int
var base_attack: int
var in_party := false
var hunt_allowed := false

var _state := State.PATROL
var _roster: RefCounted
var _world: Node2D
var _player: CharacterBody2D
var _spawn_position: Vector2
var _patrol_goal: Vector2
var _patrol_wait := 0.0
var _class_spec: Dictionary
var _target: Node2D
var _target_refresh := 0.0
var _path := PackedVector2Array()
var _path_index := 0
var _path_refresh := 0.0
var _stuck_time := 0.0
var _rejoin_cooldown := 0.0
var _progress_position: Vector2
var _following_goal := Vector2.INF
var _movement_goal := Vector2.INF
var _knockback := Vector2.ZERO
var _facing := "s"
var _next_attack := 0.0
var _attack_animation := 0.0
## Melee blow of the current swing; its clock also drives the body frames.
var _blow: DelayedHit = null
var _combat_idle := 0.0
var _heal_clock := 0.0
var _revive_time := 0.0
var _flash_time := 0.0
## SK-DRU-04 Holy Guard: seconds of skill invincibility granted by the player's druid.
var skill_invincible_timer := 0.0
## Short invulnerability after a hit the base shield blocked, like the player's (DEC-371).
var _invuln_timer := 0.0
## SHIELD-001 base shield, same rules as the player's; a new map spawns new adventurers (full).
var base_shield = BaseShieldScript.new()
var _flash_color := Color.WHITE
var _sprite: AnimatedSprite2D
var _shadow: Sprite2D
var _name_label: Label
var _health_fill: ColorRect

func setup(p_bot_id: String, roster: RefCounted, world: Node2D, player: CharacterBody2D, spawn_position: Vector2) -> void:
	bot_id = p_bot_id
	_roster = roster
	_world = world
	_player = player
	_spawn_position = spawn_position
	_patrol_goal = spawn_position
	global_position = spawn_position
	var record: Dictionary = roster.get_bot_record(bot_id)
	display_name = str(record.get("name", bot_id))
	gender = str(record.get("gender", "male"))
	level = int(record.get("level", 1))
	exp = int(record.get("exp", 0))
	job_id = str(record.get("job_id", "novice"))
	_update_stats()
	hp = max_hp

func _ready() -> void:
	add_to_group("bots")
	add_to_group("allies")
	collision_layer = BOT_LAYER
	collision_mask = SOLID_MASK
	motion_mode = MOTION_MODE_FLOATING
	_progress_position = global_position
	_patrol_wait = randf_range(0.25, 0.9)
	_path_refresh = randf_range(0.0, PATH_INTERVAL)
	_target_refresh = randf_range(0.0, PATH_INTERVAL)
	var hit_shape := CollisionShape2D.new()
	var circle := CircleShape2D.new()
	circle.radius = 9.0
	hit_shape.shape = circle
	add_child(hit_shape)
	_build_visuals()
	base_shield.attach(self)
	_world.navigation_changed.connect(_on_navigation_changed)

func _build_visuals() -> void:
	_shadow = Sprite2D.new()
	_shadow.name = "Shadow"
	_shadow.texture = PixelArt.get_shadow_texture()
	_shadow.position = Vector2(0, 7)
	_shadow.z_index = 3
	add_child(_shadow)
	_sprite = AnimatedSprite2D.new()
	SmoothPixels.apply(_sprite)
	_sprite.name = "Sprite"
	_sprite.z_index = 4
	add_child(_sprite)
	_apply_character_frames()

	var unshaded := CanvasItemMaterial.new()
	unshaded.light_mode = CanvasItemMaterial.LIGHT_MODE_UNSHADED
	_name_label = Label.new()
	_name_label.name = "NameTag"
	_name_label.position = Vector2(-66, -67)
	_name_label.size.x = 132.0
	_name_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_name_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_name_label.add_theme_font_size_override("font_size", 11)
	_name_label.add_theme_color_override("font_outline_color", Color("#0f172a"))
	_name_label.add_theme_constant_override("outline_size", 3)
	_name_label.material = unshaded
	_name_label.z_index = 6
	add_child(_name_label)

	var health_track := ColorRect.new()
	health_track.name = "HealthBar"
	health_track.position = Vector2(-17, -51)
	health_track.size = Vector2(34, 3)
	health_track.color = Color("#263548")
	health_track.mouse_filter = Control.MOUSE_FILTER_IGNORE
	health_track.material = unshaded
	health_track.z_index = 6
	add_child(health_track)
	_health_fill = ColorRect.new()
	_health_fill.color = Color("#4ade80")
	_health_fill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_health_fill.use_parent_material = true
	health_track.add_child(_health_fill)
	_update_name_tag()
	_update_health_bar()

func _apply_character_frames() -> void:
	if not is_instance_valid(_sprite):
		return
	var meta: Dictionary = PixelArt.get_character_meta(job_id)
	_sprite.position = meta.get("sprite_offset", Vector2(0, -25))
	_sprite.scale = meta.get("sprite_scale", Vector2(0.84, 0.84))
	# WP-004: bots always hold their class weapon; use its armed animation set if one exists.
	var frames: SpriteFrames = null
	var default_wpn := str(ItemDB.CLASS_SPECS.get(job_id, {}).get("default_weapon", ""))
	var armed: Dictionary = WeaponHoldStyles.armed_set_for(job_id, str(ItemDB.get_item(default_wpn).get("icon", "")))
	if not armed.is_empty():
		frames = PixelArt.get_armed_sprite_frames(str(armed.get("frames", "")), gender, "", str(armed.get("motion_frames", "")))
	if frames == null:
		frames = PixelArt.get_character_sprite_frames(job_id, gender, false)
	_sprite.sprite_frames = frames
	_sprite.play("idle_" + _facing)

func _update_name_tag() -> void:
	if not is_instance_valid(_name_label):
		return
	_name_label.text = "%s%s Lv.%d" % ["[隊] " if in_party else "", display_name, level]
	_name_label.add_theme_color_override("font_color", Color("#64748b") if is_downed() else (Color("#86efac") if in_party else Color("#e2e8f0")))

func _update_health_bar() -> void:
	if is_instance_valid(_health_fill):
		_health_fill.size = Vector2(34.0 * float(hp) / max_hp, 3.0)

func _update_stats() -> void:
	_class_spec = ItemDB.get_class_spec(job_id)
	max_hp = 100 + (level - 1) * 10 + int(_class_spec.get("hp_bonus", 0))
	base_attack = (level - 1) * 2 + int(_class_spec.get("atk_bonus", 0))

func set_in_party(flag: bool) -> void:
	if in_party == flag:
		return
	in_party = flag
	_target = null
	_target_refresh = 0.0
	_stuck_time = 0.0
	_progress_position = global_position
	if not is_downed():
		_state = State.FOLLOW if in_party else State.PATROL
	_reset_path()
	_update_name_tag()

func is_downed() -> bool:
	return _state == State.DOWNED

func get_exp_to_next() -> int:
	return 60 + (level - 1) * 35

func get_status_label() -> String:
	match _state:
		State.DOWNED:
			return "倒地 %d 秒" % ceili(_revive_time)
		State.HUNT:
			return "狩獵"
		State.FOLLOW:
			return "隊友・跟隨"
		State.ASSIST:
			return "隊友・協戰"
	return "巡邏"

func _physics_process(delta: float) -> void:
	if is_downed():
		_revive_time = maxf(0.0, _revive_time - delta)
		if _revive_time <= 0.0:
			_respawn()
		return
	if _blow != null:
		_blow.tick(delta)
	_next_attack = maxf(0.0, _next_attack - delta)
	skill_invincible_timer = maxf(0.0, skill_invincible_timer - delta)
	_invuln_timer = maxf(0.0, _invuln_timer - delta)
	base_shield.tick(delta)
	_attack_animation = maxf(0.0, _attack_animation - delta)
	_path_refresh = maxf(0.0, _path_refresh - delta)
	_target_refresh = maxf(0.0, _target_refresh - delta)
	_rejoin_cooldown = maxf(0.0, _rejoin_cooldown - delta)
	_patrol_wait = maxf(0.0, _patrol_wait - delta)
	_flash_time = maxf(0.0, _flash_time - delta)
	_sprite.modulate = _flash_color if _flash_time > 0.0 else Color.WHITE

	if in_party and _has_live_player() and global_position.distance_to(_player.global_position) > FOLLOW_LIMIT:
		_try_rejoin()
	_select_behavior()
	_movement_goal = Vector2.INF
	var move_direction := Vector2.ZERO
	match _state:
		State.PATROL:
			move_direction = _patrol_direction()
		State.FOLLOW:
			move_direction = _follow_direction()
		State.HUNT, State.ASSIST:
			move_direction = _combat_direction()

	var speed := 138.0 * float(_class_spec.get("speed_mult", 1.0))
	if _state == State.PATROL:
		speed *= 0.65
	elif in_party and _has_live_player() and global_position.distance_to(_player.global_position) > 110.0:
		speed *= 1.55
	var drift := _soft_separation(move_direction)
	velocity = move_direction * speed + drift + _knockback
	_knockback = _knockback.move_toward(Vector2.ZERO, 640.0 * delta)
	move_and_slide()
	_update_stuck(delta)
	_update_recovery(delta)
	_update_animation(move_direction)

func _select_behavior() -> void:
	if not is_instance_valid(_target):
		_target = null
	if in_party:
		if _target_refresh <= 0.0:
			_target = _get_assist_target()
			_target_refresh = PATH_INTERVAL
		_state = State.ASSIST if _enemy_is_alive(_target) else State.FOLLOW
		return
	if not hunt_allowed:
		_target = null
		_state = State.PATROL
		return
	if _target_refresh <= 0.0:
		if not can_attack_enemy(_target):
			_target = _get_hunt_target()
		_target_refresh = PATH_INTERVAL
	_state = State.HUNT if can_attack_enemy(_target) else State.PATROL

func _get_assist_target() -> Node2D:
	if not _has_live_player():
		return null
	var now := Time.get_ticks_msec() / 1000.0
	var focus: Node2D = _player.last_combat_target.get_ref() if _player.last_combat_target != null else null
	if now - _player.last_combat_time <= 3.0 and _is_near_player(focus, 350.0):
		return focus
	var pursuer: Node2D = _player.last_attacker_enemy.get_ref() if _player.last_attacker_enemy != null else null
	if _is_near_player(pursuer, 260.0) and pursuer.is_targeting(_player):
		return pursuer
	var best_target: Node2D
	var best_score := INF
	for node in get_tree().get_nodes_in_group("enemies"):
		var enemy := node as Node2D
		if not _is_near_player(enemy, 245.0):
			continue
		var distance := _player.global_position.distance_to(enemy.global_position)
		var targets_player: bool = enemy.is_targeting(_player)
		if not targets_player and distance > 105.0:
			continue
		var score := distance if targets_player else 245.0 + distance
		if score < best_score:
			best_target = enemy
			best_score = score
	return best_target

func _get_hunt_target() -> Node2D:
	var candidates: Array[Node2D] = []
	for node in get_tree().get_nodes_in_group("enemies"):
		var enemy := node as Node2D
		if can_attack_enemy(enemy):
			candidates.append(enemy)
	candidates.sort_custom(func(a: Node2D, b: Node2D) -> bool:
		return global_position.distance_squared_to(a.global_position) < global_position.distance_squared_to(b.global_position))
	for enemy in candidates.slice(0, 5):
		if _is_in_attack_range(enemy) or not _world.find_bot_path(global_position, enemy.global_position).is_empty():
			return enemy
	return null

func _is_near_player(enemy: Node2D, distance: float) -> bool:
	return _enemy_is_alive(enemy) and _player.global_position.distance_squared_to(enemy.global_position) <= distance * distance

func _enemy_is_alive(enemy: Node2D) -> bool:
	return is_instance_valid(enemy) and not enemy.is_queued_for_deletion() and int(enemy.get("hp")) > 0

func can_attack_enemy(enemy: Node2D) -> bool:
	if not _enemy_is_alive(enemy):
		return false
	if in_party:
		return true
	if enemy.is_in_group("bosses"):
		return false
	if not hunt_allowed or enemy.is_engaged_with_player_side():
		return false
	return not _world.is_safe_cell(_world.world_to_tile(enemy.global_position))

func _combat_direction() -> Vector2:
	if not can_attack_enemy(_target):
		_target = null
		return Vector2.ZERO
	if _is_in_attack_range(_target):
		if _next_attack <= 0.0:
			_attack(_target)
		return Vector2.ZERO
	return _path_direction(_target.global_position)

func _is_in_attack_range(enemy: Node2D) -> bool:
	var reach := float(_class_spec.get("reach", 62.0))
	if bool(_class_spec.get("ranged", false)):
		reach = float(_class_spec.get("projectile_range", 235.0))
	return global_position.distance_squared_to(enemy.global_position) <= reach * reach and _has_clear_strike(enemy.global_position)

func _has_clear_strike(destination: Vector2) -> bool:
	var query := PhysicsRayQueryParameters2D.create(global_position, destination, SOLID_MASK)
	return get_world_2d().direct_space_state.intersect_ray(query).is_empty()

func _attack(target: Node2D) -> void:
	var aim := global_position.direction_to(target.global_position)
	if aim == Vector2.ZERO:
		aim = Vector2.DOWN
	_set_facing(aim)
	var spec := _class_spec
	_next_attack = float(spec.get("atk_cd", 0.30))
	_attack_animation = minf(0.44, _next_attack + 0.12)
	_reset_combat_idle()
	var weapon: Dictionary = ItemDB.get_item(str(spec.get("default_weapon", "class_unarmed")))
	if not bool(spec.get("ranged", false)):
		_start_melee(aim, spec, weapon)
		return
	_blow = null
	_sprite.stop()
	_sprite.play("attack_" + _facing)
	var critical := randf() < float(spec.get("crit_chance", 0.05))
	var damage := maxi(1, roundi((int(weapon.get("attack", 12)) + base_attack) * (float(spec.get("crit_mult", 1.5)) if critical else 1.0)))
	var force := float(spec.get("knockback", 220.0))
	var bolt := Node2D.new()
	bolt.set_script(WindProjectileScript)
	bolt.setup(global_position + aim * 16.0, aim, damage, critical, _world, float(spec.get("projectile_speed", 430.0)), float(spec.get("projectile_range", 235.0)), force, self, false)
	_world.projectile_container.add_child(bolt)

## Same rule as the player: the aim is fixed now, the damage lands on the contact frame.
func _start_melee(aim: Vector2, spec: Dictionary, weapon: Dictionary) -> void:
	if _blow != null:
		_blow.settle()
	_blow = DelayedHit.start(DelayedHit.basic_hit_sec(job_id, _next_attack), _land_melee.bind(aim, spec, weapon))
	_show_swing_frame()

func _land_melee(aim: Vector2, spec: Dictionary, weapon: Dictionary) -> void:
	var critical := randf() < float(spec.get("crit_chance", 0.05))
	var damage := maxi(1, roundi((int(weapon.get("attack", 12)) + base_attack) * (float(spec.get("crit_mult", 1.5)) if critical else 1.0)))
	var reach := float(spec.get("reach", 62.0))
	var arc := float(spec.get("dot_thresh", 0.18))
	for node in get_tree().get_nodes_in_group("enemies"):
		var enemy := node as Node2D
		if not can_attack_enemy(enemy):
			continue
		var offset := enemy.global_position - global_position
		if offset.length_squared() > reach * reach:
			continue
		if (offset.length_squared() < 24.0 * 24.0 or offset.normalized().dot(aim) > arc) and _has_clear_strike(enemy.global_position):
			enemy.take_damage(damage, aim * float(spec.get("knockback", 220.0)), critical, self)

func _dir4_from_facing() -> String:
	if _facing == "n" or _facing == "s":
		return _facing
	if _facing.contains("w"):
		return "w"
	return "e"

func _show_swing_frame() -> void:
	var anim := "attack_" + _facing
	var contact := DelayedHit.basic_contact_frame()
	if job_id == "warrior" and _sprite.sprite_frames != null:
		var dir4 := _dir4_from_facing()
		var royal := "combo1_" + dir4
		if _sprite.sprite_frames.has_animation(royal) and _sprite.sprite_frames.has_animation("comboend_" + dir4):
			anim = royal
			contact = DelayedHit.male_combo_contact_frame(0)
	if _sprite.animation != anim or _sprite.is_playing():
		_sprite.play(anim)
		_sprite.pause()
	var swing_sec := minf(0.44, float(_class_spec.get("atk_cd", 0.30)) + 0.12)
	_sprite.set_frame_and_progress(DelayedHit.swing_frame(_blow.t, _blow.hit_sec, swing_sec, \
		contact, _sprite.sprite_frames.get_frame_count(anim)), 0.0)

func _cancel_blow() -> void:
	if _blow != null:
		_blow.cancel()
		_blow = null
		_attack_animation = 0.0

func _patrol_direction() -> Vector2:
	if global_position.distance_squared_to(_patrol_goal) <= 8.0 * 8.0 and _patrol_wait > 0.0:
		return Vector2.ZERO
	if _patrol_wait <= 0.0:
		_patrol_wait = randf_range(1.8, 4.5)
		var origin: Vector2i = _world.world_to_tile(_spawn_position)
		for i in range(8):
			var cell := origin + Vector2i(randi_range(-6, 6), randi_range(-6, 6))
			if not _world.is_cell_walkable_for_bot(cell):
				continue
			var candidate: Vector2 = _world.tile_to_world(cell)
			if global_position.distance_squared_to(candidate) > 24.0 * 24.0:
				_patrol_goal = candidate
				break
	return _path_direction(_patrol_goal)

func _follow_direction() -> Vector2:
	if not _has_live_player():
		return Vector2.ZERO
	var slot := 0
	var members := 0
	for bot in _world.bot_container.get_children():
		if not bot.in_party or bot.is_downed():
			continue
		if bot == self:
			slot = members
		members += 1
	var angle := -PI * 0.5 + TAU * float(slot) / maxi(members, 1)
	var offset := Vector2(58.0 * cos(angle), 54.0 * sin(angle))
	var goal := _player.global_position + offset
	if not _world.is_cell_walkable_for_bot(_world.world_to_tile(goal)):
		goal = _player.global_position
	return _path_direction(goal)

func _path_direction(destination: Vector2) -> Vector2:
	if global_position.distance_squared_to(destination) <= 8.0 * 8.0:
		return Vector2.ZERO
	_movement_goal = destination
	if _path_refresh <= 0.0 and (_path_index >= _path.size() or _following_goal.distance_squared_to(destination) > 12.0 * 12.0):
		_path = _world.find_bot_path(global_position, destination)
		_path_index = 0
		_following_goal = destination
		_path_refresh = PATH_INTERVAL
	while _path_index < _path.size() and global_position.distance_squared_to(_path[_path_index]) <= 6.0 * 6.0:
		_path_index += 1
	if _path_index < _path.size():
		return global_position.direction_to(_path[_path_index])
	if _world.world_to_tile(global_position) == _world.world_to_tile(destination):
		return global_position.direction_to(destination)
	return Vector2.ZERO

func _reset_path() -> void:
	_path.clear()
	_path_index = 0
	_following_goal = Vector2.INF
	_path_refresh = 0.0

func _on_navigation_changed() -> void:
	# Invalidate the objective immediately. Keep the normal search cadence for repeated terrain edits.
	_path.clear()
	_path_index = 0
	_following_goal = Vector2.INF

func _soft_separation(move_direction: Vector2) -> Vector2:
	var drift := Vector2.ZERO
	for node in _world.bot_container.get_children():
		if node == self or node.is_downed():
			continue
		var away: Vector2 = global_position - node.global_position
		var length := away.length()
		if length <= 0.01:
			drift += Vector2.LEFT * 22.0 if bot_id < node.bot_id else Vector2.RIGHT * 22.0
		elif length < 22.0:
			drift += away / length * (22.0 - length) * 1.4
	if move_direction != Vector2.ZERO and drift.dot(move_direction) < 0.0:
		drift = drift.slide(move_direction)
	return drift.limit_length(24.0)

func _update_stuck(delta: float) -> void:
	if not in_party or not _has_live_player():
		_stuck_time = 0.0
		_progress_position = global_position
		return
	if global_position.distance_squared_to(_progress_position) > 14.0 * 14.0:
		_stuck_time = 0.0
		_progress_position = global_position
		return
	if not _movement_goal.is_finite():
		_stuck_time = 0.0
		return
	_stuck_time += delta
	if _stuck_time >= STUCK_LIMIT:
		_try_rejoin()
		_stuck_time = 0.0

func _try_rejoin() -> void:
	if _rejoin_cooldown > 0.0:
		return
	_rejoin_cooldown = PATH_INTERVAL
	var cell: Vector2i = _world.find_safe_bot_cell(_player.global_position, 2)
	if cell == _world.INVALID_BOT_CELL:
		return
	_cancel_blow()
	global_position = _world.tile_to_world(cell)
	reset_physics_interpolation()
	_knockback = Vector2.ZERO
	velocity = Vector2.ZERO
	_stuck_time = 0.0
	_progress_position = global_position
	_reset_path()
	_play_effect(Color("#93c5fd"))

func _has_live_player() -> bool:
	return is_instance_valid(_player) and not _player.is_dead()

func _set_facing(direction: Vector2) -> void:
	_facing = DIRS[posmod(roundi(direction.angle() / (PI / 4.0)), DIRS.size())]

func _update_animation(move_direction: Vector2) -> void:
	if _attack_animation > 0.0:
		if _blow != null:
			_show_swing_frame()
		return
	var moving := move_direction != Vector2.ZERO and get_real_velocity().length_squared() > 16.0
	if moving:
		_set_facing(move_direction)
	_sprite.play(("walk_" if moving else "idle_") + _facing)

## `is_dot`: a damage-over-time tick; takes HP past the base shield (`shield.dot_takes_layer`) and past
## the short invulnerability a blocked hit starts.
func take_damage(amount: int, knockback: Vector2, _source_enemy: Node = null, is_dot: bool = false) -> void:
	if amount <= 0 or is_downed():
		return
	var plain_dot: bool = is_dot and not base_shield.dot_takes_layer()
	if skill_invincible_timer > 0.0 or (_invuln_timer > 0.0 and not plain_dot):
		return
	_reset_combat_idle()
	if not plain_dot and bool(base_shield.absorb_on(self, _world)["absorbed"]):
		_invuln_timer = base_shield.absorbed_invuln_sec()
		if base_shield.keeps_knockback():
			_knockback = knockback
		if base_shield.shows_hurt_flash():
			_flash_time = 0.13
			_flash_color = Color("#fca5a5")
		return
	if not plain_dot:
		base_shield.note_hit()
	hp = maxi(0, hp - amount)
	if not is_dot:
		_knockback = knockback
	_update_health_bar()
	_flash_time = 0.13
	_flash_color = Color("#fca5a5")
	if hp > 0:
		return
	_cancel_blow()
	_state = State.DOWNED
	Sfx.play_at("death_female" if gender == "female" else "death_male", global_position)
	base_shield.refill(false)
	base_shield.set_hidden(true)
	_revive_time = RESPAWN_DELAY
	_target = null
	collision_layer = 0
	collision_mask = 0
	velocity = Vector2.ZERO
	_knockback = Vector2.ZERO
	_shadow.hide()
	_sprite.modulate = Color("#94a3b8")
	_sprite.play("die_" + _facing)
	_update_name_tag()

func grant_skill_invincible(sec: float) -> void:
	if sec > 0.0 and is_finite(sec) and not is_downed():
		skill_invincible_timer = maxf(skill_invincible_timer, sec)

func receive_skill_heal(amount: int) -> int:
	if amount <= 0 or is_downed():
		return 0
	var before := hp
	hp = mini(max_hp, hp + amount)
	_update_health_bar()
	return hp - before

func _reset_combat_idle() -> void:
	_combat_idle = 0.0
	_heal_clock = 0.0

func _update_recovery(delta: float) -> void:
	var idle_before := _combat_idle
	_combat_idle += delta
	if _combat_idle <= RECOVERY_DELAY or hp >= max_hp:
		return
	_heal_clock += minf(delta, _combat_idle - maxf(idle_before, RECOVERY_DELAY))
	if _heal_clock >= 1.0:
		var ticks := floori(_heal_clock)
		_heal_clock -= ticks
		hp = mini(max_hp, hp + ticks * maxi(1, roundi(max_hp * 0.08)))
		_update_health_bar()

func _respawn() -> void:
	var cell: Vector2i = _world.INVALID_BOT_CELL
	if in_party and _has_live_player():
		cell = _world.find_safe_bot_cell(_player.global_position, 2)
	if cell == _world.INVALID_BOT_CELL:
		var choices: Array[Vector2i] = _world.get_bot_spawn_cells(1, true)
		if choices.is_empty():
			_revive_time = 0.25
			return
		cell = choices[0]
	global_position = _world.tile_to_world(cell)
	reset_physics_interpolation()
	_progress_position = global_position
	hp = max_hp
	_invuln_timer = 0.0
	base_shield.set_hidden(false)
	_state = State.FOLLOW if in_party else State.PATROL
	_patrol_goal = global_position
	collision_layer = BOT_LAYER
	collision_mask = SOLID_MASK
	_stuck_time = 0.0
	_next_attack = 0.0
	_attack_animation = 0.0
	_target_refresh = 0.0
	_shadow.show()
	_reset_path()
	_reset_combat_idle()
	_update_name_tag()
	_update_health_bar()
	_sprite.play("idle_" + _facing)
	_play_effect(Color("#93c5fd"))

func gain_exp(amount: int) -> void:
	if amount <= 0 or level >= 30 or is_downed():
		return
	var result: Dictionary = _roster.apply_bot_exp(bot_id, amount)
	if result.is_empty():
		return
	var record: Dictionary = _roster.get_bot_record(bot_id)
	level = int(record["level"])
	exp = int(record["exp"])
	job_id = str(record["job_id"])
	if bool(result.get("leveled_up", false)):
		_update_stats()
		hp = max_hp
		_update_health_bar()
		_update_name_tag()
	if bool(result.get("auto_advanced", false)):
		_apply_character_frames()
		_play_effect(Color.AQUAMARINE)
		if _is_effect_visible():
			_world.spawn_floating_text(global_position + Vector2.UP * 58.0, "%s 轉職為%s！" % [display_name, str(_class_spec.get("name", ""))], Color.AQUAMARINE, 16)
	elif bool(result.get("leveled_up", false)) and _is_effect_visible():
		_world.spawn_floating_text(global_position + Vector2.UP * 58.0, "Lv.%d" % level, Color.GOLD, 15)
	progression_changed.emit()

func _is_effect_visible() -> bool:
	return is_instance_valid(_player) and global_position.distance_squared_to(_player.global_position) <= VISIBLE_EFFECT_RANGE * VISIBLE_EFFECT_RANGE

func _play_effect(tint: Color) -> void:
	_flash_time = 0.3
	_flash_color = tint
	if _is_effect_visible():
		_world._spawn_hit_particles(global_position + Vector2.UP * 12.0, tint)
