extends SceneTree
## Forward+ visual capture for Royal Swordsman v2 skills (WAR-SK-V2 / DEC-402) in wild_red_rock_1.
## Captures: Q1 sweep + HUD recast UI, Q2 flame dragon, W dimensional rift, E sword array + ignited E->Q1->Q2,
## and R sword barrage + E->R golden thunder. Saved outside repo in evidence/warrior_skills_v2/<time>/.
##
## Run via: powershell -File tools/run_all_checks.ps1 -Only capture_warrior_skills_v2

const JobSystem = preload("res://scripts/core/job_system.gd")
const SkillData = preload("res://scripts/skills/skill_data.gd")
const Saves = preload("res://scripts/save_manager.gd")
const EvidencePaths = preload("res://tools/evidence_paths.gd")
const SCENE := "wild_red_rock_1"

var _out := ""
var _game: Node
var _player: CharacterBody2D
var _world: Node2D
var _center := Vector2.ZERO
var _failures := 0

func _initialize() -> void:
	SkillData.warrior_kit_override = "v2"
	SkillData.warrior_v2_tuning_override = "fast"
	_run.call_deferred()

func _run() -> void:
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
	_player.call("set_character", "warrior", "male")
	_player.level = 100
	_player.job_tier = 4
	_player.unlocked_skill_ids = JobSystem.expected_unlocked_skills("warrior", 4)
	_player.call("recalculate_stats")
	_player.hp = _player.max_hp
	_game.call("switch_scene", SCENE)
	(_game.get("_respawn_timer") as Timer).stop()
	await create_timer(2.2).timeout
	(_game.get_node("HUD") as Node).call("close_panels")
	_clear_enemies()
	_center = _player.global_position + Vector2(180, 0)
	if not bool(_world.call("is_cell_walkable_for_bot", _world.call("world_to_tile", _center))):
		_center = _player.global_position
	_player.call("teleport_to", _center)
	_spawn_targets(_center + Vector2(0, 75))
	await create_timer(0.35).timeout

	# 0a. South basic attack (native 16-frame S_南 combo1 at contact frame 9)
	_player.set("_action_cd", 0.0)
	_player.set("_basic_combo_step", 0)
	_player.call("_do_primary_action", _player.global_position + Vector2(0, 80))
	for _k in range(9):
		await physics_frame
	await _shoot("0a_basic_attack_s")
	await create_timer(0.45).timeout

	# 0b. North basic attack (native 16-frame N_北 combo1 at contact frame 9)
	_reset_stage()
	_spawn_targets(_center + Vector2(0, -65))
	_player.set("_action_cd", 0.0)
	_player.set("_basic_combo_step", 0)
	_player.call("_do_primary_action", _player.global_position + Vector2(0, -80))
	for _k in range(9):
		await physics_frame
	await _shoot("0b_basic_attack_n")
	await create_timer(0.45).timeout

	_reset_stage()
	_spawn_targets(_center + Vector2(120, 0))
	await create_timer(0.15).timeout

	# 1. Q1 sweep + HUD recast state
	_player.skill_aim_override = _center + Vector2(150, 0)
	_player.call("try_cast_engine_slot", "q")
	await create_timer(0.39).timeout
	await _shoot("1_q1_sweep_and_recast_hud")

	# 2. Q2 flame dragon mid-flight
	await create_timer(0.20).timeout
	_player.call("try_cast_engine_slot", "q")
	await create_timer(0.24).timeout
	await _shoot("2_q2_flame_dragon")

	# 3. W dimensional dash + delayed rift slashes
	await create_timer(0.60).timeout
	_reset_stage()
	_spawn_targets(_center + Vector2(110, 0))
	_player.skill_aim_override = _center + Vector2(210, 0)
	_player.call("try_cast_engine_slot", "w")
	await create_timer(0.28).timeout
	await _shoot("3_w_dimensional_rift")

	# 4. E holy sword array + E->Q1->Q2 ignited golden dragon
	await create_timer(0.60).timeout
	_reset_stage()
	_spawn_targets(_center + Vector2(140, 0))
	_player.skill_aim_override = _center + Vector2(140, 0)
	_player.call("try_cast_engine_slot", "e")
	await create_timer(0.32).timeout
	_player.call("try_cast_engine_slot", "q")
	await create_timer(0.56).timeout
	_player.call("try_cast_engine_slot", "q")
	await create_timer(0.26).timeout
	await _shoot("4_e_array_and_ignited_golden_dragon")

	# 5. R barrage + E->R golden thunder
	await create_timer(0.60).timeout
	_reset_stage()
	_spawn_targets(_center + Vector2(145, 0))
	_player.skill_aim_override = _center + Vector2(145, 0)
	_player.call("try_cast_engine_slot", "e")
	await create_timer(0.30).timeout
	_player.call("try_cast_engine_slot", "r")
	await create_timer(0.75).timeout
	await _shoot("5_r_sword_barrage")
	await create_timer(1.12).timeout
	await _shoot("6_r_god_thunder")

	SkillData.warrior_kit_override = ""
	SkillData.warrior_v2_tuning_override = ""
	print("CAPTURE_WARRIOR_SKILLS_V2 %s, %d failures" % [_out, _failures])
	_game.free()
	Saves.delete_save()
	Saves.delete_account_save()
	quit(1 if _failures > 0 else 0)

func _reset_stage() -> void:
	_clear_enemies()
	_player.skill_caster.reset_all()
	_player.skill_executor.reset()
	_player.call("teleport_to", _center)

func _clear_enemies() -> void:
	for e in (_world.get("enemy_container") as Node).get_children():
		e.free()

func _spawn_targets(at: Vector2) -> void:
	for offset: Vector2 in [Vector2(0, 0), Vector2(22, -26), Vector2(-18, 28)]:
		var m := (load("res://scripts/enemies/wild_enemy.gd") as GDScript).new() as CharacterBody2D
		m.setup_wild("smiling_monkey", 20, "normal", at + offset, _world)
		m.max_hp = 50000
		m.hp = 50000
		m.set("move_speed", 0.0)
		m.set("_atk_cd", 999.0)
		(_world.get("enemy_container") as Node).add_child(m)

func _shoot(shot: String) -> void:
	await RenderingServer.frame_post_draw
	if root.get_texture().get_image().save_png("%s/%s.png" % [_out, shot]) != OK:
		_failures += 1
		printerr("[FAIL] could not save %s.png" % shot)
