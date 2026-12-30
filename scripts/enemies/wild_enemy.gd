extends "res://scripts/slime.gd"

## Any monster from enemies_config.json. Targeting, taking damage, knockback and EXP sharing come
## from slime.gd; this adds data-driven stats, rarity, sprite sheets and attacks with a wind-up.
## A hit only lands if the target is still in reach when the wind-up ends, so stepping away or
## knocking the monster back avoids it.

const SmoothPixels = preload("res://scripts/core/smooth_pixels.gd")
const EnemyDataScript = preload("res://scripts/enemies/enemy_data.gd")
const EnemyProjectile = preload("res://scripts/enemies/enemy_projectile.gd")
const EnemyRocket = preload("res://scripts/enemies/enemy_rocket.gd")

const FEET_Y := 7.0
const REACH_SLACK := 1.3
const MOVE_FPS := 8.0
const IDLE_FPS := 3.0
const HIT_POSE_SEC := 0.2
const PixelCamera = preload("res://scripts/core/pixel_camera.gd")

var monster_id := ""
var monster_name := ""
var level := 1
var rarity := "normal"
var definition: Dictionary = {}

var _clip: Dictionary = {}
var _title_font_px := 10.0
var _scale := 1.0
var _facing_x := 1.0
var _feet := FEET_Y
var _anim_time := 0.0
## Walk time at the monster's own speed: slower steps when it strolls, so its feet do not slide.
var _walk_time := 0.0
var _attack_time := -1.0
var _attack_landed := false
var _attack_dir := Vector2.RIGHT
var _interval := 1.0
var _windup := 0.3
var _recover := 0.3
var _reach := 40.0
var _hit_pose := 0.0

func setup_wild(id: String, p_level: int, p_rarity: String, pos: Vector2, p_world: Node2D) -> void:
	monster_id = id
	kind = id
	level = maxi(1, p_level)
	rarity = p_rarity
	definition = EnemyDataScript.definition(id)
	_clip = EnemyDataScript.clip(id)
	world_ref = p_world
	position = pos
	var rarity_scale := float(EnemyDataScript.rarity(rarity).get("scale", 1.0))
	_scale = EnemyDataScript.sprite_scale() * rarity_scale
	monster_name = str(definition.get("name", id))
	move_speed = float(definition.get("speed", 80.0))
	_interval = float(definition.get("attack_interval", 1.2))
	_windup = float(definition.get("windup_sec", 0.35))
	_recover = float(definition.get("recover_sec", 0.3))
	_reach = float(definition.get("attack_range", 40.0))
	if not is_ranged():
		_reach *= rarity_scale
	aggro_range = EnemyDataScript.rt_float("monster_aggro_px", 255.0)
	max_hp = EnemyDataScript.compute_hp(id, level, rarity)
	hp = max_hp
	contact_dmg = EnemyDataScript.compute_stat(id, "attack", level, rarity)
	_rebuild_base_combat_stats()

func is_ranged() -> bool:
	return str(definition.get("behavior", "melee")) == "ranged"

func _rebuild_base_combat_stats() -> void:
	_base_combat_stats = {
		"level": level, "max_hp": max_hp, "hp": hp, "attack": contact_dmg,
		"defense": EnemyDataScript.compute_stat(monster_id, "defense", level, rarity),
		"hit": EnemyDataScript.compute_stat(monster_id, "hit", level, rarity),
		"evasion": EnemyDataScript.compute_stat(monster_id, "evasion", level, rarity),
		"crit_rate": 0.05, "crit_damage": 0.05, "crit_resist": 0.03, "lifesteal": 0.0,
		"fire_resist": 0.0, "ice_resist": 0.0, "lightning_resist": 0.0, "poison_resist": 0.0,
		"invincible": false,
	}

