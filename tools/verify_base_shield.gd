extends SceneTree

## SHIELD-001 / DEC-371: base shield of the player and the AI adventurers.
## Counting (one layer per real hit, whatever the damage), MISS / invincibility / short post-hit
## invulnerability / damage-over-time take no layer, the 3rd hit breaks it with a shockwave
## (120 px radius, monsters pushed 160 px, no damage; elites too; bosses only interrupted; in the sky
## cities only on the same island),
## refill 10 s after breaking, on death, on map change and on load (never saved), HUD display,
## effect files (art order A-SHIELD-01..03) and config.

const Saves = preload("res://scripts/save_manager.gd")
const Registry = preload("res://scripts/world_registry.gd")
const BaseShield = preload("res://scripts/combat/base_shield.gd")
const ShieldVfx = preload("res://scripts/combat/base_shield_vfx.gd")
const WILD_SCENE := "wild_red_rock_1"
var WildSpawner: GDScript

## Layers in combat_config.json (DEC-388; 5 before that).
const FULL := 3
const HIT := {"hit_roll": 0.0, "crit_roll": 1.0}
const MISS := {"hit_roll": 0.999999, "crit_roll": 1.0}

var game: Node2D
var world: Node2D
var player: CharacterBody2D
var hud: Node
var _checks := 0
var _failures := 0

func _initialize() -> void:
	var prefix := "user://verify_base_shield_%d_%d_" % [OS.get_process_id(), Time.get_ticks_usec()]
	Saves.save_path = prefix + "savegame.json"
	Saves.account_path = prefix + "account_save_v3.json"
	_run.call_deferred()
	create_timer(120.0).timeout.connect(func():
		_check(false, "Base shield verification timed out")
		_finish()
	)

func _check(ok: bool, context: String) -> void:
	_checks += 1
	if not ok:
		_failures += 1
		printerr("[FAIL] %s" % context)

func _finish() -> void:
	if is_instance_valid(game):
		game.free()
	Saves.delete_save()
	Saves.delete_account_save()
	print("VERIFY_BASE_SHIELD %d checks, %d failures" % [_checks, _failures])
	quit(0 if _failures == 0 else 1)

func _cfg() -> Node:
	return root.get_node("GameConfig")

func _run() -> void:
	Saves.delete_save()
	Saves.delete_account_save()
	WildSpawner = load("res://scripts/enemies/wild_spawner.gd")
	game = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	root.add_child(game)
	world = game.get_node("World")
	player = game.get_node("Player")
	hud = game.get_node_or_null("HUD")
	await process_frame
	await physics_frame
	await _open_scene(WILD_SCENE)

	_check_config()
	_check_counting_unit()
	_check_player_filters()
	_check_switches()
	_check_vfx_layers()
	await _check_hud()
	await _check_shockwave_push()
	await _check_boss_interrupt()
	await _check_refill_timer()
	_check_refill_on_death()
	_check_refill_on_scene_change()
	_check_refill_on_load()
	await _check_bot()
	await _check_sky_islands()
	_finish()

# --- helpers -------------------------------------------------------------------------------------

## Opens a map without its own monsters and without anything that refills it.
func _open_scene(id: String) -> void:
	game.switch_scene(id)
	_check(world.current_scene == id, "Opened %s" % id)
	game._hunt_timer.stop()
	game._respawn_timer.stop()
	if id != Registry.SCENE_SKY_CITY:
		_clear_monsters()
	await physics_frame

func _shield() -> RefCounted:
	return player.base_shield

func _reset_player() -> void:
	player._invuln_timer = 0.0
	player.skill_invincible_timer = 0.0
	if player.is_dead():
		player._respawn_at_core()
	player._invuln_timer = 0.0
	player.hp = player.max_hp
	_shield().refill(false)
	var o: Node2D = _shield().overlay()
	if is_instance_valid(o):
		o._process(1.0) # let any refill clip that hides the ring finish

## One enemy strike that is a real hit, through the normal enemy → player path.
func _hit_player(rolls: Dictionary = HIT) -> Dictionary:
	player._invuln_timer = 0.0
	var attacker := {"level": player.level, "attack": 40, "hit": 999999, "crit_rate": 0.0, "crit_damage": 0.0}
	return player.take_combat_hit(attacker, 1.0, Vector2(300, 0), null, rolls)

func _break_player_shield() -> void:
	for i in _shield().max_layers:
		_hit_player()
	player._invuln_timer = 0.0

func _clear_monsters() -> void:
	for c: Node in world.enemy_container.get_children() + world.boss_container.get_children():
		c.get_parent().remove_child(c)
		c.free()

