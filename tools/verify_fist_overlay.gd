extends SceneTree
## WP-003: fist-front layer + optional native in-hand weapon sprites.
## godot --headless --path . --script res://tools/verify_fist_overlay.gd
##
## Checks, for every v2 job and gender, that the weapon fist can be cut out of the idle and
## walk frames near the hand anchor, and that a player holding a weapon in front of the body
## shows the fist layer above the weapon.

var HandAnchors: GDScript
var WeaponHoldStyles: GDScript
var FistOverlay: GDScript
var PixelArt: Node
var _checks := 0
var _failures := 0

const DIRS_FRONT: Array[String] = ["s", "se", "e", "w", "sw"]
## Share of front-facing idle/walk frames where the fist must be found.
const MIN_FOUND_RATE := 0.8
## The fist centre must lie within this many canvas px of the stored anchor.
const MAX_CENTROID_DIST := 6.0

func _initialize() -> void:
	_run.call_deferred()
	create_timer(90.0).timeout.connect(func():
		printerr("[FAIL] fist overlay verification timed out")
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
	HandAnchors = load("res://scripts/equipment/hand_anchors.gd")
	WeaponHoldStyles = load("res://scripts/equipment/weapon_hold_styles.gd")
	FistOverlay = load("res://scripts/equipment/fist_overlay.gd")
	HandAnchors.reload()
	WeaponHoldStyles.reload()
	# The fist layer only exists with the floating weapon overlay, which is off by default (WP-005).
	WeaponHoldStyles.set_held_overlay_override(1)
	FistOverlay.clear_cache()
	_check_config()
	_check_patches()
	await _check_runtime()
	print("VERIFY_FIST_OVERLAY %d checks, %d failures" % [_checks, _failures])
	WeaponHoldStyles.set_held_overlay_override(-1)
	quit(0 if _failures == 0 else 1)

func _check_config() -> void:
	var cfg: Dictionary = WeaponHoldStyles.get_config()
	var held: Dictionary = cfg.get("held_sprites", {})
	_check(not held.is_empty(), "weapon_hold_styles.json has held_sprites")
	var grips: Dictionary = held.get("grip_px", {})
	for k in ["up", "right", "center"]:
		_check(grips.get(k) is Array and (grips[k] as Array).size() == 2, "held_sprites.grip_px.%s defined" % k)
	_check(WeaponHoldStyles.get_held_sprite("no_such_weapon_icon").is_empty(), "missing _held art falls back to the icon")
	_check(WeaponHoldStyles.follow_value("fist_front_layer", 0.0) > 0.5, "fist_front_layer enabled")

func _v2_jobs() -> Array:
	var out: Array = []
	for job: String in PixelArt.CHARACTER_JOBS.keys():
		# WP-005: jobs whose weapon is drawn into the art (魔法師 grimoire, 德魯伊 staff) hold it
		# in their hands, so there is no bare fist to cut a front layer from.
		if bool(PixelArt.CHARACTER_JOBS[job].get("in_sprite_weapon", false)):
			continue
		if PixelArt.CHARACTER_JOBS[job].has("sprite_frames_path") and HandAnchors.has_job(job):
			out.append(job)
	return out

func _check_patches() -> void:
	for job: String in _v2_jobs():
		for gender in ["male", "female"]:
			var sf: SpriteFrames = PixelArt.get_character_sprite_frames(job, gender)
			if sf == null:
				continue
			var total := 0
			var found := 0
			var far := 0
			for dir: String in DIRS_FRONT:
				for prefix in ["idle_", "walk_"]:
					var anim: String = prefix + dir
					if not sf.has_animation(anim):
						continue
					for f in range(sf.get_frame_count(anim)):
						var a: Variant = HandAnchors.get_anchor(job, gender, anim, f, 0.0)
						if a == null:
							continue
						total += 1
						var canvas: Vector2 = FistOverlay.local_to_canvas(a, HandAnchors.SPRITE_OFFSET, HandAnchors.SPRITE_SCALE, HandAnchors.CANVAS_CENTER)
						var patch: Dictionary = FistOverlay.get_patch(sf.get_frame_texture(anim, f), canvas)
						if patch.is_empty():
							continue
						found += 1
						var rect: Rect2i = patch["rect"]
						if rect.size.x > 16 or rect.size.y > 16:
							far += 1
						elif (patch["centroid"] as Vector2).distance_to(canvas) > MAX_CENTROID_DIST:
							far += 1
			var rate := float(found) / float(maxi(1, total))
			_check(total > 0 and rate >= MIN_FOUND_RATE, "%s/%s fist found in %d/%d front idle+walk frames" % [job, gender, found, total])
			_check(far <= int(total * 0.1), "%s/%s fist patches small and near the anchor (%d outliers)" % [job, gender, far])

func _check_runtime() -> void:
	var scene: PackedScene = load("res://scenes/player.tscn")
	var cases := [["novice", "novice_club"], ["novice", "novice_dagger"], ["warrior", "battle_axe"]] # novice starter / ninja / 劍士 / 槍騎兵 / 機械師 class weapons use armed sets (WP-004/005/006), see verify_armed_sets.gd
	for c in cases:
		var p: CharacterBody2D = scene.instantiate()
		root.add_child(p)
		p.job_id = c[0]
		p.gender = "male"
		for cam in p.find_children("*", "Camera2D", true, false):
			cam.queue_free()
		p.set_physics_process(false)
		p.set_process(false)
		await process_frame
		p.selected_slot = 0
		p.call("_sync_default_weapon_slot")
		if c[1] != "":
			p.equipment_slots["weapon"] = {"id": c[1], "slot": "weapon"}
		p.set("_facing", "s")
		p.call("_apply_character_frames", true)
		p.call("_refresh_held_tool")
		var spr: AnimatedSprite2D = p.get("_sprite")
		spr.play("idle_s")
		spr.pause()
		p.call("_update_held_tool_pose", false)
		var fist: Sprite2D = p.get("_fist_sprite")
		var tool_sprite: Sprite2D = p.get("_tool_sprite")
		_check(tool_sprite != null and tool_sprite.visible, "%s:%s weapon visible facing s" % c)
		_check(fist != null and fist.visible, "%s:%s fist layer drawn over the weapon facing s" % c)
		if fist != null:
			_check(fist.z_index + spr.z_index > int((p.get("_tool_pivot") as Node2D).z_index), "%s:%s fist z above weapon" % c)
		# Back-facing: weapon behind the body, no extra fist layer needed.
		p.set("_facing", "n")
		p.call("_apply_character_frames", true)
		spr.play("idle_n")
		spr.pause()
		p.call("_update_held_tool_pose", false)
		_check(fist != null and not fist.visible, "%s:%s no fist layer when the weapon is behind the body (n)" % c)
		p.queue_free()
		await process_frame
