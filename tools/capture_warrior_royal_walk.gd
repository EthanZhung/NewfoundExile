extends SceneTree
## Real-renderer screenshots of the male Royal Swordsman walk & idle (WAR-WALK-01)
## in all four cardinal directions (S, E, W, N). Saved outside the repo in
## evidence/warrior_royal_walk/<time>/ (DEC-362).

const Saves = preload("res://scripts/save_manager.gd")
const EvidencePaths = preload("res://tools/evidence_paths.gd")

var _out := ""
var _game: Node
var _player: CharacterBody2D

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	_out = EvidencePaths.new_run_dir("warrior_royal_walk")
	var stamp := Time.get_ticks_usec()
	Saves.save_path = "user://capture_warrior_royal_walk_%d.json" % stamp
	Saves.account_path = "user://capture_warrior_royal_walk_account_%d.json" % stamp
	_game = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	root.add_child(_game)
	current_scene = _game
	_player = _game.get_node("Player")
	for i in range(4):
		await process_frame
	_game.call("switch_scene", "village_warrior")
	var rt: Variant = _game.get("_respawn_timer")
	if rt is Timer:
		(rt as Timer).stop()
	_player.set_physics_process(false)
	_player.call("set_character", "warrior", "male")
	_player.selected_slot = 0
	_player.call("_sync_default_weapon_slot")
	_player.call("_apply_character_frames", true)
	var spr: AnimatedSprite2D = _player.get("_sprite")
	for i in range(4):
		await process_frame
	for d: String in ["s", "e", "w", "n"]:
		_player.set("_facing", d)
		spr.play("idle_" + d)
		spr.pause()
		spr.set_frame_and_progress(0, 0.0)
		await _grab("idle_" + d)
		spr.play("walk_" + d)
		spr.pause()
		spr.set_frame_and_progress(5, 0.0)
		await _grab("walk_" + d + "_f05")
	for pair: Array in [["combo1_e", 5], ["combo2_e", 2], ["combo3_e", 2], ["combo1_w", 5], ["combo3_w", 2], ["combo1_s", 5]]:
		var anim_name: String = pair[0]
		var f_idx: int = int(pair[1])
		spr.play(anim_name)
		spr.pause()
		spr.set_frame_and_progress(f_idx, 0.0)
		await _grab(anim_name)
	print("CAPTURE_WARRIOR_ROYAL_WALK out=%s" % _out)
	_game.free()
	Saves.delete_save()
	Saves.delete_account_save()
	quit(0)

func _grab(tag: String) -> void:
	await process_frame
	await process_frame
	var img: Image = root.get_texture().get_image()
	img.save_png(_out.path_join(tag + ".png"))
