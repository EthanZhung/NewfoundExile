extends SceneTree
## Pictures of the four new warrior skills in the running game (WAR-V2-ART, DEC-425): one strip per skill
## and direction, a picture every few frames. Saved outside the repo in evidence/warrior_skills_v2/<time>/.
##
## godot --fixed-fps 50 --path . --script res://tools/capture_warrior_skills_v2.gd -- [--only=r_red_s,w_e] [--gender=female]

const JobSystem = preload("res://scripts/core/job_system.gd")
const SkillData = preload("res://scripts/skills/skill_data.gd")
const Saves = preload("res://scripts/save_manager.gd")
const EvidencePaths = preload("res://tools/evidence_paths.gd")
const SCENE := "wild_red_rock_1"
const DIRS := {"e": Vector2.RIGHT, "s": Vector2.DOWN, "n": Vector2.UP, "w": Vector2.LEFT, "se": Vector2(0.8, 0.6), "nw": Vector2(-0.6, -0.8)}
const STEP_MS := 20.0
## Skill -> [slot, seconds the key is held, moments (ms) to show, distance of the enemy].
const SHOTS := {
	"q1": ["q", 0.0, [100, 200, 280, 320, 360, 420, 500, 600], 90.0],
	"q2": ["q", 0.0, [60, 120, 160, 220, 280, 360, 460, 560], 200.0],
	"w": ["w", 0.0, [40, 100, 160, 200, 280, 360, 440, 540], 110.0],
	"e": ["e", 0.0, [60, 140, 260, 500, 1100, 2360, 2480, 2900], 180.0],
	"r_none": ["r", 0.0, [60, 140, 260, 300, 360, 420, 480, 640], 90.0],
	"r_blue": ["r", 0.8, [140, 640, 760, 900, 960, 1040, 1100, 1300], 90.0],
	"r_yellow": ["r", 1.4, [400, 1240, 1380, 1500, 1560, 1640, 1700, 1900], 90.0],
	"r_red": ["r", 2.0, [300, 1840, 1980, 2100, 2160, 2240, 2300, 2500], 90.0],
}
const CROP := Vector2i(1680, 1080) # the game shows about 3 screen px per world px
const SMALL := Vector2i(560, 360)

var _out := ""
var _game: Node
var _player: CharacterBody2D
var _world: Node2D
var _center := Vector2.ZERO
var _failures := 0

func _initialize() -> void:
	SkillData.warrior_kit_override = "v2"
	_run.call_deferred()

func _run() -> void:
	var only: PackedStringArray = []
	var gender := "male"
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--only="):
			only = arg.trim_prefix("--only=").split(",")
		elif arg.begins_with("--gender="):
			gender = arg.trim_prefix("--gender=")
	RenderingServer.render_loop_enabled = false # only the saved frames are drawn; needs --fixed-fps
	_out = EvidencePaths.new_run_dir("warrior_skills_v2")
	var stamp := Time.get_ticks_usec()
	Saves.save_path = "user://capture_warrior_v2_%d.json" % stamp
	Saves.account_path = "user://capture_warrior_v2_acc_%d.json" % stamp
	_game = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	root.add_child(_game)
	current_scene = _game
	_world = _game.get_node("World")
	_player = _game.get_node("Player")
	for i in range(5):
		await process_frame
	_player.call("debug_max_out", "warrior")
	_player.call("set_character", "warrior", gender)
	_player.level = 100
	_player.job_tier = 4
	_player.unlocked_skill_ids = JobSystem.expected_unlocked_skills("warrior", 4)
	_player.call("recalculate_stats")
	_player.hp = _player.max_hp
	_game.call("switch_scene", SCENE)
	(_game.get("_respawn_timer") as Timer).stop()
	await _wait(2.2)
	(_game.get_node("HUD") as Node).call("close_panels")
	(_game.get_node("HUD") as CanvasLayer).visible = false
	_center = _open_place()
	for shot: String in SHOTS:
		for d: String in DIRS:
			if only.is_empty() or "%s_%s" % [shot, d] in only or shot in only:
				await _strip(shot, d)
	SkillData.warrior_kit_override = ""
	print("CAPTURE_WARRIOR_SKILLS_V2 %s, %d failures" % [_out, _failures])
	_game.free()
	Saves.delete_save()
	Saves.delete_account_save()
	quit(1 if _failures > 0 else 0)

