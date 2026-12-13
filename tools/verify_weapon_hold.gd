extends SceneTree
## PR-10b: per-frame weapon hand anchors + weapon hold styles.
## godot --headless --path . --script res://tools/verify_weapon_hold.gd

var HandAnchors: GDScript
var WeaponHoldStyles: GDScript
var _checks := 0
var _failures := 0
var _holder: Node2D
var PixelArt: Node
var ItemDB: Node

const ANIMS: Array[String] = ["idle", "walk", "attack", "jump"]
const DIRS: Array[String] = ["s", "se", "e", "ne", "n", "nw", "w", "sw"]

func _initialize() -> void:
	_run.call_deferred()
	create_timer(60.0).timeout.connect(func():
		printerr("[FAIL] weapon hold verification timed out")
		quit(1)
	)

func _check(ok: bool, context: String) -> void:
	_checks += 1
	if not ok:
		_failures += 1
		printerr("[FAIL] %s" % context)

func _run() -> void:
	PixelArt = root.get_node("PixelArt")
	ItemDB = root.get_node("ItemDB")
	HandAnchors = load("res://scripts/equipment/hand_anchors.gd")
	WeaponHoldStyles = load("res://scripts/equipment/weapon_hold_styles.gd")
	HandAnchors.reload()
	WeaponHoldStyles.reload()
	_check_anchor_data()
	_check_style_data()
	await _check_overlay_hidden_default()
	# The floating weapon overlay is off by default (WP-005); the hold-style checks below
	# exercise the overlay itself, so force it on for them.
	WeaponHoldStyles.set_held_overlay_override(1)
	await _check_runtime()
	WeaponHoldStyles.set_held_overlay_override(-1)
	print("VERIFY_WEAPON_HOLD %d checks, %d failures" % [_checks, _failures])
	quit(0 if _failures == 0 else 1)

func _v2_jobs() -> Array:
	var out: Array = []
	for job: String in PixelArt.CHARACTER_JOBS.keys():
		if PixelArt.CHARACTER_JOBS[job].has("sprite_frames_path"):
			out.append(job)
	return out

func _check_anchor_data() -> void:
	_check(FileAccess.file_exists(HandAnchors.ANCHORS_PATH), "hand_anchors.json exists")
	var jobs := _v2_jobs()
	_check(jobs.size() >= 7, "found the v2 sprite jobs (%d)" % jobs.size())
	for job: String in jobs:
		_check(HandAnchors.has_job(job), "%s has hand anchors" % job)
		for gender in ["male", "female"]:
			var sf: SpriteFrames = PixelArt.get_character_sprite_frames(job, gender)
			var missing := 0
			var bad_count := 0
			var out_of_range := 0
			var jumpy := 0
			for anim in ANIMS:
				for dir in DIRS:
					var key := "%s_%s" % [anim, dir]
					var n: int = HandAnchors.frame_count(job, gender, key)
					if n == 0:
						missing += 1
						continue
					if sf != null and sf.has_animation(key) and sf.get_frame_count(key) != n:
						bad_count += 1
					var prev: Variant = null
					for i in range(n):
						var p: Vector2 = HandAnchors.get_anchor(job, gender, key, i)
						# Fist must sit on the body: within the sprite box, between knees and shoulders.
						if absf(p.x) > 30.0 or p.y < -48.0 or p.y > 2.0:
							out_of_range += 1
						if anim == "walk" and prev != null and (prev as Vector2).distance_to(p) > 9.0:
							jumpy += 1
						prev = p
			_check(missing == 0, "%s/%s anchors cover idle/walk/attack/jump x 8 dirs (missing %d)" % [job, gender, missing])
			_check(bad_count == 0, "%s/%s anchor frame counts match SpriteFrames (%d mismatched)" % [job, gender, bad_count])
			_check(out_of_range == 0, "%s/%s anchors stay on the body (%d out of range)" % [job, gender, out_of_range])
			_check(jumpy == 0, "%s/%s walk anchors move smoothly frame to frame (%d jumps > 9px)" % [job, gender, jumpy])
			# The weapon hand is on the weapon side of the body for side views.
			var e: Vector2 = HandAnchors.get_rest_anchor(job, gender, "e")
			var w: Vector2 = HandAnchors.get_rest_anchor(job, gender, "w")
			_check(e.x > -2.0 and w.x < 2.0, "%s/%s east fist on the right, west fist on the left (%s / %s)" % [job, gender, e, w])
	# Interpolation between frames is continuous.
	var a: Vector2 = HandAnchors.get_anchor("warrior", "male", "walk_e", 1, 0.0)
	var b: Vector2 = HandAnchors.get_anchor("warrior", "male", "walk_e", 2, 0.0)
	var mid: Vector2 = HandAnchors.get_anchor("warrior", "male", "walk_e", 1, 0.5)
	_check(mid.is_equal_approx(a.lerp(b, 0.5)), "anchors blend halfway between frames")
	var last: Vector2 = HandAnchors.get_anchor("warrior", "male", "walk_e", 5, 0.5, true)
	var first: Vector2 = HandAnchors.get_anchor("warrior", "male", "walk_e", 0, 0.0)
	var f5: Vector2 = HandAnchors.get_anchor("warrior", "male", "walk_e", 5, 0.0)
	_check(last.is_equal_approx(f5.lerp(first, 0.5)), "looping walk blends last frame back into the first")
	_check(HandAnchors.get_anchor("swordsman", "male", "walk_e", 0) == null, "legacy jobs have no anchors (keep measured poses)")

