extends SceneTree

## Verifies the polished ninja skills (DEC-346), male & female, e/w/n/s only:
##   Q 雙重打擊 300 ms, stabs 60/220 ms, purple back_<dir> on the body, hit flashes on the enemy
##   W 分身斬 the shadow leaps in bunshin_<dir> (240 ms) from the body's hit on, its blow 100 ms later
##   E 連鎖手里劍 240 ms, released at 80 ms, flight_<dir> loops every 160 ms, a hit flash per landed bounce
##   R 閃現打擊 blink_<dir> 240 ms, hit 80 ms, kneeling landing frame at 120 ms, back + ghost at the landing
## Diagonal aims take the nearest direction; sprite offset and scale never move, the feet only where
## the skill's motion steps in along the aim (雙重打擊, MOTION-1).

const JobSystem = preload("res://scripts/core/job_system.gd")
const SkillData = preload("res://scripts/skills/skill_data.gd")
const SkillMotion = preload("res://scripts/skills/skill_motion.gd")
const SkillVfx = preload("res://scripts/skills/skill_vfx.gd")
const WeaponHoldStyles = preload("res://scripts/equipment/weapon_hold_styles.gd")
const Saves = preload("res://scripts/save_manager.gd")

const DT := 0.005
const DIRS4: Array[String] = ["e", "w", "n", "s"]
const GENDERS: Array[String] = ["male", "female"]
## Body clip -> per-frame ms of the delivery spec.
const CLIP_MS: Dictionary = {
	"doublestrike": [30, 30, 50, 40, 70, 40, 20, 20],
	"bunshin": [35, 40, 25, 45, 45, 50],
	"shuriken": [30, 25, 25, 60, 50, 50],
	"blink": [40, 40, 40, 50, 35, 35],
}
## Skill -> clip -> frames (20 ms each unless starts_ms says otherwise).
const VFX: Dictionary = {
	"SK-NIN-01": {"back": 15, "hit": 6},
	"SK-NIN-02": {"back": 12, "ghost": 6, "hit": 6},
	"SK-NIN-03": {"flight": 8, "hit": 6},
	"SK-NIN-04": {"back": 12, "ghost": 6, "hit": 6},
}
## Diagonal aims (degrees, +y down) and the direction they must pick.
const DIAGONALS: Dictionary = {30: "e", 60: "s", 135: "w", 225: "w", 240: "n", 315: "e"}
## Q: [aim degrees, enemy distance px, direction]; 45 deg at the 72 px reach is the worst case.
const Q_CASES: Array = [[45, 72.0, "e"], [30, 50.0, "e"], [60, 50.0, "s"], [135, 50.0, "w"], [225, 50.0, "w"], [240, 50.0, "n"], [315, 72.0, "e"], [0, 72.0, "e"]]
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
## Every SkillVfx seen since the last _setup(): instance id -> [skill, entry, clip, position, sec].
var _seen: Dictionary = {}
## Middle of the Q slashes on screen, every tick: [sec, world position].
var _blade: Array = []
## Where the player stood before the last manual step: followers moved to it on the engine's tick.
var _followed := Vector2.ZERO

