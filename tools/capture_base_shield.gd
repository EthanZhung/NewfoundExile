extends SceneTree
## Full-window screenshots with the HUD of the base shield (SHIELD-001 / DEC-371) in a real wild map:
## full shield, two layers left, the break shockwave, and the refill. Saved outside the repo in
## evidence/base_shield/<time>/ (DEC-362).
##
## Needs a real renderer; run through the check runner, which also isolates the saves:
##   powershell -File tools/run_all_checks.ps1 -Only capture_base_shield

const Saves = preload("res://scripts/save_manager.gd")
const EvidencePaths = preload("res://tools/evidence_paths.gd")
const SCENE := "wild_red_rock_1"

var _out := ""
var _game: Node
var _player: CharacterBody2D
var _world: Node2D
var _failures := 0

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	_out = EvidencePaths.new_run_dir("base_shield")
	var stamp := Time.get_ticks_usec()
	Saves.save_path = "user://capture_base_shield_%d.json" % stamp
	Saves.account_path = "user://capture_base_shield_account_%d.json" % stamp
	_game = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	root.add_child(_game)
	current_scene = _game
	_world = _game.get_node("World")
	_player = _game.get_node("Player")
	for i in range(5):
		await process_frame
	_game.call("switch_scene", SCENE)
	(_game.get("_respawn_timer") as Timer).stop()
	for e in (_world.get("enemy_container") as Node).get_children():
		e.free()
	await create_timer(4.0).timeout # let the opening toast go away
	var shield: RefCounted = _player.get("base_shield")
	var at: Vector2 = _player.global_position
	for ang in [0.0, 120.0, 240.0]:
		var m := (load("res://scripts/enemies/wild_enemy.gd") as GDScript).new() as Node2D
		m.call("setup_wild", "smiling_monkey", 1, "normal", at + Vector2.RIGHT.rotated(deg_to_rad(ang)) * 70.0, _world)
		(_world.get("enemy_container") as Node).add_child(m)
		m.set("move_speed", 0.0)
		m.set("_atk_cd", 999.0)
	await create_timer(0.5).timeout
	await _shoot("1_full_5_layers", 5)
	for i in 3:
		_hit()
	await create_timer(0.3).timeout # after the block flash
	await _shoot("2_two_layers_left", 2)
	_hit()
	_hit() # breaks: shockwave
	await create_timer(0.2).timeout
	await _shoot("3_break_shockwave", 0)
	await create_timer(1.0).timeout
	shield.set("regen_left", 0.01)
	await create_timer(0.25).timeout
	await _shoot("4_refilled", 5)
	print("VERIFY_BASE_SHIELD_CAPTURE %s, %d failures" % [_out, _failures])
	_game.free()
	Saves.delete_save()
	Saves.delete_account_save()
	quit(1 if _failures else 0)

func _hit() -> void:
	_player.set("_invuln_timer", 0.0)
	_player.call("take_combat_hit", {"level": 1, "attack": 10, "hit": 999999}, 1.0, Vector2.ZERO, null, {"hit_roll": 0.0, "crit_roll": 1.0})

func _shoot(shot: String, layers: int) -> void:
	await RenderingServer.frame_post_draw
	var seen := int(_player.get("base_shield").layers)
	if seen != layers or root.get_texture().get_image().save_png("%s/%s.png" % [_out, shot]) != OK:
		_failures += 1
		printerr("[FAIL] %s: layers %d, expected %d, or the picture was not saved" % [shot, seen, layers])
