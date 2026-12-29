extends SceneTree

## Verification for the swordsman repaired action pack (劍士動作修正版_v2):
## 1. Warrior 3-stage pink basic combo (combo1/2/3 + SK-WAR-BASIC front/back VFX, 4 dirs x 2 genders)
## 2. Q sweep 33-frame blue-white VFX + 6-pose body sync (4 dirs x 2 genders)
## 3. W golden whirlwind 12-angle body + 24-frame gold_back/gold_front VFX (2 genders)
## 4. Monster hit 12-frame slash spark (normal/crit x default/flipped alternation + reduced frame 3)

const JobSystem = preload("res://scripts/core/job_system.gd")
const SkillVfx = preload("res://scripts/skills/skill_vfx.gd")
const HitSpark = preload("res://scripts/combat/hit_spark.gd")
const DelayedHit = preload("res://scripts/combat/delayed_hit.gd")
const EquipmentInstance = preload("res://scripts/equipment/equipment_instance.gd")
const Saves = preload("res://scripts/save_manager.gd")

const DT := 1.0 / 60.0
## Male slash art [combo1, combo2, combo3] (WAR-ATK-01): the same frames and contact frames in every direction.
const MALE_FRAMES := [11, 10, 12]
const MALE_CONTACT := [5, 4, 5]
const DIRS4: Array[String] = ["e", "w", "n", "s"]
const DIR_VEC := {"e": Vector2.RIGHT, "w": Vector2.LEFT, "n": Vector2.UP, "s": Vector2.DOWN}
const DUMMY_SRC := """extends CharacterBody2D
var hp: int = 1000000
var max_hp: int = 1000000
var hits: int = 0
var damages: Array[int] = []
func _ready() -> void:
	add_to_group("enemies")
	collision_layer = 0
	collision_mask = 0
func get_combat_stats(_lv: int = -1) -> Dictionary:
	return {"level": 1, "defense": 0, "evasion": 0, "crit_resist": 0.0, "hp": hp}
func take_damage(amount: int, _kb: Vector2, _crit: bool = false, _attacker: Node = null) -> void:
	hits += 1
	damages.append(amount)
"""

var game: Node2D
var world: Node2D
var player: CharacterBody2D
var dummy_script: GDScript
var _checks := 0
var _failures := 0

func _initialize() -> void:
	preload("res://scripts/skills/skill_data.gd").warrior_kit_override = "legacy" # covers the old kit; the shipped one has verify_warrior_skills_v2.gd
	_run.call_deferred()
	create_timer(120.0).timeout.connect(func():
		printerr("[FAIL] verify_warrior_actions_v2 timed out")
		_cleanup()
		quit(1)
	)

func _check(ok: bool, context: String) -> void:
	_checks += 1
	if ok:
		print("  ok  %s" % context)
	else:
		_failures += 1
		printerr("[FAIL] %s" % context)

func _cleanup() -> void:
	EquipmentInstance.reduced_ancient_vfx = false
	SkillVfx.set_enabled(true)
	if is_instance_valid(game):
		game.free()
	game = null
	Saves.delete_save()
	Saves.delete_account_save()

func _run() -> void:
	await process_frame
	JobSystem._get_skills_config()["skills"]["SK-WAR-02"]["disabled"] = false # off in game (DEC-407); its mechanics stay covered
	var stamp := Time.get_ticks_usec()
	Saves.save_path = "user://verify_warrior_actions_v2_%d.json" % stamp
	Saves.account_path = "user://verify_warrior_actions_v2_account_%d.json" % stamp
	dummy_script = GDScript.new()
	dummy_script.source_code = DUMMY_SRC
	dummy_script.reload()
	game = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	root.add_child(game)
	world = game.get_node("World")
	player = game.get_node("Player")
	for i in range(3):
		await physics_frame
	var rt: Variant = game.get("_respawn_timer")
	if rt is Timer:
		(rt as Timer).stop()
	game.call("switch_scene", "village_warrior")
	for i in range(3):
		await physics_frame
	player.set_physics_process(false)

	await _test_basic_combo()
	await _test_q_sweep_vfx()
	await _test_w_gold_whirl()
	await _test_hit_spark_v2()

	_cleanup()
	print("VERIFY_WARRIOR_ACTIONS_V2 %d checks, %d failures" % [_checks, _failures])
	quit(0 if _failures == 0 else 1)

