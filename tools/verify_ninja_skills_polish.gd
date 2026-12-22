extends "res://tools/verify_ninja_skills.gd"

const DIRECTION_ROWS := [0, 4, 1, 5, 2, 6, 3, 7]

func _scenarios() -> void:
	for gender: String in ["male", "female"]:
		for k in range(8):
			var dir := Vector2.RIGHT.rotated(k * PI / 4.0)
			_setup(gender)
			var enemy := _dummy(dir * 40.0)
			_shadow(2)
			player.skill_executor.begin_ninja_basic(dir, 62, 0.15, 1.0)
			var fx: Node = player.skill_executor.ninja_fx
			var elapsed := 0.0
			for sample: Array in [[0.22,3],[0.46,6],[0.70,8]]:
				player.skill_executor.physics_tick(float(sample[0]) - elapsed, false)
				elapsed = float(sample[0])
				var body: Sprite2D = fx.body
				_check(body.visible and body.hframes == 11 and body.frame == DIRECTION_ROWS[k] * 11 + sample[1], "%s basic %d at %.2f frame %d" % [gender,k,elapsed,body.frame])
			player.skill_executor.physics_tick(0.11, false)
			_check(_n(enemy) == 6, "six contacts")
			_setup(gender)
			enemy = _dummy(dir * 60.0)
			_check(_cast("r", enemy.global_position), "R starts")
			player.skill_executor.physics_tick(1.18, false)
			_check(fx.body.visible and fx.body.hframes == 5 and _n(enemy) == 11, "%s R landing %d" % [gender, k])
			_setup(gender)
			_check(_cast("e", player.global_position + dir * 120), "E manual empty dash")
			player.skill_executor.physics_tick(0.04, false)
			_check(fx.body.visible and fx.body.hframes == 4, "%s E startup %d" % [gender,k])
		await physics_frame
		_test_partner(gender)

func _test_partner(gender: String) -> void:
	_setup(gender)
	_check(_cast("w", player.global_position), "W starts")
	var ex: RefCounted = player.skill_executor
	ex.physics_tick(0.8, false)
	var fx: Node = ex.ninja_fx
	var partner: Sprite2D = fx.clone
	_check(partner.visible and partner.material != null, "W uses a separate shaded pose")
	_check(_cast("w", player.global_position), "W refreshes")
	ex.physics_tick(0.3, false)
	_check(fx.clone == partner and partner.visible and ex.shadow_left > 299, "refresh retains the clone")
	var enemy := _dummy(Vector2(50, 0))
	_shadow(0.25)
	_cast("q", enemy.global_position)
	var sparks := {}
	for i in range(46):
		ex.physics_tick(0.01, false)
		for effect: Dictionary in fx.effects:
			if effect.id == "hit":
				sparks[effect.sprite.get_instance_id()] = true
		if i == 35:
			_check(partner.visible, "W remains mid-pursuit beyond expiry")
	_check(sparks.size() == 4 and _n(enemy) == 4, "four separate hit effects")
	ex.physics_tick(0.8, false)
	_check(not partner.visible, "expired clone disappears")
	_shadow(0.15)
	_cast("e", enemy.global_position)
	ex.physics_tick(0.11, false)
	_check(not partner.visible, "W fused during E")
	ex.physics_tick(0.4, false)
	_check(not partner.visible and ex.shadow_left == 0, "expired W stays hidden after E")
	_check(_cast("r", enemy.global_position) and player.has_skill_invincibility(), "chain R after E")
	ex.physics_tick(0.15, false)
	player.call("on_scene_changing")
	_check(not player.has_skill_invincibility() and not ex.is_combo_active() and fx.effects.is_empty(), "scene change clears R protection, queued hits and effects")
