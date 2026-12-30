extends SceneTree

## SFX-001: every sound of sfx.json has its files; hits, hurt, shield, deaths, level up and footsteps
## play once at the right moment; the volume is applied, saved and optional in old saves.

const Saves = preload("res://scripts/save_manager.gd")
const AccountSave = preload("res://scripts/core/account_save.gd")

var sfx: Node
var game: Node2D
var world: Node2D
var player: CharacterBody2D
var heard: Array[String] = []
var _checks := 0
var _failures := 0

func _initialize() -> void:
	_run.call_deferred()
	create_timer(120.0).timeout.connect(func() -> void:
		printerr("[FAIL] verify_sfx timed out")
		quit(1))

func _check(ok: bool, context: String) -> void:
	_checks += 1
	if ok:
		print("  ok  %s" % context)
	else:
		_failures += 1
		printerr("[FAIL] %s" % context)

func _wait(sec: float) -> void:
	await create_timer(sec).timeout

func _run() -> void:
	var stamp := Time.get_ticks_usec()
	Saves.save_path = "user://verify_sfx_%d.json" % stamp
	Saves.account_path = "user://verify_sfx_account_%d.json" % stamp
	sfx = root.get_node("SfxPlayer")
	sfx.connect("played", func(event: String) -> void: heard.append(event))
	game = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	root.add_child(game)
	world = game.get_node("World")
	player = game.get_node("Player")
	await process_frame
	await physics_frame
	_test_files()
	await _test_limits()
	await _test_fight()
	await _test_jobs()
	await _test_player()
	await _test_footsteps()
	_test_volume()
	game.free()
	Saves.delete_save()
	Saves.delete_account_save()
	print("VERIFY_SFX %d checks, %d failures" % [_checks, _failures])
	quit(0 if _failures == 0 else 1)

func _test_files() -> void:
	var events: Dictionary = sfx.config["events"]
	var bad: Array[String] = []
	for event: String in events:
		var list: Array = sfx._streams[event]
		if list.size() != int(events[event]["variants"]):
			bad.append(event)
		for stream: AudioStream in list:
			if stream == null or stream.get_length() < 0.05 or stream.get_length() > 2.0:
				bad.append(event + " length")
	_check(bad.is_empty() and events.size() == 14, "all 14 sounds have their files (bad: %s)" % [bad])
	var registry: GDScript = load("res://scripts/world_registry.gd")
	var unknown: Array = (sfx.config["footstep"]["stone_scenes"] as Array).filter(func(id: String) -> bool: return not registry.is_valid_scene(id))
	_check(unknown.is_empty(), "every stone scene exists (unknown: %s)" % [unknown])

func _test_limits() -> void:
	await _wait(0.2)
	heard.clear()
	for i in range(20):
		sfx._play("hit", player.global_position)
	_check(heard == ["hit"], "20 hits in one step make one sound")
	await _wait(0.1)
	sfx._play("hit", player.global_position)
	_check(heard.size() == 2, "the next hit is heard again")
	sfx._play("no_such_sound", null)
	_check(heard.size() == 2, "an unknown sound is ignored")

func _spawn(kind: String) -> Node2D:
	var enemy: Node2D
	if kind == "slime":
		enemy = CharacterBody2D.new()
		enemy.set_script(load("res://scripts/slime.gd"))
		enemy.setup("orange", player.global_position + Vector2(60, 0), world)
	elif kind == "slime_king":
		enemy = CharacterBody2D.new()
		enemy.set_script(load("res://scripts/slime_king.gd"))
		enemy.setup((enemy.get_script() as GDScript).BOSS_CONFIGS.keys()[0], player.global_position + Vector2(60, 0), world)
	else:
		var data: GDScript = load("res://scripts/enemies/enemy_data.gd")
		if kind.begins_with("boss"):
			enemy = (load("res://scripts/enemies/wild_boss.gd") as GDScript).new()
			enemy.setup_boss(data.bosses().keys()[0] if kind == "boss" else kind, 5, player.global_position + Vector2(60, 0), world)
		else:
			enemy = (load("res://scripts/enemies/wild_enemy.gd") as GDScript).new()
			enemy.setup_wild(data.monsters().keys()[0] if kind == "wild" else kind, 5, "normal", player.global_position + Vector2(60, 0), world)
	world.enemy_container.add_child(enemy)
	enemy.set_physics_process(false)
	return enemy