func _tick(n: int = 1) -> void:
	for i in range(n):
		await physics_frame
		player._physics_process(DT)

func _setup(gender: String = "male") -> void:
	for e in get_nodes_in_group("enemies"):
		e.free()
	for c in (world.get("projectile_container") as Node).get_children():
		c.free()
	SkillVfx.set_enabled(true)
	player.set("_is_dead", false)
	player.ui_modal_open = false
	player.transition_locked = false
	player.call("set_character", "warrior", gender)
	player.level = 100
	player.job_tier = 4
	player.unlocked_skill_ids = JobSystem.expected_unlocked_skills("warrior", 4)
	player.equipment_slots["weapon"] = null
	player.call("select_slot", 0)
	player.call("recalculate_stats")
	player.hp = player.max_hp
	player.set("_invuln_timer", 0.0)
	player.set("_action_cd", 0.0)
	player.call("clear_mouse_move_target")
	player.call("teleport_to", world.call("get_spawn_world_pos"))
	await _tick(2)

func _dummy(offset: Vector2) -> Node2D:
	var d := CharacterBody2D.new()
	d.set_script(dummy_script)
	(world.get("enemy_container") as Node).add_child(d)
	d.global_position = player.global_position + offset
	return d

func _arts() -> Array:
	return (world.get("projectile_container") as Node).get_children().filter(func(c: Node) -> bool:
		return not c.is_queued_for_deletion() and c is SkillVfx)

func _sprite() -> AnimatedSprite2D:
	return player.get("_sprite")