func _initialize() -> void:
	_run.call_deferred()
	create_timer(180.0).timeout.connect(func():
		printerr("[FAIL] verify_ninja_skills_polish timed out")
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

func _record() -> void:
	var nodes: Array = (world.get("projectile_container") as Node).get_children()
	for fx: Node in nodes.duplicate():
		nodes.append_array(fx.get_children()) # flight art rides on its projectile
	for c: Node in nodes:
		if not c.is_queued_for_deletion() and str(c.get("skill_id")) == "SK-NIN-01" and str(c.get("entry_name")) == "back":
			_blade.append([_now, (c as Node2D).global_position + c.call("art_centre")])
		if not c.is_queued_for_deletion() and str(c.get("mode")) == "flash" and not _seen.has(c.get_instance_id()):
			_seen[c.get_instance_id()] = ["vector", "flash_" + str(c.get("flash_shape")), "", (c as Node2D).global_position, _now]
		if not c.is_queued_for_deletion() and c is Node2D and str(c.get("skill_id")).begins_with("SK-NIN") and not _seen.has(c.get_instance_id()):
			_seen[c.get_instance_id()] = [str(c.get("skill_id")), str(c.get("entry_name")), str(c.get("_clip_id")), (c as Node2D).global_position, _now, _followed]

func _tick_to(sec: float) -> void:
	while _now < sec - 0.0001:
		await physics_frame
		_followed = player.global_position
		player._physics_process(DT)
		_now += DT
		_record()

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
	player.skill_executor.shadow_left = 0.0
	player.call("teleport_to", world.call("get_spawn_world_pos"))
	_now = 0.0
	_seen.clear()
	_blade.clear()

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

func _arts(sid: String, entry: String) -> Array:
	return _seen.values().filter(func(a: Array) -> bool: return a[0] == sid and a[1] == entry)

static func _starts(ms: Array) -> Array:
	var out: Array = [0]
	for v: int in ms:
		out.append(int(out.back()) + v)
	return out

## Opaque bottom row of a frame: where the feet are.
static func _feet_row(tex: Texture2D) -> int:
	var img := tex.get_image()
	img.decompress()
	for y in range(img.get_height() - 1, -1, -1):
		for x in range(img.get_width()):
			if img.get_pixel(x, y).a > 0.16:
				return y
	return -1

func _run() -> void:
	await process_frame
	var stamp := Time.get_ticks_usec()
	Saves.save_path = "user://verify_ninja_skills_polish_%d.json" % stamp
	Saves.account_path = "user://verify_ninja_skills_polish_account_%d.json" % stamp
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
	# One throw-away cast of each skill per gender first, so loading the art does not stall a measured one.
	for g: String in GENDERS:
		for slot: String in ["w", "q", "e", "r"]:
			_setup(g)
			var warm := _dummy(Vector2(60, 0))
			_cast(slot, warm.global_position)
			await _tick_to(0.4)

	_test_dir4()
	for g: String in GENDERS:
		await _test_q(g)
		await _test_w(g)
		await _test_e(g)
		await _test_r(g)
	await _test_fallbacks()

	Engine.time_scale = 1.0
	_cleanup()
	print("VERIFY_NINJA_SKILLS_POLISH %d checks, %d failures" % [_checks, _failures])
	quit(0 if _failures == 0 else 1)

func _test_config() -> void:
	var q: Dictionary = SkillData.get_skill("SK-NIN-01")
	var w: Dictionary = SkillData.get_skill("SK-NIN-02")
	var e: Dictionary = SkillData.get_skill("SK-NIN-03")
	var r: Dictionary = SkillData.get_skill("SK-NIN-04")
	var qm: Dictionary = q.get("mechanics", {})
	var wm: Dictionary = w.get("mechanics", {})
	var em: Dictionary = e.get("mechanics", {})
	var rm: Dictionary = r.get("mechanics", {})
	_check(qm.get("hit_times_sec") == [0.06, 0.22] and is_equal_approx(float(qm.get("recover_sec", 0)), 0.3), "Q: 300 ms, stabs at 60 / 220 ms")
	var ws := _starts(CLIP_MS["bunshin"])
	var keys_ok := (wm.get("shadow_clip_frames", []) as Array).size() == 6
	for i in range(mini(6, (wm.get("shadow_clip_frames", []) as Array).size())):
		var k: Array = wm["shadow_clip_frames"][i]
		keys_ok = keys_ok and int(k[1]) == i and is_equal_approx(float(k[0]) * 1000.0, float(ws[i]))
	_check(str(wm.get("shadow_clip", "")) == "bunshin" and keys_ok and is_equal_approx(float(wm.get("shadow_clip_sec", 0)) * 1000.0, float(ws[6])),
		"W: shadow leap bunshin 35/40/25/45/45/50 ms = 240 ms")
	_check(is_equal_approx(SkillData.rt_float("shadow.hit_delay_sec", -1.0), 0.1) and ws[3] == 100,
		"W: the shadow's blow lands 100 ms after the body's hit, as the leap's strike frame starts")
	_check(bool(em.get("body_clip_4dir", false)) and em.get("hit_times_sec") == [0.08] and is_equal_approx(float(em.get("recover_sec", 0)), 0.24),
		"E: 4-direction throw, 240 ms, released at 80 ms")
	var rs := _starts(CLIP_MS["blink"])
	keys_ok = (rm.get("body_clip_frames", []) as Array).size() == 6
	for i in range(mini(6, (rm.get("body_clip_frames", []) as Array).size())):
		var k: Array = rm["body_clip_frames"][i]
		keys_ok = keys_ok and int(k[1]) == i and is_equal_approx(float(k[0]) * 1000.0, float(rs[i]))
	_check(str(rm.get("body_clip", "")) == "blink" and bool(rm.get("body_clip_4dir", false)) and keys_ok and rm.get("hit_times_sec") == [0.08] and rs[2] == 80 and rs[3] == 120 and rs[6] == 240,
		"R: blink 40/40/40/50/35/35 ms = 240 ms, hit at 80 ms, landing frame at 120 ms")
	var numbers := [
		[q, 0.95, 2.5, 72.0], [w, 0.0, 15.0, 0.0], [e, 1.8, 5.0, 260.0], [r, 2.6, 9.0, 240.0],
	]
	var bad: Array = []
	for n: Array in numbers:
		var sk: Dictionary = n[0]
		if not (is_equal_approx(float(sk["damage_mult"]), n[1]) and is_equal_approx(float(sk["cooldown_sec"]), n[2]) and is_equal_approx(float(sk["range_px"]), n[3])):
			bad.append(sk["id"])
	_check(bad.is_empty() and is_equal_approx(float(wm.get("shadow_damage_ratio", 0)), 0.5) and int(e.get("chain_max_bounces", 0)) == 1 and is_equal_approx(float(rm.get("strike_range_px", 0)), 72.0),
		"damage, cooldowns and ranges unchanged (bad: %s)" % str(bad))

func _test_frames() -> void:
	var art: Node = root.get_node("PixelArt")
	var cfg := WeaponHoldStyles.armed_set_for("ninja", "weapon_ninja_dagger")
	for g: String in GENDERS:
		var sf: SpriteFrames = art.get_armed_sprite_frames(cfg["frames"], g, cfg["skill_frames"])
		_check(sf != null, "%s: ninja dagger SpriteFrames with all skill clips load" % g)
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
					elif not (clip == "bunshin" and i == 1) and absi(_feet_row(tex) - feet) > 1: # bunshin frame 2 is airborne
						bad.append("%s_%d feet %d vs walk %d" % [anim, i, _feet_row(tex), feet])
		_check(bad.is_empty(), "%s: doublestrike/bunshin/shuriken/blink e/w/n/s, spec frame times, 110x99, feet on the walk line (bad: %s)" % [g, str(bad)])

func _test_vfx_clips() -> void:
	var bad: Array = []
	for sid: String in VFX:
		for kind: String in VFX[sid]:
			var names: Array = ["hit"] if kind == "hit" else []
			for d: String in DIRS4:
				if kind == "ghost":
					names.append_array(["ghost_male_" + d, "ghost_female_" + d])
				elif kind != "hit":
					names.append("%s_%s" % [kind, d])
			for clip: String in names:
				var c := SkillVfx.get_clip(sid, clip)
				var frames_ok := int(c.get("frames", 0)) == int(VFX[sid][kind]) and int(c.get("frame_ms", 0)) == 20
				if kind == "ghost":
					var want := _starts(CLIP_MS["bunshin" if sid == "SK-NIN-02" else "blink"])
					frames_ok = frames_ok and (c.get("starts_ms", []) as Array).map(func(v: Variant) -> int: return int(v)) == want
				var entry := "ghost" if kind == "ghost" else kind
				if not frames_ok or not SkillVfx.has_entry(sid, entry, clip):
					bad.append("%s.%s" % [sid, clip])
	_check(bad.is_empty(), "every polished clip is packed: Q back x15, W back x12 + ghost x6, E flight x8, R back x12 + ghost x6, hit x6, 20 ms frames, ghosts timed like the body (bad: %s)" % str(bad))

func _test_dir4() -> void:
	var bad: Array = []
	for deg: int in DIAGONALS:
		var got := str(player.call("vec_to_dir4", Vector2.RIGHT.rotated(deg_to_rad(float(deg)))))
		if got != DIAGONALS[deg]:
			bad.append("%d->%s" % [deg, got])
	_check(bad.is_empty(), "diagonal aims take the nearest of e/w/n/s (bad: %s)" % str(bad))

## Sprite offset and scale stay put while `clip` plays and the feet move at most `step` px along `aim`;
## frames shown at the middle of each window.
func _probe_clip(clip: String, d: String, log: Array, until: float, step: float = 0.0, aim: Vector2 = Vector2.ZERO) -> void:
	var sprite: AnimatedSprite2D = player.get("_sprite")
	var feet := player.global_position
	var look := [sprite.position, sprite.offset, sprite.scale]
	var starts := _starts(CLIP_MS[clip])
	for i in range(starts.size() - 1):
		await _tick_to((float(starts[i]) + float(starts[i + 1])) * 0.0005)
		if String(sprite.animation) != "%s_%s" % [clip, d] or sprite.frame != i:
			log.append("%.3f: %s/%d" % [_now, String(sprite.animation), sprite.frame])
		var moved := player.global_position - feet
		if moved.length() > step + 0.01 or absf(moved.cross(aim)) > 0.01 or moved.dot(aim) < 0.0 or [sprite.position, sprite.offset, sprite.scale] != look:
			log.append("%.3f moved" % _now)
	await _tick_to(until)

func _test_q(g: String) -> void:
	var bad: Array = []
	for case: Array in Q_CASES:
		_setup(g)
		var deg: int = case[0]
		var d: String = case[2]
		var target := _dummy(Vector2.RIGHT.rotated(deg_to_rad(float(deg))) * float(case[1]))
		var sprite: AnimatedSprite2D = player.get("_sprite")
		var log: Array = []
		if not _cast("q", target.global_position):
			bad.append("%d: refused" % deg)
			continue
		var aim := Vector2.RIGHT.rotated(deg_to_rad(float(deg)))
		await _probe_clip("doublestrike", d, log, 0.32, SkillMotion.forward_dash_px(SkillData.get_skill("SK-NIN-01")), aim)
		var backs := _arts("SK-NIN-01", "back")
		var hits := _arts("SK-NIN-01", "hit")
		if backs.size() != 1 or backs[0][2] != "back_" + d or (backs[0][3] as Vector2).distance_to((backs[0][5] as Vector2) + sprite.position) > 0.5:
			log.append("back %s" % str(backs))
		if hits.size() != 2 or (target.get("hits") as Array).size() != 2:
			log.append("%d flashes" % hits.size())
		for h: Array in hits:
			if (h[3] as Vector2).distance_to(target.global_position + Vector2(0, -12)) > 0.5:
				log.append("flash off the enemy by %s" % str(h[3] - target.global_position))
		for stab: float in [0.06, 0.22]:
			var at: Array = _blade.filter(func(b: Array) -> bool: return float(b[0]) >= stab - 0.0001)
			if at.is_empty() or (at[0][1] as Vector2).distance_to(target.global_position + Vector2(0, -12)) > 0.5:
				log.append("blade at %.2f s off the enemy by %s" % [stab, str(at[0][1] - target.global_position - Vector2(0, -12)) if not at.is_empty() else "-"])
		if not log.is_empty():
			bad.append("%d deg %d px: %s" % [deg, int(case[1]), ", ".join(log)])
	_check(bad.is_empty(), "%s Q: doublestrike_<dir> 300 ms, back_<dir> from the body, blade and both hit flashes on the enemy, incl. 45 deg at 72 px (bad: %s)" % [g, str(bad)])

	_setup(g)
	var far := _dummy(Vector2(60, 0))
	_cast("q", far.global_position)
	await _tick_to(0.03)
	far.global_position = player.global_position + Vector2(200, 0) # knocked out of reach before the stabs
	await _tick_to(0.32)
	var centre := player.global_position + (player.get("_sprite") as Node2D).position
	var last: Array = _blade.back() if not _blade.is_empty() else [0.0, Vector2.INF]
	_check(_arts("SK-NIN-01", "hit").is_empty() and _arts("SK-NIN-01", "back").size() == 1 and (last[1] as Vector2).distance_to(centre) < (far.global_position - centre).length() * 0.5,
		"%s Q: a missed stab draws no hit flash, only the slash along the facing at the body" % g)

func _test_w(g: String) -> void:
	_setup(g)
	var shadow: AnimatedSprite2D = player.get("_shadow_clone")
	var log: Array = []
	if not _cast("w", player.global_position + Vector2(0, 40)):
		log.append("refused")
	await _tick_to(0.02)
	var cast_back := _arts("SK-NIN-02", "back")
	var cast_ghost := _arts("SK-NIN-02", "ghost")
	if String(shadow.animation) != "bunshin_" + str(player.call("vec_to_dir4", player.call("_facing_vector"))):
		log.append("cast: shadow shows %s" % String(shadow.animation))
	if cast_back.size() != 1 or cast_ghost.size() != 1 or cast_ghost[0][2] != "ghost_%s_%s" % [g, String(shadow.animation).trim_prefix("bunshin_")]:
		log.append("cast art %s %s" % [str(cast_back), str(cast_ghost)])
	await _tick_to(0.4)
	_seen.clear()
	# A diagonal Q: the body's first stab at 60 ms starts the leap toward the nearest direction.
	var target := _dummy(Vector2.RIGHT.rotated(deg_to_rad(60.0)) * 50.0)
	_cast("q", target.global_position)
	var frames: Array = []
	var want_frames: Array = []
	var starts := _starts(CLIP_MS["bunshin"])
	for i in range(4): # the second stab at 220 ms starts the next leap
		await _tick_to(0.06 + (float(starts[i]) + float(starts[i + 1])) * 0.0005)
		frames.append("%s/%d" % [String(shadow.animation), shadow.frame])
		want_frames.append("bunshin_s/%d" % i)
	await _tick_to(0.23)
	frames.append("%s/%d" % [String(shadow.animation), shadow.frame])
	want_frames.append("bunshin_s/0")
	if frames != want_frames:
		log.append("leap %s" % str(frames))
	await _tick_to(0.5)
	var hits := _arts("SK-NIN-02", "hit")
	if hits.is_empty() or (hits[0][3] as Vector2).distance_to(target.global_position + Vector2(0, -12)) > 0.5:
		log.append("shadow hit flash %s" % str(hits))
	if _arts("SK-NIN-02", "back").size() < 1 or _arts("SK-NIN-02", "ghost").size() < 1:
		log.append("no leap art on the chase")
	_check(log.is_empty(), "%s W: shadow leaps bunshin_<dir> with back + %s ghosts, strike frame at +100 ms, hit flash on the enemy (bad: %s)" % [g, g, str(log)])
	player.skill_executor.shadow_left = 0.0

	# The shadow's blow lands exactly 100 ms after the body's.
	_setup(g)
	_cast("w", player.global_position + Vector2(40, 0))
	await _tick_to(0.4)
	var t2 := _dummy(Vector2(50, 0))
	_cast("q", t2.global_position)
	await _tick_to(0.155)
	var before := (t2.get("hits") as Array).size()
	await _tick_to(0.165)
	var after := (t2.get("hits") as Array).size()
	_check(before == 1 and after == 2, "%s W: first stab at 60 ms, shadow blow at 160 ms (%d then %d hits)" % [g, before, after])
	player.skill_executor.shadow_left = 0.0

	# One basic swing hits an enemy east and one south (both inside 24 px), in either tree order:
	# the shadow leaps once, and each enemy still gets its echo blow and its own hit flash.
	var bad: Array = []
	for south_first: bool in [false, true]:
		_setup(g)
		_cast("w", player.global_position + Vector2(40, 0))
		await _tick_to(1.2)
		var east := _dummy(Vector2(18, 0))
		var south := _dummy(Vector2(0, 18))
		if south_first:
			south.get_parent().move_child(south, east.get_index())
		_seen.clear()
		_now = 0.0
		player.call("_do_primary_action", east.global_position)
		await _tick_to(0.6)
		var miss: Array = []
		if _arts("SK-NIN-02", "back").size() != 1 or _arts("SK-NIN-02", "ghost").size() != 1:
			miss.append("%d leaps" % _arts("SK-NIN-02", "back").size())
		var flashes := _arts("SK-NIN-02", "hit")
		for e: Node2D in [east, south]:
			var on := flashes.filter(func(h: Array) -> bool: return (h[3] as Vector2).distance_to(e.global_position + Vector2(0, -12)) < 0.5)
			if (e.get("hits") as Array).size() != 2 or on.size() != 1:
				miss.append("%s: %d blows, %d flashes" % ["east" if e == east else "south", (e.get("hits") as Array).size(), on.size()])
		if not miss.is_empty():
			bad.append("%s first: %s" % ["south" if south_first else "east", ", ".join(miss)])
		player.skill_executor.shadow_left = 0.0
	_check(bad.is_empty(), "%s W: a swing hitting enemies east and south leaps once, each enemy gets its echo blow and hit flash, in either order (bad: %s)" % [g, str(bad)])

func _test_e(g: String) -> void:
	var bad: Array = []
	for deg: int in DIAGONALS:
		_setup(g)
		var d: String = DIAGONALS[deg]
		var aim := Vector2.RIGHT.rotated(deg_to_rad(float(deg)))
		var first := _dummy(aim * 120.0)
		var second := _dummy(aim * 120.0 + aim.orthogonal() * 80.0)
		var log: Array = []
		if not _cast("e", first.global_position):
			bad.append("%d: refused" % deg)
			continue
		await _probe_clip("shuriken", d, log, 0.6)
		var flights := _arts("SK-NIN-03", "flight")
		if flights.is_empty() or float(flights[0][4]) < 0.08 - 0.0001 or float(flights[0][4]) > 0.08 + DT:
			log.append("released at %s" % str(flights.map(func(a: Array) -> float: return a[4])))
		var hits := _arts("SK-NIN-03", "hit")
		if flights.size() != 2 or flights[0][2] != "flight_" + d:
			log.append("flight %s" % str(flights.map(func(a: Array) -> String: return a[2])))
		if hits.size() != 2 or (first.get("hits") as Array).size() != 1 or (second.get("hits") as Array).size() != 1:
			log.append("%d hit flashes" % hits.size())
		for i in range(hits.size()):
			var on: Node2D = first if i == 0 else second
			if (hits[i][3] as Vector2).distance_to(on.global_position + Vector2(0, -12)) > 0.5:
				log.append("flash %d off its enemy" % i)
		if not _arts("SK-NIN-03", "impact").is_empty():
			log.append("old impact art")
		if not log.is_empty():
			bad.append("%d deg: %s" % [deg, ", ".join(log)])
	_check(bad.is_empty(), "%s E: shuriken_<dir> 240 ms, released at 80 ms, flight_<dir>, one hit flash on each bounced enemy (bad: %s)" % [g, str(bad)])
	var c := SkillVfx.get_clip("SK-NIN-03", "flight_e")
	_check(int(c.get("frames", 0)) * int(c.get("frame_ms", 0)) == 160 and bool(SkillVfx.get_layout("SK-NIN-03", "flight").get("layer", "") == "front"), "E: flight loops every 160 ms")

func _test_r(g: String) -> void:
	var bad: Array = []
	for deg: int in DIAGONALS:
		_setup(g)
		var target := _dummy(Vector2.RIGHT.rotated(deg_to_rad(float(deg))) * 160.0)
		var log: Array = []
		if not _cast("r", target.global_position):
			bad.append("%d: refused" % deg)
			continue
		var d := str(player.call("vec_to_dir4", target.global_position - player.global_position))
		var sprite: AnimatedSprite2D = player.get("_sprite")
		var centre := player.global_position + sprite.position
		await _tick_to(0.075)
		var before := (target.get("hits") as Array).size()
		await _tick_to(0.085)
		if before != 0 or (target.get("hits") as Array).size() != 1:
			log.append("hit not at 80 ms")
		var backs := _arts("SK-NIN-04", "back")
		var ghosts := _arts("SK-NIN-04", "ghost")
		if backs.size() != 1 or backs[0][2] != "back_" + d or (backs[0][3] as Vector2).distance_to(centre) > 0.5:
			log.append("back %s" % str(backs))
		if ghosts.size() != 1 or ghosts[0][2] != "ghost_%s_%s" % [g, d] or (ghosts[0][3] as Vector2).distance_to(centre) > 0.5:
			log.append("ghost %s" % str(ghosts))
		var hits := _arts("SK-NIN-04", "hit")
		if hits.size() != 1 or (hits[0][3] as Vector2).distance_to(target.global_position + Vector2(0, -12)) > 0.5:
			log.append("hit flash %s" % str(hits))
		if not log.is_empty():
			bad.append("%d deg: %s" % [deg, ", ".join(log)])
	_check(bad.is_empty(), "%s R: hit at 80 ms, back_<dir> + %s ghost at the landing, hit flash on the enemy (bad: %s)" % [g, g, str(bad)])

	_setup(g)
	var t := _dummy(Vector2(-150, -40))
	var log2: Array = []
	_cast("r", t.global_position)
	await _probe_clip("blink", "w", log2, 0.3)
	_check(log2.is_empty(), "%s R: blink_<dir> 40/40/40/50/35/35 ms with the kneeling landing frame at 120 ms, feet and scale fixed (bad: %s)" % [g, str(log2)])

## "new", "old", "mixed" or "none": which look the layers of `sid` drawn since _setup() have.
func _look(sid: String) -> String:
	var new_art := false
	var old_art := false
	for a: Array in _seen.values():
		if a[0] == sid and a[1] != "loop": # the held W ring is the same in both looks
			if ["back", "ghost", "flight", "hit"].has(a[1]):
				new_art = true
			else:
				old_art = true
	if new_art and old_art:
		return "mixed"
	return "new" if new_art else ("old" if old_art else "none")

## Runs `cast` once per case: [label, skill, clip to remove ("" = none), body frames ("plain" = the
## unarmed set without skill clips), expected look, old layers that must play ("skill.entry")].
func _fallback_case(case: Array, cast: Callable) -> String:
	_setup("male")
	var sid: String = case[1]
	var clips: Dictionary = SkillVfx._clips[sid]
	var saved: Variant = clips.get(case[2])
	if case[2] != "":
		clips.erase(case[2])
	var sprite: AnimatedSprite2D = player.get("_sprite")
	var full := sprite.sprite_frames
	if case[3] == "plain":
		sprite.sprite_frames = ResourceLoader.load("res://assets/characters/v2/ninja/male/sprite_frames.tres") as SpriteFrames
	player.set("_facing", "s")
	await cast.call()
	var look := _look(sid)
	var drawn: Array = _seen.values().map(func(a: Array) -> String: return "%s.%s" % [a[0], a[1]])
	var missing: Array = (case[5] as Array).filter(func(k: String) -> bool: return not drawn.has(k))
	sprite.sprite_frames = full
	if saved != null:
		clips[case[2]] = saved
	player.skill_executor.shadow_left = 0.0
	if look == case[4] and missing.is_empty():
		return ""
	return "%s: %s%s" % [case[0], look, "" if missing.is_empty() else ", no " + str(missing)]

func _test_fallbacks() -> void:
	var bad: Array = []
	var q := func() -> void:
		_cast("q", _dummy(Vector2(50, 0)).global_position)
		await _tick_to(0.35)
	for case: Array in [
		["Q non-dagger", "SK-NIN-01", "", "plain", "old", ["SK-NIN-01.cut_1"]],
		["Q no back_e", "SK-NIN-01", "back_e", "", "old", ["SK-NIN-01.cut_1"]],
		["Q no hit", "SK-NIN-01", "hit", "", "old", ["SK-NIN-01.cut_1"]],
		["Q east, no back_n", "SK-NIN-01", "back_n", "", "new", []],
	]:
		bad.append(await _fallback_case(case, q))

	var e := func() -> void:
		var first := _dummy(Vector2(120, 0))
		_dummy(Vector2(120, 80))
		_cast("e", first.global_position)
		await _tick_to(0.7)
	for case: Array in [
		["E non-dagger", "SK-NIN-03", "", "plain", "old", ["SK-NIN-03.impact"]],
		["E no flight_n (bounces may turn north)", "SK-NIN-03", "flight_n", "", "old", ["SK-NIN-03.impact"]],
		["E no hit", "SK-NIN-03", "hit", "", "old", ["SK-NIN-03.impact"]],
	]:
		bad.append(await _fallback_case(case, e))

	var r := func() -> void:
		_cast("r", _dummy(Vector2(150, 0)).global_position)
		await _tick_to(0.35)
	for case: Array in [
		["R non-dagger", "SK-NIN-04", "", "plain", "old", ["vector.flash_ring", "vector.flash_line", "SK-NIN-04.once"]],
		["R east, no ghost_male_e", "SK-NIN-04", "ghost_male_e", "", "old", ["vector.flash_ring", "vector.flash_line", "SK-NIN-04.once"]],
		["R east, no back_e", "SK-NIN-04", "back_e", "", "old", ["vector.flash_ring", "vector.flash_line", "SK-NIN-04.once"]],
		["R east, no back_s", "SK-NIN-04", "back_s", "", "new", []],
	]:
		bad.append(await _fallback_case(case, r))

	# W: the cast and every chase decide by themselves. Facing south after _setup().
	var w_cast := func() -> void:
		_cast("w", player.global_position + Vector2(0, 40))
		await _tick_to(0.3)
	for case: Array in [
		["W cast non-dagger", "SK-NIN-02", "", "plain", "old", ["SK-NIN-02.once"]],
		["W cast, no back_s", "SK-NIN-02", "back_s", "", "old", ["SK-NIN-02.once"]],
		["W cast, no ghost_male_s", "SK-NIN-02", "ghost_male_s", "", "old", ["SK-NIN-02.once"]],
		["W cast, no hit", "SK-NIN-02", "hit", "", "old", ["SK-NIN-02.once"]],
	]:
		bad.append(await _fallback_case(case, w_cast))
	var w_chase := func(offset: Vector2) -> Callable:
		return func() -> void:
			_cast("w", player.global_position + Vector2(0, 40))
			await _tick_to(1.2) # past the cast's own art, so only the chase is judged
			_seen.clear()
			_cast("q", _dummy(offset).global_position)
			await _tick_to(0.4)
	bad.append(await _fallback_case(["W chase south, no back_s", "SK-NIN-02", "back_s", "", "none", []], w_chase.call(Vector2(0, 50))))
	var shadow: AnimatedSprite2D = player.get("_shadow_clone")
	bad.append(await _fallback_case(["W chase east, no back_s", "SK-NIN-02", "back_s", "", "new", []], w_chase.call(Vector2(50, 0))))
	bad = bad.filter(func(b: String) -> bool: return b != "")
	_check(bad.is_empty() and shadow != null,
		"one cast is all new or all old: non-dagger and a missing layer or direction fall back to the old effects (each case: Q blade, E impact, R ring + line + strike, W arc), other directions keep the new ones (bad: %s)" % str(bad))
