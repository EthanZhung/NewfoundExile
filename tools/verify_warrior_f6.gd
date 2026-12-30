extends "res://tools/play_warrior.gd"

const EXPECTED := ["smiling_monkey", "fierce_monkey", "wild_spellbook", "angry_sprite",
	"apprentice_skeleton", "masked_assassin", "rogue_robot"]

var _failures := 0

func _check(ok: bool, message: String) -> void:
	if not ok:
		_failures += 1
		printerr("[FAIL] ", message)

func _check_roster() -> void:
	var ids: Array[String] = []
	for enemy in get_nodes_in_group("warrior_f6"):
		ids.append(str(enemy.get("monster_id")))
	_check(ids.size() == EXPECTED.size() and EXPECTED.all(func(id: String) -> bool: return ids.has(id)),
		"F6 must spawn each species once: %s" % str(ids))

func _run() -> void:
	preload("res://scripts/skills/skill_data.gd").warrior_kit_override = "legacy" # covers the old kit; the shipped one has verify_warrior_skills_v2.gd
	create_timer(40.0).timeout.connect(func() -> void: quit(1))
	await super._run()
	var natives := get_nodes_in_group("enemies")
	_check(not natives.is_empty(), "expected native monsters on the test map")
	_spawn_ring()
	_check_roster()
	var old := get_nodes_in_group("warrior_f6")
	for enemy in old:
		var hp := int(enemy.get("hp"))
		enemy.call("take_damage", 1, Vector2.ZERO, false, _player)
		_check(int(enemy.get("hp")) < hp, "%s can take damage" % enemy.name)
	_spawn_ring()
	await process_frame
	await process_frame
	_check_roster()
	_check(old.all(func(e: Variant) -> bool: return not is_instance_valid(e)), "F6 removes its previous wave")
	_check(natives.all(func(e: Variant) -> bool: return is_instance_valid(e) and e.is_inside_tree()),
		"F6 preserves the original monsters")

	var wave := get_nodes_in_group("warrior_f6")
	for enemy in wave:
		enemy.set_physics_process(false)
		enemy.get("_base_combat_stats")["evasion"] = 0
	_player.set_physics_process(false)
	_check(_player.try_use_skill_slot("w"), "W starts")
	for i in range(60):
		_player._physics_process(1.0 / 60.0)
	_check(wave.any(func(e: Node) -> bool: return int(e.get("hp")) < int(e.get("max_hp"))),
		"W damages the summoned wave")
	_check(_player.try_use_skill_slot("w"), "second W requests stop")
	for i in range(18):
		_player._physics_process(1.0 / 60.0)
	_check(not _player.skill_executor.is_spinning() and _player.skill_caster.get_cooldown_remaining("SK-WAR-01") > 0.0,
		"W stops early and enters cooldown")
	print("VERIFY_WARRIOR_F6 ", wave.size(), " monsters, ", _failures, " failures")
	quit(0 if _failures == 0 else 1)
