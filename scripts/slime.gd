extends CharacterBody2D

const CombatResolver = preload("res://scripts/combat/combat_resolver.gd")
const EquipmentGenerator = preload("res://scripts/equipment/equipment_generator.gd")
const HitFeedback = preload("res://scripts/combat/hit_feedback.gd")
const EnemySkillStatus = preload("res://scripts/skills/enemy_skill_status.gd")
const BaseShield = preload("res://scripts/combat/base_shield.gd")
const Enhancement = preload("res://scripts/equipment/enhancement.gd")
const Appraisal = preload("res://scripts/equipment/appraisal.gd")
const AtlasInstance = preload("res://scripts/dungeon/atlas_instance.gd")
const DropBonus = preload("res://scripts/equipment/drop_bonus.gd")
const Sfx = preload("res://scripts/core/sfx.gd")

const TIERS := {
	"green": {"level": 2, "hp": 38, "damage": 10, "speed": 66.0, "exp": 55, "gold": [4, 8],
		"drops": {"berry": 0.30, "hp_potion": 0.18, "novice_club": 0.08}},
	"orange": {"level": 6, "hp": 82, "damage": 18, "speed": 88.0, "exp": 135, "gold": [12, 20],
		"drops": {"slime_gel": 0.45, "hp_potion": 0.30, "slime_core": 0.25, "novice_dagger": 0.15, "core_shard": 0.30}},
	"purple": {"level": 9, "hp": 135, "damage": 25, "speed": 96.0, "exp": 260, "gold": [25, 40],
		"drops": {"slime_core": 1.0, "high_potion": 0.60, "hp_potion": 0.55, "core_shard": 0.60}},
}
const EXP_RADIUS := 320.0
## px/s² the knockback velocity slows by (take_damage and the shield shockwave).
const KNOCK_DECEL := 600.0
const EFFECT_RADIUS := 450.0

var kind: String = "green"
var hp: int = 36
var max_hp: int = 36
var move_speed: float = 66.0
var contact_dmg: int = 12
var aggro_range: float = 215.0

var world_ref: Node2D
var _sprite: Sprite2D
var _player_ref: Node2D
var _target: Node2D
var _last_attacker: WeakRef
var _attackers: Dictionary = {}
var _damaged_by_player_side := false
var _is_dead := false
var _wander_dir: Vector2 = Vector2.ZERO
var _wander_timer: float = 0.0
var _atk_cd: float = 0.0
## Top edge of the name, relative to the monster: damage numbers stack above it.
var nameplate_top := -36.0
var _knock_vel: Vector2 = Vector2.ZERO
var _hop_time: float = 0.0
var _health_bar: ProgressBar
var _health_timer: float = 0.0
var _base_combat_stats: Dictionary = {}

func setup(p_kind: String, pos: Vector2, p_world: Node2D) -> void:
	kind = p_kind if TIERS.has(p_kind) else "green"
	global_position = pos
	reset_physics_interpolation()
	world_ref = p_world
	var tier: Dictionary = TIERS[kind]
	max_hp = tier.hp
	hp = max_hp
	move_speed = tier.speed
	contact_dmg = tier.damage
	aggro_range = 215.0 if kind == "green" else 255.0
	_rebuild_base_combat_stats()

func _rebuild_base_combat_stats() -> void:
	var tier: Dictionary = TIERS[kind]
	var lv: int = int(tier.level)
	_base_combat_stats = {
		"level": lv,
		"max_hp": max_hp,
		"hp": hp,
		"attack": contact_dmg,
		"defense": 4 + lv * 2,
		"hit": 10 + lv * 4,
		"evasion": 6 + lv * 3,
		"crit_rate": 0.03,
		"crit_damage": 0.01,
		"crit_resist": 0.02,
		"lifesteal": 0.0,
		"fire_resist": 0.0,
		"ice_resist": 0.0,
		"lightning_resist": 0.0,
		"poison_resist": 0.0,
		"invincible": false,
	}

func _get_combat_config() -> Dictionary:
	var tree := get_tree()
	if tree != null and tree.root != null:
		var gc := tree.root.get_node_or_null("GameConfig")
		if gc != null and gc.has_method("get_section"):
			var sec: Variant = gc.call("get_section", "combat")
			if sec is Dictionary:
				return sec as Dictionary
	return {}