func _monster(offset: Vector2) -> CharacterBody2D:
	var e: CharacterBody2D = WildSpawner.spawn_monster(world, "smiling_monkey", 1, "normal", player.global_position + offset)
	e.move_speed = 0.0
	e.collision_mask = 0 # measure the push itself, not walls in the town
	e._atk_cd = 999.0
	return e

# --- checks --------------------------------------------------------------------------------------

func _check_config() -> void:
	var sh: Dictionary = _cfg().get_section("combat").get("shield", {})
	_check(int(sh.get("max_layers", 0)) == FULL, "combat_config.json shield.max_layers = 3")
	_check(is_equal_approx(float(sh.get("shockwave_radius_px", 0)), 120.0), "shield.shockwave_radius_px = 120")
	_check(is_equal_approx(float(sh.get("shockwave_push_px", 0)), 160.0), "shield.shockwave_push_px = 160")
	_check(is_equal_approx(float(sh.get("regen_after_break_sec", 0)), 10.0), "shield.regen_after_break_sec = 10")
	_check(not _cfg().is_using_fallback("combat"), "combat config with the shield block passes validation")
	_check(_cfg()._validate_shield({"max_layers": 0}).size() > 0, "max_layers 0 is rejected")
	_check(_cfg()._validate_shield({"shockwave_push_px": -1}).size() > 0, "negative push is rejected")
	_check(_cfg()._validate_shield(null).is_empty(), "a missing shield block is allowed (defaults)")
	var custom: RefCounted = BaseShield.new({"max_layers": 7, "regen_after_break_sec": 2.0})
	_check(custom.max_layers == 7 and custom.layers == 7, "Layer count comes from config")

func _check_counting_unit() -> void:
	var s: RefCounted = BaseShield.new()
	for i in FULL - 1:
		var r: Dictionary = s.absorb_hit()
		_check(bool(r.absorbed) and not bool(r.broke) and s.layers == FULL - 1 - i, "Hit %d takes one layer (%d left)" % [i + 1, FULL - 1 - i])
	var last: Dictionary = s.absorb_hit()
	_check(bool(last.absorbed) and bool(last.broke) and s.layers == 0, "3rd hit is absorbed and breaks the shield")
	_check(is_equal_approx(s.regen_left, 10.0), "Refill clock starts at 10 s")
	_check(not bool(s.absorb_hit().absorbed), "4th hit is not absorbed while broken")

func _check_player_filters() -> void:
	_shield().max_layers = 5 # mechanics need more hits than the 3 layers of the config
	_reset_player()
	var hp0: int = player.hp
	var big: Dictionary = _hit_player()
	_check(bool(big.get("shield_absorbed", false)) and player.hp == hp0 and _shield().layers == 4,
		"A real hit takes one layer and no HP")
	_check(player._invuln_timer > 0.0, "A blocked hit starts the short post-hit invulnerability")
	var during: Dictionary = player.take_combat_hit({"level": 1, "attack": 40, "hit": 999999}, 1.0, Vector2.ZERO, null, HIT)
	_check(bool(during.get("ignored", false)) and _shield().layers == 4, "Hit during the short invulnerability takes no layer")
	player._invuln_timer = 0.0
	player.take_damage(9999, Vector2.ZERO, null)
	_check(player.hp == hp0 and _shield().layers == 3, "take_damage() path also takes one layer regardless of damage")
	var miss: Dictionary = _hit_player(MISS)
	_check(not bool(miss.get("hit", true)) and _shield().layers == 3, "MISS takes no layer")
	player._invuln_timer = 0.0
	player.grant_skill_invincible(2.0)
	_hit_player()
	_check(_shield().layers == 3 and player.hp == hp0, "Hit blocked by invincibility takes no layer")
	player.take_damage(50, Vector2.ZERO, null)
	_check(_shield().layers == 3, "take_damage() blocked by invincibility takes no layer")
	player.skill_invincible_timer = 0.0
	player._invuln_timer = 0.0
	player.skill_executor._combo["kind"] = "E" # ninja E/R combo guard
	_hit_player()
	_check(_shield().layers == 3 and player.hp == hp0, "Hit during a guarded ninja combo takes no layer")
	player.skill_executor._combo.erase("kind")
	player._invuln_timer = 0.0
	player.take_damage(7, Vector2(300, 0), null, true)
	_check(_shield().layers == 3 and player.hp < hp0, "Damage-over-time tick takes HP and no layer")
	_check(player._invuln_timer <= 0.0 and player._knock_vel == Vector2.ZERO, "Damage-over-time tick gives no invulnerability and no knockback")
	_hit_player()
	var invuln: float = player._invuln_timer
	var hp_dot: int = player.hp
	player.take_damage(7, Vector2.ZERO, null, true)
	_check(invuln > 0.0 and player.hp < hp_dot and player._invuln_timer == invuln and _shield().layers == 2,
		"Damage-over-time still takes HP during the invulnerability of a blocked hit")
	player.grant_skill_invincible(1.0)
	hp_dot = player.hp
	player.take_damage(7, Vector2.ZERO, null, true)
	_check(player.hp == hp_dot, "Skill invincibility blocks damage over time")
	_reset_player()
	_break_player_shield()
	var hp1: int = player.hp
	_hit_player()
	_check(player.hp < hp1, "With the shield broken a hit takes HP again")
	_shield().max_layers = FULL
	_reset_player()

