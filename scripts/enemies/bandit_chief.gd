extends "res://scripts/enemies/wild_boss.gd"

## 可怕的山賊頭目. 狂風陀螺斬 in three parts, with the times from world_config.json:
##   roar   stands still and roars; from here on he hits harder and walks slower (`buff_sec`)
##   spin   whirls after his target; everyone near him is hit once a second
##   weak   leans on his blade and gasps; does nothing and has less defense
## Freezing him ends the roar or the spin, and then he is not weak. A breaking shield can stop the
## roar but not the spin: the spin itself takes the layers, so it would always end after the third hit.

const ID := "boss_bandit_chief"
const SPIN_FPS := 14.0
const PANT_FPS := 1.8

var _buff_left := 0.0
var _spin_left := 0.0
var _tick_left := 0.0
var _pant_left := 0.0

func is_casting() -> bool:
	return super.is_casting() or is_spinning()

func is_spinning() -> bool:
	return _spin_left > 0.0

func is_exhausted() -> bool:
	return _pant_left > 0.0

func _start_ultimate() -> void:
	super._start_ultimate()
	_buff_left = float(_spec.get("buff_sec", 7.0))
	_apply_state()

func _release_ultimate() -> void:
	_charge_left = 0.0
	_clear_telegraph()
	_spin_left = float(_spec.get("spin_sec", 4.0))
	_warn_tick()

## Every turn has its own ring: it goes with him and is full when the hit lands.
func _warn_tick() -> void:
	_tick_left = float(_spec.get("spin_tick_sec", 1.0))
	_clear_telegraph()
	_telegraph = TelegraphOverlay.create(self, global_position, ultimate_radius(), _tick_left)

func _physics_process(delta: float) -> void:
	if not _is_dead:
		if _buff_left > 0.0:
			_buff_left -= delta
			if _buff_left <= 0.0:
				_apply_state()
		if _pant_left > 0.0:
			_pant_left -= delta
			if _pant_left <= 0.0:
				_apply_state()
	super._physics_process(delta)
	if is_spinning() and is_instance_valid(_telegraph):
		_telegraph.global_position = global_position

func _think(delta: float) -> Vector2:
	if is_spinning():
		return _spin(delta)
	if is_exhausted():
		_ult_cd = maxf(0.0, _ult_cd - delta)
		return Vector2.ZERO
	return super._think(delta)

func _spin(delta: float) -> Vector2:
	_ult_cd = maxf(0.0, _ult_cd - delta)
	_spin_left -= delta
	_tick_left -= delta
	if _tick_left <= 0.0:
		_spin_hit()
		if not is_spinning():
			return Vector2.ZERO # stopped by what the hit set off
		if _spin_left > delta:
			_warn_tick()
	if _spin_left <= delta:
		_end_spin()
		return Vector2.ZERO
	if _target == null:
		return Vector2.ZERO
	var offset := _target.global_position - global_position
	return offset.normalized() * move_speed if offset.length() > 12.0 else Vector2.ZERO

func _spin_hit() -> void:
	for actor: Node2D in hostile_actors():
		var offset := actor.global_position - global_position
		if offset.length() <= ultimate_radius():
			var push := offset.normalized() if offset.length() > 1.0 else Vector2(_facing_x, 0)
			strike(actor, float(_ult.get("damage_mult", 1.0)), push * float(_ult.get("knockback", 160.0)))

func _end_spin() -> void:
	_spin_left = 0.0
	_clear_telegraph()
	_pant_left = float(_spec.get("weak_sec", 2.0))
	_atk_cd = maxf(_atk_cd, _pant_left)
	_apply_state()
	if is_instance_valid(world_ref) and _player_within(EFFECT_RADIUS):
		world_ref.spawn_floating_text(global_position + Vector2(0, -70), "虛弱", Color("#93c5fd"), 17)

## The roar and the weakness change his real stats, so every hit and the damage he takes follow.
func _apply_state() -> void:
	var angry := _buff_left > 0.0
	is_enraged = angry
	contact_dmg = EnemyDataScript.compute_stat(ID, "attack", level)
	move_speed = float(definition.get("speed", 80.0))
	if angry:
		contact_dmg = roundi(contact_dmg * (1.0 + float(_spec.get("buff_atk_bonus", 0.3))))
		move_speed *= 1.0 - float(_spec.get("buff_speed_penalty", 0.3))
	_rebuild_base_combat_stats()
	if is_exhausted():
		_base_combat_stats["defense"] = roundi(int(_base_combat_stats["defense"]) * (1.0 - float(_spec.get("weak_def_penalty", 0.3))))

func receive_shield_shockwave(dir: Vector2, distance: float) -> void:
	if not is_spinning():
		super.receive_shield_shockwave(dir, distance)

func _cancel_actions() -> void:
	super._cancel_actions()
	if is_spinning():
		_spin_left = 0.0
		_clear_telegraph()

func _body_tint() -> Color:
	return Color(0.72, 0.8, 1.05, 1.0) if is_exhausted() else super._body_tint()

func _animate(delta: float) -> void:
	super._animate(delta)
	if is_spinning():
		_set_loop_frame("spin", SPIN_FPS)
	elif is_exhausted():
		_set_loop_frame("weak", PANT_FPS)