func _ready() -> void:
	add_to_group("enemies")
	# Seen from above there is no floor: grounded, a monster north of the player rode along on them (AUTO-007).
	motion_mode = MOTION_MODE_FLOATING
	wall_min_slide_angle = 0.0
	collision_layer = 4
	collision_mask = 1 | 2 | 4 | 32
	var col := CollisionShape2D.new()
	var circle := CircleShape2D.new()
	circle.radius = float(definition.get("body_radius", 10.5))
	col.shape = circle
	add_child(col)
	_feet = maxf(FEET_Y, circle.radius * 0.6)

	var shadow := Sprite2D.new()
	shadow.texture = PixelArt.get_shadow_texture()
	shadow.position = Vector2(0, _feet)
	shadow.scale = Vector2.ONE * (circle.radius / 10.5) * (_scale / EnemyDataScript.sprite_scale())
	shadow.z_index = -1
	add_child(shadow)

	_sprite = Sprite2D.new()
	SmoothPixels.apply(_sprite)
	_sprite.texture = EnemyDataScript.sheet(monster_id)
	if is_instance_valid(world_ref) and world_ref.has_method("cache_recent_texture"):
		world_ref.cache_recent_texture(_sprite.texture)
	_sprite.hframes = int(_clip["cols"])
	_sprite.vframes = int(_clip["rows"])
	_sprite.centered = false
	_sprite.offset = -Vector2(float(_clip["feet"][0]), float(_clip["feet"][1]))
	add_child(_sprite)

	var head_y := _feet - float(_clip["height"]) * _scale / EnemyDataScript.sprite_scale()
	_build_labels(head_y)
	get_body_box() # measured once per picture, so the first hit does not hitch
	_player_ref = get_tree().get_first_node_in_group("player")
	_pick_wander()
	_animate(0.0)

func _build_labels(head_y: float) -> void:
	var unshaded := CanvasItemMaterial.new()
	unshaded.light_mode = CanvasItemMaterial.LIGHT_MODE_UNSHADED
	var title := Label.new()
	title.name = "Title"
	title.text = "Lv.%d %s" % [level, monster_name]
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.mouse_filter = Control.MOUSE_FILTER_IGNORE
	title.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	title.add_theme_constant_override("outline_size", 7)
	title.add_theme_color_override("font_outline_color", Color("#0f172a"))
	title.add_theme_color_override("font_color", Color(str(EnemyDataScript.rarity(rarity).get("color", "#F2F2F2"))))
	title.material = unshaded
	add_child(title)
	_place_title(title, 10.0, head_y - 22.0)
	_health_bar = ProgressBar.new()
	_health_bar.show_percentage = false
	_health_bar.position = Vector2(-16, head_y - 6)
	_health_bar.size = Vector2(32, 4)
	_health_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_health_bar.max_value = max_hp
	_health_bar.value = hp
	_health_bar.material = unshaded
	var fill := StyleBoxFlat.new()
	fill.bg_color = Color("#e86b6b")
	_health_bar.add_theme_stylebox_override("fill", fill)
	_health_bar.hide()
	add_child(_health_bar)

## Names are drawn at the camera zoom and scaled back, so small Chinese text stays sharp.
func _place_title(title: Label, font_px: float, top_y: float) -> void:
	_title_font_px = font_px
	title.position = Vector2(-110, top_y)
	nameplate_top = top_y
	add_to_group(PixelCamera.ZOOM_GROUP)
	apply_pixel_zoom(PixelCamera.zoom_for(self))

## Redraws the name at a new camera zoom (window resized or full screen toggled).
func apply_pixel_zoom(label_zoom: float) -> void:
	var title := get_node_or_null("Title") as Label
	if title == null:
		return
	title.add_theme_font_size_override("font_size", roundi(_title_font_px * label_zoom))
	title.scale = Vector2.ONE / label_zoom
	title.size.x = 220.0 * label_zoom

func get_body_box() -> Rect2:
	return HitFeedback.sprite_box(_sprite, _scale, Vector2(0, _feet))

func _physics_process(delta: float) -> void:
	if _is_dead:
		return
	_health_timer = maxf(0.0, _health_timer - delta)
	_health_bar.visible = _health_timer > 0.0
	_atk_cd = maxf(0.0, _atk_cd - delta)
	_hit_pose = maxf(0.0, _hit_pose - delta)
	if not is_instance_valid(_player_ref):
		_player_ref = get_tree().get_first_node_in_group("player")
	if EnemySkillStatus.is_frozen(self):
		_cancel_actions()
		_knock_vel = Vector2.ZERO
		velocity = Vector2.ZERO
		_sprite.modulate = Color(0.65, 0.88, 1.25, 1.0)
		return
	_target = _choose_target()
	var desired := _think(delta)
	if EnemySkillStatus.is_rooted(self):
		desired = Vector2.ZERO
		_knock_vel = Vector2.ZERO
	else:
		desired *= EnemySkillStatus.get_speed_mult(self)
	if _carried_by_shockwave():
		desired = Vector2.ZERO
	velocity = desired + _knock_vel
	_knock_vel = _knock_vel.move_toward(Vector2.ZERO, KNOCK_DECEL * delta)
	if _in_safe_zone(global_position + velocity * delta):
		velocity = Vector2.ZERO
		_wander_timer = 0.0
	move_and_slide()
	if absf(desired.x) > 1.0:
		_facing_x = signf(desired.x)
	_sprite.modulate = _body_tint()
	_animate(delta)