func _test_basic_combo() -> void:
	var expected_offsets := [0, 12, 20]
	var expected_clips := ["combo1", "combo2", "combo3"]
	for g: String in ["male", "female"]:
		for d: String in DIRS4:
			var expected_hits: Array = MALE_CONTACT if g == "male" else [2, 1, 3]
			await _setup(g)
			var dir_v: Vector2 = DIR_VEC[d]
			var target := _dummy(dir_v * 40.0)
			var ok := true
			for stage in range(4):
				var idx := stage % 3
				player.set("_action_cd", 0.0)
				player.call("_do_primary_action", player.global_position + dir_v * 50.0)
				var arts := _arts()
				var want_z := 3 if d == "n" else 6
				var want_clip: String = "combo1back" if g == "male" and stage == 3 else expected_clips[idx] # straight after the 3rd slash the sword comes back first
				ok = ok and _sprite().animation == "%s_%s" % [want_clip, d]
				if g == "male":
					ok = ok and arts.is_empty()
					ok = ok and _sprite().sprite_frames.get_frame_count(_sprite().animation) == MALE_FRAMES[idx]
				else:
					ok = ok and arts.size() == 1 and (arts[0] as Node2D).z_index == want_z
					ok = ok and int(arts[0].call("get_frame")) == expected_offsets[idx] + _sprite().frame
				var contact_ticks := 15 if idx == 2 else 9
				await _tick(contact_ticks - 1)
				ok = ok and _sprite().frame < expected_hits[idx] and int(target.get("hits")) == stage
				await _tick()
				ok = ok and _sprite().frame == expected_hits[idx]
				if g == "female":
					ok = ok and int(arts[0].call("get_frame")) == expected_offsets[idx] + expected_hits[idx]
				ok = ok and int(target.get("hits")) == stage + 1
			await _tick(65)
			ok = ok and _arts().is_empty()
			_check(ok, "%s %s: 3-stage combo cycles 1->2->3->1 with heavy 3rd hit and cleans up" % [g, d])

	_test_male_combo_art()
	_test_male_motion_art()
	await _test_male_combo_flow()

	for g: String in ["male", "female"]:
		await _setup(g)
		player.call("_do_primary_action", player.global_position + Vector2.RIGHT * 50.0)
		await _tick(78)
		player.set("_action_cd", 0.0)
		player.call("_do_primary_action", player.global_position + Vector2.RIGHT * 50.0)
		_check(_sprite().animation == (&"combo1_e" if g == "male" else &"combo2_e"), "%s combo at 1.3 s" % g)

	await _setup("female")
	player.call("_do_primary_action", player.global_position + Vector2.RIGHT * 50.0)
	_check(_sprite().animation == &"combo1_e", "combo starts at stage 1")
	await _tick(100)
	player.set("_action_cd", 0.0)
	player.call("_do_primary_action", player.global_position + Vector2.RIGHT * 50.0)
	_check(_sprite().animation == &"combo1_e", "combo resets to stage 1 after >1.5 s idle")

	await _setup("male")
	var d_pause := _dummy(Vector2.RIGHT * 40.0)
	player.call("command_attack_target", d_pause)
	# 3-hit combo lands at ~0.15s, ~0.58s, ~1.10s (heavier 0.24s wind-up on 3rd), then the next stage 1 starts ~0.3s after the 3rd hit
	await _tick(76)
	var hits_after_combo := int(d_pause.get("hits"))
	var cd_after_combo := float(player.get("_action_cd"))
	await _tick(12) # the next stage 1 has started, no 4th hit yet
	var next_started := _sprite().animation == &"combo1back_e"
	var hits_mid_pause := int(d_pause.get("hits"))
	await _tick(12) # 4th hit (new stage 1) lands
	var hits_after_pause := int(d_pause.get("hits"))
	player.call("clear_mouse_move_target")
	_check(hits_after_combo == 3 and cd_after_combo > 0.05 and cd_after_combo < 0.25 and next_started and hits_mid_pause == 3 and hits_after_pause == 4,
		"warrior 3-hit combo starts over ~0.3 s after the heavy finisher lands (hits=%d/%d/%d, cd=%.2f)" % [hits_after_combo, hits_mid_pause, hits_after_pause, cd_after_combo])

	# Verify 3rd stage deals ~1.6x base damage (compare non-crit ratio with 0% crit rate)
	await _setup("male")
	player.computed_stats["crit_rate"] = 0.0
	var d_dmg := _dummy(Vector2.RIGHT * 40.0)
	for s in range(3):
		player.set("_action_cd", 0.0)
		player.call("_do_primary_action", player.global_position + Vector2.RIGHT * 50.0)
		await _tick(16 if s == 2 else 10)
	var dmgs: Array = d_dmg.get("damages")
	var ratio := float(dmgs[2]) / maxf(1.0, float(dmgs[0])) if dmgs.size() >= 3 else 0.0
	_check(dmgs.size() == 3 and ratio >= 1.45 and ratio <= 1.75,
		"warrior 3rd finisher deals ~1.6x damage (d1=%s, d2=%s, d3=%s, ratio=%.2f)" % [
			str(dmgs[0]) if dmgs.size() > 0 else "?",
			str(dmgs[1]) if dmgs.size() > 1 else "?",
			str(dmgs[2]) if dmgs.size() > 2 else "?",
			ratio,
		])

	player.call("trigger_jump")
	await process_frame
	_check(_arts().is_empty(), "jumping mid-combo frees pink combo VFX cleanly")

	# Female warrior 3rd finisher also aligns swing_dur with finish_cd (no idle flash before the next slash)
	await _setup("female")
	var d_fem := _dummy(Vector2.RIGHT * 40.0)
	for s in range(3):
		player.set("_action_cd", 0.0)
		player.call("_do_primary_action", player.global_position + Vector2.RIGHT * 50.0)
		if s < 2:
			await _tick(10)
	await _tick(32) # 0.53 s into the 0.54 s finisher: must still hold combo3_e without flashing idle
	_check(_sprite().animation == &"combo3_e", "female warrior holds combo3 recovery at 0.53 s without idle flash (anim=%s)" % _sprite().animation)
	await _tick(15)
	_check(_arts().is_empty() and int(d_fem.get("hits")) == 3, "female warrior finishes combo3 cleanly after recovery beat")

	# Male warrior AI adventurer uses Royal Swordsman combo1 instead of reverting to old attack_ clip
	await _setup("male")
	var bot: CharacterBody2D = (load("res://scripts/bot_adventurer.gd") as GDScript).new()
	var roster: RefCounted = game.get("bot_roster")
	var bot_id: String = (roster.get("active_by_scene") as Dictionary).values().filter(func(ids: Variant) -> bool: return not (ids as Array).is_empty())[0][0]
	bot.call("setup", bot_id, roster, world, player, player.global_position)
	(world.get("bot_container") as Node).add_child(bot)
	bot.set_physics_process(false)
	bot.set("job_id", "warrior")
	bot.set("gender", "male")
	bot.call("_update_stats")
	# The 2x sets are dropped from the cache when many are in use, then loaded again for the next one who
	# needs them: the pictures the player still shows must keep their size (they were halved twice).
	var shown := _sprite().sprite_frames.get_frame_texture("idle_s", 0) as AtlasTexture
	var size_before := shown.atlas.get_size()
	(root.get_node("PixelArt").get("_char_frames_cache") as Dictionary).clear()
	bot.call("_apply_character_frames")
	_check(shown.atlas.get_size() == size_before, "player's pictures keep their size when an AI warrior loads the same set (%s -> %s)" % [size_before, shown.atlas.get_size()])
	bot.global_position = player.global_position + Vector2(0, 30)
	var d_bot := _dummy(Vector2(40, 30))
	bot.call("_attack", d_bot)
	var bot_spr: AnimatedSprite2D = bot.get("_sprite")
	_check(String(bot_spr.animation) == "combo1_e", "male warrior AI bot uses Royal combo1_e on attack (got %s)" % bot_spr.animation)
	for d: String in DIRS4:
		bot.set("_facing", d)
		var landed := [false]
		var blow: RefCounted = DelayedHit.start(0.15, func() -> void: landed[0] = true)
		bot.set("_blow", blow)
		blow.call("tick", 0.14)
		bot.call("_show_swing_frame")
		var before := bot_spr.frame
		blow.call("tick", 0.01)
		bot.call("_show_swing_frame")
		_check(String(bot_spr.animation) == "combo1_" + d and landed[0] and before < MALE_CONTACT[0] and bot_spr.frame == MALE_CONTACT[0],
			"male warrior AI bot %s: blow lands on the contact frame (%d -> %d)" % [d, before, bot_spr.frame])
	bot.set("_blow", null)
	bot.free()

