extends CharacterBody2D

const SlimeScript = preload("res://scripts/slime.gd")
const CombatResolver = preload("res://scripts/combat/combat_resolver.gd")
const HitFeedback = preload("res://scripts/combat/hit_feedback.gd")
const EnemySkillStatus = preload("res://scripts/skills/enemy_skill_status.gd")
## px/s² the knockback velocity slows by.
const KNOCK_DECEL := 650.0
const BaseShield = preload("res://scripts/combat/base_shield.gd")
const Enhancement = preload("res://scripts/equipment/enhancement.gd")
const Appraisal = preload("res://scripts/equipment/appraisal.gd")
const BossRewards = preload("res://scripts/enemies/boss_rewards.gd")
const BossFight = preload("res://scripts/enemies/boss_fight.gd")
const DropBonus = preload("res://scripts/equipment/drop_bonus.gd")
const Sfx = preload("res://scripts/core/sfx.gd")

signal boss_hp_changed(boss_name: String, cur_hp: int, mx_hp: int, enraged: bool)
signal boss_defeated(boss_name: String)

const BOSS_CONFIGS := {
	"dungeon_king": {
		"name": "深淵史萊姆王",
		"level": 12,
		"hp": 680,
		"damage": 26,
		"speed": 76.0,
		"enrage_speed": 100.0,
		"exp": 650,
		"gold": [80, 120],
		"tex": "slime_king_dungeon",
		"minion_kind": "orange",
		"aura_color": Color("#f59e0b"),
		"drops": {
			"core_shard": 1,
			"slime_core": 2,
			"high_potion": 2,
			"copper_sword": 1,
			"slime_gel": 4,
		},
	},
	"sky_king": {
		"name": "風晶史萊姆王",
		"level": 15,
		"hp": 920,
		"damage": 32,
		"speed": 84.0,
		"enrage_speed": 110.0,
		"exp": 900,
		"gold": [110, 160],
		"tex": "slime_king_sky",
		"minion_kind": "purple",
		"aura_color": Color("#38bdf8"),
		"drops": {
			"core_shard": 1,
			"slime_core": 3,
			"high_potion": 2,
			"iron_sword": 1,
			"slime_gel": 5,
		},
	},
}

const EXP_RADIUS := 360.0
const EFFECT_RADIUS := 520.0
const AGGRO_RANGE := 340.0
const TELEGRAPH_DURATION := 0.65
const CHARGE_DURATION := 0.42

var boss_id: String = "dungeon_king"
var boss_name: String = "深淵史萊姆王"
var boss_level: int = 12
var hp: int = 680
var max_hp: int = 680
var move_speed: float = 76.0
var enrage_speed: float = 100.0
var contact_dmg: int = 26
var is_enraged: bool = false
var has_summoned_minions: bool = false

var world_ref: Node2D
var _sprite: Sprite2D
var _shadow: Sprite2D
var _title_lbl: Label
var _player_ref: Node2D
var _target: Node2D
var _last_attacker: WeakRef
var _attackers: Dictionary = {}
var _damaged_by_player_side: bool = false
var _is_dead: bool = false
var _atk_cd: float = 0.0
## Top edge of the name, relative to the boss: damage numbers stack above it.
var nameplate_top := -58.0
var _knock_vel: Vector2 = Vector2.ZERO
var _hop_time: float = 0.0
var _charge_cd: float = 3.5
var _telegraph_timer: float = 0.0
var _charge_timer: float = 0.0
var _charge_dir: Vector2 = Vector2.DOWN
var _base_combat_stats: Dictionary = {}
var _side_mult := 1.0
var _side_check := 0.0

func setup(p_boss_id: String, pos: Vector2, p_world: Node2D) -> void:
	boss_id = p_boss_id if BOSS_CONFIGS.has(p_boss_id) else "dungeon_king"
	global_position = pos
	reset_physics_interpolation()
	world_ref = p_world
	var cfg := _config()
	boss_name = str(cfg["name"])
	boss_level = int(cfg["level"])
	max_hp = int(cfg["hp"])
	hp = max_hp
	move_speed = float(cfg["speed"])
	enrage_speed = float(cfg["enrage_speed"])
	contact_dmg = int(cfg["damage"])
	_rebuild_base_combat_stats()

## BOSS_CONFIGS with the tuned values of enemies_config.json `slime_kings` on top.
func _config() -> Dictionary:
	var cfg: Dictionary = BOSS_CONFIGS[boss_id].duplicate()
	cfg.merge(BossRewards.slime_king(boss_id), true)
	return cfg

