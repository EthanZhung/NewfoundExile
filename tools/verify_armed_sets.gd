extends SceneTree
## WP-004: armed animation sets (weapon drawn into the body art).
## godot --headless --path . --script res://tools/verify_armed_sets.gd
##
## Checks that every configured armed set loads for both genders with all 8 directions of
## idle / walk / jump / attack / die (6 frames, 110x99), and that a ninja holding a dagger
## switches to it, hides the floating weapon, and switches back for other weapons.

var WeaponHoldStyles: GDScript
var PixelArt: Node
var _checks := 0
var _failures := 0

const DIRS8: Array[String] = ["s", "se", "e", "ne", "n", "nw", "w", "sw"]
const MOTIONS: Array[String] = ["idle", "walk", "jump", "attack", "die"]
## WP-006: job -> armed set name, icons it covers, motions that must use the armed art (the
## others fall back to the job's normal frames) and the idle frame count / idle source file.
const EXPECTED := {
	"novice": {"name": "dagger", "icons": ["weapon_warrior_greatsword", "weapon_ninja_dagger", "weapon_lancer_lance"], "armed": ["idle", "walk", "jump", "attack"], "idle_frames": 1, "idle_src": "jump_%s_0"},
	"ninja": {"name": "dagger", "icons": ["weapon_ninja_dagger"], "armed": ["idle", "walk", "jump", "attack"], "idle_frames": 6, "idle_src": "idle_%s_0"},
	"warrior": {"name": "sword", "icons": ["weapon_warrior_greatsword", "weapon_warrior_greataxe", "weapon_warrior_warhammer"], "armed": ["idle", "walk", "jump", "attack"], "idle_frames": 6, "idle_src": "idle_%s_0"},
	"lancer": {"name": "spear", "icons": ["weapon_lancer_lance", "weapon_lancer_spear"], "armed": ["idle", "walk", "jump", "attack", "die"], "idle_frames": 1, "idle_src": "jump_%s_0"},
	"mechanist": {"name": "gun", "icons": ["weapon_mechanist_pistol", "weapon_mechanist_cannon", "weapon_mechanist_smg"], "armed": ["idle", "walk", "jump", "attack", "die"], "idle_frames": 1, "idle_src": "attack_%s_0"},
}

func _initialize() -> void:
	_run.call_deferred()
	create_timer(90.0).timeout.connect(func():
		printerr("[FAIL] armed set verification timed out")
		quit(1)
	)

func _check(ok: bool, context: String) -> void:
	_checks += 1
	if ok:
		print("  ok  %s" % context)
	else:
		_failures += 1
		printerr("[FAIL] %s" % context)

func _run() -> void:
	PixelArt = root.get_node("PixelArt")
	# This checks the files of the normal set; verify_hd_character compares the 2x set with it (DEC-386).
	PixelArt.hd_art = {"characters": false}
	WeaponHoldStyles = load("res://scripts/equipment/weapon_hold_styles.gd")
	WeaponHoldStyles.reload()
	_check_config()
	_check_sources()
	await _check_runtime()
	await _check_bot()
	print("VERIFY_ARMED_SETS %d checks, %d failures" % [_checks, _failures])
	quit(0 if _failures == 0 else 1)