## Normal and 2x art of the male slashes: own pictures for every direction, one after another, and the
## drawing of south and north is not the east one. The fire has the same strength of colour in all of them
## (the first east art was much paler than south and north).
func _test_male_combo_art() -> void:
	var base := "res://assets/characters/%s/warrior/male_sword_motions/sprite_frames.%s"
	for pack: Array in [["v2", "tres"], ["v2_hd", "res"]]:
		var sf := load(base % pack) as SpriteFrames
		var pictures := {}
		for d: String in DIRS4:
			for stage in range(3):
				var anim := "combo%d_%s" % [stage + 1, d]
				var hashes: Array[int] = []
				for i in range(sf.get_frame_count(anim)):
					hashes.append(hash(_picture(sf, anim, i).get_data()))
				pictures[anim] = hashes
		var own := true
		var moving := true
		for stage in range(3):
			for d: String in ["s", "n"]:
				var anim := "combo%d_%s" % [stage + 1, d]
				for h: int in pictures[anim]:
					own = own and not h in pictures["combo%d_e" % (stage + 1)] and not h in pictures["combo%d_w" % (stage + 1)]
				for i in range(1, pictures[anim].size()):
					moving = moving and pictures[anim][i] != pictures[anim][i - 1]
			own = own and pictures["combo%d_s" % (stage + 1)] != pictures["combo%d_n" % (stage + 1)]
		_check(own, "%s: south and north slashes have their own art, not the east one" % pack[0])
		var fire := {}
		for d: String in DIRS4:
			fire[d] = _fire_saturation(sf, d)
		# Standing uses the drawing style of the slashes: as sharp and as tall as the first wind-up frame's art,
		# twelve breathing frames, feet never moving.
		var stands := true
		for d: String in DIRS4:
			var bottoms := {}
			var kinds := {}
			for i in range(sf.get_frame_count("idle_" + d)):
				var pic := _picture(sf, "idle_" + d, i)
				bottoms[int(sf.get_frame_texture("idle_" + d, i).get_size().y) if pack[0] == "v2" else pic.get_used_rect().size.y >= 140] = true
				kinds[hash(pic.get_data())] = true
			stands = stands and sf.get_frame_count("idle_" + d) == 12 and kinds.size() >= 6 and bottoms.size() == 1
		_check(stands, "%s: standing has 12 breathing frames in every direction" % pack[0])
		_check(fire.values().max() - fire.values().min() < 0.05, "%s: the fire is equally strong in every direction %s" % [pack[0], fire])
		_check(moving, "%s: no frame of the south and north slashes repeats the one before" % pack[0])

