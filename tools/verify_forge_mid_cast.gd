extends SceneTree

## ENH-003: pressing O and enhancing the worn weapon in the middle of a skill. The window interrupts
## the skill; the body, the weapon in hand and the skill state must return to what they were at rest,
## nothing may hit while the window is open, and the skill must work again after closing it.
## `same_frame` enhances before the physics step that interrupts the skill, `next_step` after it.
## The player is stepped by hand, so the moment of the key press is exact.

const EquipmentGenerator = preload("res://scripts/equipment/equipment_generator.gd")
const Enhancement = preload("res://scripts/equipment/enhancement.gd")
const JobSystem = preload("res://scripts/core/job_system.gd")
const Saves = preload("res://scripts/save_manager.gd")

const DT := 1.0 / 60.0
## [job, weapon, slot, seconds into the cast, name]
const CASES := [
	["warrior", "weapon_warrior_greatsword", "w", 0.10, "whirlwind wind-up"],
	["warrior", "weapon_warrior_greatsword", "w", 1.00, "whirlwind spinning"],
	["lancer", "weapon_lancer_lance", "q", 0.08, "lunge"],
	["lancer", "weapon_lancer_lance", "w", 0.50, "overlord charge"],
	["lancer", "weapon_lancer_lance", "e", 0.05, "tornado summon"],
	["lancer", "weapon_lancer_lance", "r", 0.40, "rapid thrusts"],
	["warrior", "weapon_warrior_greataxe", "w", 1.00, "whirlwind with a greataxe"],
	["lancer", "weapon_lancer_spear", "r", 0.40, "rapid thrusts with a spear"],
]
const DUMMY_SRC := """extends CharacterBody2D
var hp: int = 100000000
var hits: int = 0
func _ready() -> void:
	add_to_group("enemies")
	collision_layer = 0
	collision_mask = 0
func get_combat_stats(_lv: int = -1) -> Dictionary:
	return {"level": 1, "defense": 0, "evasion": 0, "crit_resist": 10.0, "hp": hp}
func take_damage(_amount: int, _kb: Vector2, _crit: bool = false, _attacker: Node = null) -> void:
	hits += 1
"""

class ScriptErrors extends Logger:
	var messages: Array[String] = []
	func _log_error(_function: String, file: String, line: int, code: String, rationale: String, _notify: bool, type: int, _traces: Array[ScriptBacktrace]) -> void:
		if type == ERROR_TYPE_SCRIPT:
			messages.append("%s:%d %s %s" % [file, line, code, rationale])

var game: Node2D
var world: Node2D
var player: CharacterBody2D
var hud: Node
var dummy_script: GDScript
var _errors := ScriptErrors.new()
var _checks := 0
var _failures := 0

