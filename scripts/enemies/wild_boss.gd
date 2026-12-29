extends "res://scripts/enemies/wild_enemy.gd"

## Region bosses. Names, intervals, cooldowns and telegraph times come from world_config.json
## (`wild_boss`), tuning from enemies_config.json (`bosses`). Ultimate types:
##   slam   charge in place, then damage everyone inside the circle
##   roar   slow everyone inside the circle, then attack faster for a while
##   iaido  lock the target's current position, then jump there and slash; it never follows

signal boss_hp_changed(boss_name: String, cur_hp: int, mx_hp: int, enraged: bool)
signal boss_defeated(boss_name: String)

const FIRST_ULTIMATE_SEC := 4.0
const CANCELLED_COOLDOWN_SEC := 5.0

var boss_id := ""
var boss_name := ""
var boss_level := 1
## Read by the HUD; wild bosses have no low-HP phase in the spec, this marks the bear's frenzy.
var is_enraged := false

var _spec: Dictionary = {}
var _ult: Dictionary = {}
var _ult_type := ""
var _ult_cd := FIRST_ULTIMATE_SEC
var _charge_left := 0.0
var _charge_total := 1.0
var _release_left := 0.0
var _frenzy_left := 0.0
var _ult_center := Vector2.ZERO
## Frame group of the skill being cast.
var _cast_anim := "ultimate"
var _telegraph: TelegraphOverlay

func setup_boss(id: String, p_level: int, pos: Vector2, p_world: Node2D) -> void:
	setup_wild(id, p_level, "normal", pos, p_world)
	_spec = EnemyDataScript.boss_spec(id)
	_ult = definition.get("ultimate", {})
	_ult_type = str(_ult.get("type", ""))
	boss_id = id
	boss_name = str(_spec.get("name", id))
	monster_name = boss_name
	boss_level = level
	_interval = float(_spec.get("basic_interval_sec", 2.0))
	aggro_range = EnemyDataScript.rt_float("boss_aggro_px", 340.0)

func _ready() -> void:
	super._ready()
	add_to_group("bosses")
	var title := get_node("Title") as Label
	title.text = "BOSS Lv.%d %s" % [level, boss_name]
	title.add_theme_color_override("font_color", Color("#fde047"))
	_place_title(title, 13.0, title.position.y - 6.0)
	var aura := PointLight2D.new()
	aura.texture = PixelArt.get_light_texture()
	aura.color = Color(str(definition.get("aura", "#ffffff")))
	aura.energy = 0.45
	aura.texture_scale = 2.5
	add_child(aura)

## Like the slime kings, a boss ignores AI adventurers outside the party until the player attacks.
func _can_target(actor: Node2D) -> bool:
	if not super._can_target(actor):
		return false
	return not actor.is_in_group("bots") or actor.in_party or _damaged_by_player_side

func is_casting() -> bool:
	return _charge_left > 0.0 or _release_left > 0.0

func ultimate_radius() -> float:
	for key: String in ["aoe_radius_px", "slash_radius_px"]:
		if _spec.has(key):
			return float(_spec[key])
	return float(_ult.get("radius_px", 160.0))

func _think(delta: float) -> Vector2:
	if _frenzy_left > 0.0:
		_frenzy_left = maxf(0.0, _frenzy_left - delta)
		is_enraged = _frenzy_left > 0.0
	_ult_cd = maxf(0.0, _ult_cd - delta)
	if _charge_left > 0.0:
		_charge_left -= delta
		if _charge_left <= 0.0:
			_release_ultimate()
		return Vector2.ZERO
	if _release_left > 0.0:
		_release_left -= delta
		return Vector2.ZERO
	if _ult_cd <= 0.0 and _attack_time < 0.0 and _target != null and not EnemySkillStatus.is_rooted(self) \
			and global_position.distance_to(_target.global_position) <= float(_ult.get("start_range", 150.0)):
		_start_ultimate()
		return Vector2.ZERO
	return super._think(delta)

func _start_attack(offset: Vector2) -> void:
	super._start_attack(offset)
	if _frenzy_left > 0.0:
		# The whole swing has to fit in the faster interval.
		var fast := float(_spec.get("frenzy_attack_interval_sec", 0.5))
		_atk_cd = fast
		_windup = fast * 0.5
		_recover = fast * 0.4
	else:
		_windup = float(definition.get("windup_sec", 0.5))
		_recover = float(definition.get("recover_sec", 0.4))

## Basic attacks sweep the half circle in front of the boss.
func _land_attack() -> void:
	var half_arc := deg_to_rad(float(_spec.get("basic_arc_degrees", 180.0)) * 0.5)
	for actor: Node2D in hostile_actors():
		var offset := actor.global_position - global_position
		if offset.length() <= _reach * REACH_SLACK and absf(_attack_dir.angle_to(offset)) <= half_arc + 0.01:
			strike(actor, 1.0, offset.normalized() * 300.0)

func _start_ultimate() -> void:
	_charge_total = float(_spec.get("telegraph_sec", 2.0))
	_charge_left = _charge_total
	_ult_cd = float(_spec.get("ultimate_cd_sec", 20.0))
	_ult_center = _target.global_position if _ult_type == "iaido" else global_position
	var dx := _target.global_position.x - global_position.x
	if absf(dx) > 1.0:
		_facing_x = signf(dx)
	_telegraph = TelegraphOverlay.create(self, _ult_center, ultimate_radius(), _charge_total)
	if is_instance_valid(world_ref) and _player_within(EFFECT_RADIUS):
		world_ref.spawn_floating_text(global_position + Vector2(0, -70), "%s！" % _spec.get("ultimate_name", "必殺技"), Color("#fb923c"), 17)