## Walk, jump and death are drawn like the slashes (generate2dsprite). The player and the AI adventurers use them with
## the sword in hand; without a weapon in hand only the death is taken over, as the others show the sword.
func _test_male_motion_art() -> void:
	var fmt := "res://assets/characters/v2/warrior/%s_sword"
	var art := root.get_node("PixelArt")
	var armed: SpriteFrames = art.get_armed_sprite_frames(fmt + "/sprite_frames.tres", "male", "", fmt + "_motions/sprite_frames.tres")
	var bare: SpriteFrames = art.get_character_sprite_frames("warrior", "male", true)
	var normal := load("res://assets/characters/v2/warrior/male_sword_motions/sprite_frames.tres") as SpriteFrames
	var hd := load("res://assets/characters/v2_hd/warrior/male_sword_motions/sprite_frames.res") as SpriteFrames
	for want: Array in [["walk", 12, 12, 0.60], ["jump", 8, 9, 0.48], ["die", 9, 9, 1.05]]:
		var bad: Array[String] = []
		for d: String in ["s", "se", "e", "ne", "n", "nw", "w", "sw"]:
			var anim := "%s_%s" % [want[0], d]
			var n := normal.get_frame_count(anim)
			var sec := 0.0
			var kinds := {}
			for i in range(n):
				sec += normal.get_frame_duration(anim, i) / normal.get_animation_speed(anim)
				kinds[hash(_picture(normal, anim, i).get_data())] = true
			if n < want[1] or n > want[2] or kinds.size() != n or absf(sec - want[3]) > 0.005:
				bad.append("%s: %d frames, %d different, %.3f s" % [anim, n, kinds.size(), sec])
			if hd.get_frame_count(anim) != n or armed.get_frame_count(anim) != n or armed.get_frame_texture(anim, 0).get_width() != 140:
				bad.append("%s: not the art in use" % anim)
			if (bare.get_frame_texture(anim, 0).get_width() == 140) != (want[0] == "die"):
				bad.append("%s: wrong art with empty hands" % anim)
		_check(bad.is_empty(), "male %s: new art in 8 directions, every frame its own drawing %s" % [want[0], bad])
	for d: String in DIRS4:
		var ground := true
		for i in range(12):
			ground = ground and absi(_picture(normal, "walk_" + d, i).get_used_rect().end.y - 108) <= 2
		_check(ground, "male walk %s: a foot is on the ground in every frame" % d)
		var foot := func(i: int) -> int: return _picture(normal, "jump_" + d, i).get_used_rect().end.y
		var last := normal.get_frame_count("jump_" + d) - 1
		_check(foot.call(0) >= 106 and foot.call(last) >= 106 and foot.call(4) <= 100, "male jump %s: starts and lands on the ground, the middle is in the air (%d %d %d)" % [d, foot.call(0), foot.call(4), foot.call(last)])
		var lying := _picture(normal, "die_" + d, 8).get_used_rect()
		_check(lying.size.x > lying.size.y * 2 and lying.end.y >= 107, "male death %s: ends lying on the ground %s" % [d, lying])
		# The highest drawn rows of the held third slash are the sword, above his head. Its blade leans to his own
		# left; seen from the side it leans back over the left shoulder.
		var held := _picture(normal, "combo3_" + d, normal.get_frame_count("combo3_" + d) - 1)
		var top := held.get_used_rect().position.y
		while top < held.get_height() - 9 and _row_middle(held, top) < 0.0:
			top += 1 # skip rows that are almost transparent
		var tip := _row_middle(held, top)
		var lean := tip - _row_middle(held, top + 8)
		_check(top < 40 and ((lean > 2.0) if d in ["s", "w"] else (lean < -2.0)), "male third slash %s ends with the sword up at his left (tip %.0f,%d, leans %.1f)" % [d, tip, top, lean])

