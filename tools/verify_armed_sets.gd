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
	WeaponHoldStyles = load("res://scripts/equipment/weapon_hold_styles.gd")
	WeaponHoldStyles.reload()
	_check_config()
	await _check_runtime()
	await _check_bot()
	print("VERIFY_ARMED_SETS %d checks, %d failures" % [_checks, _failures])
	quit(0 if _failures == 0 else 1)

func _check_config() -> void:
	var sets: Dictionary = WeaponHoldStyles.get_config().get("armed_sets", {})
	_check(sets.has("ninja"), "armed_sets has ninja")
	_check(not WeaponHoldStyles.armed_set_for("ninja", "weapon_ninja_dagger").is_empty(), "ninja dagger -> armed set")
	_check(WeaponHoldStyles.armed_set_for("ninja", "weapon_ninja_shuriken").is_empty(), "ninja shuriken keeps the overlay")
	_check(WeaponHoldStyles.armed_set_for("warrior", "weapon_ninja_dagger").is_empty(), "armed sets are per job")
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
						if not sf.has_animation(anim) or sf.get_frame_count(anim) != 6:
							missing += 1
							continue
						for i in 6:
							var tex := sf.get_frame_texture(anim, i)
							if tex == null or tex.get_width() != 110 or tex.get_height() != 99:
								bad_size += 1
				_check(missing == 0, "%s has 5 motions x 8 dirs x 6 frames (missing %d)" % [tag, missing])
				_check(bad_size == 0, "%s frames are 110x99 (bad %d)" % [tag, bad_size])
				_check(sf.get_animation_loop("walk_s") and sf.get_animation_loop("idle_s"), "%s walk/idle loop" % tag)
				_check(not sf.get_animation_loop("attack_s") and not sf.get_animation_loop("die_s"), "%s attack/die play once" % tag)

func _check_runtime() -> void:
	var scene: PackedScene = load("res://scenes/player.tscn")
	# [job, equipped weapon id ("" = class default), expect armed]
	var cases := [
		["ninja", "", true],
		["ninja", "weapon_ninja_dagger", true],
		["ninja", "weapon_ninja_shuriken", false],
		["warrior", "", false],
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
				_check(str(spr.sprite_frames.resource_path).contains("_dagger"), "%s body uses the dagger frames" % tag)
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
			else:
				_check(not str(spr.sprite_frames.resource_path).contains("_dagger"), "%s keeps normal frames" % tag)
			p.queue_free()
			await process_frame

func _check_bot() -> void:
	# Not added to the tree (bot _ready needs a world); only the frame selection is checked.
	var bot := CharacterBody2D.new()
	bot.set_script(load("res://scripts/bot_adventurer.gd"))
	bot.set("job_id", "ninja")
	bot.set("gender", "female")
	var spr := AnimatedSprite2D.new()
	bot.set("_sprite", spr)
	bot.call("_apply_character_frames")
	_check(spr.sprite_frames != null and str(spr.sprite_frames.resource_path).contains("female_dagger"), "ninja bot uses the dagger set")
	bot.set("job_id", "warrior")
	bot.call("_apply_character_frames")
	_check(not str(spr.sprite_frames.resource_path).contains("_dagger"), "warrior bot keeps its frames")
	spr.free()
	bot.free()
	await process_frame