func _body_tint() -> Color:
	return Color.WHITE

## Returns the wanted velocity for this step and runs attacks.
func _think(delta: float) -> Vector2:
	if _attack_time >= 0.0:
		_tick_attack(delta)
		return Vector2.ZERO
	if _target == null:
		_wander_timer -= delta
		if _wander_timer <= 0.0:
			_pick_wander()
		return _wander_dir * move_speed * 0.5
	var offset := _target.global_position - global_position
	var dist := offset.length()
	var can_hit := dist <= _reach and (not is_ranged() or _has_clear_shot(_target.global_position))
	if can_hit and _atk_cd <= 0.0:
		_start_attack(offset)
		return Vector2.ZERO
	if is_ranged() and can_hit:
		if dist < _reach * 0.4:
			return -offset.normalized() * move_speed
		if absf(offset.x) > 1.0:
			_facing_x = signf(offset.x)
		return Vector2.ZERO
	if not is_ranged() and dist <= _reach * 0.7:
		return Vector2.ZERO
	return offset / maxf(1.0, dist) * move_speed

func _has_clear_shot(to: Vector2) -> bool:
	var query := PhysicsRayQueryParameters2D.create(global_position, to, EnemyProjectile.WALL_MASK)
	return get_world_2d().direct_space_state.intersect_ray(query).is_empty()

func _start_attack(offset: Vector2) -> void:
	_attack_time = 0.0
	_attack_landed = false
	_attack_dir = offset.normalized() if offset.length() > 0.1 else Vector2(_facing_x, 0)
	if absf(_attack_dir.x) > 0.05:
		_facing_x = signf(_attack_dir.x)
	_atk_cd = _interval

func _tick_attack(delta: float) -> void:
	_attack_time += delta
	if not _attack_landed and _attack_time >= _windup:
		_attack_landed = true
		_land_attack()
	if _attack_time >= _windup + _recover:
		_attack_time = -1.0

func _land_attack() -> void:
	if not is_instance_valid(_target):
		return
	var offset := _target.global_position - global_position
	if is_ranged():
		_shoot(offset)
	elif offset.length() <= _reach * REACH_SLACK:
		strike(_target, 1.0, offset.normalized() * 260.0)

func _shoot(offset: Vector2) -> void:
	var spec: Dictionary = definition.get("projectile", {})
	var aim := offset.normalized() if offset.length() > 0.1 else _attack_dir
	if absf(aim.x) > 0.05:
		_facing_x = signf(aim.x)
	var muzzle := muzzle_offset("attack" if _has_anim("attack") else "idle")
	if str(spec.get("type", "")) == "rocket":
		var rocket := EnemyRocket.new()
		rocket.setup(self, global_position, global_position + offset, spec, world_ref, muzzle)
		world_ref.projectile_container.add_child(rocket)
		return
	var shot := EnemyProjectile.new()
	shot.setup(self, global_position, aim, spec, _reach * 1.4, world_ref, muzzle)
	world_ref.projectile_container.add_child(shot)

## Where a shot leaves the picture, relative to the monster: follows its facing and size.
## The points come from enemy_clips.json ("muzzle"); without one, shots start at the body.
func muzzle_offset(anim: String) -> Vector2:
	var point: Array = ((_clip["anims"] as Dictionary).get(anim, {}) as Dictionary).get("muzzle", [])
	if point.is_empty():
		return Vector2.ZERO
	return Vector2(float(point[0]) * _facing_x, float(point[1])) * _scale + Vector2(0, _feet)

func _cancel_actions() -> void:
	_attack_time = -1.0

## Deals one hit to a player-side actor (player, AI adventurer or summon).
func strike(actor: Node2D, mult: float, push: Vector2) -> void:
	if not _is_alive(actor):
		return
	if actor.has_method("take_combat_hit"):
		actor.take_combat_hit(get_combat_stats(int(actor.get("level")) if "level" in actor else 1), mult, push, self)
	else:
		actor.take_damage(maxi(1, roundi(contact_dmg * mult)), push, self)

func hostile_actors() -> Array[Node2D]:
	var out: Array[Node2D] = []
	for group: String in ["player", "bots", "player_summons"]:
		for actor: Node in get_tree().get_nodes_in_group(group):
			if actor is Node2D and _is_alive(actor) and not _in_safe_zone((actor as Node2D).global_position):
				out.append(actor)
	return out

func take_damage(amount: int, knockback: Vector2, is_crit: bool = false, attacker: Node = null) -> void:
	_hit_pose = _hit_pose_sec()
	super.take_damage(amount, knockback, is_crit, attacker)

# --- Drawing -------------------------------------------------------------------------------------