func _row_middle(img: Image, y: int) -> float:
	var xs: Array[int] = []
	for x in range(img.get_width()):
		if img.get_pixel(x, y).a > 0.3:
			xs.append(x)
	return (xs.min() + xs.max()) / 2.0 if not xs.is_empty() else -1.0

## One step of the player's own clock; the engine only runs every sixth one, which keeps the long checks short.
func _tick_fast(i: int) -> void:
	if i % 6 == 0:
		await physics_frame
	player._physics_process(DT)

func _press(action: String, down: bool) -> void:
	if down:
		Input.action_press(action)
	else:
		Input.action_release(action)

## Holding the attack: the body never shows the walk or the standing pose between two slashes, also when the
## target is pushed away and followed. After the last slash the sword is lowered before he stands, the third
## slash ends in one held pose, and the player's own movement still ends the pose at once.
func _test_male_combo_flow() -> void:
	for d: String in DIRS4:
		for pushed in [false, true]:
			await _setup("male")
			var dir_v: Vector2 = DIR_VEC[d]
			var target := _dummy(dir_v * 40.0)
			player.call("command_attack_target", target)
			var odd := {}
			var seen := {}
			var hits := 0
			var first := true
			var spot := player.global_position
			for i in range(260):
				await _tick_fast(i)
				var clip := String(_sprite().animation).get_slice("_", 0)
				seen[clip] = true
				if clip.begins_with("combo"):
					first = false
				elif not first:
					odd[clip] = int(odd.get(clip, 0)) + 1
				if clip == "comboend":
					odd[clip] = int(odd.get(clip, 0)) + 1
				if pushed and int(target.get("hits")) > hits:
					# About what a slash pushes a normal monster. Both start again from the open spot, or the
					# chase would run into the houses of the village.
					var back: Vector2 = spot - player.global_position
					player.global_position += back
					target.global_position += back + dir_v * 45.0
				hits = int(target.get("hits"))
			_check(odd.is_empty() and seen.has("combo1back") and hits >= 6,
				"male %s, target %s: slashes join without walk, stand or lowered sword (%s, %d hits)" % [d, "pushed" if pushed else "still", odd, hits])
		# the held pose of the third slash, then lowering the sword, then standing
		await _setup("male")
		for s in range(3):
			player.set("_action_cd", 0.0)
			player.call("_do_primary_action", player.global_position + DIR_VEC[d] * 50.0)
			await _tick(16 if s == 2 else 10)
		var poses: Array[String] = []
		for i in range(110):
			var now := "%s:%d" % [_sprite().animation, _sprite().frame]
			if poses.is_empty() or poses[-1] != now:
				poses.append(now)
			await _tick_fast(i)
		var last: int = MALE_FRAMES[2] - 1
		var held := poses.find("combo3_%s:%d" % [d, last])
		var tail := poses.slice(held + 1).map(func(p: String) -> String: return p.get_slice("_", 0))
		var lowered := tail.filter(func(p: String) -> bool: return p == "comboend").size()
		_check(held >= 0 and lowered >= 2 and tail.slice(0, lowered).all(func(p: String) -> bool: return p == "comboend") and tail.size() > lowered and tail[lowered] == "idle",
			"male %s: the third slash is held, then the sword is lowered, then he stands %s" % [d, poses.slice(maxi(0, held - 1), held + 6)])
	await _setup("male")
	player.call("_do_primary_action", player.global_position + Vector2.RIGHT * 50.0)
	await _tick(12)
	var before := String(_sprite().animation)
	_press("move_left", true)
	await _tick(2)
	var walking := String(_sprite().animation)
	_press("move_left", false)
	_check(before == "combo1_e" and walking.begins_with("walk_"), "the player's own movement still ends the slash at once (%s -> %s)" % [before, walking])
	await _setup("male")
	var far := _dummy(Vector2.RIGHT * 40.0)
	player.call("command_attack_target", far)
	await _tick(12)
	far.global_position += Vector2.RIGHT * 220.0
	await _tick(4)
	_check(String(_sprite().animation).begins_with("walk_"), "a target that is far away is followed on foot (%s)" % _sprite().animation)
	player.call("clear_mouse_move_target")