func _check_style_data() -> void:
	var cfg: Dictionary = WeaponHoldStyles.get_config()
	var styles: Dictionary = cfg.get("styles", {})
	for name in ["one_hand", "heavy", "thrust", "caster", "tome", "gun", "throw"]:
		_check(styles.has(name), "hold style %s defined" % name)
	for name: String in styles.keys():
		var st: Dictionary = styles[name]
		_check(float(st.get("duration", 0.0)) > 0.1, "%s duration > 0.1s" % name)
		for kname in ["keys", "keys_front", "keys_back"]:
			if not st.has(kname):
				continue
			var keys: Array = st[kname]
			var ok := keys.size() >= 2 and is_equal_approx(float(keys[0].get("t", -1.0)), 0.0) \
				and is_equal_approx(float(keys[keys.size() - 1].get("t", -1.0)), 1.0)
			for i in range(1, keys.size()):
				if float(keys[i].get("t", 0.0)) < float(keys[i - 1].get("t", 0.0)):
					ok = false
			_check(ok, "%s.%s keys run from t=0 to t=1 in order" % [name, kname])
	# Every weapon the player can hold resolves to a defined style.
	var unresolved: Array = []
	for item_id: String in ItemDB.ITEMS.keys():
		var info: Dictionary = ItemDB.ITEMS[item_id]
		var cat := str(info.get("category", ""))
		if cat != "weapon" and cat != "class_weapon":
			continue
		var icon := str(info.get("icon", ""))
		if icon == "class_unarmed":
			continue
		var style_name: String = WeaponHoldStyles.style_name_for(icon, info, PixelArt.get_weapon_grip(icon))
		if not styles.has(style_name):
			unresolved.append(item_id)
	_check(unresolved.is_empty(), "every weapon item resolves to a hold style (unresolved: %s)" % [unresolved])
	_check(WeaponHoldStyles.style_name_for("weapon_warrior_greatsword") == "heavy", "greatsword uses heavy style")
	_check(WeaponHoldStyles.style_name_for("weapon_lancer_lance") == "thrust", "lance uses thrust style")
	_check(WeaponHoldStyles.style_name_for("weapon_mechanist_pistol") == "gun", "pistol uses gun style")
	_check(WeaponHoldStyles.style_name_for("unknown_icon", {}, {"orientation": "right"}) == "gun", "unknown right-facing weapon falls back by orientation")
	var k: Dictionary = WeaponHoldStyles.sample(styles["one_hand"]["keys"], 0.0)
	_check(is_equal_approx(float(k["rot"]), float(styles["one_hand"]["keys"][0]["rot"])), "sample(t=0) returns first key")

func _make_player(job: String, gender: String = "male") -> CharacterBody2D:
	var p: CharacterBody2D = (load("res://scenes/player.tscn") as PackedScene).instantiate()
	_holder.add_child(p)
	p.set_physics_process(false)
	p.job_id = job
	p.gender = gender
	p.selected_slot = 0
	p.call("_sync_default_weapon_slot")
	p.call("_apply_character_frames", true)
	p.call("_refresh_held_tool")
	return p

