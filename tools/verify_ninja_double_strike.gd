extends "res://tools/verify_ninja_skills.gd"

const SkillData = preload("res://scripts/skills/skill_data.gd")
const WeaponHoldStyles = preload("res://scripts/equipment/weapon_hold_styles.gd")
const DIRS4: Array[String] = ["e", "w", "n", "s"]
const EXPECTED_MS: Array[int] = [30, 30, 50, 40, 70, 40, 20, 20]
## Frames taken over from the dagger swing (attack_<dir>_N); -1 = newly drawn.
const FROM_ATTACK: Array[int] = [0, 1, 3, 4, -1, -1, 4, 5]
## Aim angle (degrees, screen: +y is down) -> direction of the body art.
const AIMS: Dictionary = {0: "e", 30: "e", 60: "s", 90: "s", 120: "s", 150: "w", 180: "w", 210: "w", 240: "n", 270: "n", 300: "n", 330: "e"}
static func _same_image(a: Texture2D, b: Texture2D) -> bool:
	if a == null or b == null:
		return false
	var ia := a.get_image()
	var ib := b.get_image()
	if ia == null or ib == null or ia.get_size() != ib.get_size():
		return false
	ia.convert(Image.FORMAT_RGBA8)
	ib.convert(Image.FORMAT_RGBA8)
	return ia.get_data() == ib.get_data()

func _test_frames() -> void:
	var art: Node = root.get_node("PixelArt")
	# This checks the files of the normal set; verify_hd_character compares the 2x set with it (DEC-386).
	art.hd_art = {"characters": false}
	var cfg := WeaponHoldStyles.armed_set_for("ninja", "weapon_ninja_dagger")
	for g: String in ["male", "female"]:
		var sf: SpriteFrames = art.get_armed_sprite_frames(cfg["frames"], g, cfg["skill_frames"])
		var plain: SpriteFrames = ResourceLoader.load(str(cfg["frames"]) % g, "", ResourceLoader.CACHE_MODE_IGNORE) as SpriteFrames
		_check(sf != null and plain != null, "%s: ninja dagger + doublestrike SpriteFrames load" % g)
		if sf == null or plain == null:
			continue
		var bad_meta: Array = []
		var bad_art: Array = []
		for d: String in DIRS4:
			var anim := "doublestrike_" + d
			if not sf.has_animation(anim) or sf.get_frame_count(anim) != 8 or sf.get_animation_loop(anim):
				bad_meta.append(anim)
				continue
			for i in range(8):
				var tex := sf.get_frame_texture(anim, i)
				var ms := roundi(sf.get_frame_duration(anim, i) / sf.get_animation_speed(anim) * 1000.0)
				var want_path := "res://assets/characters/v2/ninja/%s_dagger_doublestrike/%s_%d.png" % [g, anim, i]
				if tex == null or tex.get_size() != Vector2(110, 99) or ms != EXPECTED_MS[i] or tex.resource_path != want_path:
					bad_meta.append("%s_%d" % [anim, i])
				var walk := plain.get_frame_texture("walk_" + d, 0)
				if tex != null and walk != null and tex.get_size() != walk.get_size():
					bad_meta.append("%s_%d size differs from walk" % [anim, i])
				if FROM_ATTACK[i] >= 0:
					if not _same_image(tex, plain.get_frame_texture("attack_" + d, FROM_ATTACK[i])):
						bad_art.append("%s_%d" % [d, i])
				else:
					for k in range(6):
						if _same_image(tex, plain.get_frame_texture("attack_" + d, k)):
							bad_art.append("%s_%d=attack_%d" % [d, i, k])
		for d: String in ["se", "sw", "ne", "nw"]:
			if sf.has_animation("doublestrike_" + d):
				bad_meta.append("doublestrike_" + d)
		_check(bad_meta.is_empty(), "%s: doublestrike e/w/n/s only, 8 frames each, 110x99 like walk, 30/30/50/40/70/40/20/20 ms (bad: %s)" % [g, str(bad_meta)])
		_check(bad_art.is_empty(), "%s: frames 1-4 and 7-8 are the dagger swing 1/2/4/5/5/6, frames 5-6 are new (bad: %s)" % [g, str(bad_art)])
	art.hd_art = {} # as configured

func _test_dir4_mapping() -> void:
	var bad: Array = []
	for deg: int in AIMS:
		var got := str(player.call("vec_to_dir4", Vector2.RIGHT.rotated(deg_to_rad(deg))))
		if got != AIMS[deg]:
			bad.append("%d->%s" % [deg, got])
	_check(bad.is_empty(), "diagonal aims pick the nearest of e/w/n/s (bad: %s)" % str(bad))

func _scenarios() -> void:
	_test_frames()
	_test_dir4_mapping()
	var sk := SkillData.get_skill("SK-NIN-01")
	_check(sk.damage_mult == 0.95 and sk.hits == 2 and sk.range_px == 72 and sk.cooldown_sec == 1.25, "Q balance")
	for gender: String in ["male", "female"]:
		for angle: int in AIMS:
			_setup(gender)
			var target := _dummy(Vector2.RIGHT.rotated(deg_to_rad(angle)) * 50.0)
			_check(_cast("q", target.global_position), "%s %d Q starts" % [gender, angle])
			var elapsed := 0.0
			var row := ["e", "s", "w", "n"].find(AIMS[angle])
			for sample: Array in [[0.015,0],[0.065,1],[0.11,2],[0.18,3],[0.26,4],[0.34,5],[0.40,6],[0.43,7]]:
				player.skill_executor.physics_tick(float(sample[0]) - elapsed, false)
				elapsed = float(sample[0])
				var body: Sprite2D = player.skill_executor.ninja_fx.body
				_check(body.visible and body.hframes == 8 and body.frame == row * 8 + int(sample[1]), "%s Q angle %d at %.3f frame %d" % [gender, angle, elapsed, body.frame])
				_check(_n(target) == int(elapsed >= 0.09) + int(elapsed >= 0.33), "Q contact count")
			player.skill_executor.physics_tick(0.021, false)
			_check(not player.skill_executor.strike_locks_actions(), "Q recovery ends at 450 ms")
		await physics_frame