func _set_frame(anim: String, index: int) -> void:
	var a: Dictionary = (_clip["anims"] as Dictionary).get(anim, _clip["anims"]["idle"])
	_sprite.frame = int(a["row"]) * int(_clip["cols"]) + index % int(a["frames"])

## Milliseconds of each frame when the art came with its own timing, otherwise empty.
func _frame_ms(anim: String) -> Array:
	return ((_clip["anims"] as Dictionary).get(anim, {}) as Dictionary).get("ms", [])

static func _total_sec(ms: Array) -> float:
	var total := 0.0
	for v: float in ms:
		total += v
	return total / 1000.0

## The frame shown after `sec`; the last one stays.
static func _timed_index(ms: Array, sec: float) -> int:
	var left := sec * 1000.0
	var index := 0
	while index < ms.size() - 1 and left >= float(ms[index]):
		left -= float(ms[index])
		index += 1
	return index

## Share of the wind-up that shows its first frame.
static func _first_share(ms: Array, fallback: float) -> float:
	return fallback if ms.is_empty() else float(ms[0]) / (float(ms[0]) + float(ms[1]))

func _hit_pose_sec() -> float:
	var ms := _frame_ms("hit")
	return HIT_POSE_SEC if ms.is_empty() else _total_sec(ms)

## Looping animations: the clip's own frame times ("ms") or speed ("fps"), or else the default speed.
func _set_loop_frame(anim: String, default_fps: float) -> void:
	var ms := _frame_ms(anim)
	if ms.is_empty():
		_set_frame(anim, int(_anim_time * float((_clip["anims"][anim] as Dictionary).get("fps", default_fps))))
	else:
		_set_frame(anim, _timed_index(ms, fmod(_walk_time if anim == "move" else _anim_time, _total_sec(ms))))

func _has_anim(anim: String) -> bool:
	return (_clip["anims"] as Dictionary).has(anim)

## The strike pose is the third of four frames; it starts exactly when the hit lands.
func _attack_frame() -> int:
	var ms := _frame_ms("attack")
	if _attack_time < _windup:
		return 0 if _attack_time < _windup * _first_share(ms, 0.5) else 1
	var strike := _recover * 0.6 if ms.is_empty() else float(ms[2]) / 1000.0
	return 2 if _attack_time < _windup + strike else 3

func _animate(delta: float) -> void:
	var moving := velocity.length() > 8.0 and _knock_vel.length() < 40.0
	_anim_time += delta
	# A 1.4x monster also takes 1.4x longer steps.
	_walk_time += delta * velocity.length() * EnemyDataScript.sprite_scale() / maxf(1.0, move_speed * _scale)
	var lift := 0.0
	var lunge := Vector2.ZERO
	var squash := 1.0
	if _has_anim("attack"):
		if _attack_time >= 0.0:
			_set_frame("attack", _attack_frame())
		elif _hit_pose > 0.0:
			var ms := _frame_ms("hit")
			_set_frame("hit", int((1.0 - _hit_pose / HIT_POSE_SEC) * 3.0) if ms.is_empty() else _timed_index(ms, _hit_pose_sec() - _hit_pose))
		elif moving:
			_set_loop_frame("move", MOVE_FPS)
		else:
			_set_loop_frame("idle", IDLE_FPS)
	else:
		# No attack frames: pull back, then lunge. Without a walk either: hop, waddle or float.
		var walks := _has_anim("move")
		if walks and moving and _attack_time < 0.0:
			_set_loop_frame("move", MOVE_FPS)
		else:
			_set_frame("idle", 0)
		if _attack_time >= 0.0:
			if _attack_time < _windup:
				var p := _attack_time / _windup
				lunge = -_attack_dir * 5.0 * p
				squash = 1.0 - 0.08 * p
			else:
				var q := clampf((_attack_time - _windup) / maxf(0.01, _recover), 0.0, 1.0)
				lunge = _attack_dir * (4.0 if is_ranged() else 13.0) * (1.0 - q)
				squash = 1.0 + 0.06 * (1.0 - q)
		match "frames" if walks else str(definition.get("motion", "walk")):
			"frames":
				pass
			"float":
				lift = 9.0 + sin(_anim_time * 3.2) * 3.5
			"hop":
				lift = absf(sin(_anim_time * 8.0)) * 5.0 if moving else 0.0
			_:
				lift = absf(sin(_anim_time * 7.0)) * 2.0 if moving else 0.0
		_sprite.rotation = sin(_anim_time * 7.0) * 0.05 if moving and not walks and _attack_time < 0.0 else 0.0
		if not moving and _attack_time < 0.0:
			squash = 1.0 + sin(_anim_time * 3.0) * 0.015
	_sprite.scale = Vector2(_facing_x * _scale * (2.0 - squash), _scale * squash)
	_sprite.position = Vector2(0, _feet - lift) + lunge