func _clear_telegraph() -> void:
	if is_instance_valid(_telegraph):
		_telegraph.queue_free()
	_telegraph = null

func _release_ultimate() -> void:
	_charge_left = 0.0
	_release_left = float(_ult.get("release_sec", 0.6))
	_atk_cd = maxf(_atk_cd, _release_left)
	_clear_telegraph()
	if _ult_type == "iaido":
		_jump_to(_ult_center)
	elif _ult_type == "slam":
		_ult_center = global_position
	var radius := ultimate_radius()
	attack_unblockable = bool(_ult.get("unblockable", false))
	for actor: Node2D in hostile_actors():
		var offset := actor.global_position - _ult_center
		if offset.length() > radius:
			continue
		if _ult_type == "roar":
			if actor.has_method("apply_enemy_slow"):
				actor.apply_enemy_slow(float(_spec.get("player_slow_ratio", 0.5)), float(_spec.get("player_slow_sec", 5.0)))
		else:
			var push := offset.normalized() if offset.length() > 1.0 else Vector2(_facing_x, 0)
			strike(actor, float(_ult.get("damage_mult", 2.0)), push * float(_ult.get("knockback", 300.0)))
	attack_unblockable = false
	if _ult_type == "roar":
		_frenzy_left = float(_spec.get("frenzy_sec", 3.0)) + _release_left
		is_enraged = true

## Stops short of the locked spot when a wall or another body is in the way.
func _jump_to(point: Vector2) -> void:
	var from := global_position
	for i in range(11):
		var p := point.lerp(from, i * 0.1)
		if not _in_safe_zone(p) and not test_move(Transform2D(0.0, p), Vector2.ZERO):
			global_position = p
			reset_physics_interpolation()
			return

## SHIELD-001: a breaking player shield interrupts what a boss is doing. It is only pushed when
## `shield.shockwave_push_boss` is on (`distance` is 0 otherwise).
func receive_shield_shockwave(dir: Vector2, distance: float) -> void:
	if _is_dead or hp <= 0:
		return
	_cancel_actions()
	if distance > 0.0:
		super.receive_shield_shockwave(dir, distance)

func _cancel_actions() -> void:
	super._cancel_actions()
	if _charge_left > 0.0:
		_charge_left = 0.0
		_ult_cd = CANCELLED_COOLDOWN_SEC
		_clear_telegraph()
	_release_left = 0.0

func take_damage(amount: int, knockback: Vector2, is_crit: bool = false, attacker: Node = null) -> void:
	var before := hp
	# Not pushed while casting: the circle on the ground must stay where the skill will land.
	var push_mult := 0.0 if is_casting() else EnemyDataScript.rt_float("boss_knockback_mult", 0.35)
	super.take_damage(amount, knockback * push_mult, is_crit, attacker)
	if hp != before:
		boss_hp_changed.emit(boss_name, hp, max_hp, is_enraged)

func _body_tint() -> Color:
	if _charge_left > 0.0:
		return Color(1.25 + 0.25 * sin(_anim_time * 18.0), 0.9, 0.8, 1.0)
	return Color(1.25, 0.85, 1.1, 1.0) if is_enraged else Color.WHITE

func _animate(delta: float) -> void:
	super._animate(delta)
	if _charge_left > 0.0:
		var first := _charge_total * _first_share(_frame_ms(_cast_anim), 0.4)
		_set_frame(_cast_anim, 0 if _ult_type == "iaido" or _charge_total - _charge_left < first else 1)
	elif _release_left > 0.0:
		_set_frame(_cast_anim, 2 if _release_left > _release_tail() else 3)
	elif _hit_pose > 0.0 and _attack_time < 0.0:
		# Bosses do not flinch on every hit; the white flash already shows it.
		if velocity.length() > 8.0:
			_set_loop_frame("move", MOVE_FPS)
		else:
			_set_loop_frame("idle", IDLE_FPS)

## How long the last frame of a cast is shown.
func _release_tail() -> float:
	var ms := _frame_ms(_cast_anim)
	return float(_ult.get("release_sec", 0.6)) * 0.4 if ms.is_empty() else float(ms[3]) / 1000.0

func _exp_reward() -> int:
	return maxi(1, roundi(EnemyDataScript.rt_float("boss_exp_per_level", 58.0) * level))

func _drop_loot() -> void:
	world_ref.spawn_loot("gold_coin", DropBonus.gold(_roll_gold("boss_gold_per_level"), _player_ref), global_position)
	var drops: Dictionary = EnemyDataScript.runtime().get("boss_drops", {})
	for item_id: String in drops:
		world_ref.spawn_loot(item_id, int(drops[item_id]), global_position + _spread(26.0))
	Enhancement.drop_stones_at(world_ref, global_position, DropBonus.item_mult(_player_ref)) # ENH-001
	Appraisal.drop_magnifier_at(world_ref, global_position, DropBonus.item_mult(_player_ref)) # AFX-002
	AtlasInstance.drop_atlas_at(world_ref, global_position, rarity, DropBonus.item_mult(_player_ref)) # DUN-001
	_drop_equipment()
	world_ref.spawn_floating_text(global_position + Vector2(0, -60), "BOSS 討伐成功！", Color("#fde047"), 22)

func _die(killer: Node) -> void:
	_clear_telegraph()
	super._die(killer)
	boss_defeated.emit(boss_name)