## The drawn pixels of one frame. A 2x picture reports half its size in the game, so cutting it through
## the AtlasTexture around it would return only a part.
func _picture(sf: SpriteFrames, anim: String, i: int) -> Image:
	var tex := sf.get_frame_texture(anim, i) as AtlasTexture
	return tex.atlas.get_image() if tex.atlas is ImageTexture else tex.get_image()

func _fire_saturation(sf: SpriteFrames, d: String) -> float:
	var total := 0.0
	var count := 0
	for stage in range(3):
		var img := _picture(sf, "combo%d_%s" % [stage + 1, d], MALE_CONTACT[stage])
		for y in range(img.get_height()):
			for x in range(img.get_width()):
				var c := img.get_pixel(x, y)
				if c.a > 0.5 and c.r > 0.67 and c.r - c.b > 0.35:
					total += c.s
					count += 1
	return snappedf(total / maxi(1, count), 0.001)

func _test_q_sweep_vfx() -> void:
	for g: String in ["male", "female"]:
		var bad: Array[String] = []
		for d: String in DIRS4:
			await _setup(g)
			var dir_v: Vector2 = DIR_VEC[d]
			player.skill_aim_override = player.global_position + dir_v * 80.0
			var cast_ok := bool(player.call("try_use_skill_slot", "q"))
			var arts := _arts()
			var want_z := 3 if d == "n" else 6
			if not cast_ok or arts.size() != 1 or (arts[0].get("_starts") as Array).size() - 1 != 33 or (arts[0] as Node2D).z_index != want_z:
				bad.append("%s_start" % d)
				continue
			player._physics_process(0.140)
			if _sprite().animation != "sweep_" + d or _sprite().frame != 6 or int(arts[0].call("get_frame")) != 6:
				bad.append("%s_draw(%s,%d,%d)" % [d, _sprite().animation, _sprite().frame, int(arts[0].call("get_frame"))])
			player._physics_process(0.085)
			if _sprite().animation != "sweep_" + d or _sprite().frame != 8 or int(arts[0].call("get_frame")) != 8:
				bad.append("%s_halfdraw(%s,%d,%d)" % [d, _sprite().animation, _sprite().frame, int(arts[0].call("get_frame"))])
			player._physics_process(0.135)
			if _sprite().animation != "sweep_" + d or _sprite().frame != 12 or int(arts[0].call("get_frame")) != 12:
				bad.append("%s_hit(%s,%d,%d)" % [d, _sprite().animation, _sprite().frame, int(arts[0].call("get_frame"))])
			player._physics_process(0.090)
			if _sprite().animation != "sweep_" + d or _sprite().frame != 14 or int(arts[0].call("get_frame")) != 14:
				bad.append("%s_midslash(%s,%d,%d)" % [d, _sprite().animation, _sprite().frame, int(arts[0].call("get_frame"))])
			player._physics_process(0.360)
			await process_frame
			if not _arts().is_empty():
				bad.append("%s_cleanup" % d)
		_check(bad.is_empty(), "%s: Q sweep 800 ms 33f continuous draw-sword body + 33f blue-white VFX 1:1 lockstep across 4 cardinal dirs (bad=%s)" % [g, str(bad)])