func get_combat_stats(player_level: int = -1) -> Dictionary:
	if _base_combat_stats.is_empty():
		_rebuild_base_combat_stats()
	var stats := _base_combat_stats.duplicate()
	stats["hp"] = hp
	stats["max_hp"] = max_hp
	var m_lv := int(stats.get("level", 1))
	if player_level > 0 and player_level != m_lv:
		return CombatResolver.apply_level_diff_to_monster(stats, m_lv, player_level, _get_combat_config())
	return stats

func _ready() -> void:
	add_to_group("enemies")
	# Seen from above there is no floor: grounded, a monster north of the player rode along on them (AUTO-007).
	motion_mode = MOTION_MODE_FLOATING
	wall_min_slide_angle = 0.0
	collision_layer = 4 # Enemy
	collision_mask = 1 | 2 | 4 | 32

	var col := CollisionShape2D.new()
	var circle := CircleShape2D.new()
	circle.radius = 10.5
	col.shape = circle
	add_child(col)

	_sprite = Sprite2D.new()
	_sprite.texture = PixelArt.get_tex("slime_" + kind)
	var base_scale := 2.35 if kind == "purple" else 2.0
	_sprite.scale = Vector2(base_scale, base_scale)
	add_child(_sprite)
	var title := Label.new()
	title.text = "Lv.%d%s" % [TIERS[kind].level, " 菁英" if kind == "purple" else ""]
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.mouse_filter = Control.MOUSE_FILTER_IGNORE
	title.add_theme_font_size_override("font_size", 11)
	title.add_theme_constant_override("outline_size", 3)
	title.set_position(Vector2(-35, nameplate_top))
	title.size.x = 70
	title.material = CanvasItemMaterial.new()
	(title.material as CanvasItemMaterial).light_mode = CanvasItemMaterial.LIGHT_MODE_UNSHADED
	add_child(title)
	_health_bar = ProgressBar.new()
	_health_bar.show_percentage = false
	_health_bar.position = Vector2(-14, -18)
	_health_bar.size = Vector2(28, 4)
	_health_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_health_bar.max_value = max_hp
	_health_bar.material = title.material
	var bar_style := StyleBoxFlat.new()
	bar_style.bg_color = Color("#e86b6b")
	_health_bar.add_theme_stylebox_override("fill", bar_style)
	_health_bar.hide()
	add_child(_health_bar)

	get_body_box() # measured once per picture, so the first hit does not hitch
	_player_ref = get_tree().get_first_node_in_group("player")
	_pick_wander()

func _pick_wander() -> void:
	var ang := randf() * TAU
	_wander_dir = Vector2(cos(ang), sin(ang)) if randf() < 0.7 else Vector2.ZERO
	_wander_timer = randf_range(1.0, 2.4)

## A shield shockwave is still carrying the monster. It does not walk meanwhile, otherwise chasing
## the player would eat a third of the push.
var _shocked := false

func _physics_process(delta: float) -> void:
	if _is_dead:
		return
	_health_timer = maxf(0.0, _health_timer - delta)
	_health_bar.visible = _health_timer > 0.0
	if _atk_cd > 0.0:
		_atk_cd -= delta
	_sprite.modulate = Color.WHITE

	if not is_instance_valid(_player_ref):
		_player_ref = get_tree().get_first_node_in_group("player")

	# Skill freeze: no movement and no attacks until it wears off.
	if EnemySkillStatus.is_frozen(self):
		_knock_vel = Vector2.ZERO
		velocity = Vector2.ZERO
		_sprite.modulate = Color(0.65, 0.88, 1.25, 1.0)
		return

	_target = _choose_target()
	var desired_vel := Vector2.ZERO
	if _target != null:
		var offset := _target.global_position - global_position
		desired_vel = offset.normalized() * move_speed
		if offset.length_squared() <= 28.0 * 28.0 and _atk_cd <= 0.0:
			_atk_cd = 0.9
			var push := offset.normalized() * 260.0
			if _target.has_method("take_combat_hit"):
				var target_lv := int(_target.get("level")) if "level" in _target else 1
				_target.take_combat_hit(get_combat_stats(target_lv), 1.0, push, self)
			else:
				_target.take_damage(contact_dmg, push, self)
	else:
		_wander_timer -= delta
		if _wander_timer <= 0.0:
			_pick_wander()
		desired_vel = _wander_dir * (move_speed * 0.55)

	# Skill root: can still attack whatever is in contact range, but cannot move.
	if EnemySkillStatus.is_rooted(self):
		desired_vel = Vector2.ZERO
		_knock_vel = Vector2.ZERO
	else:
		desired_vel *= EnemySkillStatus.get_speed_mult(self)
	if _carried_by_shockwave():
		desired_vel = Vector2.ZERO
	velocity = desired_vel + _knock_vel
	_knock_vel = _knock_vel.move_toward(Vector2.ZERO, KNOCK_DECEL * delta)
	if _in_safe_zone(global_position + velocity * delta):
		velocity = Vector2.ZERO
		_wander_timer = 0.0
	move_and_slide()

	var base_scale := 2.35 if kind == "purple" else 2.0
	if velocity.length() > 8.0:
		_hop_time += delta * 9.0
		var s := 1.0 + sin(_hop_time) * 0.12
		_sprite.scale = Vector2((2.0 - s) * base_scale, s * base_scale)
	else:
		_sprite.scale = Vector2(base_scale, base_scale)

