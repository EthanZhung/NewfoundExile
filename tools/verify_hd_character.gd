extends SceneTree
## HD-CHAR-01 (DEC-382): the 2x frame sets in assets/characters/v2_hd/ play exactly like the normal
## ones and cover the same place in the world; data/config/hd_characters.json turns them off.

const ARMED := "res://assets/characters/v2/warrior/%s_sword/sprite_frames.tres"
const SKILLS := ["combo", "sweep", "whirl", "slam"]

var _checks := 0
var _failures := 0

func _initialize() -> void:
	create_timer(60.0).timeout.connect(func():
		printerr("[FAIL] verify_hd_character timed out")
		quit(1))
	_run.call_deferred()

func _check(ok: bool, context: String) -> void:
	_checks += 1
	if not ok:
		_failures += 1
		printerr("[FAIL] %s" % context)

func _run() -> void:
	var art: Node = root.get_node("PixelArt")
	var skill_paths := SKILLS.map(func(s: String) -> String: return "res://assets/characters/v2/warrior/%s_sword_" + s + "/sprite_frames.tres")
	art.set("hd_characters", false)
	var normal: SpriteFrames = art.get_armed_sprite_frames(ARMED, "male", skill_paths)
	_check(not normal.resource_path.contains("v2_hd"), "switched off: the normal pictures are used")
	art.set("hd_characters", true)
	# A bot asks for the set without the skills first; the player's request must not halve it again.
	art.get_armed_sprite_frames(ARMED, "male")
	var hd: SpriteFrames = art.get_armed_sprite_frames(ARMED, "male", skill_paths)
	_check(hd.resource_path.contains("v2_hd"), "switched on: the 2x pictures are used")
	_check(not art.get_armed_sprite_frames(ARMED, "female", skill_paths).resource_path.contains("v2_hd"), "a set without 2x pictures keeps the normal ones")
	_check(hd.get_animation_names() == normal.get_animation_names(), "same animations")
	var bad_time := 0
	var bad_size := 0
	var bad_pixels := 0
	var bad_box := 0
	var pictures := {}
	for anim: StringName in normal.get_animation_names():
		if hd.get_frame_count(anim) != normal.get_frame_count(anim) or hd.get_animation_speed(anim) != normal.get_animation_speed(anim) or hd.get_animation_loop(anim) != normal.get_animation_loop(anim):
			bad_time += 1
			continue
		for i in range(normal.get_frame_count(anim)):
			var a := normal.get_frame_texture(anim, i)
			var b := hd.get_frame_texture(anim, i)
			if normal.get_frame_duration(anim, i) != hd.get_frame_duration(anim, i):
				bad_time += 1
			if a.get_size() != b.get_size() or b.get_meta("normal_picture", "") != a.resource_path:
				bad_size += 1
			if pictures.has(b):
				continue
			pictures[b] = true
			var big := b.get_image()
			if Vector2(big.get_size()) != a.get_size() * 2.0:
				bad_pixels += 1
				continue
			# The figure stands on the same spot: its outline differs by less than
			# 3 normal pixels (the faint end of a sword trail fades out a little sooner when small).
			var want := Rect2(a.get_image().get_used_rect())
			var got := Rect2(big.get_used_rect())
			var off := ((got.position / 2.0 - want.position).abs()).max((got.end / 2.0 - want.end).abs())
			if maxf(off.x, off.y) >= 3.0:
				bad_box += 1
	_check(bad_time == 0, "same frame count, speed, loop and frame times (%d wrong)" % bad_time)
	_check(bad_size == 0, "every picture reports the normal size and names its normal picture (%d wrong)" % bad_size)
	_check(bad_pixels == 0, "every picture has twice the pixels (%d wrong)" % bad_pixels)
	_check(bad_box == 0, "every figure stands where the normal one does (%d wrong)" % bad_box)
	_check(pictures.size() == 684, "all 684 pictures are covered (%d)" % pictures.size())
	print("VERIFY_HD_CHARACTER %d checks, %d failures" % [_checks, _failures])
	quit(0 if _failures == 0 else 1)