func _initialize() -> void:
	preload("res://scripts/skills/skill_data.gd").warrior_kit_override = "legacy" # covers the old kit; the shipped one has verify_warrior_skills_v2.gd
	OS.add_logger(_errors)
	_run.call_deferred()
	create_timer(200.0).timeout.connect(func():
		printerr("[FAIL] verify_forge_mid_cast timed out")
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
	if is_instance_valid(game):
		game.free()
	game = null
	Saves.delete_save()
	Saves.delete_account_save()

func _run() -> void:
	await process_frame
	var stamp := Time.get_ticks_usec()
	Saves.save_path = "user://verify_forge_mid_cast_%d.json" % stamp
	Saves.account_path = "user://verify_forge_mid_cast_account_%d.json" % stamp
	dummy_script = GDScript.new()
	dummy_script.source_code = DUMMY_SRC
	dummy_script.reload()
	game = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	root.add_child(game)
	world = game.get_node("World")
	player = game.get_node("Player")
	hud = game.get_node("HUD")
	for i in range(3):
		await physics_frame
	(game.get("_respawn_timer") as Timer).stop()
	game.call("switch_scene", "village_warrior")
	while hud._fade_overlay.visible or player.transition_locked:
		await physics_frame
	for bot in get_nodes_in_group("bots"):
		(bot as Node).set_physics_process(false)
	player.set_physics_process(false)

	for case: Array in CASES:
		for gender: String in ["male", "female"]:
			for same_frame: bool in [true, false]:
				await _test_case(case, gender, same_frame)

	_check(_errors.messages.is_empty(), "no script errors (%s)" % str(_errors.messages))
	_cleanup()
	OS.remove_logger(_errors)
	print("VERIFY_FORGE_MID_CAST %d checks, %d failures" % [_checks, _failures])
	quit(0 if _failures == 0 else 1)

## `real_time` also lets the effects that move by themselves (the tornado) run at the same pace.
func _tick(sec: float, real_time: bool = false) -> void:
	for i in range(roundi(sec / DT)):
		player._physics_process(DT)
		if real_time or i % 6 == 5:
			await physics_frame
	await physics_frame

func _press_o() -> void:
	var ev := InputEventKey.new()
	ev.physical_keycode = KEY_O
	ev.keycode = KEY_O
	ev.pressed = true
	root.push_input(ev)

func _setup(job: String, weapon: String, gender: String) -> Node2D:
	for e in get_nodes_in_group("enemies"):
		e.free()
	player.call("set_character", job, gender)
	player.level = 100
	player.job_tier = 4
	player.unlocked_skill_ids = JobSystem.expected_unlocked_skills(job, 4)
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	player.equipment_slots["weapon"] = EquipmentGenerator.create_instance(weapon, 60, "epic", rng)
	for i in range(1, player.TOTAL_SLOTS):
		player.slots[i] = {}
	player.pickup_item(Enhancement.ITEM_ID, 50)
	player.gold = 100000
	player.call("select_slot", 0)
	player.call("recalculate_stats")
	player.hp = player.max_hp
	player.call("_apply_character_frames", true)
	player.skill_caster.reset_all()
	player.call("teleport_to", world.call("get_spawn_world_pos"))
	player.set("_facing", "e")
	var d := CharacterBody2D.new()
	d.set_script(dummy_script)
	(world.get("enemy_container") as Node).add_child(d)
	d.global_position = player.global_position + Vector2(60, 0)
	await _tick(0.3)
	return d

func _cast(slot: String, target: Node2D) -> bool:
	player.skill_aim_override = target.global_position
	return bool(player.call("try_cast_engine_slot", slot))

func _busy() -> bool:
	var ex: RefCounted = player.skill_executor
	return ex.is_spinning() or ex.is_channeling() or ex.is_charging() or ex.locks_movement() \
		or player.skill_caster.busy_skill_id != "" or player.is_skill_swinging()

## What the player looks like at rest: body art, weapon in hand and pose.
func _look() -> Dictionary:
	var sprite: AnimatedSprite2D = player.get("_sprite")
	var tool: Sprite2D = player.get("_tool_sprite")
	var body: Node2D = player.get("_body_root")
	return {
		"frames": sprite.sprite_frames, "anim": String(sprite.animation).get_slice("_", 0), "playing": sprite.is_playing(),
		"shown": sprite.visible, "armed": player.get("_armed_set_name"),
		"tool_shown": tool.visible, "tool": tool.texture if tool.visible else null,
		"body": [body.position, body.scale, body.rotation],
		"camera": (player.get_node("Camera2D") as Camera2D).offset,
	}

static func _differences(a: Dictionary, b: Dictionary) -> String:
	var out: PackedStringArray = []
	for key: String in a:
		if a[key] != b[key]:
			out.append("%s: %s -> %s" % [key, a[key], b[key]])
	return ", ".join(out)

func _test_case(case: Array, gender: String, same_frame: bool) -> void:
	var slot: String = case[2]
	var name := "%s %s %s (%s)" % [gender, case[0], case[4], "same_frame" if same_frame else "next_step"]
	var target: Node2D = await _setup(case[0], case[1], gender)
	var panel: PanelContainer = hud._forge_panel
	panel.set("_cooldown_left", 0.0)
	var rest := _look()
	var attack := int(player.call("get_combat_stats")["attack"])

	if same_frame and gender == "male":
		print("%s: separate weapon sprite %s, armed set '%s'" % [case[1], "shown" if rest["tool_shown"] else "hidden", rest["armed"]])
	var cast := _cast(slot, target)
	await _tick(float(case[3]))
	_check(cast and _busy(), "%s: the skill is running when O is pressed" % name)
	_press_o()
	_check(panel.visible and player.ui_modal_open, "%s: O opens the forge" % name)
	if not same_frame:
		await _tick(DT)
	var hits := int(target.get("hits"))
	var res: Dictionary = panel.press_enhance()
	_check(bool(res["ok"]) and int(player.get_equipped_item("weapon")["enhance_level"]) == 1 and player.gold == 99900
		and player.get_item_count(Enhancement.ITEM_ID) == 49, "%s: +0 -> +1 for exactly 1 stone and 100 gold" % name)
	_check(int(player.call("get_combat_stats")["attack"]) > attack, "%s: attack goes up at once" % name)
	await _tick(0.5)
	_check(not _busy(), "%s: no skill state is left" % name)
	var diff := _differences(rest, _look())
	_check(diff == "", "%s: body and weapon look as at rest %s" % [name, diff])
	_check(int(target.get("hits")) == hits or slot == "e", "%s: nothing hits while the window is open" % name)

	_press_o()
	_check(not panel.visible and not player.ui_modal_open, "%s: O closes the forge" % name)
	await _tick(DT)
	diff = _differences(rest, _look())
	_check(diff == "" and not player.get("_held_tool_stale"), "%s: and still does after closing, weapon refreshed %s" % [name, diff])
	player.skill_caster.reset_all()
	hits = int(target.get("hits"))
	cast = _cast(slot, target)
	await _tick(1.3, slot == "e")
	_check(cast and int(target.get("hits")) > hits, "%s: the skill casts and hits again" % name)
	if _busy(): # held skills stop on the second press
		player.call("try_cast_engine_slot", slot)
		await _tick(1.0)
	_check(not _busy(), "%s: and ends normally" % name)