## DEC-371: defaults, partial regen with config-driven timing, and
## every behaviour switchable from the `shield` config.
func _check_switches() -> void:
	var sh: Dictionary = _cfg().get_section("combat").get("shield", {})
	var delay := float(sh.get("partial_regen_delay_sec", -1.0))
	var step := float(sh.get("partial_regen_interval_sec", -1.0))
	_check(sh.get("absorbed_hit_grants_invuln") == true and sh.get("absorbed_hit_knockback") == false
		and sh.get("absorbed_hit_hurt_flash") == false and sh.get("partial_regen") == true and delay >= 0.0 and step > 0.0,
		"DEC-371 config: invuln on, no knockback, no red flash, partial regen on (delay %.1f s, every %.1f s)" % [delay, step])
	_check(_cfg()._validate_shield({"partial_regen": "yes"}).size() > 0, "Non-boolean switch is rejected")
	_check(_cfg()._validate_shield({"partial_regen_interval_sec": -2}).size() > 0, "Negative partial regen interval is rejected")
	_check(_cfg()._validate_shield({"partial_regen_delay_sec": -1}).size() > 0, "Negative partial regen delay is rejected")
	_check(sh.get("dot_takes_layer") == false and sh.get("shockwave_push_elite") == true and sh.get("shockwave_push_boss") == false,
		"DEC-371 config: damage over time passes the shield, elites pushed, bosses not")
	for key: String in ["dot_takes_layer", "shockwave_push_elite", "shockwave_push_boss"]:
		_check(_cfg()._validate_shield({key: 1}).size() > 0, "Non-boolean %s is rejected" % key)
	# Defaults on the player.
	_shield().max_layers = 5 # mechanics need more hits than the 3 layers of the config
	_reset_player()
	player._knock_vel = Vector2.ZERO
	player._hurt_flash_timer = 0.0
	_hit_player()
	_check(player._invuln_timer > 0.7 and player._knock_vel == Vector2.ZERO and player._hurt_flash_timer <= 0.0,
		"Default: blocked hit starts the short invulnerability, no knockback, no red flash")
	# Partial regen, expectations from config: first layer `delay` after the last blocked hit,
	# then one every `step`; a new blocked hit restarts the delay; stops at full.
	_check(_shield().is_partial_regenerating() and is_equal_approx(_shield().partial_left, delay),
		"Partial regen clock starts at the configured delay after a blocked hit")
	_hit_player()
	_hit_player() # 2 layers left
	_shield().tick(delay - 0.05)
	_check(_shield().layers == 2, "Partial regen: no layer before the delay")
	_shield().tick(0.1)
	_check(_shield().layers == 3, "Partial regen: first layer back after the delay")
	_check(is_equal_approx(_shield().partial_total, step), "Partial regen: then counts the interval")
	_shield().tick(step - 0.1)
	_check(_shield().layers == 3, "Partial regen: no second layer before the interval")
	_shield().tick(0.15)
	_check(_shield().layers == 4, "Partial regen: second layer after one interval")
	_hit_player() # 3 left, clock restarts at the delay
	_shield().tick(step + 0.05)
	_check(_shield().layers == 3 and step + 0.05 < delay, "Partial regen: a new hit restarts the delay (not the interval)")
	_shield().tick(delay - step - 0.05 + 0.01)
	_check(_shield().layers == 4, "Partial regen: delay counted from the last hit")
	_shield().tick(step + 0.01)
	_check(_shield().layers == 5, "Partial regen: layer by layer up to full")
	_shield().tick(60.0)
	_check(_shield().layers == 5 and not _shield().is_partial_regenerating(), "Partial regen stops at full")
	_hit_player()
	_shield().tick(delay + 3.0 * step + 0.01)
	_check(_shield().layers == 5, "A long tick carries over: delay + n intervals give n + 1 layers (capped at full)")
	_break_player_shield()
	_shield().tick(_shield().regen_total() - 0.5) # longer than the 8 s delay, short of the full refill
	_check(_shield().layers == 0 and _shield().regen_left > 0.0, "A broken shield does not regain layers one by one")
	_reset_player()
	# Every switch flipped (timings come from the edited config, no code change).
	var original: Dictionary = _shield()._cfg
	var flipped := original.duplicate(true)
	flipped["absorbed_hit_grants_invuln"] = false
	flipped["absorbed_hit_knockback"] = true
	flipped["absorbed_hit_hurt_flash"] = true
	flipped["partial_regen"] = false
	flipped["dot_takes_layer"] = true
	_shield()._cfg = flipped
	_reset_player()
	player.take_damage(7, Vector2.ZERO, null, true)
	_check(_shield().layers == 4 and player.hp == player.max_hp, "Switch: damage over time takes a layer instead of HP")
	_reset_player()
	player._knock_vel = Vector2.ZERO
	player._hurt_flash_timer = 0.0
	_hit_player()
	_check(player._invuln_timer <= 0.0, "Switch: no short invulnerability after a blocked hit")
	_check(player._knock_vel == Vector2(300, 0), "Switch: blocked hit knocks back")
	_check(player._hurt_flash_timer > 0.0, "Switch: blocked hit flashes red")
	_check(_shield().layers == 4 and player.hp == player.max_hp, "Switch: the hit is still blocked")
	player.take_combat_hit({"level": 1, "attack": 40, "hit": 999999}, 1.0, Vector2.ZERO, null, HIT) # no invuln reset
	_check(_shield().layers == 3, "Switch: without the invulnerability the next hit at once takes a layer")
	_shield().tick(60.0)
	_check(_shield().layers == 3, "Switch: partial regen off keeps the remaining layers")
	flipped["partial_regen"] = true
	flipped["partial_regen_delay_sec"] = 1.0
	flipped["partial_regen_interval_sec"] = 4.0
	_hit_player()
	_shield().tick(0.95)
	_check(_shield().layers == 2, "Edited timing: no layer before the 1 s delay")
	_shield().tick(0.1)
	_check(_shield().layers == 3, "Edited timing: layer after the 1 s delay")
	_shield().tick(3.9)
	_check(_shield().layers == 3, "Edited timing: no layer before the 4 s interval")
	_shield().tick(0.2)
	_check(_shield().layers == 4, "Edited timing: layer after the 4 s interval")
	_shield()._cfg = original
	player._knock_vel = Vector2.ZERO
	player._hurt_flash_timer = 0.0
	_shield().max_layers = FULL
	_reset_player()

