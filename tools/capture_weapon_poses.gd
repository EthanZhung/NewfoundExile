extends SceneTree
## Renders contact sheets of held weapons across directions / walk frames / attack swing,
## so weapon placement can be reviewed without playing the game.
##
## Needs a real renderer (not --headless):
##   godot --path . --script res://tools/capture_weapon_poses.gd -- --out=C:/tmp/weapon_poses
##   godot --path . --script res://tools/capture_weapon_poses.gd -- --out=... --only=warrior:weapon_warrior_greataxe
##
## One PNG per job:weapon. Rows: s, se, e, ne, n, nw, w, sw. Columns: 6 walk frames | idle | 6 attack samples.
## With --motions=jump_die (WP-006) the columns are 6 jump frames | 6 death frames instead.

var PlayerScene: PackedScene


const CASES: Array[String] = [
	"novice:", "novice:starter_ninja", "novice:starter_mage",
	"warrior:", "warrior:weapon_warrior_greataxe",
	"ninja:", "ninja:weapon_ninja_shuriken",
	"lancer:", "lancer:weapon_lancer_spear",
	"mechanist:", "mechanist:weapon_mechanist_cannon",
	"druid:",
	"mage:", "mage:weapon_mage_orb",
]
const DIRS: Array[String] = ["s", "se", "e", "ne", "n", "nw", "w", "sw"]
const CELL := Vector2(64, 72)
const ZOOM := 3.0
const ATTACK_SAMPLES := [0.0, 0.3, 0.45, 0.6, 0.72, 0.9]

var _out := ""
var _only := ""
var _gender := "male"
var _jump_die := false

func _initialize() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--out="):
			_out = arg.substr(6)
		elif arg.begins_with("--only="):
			_only = arg.substr(7)
		elif arg.begins_with("--gender="):
			_gender = arg.substr(9)
		elif arg == "--motions=jump_die":
			_jump_die = true
	if _out == "":
		printerr("capture_weapon_poses: pass --out=<absolute folder>")
		quit(1)
		return
	DirAccess.make_dir_recursive_absolute(_out)
	_run.call_deferred()

func _run() -> void:
	PlayerScene = load("res://scenes/player.tscn")
	var cases: Array[String] = []
	if _only != "":
		cases.append(_only)
	else:
		cases = CASES
	var cols := 12 if _jump_die else 6 + 1 + ATTACK_SAMPLES.size()
	var cell := Vector2(92, CELL.y) if _jump_die else CELL # lying bodies are wider
	var size := Vector2i(int(cell.x * cols * ZOOM), int(cell.y * DIRS.size() * ZOOM))
	var vp := SubViewport.new()
	vp.size = size
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	vp.canvas_item_default_texture_filter = Viewport.DEFAULT_CANVAS_ITEM_TEXTURE_FILTER_NEAREST
	root.add_child(vp)
	await process_frame
	for c in cases:
		var parts := c.split(":")
		var job := parts[0]
		var weapon := parts[1] if parts.size() > 1 else ""
		var holder := Node2D.new()
		holder.scale = Vector2(ZOOM, ZOOM)
		vp.add_child(holder)
		var bg := ColorRect.new()
		bg.color = Color(0.22, 0.36, 0.24)
		bg.size = Vector2(size) / ZOOM
		holder.add_child(bg)
		var players: Array = []
		for r in range(DIRS.size()):
			for col in range(cols):
				var p: CharacterBody2D = PlayerScene.instantiate()
				holder.add_child(p)
				p.job_id = job
				p.gender = _gender
				for cam in p.find_children("*", "Camera2D", true, false):
					cam.queue_free()
				var light: Node = p.get("_light")
				if light != null:
					light.queue_free()
				p.set_physics_process(false)
				p.set_process(false)
				p.set_process_unhandled_input(false)
				p.position = Vector2(cell.x * (col + 0.5), cell.y * (r + 0.78))
				players.append({"p": p, "dir": DIRS[r], "col": col})
		await process_frame
		for e in players:
			_pose(e["p"], e["dir"], int(e["col"]), weapon)
		await process_frame
		await process_frame
		var img := vp.get_texture().get_image()
		var name := "%s_%s" % [job, weapon if weapon != "" else "default"]
		var path := "%s/weapon_poses_%s_%s%s.png" % [_out, name, _gender, "_jump_die" if _jump_die else ""]
		img.save_png(path)
		print("CAPTURE %s style=%s -> %s" % [name, (players[0]["p"] as Node).call("get_weapon_hold_style"), path])
		holder.queue_free()
		await process_frame
	quit(0)

func _pose(p: CharacterBody2D, dir: String, col: int, weapon: String) -> void:
	p.selected_slot = 0
	p.call("_sync_default_weapon_slot")
	if weapon != "":
		p.equipment_slots["weapon"] = {"id": weapon, "slot": "weapon"}
	p.set("_facing", dir)
	p.call("_apply_character_frames", true)
	p.call("_refresh_held_tool")
	var spr: AnimatedSprite2D = p.get("_sprite")
	if _jump_die:
		spr.play(("jump_" if col < 6 else "die_") + dir)
		spr.pause()
		spr.set_frame_and_progress(col % 6, 0.0)
		p.call("_update_held_tool_pose", false)
	elif col < 6:
		spr.play("walk_" + dir)
		spr.pause()
		spr.set_frame_and_progress(col, 0.0)
		p.set("_hand_bob_time", 0.0)
		p.call("_update_held_tool_pose", true)
	elif col == 6:
		spr.play("idle_" + dir)
		spr.pause()
		p.call("_update_held_tool_pose", false)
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
		var prog := 0.0
		for i in range(frames.get_frame_count(anim)):
			var d := frames.get_frame_duration(anim, i)
			if elapsed < acc + d:
				f = i
				prog = (elapsed - acc) / d
				break
			acc += d
			f = i
			prog = 1.0
		spr.set_frame_and_progress(f, minf(prog, 0.999))
		p.call("_update_held_tool_pose", false)
