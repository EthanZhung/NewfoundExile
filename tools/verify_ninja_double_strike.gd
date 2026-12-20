extends SceneTree

## Verifies the approved 4-direction ninja 雙重打擊 art (SK-NIN-01, DEC-344): male & female, e/w/n/s,
## 8 frames of 30/30/50/40/70/40/20/20 ms, stabs on frames 3 and 6 (0.06 s / 0.22 s), diagonal aims
## play the nearest of the 4 directions; the feet only step in along the aim, by the motion's dashes
## (MOTION-1, DEC-348), and the sprite offset and scale stay put. The polished art (DEC-346) draws
## back_<dir> on the body and puts each stab's hit flash on the enemy, also a diagonal one.

const JobSystem = preload("res://scripts/core/job_system.gd")
const SkillData = preload("res://scripts/skills/skill_data.gd")
const SkillMotion = preload("res://scripts/skills/skill_motion.gd")
const WeaponHoldStyles = preload("res://scripts/equipment/weapon_hold_styles.gd")
const Saves = preload("res://scripts/save_manager.gd")

const DT := 0.005
const DIRS4: Array[String] = ["e", "w", "n", "s"]
const EXPECTED_MS: Array[int] = [30, 30, 50, 40, 70, 40, 20, 20]
## Frames taken over from the dagger swing (attack_<dir>_N); -1 = newly drawn.
const FROM_ATTACK: Array[int] = [0, 1, 3, 4, -1, -1, 4, 5]
## Middle of every frame's window, and the frame shown there.
const PROBES: Array = [[0.015, 0], [0.045, 1], [0.085, 2], [0.13, 3], [0.185, 4], [0.24, 5], [0.27, 6], [0.29, 7]]
## Aim angle (degrees, screen: +y is down) -> direction of the body art.
const AIMS: Dictionary = {0: "e", 30: "e", 60: "s", 90: "s", 120: "s", 150: "w", 180: "w", 210: "w", 240: "n", 270: "n", 300: "n", 330: "e"}
const DUMMY_SRC := """extends CharacterBody2D
var hp: int = 1000000
var evasion: int = 0
var invincible := false
var hits: Array[int] = []
func _ready() -> void:
	add_to_group("enemies")
	collision_layer = 0
	collision_mask = 0
func get_combat_stats(_lv: int = -1) -> Dictionary:
	return {"level": 1, "defense": 0, "evasion": evasion, "crit_resist": 0.0, "hp": hp, "invincible": invincible}
func take_damage(amount: int, _kb: Vector2, _crit: bool = false, _attacker: Node = null) -> void:
	hits.append(amount)
	hp = maxi(0, hp - amount)
"""

var game: Node2D
var world: Node2D
var player: CharacterBody2D
var dummy_script: GDScript
var _now := 0.0
## Where the body art was before the last manual step: followers moved to it on the engine's tick.
var _followed := Vector2.ZERO
var _checks := 0
var _failures := 0

func _initialize() -> void:
	_run.call_deferred()
	create_timer(120.0).timeout.connect(func():
		printerr("[FAIL] verify_ninja_double_strike timed out")
		_cleanup()
		quit(1)
	)

func _check(ok: bool, context: String) -> void:
	_checks += 1
	if ok:
		print("  ok  %s" % context)
	else:
		_failures += 1
		printerr("[FAIL] %s" % context)

func _cleanup() -> void:
	if is_instance_valid(game):
		game.free()
	game = null
	Saves.delete_save()
	Saves.delete_account_save()

func _tick_to(sec: float) -> void:
	while _now < sec - 0.0001:
		await physics_frame
		_followed = (player.get("_sprite") as Node2D).global_position
		player._physics_process(DT)
		_now += DT

func _setup(gender: String) -> void:
	for e in get_nodes_in_group("enemies"):
		e.free()
	for c in (world.get("projectile_container") as Node).get_children():
		c.free()
	player.ui_modal_open = false
	player.call("set_character", "ninja", gender)
	player.level = 100
	player.job_tier = 4
	player.unlocked_skill_ids = JobSystem.expected_unlocked_skills("ninja", 4)
	player.equipment_slots["weapon"] = null
	player.call("select_slot", 0)
	player.call("recalculate_stats")
	player.hp = player.max_hp
	player.call("teleport_to", world.call("get_spawn_world_pos"))
	_now = 0.0

func _dummy(offset: Vector2) -> Node2D:
	var d := CharacterBody2D.new()
	d.set_script(dummy_script)
	(world.get("enemy_container") as Node).add_child(d)
	d.global_position = player.global_position + offset
	return d