func _check_vfx_layers() -> void:
	_reset_player()
	var o: Node2D = _shield().overlay()
	_check(is_instance_valid(o) and o.get_parent() == player, "Layer indicator is a child of the player")
	if not is_instance_valid(o):
		return
	_check(not o.is_placeholder(), "shield_layers_3.png is loaded (not the placeholder)")
	_check(o.frames == FULL and o.frame_size == Vector2(96, 96) and o.anchor == Vector2(48, 48) and o.position == Vector2(0, -25),
		"Layer indicator: 3 × 96×96, anchor (48,48), offset (0,-25)")
	if o.texture != null:
		_check(o.texture.get_width() == 288 and o.texture.get_height() == 96, "shield_layers_3.png is 288×96")
	_check(o.z_index == 5 and o.scale == Vector2.ONE, "Layer indicator draws at 1x, z 5")
	_check(o.current_frame() == 2 and o.is_drawn(), "3 layers shows frame 2")
	_hit_player()
	_check(o.current_frame() == 1, "2 layers shows frame 1")
	_hit_player()
	_check(o.current_frame() == 0, "1 layer shows frame 0")
	_hit_player()
	_check(not o.is_drawn(), "0 layers hides the indicator")
	var brk: Array = world.props_container.get_children().filter(func(n: Node) -> bool: return n.name.begins_with("BaseShield_break"))
	_check(brk.size() >= 1, "Breaking spawns the break effect in the world")
	if brk.size() >= 1:
		var b: Node2D = brk[brk.size() - 1]
		_check(not b.is_placeholder() and b.frames == 8 and b.frame_size == Vector2(256, 256) and b.anchor == Vector2(128, 128),
			"Break effect: shield_break.png, 8 × 256×256, anchor (128,128)")
		_check(is_equal_approx(b.scale_mul, 1.0), "Break effect at 1x for radius 120")
		var at: Vector2 = b.global_position
		_check(at.distance_to(player.global_position) < 0.01, "Break effect is centred where the shield broke")
		player.teleport_to(player.global_position + Vector2(40, 0))
		_check(b.global_position == at, "Break effect stays in place when the character moves")
		player.teleport_to(player.global_position - Vector2(40, 0))
	_shield().regen_left = 0.001
	_shield().tick(0.01)
	var rf: Array = player.get_children().filter(func(n: Node) -> bool: return n.name.begins_with("BaseShield_refill"))
	_check(rf.size() >= 1, "Timed refill plays the refill effect on the player")
	if rf.size() >= 1:
		var r: Node2D = rf[rf.size() - 1]
		_check(not r.is_placeholder() and r.frames == 8 and r.frame_size == Vector2(160, 160) and r.anchor == Vector2(80, 80) and r.position == Vector2(0, -25),
			"Refill effect: shield_refill_3.png, 8 × 160×160, anchor (80,80), offset (0,-25)")
	_check(o.layer_count == FULL and not o.is_drawn(), "Layer ring is hidden while the refill effect plays (no double ring)")
	o._process(1.0)
	_check(o.is_drawn() and o.current_frame() == 2, "Layer ring returns at 3 layers after the refill effect")
	_reset_player()