func _check_config() -> void:
	var sets: Dictionary = WeaponHoldStyles.get_config().get("armed_sets", {})
	_check(not WeaponHoldStyles.armed_set_for("ninja", "weapon_ninja_dagger").is_empty(), "ninja dagger -> armed set")
	_check(WeaponHoldStyles.armed_set_for("ninja", "weapon_ninja_shuriken").is_empty(), "ninja shuriken keeps the overlay")
	_check(WeaponHoldStyles.armed_set_for("warrior", "weapon_ninja_dagger").is_empty(), "armed sets are per job")
	# WP-005 / WP-006: each job's set covers all its class / job weapons.
	for job: String in EXPECTED.keys():
		for icon: String in EXPECTED[job]["icons"]:
			_check(str(WeaponHoldStyles.armed_set_for(job, icon).get("name", "")) == EXPECTED[job]["name"], "%s %s -> %s set" % [job, icon, EXPECTED[job]["name"]])
	_check(WeaponHoldStyles.armed_set_for("lancer", "weapon_warrior_greatsword").is_empty(), "lancer has no sword set")
	# WP-007: every starter weapon a novice can choose shows the knife; only melee ones slash.
	var item_db: Node = root.get_node("ItemDB")
	for wid: String in item_db.STARTER_WEAPON_IDS:
		var info: Dictionary = item_db.get_item(wid)
		var starter_set: Dictionary = WeaponHoldStyles.armed_set_for("novice", str(info["icon"]))
		_check(str(starter_set.get("frames", "")).contains("novice/%s_dagger/"), "novice %s -> knife art" % wid)
		_check(bool(starter_set.get("swing_arc", false)) != bool(info.get("ranged", false)), "novice %s slash arc only when melee" % wid)
	_check(WeaponHoldStyles.armed_set_for("novice", "class_unarmed").is_empty(), "bare-handed novice stays bare-handed")
	for job: String in sets.keys():
		if job.begins_with("_") or not (sets[job] is Array):
			continue
		for entry: Dictionary in sets[job]:
			for gender in ["male", "female"]:
				var tag := "%s/%s/%s" % [job, entry.get("name", "?"), gender]
				var sf: SpriteFrames = PixelArt.get_armed_sprite_frames(str(entry.get("frames", "")), gender)
				_check(sf != null, "%s frames load" % tag)
				if sf == null:
					continue
				var missing := 0
				var bad_size := 0
				for m in MOTIONS:
					for d in DIRS8:
						var anim := "%s_%s" % [m, d]
						# WP-005: idle may be a single held frame (an armed attack frame) when the
						# art delivery has no 待機 motion.
						var want_counts := [1, 6] if m == "idle" else [6]
						if not sf.has_animation(anim) or not (sf.get_frame_count(anim) in want_counts):
							missing += 1
							continue
						for i in sf.get_frame_count(anim):
							var tex := sf.get_frame_texture(anim, i)
							if tex == null or tex.get_width() != 110 or tex.get_height() != 99:
								bad_size += 1
				_check(missing == 0, "%s has 5 motions x 8 dirs (6 frames; idle 1 or 6) (missing %d)" % [tag, missing])
				_check(bad_size == 0, "%s frames are 110x99 (bad %d)" % [tag, bad_size])
				_check(sf.get_animation_loop("walk_s") and sf.get_animation_loop("idle_s"), "%s walk/idle loop" % tag)
				_check(not sf.get_animation_loop("attack_s") and not sf.get_animation_loop("die_s"), "%s attack/die play once" % tag)

## WP-006: armed motions really come from the armed folder; only motions without art fall back.
func _check_sources() -> void:
	for job: String in EXPECTED.keys():
		var exp: Dictionary = EXPECTED[job]
		for gender in ["male", "female"]:
			var base := "res://assets/characters/v2/%s/%s" % [job, gender]
			var sf: SpriteFrames = PixelArt.get_armed_sprite_frames("res://assets/characters/v2/%s/%%s_%s/sprite_frames.tres" % [job, exp["name"]], gender)
			if sf == null:
				_check(false, "%s/%s armed frames load" % [job, gender])
				continue
			for m in MOTIONS:
				var folder: String = "%s_%s/" % [base, exp["name"]] if m in exp["armed"] else base + "/"
				var wrong := 0
				var order := 0
				for d in DIRS8:
					var anim := "%s_%s" % [m, d]
					for i in sf.get_frame_count(anim):
						var path := sf.get_frame_texture(anim, i).resource_path
						if not path.begins_with(folder):
							wrong += 1
						var want: String = "%s_%d" % [anim, i] if m != "idle" else str(exp["idle_src"] % d).trim_suffix("_0") + "_%d" % i
						if path.get_file().get_basename() != want:
							order += 1
				_check(wrong == 0 and order == 0, "%s/%s %s uses %s (wrong folder %d, wrong frame %d)" % [job, gender, m, folder.get_file() if folder.get_file() != "" else folder.trim_suffix("/").get_file(), wrong, order])
			_check(sf.get_frame_count("idle_s") == int(exp["idle_frames"]), "%s/%s idle has %d frame(s)" % [job, gender, exp["idle_frames"]])

