extends Node2D

## Player-side summon (SK-MEC-03 small robot; skill_summon_wolf.gd extends it for SK-DRU-03).
## Stats are snapshotted from the owner at cast time (attack / max HP scaled by the skill ratios,
## other combat stats copied). Enemies can target it (it has `hp`, `level`, `take_combat_hit`),
## and kills credit the owner (`get_summon_owner()` is used by enemy EXP bookkeeping).
## Leaving the tree for any reason (HP 0, owner death, scene change) counts as the summon dying;
## the owner listens to `tree_exited` to start the "all summons dead" cooldown exactly once.

const CombatResolver = preload("res://scripts/combat/combat_resolver.gd")
const SkillDataScript = preload("res://scripts/skills/skill_data.gd")
const SkillEffectScript = preload("res://scripts/skills/skill_effect.gd")

signal summon_died(summon: Node)

var summon_kind: String = "mechanist_bot"
var skill_id: String = ""
var level: int = 1
var hp: int = 1
var max_hp: int = 1
var stats: Dictionary = {}
var _owner_ref: WeakRef = null
var _sprite: AnimatedSprite2D
var _facing: String = "s"
var _atk_timer: float = 0.0
var _flash: float = 0.0
var _dead: bool = false
var _anim_hold: float = 0.0
var _slot_angle: float = 0.0
## Place in a pack that grows cast by cast (mechanics.max_alive), lowest free number first.
var pack_slot: int = 0
## Height of the HP bar above the feet.
var _bar_y: float = -48.0
## False while the summon is still appearing: no HP bar and no shadow yet.
var _arrived := true

func setup(owner_node: Node2D, p_kind: String, p_skill_id: String, snapshot: Dictionary, p_level: int, pos: Vector2, slot_angle: float) -> void:
	_owner_ref = weakref(owner_node)
	summon_kind = p_kind
	skill_id = p_skill_id
	stats = snapshot.duplicate()
	level = maxi(1, p_level)
	max_hp = maxi(1, int(stats.get("max_hp", 1)))
	hp = max_hp
	stats["hp"] = hp
	stats["max_hp"] = max_hp
	stats["lifesteal"] = 0.0
	stats["level"] = level
	_slot_angle = slot_angle
	global_position = pos

func _ready() -> void:
	add_to_group("player_summons")
	add_to_group("allies")
	z_index = 4
	_sprite = AnimatedSprite2D.new()
	var frames: SpriteFrames = PixelArt.get_summon_sprite_frames(summon_kind) if PixelArt.has_method("get_summon_sprite_frames") else null
	if frames != null:
		_sprite.sprite_frames = frames
		if frames.has_animation("idle_s"):
			_sprite.play("idle_s")
	_sprite.position = Vector2(0, -20)
	_sprite.scale = Vector2(0.7, 0.7)
	_sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	add_child(_sprite)
	_atk_timer = 0.35
	reset_physics_interpolation()

func get_summon_owner() -> Node:
	var o: Variant = _owner_ref.get_ref() if _owner_ref != null else null
	return o as Node if o is Node and is_instance_valid(o) else null

func get_combat_stats(_player_level: int = -1) -> Dictionary:
	var out := stats.duplicate()
	out["hp"] = hp
	return out

func is_dead() -> bool:
	return _dead

func gain_exp(amount: int) -> void:
	var o := get_summon_owner()
	if o != null and o.has_method("gain_exp"):
		o.gain_exp(amount)

func take_combat_hit(attacker_stats: Dictionary, skill_mult: float, knockback: Vector2, _source: Node = null, rng_rolls: Dictionary = {}) -> Dictionary:
	if _dead:
		return {"hit": false, "ignored": true}
	var res := CombatResolver.resolve_hit(attacker_stats, get_combat_stats(), {"skill_mult": skill_mult}, rng_rolls)
	if bool(res.get("hit", false)) and not bool(res.get("invincible_blocked", false)):
		take_damage(int(res.get("total_damage", 1)), knockback)
	return res

func take_damage(amount: int, knockback: Vector2 = Vector2.ZERO, _source: Node = null) -> void:
	if _dead or amount <= 0:
		return
	hp = maxi(0, hp - amount)
	_flash = 0.14
	global_position += knockback.limit_length(220.0) * 0.06
	queue_redraw()
	if hp <= 0:
		die()

func die() -> void:
	if _dead:
		return
	_dead = true
	hp = 0
	summon_died.emit(self)
	queue_free()

func _physics_process(delta: float) -> void:
	if _dead:
		return
	var owner_node := get_summon_owner()
	if owner_node == null or not owner_node.is_inside_tree() or (owner_node.has_method("is_dead") and owner_node.is_dead()):
		die()
		return
	var owner_pos := (owner_node as Node2D).global_position
	var leash := SkillDataScript.rt_float("summon.leash_px", 480.0)
	if global_position.distance_to(owner_pos) > leash:
		global_position = owner_pos + Vector2.RIGHT.rotated(_slot_angle) * 40.0
		reset_physics_interpolation()
	_flash = maxf(0.0, _flash - delta)
	_atk_timer = maxf(0.0, _atk_timer - delta)
	_anim_hold = maxf(0.0, _anim_hold - delta)
	_behave(delta, owner_pos, leash)
	if _sprite != null:
		_sprite.modulate = Color(2.0, 0.8, 0.8) if _flash > 0.0 else Color.WHITE
	queue_redraw()

