extends SceneTree

## Verifies the polished lancer skills (DEC-347), male & female, e/w/n/s only:
##   Q 突刺 pierce_<dir> 300 ms, hit at 120 ms; cyan back_<dir> + afterimages, hit flash on each enemy
##   W 霸王槍 overlord_<dir> 1200 ms, the charge is full and hits at 1000 ms; gold back_<dir> + afterimages
##   E 龍捲風 tornado_<dir> 400 ms, the column rises at 100 ms and hits every 500 ms, 20 times
##   R 槍連擊 rush_<dir> 180 ms a round, hit at 60 ms; red back_<dir> + afterimages every round
## One cast is all new or all old; diagonal aims take the nearest direction; sprite offset and scale
## never move, the feet only with a dash of the motion (DEC-361).
## DEC-361 motion poses, shown in place of some frames (POSES): piercestretch (Q lunge),
## overlordcharge x2 (W crouch), tornadosummon x2 + tornadofloat x2 (E), rushalt x2 (every 2nd R round).
## Runs everything by default; `-- --part=1` (per-gender casts) or `-- --part=2` (snapshot, multi
## target, tornado cleanup, fallbacks) runs half, for machines where one run does not fit a time cap.

const JobSystem = preload("res://scripts/core/job_system.gd")
const SkillData = preload("res://scripts/skills/skill_data.gd")
const SkillVfx = preload("res://scripts/skills/skill_vfx.gd")
const WeaponHoldStyles = preload("res://scripts/equipment/weapon_hold_styles.gd")
const Saves = preload("res://scripts/save_manager.gd")

const DT := 0.005
const DIRS4: Array[String] = ["e", "w", "n", "s"]
const GENDERS: Array[String] = ["male", "female"]
## Body clip -> per-frame ms of 交付規格_2026-12-16.md.
const CLIP_MS: Dictionary = {
	"pierce": [40, 40, 40, 60, 60, 60],
	"overlord": [100, 150, 750, 80, 60, 60],
	"tornado": [50, 50, 180, 40, 40, 40],
	"rush": [20, 20, 20, 40, 40, 40],
}
const SKILL_CLIP: Dictionary = {"SK-LAN-01": "pierce", "SK-LAN-02": "overlord", "SK-LAN-03": "tornado", "SK-LAN-04": "rush"}
## Body shown over a cast (DEC-361): [start ms, clip, frame], ...; it ends with the clip (CLIP_MS).
## "rushalt" is the other stab every second R round.
const POSES: Dictionary = {
	"pierce": [[0, "pierce", 0], [40, "pierce", 1], [80, "piercestretch", 0], [120, "pierce", 3], [180, "pierce", 4], [240, "pierce", 5]],
	"overlord": [[0, "overlord", 0], [100, "overlord", 1], [250, "overlordcharge", 0], [600, "overlordcharge", 1], [1000, "overlord", 3], [1080, "overlord", 4], [1140, "overlord", 5]],
	"tornado": [[0, "tornadosummon", 0], [50, "tornadosummon", 1], [100, "tornadofloat", 0], [190, "tornadofloat", 1], [280, "tornado", 3], [320, "tornado", 4], [360, "tornado", 5]],
	"rush": [[0, "rush", 0], [20, "rush", 1], [40, "rush", 2], [60, "rush", 3], [100, "rush", 4], [140, "rush", 5]],
	"rushalt": [[0, "rushalt", 0], [60, "rushalt", 1], [120, "rush", 4], [150, "rush", 5]],
}
## DEC-361 pose clips and their frame counts (e/w/n/s, male and female).
const POSE_CLIPS: Dictionary = {"piercestretch": 1, "overlordcharge": 2, "tornadosummon": 2, "tornadofloat": 2, "rushalt": 2}
## Skill -> background frame ms (W: 20 x 50 ms charge, 10 x 20 ms release).
const BACK_MS: Dictionary = {
	"SK-LAN-01": [20, 20, 20, 20, 20, 20, 20, 20, 20, 20, 20, 20, 20, 20, 20],
	"SK-LAN-02": [50, 50, 50, 50, 50, 50, 50, 50, 50, 50, 50, 50, 50, 50, 50, 50, 50, 50, 50, 50, 20, 20, 20, 20, 20, 20, 20, 20, 20, 20],
	"SK-LAN-03": [50, 50, 50, 50, 50, 50, 50, 50, 50, 50],
	"SK-LAN-04": [20, 20, 20, 20, 20, 20, 20, 20, 20],
}
## Diagonal aims (degrees, +y down) and the direction they must pick.
const DIAGONALS: Dictionary = {30: "e", 60: "s", 135: "w", 225: "w", 240: "n", 315: "e"}
const DUMMY_SRC := """extends CharacterBody2D
var hp: int = 1000000
var evasion: int = 0
var invincible := false
var hits: Array[int] = []
var hit_at: Array[float] = []
var crits: Array[bool] = []
func _ready() -> void:
	add_to_group("enemies")
	collision_layer = 0
	collision_mask = 0
func get_combat_stats(_lv: int = -1) -> Dictionary:
	return {"level": 1, "defense": 0, "evasion": evasion, "crit_resist": 0.0, "hp": hp, "invincible": invincible}
func take_damage(amount: int, _kb: Vector2, _crit: bool = false, _attacker: Node = null) -> void:
	hits.append(amount)
	crits.append(_crit)
	hit_at.append(float(get_meta("now", 0.0)))
	hp = maxi(0, hp - amount)
"""

var game: Node2D
var world: Node2D
var player: CharacterBody2D
var dummy_script: GDScript
var _now := 0.0
## Step of _tick_to(): DT, or 1/60 s for the R rounds that do not divide evenly.
var _dt := DT
var _checks := 0
var _failures := 0
## Every SkillVfx seen since the last _setup(): instance id -> [skill, entry, clip, position, sec].
var _seen: Dictionary = {}
## Middle of the strike layer (back) of `_track` on screen, every tick: [sec, world position].
var _track := ""
var _blade: Array = []
var _part := 0

