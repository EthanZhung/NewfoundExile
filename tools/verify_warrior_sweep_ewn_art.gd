extends SceneTree
## Verifies the approved male/female E/W/N warrior sweep art update (item 19):
## - All 36 replaced E/W/N PNGs exist, are 110x99, match the loaded SpriteFrames cache,
##   have boots aligned with attack_<dir>_0, match idle_<dir>_0 on frame 6, and differ from old art.
## - The other 5 directions (s, se, ne, nw, sw) are byte-for-byte untouched.
## - SK-WAR-02 (橫掃) hit timing (0.12 s), arc (135 deg), radius (125 px), and durations are unchanged.

const SkillData = preload("res://scripts/skills/skill_data.gd")
const WeaponHoldStyles = preload("res://scripts/equipment/weapon_hold_styles.gd")

const GENDERS: Array[String] = ["male", "female"]
const UPDATED_DIRS: Array[String] = ["e", "w", "n"]
const UNTOUCHED_DIRS: Array[String] = ["s", "se", "ne", "nw", "sw"]
const SWEEP_MS: Array[int] = [60, 60, 40, 40, 50, 50]
const EXPECTED_SIZE := Vector2i(110, 99)

## Combined SHA-256 of the 6 PNGs per (gender, direction) for the 5 untouched directions.
const UNTOUCHED_SHA256 := {
	"male_s": "1f347c8480ec1fda95b2614984540358b3347e3808c112de4b4321262c98f960",
	"male_se": "97d8f27f0d740974003779c9a9726daefb46c1771dd9700fdb3c4a9e828d779d",
	"male_ne": "322fdeb0301b0183514a0314528e8f4a6047aaa98c487e43efdc9b650fd519d6",
	"male_nw": "4ab3180e72b5e265a679c5cb8c2960114d39085b30d28614a0679bb478566c0b",
	"male_sw": "b341bb66b27fa9e52702859b9c9e225bad9794664deda9b0e86a66880e5ca25e",
	"female_s": "a96b48ab321505d8325d5d2cec39e2347426a4d8e6f6c8cd330bb735d4546edd",
	"female_se": "47c44010f311fc5a7b8ca154c2cec444fd8e48ad70c97ef7446d523ca5b6d2ce",
	"female_ne": "a4cf70564c5322220e7e318980ddd680df6580b30c2f06121c8f49989bccac25",
	"female_nw": "a5dd4f9e2faccc4f52ddb8bc0b0e3fa8ea8d7996515af6bf010ced1570521330",
	"female_sw": "fed92b0e6ca7c08578e59066e946fdff77eda0c78df7a6ef918269317e5d49f5",
}

## Combined SHA-256 of the old (pre-update) E/W/N frames so we verify replacement happened.
const OLD_EWN_SHA256 := {
	"male_e": "2f328af0a5e01e9b0974a3ad0d774c6d46974531a6e20e4ea9c6a43fbe6b2b7f",
	"male_w": "7ac8c8efba088a3ae6cf871ebcd331c8dce68ec62ffb383ffed9555dc867257f",
	"male_n": "4699369804db0b1fdfdc829501275bc5f634e04cee617c629477682494439df4",
	"female_e": "37eb95c6f01c3161cc91e857895f99c278ab888ae38563597babbace51823008",
	"female_w": "c2d78daefb81ad78d28daeb6d6bfa792decf93c9e33547106d1ed1dca5ed772d",
	"female_n": "07be816931970a639c102327e383e5f227ae36e45b32db2ecb7123a201e2c78e",
}

var _checks := 0
var _failures := 0

func _initialize() -> void:
	_run.call_deferred()
	create_timer(60.0).timeout.connect(func():
		printerr("[FAIL] verify_warrior_sweep_ewn_art timed out")
		quit(1)
	)

func _check(ok: bool, context: String) -> void:
	_checks += 1
	if ok:
		print("  ok  %s" % context)
	else:
		_failures += 1
		printerr("[FAIL] %s" % context)

