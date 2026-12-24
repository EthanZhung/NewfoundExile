extends SceneTree

## SK-VFX-01: sprite art of the 26 job skills. Data side: every clip has a sheet of the right size and
## every layout entry points at an existing clip. Playback side: hit frames land on the damage
## waves, loops follow / fade / end, directional art points at the target, and a missing clip falls
## back (play() returns null) instead of breaking a cast. Live casts are covered by
## verify_engine_skills.gd, which fails on script errors raised by the effects.

const SkillVfx = preload("res://scripts/skills/skill_vfx.gd")
const SkillData = preload("res://scripts/skills/skill_data.gd")

var _checks := 0
var _failures := 0

func _initialize() -> void:
	_run.call_deferred()

func _check(ok: bool, context: String) -> void:
	_checks += 1
	if ok:
		print("  ok  %s" % context)
	else:
		_failures += 1
		printerr("[FAIL] %s" % context)

func _run() -> void:
	await process_frame
	_test_data()
	_test_schedule()
	await _test_playback()
	print("VERIFY_SKILL_VFX %d checks, %d failures" % [_checks, _failures])
	quit(0 if _failures == 0 else 1)

func _test_data() -> void:
	_check(SkillVfx.is_enabled(), "skill_vfx.json loads and art is enabled")
	var skills := SkillData.get_all_skills()
	var with_art := 0
	var bad: Array[String] = []
	var pixels := 0
	# Each job's per-direction polish (ninja DEC-346, lancer DEC-347) has a budget of its own, so it
	# never hides growth elsewhere. Path -> MB.
	var budgets := {
		SkillVfx.POLISH_CLIPS_PATHS[0]: 14,
		SkillVfx.POLISH_CLIPS_PATHS[1]: 28,
		SkillVfx.POLISH_CLIPS_PATHS[2]: 12,
		SkillVfx.POLISH_CLIPS_PATHS[3]: 28,
	}
	var polish_of: Dictionary = {} # "sid/clip" -> path
	var polish_pixels: Dictionary = {}
	for path: String in SkillVfx.POLISH_CLIPS_PATHS:
		polish_pixels[path] = 0
		var file: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
		var clips: Dictionary = (file as Dictionary).get("clips", {}) if file is Dictionary else {}
		for sid: String in clips:
			for clip: String in clips[sid]:
				polish_of["%s/%s" % [sid, clip]] = path
	var all_sids: Array[String] = []
	for sid: Variant in skills.keys():
		all_sids.append(str(sid))
	for extra_sid: Variant in SkillVfx._clips.keys():
		if not all_sids.has(str(extra_sid)):
			all_sids.append(str(extra_sid))
	for sid: String in all_sids:
		var layout: Dictionary = (SkillVfx._layout["skills"] as Dictionary).get(sid, {})
		if skills.has(sid) and not layout.is_empty():
			with_art += 1
		for entry: String in layout.keys():
			if not SkillVfx.has_entry(sid, entry):
				bad.append("%s.%s" % [sid, entry])
		for clip: String in (SkillVfx._clips.get(sid, {}) as Dictionary).keys():
			var c := SkillVfx.get_clip(sid, clip)
			var tex := SkillVfx.get_sheet(sid, clip)
			var cols := int(c["cols"])
			var rows := ceili(float(c["frames"]) / float(cols))
			if tex == null or tex.get_size() != Vector2(float(c["cell"][0]) * cols, float(c["cell"][1]) * rows):
				bad.append("sheet %s.%s" % [sid, clip])
			elif polish_of.has("%s/%s" % [sid, clip]):
				polish_pixels[polish_of["%s/%s" % [sid, clip]]] += int(tex.get_size().x * tex.get_size().y)
			else:
				pixels += int(tex.get_size().x * tex.get_size().y)
	_check(skills.size() == 26 and with_art == 26, "all 26 skills have a layout (%d)" % with_art)
	_check(bad.is_empty(), "every layout entry has its clip and every sheet matches its grid %s" % str(bad))
	_check(pixels * 4 < 32 * 1024 * 1024, "all job sheets except the polish sets stay under 32 MB of texture memory (%.1f MB)" % (pixels * 4 / 1048576.0))
	for path: String in budgets:
		var px := int(polish_pixels[path])
		_check(px > 0 and px * 4 < int(budgets[path]) * 1024 * 1024, "%s sheets stay under their own %d MB (%.1f MB)" % [path.get_file(), budgets[path], px * 4 / 1048576.0])