func _choose_target() -> Node2D:
	var attacker: Node2D = _last_attacker.get_ref() if _last_attacker != null else null
	if _can_target(attacker):
		return attacker
	var nearest: Node2D = _player_ref if _can_target(_player_ref) else null
	var closest := global_position.distance_squared_to(nearest.global_position) if nearest != null else INF
	for bot in get_tree().get_nodes_in_group("bots"):
		if not _can_target(bot):
			continue
		var distance := global_position.distance_squared_to(bot.global_position)
		if distance < closest:
			nearest = bot
			closest = distance
	return nearest

func _can_target(actor: Node2D) -> bool:
	return _is_alive(actor) and global_position.distance_squared_to(actor.global_position) <= aggro_range * aggro_range \
		and not _in_safe_zone(actor.global_position)

func _in_safe_zone(pos: Vector2) -> bool:
	return is_instance_valid(world_ref) and world_ref.is_safe_cell(world_ref.world_to_tile(pos))

func _is_alive(actor: Node) -> bool:
	return is_instance_valid(actor) and actor.is_inside_tree() and not actor.is_queued_for_deletion() and actor.hp > 0

func _is_player_side(actor: Node) -> bool:
	return is_instance_valid(actor) and (actor == _player_ref or (actor.is_in_group("bots") and actor.in_party) or actor.is_in_group("player_summons"))

func is_targeting(actor: Node) -> bool:
	return is_instance_valid(actor) and _target == actor and not _is_dead

func is_engaged_with_player_side() -> bool:
	return _damaged_by_player_side or (is_instance_valid(_target) and _is_player_side(_target))

func take_damage(amount: int, knockback: Vector2, is_crit: bool = false, attacker: Node = null) -> void:
	if is_instance_valid(world_ref) and world_ref.has_method("allows_sky_hit") and not world_ref.allows_sky_hit(attacker, self):
		return
	if _is_dead or hp <= 0 or is_queued_for_deletion() or amount <= 0:
		return
	if is_instance_valid(attacker):
		_last_attacker = weakref(attacker)
		_attackers[attacker.get_instance_id()] = _last_attacker
		_damaged_by_player_side = _damaged_by_player_side or _is_player_side(attacker)
	hp = maxi(0, hp - amount)
	_health_timer = 2.5
	if is_instance_valid(_health_bar):
		_health_bar.value = hp
		_health_bar.show()
	HitFeedback.show_hit(self, _sprite, world_ref, amount, is_crit, _is_player_side(attacker) or _player_within(EFFECT_RADIUS), attacker)
	_knock_vel = knockback
	if hp <= 0:
		_die(attacker)

## SHIELD-001: a player-side base shield broke nearby. Pushes the monster `distance` px along `dir`
## through the same knockback velocity take_damage uses; no damage. Bosses override this.
func receive_shield_shockwave(dir: Vector2, distance: float) -> void:
	if _is_dead or hp <= 0 or is_queued_for_deletion():
		return
	_knock_vel = dir.normalized() * BaseShield.push_speed(distance, KNOCK_DECEL)
	_shocked = true

func _carried_by_shockwave() -> bool:
	_shocked = _shocked and _knock_vel != Vector2.ZERO
	return _shocked

## Drawn part of the standing picture around the monster's origin; places and sizes the hit spark.
func get_body_box() -> Rect2:
	return HitFeedback.sprite_box(_sprite, _sprite.scale.y, _sprite.position)