func _test_w_gold_whirl() -> void:
	for g: String in ["male", "female"]:
		await _setup(g)
		var sf := _sprite().sprite_frames
		var have12 := true
		for i in range(12):
			var anim := "whirl12_%d" % i
			have12 = have12 and sf.has_animation(anim) and sf.get_frame_texture(anim, 0).get_size() == Vector2(110, 99)
		_check(have12, "%s: all 12 whirl12_0..11 110x99 body animations exist" % g)
		player.set("_facing", "s")
		_check(bool(player.call("try_use_skill_slot", "w")), "%s: W dual-layer clockwise whirlwind casts" % g)
		var arts := _arts()
		var zs: Array[int] = []
		for a: Node2D in arts:
			zs.append(a.z_index)
		zs.sort()
		var gold_arts := arts.filter(func(a: Node2D) -> bool: return a.z_index in [3, 6])
		var spin_arts := arts.filter(func(a: Node2D) -> bool: return a.z_index in [2, 12])
		var spin_back_scale := float(SkillVfx.get_layout("SK-WAR-01", "spin_back").get("scale", 1.0))
		var spin_front_scale := float(SkillVfx.get_layout("SK-WAR-01", "spin_front").get("scale", 1.0))
		_check(arts.size() == 4 and zs == [2, 3, 6, 12] \
			and (spin_arts[0].get("_starts") as Array).size() - 1 == 40 \
			and (gold_arts[0].get("_starts") as Array).size() - 1 == 24 \
			and is_equal_approx(spin_back_scale, 0.48) and is_equal_approx(spin_front_scale, 0.48),
			"%s: tightened outer blade-hugging flame (z=2,12, 40f, scale=%.2f/%.2f) and inner gold (z=3,6, 24f) spawn together (zs=%s)" % [g, spin_back_scale, spin_front_scale, str(zs)])
		var seen12 := {}
		var seen24 := {}
		var cw_dirs: Array[String] = []
		for step in range(74):
			await _tick()
			if _sprite().animation.begins_with("whirl12_"):
				seen12[String(_sprite().animation)] = true
			var facing := str(player.get("_facing"))
			if cw_dirs.is_empty() or cw_dirs.back() != facing:
				cw_dirs.append(facing)
			if gold_arts[0].visible:
				seen24[int(gold_arts[0].call("get_frame"))] = true
		player.call("try_use_skill_slot", "w")
		for step in range(45):
			await _tick()
		var cw_ok := cw_dirs.slice(0, 8) == ["s", "sw", "w", "nw", "n", "ne", "e", "se"]
		_check(cw_ok and seen12.size() == 12 and seen24.size() == 24 and _arts().is_empty(),
			"%s: clockwise spin (%s), 12 body angles (%d), 24 gold frames (%d), clean end" % [g, str(cw_dirs.slice(0, 8)), seen12.size(), seen24.size()])

func _test_hit_spark_v2() -> void:
	await _setup("male")
	var m := (load("res://scripts/enemies/wild_enemy.gd") as GDScript).new() as Node2D
	m.call("setup_wild", "masked_swordsman", 1, "normal", player.global_position + Vector2(45, 0), world)
	(world.get("enemy_container") as Node).add_child(m)
	m.set_physics_process(false)
	m.set("max_hp", 1000000)
	m.set("hp", 1000000)

	var clips_ok := true
	for key: String in ["normal", "normal_flipped", "crit", "crit_flipped"]:
		var c := HitSpark.clip(key.begins_with("crit"), key.ends_with("flipped"))
		clips_ok = clips_ok and int(c.get("frames", 0)) == 12 and int(c.get("frame_ms", 0)) == 30
	_check(clips_ok, "HitSpark loads all 4 12-frame x 30 ms clips (normal/crit x default/flipped)")

	m.call("take_damage", 10, Vector2.ZERO, false, player)
	var tex1: Texture2D = (m.get_meta("hit_spark") as Node).get("_tex")
	await _tick()
	m.call("take_damage", 10, Vector2.ZERO, false, player)
	var tex2: Texture2D = (m.get_meta("hit_spark") as Node).get("_tex")
	_check(tex1 != null and tex2 != null and tex1 != tex2, "consecutive hits alternate default and flipped slash sheets")

	EquipmentInstance.reduced_ancient_vfx = true
	await _tick()
	m.call("take_damage", 10, Vector2.ZERO, true, player)
	var sp: Node2D = m.get_meta("hit_spark")
	_check(int(sp.call("frame")) == 3, "reduced effects holds peak starburst frame 3")
	EquipmentInstance.reduced_ancient_vfx = false