# --- Death ---------------------------------------------------------------------------------------

func _death_sound() -> String:
	return "enemy_death"

func _die(killer: Node) -> void:
	_is_dead = true
	Sfx.play_at(_death_sound(), global_position)
	if definition.has("death_voice"): # people cry out, animals and things do not
		Sfx.play_at(str(definition["death_voice"]), global_position)
	if is_instance_valid(world_ref) and _damaged_by_player_side:
		_drop_loot()
	_award_exp(_exp_reward(), killer)
	_leave_corpse()
	queue_free()

func _stat_mult() -> float:
	return float(EnemyDataScript.rarity(rarity).get("stat_mult", 1.0))

func _exp_reward() -> int:
	return maxi(1, roundi(EnemyDataScript.rt_float("monster_exp_per_level", 28.0) * level * _stat_mult()))

func _roll_gold(key: String) -> int:
	var per_level: Array = EnemyDataScript.runtime().get(key, [2.6, 4.2])
	return maxi(1, roundi(randf_range(float(per_level[0]), float(per_level[1])) * level * _stat_mult()))

func _get_equipment_drop_chance() -> float:
	var chances: Dictionary = EnemyDataScript.runtime().get("equipment_drop_chance", {})
	return clampf(float(chances.get(rarity, 0.18)), 0.0, 1.0)

func _drop_loot() -> void:
	world_ref.spawn_loot("gold_coin", DropBonus.gold(_roll_gold("monster_gold_per_level"), _player_ref), global_position)
	var drops: Dictionary = EnemyDataScript.runtime().get("monster_drops", {})
	for item_id: String in drops:
		if randf() < DropBonus.chance(float(drops[item_id]), _player_ref):
			world_ref.spawn_loot(item_id, 1, global_position + _spread(14.0))
	Enhancement.drop_stones_at(world_ref, global_position, DropBonus.item_mult(_player_ref)) # ENH-001
	Appraisal.drop_magnifier_at(world_ref, global_position, DropBonus.item_mult(_player_ref)) # AFX-002
	AtlasInstance.drop_atlas_at(world_ref, global_position, rarity, DropBonus.item_mult(_player_ref)) # DUN-001
	if randf() < DropBonus.chance(_get_equipment_drop_chance(), _player_ref):
		_drop_equipment()

func _drop_equipment() -> void:
	var rolled := EquipmentGenerator.generate_random_equipment(level)
	if not rolled.is_empty():
		world_ref.spawn_equipment_loot(rolled, global_position + _spread(20.0))

func _spread(px: float) -> Vector2:
	return Vector2(randf_range(-px, px), randf_range(-px, px) * 0.75)

## The body stays for a moment as a plain picture: it is not an enemy any more, so it cannot be
## targeted, block the way or count as a living monster.
func _leave_corpse() -> void:
	if not is_instance_valid(world_ref) or not is_instance_valid(world_ref.props_container):
		return
	var feet := Vector2(global_position.x, global_position.y + _feet)
	var first := _sprite.frame
	var frames := 0
	if _has_anim("die"):
		first = int(_clip["anims"]["die"]["row"]) * int(_clip["cols"])
		frames = int(_clip["anims"]["die"]["frames"]) - 1
	var corpse := _sprite
	remove_child(corpse)
	corpse.add_to_group("enemy_corpses")
	corpse.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	corpse.modulate = Color.WHITE
	corpse.frame = first
	corpse.scale = Vector2(_facing_x * _scale, _scale)
	world_ref.props_container.add_child(corpse)
	corpse.global_position = feet
	var tween := corpse.create_tween()
	if frames > 0:
		var ms := _frame_ms("die")
		if ms.is_empty():
			tween.tween_property(corpse, "frame", first + frames, 0.45)
		else:
			for i in range(frames):
				tween.tween_interval(float(ms[i]) / 1000.0)
				tween.tween_callback(corpse.set_frame.bind(first + i + 1))
		tween.tween_interval(EnemyDataScript.rt_float("corpse_hold_sec", 0.9))
	else:
		tween.tween_property(corpse, "rotation", _facing_x * -1.35, 0.3).set_ease(Tween.EASE_IN)
		tween.tween_interval(0.25)
	tween.tween_property(corpse, "modulate:a", 0.0, EnemyDataScript.rt_float("corpse_fade_sec", 0.5))
	tween.tween_callback(corpse.queue_free)