## The nearest place with the most room along the six directions, for the dash, the bolt and the enemy.
func _open_place() -> Vector2:
	var from: Vector2 = _player.global_position
	var executor: RefCounted = _player.skill_executor
	var best := from
	var most := 0
	for ring in range(0, 40):
		for k in range(maxi(1, ring * 6)):
			var at := from + Vector2.RIGHT.rotated(TAU * k / maxi(1, ring * 6)) * ring * 48.0
			var room := 0
			for d: Vector2 in DIRS.values():
				var r := 0.0
				while r <= 230.0 and bool(executor.call("body_fits", at + d * r)):
					r += 10.0
					room += 1
			if room > most:
				most = room
				best = at
	print("open place %s, %d of %d probes free" % [best, most, DIRS.size() * 24])
	return best

func _wait(sec: float) -> void:
	for i in range(int(round(sec * 1000.0 / STEP_MS))):
		await process_frame

func _strip(shot: String, d: String) -> void:
	var spec: Array = SHOTS[shot]
	var dir: Vector2 = DIRS[d]
	_clear_enemies()
	_player.skill_caster.reset_all()
	_player.skill_executor.reset()
	_player.call("teleport_to", _center)
	_spawn_target(_center + dir * float(spec[3]))
	_player.skill_aim_override = _center + dir * (180.0 if shot == "e" else 200.0)
	await _wait(0.8)
	if shot == "q2":
		_player.call("try_cast_engine_slot", "q")
		await _wait(0.9)
	_player.set("skill_hold_override", float(spec[1]) > 0.0)
	if not bool(_player.call("try_cast_engine_slot", str(spec[0]))):
		_failures += 1
		printerr("[FAIL] %s %s was not cast" % [shot, d])
		return
	var strip := Image.create_empty(SMALL.x * 4, SMALL.y * 2, false, Image.FORMAT_RGB8)
	var ms := 0.0
	var i := 0
	while i < (spec[2] as Array).size():
		if ms >= float(spec[1]) * 1000.0:
			_player.set("skill_hold_override", false)
		await process_frame
		ms += STEP_MS
		if ms < float(spec[2][i]):
			continue
		RenderingServer.render_loop_enabled = true
		await RenderingServer.frame_post_draw
		RenderingServer.render_loop_enabled = false
		var full := root.get_texture().get_image()
		full.convert(Image.FORMAT_RGB8)
		var at: Vector2 = root.get_canvas_transform() * _center
		var picture := Image.create_empty(CROP.x, CROP.y, false, Image.FORMAT_RGB8)
		picture.blit_rect(full, Rect2i(Vector2i(at) - CROP / 2, CROP), Vector2i.ZERO)
		picture.resize(SMALL.x, SMALL.y, Image.INTERPOLATE_LANCZOS)
		strip.blit_rect(picture, Rect2i(Vector2i.ZERO, SMALL), Vector2i((i % 4) * SMALL.x, (i / 4) * SMALL.y))
		i += 1
	if strip.save_png("%s/%s_%s.png" % [_out, shot, d]) != OK:
		_failures += 1
		printerr("[FAIL] could not save %s_%s.png" % [shot, d])

func _clear_enemies() -> void:
	for e in (_world.get("enemy_container") as Node).get_children():
		e.free()

func _spawn_target(at: Vector2) -> void:
	var m := (load("res://scripts/enemies/wild_enemy.gd") as GDScript).new() as CharacterBody2D
	m.setup_wild("smiling_monkey", 20, "normal", at, _world)
	m.max_hp = 50000
	m.hp = 50000
	m.set("move_speed", 0.0)
	m.set("_atk_cd", 999.0)
	(_world.get("enemy_container") as Node).add_child(m)