func _cast(at: Vector2) -> bool:
	player.skill_caster.reset_all()
	player.skill_aim_override = at
	_now = 0.0
	return bool(player.call("try_cast_engine_slot", "q"))

func _arts() -> Array:
	return (world.get("projectile_container") as Node).get_children().filter(func(c: Node) -> bool:
		return not c.is_queued_for_deletion() and str(c.get("skill_id")) == "SK-NIN-01")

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

func _run() -> void:
	await process_frame
	var stamp := Time.get_ticks_usec()
	Saves.save_path = "user://verify_ninja_double_strike_%d.json" % stamp
	Saves.account_path = "user://verify_ninja_double_strike_account_%d.json" % stamp
	dummy_script = GDScript.new()
	dummy_script.source_code = DUMMY_SRC
	dummy_script.reload()

	_test_config()
	_test_frames()

	game = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	root.add_child(game)
	world = game.get_node("World")
	player = game.get_node("Player")
	for i in range(3):
		await physics_frame
	var rt: Variant = game.get("_respawn_timer")
	if rt is Timer:
		(rt as Timer).stop()
	game.call("switch_scene", "village_warrior")
	for i in range(3):
		await physics_frame
	player.set_physics_process(false)
	for bot in get_nodes_in_group("bots"):
		(bot as Node).set_physics_process(false)
	# Effects age on the engine clock: run it as fast as the DT steps the player takes.
	Engine.time_scale = DT * Engine.physics_ticks_per_second
	# One throw-away cast per gender first, so loading the art does not stall a measured one.
	for g: String in ["male", "female"]:
		_setup(g)
		var warm := _dummy(Vector2(50, 0))
		_cast(warm.global_position)
		await _tick_to(0.4)

	_test_dir4_mapping()
	await _test_runtime()
	await _test_shadow()
	await _test_fallback()

	Engine.time_scale = 1.0
	_cleanup()
	print("VERIFY_NINJA_DOUBLE_STRIKE %d checks, %d failures" % [_checks, _failures])
	quit(0 if _failures == 0 else 1)

func _test_config() -> void:
	var sk := SkillData.get_skill("SK-NIN-01")
	var m: Dictionary = sk.get("mechanics", {})
	_check(str(m.get("body_clip", "")) == "doublestrike" and bool(m.get("body_clip_4dir", false)), "SK-NIN-01 uses the 4-direction body clip doublestrike")
	var starts: Array = []
	var total := 0
	for ms: int in EXPECTED_MS:
		starts.append(total / 1000.0)
		total += ms
	var keys: Array = m.get("body_clip_frames", [])
	var keys_ok := keys.size() == 8
	for i in range(mini(8, keys.size())):
		keys_ok = keys_ok and int(keys[i][1]) == i and is_equal_approx(float(keys[i][0]), float(starts[i]))
	_check(keys_ok and total == 300, "body_clip_frames start frames 1-8 at 0/30/60/110/150/220/260/280 ms, 300 ms in all (%s)" % str(keys))
	var times: Array = m.get("hit_times_sec", [])
	_check(times.size() == 2 and is_equal_approx(float(times[0]), float(starts[2])) and is_equal_approx(float(times[1]), float(starts[5])),
		"stabs land as frame 3 (60 ms) and frame 6 (220 ms) start (%s)" % str(times))
	_check(is_equal_approx(float(m.get("recover_sec", 0.0)), 0.3), "motion ends at 0.3 s")
	_check(is_equal_approx(float(sk.get("damage_mult", 0.0)), 0.95) and int(sk.get("hits", 0)) == 2 and is_equal_approx(float(sk.get("range_px", 0.0)), 72.0) \
		and is_equal_approx(float(sk.get("cooldown_sec", 0.0)), 2.5), "numbers unchanged: 0.95x x 2, 72 px, CD 2.5 s")
	var cfg := WeaponHoldStyles.armed_set_for("ninja", "weapon_ninja_dagger")
	_check((cfg.get("skill_frames", []) as Array).has("res://assets/characters/v2/ninja/%s_dagger_doublestrike/sprite_frames.tres"), "ninja dagger set registers the doublestrike frames")

func _test_frames() -> void:
	var art: Node = root.get_node("PixelArt")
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

func _test_dir4_mapping() -> void:
	var bad: Array = []
	for deg: int in AIMS:
		var got := str(player.call("vec_to_dir4", Vector2.RIGHT.rotated(deg_to_rad(deg))))
		if got != AIMS[deg]:
			bad.append("%d->%s" % [deg, got])
	_check(bad.is_empty(), "diagonal aims pick the nearest of e/w/n/s (bad: %s)" % str(bad))