func _initialize() -> void:
	_run.call_deferred()
	create_timer(600.0).timeout.connect(func():
		printerr("[FAIL] verify_lancer_skills_polish timed out")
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

func _live_arts(sid: String, entry: String) -> Array:
	return (world.get("projectile_container") as Node).get_children().filter(func(c: Node) -> bool:
		return not c.is_queued_for_deletion() and str(c.get("skill_id")) == sid and str(c.get("entry_name")) == entry)

func _record() -> void:
	for e in get_nodes_in_group("enemies"):
		(e as Node).set_meta("now", _now)
	for c: Node in (world.get("projectile_container") as Node).get_children():
		if c.is_queued_for_deletion():
			continue
		var sid := str(c.get("skill_id"))
		if _track != "" and sid == _track and str(c.get("entry_name")) == "back":
			_blade.append([_now, (c as Node2D).global_position + c.call("art_centre")])
		if str(c.get("mode")) == "flash" and not _seen.has(c.get_instance_id()):
			_seen[c.get_instance_id()] = ["vector", "flash_" + str(c.get("flash_shape")), "", (c as Node2D).global_position, _now]
		if c is Node2D and sid.begins_with("SK-LAN") and not _seen.has(c.get_instance_id()):
			_seen[c.get_instance_id()] = [sid, str(c.get("entry_name")), str(c.get("_clip_id")), (c as Node2D).global_position, _now]

func _tick_to(sec: float) -> void:
	while _now < sec - 0.0001:
		await physics_frame
		_now += _dt
		_record() # before the step, so a hit in this step is stamped with its own time
		player._physics_process(_dt)
		_record()

func _setup(gender: String) -> void:
	for e in get_nodes_in_group("enemies"):
		e.free()
	for c in (world.get("projectile_container") as Node).get_children():
		c.free()
	player.ui_modal_open = false
	player.skill_hold_override = false
	player.call("set_character", "lancer", gender)
	player.level = 100
	player.job_tier = 4
	player.unlocked_skill_ids = JobSystem.expected_unlocked_skills("lancer", 4)
	player.equipment_slots["weapon"] = null
	player.slots[1] = {}
	player.call("select_slot", 0)
	player.call("recalculate_stats")
	player.hp = player.max_hp
	player.set("_is_dead", false)
	player.set("_death_timer", 0.0)
	player.call("_apply_character_frames", true)
	player.call("teleport_to", world.call("get_spawn_world_pos"))
	_now = 0.0
	_seen.clear()
	_blade.clear()
	_track = ""

func _dummy(offset: Vector2) -> Node2D:
	var d := CharacterBody2D.new()
	d.set_script(dummy_script)
	(world.get("enemy_container") as Node).add_child(d)
	d.global_position = player.global_position + offset
	return d

func _cast(slot: String, at: Vector2, automatic := false) -> bool:
	player.skill_caster.reset_all()
	player.skill_aim_override = at
	_now = 0.0
	return bool(player.call("try_cast_engine_slot", slot, automatic))

## Second press of R: asks the toggled thrusts to stop.
func _press_r() -> bool:
	return bool(player.call("try_cast_engine_slot", "r"))

func _arts(sid: String, entry: String) -> Array:
	return _seen.values().filter(func(a: Array) -> bool: return a[0] == sid and a[1] == entry)

func _centre() -> Vector2:
	return player.global_position + (player.get("_sprite") as Node2D).position

static func _chest(e: Node2D) -> Vector2:
	return e.global_position + Vector2(0, -12)

static func _starts(ms: Array) -> Array:
	var out: Array = [0]
	for v: int in ms:
		out.append(int(out.back()) + v)
	return out

## Lowest row with at least 4 opaque pixels: the boots (a lowered spear tip is narrower).
static func _feet_row(tex: Texture2D) -> int:
	var img := tex.get_image()
	img.decompress()
	for y in range(img.get_height() - 1, -1, -1):
		var n := 0
		for x in range(img.get_width()):
			if img.get_pixel(x, y).a > 0.16:
				n += 1
		if n >= 4:
			return y
	return -1

func _run() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--part="):
			_part = int(arg.substr(7))
	await process_frame
	var stamp := Time.get_ticks_usec()
	Saves.save_path = "user://verify_lancer_skills_polish_%d.json" % stamp
	Saves.account_path = "user://verify_lancer_skills_polish_account_%d.json" % stamp
	dummy_script = GDScript.new()
	dummy_script.source_code = DUMMY_SRC
	dummy_script.reload()

	_test_config()
	_test_frames()
	_test_vfx_clips()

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
	for g: String in GENDERS: # a throw-away cast of each, so loading the art does not stall a measured one
		for slot: String in ["q", "w", "e", "r"]:
			_setup(g)
			var warm := _dummy(Vector2(60, 0))
			_cast(slot, warm.global_position)
			await _tick_to(1.3)
			if slot == "r":
				_press_r()
			await _tick_to(1.35)

	if _part != 2:
		_test_dir4()
		for g: String in GENDERS:
			await _test_q(g)
			await _test_w(g)
			await _test_e(g)
			await _test_r(g)
			await _test_r_at_60hz(g)
			await _test_r_toggle(g)
	if _part != 1:
		await _test_q_snapshot()
		await _test_multi_target()
		await _test_tornado_cleanup()
		await _test_art_on_body()
		await _test_fallbacks()

	Engine.time_scale = 1.0
	_cleanup()
	print("VERIFY_LANCER_SKILLS_POLISH %d checks, %d failures" % [_checks, _failures])
	quit(0 if _failures == 0 else 1)

## Config keys [[sec, frame(, clip)], ...] of body clip `main` show exactly `poses`.
func _keys_match(keys: Array, poses: Array, main: String) -> bool:
	if keys.size() != poses.size():
		return false
	for i in range(keys.size()):
		var key: Array = keys[i]
		var clip := str(key[2]) if key.size() > 2 else main
		if clip != poses[i][1] or int(key[1]) != int(poses[i][2]) or not is_equal_approx(float(key[0]) * 1000.0, float(poses[i][0])):
			return false
	return true

func _test_config() -> void:
	for sid: String in SKILL_CLIP:
		var m: Dictionary = SkillData.get_skill(sid).get("mechanics", {})
		var clip: String = SKILL_CLIP[sid]
		_check(str(m.get("body_clip", "")) == clip and bool(m.get("body_clip_4dir", false)) and _keys_match(m.get("body_clip_frames", []), POSES[clip], clip)
			and is_equal_approx(float(m.get("body_clip_sec", 0)) * 1000.0, float(_starts(CLIP_MS[clip]).back())),
			"%s: %s_<e|w|n|s> shows %s, %d ms" % [sid, clip, str(POSES[clip]), _starts(CLIP_MS[clip]).back()])
	_check(_keys_match(SkillData.get_skill("SK-LAN-04")["mechanics"].get("body_clip_frames_alt", []), POSES["rushalt"], "rush"),
		"SK-LAN-04: every second round shows %s" % str(POSES["rushalt"]))
	var q: Dictionary = SkillData.get_skill("SK-LAN-01")
	var w: Dictionary = SkillData.get_skill("SK-LAN-02")
	var e: Dictionary = SkillData.get_skill("SK-LAN-03")
	var r: Dictionary = SkillData.get_skill("SK-LAN-04")
	_check(q["mechanics"].get("hit_times_sec") == [0.12] and _starts(CLIP_MS["pierce"])[3] == 120, "Q: the thrust lands at 120 ms, as frame 4 starts")
	_check(is_equal_approx(float(w["charge_sec"]), 1.0) and _starts(CLIP_MS["overlord"])[3] == 1000 and _starts(BACK_MS["SK-LAN-02"])[20] == 1000,
		"W: the charge is full at 1000 ms, as the strike frame and the burst start")
	_check(e["mechanics"].get("hit_times_sec") == [0.1] and is_equal_approx(float(e["tick_interval_sec"]), 0.5) and int(e["mechanics"].get("total_ticks", 0)) == 20 and is_equal_approx(float(e["duration_sec"]), 10.0),
		"E: the column rises at 100 ms, then hits every 500 ms, 20 times")
	_check(r["mechanics"].get("hit_times_sec") == [0.06] and is_equal_approx(float(r["tick_interval_sec"]), 0.18) and _starts(CLIP_MS["rush"])[3] == 60,
		"R: a round every 180 ms, its stab at 60 ms as frame 4 starts")
	var numbers := [[q, 1.5, 1.25, 130.0], [w, 3.0, 4.0, 150.0], [e, 0.55, 5.5, 300.0], [r, 0.85, 3.0, 120.0]]
	var bad: Array = []
	for n: Array in numbers:
		var sk: Dictionary = n[0]
		if not (is_equal_approx(float(sk["damage_mult"]), n[1]) and is_equal_approx(float(sk["cooldown_sec"]), n[2]) and is_equal_approx(float(sk["range_px"]), n[3])):
			bad.append(sk["id"])
	_check(bad.is_empty() and is_equal_approx(float(q["mechanics"]["length_px"]), 130.0) and is_equal_approx(float(q["mechanics"]["width_px"]), 44.0)
		and is_equal_approx(float(e["radius_px"]), 64.0) and is_equal_approx(float(e["dot_mult_per_tick"]), 0.55) and is_equal_approx(float(r["max_channel_sec"]), 5.0)
		and is_equal_approx(float(r["mechanics"]["length_px"]), 120.0), "damage and ranges unchanged, cooldowns halved (DEC-370) (bad: %s)" % str(bad))

func _test_frames() -> void:
	var art: Node = root.get_node("PixelArt")
	# This checks the files of the normal set; verify_hd_character compares the 2x set with it (DEC-386).
	art.hd_art = {"characters": false}
	for icon: String in ["weapon_lancer_lance", "weapon_lancer_spear"]:
		var cfg := WeaponHoldStyles.armed_set_for("lancer", icon)
		_check(str(cfg.get("name", "")) == "spear" and (cfg.get("skill_frames", []) as Array).size() == 9, "%s uses the spear set with the four skill clips and five pose clips" % icon)
	var cfg := WeaponHoldStyles.armed_set_for("lancer", "weapon_lancer_lance")
	for g: String in GENDERS:
		var sf: SpriteFrames = art.get_armed_sprite_frames(cfg["frames"], g, cfg["skill_frames"])
		_check(sf != null, "%s: lancer spear SpriteFrames with all skill clips load" % g)
		if sf == null:
			continue
		var bad: Array = []
		for clip: String in CLIP_MS:
			var ms: Array = CLIP_MS[clip]
			for d: String in DIRS4:
				var anim := "%s_%s" % [clip, d]
				if not sf.has_animation(anim) or sf.get_frame_count(anim) != ms.size() or sf.get_animation_loop(anim):
					bad.append(anim)
					continue
				var feet := _feet_row(sf.get_frame_texture("walk_" + d, 0))
				for i in range(ms.size()):
					var tex := sf.get_frame_texture(anim, i)
					var got := roundi(sf.get_frame_duration(anim, i) / sf.get_animation_speed(anim) * 1000.0)
					if tex == null or tex.get_size() != Vector2(110, 99) or got != int(ms[i]):
						bad.append("%s_%d" % [anim, i])
					elif absi(_feet_row(tex) - feet) > 1:
						bad.append("%s_%d feet %d vs walk %d" % [anim, i, _feet_row(tex), feet])
			for d8: String in ["ne", "nw", "se", "sw"]:
				if sf.has_animation("%s_%s" % [clip, d8]):
					bad.append("%s_%s exists" % [clip, d8])
		_check(bad.is_empty(), "%s: pierce/overlord/tornado/rush e/w/n/s only, spec frame times, 110x99, feet on the walk line (bad: %s)" % [g, str(bad)])
		var bad_pose: Array = []
		for clip: String in POSE_CLIPS:
			for d: String in DIRS4:
				var anim := "%s_%s" % [clip, d]
				if not sf.has_animation(anim) or sf.get_frame_count(anim) != int(POSE_CLIPS[clip]):
					bad_pose.append(anim)
					continue
				var feet := _feet_row(sf.get_frame_texture("walk_" + d, 0))
				for i in range(sf.get_frame_count(anim)):
					var tex := sf.get_frame_texture(anim, i)
					if tex == null or tex.get_size() != Vector2(110, 99):
						bad_pose.append("%s_%d" % [anim, i])
					elif clip != "tornadofloat" and clip != "piercestretch" and absi(_feet_row(tex) - feet) > 1:
						bad_pose.append("%s_%d feet %d vs walk %d" % [anim, i, _feet_row(tex), feet])
			for d8: String in ["ne", "nw", "se", "sw"]:
				if sf.has_animation("%s_%s" % [clip, d8]):
					bad_pose.append("%s_%s exists" % [clip, d8])
		_check(bad_pose.is_empty(), "%s: DEC-361 poses %s e/w/n/s only, 110x99, standing feet on the walk line (bad: %s)" % [g, str(POSE_CLIPS), str(bad_pose)])
	art.hd_art = {} # as configured

func _test_vfx_clips() -> void:
	for sid: String in SKILL_CLIP:
		var bad: Array = []
		var ghost_starts := _starts(CLIP_MS[SKILL_CLIP[sid]])
		var back_starts := _starts(BACK_MS[sid])
		for d: String in DIRS4:
			var b := SkillVfx.get_clip(sid, "back_" + d)
			var b_starts: Array = (b.get("starts_ms", []) as Array).map(func(v: Variant) -> int: return int(v))
			var b_ok: bool = int(b.get("frames", 0)) == BACK_MS[sid].size() and (b_starts == back_starts if not b_starts.is_empty() else int(b.get("frame_ms", 0)) == int(BACK_MS[sid][0]))
			if not b_ok or not SkillVfx.has_entry(sid, "back", "back_" + d):
				bad.append("back_" + d)
			for g: String in GENDERS:
				var name := "ghost_%s_%s" % [g, d]
				var c := SkillVfx.get_clip(sid, name)
				if int(c.get("frames", 0)) != 6 or (c.get("starts_ms", []) as Array).map(func(v: Variant) -> int: return int(v)) != ghost_starts or not SkillVfx.has_entry(sid, "ghost", name):
					bad.append(name)
		var h := SkillVfx.get_clip(sid, "hit")
		if int(h.get("frames", 0)) != 6 or int(h.get("frame_ms", 0)) != 20 or not SkillVfx.has_entry(sid, "hit", "hit"):
			bad.append("hit")
		_check(bad.is_empty(), "%s: back_<dir> x%d (%d ms), male/female ghosts x6 timed like the body, hit x6 at 20 ms (bad: %s)" % [sid, BACK_MS[sid].size(), back_starts.back(), str(bad)])

func _test_dir4() -> void:
	var bad: Array = []
	for deg: int in DIAGONALS:
		var got := str(player.call("vec_to_dir4", Vector2.RIGHT.rotated(deg_to_rad(float(deg)))))
		if got != DIAGONALS[deg]:
			bad.append("%d->%s" % [deg, got])
	_check(bad.is_empty(), "diagonal aims take the nearest of e/w/n/s (bad: %s)" % str(bad))

## The body shows POSES[`poses`] while body clip `clip` plays from `from` sec on, checked at the
## middle of each window. Sprite offset and scale stay put, and the feet too unless `still` is false
## (a dash of the motion moves them).
func _probe_clip(clip: String, d: String, log: Array, from: float = 0.0, poses: String = "", still: bool = true) -> void:
	var sprite: AnimatedSprite2D = player.get("_sprite")
	var feet := player.global_position
	var look := [sprite.position, sprite.offset, sprite.scale]
	var shown: Array = POSES[poses if poses != "" else clip]
	var end := float(_starts(CLIP_MS[clip]).back())
	for i in range(shown.size()):
		var next := float(shown[i + 1][0]) if i + 1 < shown.size() else end
		await _tick_to(from + (float(shown[i][0]) + next) * 0.0005)
		if String(sprite.animation) != "%s_%s" % [shown[i][1], d] or sprite.frame != int(shown[i][2]):
			log.append("%.3f: %s/%d, want %s_%s/%d" % [_now, String(sprite.animation), sprite.frame, shown[i][1], d, shown[i][2]])
		if (still and player.global_position != feet) or [sprite.position, sprite.offset, sprite.scale] != look:
			log.append("%.3f moved" % _now)

## Time the strike layer (art centre) first sits on `target`'s chest, -1 if never.
func _blade_on(target: Node2D) -> float:
	for b: Array in _blade:
		if (b[1] as Vector2).distance_to(_chest(target)) <= 0.5:
			return float(b[0])
	return -1.0

func _test_q(g: String) -> void:
	# [aim degrees, distance px]; 45 deg at 72 px is off the e/w/n/s line by 51 px.
	for case: Array in [[0, 90.0], [45, 72.0], [60, 100.0], [135, 80.0], [240, 80.0], [90, 60.0]]:
		_setup(g)
		var deg: int = case[0]
		var aim := Vector2.RIGHT.rotated(deg_to_rad(float(deg)))
		var d := str(player.call("vec_to_dir4", aim))
		var target := _dummy(aim * float(case[1]))
		var centre := _centre()
		_track = "SK-LAN-01"
		var log: Array = []
		if not _cast("q", target.global_position):
			_check(false, "%s Q %d deg: cast refused" % [g, deg])
			continue
		await _tick_to(0.115)
		if not (target.get("hits") as Array).is_empty():
			log.append("hit before 120 ms")
		await _tick_to(0.125)
		if (target.get("hits") as Array).size() != 1:
			log.append("%d hits at 120 ms" % (target.get("hits") as Array).size())
		await _tick_to(0.32)
		var backs := _arts("SK-LAN-01", "back")
		var ghosts := _arts("SK-LAN-01", "ghost")
		var hits := _arts("SK-LAN-01", "hit")
		if backs.size() != 1 or backs[0][2] != "back_" + d or (backs[0][3] as Vector2).distance_to(centre) > 0.5:
			log.append("back %s" % str(backs))
		if ghosts.size() != 1 or ghosts[0][2] != "ghost_%s_%s" % [g, d] or (ghosts[0][3] as Vector2).distance_to(centre) > 0.5:
			log.append("ghost %s" % str(ghosts))
		if hits.size() != 1 or (hits[0][3] as Vector2).distance_to(_chest(target)) > 0.5 or absf(float(hits[0][4]) - 0.12) > DT + 0.0001:
			log.append("hit flash %s" % str(hits))
		var on := _blade_on(target)
		if on < 0.12 - 0.0001 or on > 0.12 + DT + 0.0001:
			log.append("streamlines on the enemy at %.3f" % on)
		if not _arts("SK-LAN-01", "once").is_empty():
			log.append("old art")
		_check(log.is_empty(), "%s Q %d deg %d px (%s): hit at 120 ms, back_%s + ghost from the body, streamlines and hit flash on the enemy (bad: %s)" % [g, deg, int(case[1]), d, d, str(log)])

	# Body clip, feet and scale over the whole 300 ms.
	_setup(g)
	var t := _dummy(Vector2(0, -90))
	var log2: Array = []
	var from := player.global_position
	_cast("q", t.global_position)
	await _probe_clip("pierce", "n", log2, 0.0, "", false)
	await _tick_to(0.4)
	var step := player.global_position - from
	_check(log2.is_empty() and absf(step.x) < 0.01 and step.y < -4.0 and step.y >= -40.01,
		"%s Q: pierce_n with the stretch lunge at 80 ms, offset and scale fixed, the dash moves the feet up to 40 px toward the aim (moved %s, bad: %s)" % [g, str(step), str(log2)])

	# A thrust at nothing: no hit flash, the streamlines stay on the body.
	_setup(g)
	_track = "SK-LAN-01"
	_cast("q", player.global_position + Vector2(100, 0))
	await _tick_to(0.2)
	var last: Array = _blade.back() if not _blade.is_empty() else [0.0, Vector2.INF]
	var backs2 := _arts("SK-LAN-01", "back")
	_check(_arts("SK-LAN-01", "hit").is_empty() and backs2.size() == 1 and (last[1] as Vector2).distance_to(_centre()) < 60.0,
		"%s Q: a thrust at nothing draws no hit flash, only the streamlines along the facing at the body" % g)

func _test_w(g: String) -> void:
	for case: Array in [[0, 100.0], [45, 100.0], [180, 120.0], [270, 90.0]]:
		_setup(g)
		var deg: int = case[0]
		var aim := Vector2.RIGHT.rotated(deg_to_rad(float(deg)))
		var d := str(player.call("vec_to_dir4", aim))
		var target := _dummy(aim * float(case[1]))
		var centre := _centre()
		_track = "SK-LAN-02"
		var log: Array = []
		if not _cast("w", target.global_position):
			_check(false, "%s W %d deg: cast refused" % [g, deg])
			continue
		await _probe_clip("overlord", d, log, 0.0, "", false)
		await _tick_to(1.25)
		var at: Array = target.get("hit_at")
		if at.size() != 1 or absf(float(at[0]) - 1.0) > DT + 0.0001:
			log.append("hits at %s" % str(at))
		var backs := _arts("SK-LAN-02", "back")
		var ghosts := _arts("SK-LAN-02", "ghost")
		var hits := _arts("SK-LAN-02", "hit")
		if backs.size() != 1 or backs[0][2] != "back_" + d or (backs[0][3] as Vector2).distance_to(centre) > 0.5:
			log.append("back %s" % str(backs))
		if ghosts.size() != 1 or ghosts[0][2] != "ghost_%s_%s" % [g, d]:
			log.append("ghost %s" % str(ghosts))
		if hits.size() != 1 or (hits[0][3] as Vector2).distance_to(_chest(target)) > 0.5 or absf(float(hits[0][4]) - 1.0) > DT + 0.0001:
			log.append("hit flash %s" % str(hits))
		var on := _blade_on(target)
		if on < 1.0 - 0.0001 or on > 1.0 + DT + 0.0001:
			log.append("burst on the enemy at %.3f" % on)
		if not _arts("SK-LAN-02", "charge").is_empty() or not _arts("SK-LAN-02", "strike").is_empty():
			log.append("old art")
		_check(log.is_empty(), "%s W %d deg (%s): overlord_%s 1200 ms with feet fixed, charge full and hit at 1000 ms, back + ghost once, burst and hit flash on the enemy (bad: %s)" % [g, deg, d, d, str(log)])

	# An interrupted charge stops its glow, afterimages and body clip at once.
	_setup(g)
	var t := _dummy(Vector2(100, 0))
	_cast("w", t.global_position)
	await _tick_to(0.5)
	player.ui_modal_open = true
	await _tick_to(0.52)
	player.ui_modal_open = false
	var sprite: AnimatedSprite2D = player.get("_sprite")
	var stopped := _live_arts("SK-LAN-02", "back").is_empty() and _live_arts("SK-LAN-02", "ghost").is_empty() and not String(sprite.animation).begins_with("overlord")
	await _tick_to(1.3)
	_check(stopped and (t.get("hits") as Array).is_empty() and _arts("SK-LAN-02", "hit").is_empty(),
		"%s W: an interrupted charge drops its glow, afterimages and body clip, deals nothing, no hit flash" % g)

func _test_e(g: String) -> void:
	for deg: int in [0, 60, 135, 240]:
		_setup(g)
		var aim := Vector2.RIGHT.rotated(deg_to_rad(float(deg)))
		var d := str(player.call("vec_to_dir4", aim))
		var log: Array = []
		var target := _dummy(aim * 80.0)
		if not _cast("e", target.global_position):
			_check(false, "%s E %d deg: cast refused" % [g, deg])
			continue
		await _probe_clip("tornado", d, log, 0.0)
		var cols := _arts("SK-LAN-03", "back")
		var ghosts := _arts("SK-LAN-03", "ghost")
		if cols.size() != 1 or cols[0][2] != "back_" + d or float(cols[0][4]) < 0.1 - 0.0001 or float(cols[0][4]) > 0.1 + DT + 0.0001:
			log.append("column %s" % str(cols))
		if ghosts.size() != 1 or ghosts[0][2] != "ghost_%s_%s" % [g, d]:
			log.append("ghost %s" % str(ghosts))
		if not _arts("SK-LAN-03", "once").is_empty() or not _arts("SK-LAN-03", "loop").is_empty():
			log.append("old art")
		_check(log.is_empty(), "%s E %d deg (%s): tornado_%s 400 ms with feet fixed, column back_%s rises at 100 ms, one ghost (bad: %s)" % [g, deg, d, d, d, str(log)])

	# The whole 10 s: 20 hits every 500 ms from 600 ms on, each with its own hit flash on the enemy.
	_setup(g)
	var near := _dummy(Vector2(80, 0))
	_cast("e", near.global_position)
	var follow_ok := true
	for k in range(21):
		await _tick_to(0.6 + 0.5 * float(k) - 0.25)
		var cols := _live_arts("SK-LAN-03", "back")
		var fx: Array = (world.get("projectile_container") as Node).get_children().filter(func(c: Node) -> bool: return str(c.get("mode")) == "tornado" and not c.is_queued_for_deletion())
		if k < 20 and (cols.size() != 1 or fx.size() != 1 or (cols[0] as Node2D).global_position.distance_to((fx[0] as Node2D).global_position + (player.get("_sprite") as Node2D).position) > 0.5):
			follow_ok = false
	await _tick_to(10.9)
	var at: Array = near.get("hit_at")
	var want: Array = []
	for k in range(20):
		want.append(0.6 + 0.5 * float(k))
	var timing_ok := at.size() == 20
	for k in range(mini(20, at.size())):
		timing_ok = timing_ok and absf(float(at[k]) - float(want[k])) <= DT + 0.0001
	var flashes := _arts("SK-LAN-03", "hit").filter(func(h: Array) -> bool: return (h[3] as Vector2).distance_to(_chest(near)) <= 0.5)
	_check(timing_ok, "%s E: 20 hits at 600 ms + 500 ms each (got %d: %s)" % [g, at.size(), str(at.slice(0, 3))])
	_check(flashes.size() == 20 and _arts("SK-LAN-03", "hit").size() == 20, "%s E: a hit flash on the enemy for each of the 20 hits (%d)" % [g, flashes.size()])
	_check(follow_ok and _live_arts("SK-LAN-03", "back").is_empty(), "%s E: the column follows the tornado for its whole life and is gone after the last hit" % g)

func _test_r(g: String) -> void:
	for case: Array in [[0, 90.0], [45, 72.0], [90, 80.0], [270, 80.0], [180, 100.0]]:
		_setup(g)
		var deg: int = case[0]
		var aim := Vector2.RIGHT.rotated(deg_to_rad(float(deg)))
		var d := str(player.call("vec_to_dir4", aim))
		var target := _dummy(aim * float(case[1]))
		var log: Array = []
		if not _cast("r", target.global_position):
			_check(false, "%s R %d deg: cast refused" % [g, deg])
			continue
		_track = "SK-LAN-04"
		var centre := _centre()
		await _probe_clip("rush", d, log, 0.0)
		await _probe_clip("rush", d, log, 0.18, "rushalt")
		await _tick_to(0.5)
		var at: Array = target.get("hit_at")
		if at.size() != 3 or absf(float(at[0]) - 0.06) > DT + 0.0001 or absf(float(at[1]) - 0.24) > DT + 0.0001 or absf(float(at[2]) - 0.42) > DT + 0.0001:
			log.append("hits at %s" % str(at))
		var backs := _arts("SK-LAN-04", "back")
		var ghosts := _arts("SK-LAN-04", "ghost")
		if backs.size() != 3 or ghosts.size() != 3 or backs.any(func(b: Array) -> bool: return b[2] != "back_" + d or (b[3] as Vector2).distance_to(centre) > 0.5) \
				or ghosts.any(func(b: Array) -> bool: return b[2] != "ghost_%s_%s" % [g, d]):
			log.append("rounds back %d ghost %d" % [backs.size(), ghosts.size()])
		var hits := _arts("SK-LAN-04", "hit")
		if hits.size() != 3 or hits.any(func(h: Array) -> bool: return (h[3] as Vector2).distance_to(_chest(target)) > 0.5):
			log.append("hit flashes %s" % str(hits))
		var on := _blade_on(target)
		if on < 0.06 - 0.0001 or on > 0.06 + DT + 0.0001:
			log.append("streaks on the enemy at %.3f" % on)
		if not _arts("SK-LAN-04", "loop").is_empty():
			log.append("old art")
		_press_r()
		await _tick_to(0.52)
		if not _live_arts("SK-LAN-04", "back").is_empty() or not _live_arts("SK-LAN-04", "ghost").is_empty() or String((player.get("_sprite") as AnimatedSprite2D).animation).begins_with("rush"):
			log.append("art or body left after release")
		_check(log.is_empty(), "%s R %d deg (%s): rush_%s 180 ms rounds, stabs at 60/240/420 ms, back + ghost each round, streaks and hit flash on the enemy, all stop on the second press (bad: %s)" % [g, deg, d, d, str(log)])

## Two enemies hit in the same step, in either tree order: each gets its own hit flash, the cast's
## background and afterimages play once.
func _test_multi_target() -> void:
	for first_far: bool in [false, true]:
		_setup("male")
		var near := _dummy(Vector2(40, 0))
		var far := _dummy(Vector2(110, 0))
		if first_far:
			far.get_parent().move_child(far, near.get_index())
		_cast("q", far.global_position)
		await _tick_to(0.32)
		var miss: Array = []
		for e: Node2D in [near, far]:
			var on := _arts("SK-LAN-01", "hit").filter(func(h: Array) -> bool: return (h[3] as Vector2).distance_to(_chest(e)) < 0.5)
			if (e.get("hits") as Array).size() != 1 or on.size() != 1:
				miss.append("%s: %d hits, %d flashes" % ["near" if e == near else "far", (e.get("hits") as Array).size(), on.size()])
		if _arts("SK-LAN-01", "back").size() != 1 or _arts("SK-LAN-01", "ghost").size() != 1:
			miss.append("back %d ghost %d" % [_arts("SK-LAN-01", "back").size(), _arts("SK-LAN-01", "ghost").size()])
		_check(miss.is_empty(), "Q through two enemies (%s first): one flash each, one back and ghost (bad: %s)" % ["far" if first_far else "near", str(miss)])

	for south_first: bool in [false, true]:
		_setup("female")
		# The column rises 36 px east and stops on the nearer enemy: both stay inside its 64 px.
		var east := _dummy(Vector2(76, 0))
		var south := _dummy(Vector2(40, 40))
		if south_first:
			south.get_parent().move_child(south, east.get_index())
		_cast("e", east.global_position)
		await _tick_to(0.65)
		var miss2: Array = []
		for e: Node2D in [east, south]:
			var at: Array = e.get("hit_at")
			var on := _arts("SK-LAN-03", "hit").filter(func(h: Array) -> bool: return (h[3] as Vector2).distance_to(_chest(e)) < 0.5)
			if at.size() != 1 or absf(float(at[0]) - 0.6) > DT + 0.0001 or on.size() != 1:
				miss2.append("%s: hits %s, %d flashes" % ["east" if e == east else "south", str(at), on.size()])
		if _arts("SK-LAN-03", "back").size() != 1 or _arts("SK-LAN-03", "ghost").size() != 1:
			miss2.append("column %d ghost %d" % [_arts("SK-LAN-03", "back").size(), _arts("SK-LAN-03", "ghost").size()])
		_check(miss2.is_empty(), "E tick hitting enemies east and south (%s first): one flash on each, one column and ghost (bad: %s)" % ["south" if south_first else "east", str(miss2)])

## The 10 s column must not outlive its tornado or break when the player changes weapon, dies or
## leaves the map while it is up.
func _test_tornado_cleanup() -> void:
	var tornadoes := func() -> Array:
		return (world.get("projectile_container") as Node).get_children().filter(func(c: Node) -> bool: return str(c.get("mode")) == "tornado" and not c.is_queued_for_deletion())

	_setup("male")
	var t := _dummy(Vector2(80, 0))
	_cast("e", t.global_position)
	await _tick_to(1.0)
	player.slots[1] = {"id": "copper_sword", "count": 1}
	player.call("select_slot", 1)
	await _tick_to(3.0)
	var hits := (t.get("hits") as Array).size()
	var flashes := _arts("SK-LAN-03", "hit").size()
	_check(not bool(player.call("has_skill_clip", "tornado", "e")) and _live_arts("SK-LAN-03", "back").size() == 1 and (tornadoes.call() as Array).size() == 1 and hits == 5 and flashes == 5,
		"E: switching to a sword mid-tornado keeps one column and the cast's look on every hit (%d hits, %d flashes)" % [hits, flashes])

	# Death without a scene change: the caster's tornado, its art and its hits end with it. Hits land
	# at 0.6 and 1.1 s; the player dies at 1.0 s and the check runs past 1.1 and 1.6 s.
	for sword: bool in [false, true]:
		_setup("male")
		if sword:
			player.slots[1] = {"id": "copper_sword", "count": 1}
			player.call("select_slot", 1)
		t = _dummy(Vector2(80, 0))
		_cast("e", t.global_position)
		await _tick_to(1.0)
		var hits_before := (t.get("hits") as Array).size()
		var seen_before := _seen.size()
		player.base_shield.drain() # SHIELD-001: the blow must kill, not take a shield layer
		player.call("take_damage", player.hp + 999999, Vector2.ZERO, null)
		await _tick_to(1.7)
		var drawn_after: Array = _seen.values().slice(seen_before)
		var left: Array = (tornadoes.call() as Array) + _live_arts("SK-LAN-03", "back") + _live_arts("SK-LAN-03", "once") + _live_arts("SK-LAN-03", "loop")
		_check(bool(player.get("_is_dead")) and hits_before == 1 and (t.get("hits") as Array).size() == 1 and drawn_after.is_empty() and left.is_empty(),
			"E (%s look): dying stops the tornado, its column and its hits on the spot, no scene change needed (hits %d -> %d, new art %s, %d left)" % [
				"old" if sword else "new", hits_before, (t.get("hits") as Array).size(), str(drawn_after), left.size()])

	_setup("female")
	t = _dummy(Vector2(80, 0))
	_cast("e", t.global_position)
	await _tick_to(0.05) # before the column rises
	_leave_map()
	await _tick_to(0.5)
	var left: Array = (tornadoes.call() as Array) + _live_arts("SK-LAN-03", "back")
	_check(left.is_empty(), "E: a scene change before the column rises cancels it (%d left)" % left.size())

## R at 60 Hz: 1/60 s does not divide the 180 ms round, so every round starts with some overshoot.
## Body frame, art and stab must all follow the same time within the round, for 6 rounds, and a
## second press in the middle of a round stops all of it.
func _test_r_at_60hz(g: String) -> void:
	_dt = 1.0 / 60.0
	Engine.time_scale = 1.0
	var mech: Dictionary = SkillData.get_skill("SK-LAN-04")["mechanics"]
	_setup(g)
	var target := _dummy(Vector2(90, 0))
	_cast("r", target.global_position)
	var sprite: AnimatedSprite2D = player.get("_sprite")
	var log: Array = []
	var known: Dictionary = {}
	for art: Node in _live_arts("SK-LAN-04", "back") + _live_arts("SK-LAN-04", "ghost"): # round 1, from the cast
		known[art.get_instance_id()] = true
		if float(art.get("_t")) != 0.0:
			log.append("round 1 %s starts at %.4f" % [str(art.get("entry_name")), float(art.get("_t"))])
	var hits := 0
	var rounds := 1
	var last_timer := 0.0
	while _now < 1.15 - 0.0001: # 6 full rounds plus the stab of the 7th
		await _tick_to(_now + _dt)
		var ch: Dictionary = player.skill_executor.get("_channel")
		if ch.is_empty():
			log.append("%.3f: hold ended" % _now)
			break
		var into := float(ch["timer"])
		if into < last_timer:
			rounds += 1
		last_timer = into
		var keys: Array = mech["body_clip_frames_alt"] if rounds % 2 == 0 else mech["body_clip_frames"]
		var want := int(player.call("keyed_frame", keys, into))
		var clip := str(player.call("keyed_clip", keys, into))
		var want_anim := "%s_e" % (clip if clip != "" else "rush")
		if String(sprite.animation) != want_anim or sprite.frame != want:
			log.append("%.3f (round %d at %.3f): body %s/%d, want %s/%d" % [_now, rounds, into, String(sprite.animation), sprite.frame, want_anim, want])
		for art: Node in _live_arts("SK-LAN-04", "back") + _live_arts("SK-LAN-04", "ghost"):
			if not known.has(art.get_instance_id()):
				known[art.get_instance_id()] = true
				if absf(float(art.get("_t")) - into) > 0.0001:
					log.append("%.3f: %s starts at %.4f, the round is at %.4f" % [_now, str(art.get("entry_name")), float(art.get("_t")), into])
		var n := (target.get("hits") as Array).size()
		if n != hits:
			if n != hits + 1 or into < 0.06 - 0.0001 or into >= 0.06 + _dt - 0.0001 or sprite.frame != (1 if rounds % 2 == 0 else 3):
				log.append("%.3f: stab %d at round time %.4f on frame %d" % [_now, n, into, sprite.frame])
			hits = n
	_check(log.is_empty() and rounds >= 6 and hits == 7 and known.size() == 2 * rounds,
		"%s R at 60 Hz: %d rounds, %d stabs, each stab on rush frame 4 (rushalt frame 2 every second round) as the round reaches 60 ms, body and art on the round's own time (bad: %s)" % [g, rounds, hits, str(log.slice(0, 4))])

	# Stopped 30 ms into the 4th round, before its stab.
	_setup(g)
	target = _dummy(Vector2(90, 0))
	_cast("r", target.global_position)
	await _tick_to(0.57)
	_press_r()
	await _tick_to(0.6)
	var stopped := _live_arts("SK-LAN-04", "back").is_empty() and _live_arts("SK-LAN-04", "ghost").is_empty() and not String(sprite.animation).begins_with("rush")
	await _tick_to(1.0)
	_check(stopped and (target.get("hits") as Array).size() == 3 and _arts("SK-LAN-04", "hit").size() == 3,
		"%s R at 60 Hz: pressed again mid-round, the body and art stop at once and no stab follows (%d stabs)" % [g, (target.get("hits") as Array).size()])
	_dt = DT
	Engine.time_scale = DT * Engine.physics_ticks_per_second

## R is a toggle: one press keeps the rounds going with no key held, a second press stops them and
## only then starts the cooldown. A second press before the first stab still lets that stab land.
## Death, a scene change and an opened window (where weapons are changed) stop it with nothing left.
func _test_r_toggle(g: String) -> void:
	var caster: RefCounted = player.skill_caster
	var running := func() -> bool: return bool(player.skill_executor.call("is_channeling"))
	var cooling := func() -> bool:
		return str(caster.call("get_state", "SK-LAN-04")) == "cooldown" and is_equal_approx(float(caster.call("get_cooldown_total", "SK-LAN-04")), 3.0)
	var gone := func() -> bool:
		return _live_arts("SK-LAN-04", "back").is_empty() and _live_arts("SK-LAN-04", "ghost").is_empty() \
			and not String((player.get("_sprite") as AnimatedSprite2D).animation).begins_with("rush")

	_setup(g)
	var t := _dummy(Vector2(90, 0))
	_cast("r", t.global_position)
	player.notification(NOTIFICATION_APPLICATION_FOCUS_OUT) # no key is held, so losing focus lets it go on
	await _tick_to(1.0)
	var on: bool = running.call() and str(caster.call("get_state", "SK-LAN-04")) == "channeling" and float(caster.call("get_cooldown_remaining", "SK-LAN-04")) == 0.0
	var stabs := (t.get("hits") as Array).size()
	var pressed := _press_r()
	await _tick_to(1.05)
	var off: bool = not running.call() and cooling.call() and gone.call()
	await _tick_to(1.5)
	_check(on and stabs == 6 and pressed and off and (t.get("hits") as Array).size() == 6,
		"%s R toggle: one press stabs on with no key held (6 stabs in 1 s, no cooldown yet), the second press stops it, clears the art and starts the 3 s cooldown (on %s, %d stabs, press %s, off %s, %d after)" % [
			g, on, stabs, pressed, off, (t.get("hits") as Array).size()])
	_check(not _press_r() and not running.call(), "%s R toggle: a press during the cooldown does not start it again" % g)

	for at: float in [0.0, 0.02]:
		_setup(g)
		t = _dummy(Vector2(90, 0))
		_cast("r", t.global_position)
		if at > 0.0:
			await _tick_to(at)
		var early := _press_r()
		await _tick_to(0.5)
		_check(early and (t.get("hits") as Array).size() == 1 and not running.call() and cooling.call() and gone.call(),
			"%s R toggle: pressed again at %d ms, the first stab still lands at 60 ms, then it stops and cools down (%d stabs)" % [g, roundi(at * 1000.0), (t.get("hits") as Array).size()])

	if g == GENDERS[0]:
		_setup(g)
		t = _dummy(Vector2(90, 0))
		_cast("r", t.global_position)
		await _tick_to(4.9)
		var still: bool = running.call()
		await _tick_to(5.1)
		_check(still and not running.call() and cooling.call() and gone.call(), "R toggle: left on, it stops by itself at max_channel_sec 5 s and cools down")

		# Auto-battle casts with `automatic` and keeps holding: a key press does not stop it, letting go does.
		_setup(g)
		t = _dummy(Vector2(90, 0))
		player.skill_hold_override = true
		var auto_ok := _cast("r", t.global_position, true)
		await _tick_to(0.3)
		var key_stops := _press_r()
		var kept: bool = running.call()
		player.skill_hold_override = false
		await _tick_to(0.35)
		_check(auto_ok and not key_stops and kept and not running.call() and cooling.call() and gone.call() and (t.get("hits") as Array).size() == 2,
			"R auto-battle: the held cast still stops when auto-battle lets go, not on a key press (%d stabs)" % (t.get("hits") as Array).size())

	for how: String in ["death", "scene change", "opened window"]:
		_setup(g)
		t = _dummy(Vector2(90, 0))
		_cast("r", t.global_position)
		await _tick_to(0.3) # stabs at 60 and 240 ms
		var seen_before := _seen.size()
		match how:
			"death":
				player.base_shield.drain() # SHIELD-001: the blow must kill, not take a shield layer
				player.call("take_damage", player.hp + 999999, Vector2.ZERO, null)
			"scene change":
				_leave_map()
			"opened window":
				player.ui_modal_open = true
		await _tick_to(0.8)
		var drawn: Array = _seen.values().slice(seen_before).filter(func(a: Array) -> bool: return a[0] == "SK-LAN-04")
		var hits := (t.get("hits") as Array).size() if is_instance_valid(t) else 2
		_check(not running.call() and cooling.call() and gone.call() and drawn.is_empty() and hits == 2,
			"%s R toggle: %s stops it at once, no stab or art after it, and the cooldown starts (%d stabs, new art %s)" % [g, how, hits, str(drawn)])
	player.ui_modal_open = false

## The body layers ride on the body art under BodyRoot (MOTION-1): a lifted body carries R's
## streaks and afterimages and E's afterimages with it, while E's column stays on the tornado.
func _test_art_on_body() -> void:
	var root: Node2D = player.get("_body_root")
	var body: Node2D = player.get("_sprite")
	# R: BodyRoot raised by hand. E: its own motion lifts the body 10 px at 190 ms (DEC-361).
	for case: Array in [["r", ["back", "ghost"], 0.04], ["e", ["ghost"], 0.19]]:
		_setup("male")
		var sid := "SK-LAN-04" if case[0] == "r" else "SK-LAN-03"
		_cast(str(case[0]), _dummy(Vector2(90, 0)).global_position)
		await _tick_to(float(case[2]))
		if case[0] == "r":
			root.position = Vector2(0, -10)
		await _tick_to(float(case[2]) + DT)
		var lifted := root.position.y
		var arts: Array = []
		for entry: String in case[1]:
			arts += _live_arts(sid, entry)
		var off: Array = arts.map(func(a: Node2D) -> float: return a.global_position.distance_to(body.global_position))
		root.position = Vector2.ZERO
		if case[0] == "r":
			_press_r()
		await _tick_to(0.3)
		_check(lifted < -9.0 and arts.size() == (case[1] as Array).size() and off.all(func(d: float) -> bool: return d <= 0.5),
			"%s: with the body lifted %.1f px, its %s follow the body art (distances %s)" % [case[0].to_upper(), -lifted, str(case[1]), str(off)])

## Q uses the stats of the key press: attack raised tenfold at 50 ms, before the thrust lands at
## 120 ms, does not change its damage.
func _test_q_snapshot() -> void:
	var dealt: Array = []
	for boost: bool in [false, true]:
		_setup("male")
		player.computed_stats["crit_rate"] = 0.0
		var t := _dummy(Vector2(90, 0))
		_cast("q", t.global_position)
		await _tick_to(0.05)
		if boost:
			for k: String in player.computed_stats.keys():
				if k.contains("atk") or k.contains("attack"):
					player.computed_stats[k] = float(player.computed_stats[k]) * 10.0
		await _tick_to(0.2)
		dealt.append((t.get("hits") as Array).duplicate())
	_check(dealt[0].size() == 1 and dealt[1].size() == 1 and int(dealt[1][0]) < int(dealt[0][0]) * 1.5,
		"Q: the thrust at 120 ms uses the stats of the key press (plain %s, attack x10 at 50 ms %s)" % [str(dealt[0]), str(dealt[1])])

func _leave_map() -> void:
	game.call("switch_scene", "village_ninja" if str(world.get("current_scene")) == "village_warrior" else "village_warrior")

## "new", "old", "mixed" or "none": which look the layers of `sid` drawn since _setup() have.
func _look(sid: String) -> String:
	var new_art := false
	var old_art := false
	for a: Array in _seen.values():
		if a[0] == sid:
			if ["back", "ghost", "hit"].has(a[1]):
				new_art = true
			else:
				old_art = true
		elif a[0] == "vector":
			old_art = true
	if new_art and old_art:
		return "mixed"
	return "new" if new_art else ("old" if old_art else "none")

## One case: [label, skill, clip to remove ("" = none), "sword" = hold a sword | "anim:<name>" = body
## clip direction removed, expected look, old layers that must play], cast by `cast`. `restore_at`
## > 0 puts the clip back that many seconds in, to show a later hit keeps the cast's choice.
func _fallback_case(case: Array, cast: Callable, restore_at: float = -1.0) -> void:
	_setup("male")
	var sid: String = case[1]
	var clips: Dictionary = SkillVfx._clips[sid]
	var saved: Variant = clips.get(case[2])
	if case[2] != "":
		clips.erase(case[2])
	var sprite: AnimatedSprite2D = player.get("_sprite")
	var full := sprite.sprite_frames
	var how: String = case[3]
	if how == "sword":
		player.slots[1] = {"id": "copper_sword", "count": 1}
		player.call("select_slot", 1)
	elif how.begins_with("anim:"):
		var cut := full.duplicate() as SpriteFrames
		cut.remove_animation(how.trim_prefix("anim:"))
		sprite.sprite_frames = cut
	var restore := func() -> void:
		if saved != null:
			clips[case[2]] = saved
	await cast.call(restore, restore_at)
	var look := _look(sid)
	var drawn: Array = _seen.values().map(func(a: Array) -> String: return "%s.%s" % [a[0], a[1]])
	var missing: Array = (case[5] as Array).filter(func(k: String) -> bool: return not drawn.has(k))
	sprite.sprite_frames = full
	if saved != null:
		clips[case[2]] = saved
	_check(look == case[4] and missing.is_empty(), "fallback %s: %s look%s" % [case[0], look, "" if missing.is_empty() else ", missing old " + str(missing)])

func _test_fallbacks() -> void:
	var q := func(restore: Callable, at: float) -> void:
		_cast("q", _dummy(Vector2(60, 0)).global_position)
		if at > 0.0:
			await _tick_to(at)
			restore.call()
		await _tick_to(0.35)
	for case: Array in [
		["Q holding a sword", "SK-LAN-01", "", "sword", "old", ["SK-LAN-01.once"]],
		["Q east, no back_e", "SK-LAN-01", "back_e", "", "old", ["SK-LAN-01.once"]],
		["Q east, no ghost_male_e", "SK-LAN-01", "ghost_male_e", "", "old", ["SK-LAN-01.once"]],
		["Q east, no hit", "SK-LAN-01", "hit", "", "old", ["SK-LAN-01.once"]],
		["Q east, no pierce_e body clip", "SK-LAN-01", "", "anim:pierce_e", "old", ["SK-LAN-01.once"]],
		["Q east, no back_n", "SK-LAN-01", "back_n", "", "new", []],
	]:
		await _fallback_case(case, q)
	await _fallback_case(["Q east, hit put back before the thrust lands", "SK-LAN-01", "hit", "", "old", ["SK-LAN-01.once"]], q, 0.05)

	var w := func(restore: Callable, at: float) -> void:
		_cast("w", _dummy(Vector2(100, 0)).global_position)
		if at > 0.0:
			await _tick_to(at)
			restore.call()
		await _tick_to(1.25)
	for case: Array in [
		["W holding a sword", "SK-LAN-02", "", "sword", "old", ["SK-LAN-02.charge", "SK-LAN-02.strike"]],
		["W east, no back_e", "SK-LAN-02", "back_e", "", "old", ["SK-LAN-02.charge", "SK-LAN-02.strike"]],
		["W east, no ghost_male_e", "SK-LAN-02", "ghost_male_e", "", "old", ["SK-LAN-02.charge", "SK-LAN-02.strike"]],
		["W east, no hit", "SK-LAN-02", "hit", "", "old", ["SK-LAN-02.charge", "SK-LAN-02.strike"]],
		["W east, no overlord_e body clip", "SK-LAN-02", "", "anim:overlord_e", "old", ["SK-LAN-02.charge", "SK-LAN-02.strike"]],
		["W east, no back_s", "SK-LAN-02", "back_s", "", "new", []],
	]:
		await _fallback_case(case, w)

	var e := func(restore: Callable, at: float) -> void:
		_cast("e", _dummy(Vector2(80, 0)).global_position)
		if at > 0.0:
			await _tick_to(at)
			restore.call()
		await _tick_to(1.7) # three hits
	for case: Array in [
		["E holding a sword", "SK-LAN-03", "", "sword", "old", ["SK-LAN-03.once", "SK-LAN-03.loop"]],
		["E east, no back_e (column)", "SK-LAN-03", "back_e", "", "old", ["SK-LAN-03.once", "SK-LAN-03.loop"]],
		["E east, no ghost_male_e", "SK-LAN-03", "ghost_male_e", "", "old", ["SK-LAN-03.once", "SK-LAN-03.loop"]],
		["E east, no hit", "SK-LAN-03", "hit", "", "old", ["SK-LAN-03.once", "SK-LAN-03.loop"]],
		["E east, no tornado_e body clip", "SK-LAN-03", "", "anim:tornado_e", "old", ["SK-LAN-03.once", "SK-LAN-03.loop"]],
		["E east, no back_w", "SK-LAN-03", "back_w", "", "new", []],
	]:
		await _fallback_case(case, e)
	await _fallback_case(["E east, hit put back before the column rises", "SK-LAN-03", "hit", "", "old", ["SK-LAN-03.once", "SK-LAN-03.loop"]], e, 0.05)

	var r := func(restore: Callable, at: float) -> void:
		_cast("r", _dummy(Vector2(90, 0)).global_position)
		if at > 0.0:
			await _tick_to(at)
			restore.call()
		await _tick_to(0.5) # three rounds
		_press_r()
		await _tick_to(0.55)
	for case: Array in [
		["R holding a sword", "SK-LAN-04", "", "sword", "old", ["SK-LAN-04.loop"]],
		["R east, no back_e", "SK-LAN-04", "back_e", "", "old", ["SK-LAN-04.loop"]],
		["R east, no ghost_male_e", "SK-LAN-04", "ghost_male_e", "", "old", ["SK-LAN-04.loop"]],
		["R east, no hit", "SK-LAN-04", "hit", "", "old", ["SK-LAN-04.loop"]],
		["R east, no rush_e body clip", "SK-LAN-04", "", "anim:rush_e", "old", ["SK-LAN-04.loop"]],
		# The aim may turn between rounds, so every direction counts for R.
		["R east, no back_n (the aim may turn north)", "SK-LAN-04", "back_n", "", "old", ["SK-LAN-04.loop"]],
	]:
		await _fallback_case(case, r)
	await _fallback_case(["R east, back_e put back after the first round", "SK-LAN-04", "back_e", "", "old", ["SK-LAN-04.loop"]], r, 0.1)
