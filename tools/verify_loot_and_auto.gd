extends SceneTree

## PR-17 (LOOT-001, AUTO-001..004): 30-second per-drop ground expiry and player auto-battle,
## checked in a real game scene against fixed-stat dummies.

const JobSystem = preload("res://scripts/core/job_system.gd")
const Saves = preload("res://scripts/save_manager.gd")
var AutoBattle: GDScript
const EquipmentGenerator = preload("res://scripts/equipment/equipment_generator.gd")

const DUMMY_SRC := """extends CharacterBody2D
var hp: int = 1000000
var max_hp: int = 1000000
var events: Array = []
func _ready() -> void:
	add_to_group("enemies")
	collision_layer = 0
	collision_mask = 0
func get_combat_stats(_lv: int = -1) -> Dictionary:
	return {"level": 1, "defense": 0, "evasion": 0, "crit_resist": 0.0, "hp": hp}
func take_damage(amount: int, _kb: Vector2, is_crit: bool = false, attacker: Node = null) -> void:
	if hp <= 0:
		return
	events.append({"amount": amount, "crit": is_crit, "attacker": attacker})
	hp = maxi(0, hp - amount)
"""

var game: Node2D
var world: Node2D
var player: CharacterBody2D
var hud: CanvasLayer
var ab: Node
var dummy_script: GDScript
var _casts: Array[String] = []
var _checks := 0
var _failures := 0