func _get_equipment_drop_chance() -> float:
	var fallback := 0.35 if kind == "purple" else 0.18
	var tree := get_tree()
	if tree != null and tree.root != null:
		var gc := tree.root.get_node_or_null("GameConfig")
		if gc != null and gc.has_method("get_section"):
			var sec: Variant = gc.call("get_section", "loot")
			if sec is Dictionary and (sec as Dictionary).has("equipment_drop_chance"):
				return clampf(float((sec as Dictionary)["equipment_drop_chance"]), 0.0, 1.0)
	return fallback

func _die(killer: Node) -> void:
	_is_dead = true
	Sfx.play_at("slime_death", global_position)
	var tier: Dictionary = TIERS[kind]
	if is_instance_valid(world_ref) and _damaged_by_player_side:
		world_ref.spawn_loot("slime_gel", randi_range(1, 2), global_position)
		world_ref.spawn_loot("gold_coin", DropBonus.gold(randi_range(tier.gold[0], tier.gold[1]), _player_ref), global_position)
		for item_id: String in tier.drops:
			if randf() < DropBonus.chance(float(tier.drops[item_id]), _player_ref) or tier.drops[item_id] == 1.0:
				world_ref.spawn_loot(item_id, 1, global_position)
		Enhancement.drop_stones_at(world_ref, global_position, DropBonus.item_mult(_player_ref)) # ENH-001
		Appraisal.drop_magnifier_at(world_ref, global_position, DropBonus.item_mult(_player_ref)) # AFX-002
		AtlasInstance.drop_atlas_at(world_ref, global_position, "normal", DropBonus.item_mult(_player_ref)) # DUN-001
		if randf() < DropBonus.chance(_get_equipment_drop_chance(), _player_ref):
			var drop_lv := maxi(1, int(_player_ref.get("level"))) if (is_instance_valid(_player_ref) and "level" in _player_ref) else int(tier.level)
			var rolled_eq := EquipmentGenerator.generate_random_equipment(drop_lv)
			if not rolled_eq.is_empty():
				world_ref.spawn_equipment_loot(rolled_eq, global_position)
	_award_exp(tier.exp, killer)
	queue_free()

func _player_within(radius: float) -> bool:
	return is_instance_valid(_player_ref) and global_position.distance_squared_to(_player_ref.global_position) <= radius * radius

func _add_exp_recipient(recipients: Dictionary, actor: Node) -> void:
	# Player summons earn EXP for their owner (counted once, never as an extra party member).
	if is_instance_valid(actor) and actor.has_method("get_summon_owner"):
		actor = actor.get_summon_owner()
	if _is_alive(actor) and global_position.distance_squared_to(actor.global_position) <= EXP_RADIUS * EXP_RADIUS:
		recipients[actor.get_instance_id()] = actor

func _award_exp(base_exp: int, killer: Node) -> void:
	var recipients := {}
	for ref: WeakRef in _attackers.values():
		_add_exp_recipient(recipients, ref.get_ref())
	if _damaged_by_player_side:
		_add_exp_recipient(recipients, _player_ref)
		for bot in get_tree().get_nodes_in_group("bots"):
			if bot.in_party:
				_add_exp_recipient(recipients, bot)
	var count := recipients.size()
	if count == 0:
		return
	var party_count := 0
	if _damaged_by_player_side:
		for actor: Node in recipients.values():
			if _is_player_side(actor):
				party_count += 1
	var pool := roundi(base_exp * (1.0 + 0.30 * maxi(0, party_count - 1)))
	@warning_ignore("integer_division")
	var share: int = pool / count
	var receivers: Array = recipients.values()
	var remainder_receiver: Node = killer if is_instance_valid(killer) and killer in receivers else _player_ref
	if remainder_receiver not in receivers:
		remainder_receiver = receivers[0]
	var player_exp := 0
	for actor: Node in receivers:
		var amount := share + (pool % count if actor == remainder_receiver else 0)
		actor.gain_exp(amount)
		if actor == _player_ref:
			player_exp = amount
	if is_instance_valid(world_ref) and (player_exp > 0 or _player_within(EFFECT_RADIUS)):
		world_ref.spawn_floating_text(global_position + HitFeedback.EXP_OFFSET, "+%d EXP" % (player_exp if player_exp > 0 else share), Color("#84efd1"), 16, true)