## WP-005: by default weapons are not drawn as a floating sprite over the character.
func _check_overlay_hidden_default() -> void:
	_check(is_equal_approx(WeaponHoldStyles.follow_value("show_held_overlay", 1.0), 0.0) and not WeaponHoldStyles.held_overlay_enabled(),
		"config hides the floating weapon overlay by default (show_held_overlay = 0)")
	WeaponHoldStyles.set_held_overlay_override(1)
	_check(WeaponHoldStyles.held_overlay_enabled(), "overlay can be switched back on")
	WeaponHoldStyles.set_held_overlay_override(-1)
	_holder = Node2D.new()
	root.add_child(_holder)
	await process_frame
	for job: String in ["novice", "warrior", "ninja", "lancer", "mechanist", "druid", "mage"]:
		var p := _make_player(job)
		p.call("_update_held_tool_pose", false)
		var ts: Sprite2D = p.get("_tool_sprite")
		var fist: Sprite2D = p.get("_fist_sprite")
		_check(not ts.visible and not bool(p.call("_should_show_held_tool")) and (fist == null or not fist.visible),
			"%s default weapon: no floating weapon or fist layer" % job)
		p.free()
	# WP-005: weapons drawn into the art -- 劍士 sword set, 魔法師 grimoire, 德魯伊 staff.
	# WP-006: 槍騎兵 spear set, 機械師 gun set.
	for c in [["warrior", "male_sword"], ["lancer", "male_spear"], ["mechanist", "male_gun"]]:
		var sw := _make_player(c[0])
		var sw_spr: AnimatedSprite2D = sw.get("_sprite")
		_check(bool(sw.call("is_using_armed_set")) and str(sw_spr.sprite_frames.resource_path).contains(c[1]),
			"%s default weapon uses the weapon-in-hand set %s" % c)
		sw.free()
	for job: String in ["mage", "druid"]:
		_check(bool(PixelArt.get_character_meta(job).get("in_sprite_weapon", false)), "%s weapon is drawn into the character art" % job)
	var w := _make_player("warrior")
	w.slots[2] = {"id": "copper_sword", "count": 1}
	w.call("select_slot", 2)
	w.call("_update_held_tool_pose", false)
	_check(not (w.get("_tool_sprite") as Sprite2D).visible, "a sword on another hotbar slot is not drawn floating")
	var arcs_before := _count_arcs(w)
	w.call("_do_primary_action", w.global_position + Vector2.RIGHT * 40.0)
	var spr: AnimatedSprite2D = w.get("_sprite")
	_check(str(spr.animation) == "attack_e" and spr.is_playing(), "hotbar sword attack still plays the body attack (%s)" % str(spr.animation))
	_check(_count_arcs(w) == arcs_before, "the slash arc waits for the contact frame")
	w.call("_tick_engine_skills", 0.15)
	_check(_count_arcs(w) - arcs_before == 1, "hotbar sword attack still spawns its slash arc")
	_check(not (w.get("_tool_sprite") as Sprite2D).visible, "the sword stays hidden during the attack")
	w.call("_end_skill_swing") # a slot picked during a swing shows only after it
	w.slots[3] = {"id": "hp_potion", "count": 1}
	w.call("select_slot", 3)
	_check((w.get("_tool_sprite") as Sprite2D).visible, "non-weapon items (potion) are still shown in hand")
	w.free()
	_holder.free()
	_holder = null