func _dir_sha256(gender: String, dir_id: String) -> String:
	var ctx := HashingContext.new()
	ctx.start(HashingContext.HASH_SHA256)
	for f in range(6):
		var path := "res://assets/characters/v2/warrior/%s_sword_sweep/sweep_%s_%d.png" % [gender, dir_id, f]
		var bytes := FileAccess.get_file_as_bytes(path)
		if bytes.is_empty():
			return ""
		ctx.update(bytes)
	return ctx.finish().hex_encode()

func _boot_row(img: Image) -> int:
	for y in range(img.get_height() - 1, 0, -1):
		var n := 0
		for x in range(img.get_width()):
			var c := img.get_pixel(x, y)
			if c.a > 0.7 and c.r > c.b + 0.08 and c.r < 0.6:
				n += 1
		if n >= 4:
			return y
	return 0

func _visible_pixels_equal(a: Image, b: Image) -> bool:
	if a == null or b == null or a.get_size() != b.get_size():
		return false
	for y in range(a.get_height()):
		for x in range(a.get_width()):
			var ca := a.get_pixel(x, y)
			var cb := b.get_pixel(x, y)
			if ca.a8 != cb.a8:
				return false
			if ca.a8 > 0 and (ca.r8 != cb.r8 or ca.g8 != cb.g8 or ca.b8 != cb.b8):
				return false
	return true