func _check_hud() -> void:
	if hud == null:
		_check(false, "HUD found")
		return
	_reset_player()
	await process_frame
	await process_frame
	var panel_width: float = hud._goal_lbl.size.x
	_check(hud._shield_pips.size() == FULL and hud.get_shield_text() == "護盾 3/3", "HUD shows 3 shield pips and 護盾 3/3")
	_hit_player()
	_check(hud.get_shield_text().begins_with("護盾 2/3") and hud._shield_pips[2].color != hud._shield_pips[0].color, "HUD follows a lost layer")
	var delay := float(_shield().partial_delay())
	hud._process(0.0)
	_check(hud.get_shield_text() == "護盾 2/3 · 回層 %.1f 秒" % delay, "HUD shows the time to the next layer (%s)" % hud.get_shield_text())
	await process_frame
	await process_frame
	_check(hud._goal_lbl.size.x == panel_width, "The countdown text does not widen the HUD panel (%.0f -> %.0f px)" % [panel_width, hud._goal_lbl.size.x])
	_shield().partial_left = delay
	_shield().tick(1.0)
	hud._process(0.0)
	_check(hud.get_shield_text() == "護盾 2/3 · 回層 %.1f 秒" % (delay - 1.0), "HUD layer countdown runs down (%s)" % hud.get_shield_text())
	_shield().tick(delay)
	hud._process(0.0)
	_check(hud.get_shield_text().begins_with("護盾 3/3"), "HUD shows the layer that came back (%s)" % hud.get_shield_text())
	_reset_player()
	_break_player_shield()
	hud._process(0.0)
	_check(hud.get_shield_text().begins_with("護盾補回 10.0"), "HUD shows the refill countdown after breaking (%s)" % hud.get_shield_text())
	_shield().tick(3.0)
	hud._process(0.0)
	_check(hud.get_shield_text().begins_with("護盾補回 7.0"), "HUD countdown runs down (%s)" % hud.get_shield_text())
	_reset_player()
	_check(hud.get_shield_text() == "護盾 3/3", "HUD back to full after refill")

