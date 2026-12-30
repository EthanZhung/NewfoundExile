extends "res://scripts/enemies/wild_enemy.gd"

## 學徒小骷髏: called by the skeleton mage with a share of its attack and defense, and of the health
## it would have without the long boss fight (BOSS-FIGHT-001). Worth no EXP
## and no loot, otherwise the boss would be an endless source of both.

var _fuse_total := 0.0
var _fuse := 0.0
var _blast_radius := 72.0

func setup_apprentice(id: String, boss: CharacterBody2D, ratio: float, pos: Vector2) -> void:
	setup_wild(id, boss.level, "normal", pos, boss.world_ref)
	var stats: Dictionary = boss.get_combat_stats()
	max_hp = maxi(1, roundi(EnemyDataScript.compute_hp(boss.boss_id, boss.level) * ratio))
	hp = max_hp
	contact_dmg = maxi(1, roundi(float(stats["attack"]) * ratio))
	_rebuild_base_combat_stats()
	_base_combat_stats["defense"] = maxi(1, roundi(float(stats["defense"]) * ratio))
	aggro_range = boss.aggro_range
	_atk_cd = randf_range(0.6, _interval) # so that a whole group does not shoot at once

func is_primed() -> bool:
	return _fuse_total > 0.0

## Stands still and flashes; the boss sets it off with explode(). Killing it first prevents the blast.
func prime(sec: float, radius: float) -> void:
	_cancel_actions()
	_fuse_total = maxf(0.05, sec)
	_blast_radius = radius
	TelegraphOverlay.create(self, global_position, radius, _fuse_total)

func _physics_process(delta: float) -> void:
	if not is_primed():
		super._physics_process(delta)
		return
	if _is_dead:
		return
	_fuse += delta
	_health_timer = maxf(0.0, _health_timer - delta)
	_health_bar.visible = _health_timer > 0.0
	_knock_vel = Vector2.ZERO
	velocity = Vector2.ZERO
	# Flashes faster towards the end.
	var p := clampf(_fuse / _fuse_total, 0.0, 1.0)
	_sprite.modulate = Color(2.2, 0.8, 0.7) if sin(_fuse * (14.0 + 18.0 * p)) > 0.0 else Color.WHITE
	_animate(delta)

func explode(mult: float, knockback: float) -> void:
	for actor: Node2D in hostile_actors():
		var offset := actor.global_position - global_position
		if offset.length() <= _blast_radius:
			strike(actor, mult, offset.normalized() * knockback)
	var flash := Sprite2D.new()
	flash.texture = PixelArt.get_light_texture()
	flash.modulate = Color(1.0, 0.55, 0.3, 0.9)
	flash.scale = Vector2.ONE * (_blast_radius * 2.0 / flash.texture.get_width())
	flash.add_to_group("projectiles") # cleared together with the shots
	world_ref.projectile_container.add_child(flash)
	flash.global_position = global_position
	flash.reset_physics_interpolation()
	var tween := flash.create_tween()
	tween.tween_property(flash, "modulate:a", 0.0, 0.3)
	tween.tween_callback(flash.queue_free)
	_is_dead = true
	queue_free()

## Falls over together with its master.
func vanish() -> void:
	_is_dead = true
	_leave_corpse()
	queue_free()

func _die(_killer: Node) -> void:
	vanish()