func _test_schedule() -> void:
	var host := Node2D.new()
	root.add_child(host)
	var barrage := SkillVfx.play(host, "SK-MEC-04", "once", Vector2.ZERO, {"size": 180.0, "hit_times": [0.5, 0.75, 1.0]})
	var hits: Array = SkillVfx.get_layout("SK-MEC-04", "once")["hits"]
	_check(is_equal_approx(barrage.frame_time(int(hits[0])), 0.5) and is_equal_approx(barrage.frame_time(int(hits[1])), 0.75) \
		and is_equal_approx(barrage.frame_time(int(hits[2])), 1.0), "barrage explosion frames land on the three damage waves")
	var meteor := SkillVfx.play(host, "SK-MAG-05", "once", Vector2.ZERO, {"size": 155.0, "hit_times": [0.6]})
	_check(is_equal_approx(meteor.frame_time(int((SkillVfx.get_layout("SK-MAG-05", "once")["hits"] as Array)[0])), 0.6), "meteor impact frame lands on the damage")
	var mono := true
	for fx: Node2D in [barrage, meteor]:
		for i in range(1, fx._starts.size()):
			mono = mono and fx._starts[i] > fx._starts[i - 1]
	_check(mono, "frame times always increase")
	var spin := SkillVfx.play(host, "SK-WAR-01", "spin_front", Vector2.ZERO, {"loop": true})
	spin.show_frame(-1)
	var hidden: bool = not spin.visible
	spin.show_frame(20)
	spin._process(1.0)
	_check(hidden and spin.visible and spin.get_frame() == 20, "art driven by a skill's own clock shows exactly the picture asked for")
	var charge := SkillVfx.play(host, "SK-LAN-02", "charge", Vector2.ZERO, {"fit": 1.0})
	_check(is_equal_approx(charge.clip_length(), 1.0), "charge art is stretched to the charge time")
	# Directional: the point `ref` px right of the anchor must end up `size` px towards `dir`.
	var layout := SkillVfx.get_layout("SK-LAN-01", "once")
	var ok := true
	for dir: Vector2 in [Vector2.RIGHT, Vector2.LEFT, Vector2.UP, Vector2.DOWN, Vector2(-1, 1).normalized()]:
		var fx := SkillVfx.play(host, "SK-LAN-01", "once", Vector2.ZERO, {"size": 130.0, "dir": dir})
		var tip := Vector2(48, 102) + Vector2(float(layout["ref"]), 0).rotated(deg_to_rad(float(layout["art_angle"])))
		ok = ok and (fx._matrix * tip).distance_to(dir * 130.0) < 0.1
	_check(ok, "thrust art points along the aim and spans the skill length in every direction")
	_check(SkillVfx.play(host, "SK-WAR-01", "no_such_clip", Vector2.ZERO) == null, "unknown clip returns null (vector fallback)")
	SkillVfx.set_enabled(false)
	_check(SkillVfx.play(host, "SK-WAR-02", "once", Vector2.ZERO) == null, "disabled art returns null (vector fallback)")
	SkillVfx.set_enabled(true)
	host.free()

func _wait(sec: float) -> void:
	var until := Time.get_ticks_msec() + int(sec * 1000.0)
	while Time.get_ticks_msec() < until:
		await process_frame

func _test_playback() -> void:
	var host := Node2D.new()
	root.add_child(host)
	var target := Node2D.new()
	host.add_child(target)
	var once := SkillVfx.play(host, "SK-WAR-02", "once", Vector2.ZERO, {"size": 108.0})
	var timed := SkillVfx.play(host, "SK-DRU-04", "loop", Vector2.ZERO, {"follow": target, "duration": 1.2})
	var endless := SkillVfx.play(host, "SK-NIN-02", "loop", Vector2.ZERO, {"follow": target, "loop": true})
	target.position = Vector2(120, 40)
	await _wait(0.4)
	_check(endless.global_position.distance_to(target.global_position) < 1.0, "a loop follows its target")
	await _wait(1.3)
	_check(not is_instance_valid(once), "a one-shot frees itself")
	_check(not is_instance_valid(timed), "a timed loop frees itself after its duration")
	_check(is_instance_valid(endless), "an open-ended loop keeps running")
	target.free()
	await _wait(0.6)
	_check(not is_instance_valid(endless), "an open-ended loop fades out when its target is gone")
	host.free()