## Moves and attacks for one physics step.
func _behave(delta: float, owner_pos: Vector2, leash: float) -> void:
	var speed := SkillDataScript.rt_float("summon.move_speed_px_s", 165.0)
	var atk_range := SkillDataScript.rt_float("summon.attack_range_px", 230.0)
	var target := _find_target(owner_pos, leash)
	var move := Vector2.ZERO
	if target != null:
		var to_t := target.global_position - global_position
		_set_facing(to_t)
		if to_t.length() > atk_range:
			move = to_t.normalized() * speed
		elif _atk_timer <= 0.0:
			_atk_timer = SkillDataScript.rt_float("summon.attack_interval_sec", 1.2)
			_attack(target)
	else:
		var follow := SkillDataScript.rt_float("summon.follow_distance_px", 56.0)
		var home := owner_pos + Vector2.RIGHT.rotated(_slot_angle) * follow
		var to_h := home - global_position
		if to_h.length() > 8.0:
			move = to_h.normalized() * minf(speed * 1.2, to_h.length() / maxf(delta, 0.001))
			_set_facing(to_h)
	global_position += move * delta
	if _sprite != null and _sprite.sprite_frames != null and _anim_hold <= 0.0:
		var anim := "idle_" + _facing
		if _sprite.sprite_frames.has_animation(anim) and _sprite.animation != anim:
			_sprite.play(anim)

func _find_target(owner_pos: Vector2, leash: float) -> Node2D:
	var aggro := SkillDataScript.rt_float("summon.aggro_range_px", 320.0)
	var best: Node2D = null
	var best_d := aggro
	for e in get_tree().get_nodes_in_group("enemies"):
		if not (e is Node2D) or not is_instance_valid(e) or e.is_queued_for_deletion() or int(e.get("hp")) <= 0:
			continue
		var ep := (e as Node2D).global_position
		if ep.distance_to(owner_pos) > leash:
			continue
		var d := global_position.distance_to(ep)
		if d >= aggro:
			continue
		d += _crowding(e as Node2D)
		if best == null or d < best_d:
			best_d = d
			best = e as Node2D
	return best

## Extra distance that makes an enemy less attractive (a pack spreads over several enemies).
func _crowding(_enemy: Node2D) -> float:
	return 0.0

func _set_facing(v: Vector2) -> void:
	if v.length() < 0.5:
		return
	if absf(v.x) > absf(v.y):
		_facing = "e" if v.x > 0.0 else "w"
	else:
		_facing = "s" if v.y > 0.0 else "n"

func _attack(target: Node2D) -> void:
	var shots := maxi(1, int(SkillDataScript.rt_float("summon.bot_shots_per_attack", 2.0)))
	var mult := SkillDataScript.rt_float("summon.bot_shot_damage_mult", 0.9)
	if _sprite != null and _sprite.sprite_frames != null and _sprite.sprite_frames.has_animation("attack_" + _facing):
		_sprite.play("attack_" + _facing)
		_anim_hold = 0.3
	var parent := get_parent()
	for i in range(shots):
		var fx := Node2D.new()
		fx.set_script(SkillEffectScript)
		fx.mode = "projectile"
		fx.color = Color("#fbbf24")
		fx.vfx_id = "SK-MEC-01"
		fx.speed = SkillDataScript.rt_float("projectile_speed_px_s", 560.0)
		fx.target_ref = weakref(target)
		fx.target_point = target.global_position
		fx.on_arrive = _on_shot_arrive.bind(mult)
		fx.position = global_position + Vector2(0, -14) + Vector2(0, -4.0 * float(i))
		if is_instance_valid(parent):
			parent.add_child(fx)
		else:
			_on_shot_arrive(target, target.global_position, mult)

func _on_shot_arrive(target: Node2D, _pos: Vector2, mult: float) -> void:
	_strike(target, mult)

## One hit on `target` with this summon's own stats. True when it landed.
func _strike(target: Node2D, mult: float) -> bool:
	if _dead or not is_instance_valid(target) or target.is_queued_for_deletion() or int(target.get("hp")) <= 0:
		return false
	var defender: Dictionary = target.get_combat_stats(level) if target.has_method("get_combat_stats") else {"hp": int(target.get("hp"))}
	var res := CombatResolver.resolve_hit(get_combat_stats(), defender, {"skill_mult": mult})
	if not bool(res.get("hit", false)) or bool(res.get("invincible_blocked", false)):
		return false
	var kb := (target.global_position - global_position).normalized() * 120.0
	target.take_damage(int(res.get("total_damage", 1)), kb, bool(res.get("is_crit", false)), self)
	return true

func _draw() -> void:
	if not _arrived:
		return
	var w := 26.0
	var ratio := clampf(float(hp) / float(maxi(1, max_hp)), 0.0, 1.0)
	var top := _bar_y
	draw_rect(Rect2(-w * 0.5, top, w, 4.0), Color(0, 0, 0, 0.6))
	draw_rect(Rect2(-w * 0.5, top, w * ratio, 4.0), Color("#34d399"))
	draw_circle(Vector2(0, 2), 9.0, Color(0, 0, 0, 0.25))