func _check_shockwave_push() -> void:
	_clear_monsters()
	_reset_player()
	var origin: Vector2 = player.global_position
	var near: CharacterBody2D = _monster(Vector2(60, 0))
	var edge: CharacterBody2D = _monster(Vector2(0, -118))
	var far: CharacterBody2D = _monster(Vector2(-150, 0))
	await physics_frame
	var near0: Vector2 = near.global_position
	var edge0: Vector2 = edge.global_position
	var far0: Vector2 = far.global_position
	var hp_near: int = near.hp
	_break_player_shield()
	_check(near.hp == hp_near, "Shockwave deals no damage")
	_check(near._knock_vel.x > 0.0 and absf(near._knock_vel.y) < 0.01, "Monster is pushed away from the player")
	_check(edge._knock_vel.y < 0.0, "Monster at 118 px (inside 120) is pushed")
	_check(far._knock_vel == Vector2.ZERO, "Monster at 150 px (outside 120) is not pushed")
	# Move the player away so the monsters have nobody to chase; measure only the push.
	player.teleport_to(origin + Vector2(3000, 3000))
	for i in 120:
		await physics_frame
	var d_near: float = near.global_position.distance_to(near0)
	var d_edge: float = edge.global_position.distance_to(edge0)
	print("SHIELD_PUSH near=%.2f px edge=%.2f px far=%.2f px" % [d_near, d_edge, far.global_position.distance_to(far0)])
	_check(absf(d_near - 160.0) <= 4.0, "Pushed monster travels 160 px (%.1f)" % d_near)
	_check(absf(d_edge - 160.0) <= 4.0, "Monster at the edge travels 160 px (%.1f)" % d_edge)
	_check(far.global_position.distance_to(far0) < 1.0, "Monster outside the radius does not move")
	player.teleport_to(origin)
	_clear_monsters()
	_reset_player()
	# Monsters that keep chasing the player still travel the whole push.
	var chaser: CharacterBody2D = _monster(Vector2(60, 0))
	chaser.move_speed = 90.0
	var slime := CharacterBody2D.new()
	slime.set_script(load("res://scripts/slime.gd"))
	slime.setup("green", player.global_position + Vector2(-60, 0), world)
	world.enemy_container.add_child(slime)
	slime.collision_mask = 0
	slime._atk_cd = 999.0
	await physics_frame
	var starts := [chaser.global_position, slime.global_position]
	_break_player_shield()
	var most := [0.0, 0.0]
	for i in 60:
		await physics_frame
		most[0] = maxf(most[0], chaser.global_position.distance_to(starts[0]))
		# After the push a slime without a target wanders off in a random direction; leave that out.
		if slime._carried_by_shockwave():
			most[1] = maxf(most[1], slime.global_position.distance_to(starts[1]))
	print("SHIELD_PUSH chasing monster=%.2f px slime=%.2f px" % most)
	_check(absf(most[0] - 160.0) <= 6.0, "A chasing monster is pushed 160 px (%.1f)" % most[0])
	_check(absf(most[1] - 160.0) <= 6.0, "A chasing slime is pushed 160 px (%.1f)" % most[1])
	_check(chaser.global_position.distance_to(starts[0]) < most[0] - 5.0, "The monster walks back after the push")
	_clear_monsters()
	_reset_player()

func _check_boss_interrupt() -> void:
	_clear_monsters()
	_reset_player()
	var boss: CharacterBody2D = WildSpawner.spawn_boss(world, "boss_corrupted_bear", 1, player.global_position + Vector2(70, 0))
	boss.move_speed = 0.0
	boss.collision_mask = 0
	await physics_frame
	boss._charge_left = 1.0
	boss._charge_total = 1.0
	_check(boss.is_casting(), "Boss is casting before the shockwave")
	var b0: Vector2 = boss.global_position
	var bhp: int = boss.hp
	_break_player_shield()
	_check(not boss.is_casting(), "Shockwave interrupts the boss's cast")
	_check(boss._knock_vel == Vector2.ZERO and boss.hp == bhp, "Boss is not pushed and takes no damage")
	var king: CharacterBody2D = CharacterBody2D.new()
	king.set_script(load("res://scripts/slime_king.gd"))
	king.setup("dungeon_king", player.global_position + Vector2(-70, 0), world)
	world.boss_container.add_child(king)
	await physics_frame
	_reset_player()
	king._telegraph_timer = 0.5
	king._knock_vel = Vector2.ZERO
	_break_player_shield()
	_check(king._telegraph_timer == 0.0 and king._charge_timer == 0.0, "Shockwave interrupts the slime king's charge")
	_check(king._knock_vel == Vector2.ZERO, "Slime king is not pushed")
	_check(boss.global_position.distance_to(b0) < 1.0, "Boss stays in place")
	_clear_monsters()
	_reset_player()
	var mage: CharacterBody2D = WildSpawner.spawn_boss(world, "boss_skeleton_mage", 1, player.global_position + Vector2(70, 0))
	mage.move_speed = 0.0
	mage.collision_mask = 0
	await physics_frame
	mage._target = player
	mage._start_beam()
	var m0: Vector2 = mage.global_position
	_check(mage.is_casting(), "Skeleton mage is charging its beam")
	_break_player_shield()
	_check(not mage.is_casting() and mage._knock_vel == Vector2.ZERO and mage.global_position == m0, "Shockwave interrupts the skeleton mage without pushing it")
	var original: Dictionary = _shield()._cfg
	var flipped := original.duplicate(true)
	flipped["shockwave_push_boss"] = true
	_shield()._cfg = flipped
	_reset_player()
	_break_player_shield()
	_check(mage._knock_vel.x > 0.0, "Switch: bosses can be pushed")
	_shield()._cfg = original
	_clear_monsters()
	_reset_player()

