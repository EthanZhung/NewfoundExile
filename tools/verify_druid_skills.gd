extends SceneTree

## DRU-SK-01: the druid's four casts and the wolf in a real scene. Body clips per direction, the
## same for the female, both motion sets, walking out of a cast, and the wolf's chase / single bite / whiff.

const JobSystem = preload("res://scripts/core/job_system.gd")
const SkillData = preload("res://scripts/skills/skill_data.gd")
const Saves = preload("res://scripts/save_manager.gd")

const CLIPS := {"Q": "heal", "W": "wolf", "E": "guard", "R": "light"}
const DIRS := {"e": Vector2.RIGHT, "w": Vector2.LEFT, "n": Vector2.UP, "s": Vector2.DOWN}
const DUMMY_SRC := """extends CharacterBody2D
var hp: int = 1000000
var max_hp: int = 1000000
var events: Array = []
var dodge: int = 0
func _ready() -> void:
	add_to_group("enemies")
	collision_layer = 0
	collision_mask = 0
func get_combat_stats(_lv: int = -1) -> Dictionary:
	return {"level": 1, "defense": 0, "evasion": dodge, "crit_resist": 0.0, "hp": hp}
func take_damage(amount: int, _kb: Vector2, is_crit: bool = false, attacker: Node = null) -> void:
	if hp <= 0:
		return
	events.append({"amount": amount, "crit": is_crit, "attacker": attacker})
	hp = maxi(0, hp - amount)
"""

var game: Node2D
var world: Node2D
var player: CharacterBody2D
var dummy_script: GDScript
var _checks := 0
var _failures := 0