func _check_runtime() -> void:
	_holder = Node2D.new()
	root.add_child(_holder)
	await process_frame

	# A. Walking warrior: weapon pivot sits on the anchor of the playing frame.
	# WP-005: the warrior's class/job weapons use the 劍士 sword set (no overlay), so the overlay
	# mechanics are checked with a heavy hotbar weapon that has no armed art (battle axe).
	var w := _make_player("warrior")
	w.slots[2] = {"id": "battle_axe", "count": 1}
	w.call("select_slot", 2)
	w.call("_refresh_held_tool")
	_check(w.call("get_weapon_hold_style") == "heavy", "warrior hotbar battle axe held in heavy style")
	w.set("_facing", "e")
	var spr: AnimatedSprite2D = w.get("_sprite")
	var max_err := 0.0
	for f in range(6):
		spr.play("walk_e")
		spr.pause()
		spr.set_frame_and_progress(f, 0.0)
		w.call("_update_held_tool_pose", true)
		# WP-003: the pivot snaps (at most fist_center_max_px) to the centre of the drawn fist.
		var want: Vector2 = HandAnchors.get_anchor("warrior", "male", "walk_e", f) + (w.call("_fist_center_correction", "walk_e") as Vector2)
		max_err = maxf(max_err, (w.get("_tool_pivot") as Node2D).position.distance_to(want))
	_check(max_err < 0.01, "walk: weapon pivot follows the per-frame fist (max err %.3f)" % max_err)
	var pivot: Node2D = w.get("_tool_pivot")
	_check(pivot.z_index == 5 and pivot.scale.x > 0.0, "east-facing weapon drawn in front, not mirrored")
	w.set("_facing", "n")
	spr.play("idle_n")
	w.call("_update_held_tool_pose", false)
	_check(pivot.z_index == 3, "north-facing weapon drawn behind the body")
	w.set("_facing", "w")
	spr.play("idle_w")
	w.call("_update_held_tool_pose", false)
	_check(pivot.scale.x < 0.0, "west-facing weapon mirrored")

	# B. Heavy swing: winds back, strikes forward, spawns exactly one arc.
	w.set("_facing", "e")
	var speed: float = w.call("_start_weapon_swing")
	var dur: float = w.get("_swing_duration")
	_check(is_equal_approx(dur, 0.46) and is_equal_approx(speed, 1.0), "heavy swing is slower (0.46s, anim x1.0)")
	w.set("_swing_uses_body_attack", true)
	w.set("_swing_arc_spawned", false)
	w.set("_swing_aim_dir", Vector2.RIGHT)
	spr.play("attack_e")
	var rots: Array = []
	var arcs_before := _count_arcs(w)
	for t in [0.42, 0.64, 0.9]:
		w.set("_swing_timer", dur * (1.0 - t))
		w.call("_update_held_tool_pose", false)
		rots.append(pivot.rotation)
	_check(rots[0] < -0.9 and rots[1] > 1.5, "heavy swing winds up behind (%.2f) then strikes forward (%.2f)" % [rots[0], rots[1]])
	_check(_count_arcs(w) - arcs_before == 1, "heavy swing spawns exactly one slash arc")

	# C. Lance thrust points along the aim and pushes forward.
	# WP-006: 槍騎兵 / 機械師 class weapons use armed sets (no overlay), so the overlay mechanics
	# are checked with the same weapon on another hotbar slot, like the warrior above.
	var l := _make_player("lancer")
	l.slots[2] = {"id": "weapon_lancer_lance", "count": 1}
	l.call("select_slot", 2)
	l.call("_refresh_held_tool")
	_check(l.call("get_weapon_hold_style") == "thrust", "lancer hotbar lance held in thrust style")
	l.set("_facing", "e")
	var ls: AnimatedSprite2D = l.get("_sprite")
	ls.play("attack_e")
	ls.pause()
	var ldur: float = l.get("_swing_duration")
	l.call("_start_weapon_swing")
	ldur = l.get("_swing_duration")
	l.set("_swing_uses_body_attack", true)
	l.set("_swing_aim_dir", Vector2.RIGHT)
	l.set("_swing_timer", ldur * (1.0 - 0.66))
	l.call("_update_held_tool_pose", false)
	var lp: Node2D = l.get("_tool_pivot")
	var tip_dir := Vector2.UP.rotated(lp.rotation)
	_check(tip_dir.dot(Vector2.RIGHT) > 0.95, "thrust: lance tip points along the aim (dot %.2f)" % tip_dir.dot(Vector2.RIGHT))
	var hand: Vector2 = HandAnchors.get_anchor("lancer", "male", "attack_e", ls.frame, ls.frame_progress)
	_check(lp.position.x - hand.x > 10.0, "thrust: lance pushed forward past the fist (+%.1f px)" % (lp.position.x - hand.x))
	_check(_count_arcs(l) == 0, "thrust spawns no slash arc")

	# D. Gun at rest points forward-down; aims at the target while firing.
	var m := _make_player("mechanist")
	m.slots[2] = {"id": "weapon_mechanist_pistol", "count": 1}
	m.call("select_slot", 2)
	m.call("_refresh_held_tool")
	_check(m.call("get_weapon_hold_style") == "gun", "mechanist hotbar pistol held in gun style")
	m.set("_facing", "e")
	(m.get("_sprite") as AnimatedSprite2D).play("idle_e")
	m.call("_update_held_tool_pose", false)
	var mp: Node2D = m.get("_tool_pivot")
	var muzzle := Vector2.RIGHT.rotated(mp.rotation)
	_check(muzzle.x > 0.6 and muzzle.y > 0.2, "gun at rest points forward-down (%s)" % muzzle)

	# E. Legacy job keeps its hand-measured anchors.
	var s := _make_player("swordsman")
	s.set("_facing", "e")
	var hp: Dictionary = s.call("_get_weapon_hand", false)
	var legacy: Dictionary = s.call("_get_hand_pose", "e", true)
	_check(absf((hp["pos"] as Vector2).x - (legacy["pos"] as Vector2).x) < 0.01, "legacy swordsman keeps measured hand pose")

	_holder.free()
	await process_frame

func _count_arcs(p: Node) -> int:
	var n := 0
	for c in p.get_children():
		if c is Sprite2D and (c as Sprite2D).texture == PixelArt.get_tex("swing_arc"):
			n += 1
	return n