func _check_refill_timer() -> void:
	_reset_player()
	_break_player_shield()
	_check(_shield().is_broken(), "Shield broken")
	_shield().tick(9.9)
	_check(_shield().layers == 0, "Still broken after 9.9 s")
	_shield().tick(0.11)
	_check(_shield().layers == FULL and _shield().regen_left == 0.0, "Full again 10 s after breaking")
	# Real physics ticks drive the same clock.
	_break_player_shield()
	_shield().regen_left = 0.05
	for i in 6:
		await physics_frame
	_check(_shield().layers == FULL, "Player physics ticks refill the shield")
	# Real physics ticks also drive the layer-by-layer regen.
	_reset_player()
	_hit_player()
	_shield().partial_left = 0.05
	for i in 6:
		await physics_frame
	_check(_shield().layers == FULL, "Player physics ticks give a layer back while not broken")
	_reset_player()

func _check_refill_on_death() -> void:
	_reset_player()
	_break_player_shield()
	player._invuln_timer = 0.0
	player.take_damage(99999999, Vector2.ZERO, null)
	_check(player.is_dead(), "Player died")
	_check(_shield().layers == FULL, "Death refills the shield")
	_check(not _shield().overlay().is_drawn(), "Indicator hidden while dead")
	player._respawn_at_core()
	_check(_shield().layers == FULL and _shield().overlay().is_drawn(), "Respawn with a full, visible shield")
	_reset_player()

func _check_refill_on_scene_change() -> void:
	_reset_player()
	_break_player_shield()
	game.switch_scene(Registry.SCENE_HUB)
	_check(world.current_scene == Registry.SCENE_HUB and _shield().layers == FULL, "Changing maps refills the shield")
	game.switch_scene(WILD_SCENE)
	game._respawn_timer.stop()
	_clear_monsters()
	_reset_player()

func _check_refill_on_load() -> void:
	_reset_player()
	_break_player_shield()
	var saved: Dictionary = player.export_account_character({})
	var text := JSON.stringify(saved)
	_check(not text.contains("shield") and not text.contains("護盾"), "Shield state is not written to the save")
	player.apply_account_character(saved)
	_check(_shield().layers == FULL and _shield().regen_left == 0.0, "Loading a character gives a full shield")

## One hit after the short invulnerability of the hit before has ended.
func _hit_bot(bot: Node, amount: int, knockback: Vector2 = Vector2.ZERO) -> void:
	bot._invuln_timer = 0.0
	bot.take_damage(amount, knockback, null)

func _check_bot() -> void:
	await _open_scene(Registry.SCENE_DUNGEON)
	var bots: Array = game.active_bots
	_check(bots.size() > 0, "The dungeon has AI adventurers")
	if bots.is_empty():
		return
	var bot: CharacterBody2D = bots[0]
	bot.set_physics_process(false)
	bot.skill_invincible_timer = 0.0
	bot._invuln_timer = 0.0
	var bs: RefCounted = bot.base_shield
	_check(bs.layers == FULL and is_instance_valid(bs.overlay()) and bs.overlay().get_parent() == bot, "Adventurer has a full shield and indicator")
	_clear_monsters()
	var monster: CharacterBody2D = _monster(bot.global_position - player.global_position + Vector2(50, 0))
	await physics_frame
	var hp0: int = bot.hp
	for i in FULL - 1:
		_hit_bot(bot, 500, Vector2(200, 0))
	_check(bot.hp == hp0 and bs.layers == 1, "Adventurer: 2 hits take 2 layers and no HP")
	_check(is_equal_approx(bot._invuln_timer, 0.72), "Adventurer: a blocked hit starts 0.72 s invulnerability")
	bot.take_damage(500, Vector2.ZERO, null)
	_check(bot.hp == hp0 and bs.layers == 1, "Adventurer: a hit during that time takes no layer and no HP")
	bot.take_damage(7, Vector2.ZERO, null, true)
	_check(bs.layers == 1 and bot.hp == hp0 - 7, "Adventurer: damage-over-time takes HP and no layer")
	bot._invuln_timer = 0.0
	bot.grant_skill_invincible(1.0)
	bot.take_damage(500, Vector2.ZERO, null)
	_check(bs.layers == 1, "Adventurer: invincibility blocks without taking a layer")
	bot.skill_invincible_timer = 0.0
	var mhp: int = monster.hp
	_hit_bot(bot, 500)
	_check(bs.layers == 0 and bot.hp == hp0 - 7, "Adventurer: 3rd hit breaks the shield with no HP loss")
	_check(monster._knock_vel.x > 0.0 and monster.hp == mhp, "Adventurer's break pushes nearby monsters without damage")
	var expected: float = BaseShield.push_speed(160.0, monster.KNOCK_DECEL)
	_check(absf(monster._knock_vel.length() - expected) < 0.01, "Adventurer's push uses the same 160 px knockback")
	bot.take_damage(10, Vector2.ZERO, null)
	_check(bot.hp == hp0 - 7, "Adventurer: the breaking hit also gives the invulnerability")
	_hit_bot(bot, 10)
	_check(bot.hp == hp0 - 17, "Adventurer: with the shield broken a hit takes HP")
	bs.tick(10.0)
	_check(bs.layers == FULL, "Adventurer: refilled 10 s after breaking")
	bot._knockback = Vector2.ZERO
	bot._flash_time = 0.0
	_hit_bot(bot, 10, Vector2(200, 0))
	_check(bot._knockback == Vector2.ZERO and bot._flash_time <= 0.0, "Adventurer default: blocked hit, no knockback, no red flash")
	var original: Dictionary = bs._cfg
	var flipped := original.duplicate(true)
	flipped["absorbed_hit_knockback"] = true
	flipped["absorbed_hit_hurt_flash"] = true
	bs._cfg = flipped
	_hit_bot(bot, 10, Vector2(200, 0))
	_check(bot._knockback == Vector2(200, 0) and bot._flash_time > 0.0 and bot.hp == hp0 - 17,
		"Adventurer switches: blocked hit knocks back and flashes red, still no HP")
	flipped["absorbed_hit_grants_invuln"] = false
	_hit_bot(bot, 10)
	_check(bot._invuln_timer == 0.0, "Adventurer switch: no invulnerability after a blocked hit")
	bs._cfg = original
	bs.refill(false)
	for i in FULL:
		_hit_bot(bot, 10)
	_hit_bot(bot, 999999)
	_check(bot.is_downed() and bs.layers == FULL, "Adventurer: going down refills the shield")
	_check(not bs.overlay().is_drawn(), "Adventurer: indicator hidden while downed")
	_clear_monsters()