## Same rule as the wild bosses: the HP follows the job and the party, the share that is left stays the same.
func _match_side(mult: float) -> void:
	if is_equal_approx(mult, _side_mult):
		return
	var full := maxi(1, roundi(max_hp * mult / _side_mult))
	_side_mult = mult
	hp = clampi(roundi(float(hp) / max_hp * full), 1, full)
	max_hp = full
	boss_hp_changed.emit(boss_name, hp, max_hp, is_enraged)

func _rebuild_base_combat_stats() -> void:
	_base_combat_stats = {
		"level": boss_level,
		"max_hp": max_hp,
		"hp": hp,
		"attack": contact_dmg,
		"defense": 8 + boss_level * 3,
		"hit": 15 + boss_level * 5,
		"evasion": 10 + boss_level * 3,
		"crit_rate": 0.05,
		"crit_damage": 0.10,
		"crit_resist": 0.05,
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
	var m_lv := int(stats.get("level", boss_level))
	if player_level > 0 and player_level != m_lv:
		return CombatResolver.apply_level_diff_to_monster(stats, m_lv, player_level, _get_combat_config())
	return stats

func _ready() -> void:
	add_to_group("enemies")
	add_to_group("bosses")
	# Seen from above there is no floor: grounded, a monster north of the player rode along on them (AUTO-007).
	motion_mode = MOTION_MODE_FLOATING
	wall_min_slide_angle = 0.0
	collision_layer = 4 # Enemy
	collision_mask = 1 | 2 | 4 | 32

	var col := CollisionShape2D.new()
	var circle := CircleShape2D.new()
	circle.radius = 20.0
	col.shape = circle
	add_child(col)

	_shadow = Sprite2D.new()
	_shadow.texture = PixelArt.get_shadow_texture()
	_shadow.position = Vector2(0, 16)
	_shadow.scale = Vector2(2.1, 2.0)
	_shadow.z_index = -1
	add_child(_shadow)

	var cfg: Dictionary = BOSS_CONFIGS[boss_id]
	_sprite = Sprite2D.new()
	_sprite.texture = PixelArt.get_tex(str(cfg["tex"]))
	_sprite.position = Vector2(0, -8)
	_sprite.scale = Vector2(2.0, 2.0)
	add_child(_sprite)

	var unshaded := CanvasItemMaterial.new()
	unshaded.light_mode = CanvasItemMaterial.LIGHT_MODE_UNSHADED
	_title_lbl = Label.new()
	_title_lbl.text = "BOSS Lv.%d %s" % [boss_level, boss_name]
	_title_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_title_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_title_lbl.add_theme_font_size_override("font_size", 13)
	_title_lbl.add_theme_color_override("font_color", Color("#fde047"))
	_title_lbl.add_theme_color_override("font_outline_color", Color("#0f172a"))
	_title_lbl.add_theme_constant_override("outline_size", 4)
	_title_lbl.position = Vector2(-90, nameplate_top)
	_title_lbl.size.x = 180.0
	_title_lbl.material = unshaded
	_title_lbl.z_index = 6
	add_child(_title_lbl)

	var aura := PointLight2D.new()
	aura.texture = PixelArt.get_light_texture()
	aura.color = cfg["aura_color"]
	aura.energy = 0.45
	aura.texture_scale = 2.5
	add_child(aura)

	get_body_box() # measured once per picture, so the first hit does not hitch
	_player_ref = get_tree().get_first_node_in_group("player")
	boss_hp_changed.emit(boss_name, hp, max_hp, is_enraged)

func _physics_process(delta: float) -> void:
	if _is_dead:
		return
	_side_check -= delta
	if _side_check <= 0.0:
		_side_check = 0.5
		_match_side(BossFight.side_mult(get_tree(), boss_level))
	if _atk_cd > 0.0:
		_atk_cd -= delta
	if _charge_cd > 0.0:
		_charge_cd -= delta

	if not is_instance_valid(_player_ref):
		_player_ref = get_tree().get_first_node_in_group("player")

	# Skill freeze (already shortened for bosses when applied): cancels the charge attack too.
	if EnemySkillStatus.is_frozen(self):
		_telegraph_timer = 0.0
		_charge_timer = 0.0
		_knock_vel = Vector2.ZERO
		velocity = Vector2.ZERO
		_sprite.modulate = Color(0.65, 0.88, 1.25, 1.0)
		return

	_target = _choose_target()
	var cur_speed := enrage_speed if is_enraged else move_speed
	var desired_vel := Vector2.ZERO

	if _telegraph_timer > 0.0:
		_telegraph_timer -= delta
		if is_instance_valid(_target):
			var aim := _target.global_position - global_position
			if aim.length() > 2.0:
				_charge_dir = aim.normalized()
		if _telegraph_timer <= 0.0:
			_charge_timer = CHARGE_DURATION
	elif _charge_timer > 0.0:
		_charge_timer -= delta
		desired_vel = _charge_dir * (cur_speed * 2.75)
		if is_instance_valid(_target):
			var offset := _target.global_position - global_position
			if offset.length_squared() <= 40.0 * 40.0 and _atk_cd <= 0.0:
				_atk_cd = 0.75
				if _target.has_method("take_combat_hit"):
					var target_lv := int(_target.get("level")) if "level" in _target else 1
					_target.take_combat_hit(get_combat_stats(target_lv), 1.25, _charge_dir * 340.0, self)
				else:
					var dmg := int(round(float(contact_dmg) * 1.25))
					_target.take_damage(dmg, _charge_dir * 340.0, self)
	elif _target != null:
		var offset := _target.global_position - global_position
		var dist := offset.length()
		if dist > 4.0:
			desired_vel = (offset / dist) * cur_speed
		if dist <= 38.0 and _atk_cd <= 0.0:
			_atk_cd = 0.95 if not is_enraged else 0.75
			var push := (offset / maxf(1.0, dist)) * 300.0
			if _target.has_method("take_combat_hit"):
				var target_lv := int(_target.get("level")) if "level" in _target else 1
				_target.take_combat_hit(get_combat_stats(target_lv), 1.0, push, self)
			else:
				_target.take_damage(contact_dmg, push, self)
		elif _charge_cd <= 0.0 and dist >= 75.0 and dist <= 280.0:
			_charge_cd = 4.0 if is_enraged else 5.2
			_telegraph_timer = TELEGRAPH_DURATION
			_charge_dir = (offset / maxf(1.0, dist))
			if is_instance_valid(world_ref) and _player_within(EFFECT_RADIUS):
				world_ref.spawn_floating_text(global_position + Vector2(0, -44), "蓄力衝撞！", Color("#fb923c"), 16)

	if EnemySkillStatus.is_rooted(self):
		desired_vel = Vector2.ZERO
		_knock_vel = Vector2.ZERO
		_charge_timer = 0.0
	else:
		desired_vel *= EnemySkillStatus.get_speed_mult(self)
	velocity = desired_vel + _knock_vel
	_knock_vel = _knock_vel.move_toward(Vector2.ZERO, KNOCK_DECEL * delta)
	if _in_safe_zone(global_position + velocity * delta):
		velocity = Vector2.ZERO
		_charge_timer = 0.0
	move_and_slide()

	# Visual state modulation & hop squash-and-stretch
	if _telegraph_timer > 0.0:
		var pulse := 1.0 + 0.5 * absf(sin(Time.get_ticks_msec() * 0.025))
		_sprite.modulate = Color(1.6 * pulse, 0.85, 0.45, 1.0)
	elif is_enraged:
		_sprite.modulate = Color(1.22, 0.86, 0.86, 1.0)
	else:
		_sprite.modulate = Color.WHITE

	var base_scale := 2.15 if is_enraged else 2.0
	if _telegraph_timer > 0.0:
		_sprite.scale = Vector2(base_scale * 1.18, base_scale * 0.84)
	elif velocity.length() > 10.0:
		_hop_time += delta * (9.5 if is_enraged else 7.2)
		var s := 1.0 + sin(_hop_time) * 0.10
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
		if not bot.in_party and not _damaged_by_player_side:
			continue
		var distance := global_position.distance_squared_to(bot.global_position)
		if distance < closest:
			nearest = bot
			closest = distance
	return nearest

func _can_target(actor: Node2D) -> bool:
	return _is_alive(actor) and global_position.distance_squared_to(actor.global_position) <= AGGRO_RANGE * AGGRO_RANGE \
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

## SHIELD-001: a breaking player shield interrupts the charge attack. The king is only pushed when
## `shield.shockwave_push_boss` is on (`distance` is 0 otherwise).
func receive_shield_shockwave(dir: Vector2, distance: float) -> void:
	if _is_dead or hp <= 0:
		return
	_telegraph_timer = 0.0
	_charge_timer = 0.0
	if distance > 0.0:
		_knock_vel = dir.normalized() * BaseShield.push_speed(distance, KNOCK_DECEL)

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
	_knock_vel = knockback * 0.35
	HitFeedback.show_hit(self, _sprite, world_ref, amount, is_crit, _is_player_side(attacker) or _player_within(EFFECT_RADIUS), attacker)

	if not is_enraged and hp > 0 and hp * 2 <= max_hp:
		_enter_enrage_phase()

	boss_hp_changed.emit(boss_name, hp, max_hp, is_enraged)
	if hp <= 0:
		_die(attacker)

## Drawn part of the standing picture around the boss's origin; places and sizes the hit spark.
func get_body_box() -> Rect2:
	return HitFeedback.sprite_box(_sprite, 2.0, _sprite.position)

func _enter_enrage_phase() -> void:
	is_enraged = true
	if is_instance_valid(_title_lbl):
		_title_lbl.text = "BOSS Lv.%d %s [狂暴]" % [boss_level, boss_name]
		_title_lbl.add_theme_color_override("font_color", Color("#fb7185"))
	if not has_summoned_minions:
		has_summoned_minions = true
		_summon_minions()
	if is_instance_valid(world_ref):
		world_ref.spawn_floating_text(global_position + Vector2(0, -56), "狂暴！召喚護衛！", Color("#f87171"), 18)
		world_ref.status_message.emit("%s進入狂暴階段！召喚了護衛史萊姆！" % boss_name)

func _summon_minions() -> void:
	if not is_instance_valid(world_ref) or not is_instance_valid(world_ref.enemy_container):
		return
	var cfg: Dictionary = BOSS_CONFIGS[boss_id]
	var minion_kind: String = str(cfg.get("minion_kind", "orange"))
	var base_cell: Vector2i = world_ref.world_to_tile(global_position)
	var offsets: Array[Vector2i] = [Vector2i(-2, 0), Vector2i(2, 0), Vector2i(0, 2), Vector2i(0, -2), Vector2i(-1, 1), Vector2i(1, 1)]
	var spawned := 0
	for off: Vector2i in offsets:
		var c := base_cell + off
		if world_ref.has_wall(c) or world_ref.has_barrier(c) or world_ref.is_safe_cell(c):
			continue
		var minion := CharacterBody2D.new()
		minion.set_script(SlimeScript)
		minion.setup(minion_kind, world_ref.tile_to_world(c), world_ref)
		world_ref.enemy_container.add_child(minion)
		spawned += 1
		if spawned >= 2:
			break

func _die(killer: Node) -> void:
	_is_dead = true
	Sfx.play_at("boss_death", global_position)
	var cfg := _config()
	if is_instance_valid(world_ref) and _damaged_by_player_side:
		var gold_range: Array = cfg["gold"]
		world_ref.spawn_loot("gold_coin", DropBonus.gold(randi_range(int(gold_range[0]), int(gold_range[1])), _player_ref), global_position)
		var drops: Dictionary = cfg["drops"]
		for item_id: String in drops.keys():
			var spread := Vector2(randf_range(-26.0, 26.0), randf_range(-20.0, 20.0))
			world_ref.spawn_loot(item_id, int(drops[item_id]), global_position + spread)
		Enhancement.drop_stones_at(world_ref, global_position, DropBonus.item_mult(_player_ref)) # ENH-001
		Appraisal.drop_magnifier_at(world_ref, global_position, DropBonus.item_mult(_player_ref)) # AFX-002
		var drop_lv := maxi(1, int(_player_ref.get("level"))) if (is_instance_valid(_player_ref) and "level" in _player_ref) else boss_level
		# The kings keep their level while the gear follows the player's, so only a fair fight
		# gives the guaranteed quality; a Lv.100 player must not farm it from a Lv.12 king.
		BossRewards.drop(world_ref, global_position, drop_lv, _player_ref, drop_lv <= boss_level + int(cfg.get("gear_max_level_gap", 10))) # BOSS-RWD-001
		world_ref.spawn_floating_text(global_position + Vector2(0, -36), "BOSS 討伐成功！", Color("#fde047"), 22)
	_award_exp(int(cfg["exp"]), killer)
	boss_hp_changed.emit(boss_name, 0, max_hp, is_enraged)
	boss_defeated.emit(boss_name)
	queue_free()

func _player_within(radius: float) -> bool:
	return is_instance_valid(_player_ref) and global_position.distance_squared_to(_player_ref.global_position) <= radius * radius

func _add_exp_recipient(recipients: Dictionary, actor: Node) -> void:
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
		world_ref.spawn_floating_text(global_position + HitFeedback.EXP_OFFSET, "+%d EXP" % (player_exp if player_exp > 0 else share), Color("#84efd1"), 18, true)