func _test_runtime() -> void:
	for g: String in ["male", "female"]:
		var bad: Array = []
		for deg: int in AIMS:
			_setup(g)
			var aim := Vector2.RIGHT.rotated(deg_to_rad(float(deg)))
			var target := _dummy(aim * 50.0)
			var sprite: AnimatedSprite2D = player.get("_sprite")
			var feet := player.global_position
			var step := SkillMotion.forward_dash_px(SkillData.get_skill("SK-NIN-01"))
			var look := [sprite.position, sprite.offset, sprite.scale]
			var want := "doublestrike_" + str(AIMS[deg])
			var log := []
			var arts := {}
			if not _cast(target.global_position):
				bad.append("%d: cast refused" % deg)
				continue
			for p: Array in PROBES:
				await _tick_to(float(p[0]))
				var n := (target.get("hits") as Array).size()
				var want_hits := 0 if _now < 0.06 else (1 if _now < 0.22 else 2)
				if String(sprite.animation) != want or sprite.frame != int(p[1]) or n != want_hits:
					log.append("%.3f:%s/%d hits %d" % [_now, String(sprite.animation), sprite.frame, n])
				var moved := player.global_position - feet
				if moved.length() > step + 0.01 or absf(moved.cross(aim)) > 0.01 or moved.dot(aim) < 0.0 or [sprite.position, sprite.offset, sprite.scale] != look:
					log.append("%.3f moved" % _now)
				for c: Node2D in _arts():
					if not arts.has(c.get_instance_id()): # where it appeared, and where the player was then
						arts[c.get_instance_id()] = [str(c.get("entry_name")), str(c.get("_clip_id")), c.global_position, _followed]
			var flashes := 0
			var backs := 0
			for art: Array in arts.values():
				match art[0]:
					"hit":
						flashes += 1
						if art[2].distance_to(target.global_position + Vector2(0, -12)) > 0.5:
							log.append("hit flash off the enemy (%s)" % str(art[2] - target.global_position))
					"back":
						backs += 1
						if art[1] != "back_" + str(AIMS[deg]) or art[2].distance_to(art[3]) > 0.5:
							log.append("%s at %s" % [art[1], str(art[2] - art[3])])
					_:
						log.append("old %s art" % art[0])
			if flashes != 2 or backs != 1:
				log.append("%d hit flashes, %d backgrounds" % [flashes, backs])
			await _tick_to(0.32)
			if not String(sprite.animation).begins_with("idle_"):
				log.append("ends on %s" % String(sprite.animation))
			if not log.is_empty():
				bad.append("%d deg: %s" % [deg, ", ".join(log)])
		_check(bad.is_empty(), "%s: Q plays doublestrike_<nearest of e/w/n/s> on time for 12 aims, stabs at 0.06/0.22 s, feet step in only along the aim, scale fixed, back_<dir> on the body, both hit flashes on the enemy (bad: %s)" % [g, str(bad)])

func _test_shadow() -> void:
	_setup("male")
	var sprite: AnimatedSprite2D = player.get("_sprite")
	var shadow: AnimatedSprite2D = player.get("_shadow_clone")
	player.skill_caster.reset_all()
	_now = 0.0
	_check(bool(player.call("try_cast_engine_slot", "w")), "W casts the shadow")
	await _tick_to(0.3)
	var target := _dummy(Vector2(50, 0))
	_cast(target.global_position)
	await _tick_to(0.05)
	var lagged := String(sprite.animation) == "doublestrike_e" and not String(shadow.animation).begins_with("doublestrike_")
	await _tick_to(0.16)
	_check(lagged and String(shadow.animation) == "bunshin_e", "W shadow leaps in bunshin_<dir> from the stab on, with its delayed blows")
	await _tick_to(0.5)
	player.skill_executor.shadow_left = 0.0

func _test_fallback() -> void:
	_setup("male")
	var sprite: AnimatedSprite2D = player.get("_sprite")
	var cfg := WeaponHoldStyles.armed_set_for("ninja", "weapon_ninja_dagger")
	var full := sprite.sprite_frames
	sprite.sprite_frames = ResourceLoader.load(str(cfg["frames"]) % "male", "", ResourceLoader.CACHE_MODE_IGNORE) as SpriteFrames
	var target := _dummy(Vector2(50, 0))
	_cast(target.global_position)
	await _tick_to(0.085)
	_check(String(sprite.animation) == "attack_e" and sprite.frame == 3 and (target.get("hits") as Array).size() == 1,
		"without doublestrike art, Q falls back to the old attack_<dir> keys and still stabs at 0.06 s")
	await _tick_to(0.32)
	sprite.sprite_frames = full