## Sky City: only monsters on the owner's island are pushed, elites included.
func _check_sky_islands() -> void:
	await _open_scene(Registry.SCENE_SKY_CITY)
	var elite: CharacterBody2D = null
	for e: Node in world.enemy_container.get_children():
		if elite == null and e.get("is_sky_elite") == true:
			elite = e
		else:
			e.free()
	_check(elite != null, "Sky City has an elite")
	if elite == null:
		return
	elite.move_speed = 0.0
	elite._atk_cd = 999.0
	_reset_player()
	player.teleport_to(elite.global_position + Vector2(40, 0))
	await physics_frame
	var hp0: int = player.hp
	var e0: Vector2 = elite.global_position
	_break_sky_shield(elite)
	_check(_shield().layers == 0 and player.hp == hp0, "Sky island: three hits from the elite break the shield")
	_check(elite._knock_vel.x < 0.0 and elite.hp == elite.max_hp, "Elite on the same island is pushed without damage")
	for i in 60:
		await physics_frame
	print("SHIELD_PUSH sky elite=%.2f px" % elite.global_position.distance_to(e0))
	_check(elite.global_position.distance_to(e0) > 100.0 and not elite._in_safe_zone(elite.global_position), "Elite travels and stays on its island")
	elite.global_position = e0
	elite._knock_vel = Vector2.ZERO
	# The same spot, but on another island: hits from there do not count and it is not pushed.
	var source := Node2D.new()
	world.add_child(source)
	source.global_position = player.global_position
	var cell: Vector2i = world.world_to_tile(elite.global_position)
	var region: int = world.sky_regions[cell]
	world.sky_regions[cell] = 5 + (region - 4) % 4
	_reset_player()
	player._invuln_timer = 0.0
	player.take_damage(50, Vector2.ZERO, elite)
	_check(_shield().layers == FULL, "A hit from another island takes no layer")
	_break_sky_shield(source)
	_check(_shield().layers == 0 and elite._knock_vel == Vector2.ZERO, "Monster on another island is not pushed")
	world.sky_regions[cell] = region
	var original: Dictionary = _shield()._cfg
	var flipped := original.duplicate(true)
	flipped["shockwave_push_elite"] = false
	_shield()._cfg = flipped
	_reset_player()
	_break_sky_shield(source)
	_check(_shield().layers == 0 and elite._knock_vel == Vector2.ZERO, "Switch: elites can be left alone")
	_shield()._cfg = original
	source.free()
	_reset_player()

func _break_sky_shield(source: Node2D) -> void:
	for i in _shield().max_layers:
		player._invuln_timer = 0.0
		player.take_damage(50, Vector2.ZERO, source)
	player._invuln_timer = 0.0