func _initialize() -> void:
	_run.call_deferred()
	create_timer(100.0).timeout.connect(func():
		printerr("[FAIL] verify_druid_skills timed out")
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
	Engine.time_scale = 1.0
	if is_instance_valid(game):
		game.free()
	game = null
	Saves.delete_save()
	Saves.delete_account_save()

func _run() -> void:
	await process_frame
	var stamp := Time.get_ticks_usec()
	Saves.save_path = "user://verify_druid_skills_%d.json" % stamp
	Saves.account_path = "user://verify_druid_skills_account_%d.json" % stamp
	dummy_script = GDScript.new()
	dummy_script.source_code = DUMMY_SRC
	dummy_script.reload()
	game = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	root.add_child(game)
	world = game.get_node("World")
	player = game.get_node("Player")
	await _frames(3)
	var rt: Variant = game.get("_respawn_timer")
	if rt is Timer:
		(rt as Timer).stop()
	game.call("switch_scene", "village_warrior")
	await _frames(3)

	_test_data()
	await _test_casts()
	await _test_female()
	await _test_walking()
	await _test_motions()
	await _test_guard_and_light()
	await _test_wolf_hit()
	await _test_wolf_whiff()
	await _test_wolf_pack()

	_cleanup()
	print("VERIFY_DRUID_SKILLS %d checks, %d failures" % [_checks, _failures])
	quit(0 if _failures == 0 else 1)

func _frames(n: int) -> void:
	for i in range(n):
		await physics_frame

## Waits `sec` of simulated time (Engine.time_scale aware).
func _wait(sec: float) -> void:
	var per_tick := Engine.time_scale / float(Engine.physics_ticks_per_second)
	await _frames(int(ceil(sec / per_tick)) + 1)

func _setup(gender: String, facing: String = "s") -> void:
	for e in get_nodes_in_group("enemies"):
		e.free()
	for c in (world.get("projectile_container") as Node).get_children():
		c.free()
	player.set("_is_dead", false)
	player.ui_modal_open = false
	player.transition_locked = false
	player.call("set_character", "druid", gender)
	player.level = 100
	player.job_tier = 4
	player.unlocked_skill_ids = JobSystem.expected_unlocked_skills("druid", 4)
	player.equipment_slots["weapon"] = null
	player.call("recalculate_stats")
	player.hp = player.max_hp
	player.set("_invuln_timer", 0.0)
	player.skill_aim_override = Vector2.INF
	player.skill_caster.reset_all()
	player.skill_executor.reset()
	player.call("teleport_to", world.call("get_spawn_world_pos"))
	player.set("_facing", facing)
	await _frames(2)

func _dummy(offset: Vector2) -> Node2D:
	var d := CharacterBody2D.new()
	d.set_script(dummy_script)
	d.global_position = player.global_position + offset
	(world.get("enemy_container") as Node).add_child(d)
	return d

func _cast(slot: String) -> bool:
	return bool(player.call("try_use_skill_slot", slot))

func _anim() -> String:
	return str((player.get("_sprite") as AnimatedSprite2D).animation)

## The first wolf of the cast; the others are sent away, so that the bites of one wolf can be counted.
func _wolf() -> Node2D:
	var all: Array[Node] = player.skill_executor.get_summons("SK-DRU-03")
	for i in range(1, all.size()):
		all[i].call("die")
	return all[0] as Node2D if not all.is_empty() else null

## Names of the wolf effects that are in the scene now.
func _wolf_art() -> Array[String]:
	var out: Array[String] = []
	for n in (world.get("projectile_container") as Node).get_children():
		if str(n.get("skill_id")) == "SK-DRU-03" and n.get("entry_name") != null:
			out.append(str(n.get("entry_name")))
	return out

func _test_data() -> void:
	var names := {"Q": "治療術", "W": "召喚野狼", "E": "神聖守護", "R": "神聖之光"}
	for slot: String in names:
		var sk := SkillData.get_skill(SkillData.get_skill_id_for_slot("druid", slot))
		_check(str(sk.get("name", "")) == names[slot], "%s is %s" % [slot, names[slot]])
	var pa: Node = root.get_node("PixelArt")
	_check(pa.call("get_skill_icon", "SK-DRU-03") != null and pa.call("get_skill_icon", "SK-DRU-04") != null, "W and E have icons")

func _test_casts() -> void:
	for d: String in DIRS:
		for slot: String in CLIPS:
			await _setup("male", d)
			player.skill_aim_override = player.global_position + (DIRS[d] as Vector2) * 100.0
			var ok := _cast(slot)
			await _frames(3)
			_check(ok and _anim() == "%s_%s" % [CLIPS[slot], d], "male %s facing %s plays its own cast (%s)" % [slot, d, _anim()])

func _test_female() -> void:
	for slot: String in CLIPS:
		await _setup("female")
		var ok := _cast(slot)
		await _frames(3)
		_check(ok and _anim().begins_with(CLIPS[slot] + "_"), "female %s shows her own cast (%s)" % [slot, _anim()])

func _test_walking() -> void:
	await _setup("male")
	var from := player.global_position
	_cast("Q")
	Input.action_press("move_right")
	await _wait(0.12)
	_check(player.global_position.x > from.x + 1.0, "the cast never holds the player in place")
	_check(_anim().begins_with("heal_"), "the cast is still shown right after the key press")
	await _wait(0.3)
	_check(not _anim().begins_with("heal_"), "walking on ends the picture early (%s)" % _anim())
	Input.action_release("move_right")

## DRU-WALK-01: both use the long deliveries; walks keep one pace and the stride phase in all directions.
func _test_motions() -> void:
	for g: String in ["male", "female"]:
		await _setup(g)
		var sf: SpriteFrames = (player.get("_sprite") as AnimatedSprite2D).sprite_frames
		var short := 0
		var off_pace := 0
		for d: String in ["e", "se", "s", "sw", "w", "nw", "n", "ne"]:
			short += int(sf.get_frame_count("walk_" + d) < 20 or sf.get_frame_count("attack_" + d) < 11)
			off_pace += int(absf(_clip_sec(sf, "walk_" + d) - 0.6) > 0.02 or absf(_clip_sec(sf, "attack_" + d) - 0.44) > 0.01)
			off_pace += int(sf.get_animation_loop("attack_" + d) or not sf.get_animation_loop("walk_" + d))
		_check(short == 0, "every %s walk has 20+ frames and every attack 11+" % g)
		_check(off_pace == 0, "every %s walk takes 0.6 s per stride, every attack 0.44 s" % g)
		Input.action_press("move_right")
		var seen := {}
		for i in range(60):
			await physics_frame
			seen[(player.get("_sprite") as AnimatedSprite2D).frame] = true
		Input.action_release("move_right")
		_check(_anim() == "walk_e" and seen.size() >= 18, "one second of %s walking shows a whole stride (%d frames)" % [g, seen.size()])
		await _setup(g)
		player.call("_do_primary_action", player.global_position + Vector2(100, 0))
		seen = {}
		for i in range(20):
			await physics_frame
			if _anim() == "attack_e":
				seen[(player.get("_sprite") as AnimatedSprite2D).frame] = true
		_check(seen.size() >= 8 and seen.has(4), "the %s basic attack plays up to its flash and on (%d frames)" % [g, seen.size()])
	await _setup("female")
	var spr: AnimatedSprite2D = player.get("_sprite")
	_check(spr.sprite_frames.get_frame_count("die_s") == 6 and not spr.sprite_frames.get_animation_loop("die_s"), "her death has 6 frames and stays down")
	await _setup("male")
	spr = player.get("_sprite")
	spr.play("walk_s")
	spr.set_frame_and_progress(17, 0.0) # half of 34
	player.call("_play_anim", "walk_e", 1.0)
	_check(spr.animation == &"walk_e" and spr.frame == 11, "turning keeps the same share of the stride (%d of 22)" % spr.frame)

func _clip_sec(sf: SpriteFrames, anim: String) -> float:
	var total := 0.0
	for i in range(sf.get_frame_count(anim)):
		total += sf.get_frame_duration(anim, i)
	return total / sf.get_animation_speed(anim)

func _test_guard_and_light() -> void:
	await _setup("male")
	_cast("E")
	await _wait(2.8)
	player.base_shield.drain() # the skill must block, not the base shield
	var hp: int = player.hp
	player.call("take_damage", 50, Vector2.ZERO)
	_check(player.hp == hp, "神聖守護 still protects after 2.8 s")
	await _wait(0.4)
	player.base_shield.drain()
	player.call("take_damage", 50, Vector2.ZERO)
	_check(player.hp < hp, "神聖守護 is over after 3 s")

	await _setup("male")
	var d := _dummy(Vector2.RIGHT * 100.0)
	player.skill_aim_override = d.global_position
	_cast("R")
	await _wait(0.12)
	_check((d.get("events") as Array).is_empty(), "神聖之光 has not hit before 0.2 s")
	await _wait(0.13)
	_check((d.get("events") as Array).size() == 1, "神聖之光 hits at 0.2 s, not at the end of the clip")
	await _wait(1.0)
	_check((d.get("events") as Array).size() == 1, "神聖之光 hits once")

func _test_wolf_hit() -> void:
	await _setup("male", "e")
	var d := _dummy(Vector2.RIGHT * 250.0)
	_cast("W")
	var w := _wolf()
	_check(w != null and w.global_position.x > player.global_position.x, "a wolf appears in front of the druid")
	if w == null:
		return
	var from := w.global_position
	await _wait(0.5)
	_check(w.global_position == from, "the wolf stands on its circle while it fades in")
	await _wait(0.5)
	_check(w.global_position.distance_to(from) > 40.0 and (w.get("_sprite") as AnimatedSprite2D).animation == "run", "then it runs at the enemy")
	var seen: Array[String] = []
	for i in range(180):
		await physics_frame
		for a: String in _wolf_art():
			if not seen.has(a):
				seen.append(a)
		if not (d.get("events") as Array).is_empty() and not bool(w.call("is_biting")):
			break
	var ev: Array = d.get("events")
	_check(ev.size() == 1, "one leap bites exactly once (%d)" % ev.size())
	_check(seen.has("bite") and seen.has("spark") and seen.has("landing") and not seen.has("whiff"), "a hit shows fangs, star and landing dust (%s)" % str(seen))
	await _wait(2.5)
	_check(ev.size() == 3, "it bites again every 1.2 s (%d after 2.5 s more)" % ev.size())
	d.set("hp", 0)
	d.free()
	await _wait(1.5)
	_check(w.global_position.distance_to(player.global_position) < 80.0, "without enemies it comes back to the druid")

func _test_wolf_whiff() -> void:
	await _setup("male", "e")
	var d := _dummy(Vector2.RIGHT * 150.0)
	_cast("W")
	var w := _wolf()
	for i in range(240):
		await physics_frame
		if bool(w.call("is_biting")):
			break
	_check(bool(w.call("is_biting")), "the wolf starts its attack")
	await _wait(0.1)
	d.global_position += Vector2.RIGHT * 200.0
	var seen: Array[String] = []
	while bool(w.call("is_biting")):
		await physics_frame
		for a: String in _wolf_art():
			if not seen.has(a):
				seen.append(a)
	_check((d.get("events") as Array).is_empty(), "an enemy that got away takes no damage")
	_check(seen.has("whiff") and seen.has("landing") and not seen.has("bite") and not seen.has("spark"), "a miss shows only the swish and landing dust (%s)" % str(seen))

## Three wolves a cast, twelve at most, and a new cast never loses the older wolves (DEC-389).
func _test_wolf_pack() -> void:
	await _setup("male", "e")
	var ex: RefCounted = player.skill_executor
	for want: int in [3, 6, 9, 12]:
		player.skill_caster.reset_all()
		_check(_cast("W") and int(ex.call("count_live_summons", "SK-DRU-03")) == want, "cast adds three wolves: %d" % want)
		_check(is_equal_approx(float(player.skill_caster.get_cooldown_total("SK-DRU-03")), 10.0), "the 10 s cooldown starts with the cast")
		await _wait(0.4)
	player.skill_caster.reset_all()
	_check(not _cast("W") and int(ex.call("count_live_summons", "SK-DRU-03")) == 12, "a full pack refuses the cast")
	_check(float(player.skill_caster.get_cooldown_remaining("SK-DRU-03")) == 0.0, "a refused cast costs no cooldown")
	await _wait(3.0)
	var pack: Array[Node] = ex.call("get_summons", "SK-DRU-03")
	var slots := {}
	var nearest := INF
	for i in range(pack.size()):
		slots[int(pack[i].get("pack_slot"))] = true
		for j in range(i):
			nearest = minf(nearest, (pack[i] as Node2D).global_position.distance_to((pack[j] as Node2D).global_position))
	_check(slots.size() == 12 and nearest > 30.0, "twelve wolves wait on twelve places (closest %.0f px)" % nearest)
	pack[4].call("die")
	pack[7].call("die")
	await _frames(2)
	_check(_cast("W") and int(ex.call("count_live_summons", "SK-DRU-03")) == 12, "with ten alive a cast only fills up to twelve")
	slots.clear()
	for w: Node in ex.call("get_summons", "SK-DRU-03"):
		slots[int(w.get("pack_slot"))] = true
	_check(slots.size() == 12 and slots.has(4) and slots.has(7), "new wolves take the free places")
	var d := _dummy(Vector2.RIGHT * 200.0)
	await _wait(5.0)
	var bites := (d.get("events") as Array).size()
	_check(bites >= 30, "the whole pack reaches one enemy and bites (%d bites in 5 s)" % bites)
	ex.call("dismiss_all_summons")
	await _frames(2)
	_check(int(ex.call("count_live_summons", "SK-DRU-03")) == 0, "death or a scene change dismisses all casts, not only the last")