func _test_fight() -> void:
	for node: Node in get_nodes_in_group("enemies"):
		node.free()
	player.set_physics_process(false)
	for row: Array in [["wild", "enemy_death"], ["slime", "slime_death"], ["boss", "boss_death"], ["slime_king", "boss_death"],
			["masked_assassin", "enemy_death", "death_male"], ["masked_swordsman", "enemy_death", "death_male"], ["boss_cursed_samurai", "boss_death", "death_male"], ["boss_bandit_chief", "boss_death", "death_male"]]:
		await _wait(0.6)
		var enemy := _spawn(row[0])
		heard.clear()
		player.apply_attack_result(enemy, {"hit": false}, Vector2.ZERO)
		_check(heard.is_empty(), "%s: a miss makes no hit sound" % row[0])
		player.apply_attack_result(enemy, {"hit": true, "total_damage": 1}, Vector2.ZERO)
		_check(heard == ["hit"], "%s: a hit is heard %s" % [row[0], heard])
		await _wait(0.1)
		heard.clear()
		player.apply_attack_result(enemy, {"hit": true, "is_crit": true, "total_damage": int(enemy.hp) + 10}, Vector2.ZERO)
		_check(heard.has("hit_crit") and heard.count(row[1]) == 1, "%s: a killing crit and the death are heard %s" % [row[0], heard])
		var cries := heard.filter(func(e: String) -> bool: return e.begins_with("death_"))
		_check(cries == row.slice(2), "%s: only people cry out %s" % [row[0], cries])
		await process_frame
	for node: Node in get_nodes_in_group("enemies"):
		node.free()

func _test_jobs() -> void:
	var was: String = player.job_id
	for row: Array in [["novice", "hit"], ["warrior", "hit"], ["ninja", "hit"], ["lancer", "hit"],
			["mechanist", "hit_shot"], ["druid", "hit_shot"], ["mage", "hit_shot"]]:
		player.job_id = row[0]
		for crit: bool in [false, true]:
			await _wait(0.15)
			var enemy := _spawn("wild")
			heard.clear()
			player.apply_attack_result(enemy, {"hit": true, "is_crit": crit, "total_damage": 1}, Vector2.ZERO)
			_check(heard == [row[1] + ("_crit" if crit else "")], "%s: crit %s sounds like %s" % [row[0], crit, heard])
			enemy.free()
	player.job_id = was
	_check(sfx.hit_event(null, false) == "hit", "a hit without an attacker sounds like a blade")

func _test_player() -> void:
	await _wait(0.6)
	heard.clear()
	player.gain_exp(player.get_exp_to_next())
	_check(heard == ["level_up"], "level up is heard once %s" % [heard])
	player.base_shield.refill(false)
	player._invuln_timer = 0.0
	heard.clear()
	player.take_damage(1, Vector2.ZERO)
	_check(heard == ["shield_block"], "a hit the shield takes sounds like the shield %s" % [heard])
	while player.base_shield.absorb_on(player, world)["absorbed"]:
		pass
	player._invuln_timer = 0.0
	heard.clear()
	player.take_damage(1, Vector2.ZERO)
	_check(heard == ["hurt"], "a hit on the body is heard %s" % [heard])
	await _wait(0.15)
	player._invuln_timer = 0.0
	heard.clear()
	player.take_damage(1, Vector2.ZERO, null, true)
	_check(heard.is_empty(), "a tick of poison or fire is not a hit %s" % [heard])
	await _wait(0.15)
	_check(player.take_unblockable_hit(0.01, Vector2.ZERO, null) and heard == ["hurt"], "a boss ultimate through the shield is heard %s" % [heard])
	player._invuln_timer = 0.0
	heard.clear()
	player.take_damage(999999, Vector2.ZERO)
	_check(heard == ["death_male"], "a man dies with one man's cry %s" % [heard])
	player._respawn_at_core()
	player.gender = "female"
	player._invuln_timer = 0.0
	heard.clear()
	player.take_damage(999999, Vector2.ZERO)
	while not player._is_dead: # the shield is back after a respawn
		player._invuln_timer = 0.0
		player.take_damage(999999, Vector2.ZERO)
	_check(heard.count("death_female") == 1 and not heard.has("death_male"), "a woman dies with a woman's cry %s" % [heard])
	player._respawn_at_core()
	player.gender = "male"
	player.set_physics_process(true)

