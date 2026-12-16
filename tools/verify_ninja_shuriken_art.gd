extends SceneTree

## Verifies the approved 8-direction ninja shuriken throw art (male & female, 96 frames) and its
## SK-NIN-03 wiring: only frames 3-4 are new, frame 5 equals frame 2, and frame 4 releases the
## shuriken at 0.08 s. Since DEC-345 the throw only plays e/w/n/s: a diagonal aim takes the nearest.

const JobSystem = preload("res://scripts/core/job_system.gd")
const SkillData = preload("res://scripts/skills/skill_data.gd")
const WeaponHoldStyles = preload("res://scripts/equipment/weapon_hold_styles.gd")
const Saves = preload("res://scripts/save_manager.gd")

const DT := 1.0 / 60.0
const DIRS8: Array[String] = ["e", "se", "s", "sw", "w", "nw", "n", "ne"]
const EXPECTED_MS: Array[int] = [30, 25, 25, 60, 50, 50]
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
var _checks := 0
var _failures := 0

func _initialize() -> void:
	_run.call_deferred()
	create_timer(90.0).timeout.connect(func():
		printerr("[FAIL] verify_ninja_shuriken_art timed out")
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
		player._physics_process(DT)
		_now += DT

func _setup(gender: String = "male") -> void:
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

func _cast(slot: String, at: Vector2) -> bool:
	player.skill_caster.reset_all()
	player.skill_aim_override = at
	_now = 0.0
	return bool(player.call("try_cast_engine_slot", slot))

func _projectiles() -> Array:
	return (world.get("projectile_container") as Node).get_children().filter(func(c: Node) -> bool:
		return not c.is_queued_for_deletion() and str(c.get("mode")) == "projectile")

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
	Saves.save_path = "user://verify_ninja_shuriken_art_%d.json" % stamp
	Saves.account_path = "user://verify_ninja_shuriken_art_account_%d.json" % stamp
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

	await _test_runtime_all_dirs()
	await _test_scope_and_fallback()

	_cleanup()
	print("VERIFY_NINJA_SHURIKEN_ART %d checks, %d failures" % [_checks, _failures])
	quit(0 if _failures == 0 else 1)

func _test_config() -> void:
	var sk := SkillData.get_skill("SK-NIN-03")
	var m: Dictionary = sk.get("mechanics", {})
	var times: Array = m.get("hit_times_sec", [])
	var frames: Array = m.get("body_frames", [])
	_check(str(m.get("body_clip", "")) == "shuriken", "SK-NIN-03 uses body_clip=shuriken")
	_check(times.size() == 1 and is_equal_approx(float(times[0]), 0.08), "SK-NIN-03 releases shuriken at 0.08 s (%s)" % str(times))
	_check(is_equal_approx(float(m.get("recover_sec", 0.0)), 0.24), "SK-NIN-03 recover_sec is 0.24 s")
	var frame4_at := -1.0
	for pair: Variant in frames:
		if pair is Array and pair.size() >= 2 and int(pair[1]) == 3:
			frame4_at = float(pair[0])
	_check(is_equal_approx(frame4_at, 0.08), "SK-NIN-03 body_frames shows frame 4 (index 3) at 0.08 s (got %.3f)" % frame4_at)
	var cfg := WeaponHoldStyles.armed_set_for("ninja", "weapon_ninja_dagger")
	var sf_list: Array = cfg.get("skill_frames", [])
	_check(sf_list.has("res://assets/characters/v2/ninja/%s_dagger_shuriken/sprite_frames.tres"), "ninja armed set registers shuriken skill_frames")

func _test_frames() -> void:
	var art: Node = root.get_node("PixelArt")
	var cfg := WeaponHoldStyles.armed_set_for("ninja", "weapon_ninja_dagger")
	for g: String in ["male", "female"]:
		var sf: SpriteFrames = art.get_armed_sprite_frames(cfg["frames"], g, cfg["skill_frames"])
		var plain: SpriteFrames = ResourceLoader.load(str(cfg["frames"]) % g, "", ResourceLoader.CACHE_MODE_IGNORE) as SpriteFrames
		_check(sf != null and plain != null, "%s: ninja dagger + shuriken SpriteFrames load" % g)
		if sf == null or plain == null:
			continue
		var bad_meta: Array = []
		var bad_f5: Array = []
		var bad_diff: Array = []
		for d: String in DIRS8:
			var anim := "shuriken_" + d
			if not sf.has_animation(anim) or sf.get_frame_count(anim) != 6 or sf.get_animation_loop(anim):
				bad_meta.append(anim)
				continue
			for i in range(6):
				var tex := sf.get_frame_texture(anim, i)
				var ms := roundi(sf.get_frame_duration(anim, i) / sf.get_animation_speed(anim) * 1000.0)
				var want_path := "res://assets/characters/v2/ninja/%s_dagger_shuriken/%s_%d.png" % [g, anim, i]
				if tex == null or tex.get_size() != Vector2(110, 99) or ms != EXPECTED_MS[i] or tex.resource_path != want_path:
					bad_meta.append("%s_%d" % [anim, i])
			if not _same_image(sf.get_frame_texture(anim, 4), sf.get_frame_texture(anim, 1)):
				bad_f5.append(d)
			var atk := "attack_" + d
			for keep_idx: int in [0, 1, 5]:
				if not _same_image(sf.get_frame_texture(anim, keep_idx), plain.get_frame_texture(atk, keep_idx)):
					bad_diff.append("%s_keep_%d" % [d, keep_idx])
			for new_idx: int in [2, 3]:
				if _same_image(sf.get_frame_texture(anim, new_idx), plain.get_frame_texture(atk, new_idx)):
					bad_diff.append("%s_same_%d" % [d, new_idx])
		_check(bad_meta.is_empty(), "%s: 8 shuriken dirs x 6 frames, 110x99, 30/25/25/60/50/50 ms (bad: %s)" % [g, str(bad_meta)])
		_check(bad_f5.is_empty(), "%s: frame 5 equals frame 2 in all 8 dirs (mismatch: %s)" % [g, str(bad_f5)])
		_check(bad_diff.is_empty(), "%s: only frames 3-4 are new; frames 1/2/6 match dagger attack (bad: %s)" % [g, str(bad_diff)])

func _test_runtime_all_dirs() -> void:
	for g: String in ["male", "female"]:
		var bad: Array = []
		for k in range(8):
			_setup(g)
			var dir_vec := Vector2.RIGHT.rotated(TAU * k / 8.0)
			var target := _dummy(dir_vec * 120.0)
			var sprite: AnimatedSprite2D = player.get("_sprite")
			var want := "shuriken_" + str(player.call("vec_to_dir4", dir_vec))
			var ok := _cast("e", target.global_position)
			ok = ok and sprite.animation == want and sprite.frame == 0 and _projectiles().is_empty()
			await _tick_to(0.065)
			ok = ok and sprite.animation == want and sprite.frame == 2 and _projectiles().is_empty()
			await _tick_to(0.085)
			ok = ok and sprite.animation == want and sprite.frame == 3 and _projectiles().size() == 1
			await _tick_to(0.15)
			ok = ok and sprite.animation == want and sprite.frame == 4
			await _tick_to(0.20)
			ok = ok and sprite.animation == want and sprite.frame == 5
			await _tick_to(0.27)
			ok = ok and String(sprite.animation).begins_with("idle_")
			if not ok:
				bad.append("%s(anim=%s,f=%d,proj=%d)" % [want, String(sprite.animation), sprite.frame, _projectiles().size()])
		_check(bad.is_empty(), "%s: E plays shuriken_<nearest of e/w/n/s> for all 8 aims and releases on frame 4 at 0.08 s (bad: %s)" % [g, str(bad)])

func _test_scope_and_fallback() -> void:
	var sprite: AnimatedSprite2D = player.get("_sprite")
	for slot: String in ["q", "r"]:
		_setup("male")
		var target := _dummy(Vector2(60, 0))
		_cast(slot, target.global_position)
		var used_shuriken := String(sprite.animation).begins_with("shuriken_")
		for _i in range(20):
			await _tick_to(_now + DT)
			used_shuriken = used_shuriken or String(sprite.animation).begins_with("shuriken_")
		_check(not used_shuriken, "ninja %s does not play shuriken clip" % slot.to_upper())

	_setup("male")
	player.skill_executor.shadow_left = 60.0
	await _tick_to(0.15)
	var shadow_clone: AnimatedSprite2D = player.get("_shadow_clone")
	var shadow_target := _dummy(Vector2(120, 0))
	_cast("e", shadow_target.global_position)
	await _tick_to(0.05)
	var lagged_at_start := String(sprite.animation) == "shuriken_e" and not String(shadow_clone.animation).begins_with("shuriken_")
	await _tick_to(0.16)
	var echoes_shuriken := String(shadow_clone.animation) == "shuriken_e"
	_check(lagged_at_start and echoes_shuriken, "W shadow clone lags shuriken_<dir> by ~0.10 s instead of mirroring immediately")
	player.skill_executor.shadow_left = 0.0

	_setup("male")
	var cfg := WeaponHoldStyles.armed_set_for("ninja", "weapon_ninja_dagger")
	var full := sprite.sprite_frames
	sprite.sprite_frames = ResourceLoader.load(str(cfg["frames"]) % "male", "", ResourceLoader.CACHE_MODE_IGNORE) as SpriteFrames
	var target := _dummy(Vector2(120, 0))
	_cast("e", target.global_position)
	await _tick_to(0.085)
	_check(String(sprite.animation) == "attack_e" and sprite.frame == 3 and _projectiles().size() == 1,
		"without shuriken clip, E falls back to attack_<dir> and still releases on frame 4 at 0.08 s")
	sprite.sprite_frames = full
