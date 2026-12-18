extends SceneTree
## MOTION-1 (DEC-348): moving the body art, weapon and off-hand under BodyRoot must not move any of
## them. For the six jobs (male and female; the default weapon drawn in the body art, and a weapon
## held as its own sprite with its fist layer and the round shield on the off-hand, the WP-005
## overlay switched on for that) this measures, in 8 directions, the
## 6 walk frames, the idle pose and 6 moments of the basic attack: where the body, the weapon, the
## fist drawn over the handle and the off-hand end up relative to the player's feet.
##   godot --headless --path . --script res://tools/verify_motion_grip.gd
##       compares with tools/baselines/motion1_grip.json
##   ... -- --record=res://tools/baselines/motion1_grip.json
##       writes that file (run it on the code before BodyRoot to make the baseline)

const WeaponHoldStyles = preload("res://scripts/equipment/weapon_hold_styles.gd")
const JOBS: Array[String] = ["warrior", "ninja", "lancer", "mechanist", "druid", "mage"]
## A weapon of each job that is drawn as the held sprite (not part of the body art).
const HELD: Dictionary = {
	"warrior": "weapon_warrior_greataxe", "ninja": "weapon_ninja_shuriken", "lancer": "weapon_lancer_spear",
	"mechanist": "weapon_mechanist_cannon", "druid": "weapon_druid_staff", "mage": "weapon_mage_orb",
}
const GENDERS: Array[String] = ["male", "female"]
const DIRS: Array[String] = ["s", "se", "e", "ne", "n", "nw", "w", "sw"]
const ATTACK_SAMPLES := [0.0, 0.3, 0.45, 0.6, 0.72, 0.9]
const BASELINE := "res://tools/baselines/motion1_grip.json"
const TOLERANCE := 0.01

var _record := ""

func _initialize() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--record="):
			_record = arg.substr(9)
	_run.call_deferred()

func _run() -> void:
	var scene: PackedScene = load("res://scenes/player.tscn")
	var holder := Node2D.new()
	root.add_child(holder)
	var out := {}
	for job: String in JOBS:
		for g: String in GENDERS:
			var p: CharacterBody2D = scene.instantiate()
			holder.add_child(p)
			p.set_physics_process(false)
			p.set_process(false)
			p.set_process_unhandled_input(false)
			p.position = Vector2(400, 300)
			p.call("set_character", job, g)
			for held: bool in [false, true]:
				WeaponHoldStyles.set_held_overlay_override(1 if held else -1)
				if held:
					p.equipment_slots["weapon"] = {"id": HELD[job], "slot": "weapon"}
					p.call("pickup_item", "round_shield", 1)
					p.call("_apply_character_frames", true)
					p.call("_refresh_held_tool")
				for dir: String in DIRS:
					for col in range(13):
						_pose(p, dir, col)
						out["%s_%s_%s_%s_%d" % [job, g, "held" if held else "default", dir, col]] = _measure(p)
			p.free()
	WeaponHoldStyles.set_held_overlay_override(-1)
	if _record != "":
		var f := FileAccess.open(_record, FileAccess.WRITE)
		f.store_string(JSON.stringify(out, "\t", true))
		f.close()
		print("VERIFY_MOTION_GRIP recorded %d poses -> %s" % [out.size(), _record])
		quit(0)
		return
	var base: Variant = JSON.parse_string(FileAccess.get_file_as_string(BASELINE))
	if not (base is Dictionary):
		printerr("[FAIL] baseline %s is missing" % BASELINE)
		quit(1)
		return
	var failures := 0
	var per_job := {}
	for key: String in (base as Dictionary).keys():
		var want: Dictionary = base[key]
		var got: Dictionary = out.get(key, {})
		var job := key.get_slice("_", 0)
		per_job[job] = int(per_job.get(job, 0)) + 1
		for part: String in want.keys():
			var a: Array = want[part]
			var b: Array = got.get(part, [])
			var same := a.size() == b.size()
			for i in range(mini(a.size(), b.size())):
				same = same and (typeof(a[i]) == TYPE_BOOL and a[i] == b[i] or typeof(a[i]) != TYPE_BOOL and absf(float(a[i]) - float(b[i])) <= TOLERANCE)
			if not same:
				failures += 1
				printerr("[FAIL] %s %s moved: %s -> %s" % [key, part, str(a), str(b)])
	for job: String in JOBS:
		print("  %s  %s: %d poses x body/weapon/fist/off-hand match the baseline" % ["ok" if failures == 0 else "--", job, int(per_job.get(job, 0))])
	if out.size() != (base as Dictionary).size():
		failures += 1
		printerr("[FAIL] measured %d poses, baseline has %d" % [out.size(), (base as Dictionary).size()])
	print("VERIFY_MOTION_GRIP %d poses, %d failures" % [out.size(), failures])
	quit(0 if failures == 0 else 1)

## Global position, rotation and scale relative to the player, and whether it is drawn.
static func _xf(node: Node2D, p: Node2D) -> Array:
	if node == null:
		return []
	var g := node.global_transform
	var o := g.origin - p.global_position
	return [snappedf(o.x, 0.001), snappedf(o.y, 0.001), snappedf(g.get_rotation(), 0.0001), snappedf(g.get_scale().x, 0.0001), snappedf(g.get_scale().y, 0.0001), node.is_visible_in_tree()]

func _measure(p: CharacterBody2D) -> Dictionary:
	var spr: AnimatedSprite2D = p.get("_sprite")
	return {
		"body": _xf(spr, p) + [str(spr.animation), spr.frame],
		"weapon": _xf(p.get("_tool_sprite"), p),
		"fist": _xf(p.get("_fist_sprite"), p),
		"offhand": _xf(p.get("_offhand_sprite"), p),
	}

## Same poses as tools/capture_weapon_poses.gd: 0-5 walk frames, 6 idle, 7-12 attack samples.
func _pose(p: CharacterBody2D, dir: String, col: int) -> void:
	p.set("_facing", dir)
	p.set("_hand_bob_time", 0.0)
	p.set("_swing_timer", 0.0)
	var spr: AnimatedSprite2D = p.get("_sprite")
	if col < 6:
		spr.play("walk_" + dir)
		spr.pause()
		spr.set_frame_and_progress(col, 0.0)
		p.call("_update_held_tool_pose", true)
		p.call("_update_offhand_pose", true)
	elif col == 6:
		spr.play("idle_" + dir)
		spr.pause()
		p.call("_update_held_tool_pose", false)
		p.call("_update_offhand_pose", false)
	else:
		var t: float = ATTACK_SAMPLES[col - 7]
		var speed: float = p.call("_start_weapon_swing")
		var dur: float = p.get("_swing_duration")
		p.set("_swing_timer", dur * (1.0 - t))
		p.set("_swing_uses_body_attack", true)
		p.set("_swing_arc_spawned", true)
		p.set("_swing_aim_dir", p.call("_facing_vector"))
		var anim := "attack_" + dir
		spr.play(anim)
		spr.pause()
		var frames := spr.sprite_frames
		var elapsed := t * dur * speed * frames.get_animation_speed(anim)
		var f := 0
		var acc := 0.0
		for i in range(frames.get_frame_count(anim)):
			var d := frames.get_frame_duration(anim, i)
			if elapsed < acc + d:
				f = i
				break
			acc += d
			f = i
		spr.set_frame_and_progress(f, 0.0)
		p.call("_update_held_tool_pose", false)
		p.call("_update_offhand_pose", false)