## Walks right for a while; returns [footsteps heard, half walk cycles shown].
func _walk(sec: float) -> Array:
	player.reset_cell_tracking()
	await _wait(0.3)
	heard.clear()
	var halves := 0
	var last := -1
	Input.action_press("move_right")
	var until := Time.get_ticks_msec() + int(sec * 1000.0)
	while Time.get_ticks_msec() < until:
		await physics_frame
		var sprite: AnimatedSprite2D = player._sprite
		if String(sprite.animation).begins_with("walk_"):
			var half := int((sprite.frame + sprite.frame_progress) / sprite.sprite_frames.get_frame_count(sprite.animation) * 2.0)
			if half != last:
				last = half
				halves += 1
	Input.action_release("move_right")
	await _wait(0.4)
	return [heard.filter(func(e: String) -> bool: return e.begins_with("footstep")).size(), halves]

func _test_footsteps() -> void:
	world.load_scene("star_ring_city")
	player.global_position = world.get_spawn_world_pos()
	await _wait(0.5)
	var start := player.global_position
	var walked: Array = await _walk(1.5)
	_check(player.global_position.x - start.x > 100.0, "the player really walks (%d px)" % (player.global_position.x - start.x))
	_check(walked[0] >= 3 and absi(walked[0] - walked[1]) <= 1, "one step per half walk cycle (%d steps, %d halves)" % walked)
	_check(heard.has("footstep_stone") and not heard.has("footstep_grass"), "the city sounds like stone")
	# The same stride drawn with four times the pictures, as the new warrior walk has.
	var sprite: AnimatedSprite2D = player._sprite
	var real := sprite.sprite_frames
	var dense := real.duplicate() as SpriteFrames
	for dir: String in ["e", "ne", "se"]:
		var anim := "walk_" + dir
		var count := real.get_frame_count(anim)
		dense.clear(anim)
		for i in range(count * 4):
			dense.add_frame(anim, real.get_frame_texture(anim, i / 4), real.get_frame_duration(anim, i / 4) / 4.0)
	sprite.sprite_frames = dense
	player.global_position = start
	var again: Array = await _walk(1.5)
	_check(absi(again[0] - walked[0]) <= 1, "24 pictures per stride give the same steps as 6 (%d and %d)" % [again[0], walked[0]])
	sprite.sprite_frames = real
	heard.clear()
	await _wait(0.5)
	_check(heard.is_empty(), "standing still is silent %s" % [heard])
	world.load_scene("wild_emerald_1")
	player.global_position = world.get_spawn_world_pos()
	await _wait(0.3)
	await _walk(0.8)
	_check(heard.has("footstep_grass") and not heard.has("footstep_stone"), "the meadow sounds like grass")

func _test_volume() -> void:
	var bus := AudioServer.get_bus_index("SFX")
	_check(bus > 0, "the sounds have their own bus")
	var slider: HSlider = game.hud.find_child("SfxVolumeSlider", true, false)
	slider.value = 40.0
	_check(is_equal_approx(sfx.volume, 0.4) and is_equal_approx(AudioServer.get_bus_volume_db(bus), linear_to_db(0.4)), "the slider sets the volume at once")
	slider.drag_ended.emit(true)
	var saved := Saves.load_account()
	_check(is_equal_approx(float(saved.get("settings", {}).get("sfx_volume", -1.0)), 0.4), "letting go of the slider saves the volume")
	slider.value = 0.0
	heard.clear()
	sfx._play("boss_death", null)
	_check(AudioServer.is_bus_mute(bus) and heard.is_empty(), "0 is silent")
	_check(is_equal_approx(sfx.saved_volume({}), 0.8) and is_equal_approx(sfx.saved_volume({"sfx_volume": 0.4}), 0.4), "a save without a volume uses the default")
	var account := AccountSave.create_empty_account()
	var fine: Array = AccountSave.validate_account(account)
	account["settings"]["sfx_volume"] = 0.25
	var fine_too: Array = AccountSave.validate_account(account)
	account["settings"]["sfx_volume"] = 3
	_check(fine.is_empty() and fine_too.is_empty() and not AccountSave.validate_account(account).is_empty(), "old saves stay valid, a volume above 1 does not")