func _initialize() -> void:
	_run.call_deferred()
	create_timer(300.0).timeout.connect(func():
		printerr("[FAIL] verify_loot_and_auto timed out")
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
	Saves.save_path = "user://verify_loot_auto_%d.json" % stamp
	Saves.account_path = "user://verify_loot_auto_account_%d.json" % stamp
	Saves.delete_save()
	Saves.delete_account_save()
	AutoBattle = load("res://scripts/combat/auto_battle_controller.gd")
	dummy_script = GDScript.new()
	dummy_script.source_code = DUMMY_SRC
	dummy_script.reload()

	_test_settings()
	await _open_game()
	await _test_loot_expiry()
	await _test_auto_idle()
	await _test_auto_combat()
	await _test_auto_potion()
	await _test_auto_pickup_and_filters()
	await _test_auto_stop_rules()
	_test_save_roundtrip()
	_test_hud()

	print("verify_loot_and_auto: %d checks, %d failures" % [_checks, _failures])
	_cleanup()
	quit(1 if _failures > 0 else 0)

func _open_game() -> void:
	game = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	root.add_child(game)
	world = game.get_node("World")
	player = game.get_node("Player")
	hud = game.get_node("HUD")
	await _frames(3)
	var rt: Variant = game.get("_respawn_timer")
	if rt is Timer:
		(rt as Timer).stop()
	game.call("switch_scene", "village_warrior")
	await _frames(3)
	ab = player.get("auto_battle")
	player.engine_skill_cast.connect(func(slot: String, sid: String): _casts.append("%s:%s" % [slot, sid]))

func _frames(n: int) -> void:
	for i in range(n):
		await physics_frame

func _wait(sec: float) -> void:
	await _frames(int(ceil(sec * float(Engine.physics_ticks_per_second))) + 1)

func _clear_field() -> void:
	for e in get_nodes_in_group("enemies"):
		e.free()
	for d in get_nodes_in_group("loot_drops"):
		d.free()
	_casts.clear()

func _setup(job: String = "warrior", tier: int = 4) -> void:
	ab.call("set_enabled", false)
	_clear_field()
	player.set("_is_dead", false)
	player.ui_modal_open = false
	player.transition_locked = false
	player.call("set_character", job)
	player.level = 100
	player.job_tier = tier
	player.unlocked_skill_ids = JobSystem.expected_unlocked_skills(job, tier)
	player.equipment_slots["weapon"] = null
	player.call("recalculate_stats")
	player.hp = player.max_hp
	player.set("_invuln_timer", 0.0)
	player.call("clear_mouse_move_target")
	for i in range(player.BACKPACK_START, player.TOTAL_SLOTS):
		player.slots[i] = {}
	player.call("_inventory_updated")
	ab.set("settings", AutoBattle.default_settings())
	player.call("teleport_to", world.call("get_spawn_world_pos"))
	await _frames(2)

func _dummy(offset: Vector2) -> Node2D:
	var d := CharacterBody2D.new()
	d.set_script(dummy_script)
	d.global_position = player.global_position + offset
	(world.get("enemy_container") as Node).add_child(d)
	return d

func _drop(item_id: String, offset: Vector2, inst: Dictionary = {}) -> Area2D:
	var d: Area2D = world.call("spawn_loot", item_id, 1, player.global_position + offset, 0.0, inst)
	d.set("_vel", Vector2.ZERO)
	return d

func _count_item(item_id: String) -> int:
	var n := 0
	for s: Dictionary in player.slots:
		if str(s.get("id", "")) == item_id:
			n += int(s.get("count", 1))
	return n

# -------------------------------------------------------------------------------------------

func _test_settings() -> void:
	var d: Dictionary = AutoBattle.default_settings()
	_check(not bool(d["enabled"]), "auto-battle defaults to off")
	_check(is_equal_approx(float(d["auto_potion_hp_threshold"]), 0.40), "potion threshold default 40%")
	_check(bool(d["auto_potion_enabled"]) and bool(d["auto_target_enabled"]) and bool(d["auto_pickup_enabled"]), "sub-features default on (main switch off)")
	var rf: Dictionary = d["rarity_filters"]
	_check(rf.size() == 7 and not rf.values().has(false), "7 rarity filters, all on")
	var m: Dictionary = AutoBattle.merge_settings(d, {"auto_potion_hp_threshold": 9.0, "rarity_filters": {"epic": false, "bogus": false}, "junk": 1, "skill_priority": ["q", "x"]})
	_check(is_equal_approx(float(m["auto_potion_hp_threshold"]), 1.0), "threshold clamped to <= 100%")
	_check(not bool((m["rarity_filters"] as Dictionary)["epic"]) and not (m["rarity_filters"] as Dictionary).has("bogus"), "unknown filter keys ignored")
	_check(not m.has("junk") and m["skill_priority"] == ["Q", "W", "E", "R"], "unknown keys dropped, priority sanitised")

# --- LOOT-001 ------------------------------------------------------------------------------

func _test_loot_expiry() -> void:
	await _setup()
	var far := Vector2(400, 0)
	var a := _drop("slime_gel", far)
	_check(a.is_in_group("loot_drops"), "drops join loot_drops group")
	_check(is_equal_approx(float(a.get("lifetime_sec")), float(root.get_node("GameConfig").call("get_value", "loot", "ground_expiry_sec", -1.0))) and is_equal_approx(float(a.get("lifetime_sec")), 30.0), "ground lifetime read from config (30 s)")
	a.call("advance_expiry", 10.0)
	var b := _drop("slime_gel", far + Vector2(0, 30))
	a.call("advance_expiry", 19.0)
	b.call("advance_expiry", 19.0)
	_check(bool(a.call("is_available")) and float(a.call("get_time_left")) > 0.9, "29 s old drop is still on the ground")
	var a_expired := [false]
	a.expired.connect(func(): a_expired[0] = true)
	a.call("advance_expiry", 1.0)
	_check(a_expired[0] and a.is_queued_for_deletion(), "drop A removed at its own 30 s")
	_check(bool(b.call("is_available")), "drop B (spawned 10 s later) still there when A expires")
	b.call("advance_expiry", 10.5)
	_check(bool(b.call("is_available")), "drop B at 29.5 s still available")
	b.call("advance_expiry", 0.5)
	_check(b.is_queued_for_deletion(), "drop B removed at its own 30 s")
	_check(not bool(b.call("try_collect", player)), "expired drop cannot be picked up")

	var before := _count_item("slime_gel")
	var c := _drop("slime_gel", far)
	c.call("advance_expiry", 29.9)
	_check(bool(c.call("try_collect", player)) and _count_item("slime_gel") == before + 1, "29.9 s drop can be picked up")
	var c_exp := [false]
	c.expired.connect(func(): c_exp[0] = true)
	_check(not bool(c.call("advance_expiry", 5.0)) and not c_exp[0], "collected drop never also expires")
	_check(not bool(c.call("try_collect", player)) and _count_item("slime_gel") == before + 1, "collected drop cannot be collected twice")

	var shard := _drop("core_shard", far)
	shard.call("advance_expiry", 300.0)
	_check(bool(shard.call("is_available")), "quest item (core_shard) is exempt from expiry")
	shard.free()

	# Live: the physics loop removes a drop on its own.
	var live := _drop("slime_gel", far)
	live.call("advance_expiry", 29.8)
	await _wait(0.4)
	_check(not is_instance_valid(live), "drop removed by its own physics tick after 30 s")

	# Bag full: drop stays, is not duplicated, still expires.
	for i in range(player.BACKPACK_START, player.TOTAL_SLOTS):
		player.slots[i] = {"id": "core_shard", "count": 99}
	for i in range(0, player.BACKPACK_START):
		if not bool(player.call("is_locked_slot", i)) and (player.slots[i] as Dictionary).is_empty():
			player.slots[i] = {"id": "core_shard", "count": 99}
	var full := _drop("slime_gel", Vector2(4, 0))
	await _wait(0.5)
	_check(is_instance_valid(full) and bool(full.call("is_available")), "drop stays on ground when bag is full")
	full.call("advance_expiry", 30.0)
	await _frames(2)
	_check(not is_instance_valid(full), "bag-full drop still expires")
	for i in range(0, player.TOTAL_SLOTS):
		if str((player.slots[i] as Dictionary).get("id", "")) == "core_shard":
			player.slots[i] = {}

# --- AUTO ----------------------------------------------------------------------------------

func _test_auto_idle() -> void:
	await _setup()
	ab.call("set_enabled", true)
	_check(bool(ab.get("enabled")) and (ab.get("anchor") as Vector2).distance_to(player.global_position) < 1.0, "enable records anchor at player")
	var p0 := player.global_position
	await _wait(1.0)
	_check(player.global_position.distance_to(p0) < 2.0, "no enemy in range: player does not move")
	var far := _dummy(Vector2(600, 0))
	await _wait(1.0)
	_check(player.global_position.distance_to(p0) < 2.0 and ab.call("get_current_target") == null, "enemy outside radius is ignored")
	_check((far.get("events") as Array).is_empty(), "far enemy not attacked")
	ab.call("set_enabled", false)

func _test_auto_combat() -> void:
	await _setup("warrior", 4)
	var d := _dummy(Vector2(150, 0))
	ab.call("set_enabled", true)
	await _wait(3.0)
	_check(ab.call("get_current_target") == d, "enemy inside radius becomes the target")
	_check(not (d.get("events") as Array).is_empty(), "auto-battle damages the target")
	_check(not _casts.is_empty(), "auto-battle casts job skills (%s)" % ", ".join(_casts))
	var used_cd := true
	for c in _casts:
		var sid := c.split(":")[1]
		if float(player.skill_caster.get_cooldown_remaining(sid)) <= 0.0 and float(player.skill_caster.get_cooldown_total(sid)) > 3.5:
			used_cd = false
	_check(used_cd, "cast skills are on cooldown afterwards (no bypass)")
	var counts := {}
	for c in _casts:
		counts[c] = int(counts.get(c, 0)) + 1
	var cd_ok := true
	for sid_key: String in counts.keys():
		var skill: Dictionary = preload("res://scripts/skills/skill_data.gd").get_skill(sid_key.split(":")[1])
		var cd := float(skill.get("cooldown_sec", 0.0))
		if cd >= 3.5 and int(counts[sid_key]) > (2 if sid_key.ends_with("SK-WAR-02") else 1): # 炎龍斬 has a second press
			cd_ok = false
	_check(cd_ok, "skills with >= 3.5 s cooldown cast at most once in 3 s")
	d.set("hp", 0)
	await _frames(3)
	_check(ab.call("get_current_target") == null, "dead target is dropped")
	# Target walking out of the leash is dropped.
	var e := _dummy(Vector2(120, 0))
	await _frames(4)
	e.global_position = (ab.get("anchor") as Vector2) + Vector2(800, 0)
	await _frames(3)
	_check(ab.call("get_current_target") != e, "target leaving the anchor area is dropped")
	ab.call("set_enabled", false)

	# Lancer R (hold channel) is released by auto-battle.
	await _setup("lancer", 4)
	var l := _dummy(Vector2(60, 0))
	ab.call("set_filter", "skill_slots", "Q", false)
	ab.call("set_filter", "skill_slots", "W", false)
	ab.call("set_filter", "skill_slots", "E", false)
	ab.call("set_enabled", true)
	await _wait(4.5)
	_check(_casts.has("r:SK-LAN-04"), "auto-battle uses lancer R channel")
	_check(str(player.skill_executor.get_channel_slot()) == "" or float(ab.get("_channel_time")) <= 3.1, "channel released within channel_max_sec")
	_check(not _casts.has("q:SK-LAN-01"), "disabled Q slot is not auto-cast")
	ab.call("set_enabled", false)
	await _frames(2)
	_check(str(player.skill_executor.get_channel_slot()) == "" or not bool(player.skill_hold_override), "turning off releases the channel hold")
	l.free()

func _test_auto_potion() -> void:
	await _setup()
	player.slots[player.BACKPACK_START] = {"id": "hp_potion", "count": 3}
	player.call("_inventory_updated")
	player.hp = int(player.max_hp * 0.3)
	var hp0: int = player.hp
	ab.call("set_enabled", true)
	await _wait(0.5)
	_check(_count_item("hp_potion") == 2, "low HP drinks exactly one potion")
	_check(player.hp > hp0, "potion healed")
	player.hp = 1
	await _wait(0.3)
	_check(_count_item("hp_potion") == 2, "potion interval respected (no second drink within 1 s)")
	await _wait(1.0)
	_check(_count_item("hp_potion") == 1, "drinks again after the interval")
	player.slots[player.BACKPACK_START] = {}
	player.call("_inventory_updated")
	player.hp = 5
	await _wait(1.5)
	_check(player.hp == 5, "no potion: no free heal")
	player.slots[player.BACKPACK_START] = {"id": "hp_potion", "count": 1}
	player.hp = int(player.max_hp * 0.9)
	await _wait(1.2)
	_check(_count_item("hp_potion") == 1, "HP above threshold: no drink")
	ab.call("set_setting", "auto_potion_enabled", false)
	player.hp = 5
	await _wait(1.2)
	_check(_count_item("hp_potion") == 1, "auto potion sub-switch off: no drink")
	ab.call("set_enabled", false)

func _test_auto_pickup_and_filters() -> void:
	await _setup()
	_check(AutoBattle.classify_drop("gold_coin", {}) == "gold", "gold classified")
	_check(AutoBattle.classify_drop("hp_potion", {}) == "potion", "potion classified")
	_check(AutoBattle.classify_drop("slime_gel", {}) == "other", "material classified as other")
	var epic := EquipmentGenerator.create_instance("weapon_warrior_greatsword", 10, "epic")
	if epic.is_empty():
		epic = EquipmentGenerator.generate_random_equipment(10)
		epic["rarity"] = "epic"
	_check(AutoBattle.classify_drop(str(epic.get("id", "")), epic) == "rarity:epic", "equipment classified by rarity")

	var gel := _drop("slime_gel", Vector2(140, 0))
	ab.call("set_enabled", true)
	var before := _count_item("slime_gel")
	await _wait(2.5)
	_check(not is_instance_valid(gel) and _count_item("slime_gel") == before + 1, "auto pickup walks to and collects a drop")

	ab.call("set_filter", "non_equipment_filters", "other", false)
	var gel2 := _drop("slime_gel", Vector2(140, 0))
	var p0 := player.global_position
	await _wait(1.5)
	_check(is_instance_valid(gel2) and player.global_position.distance_to(p0) < 2.0, "filtered drop is not walked to")
	_check(not bool(player.call("allows_loot_magnet", gel2)), "filtered drop is not pulled in by the magnet while auto is on")
	ab.call("set_filter", "rarity_filters", "epic", false)
	_check(not bool(ab.call("passes_filter", str(epic.get("id", "")), epic)), "epic filter off rejects epic gear")
	_check(bool(ab.call("passes_filter", str(epic.get("id", "")), _with_rarity(epic, "rare"))), "rare gear still passes")
	ab.call("set_enabled", false)
	_check(bool(player.call("allows_loot_magnet", gel2)), "with auto-battle off the magnet ignores filters")
	gel2.free()

	# Bag full: the drop is skipped (no endless walking).
	ab.set("settings", AutoBattle.default_settings())
	for i in range(player.BACKPACK_START, player.TOTAL_SLOTS):
		player.slots[i] = {"id": "core_shard", "count": 99}
	for i in range(0, player.BACKPACK_START):
		if not bool(player.call("is_locked_slot", i)) and (player.slots[i] as Dictionary).is_empty():
			player.slots[i] = {"id": "core_shard", "count": 99}
	var stuck := _drop("slime_gel", Vector2(60, 0))
	ab.call("set_enabled", true)
	await _wait(5.0)
	_check(is_instance_valid(stuck) and ab.call("get_pickup_target") == null, "bag full: drop is given up after pickup_give_up_sec")
	ab.call("set_enabled", false)
	for i in range(0, player.TOTAL_SLOTS):
		if str((player.slots[i] as Dictionary).get("id", "")) == "core_shard":
			player.slots[i] = {}
	stuck.free()

func _with_rarity(inst: Dictionary, r: String) -> Dictionary:
	var c := inst.duplicate(true)
	c["rarity"] = r
	return c

func _test_auto_stop_rules() -> void:
	await _setup()
	ab.call("set_enabled", true)
	ab.call("notify_manual_input")
	_check(bool(ab.call("is_paused_by_manual")), "manual input pauses auto-battle")
	player.call("command_move_to", player.global_position + Vector2(80, 0))
	await _wait(2.6)
	_check(not bool(ab.call("is_paused_by_manual")) and (ab.get("anchor") as Vector2).distance_to(player.global_position) < 4.0, "after the pause the anchor moves to where the player stopped")
	player.call("on_scene_changing")
	_check(not bool(ab.get("enabled")), "scene change turns auto-battle off")
	ab.call("set_enabled", true)
	player.set("_is_dead", true)
	await _frames(2)
	_check(not bool(ab.get("enabled")), "death turns auto-battle off")
	player.set("_is_dead", false)
	ab.call("set_enabled", true)
	player.ui_modal_open = true
	var d := _dummy(Vector2(100, 0))
	await _wait(0.6)
	_check((d.get("events") as Array).is_empty(), "no auto attacks while a modal UI is open")
	player.ui_modal_open = false
	ab.call("set_enabled", false)

func _test_save_roundtrip() -> void:
	ab.call("set_setting", "auto_potion_hp_threshold", 0.55)
	ab.call("set_filter", "rarity_filters", "common", false)
	ab.call("set_enabled", true)
	var saved: Dictionary = player.call("export_account_character", {"name": "t", "job_id": "warrior"})
	var abs: Dictionary = saved.get("auto_battle", {})
	_check(not bool(abs.get("enabled", true)) and int(abs.get("settings_version", 0)) == 2, "save stores settings with enabled=false")
	ab.call("load_from_save", abs)
	_check(is_equal_approx(float(ab.call("get_setting", "auto_potion_hp_threshold")), 0.55) and not bool((ab.get("settings")["rarity_filters"] as Dictionary)["common"]), "settings survive save/load")
	_check(not bool(ab.get("enabled")), "auto-battle is off after loading")
	ab.call("load_from_save", {"enabled": true, "auto_potion_enabled": false, "auto_target_enabled": false})
	_check(bool(ab.call("get_setting", "auto_target_enabled")) and not bool(ab.get("enabled")), "pre-AUTO placeholder save falls back to defaults")

func _test_hud() -> void:
	var btn: Button = hud.get("_auto_btn")
	var panel: Control = hud.get("_auto_panel")
	_check(btn != null and panel != null, "HUD has auto-battle button and settings panel")
	ab.call("set_enabled", false)
	btn.pressed.emit()
	_check(bool(ab.get("enabled")) and btn.text.contains("開"), "HUD button turns auto-battle on")
	btn.pressed.emit()
	_check(not bool(ab.get("enabled")) and btn.text.contains("關"), "HUD button turns auto-battle off")
	(hud.get("_auto_cfg_btn") as Button).pressed.emit()
	_check(panel.visible, "settings button opens the panel")
	panel.call("refresh")
	panel.hide()