func _run() -> void:
	var art: Node = root.get_node("PixelArt")
	WeaponHoldStyles.reload()
	var cfg: Dictionary = WeaponHoldStyles.armed_set_for("warrior", "weapon_warrior_greatsword")
	_check(not cfg.is_empty(), "warrior sword armed set config exists")

	var updated_count := 0
	for g: String in GENDERS:
		var sf: SpriteFrames = art.get_armed_sprite_frames(cfg["frames"], g, cfg["skill_frames"])
		_check(sf != null, "%s warrior armed SpriteFrames loads" % g)
		if sf == null:
			continue

		var bad_ewn: Array[String] = []
		var bad_cache: Array[String] = []
		var bad_boots: Array[String] = []
		var bad_f6: Array[String] = []
		for d: String in UPDATED_DIRS:
			var anim := "sweep_" + d
			var key := "%s_%s" % [g, d]
			var hash_now := _dir_sha256(g, d)
			_check(hash_now != "" and hash_now != str(OLD_EWN_SHA256[key]), "%s %s PNGs are updated from old art" % [g, d])
			if not sf.has_animation(anim) or sf.get_frame_count(anim) != 6 or sf.get_animation_loop(anim):
				bad_ewn.append(anim)
				continue
			var rest_boot := _boot_row(sf.get_frame_texture("attack_" + d, 0).get_image())
			for f in range(6):
				var res_path := "res://assets/characters/v2/warrior/%s_sword_sweep/%s_%d.png" % [g, anim, f]
				var abs_path := ProjectSettings.globalize_path(res_path)
				var disk_img := Image.load_from_file(abs_path)
				var tex := sf.get_frame_texture(anim, f)
				var ms := roundi(sf.get_frame_duration(anim, f) / sf.get_animation_speed(anim) * 1000.0)
				if not FileAccess.file_exists(res_path) or disk_img == null or disk_img.get_size() != EXPECTED_SIZE \
						or disk_img.is_invisible() or tex == null or tex.get_size() != Vector2(EXPECTED_SIZE) \
						or tex.resource_path != res_path or ms != SWEEP_MS[f]:
					bad_ewn.append("%s_%d" % [anim, f])
					continue
				updated_count += 1
				if not _visible_pixels_equal(tex.get_image(), disk_img):
					bad_cache.append("%s_%d" % [anim, f])
				if absi(_boot_row(disk_img) - rest_boot) > 2:
					bad_boots.append("%s_%d" % [anim, f])
			var idle_path := ProjectSettings.globalize_path("res://assets/characters/v2/warrior/%s_sword/idle_%s_0.png" % [g, d])
			var f6_path := ProjectSettings.globalize_path("res://assets/characters/v2/warrior/%s_sword_sweep/%s_5.png" % [g, anim])
			if not _visible_pixels_equal(Image.load_from_file(f6_path), Image.load_from_file(idle_path)):
				bad_f6.append(anim)

		_check(bad_ewn.is_empty(), "%s E/W/N: 18 frames exist, 110x99, 60/60/40/40/50/50 ms (bad: %s)" % [g, str(bad_ewn)])
		_check(bad_cache.is_empty(), "%s E/W/N: imported SpriteFrames cache matches disk PNGs (stale: %s)" % [g, str(bad_cache)])
		_check(bad_boots.is_empty(), "%s E/W/N: boots align within 2 px of attack_<dir>_0 (off: %s)" % [g, str(bad_boots)])
		_check(bad_f6.is_empty(), "%s E/W/N: frame 6 matches idle_<dir>_0 (mismatch: %s)" % [g, str(bad_f6)])

		var bad_other: Array[String] = []
		for d: String in UNTOUCHED_DIRS:
			var anim := "sweep_" + d
			var key := "%s_%s" % [g, d]
			if _dir_sha256(g, d) != str(UNTOUCHED_SHA256[key]):
				bad_other.append(anim + ":hash")
			if not sf.has_animation(anim) or sf.get_frame_count(anim) != 6 or sf.get_animation_loop(anim):
				bad_other.append(anim + ":anim")
				continue
			for f in range(6):
				var tex := sf.get_frame_texture(anim, f)
				var ms := roundi(sf.get_frame_duration(anim, f) / sf.get_animation_speed(anim) * 1000.0)
				if tex == null or tex.get_size() != Vector2(EXPECTED_SIZE) or ms != SWEEP_MS[f]:
					bad_other.append("%s_%d" % [anim, f])
		_check(bad_other.is_empty(), "%s other 5 directions (S/SE/NE/NW/SW) untouched and 110x99 (bad: %s)" % [g, str(bad_other)])

	_check(updated_count == 36, "total verified E/W/N updated frames == 36 (got %d)" % updated_count)

	# Verify SK-WAR-02 (橫掃) timing, arc, range and stats are unchanged.
	var sk: Dictionary = SkillData.get_skill("SK-WAR-02")
	var m: Dictionary = sk.get("mechanics", {})
	_check(
		str(sk.get("job_id", "")) == "warrior"
		and str(sk.get("slot", "")) == "Q"
		and str(sk.get("name", "")) == "橫掃"
		and is_equal_approx(float(sk.get("damage_mult", 0.0)), 2.0)
		and int(sk.get("hits", 0)) == 1
		and is_equal_approx(float(sk.get("radius_px", 0.0)), 125.0)
		and is_equal_approx(float(sk.get("cooldown_sec", 0.0)), 5.0),
		"SK-WAR-02 basic stats and radius (125 px, CD 5.0 s, mult 2.0) unchanged"
	)
	_check(
		str(m.get("shape", "")) == "arc_front"
		and is_equal_approx(float(m.get("arc_degrees", 0.0)), 135.0)
		and not bool(m.get("hits_behind", true))
		and is_equal_approx(float(m.get("hit_sec", 0.0)), 0.12)
		and is_equal_approx(float(m.get("recover_sec", 0.0)), 0.30)
		and is_equal_approx(float(m.get("action_unlock_sec", 0.0)), 0.30)
		and str(m.get("body_clip", "")) == "sweep"
		and int(m.get("body_clip_hit_frame", -1)) == 2
		and is_equal_approx(float(m.get("body_clip_hit_hold_sec", 0.0)), 0.09),
		"SK-WAR-02 timing (hit 0.12 s, recover 0.30 s) and arc (135 deg) unchanged"
	)

	print("VERIFY_WARRIOR_SWEEP_EWN_ART %d checks, %d failures" % [_checks, _failures])
	quit(0 if _failures == 0 else 1)