func _check_runtime() -> void:
	var scene: PackedScene = load("res://scenes/player.tscn")
	# [job, equipped weapon id ("" = class default), expect armed]
	var cases := [
		["ninja", "", true],
		["ninja", "weapon_ninja_dagger", true],
		["ninja", "weapon_ninja_shuriken", false],
		["warrior", "", true],
		["warrior", "weapon_warrior_greataxe", true],
		["lancer", "", true],
		["lancer", "weapon_lancer_spear", true],
		["mechanist", "", true],
		["mechanist", "weapon_mechanist_cannon", true],
		["mechanist", "weapon_mechanist_smg", true],
		["novice", "", false],
		["novice", "starter_warrior", true],
		["novice", "starter_lancer", true],
		["novice", "starter_mechanist", true],
	]
	for c in cases:
		for gender in ["male", "female"]:
			var p: CharacterBody2D = scene.instantiate()
			root.add_child(p)
			p.job_id = c[0]
			p.gender = gender
			for cam in p.find_children("*", "Camera2D", true, false):
				cam.queue_free()
			p.set_physics_process(false)
			p.set_process(false)
			await process_frame
			p.selected_slot = 0
			p.call("_sync_default_weapon_slot")
			if c[1] != "":
				p.equipment_slots["weapon"] = {"id": c[1], "slot": "weapon", "rarity": "rare"}
			p.set("_facing", "s")
			p.call("_apply_character_frames", true)
			p.call("_refresh_held_tool")
			p.call("_update_held_tool_pose", false)
			var tag := "%s:%s:%s" % [c[0], c[1] if c[1] != "" else "default", gender]
			var armed: bool = p.call("is_using_armed_set")
			var tool_sprite: Sprite2D = p.get("_tool_sprite")
			var spr: AnimatedSprite2D = p.get("_sprite")
			_check(armed == c[2], "%s armed set = %s" % [tag, c[2]])
			if c[2]:
				_check(tool_sprite == null or not tool_sprite.visible, "%s floating weapon hidden" % tag)
				var set_name: String = EXPECTED[c[0]]["name"]
				_check(str(spr.sprite_frames.resource_path).contains("_" + set_name), "%s body uses the %s frames" % [tag, set_name])
				_check(spr.sprite_frames.has_animation("idle_s") and spr.sprite_frames.get_frame_count("attack_s") == 6, "%s armed idle + attack present" % tag)
				var tint: Color = p.call("_armed_swing_tint")
				_check(c[1] == "" or tint.a > 0.0, "%s slash tinted by weapon rarity" % tag)
				# Selecting a non-weapon hotbar item leaves the armed set.
				p.slots[1] = {"id": "hp_potion", "count": 1}
				p.selected_slot = 1
				p.call("_apply_character_frames", false)
				_check(not bool(p.call("is_using_armed_set")), "%s potion selected -> normal frames" % tag)
				p.selected_slot = 0
				p.call("_apply_character_frames", false)
				_check(bool(p.call("is_using_armed_set")), "%s back to weapon -> armed frames" % tag)
				# WP-006: the weapon stays in hand for the whole cycle, including death art if any.
				p.call("_apply_hp_loss", 999999, Vector2.ZERO)
				var die_path := spr.sprite_frames.get_frame_texture(spr.animation, 5).resource_path
				_check(str(spr.animation) == "die_s" and die_path.contains("_%s/" % set_name) == ("die" in EXPECTED[c[0]]["armed"]),
					"%s death plays %s" % [tag, die_path.trim_prefix("res://assets/characters/v2/")])
			else:
				_check(not _is_armed_path(str(spr.sprite_frames.resource_path)), "%s keeps normal frames" % tag)
			p.queue_free()
			await process_frame

func _is_armed_path(path: String) -> bool:
	for job: String in EXPECTED.keys():
		if path.contains("_%s/" % EXPECTED[job]["name"]):
			return true
	return false

func _check_bot() -> void:
	# Not added to the tree (bot _ready needs a world); only the frame selection is checked.
	var bot := CharacterBody2D.new()
	bot.set_script(load("res://scripts/bot_adventurer.gd"))
	bot.set("gender", "female")
	var spr := AnimatedSprite2D.new()
	bot.set("_sprite", spr)
	for job: String in EXPECTED.keys():
		if job == "novice":
			continue # novice bots fight bare-handed (class_unarmed)
		bot.set("job_id", job)
		bot.call("_apply_character_frames")
		_check(spr.sprite_frames != null and str(spr.sprite_frames.resource_path).contains("female_%s/" % EXPECTED[job]["name"]), "%s bot uses the %s set" % [job, EXPECTED[job]["name"]])
	bot.set("job_id", "mage")
	bot.call("_apply_character_frames")
	_check(not _is_armed_path(str(spr.sprite_frames.resource_path)), "mage bot keeps its frames")
	spr.free()
	bot.free()
	await process_frame
