extends SceneTree
## Real-renderer screenshots of the male Royal Swordsman walk & idle (WAR-WALK-01)
## in all four cardinal directions (S, E, W, N). Saved outside the repo in
## evidence/warrior_royal_walk/<time>/ (DEC-362).

const Saves = preload("res://scripts/save_manager.gd")
const EvidencePaths = preload("res://tools/evidence_paths.gd")
const DelayedHit = preload("res://scripts/combat/delayed_hit.gd")

const DIR_VEC := {"s": Vector2.DOWN, "n": Vector2.UP, "e": Vector2.RIGHT, "w": Vector2.LEFT}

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
	for d: String in ["s", "n", "e", "w"]:
		for stage in range(3):
			var anim_name := "combo%d_%s" % [stage + 1, d]
			_player.set("_facing", d)
			spr.play(anim_name)
			spr.pause()
			spr.set_frame_and_progress(DelayedHit.male_combo_contact_frame(stage, d), 0.0)
			await _grab(anim_name + "_contact")
	await _live_attacks(spr)
	await _bot_attacks()
	print("CAPTURE_WARRIOR_ROYAL_WALK out=%s" % _out)
	_game.free()
	Saves.delete_save()
	Saves.delete_account_save()
	quit(0)

## Real attacks: three slashes in each direction, one picture before, at and after the contact.
func _live_attacks(spr: AnimatedSprite2D) -> void:
	for d: String in DIR_VEC:
		_player.set("_basic_combo_step", 0)
		for stage in range(3):
			_player.set("_action_cd", 0.0)
			_player.call("_do_primary_action", _player.global_position + DIR_VEC[d] * 50.0)
			var hit := 15 if stage == 2 else 9
			var t := 0
			for stop: Array in [[hit - 4, "a"], [hit, "b_contact"], [hit + 7, "c"], [hit + 14, "d"]]:
				while t < int(stop[0]):
					_player.call("_physics_process", 1.0 / 60.0)
					t += 1
				await _grab("live_%s_%d%s_f%02d" % [d, stage + 1, stop[1], spr.frame])
		for i in range(70):
			_player.call("_physics_process", 1.0 / 60.0)

## A male warrior AI adventurer beside the player, on the contact frame of each direction.
func _bot_attacks() -> void:
	var world: Node = _game.get_node("World")
	var roster: RefCounted = _game.get("bot_roster")
	var bot_id: String = (roster.get("active_by_scene") as Dictionary).values().filter(func(ids: Variant) -> bool: return not (ids as Array).is_empty())[0][0]
	var bot: CharacterBody2D = (load("res://scripts/bot_adventurer.gd") as GDScript).new()
	bot.call("setup", bot_id, roster, world, _player, _player.global_position)
	(world.get("bot_container") as Node).add_child(bot)
	bot.set_physics_process(false)
	bot.set("job_id", "warrior")
	bot.set("gender", "male")
	bot.call("_update_stats")
	bot.call("_apply_character_frames")
	bot.global_position = _player.global_position + Vector2(110, 0)
	for d: String in DIR_VEC:
		bot.set("_facing", d)
		var blow: RefCounted = DelayedHit.start(0.15, func() -> void: pass)
		bot.set("_blow", blow)
		blow.call("tick", 0.15)
		bot.call("_show_swing_frame")
		await _grab("bot_%s_contact" % d)
	bot.free()

func _grab(tag: String) -> void:
	await process_frame
	await process_frame
	var img: Image = root.get_texture().get_image()
	img.save_png(_out.path_join(tag + ".png"))
