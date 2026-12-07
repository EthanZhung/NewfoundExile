extends Node2D

const SlimeScript = preload("res://scripts/slime.gd")
const SlimeKingScript = preload("res://scripts/slime_king.gd")
const Saves = preload("res://scripts/save_manager.gd")
const BotRosterScript = preload("res://scripts/bot_roster.gd")
const BotAdventurerScript = preload("res://scripts/bot_adventurer.gd")

const Registry = preload("res://scripts/world_registry.gd")
const InputCfg = preload("res://scripts/core/input_config.gd")
const AccountSaveScript = preload("res://scripts/core/account_save.gd")

@onready var world: Node2D = $World
@onready var player: CharacterBody2D = $Player
@onready var hud: CanvasLayer = $HUD
@onready var darkness: CanvasModulate = $CavernDarkness

var _sky_gradient_rect: TextureRect = null
var _scene_backgrounds: Dictionary[String, Texture2D] = {}
var _is_transitioning := false
var tutorial_completed: bool:
	get:
		return is_instance_valid(world) and world.tutorial_completed
var _save_pending := false
var _autosave_enabled := true
var _respawn_timer: Timer
var _bot_save_timer: Timer
var _hunt_timer: Timer
var _hunt_cursor := 0
var bot_roster := BotRosterScript.new()
var active_bots: Array[CharacterBody2D] = []

func _ready() -> void:
	randomize()
	InputCfg.ensure_actions_registered()
	if Saves.has_account_save():
		var acc := Saves.load_account()
		if not acc.is_empty():
			var settings: Variant = acc.get("settings", {})
			if settings is Dictionary:
				var saved_keybinds: Variant = (settings as Dictionary).get("keybinds", {})
				if saved_keybinds is Dictionary and not (saved_keybinds as Dictionary).is_empty():
					InputCfg.import_keybinds(saved_keybinds as Dictionary)
	_adjust_window_to_screen()
	_ensure_backdrop()

	player.world_ref = world
	world.scene_change_requested.connect(_on_scene_change_requested)

	hud.setup(player, world, self)
	world.job_shrine_interacted.connect(hud.open_job_panel)
	world.shop_npc_interacted.connect(hud.open_shop_panel)
	world.star_guide_interacted.connect(hud.open_star_guide)
	world.instructor_interacted.connect(hud.open_instructor_dialogue)
	hud.village_teleport_requested.connect(_on_village_teleport_requested)
	player.movement_action_performed.connect(hud.record_tutorial_move)
	world.progress_committed.connect(_schedule_save)
	hud.save_requested.connect(_manual_save)
	hud.restart_requested.connect(restart_adventure)
	if hud.has_signal("scene_switch_requested"):
		hud.scene_switch_requested.connect(toggle_scene)
	hud.keybinds_changed.connect(_on_keybinds_changed)
	hud.refresh_keybind_labels()

	_bot_save_timer = Timer.new()
	_bot_save_timer.one_shot = true
	_bot_save_timer.wait_time = 2.5
	_bot_save_timer.timeout.connect(_schedule_save)
	add_child(_bot_save_timer)
	_hunt_timer = Timer.new()
	_hunt_timer.wait_time = 18.0
	_hunt_timer.timeout.connect(_rotate_hunters)
	add_child(_hunt_timer)

	var has_save := Saves.has_save()
	var invalid_save := has_save and not Saves.load_game(player, world, bot_roster)
	if not has_save:
		world.load_scene(Registry.SCENE_TUTORIAL)
	_autosave_enabled = not invalid_save
	_apply_scene_environment(world.current_scene, true)
	player.leveled_up.connect(func(_lv: int, _unlocked: bool): _schedule_save())
	player.job_advanced.connect(func(_job: String, _title: String): _schedule_save())
	player.inventory_changed.connect(_schedule_save)
	player.progression_changed.connect(func(_level: int, _xp: int, _next: int, _gold: int): _schedule_save())
	_respawn_timer = Timer.new()
	_respawn_timer.wait_time = 20.0
	add_child(_respawn_timer)
	_respawn_timer.timeout.connect(_replenish_enemies)
	_respawn_timer.start()
	if invalid_save:
		hud.show_toast("存檔無法讀取，請於選單確認重新開始或手動儲存。")
	elif world.current_scene != Registry.SCENE_TUTORIAL:
		hud.show_toast("1 職業武器、Q 主動技、B 背包、J 轉職、P 組隊、M 切換場景")

func _schedule_bot_save() -> void:
	if _autosave_enabled:
		_bot_save_timer.start()

func _schedule_save() -> void:
	if _autosave_enabled and not _save_pending:
		_save_pending = true
		_flush_save.call_deferred()

func _flush_save() -> void:
	if not _save_pending:
		return
	_save_pending = false
	if Saves.save_game(player, world, bot_roster):
		_bot_save_timer.stop()
	else:
		hud.show_toast("無法儲存進度，請於暫停選單重試。")

func _manual_save() -> void:
	_save_pending = false
	if Saves.save_game(player, world, bot_roster):
		_bot_save_timer.stop()
		_autosave_enabled = true
		hud.show_toast("進度已儲存。")
	else:
		hud.show_toast("儲存失敗。")

func restart_adventure() -> void:
	if _is_transitioning:
		return
	_autosave_enabled = false
	_save_pending = false
	_bot_save_timer.stop()
	_clear_adventurers()
	bot_roster.reset_defaults()
	hud.close_panels()
	world.opened_landmark_chests.clear()
	world.pending_chest_loot.clear()
	world.core_is_active = false
	world.core_shards_inserted = 0
	world.tutorial_completed = false
	hud.reset_tutorial_progress()
	world.load_scene(Registry.SCENE_TUTORIAL)
	player.reset_new_character()
	_apply_scene_environment(world.current_scene, true)
	_respawn_timer.start()
	if Saves.save_game(player, world, bot_roster):
		_autosave_enabled = true
	hud.show_toast("已重新開始新冒險！回到星環原野、Lv.1 初心者與空背包。")

func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST and is_instance_valid(_bot_save_timer) and _autosave_enabled:
		if _save_pending or not _bot_save_timer.is_stopped():
			_save_pending = true
			_flush_save()

func _on_keybinds_changed(keybinds: Dictionary) -> void:
	var account := Saves.load_account()
	if account.is_empty():
		account = AccountSaveScript.create_empty_account()
	if not (account.get("settings", null) is Dictionary):
		account["settings"] = {"keybinds": {}, "reduced_ancient_vfx": false}
	account["settings"]["keybinds"] = keybinds.duplicate(true)
	Saves.save_account(account)

func _unhandled_input(event: InputEvent) -> void:
	if _is_transitioning or get_tree().paused or player.ui_modal_open or InputCfg.is_text_input_focused(get_viewport()):
		return
	if event is InputEventKey and event.pressed and not event.echo:
		if event.is_action_pressed("toggle_world_map"):
			toggle_scene()
			get_viewport().set_input_as_handled()

func _ensure_backdrop() -> void:
	if has_node("SkyBackdrop/SkyGradient"):
		_sky_gradient_rect = $SkyBackdrop/SkyGradient as TextureRect
	else:
		var cl := CanvasLayer.new()
		cl.name = "SkyBackdrop"
		cl.layer = -10
		add_child(cl)
		_sky_gradient_rect = TextureRect.new()
		_sky_gradient_rect.name = "SkyGradient"
		_sky_gradient_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
		_sky_gradient_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
		cl.add_child(_sky_gradient_rect)

	_sky_gradient_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_sky_gradient_rect.stretch_mode = TextureRect.STRETCH_SCALE
	_sky_gradient_rect.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR


func _make_vertical_gradient(colors: PackedColorArray, offsets: PackedFloat32Array) -> GradientTexture2D:
	var grad := Gradient.new()
	grad.colors = colors
	grad.offsets = offsets
	var tex := GradientTexture2D.new()
	tex.gradient = grad
	tex.width = 16
	tex.height = 256
	tex.fill = GradientTexture2D.FILL_LINEAR
	tex.fill_from = Vector2(0.5, 0.0)
	tex.fill_to = Vector2(0.5, 1.0)
	return tex

func toggle_scene() -> void:
	if _is_transitioning:
		return
	var current: String = world.current_scene
	if current == Registry.SCENE_TUTORIAL:
		hud.show_toast("請先與星環引導者對話，選擇一座村莊出發。")
	elif not Registry.village(current).is_empty():
		teleport_to_scene(Registry.SCENE_DUNGEON, "地下城")
	else:
		var target := Registry.SCENE_SKY_CITY if current == Registry.SCENE_DUNGEON else Registry.SCENE_DUNGEON
		switch_scene(target)

func _on_scene_change_requested(target_scene: String) -> void:
	if _is_transitioning or not Registry.is_valid_scene(target_scene):
		return
	var legacy_route: bool = Registry.village(world.current_scene).is_empty() and world.current_scene != Registry.SCENE_TUTORIAL
	if legacy_route and target_scene in [Registry.SCENE_DUNGEON, Registry.SCENE_SKY_CITY]:
		switch_scene(target_scene)
	else:
		teleport_to_scene(target_scene, Registry.scene(target_scene).display_name)

func _on_village_teleport_requested(target_scene: String, _village_name: String) -> void:
	var village := Registry.village(target_scene)
	if world.current_scene == Registry.SCENE_TUTORIAL and not village.is_empty():
		teleport_to_scene(target_scene, village.village_name)

func teleport_to_scene(target_scene: String, banner_name: String) -> bool:
	if _is_transitioning or not Registry.is_valid_scene(target_scene) or target_scene == world.current_scene:
		return false
	_is_transitioning = true
	player.transition_locked = true
	_run_teleport(target_scene, banner_name)
	return true

func _run_teleport(target_scene: String, banner_name: String) -> void:
	await hud.play_teleport_fade("正在傳送至【%s】…" % banner_name, _change_scene.bind(target_scene))
	player.transition_locked = false
	_is_transitioning = false

func switch_scene(target_scene: String) -> void:
	if _is_transitioning or not _change_scene(target_scene):
		return
	if target_scene == Registry.SCENE_SKY_CITY:
		hud.show_toast("已傳送至【天空之城】！漫步雲海浮空聖殿，按 M 或互動傳送門隨時返回地下城。")
	elif target_scene == Registry.SCENE_DUNGEON:
		hud.show_toast("已返回【地下城】！探索水晶水道與古老迷宮，按 M 或互動傳送門前往天空之城。")

func _change_scene(target_scene: String) -> bool:
	if not Registry.is_valid_scene(target_scene) or target_scene == world.current_scene:
		return false
	_clear_adventurers()
	if not world.load_scene(target_scene):
		return false
	var scene_meta := Registry.scene(target_scene)
	if not Registry.village(target_scene).is_empty():
		world.tutorial_completed = true
	if scene_meta.has_bots:
		bot_roster.roll_scene_roster(target_scene)
	_apply_scene_environment(target_scene, false)
	_schedule_save()
	return true

func _apply_scene_environment(scene_id: String, is_initial: bool) -> void:
	var meta := Registry.scene(scene_id)
	if is_instance_valid(darkness):
		darkness.color = meta.light_color

	if is_instance_valid(_sky_gradient_rect):
		if not _scene_backgrounds.has(scene_id):
			_scene_backgrounds[scene_id] = _make_vertical_gradient(meta.sky_gradient, meta.sky_gradient_offsets)
		_sky_gradient_rect.texture = _scene_backgrounds[scene_id]

	if is_instance_valid(player):
		player.global_position = world.get_spawn_world_pos()
		player.velocity = Vector2.ZERO
		if player.has_method("reset_cell_tracking"):
			player.reset_cell_tracking()
		if player.has_method("set_lantern_energy"):
			player.set_lantern_energy(meta.lantern_energy)
		var lantern: Node = player.get_node_or_null("LanternLight")
		if is_instance_valid(lantern) and lantern is PointLight2D:
			(lantern as PointLight2D).color = meta.lantern_color
			(lantern as PointLight2D).shadow_enabled = meta.lantern_shadows
		var cam: Node = player.get_node_or_null("Camera2D")
		if is_instance_valid(cam) and cam is Camera2D:
			(cam as Camera2D).reset_smoothing()

	world.reveal_around(world.world_to_tile(player.global_position), meta.reveal_radius)
	_spawn_enemies_for_scene(scene_id)
	_spawn_boss_for_scene(scene_id)
	_spawn_adventurers(scene_id)

	if is_instance_valid(hud) and hud.has_method("on_scene_changed"):
		hud.on_scene_changed(scene_id)
	elif not is_initial and is_instance_valid(hud):
		hud._minimap_dirty = true

func _clear_adventurers() -> void:
	_hunt_timer.stop()
	disband_party()
	active_bots.clear()
	player.clear_combat_targets()

func _spawn_adventurers(scene_id: String) -> void:
	if not Registry.scene(scene_id).get("has_bots", false):
		return
	var selected: Array = bot_roster.active_by_scene.get(scene_id, [])
	var cells: Array[Vector2i] = world.get_bot_spawn_cells(selected.size(), true)
	if cells.size() != selected.size():
		push_error("Could not locate all adventurer spawn tiles in " + scene_id)
		return
	for i in range(selected.size()):
		var bot := BotAdventurerScript.new()
		bot.setup(selected[i], bot_roster, world, player, world.tile_to_world(cells[i]))
		bot.progression_changed.connect(_schedule_bot_save)
		world.bot_container.add_child(bot)
		active_bots.append(bot)
	_hunt_cursor = 0
	_assign_hunt_slots()
	_hunt_timer.start()

func _rotate_hunters() -> void:
	if active_bots.is_empty():
		return
	_hunt_cursor = (_hunt_cursor + 1) % active_bots.size()
	_assign_hunt_slots()

func _assign_hunt_slots() -> void:
	var limit := 1 if world.current_scene == world.SCENE_SKY_CITY else 2
	var remaining := limit
	for i in range(active_bots.size()):
		var bot := active_bots[(_hunt_cursor + i) % active_bots.size()]
		if not is_instance_valid(bot) or not bot.is_inside_tree():
			continue
		bot.hunt_allowed = remaining > 0 and not bot.in_party and not bot.is_downed()
		if bot.hunt_allowed:
			remaining -= 1

func can_invite_bot(bot: Node) -> bool:
	return is_instance_valid(bot) and bot in active_bots and bot.is_inside_tree() \
		and not bot.in_party and not bot.is_downed() and player.can_invite_bot_level(bot.level)

func invite_bot(bot_id: String) -> bool:
	for bot in active_bots:
		if can_invite_bot(bot) and bot.bot_id == bot_id:
			bot.set_in_party(true)
			_assign_hunt_slots()
			return true
	return false

func remove_bot_from_party(bot_id: String) -> bool:
	for bot in get_party_bots():
		if bot.bot_id == bot_id:
			bot.set_in_party(false)
			_assign_hunt_slots()
			return true
	return false

func invite_all_eligible() -> int:
	var invited := 0
	for bot in active_bots:
		if can_invite_bot(bot):
			bot.set_in_party(true)
			invited += 1
	_assign_hunt_slots()
	return invited

func disband_party() -> void:
	for bot in get_party_bots():
		bot.set_in_party(false)
	_assign_hunt_slots()

func get_party_bots() -> Array[CharacterBody2D]:
	var party: Array[CharacterBody2D] = []
	for bot in active_bots:
		if is_instance_valid(bot) and bot.is_inside_tree() and bot.in_party:
			party.append(bot)
	return party

func _adjust_window_to_screen() -> void:
	if DisplayServer.get_name() == "headless":
		return
	var mode := DisplayServer.window_get_mode()
	if mode == DisplayServer.WINDOW_MODE_FULLSCREEN or mode == DisplayServer.WINDOW_MODE_EXCLUSIVE_FULLSCREEN:
		return
	var screen_idx := DisplayServer.window_get_current_screen()
	var usable: Rect2i = DisplayServer.screen_get_usable_rect(screen_idx)
	if usable.size.x <= 0 or usable.size.y <= 0:
		return

	var max_w: int = int(usable.size.x * 0.85)
	var max_h: int = int(usable.size.y * 0.85)
	var target_w: int = mini(max_w, int(max_h * 16.0 / 9.0))
	var target_h: int = int(target_w * 9.0 / 16.0)
	target_w = maxi(960, target_w)
	target_h = maxi(540, target_h)

	var win_size := Vector2i(target_w, target_h)
	DisplayServer.window_set_size(win_size)
	var pos := usable.position + (usable.size - win_size) / 2
	DisplayServer.window_set_position(pos)

func _spawn_enemies_for_scene(scene_id: String) -> void:
	if not Registry.scene(scene_id).get("has_enemies", false):
		return
	if scene_id == world.SCENE_SKY_CITY:
		var outer_sky: Array[Vector2i] = world.get_open_spawn_cells(10.5, 20.0)
		outer_sky.shuffle()
		var green_sky := mini(6, outer_sky.size())
		for i in range(green_sky):
			_spawn_slime("green", world.tile_to_world(outer_sky[i]))
		var orange_sky := mini(4, maxi(0, outer_sky.size() - green_sky))
		for i in range(orange_sky):
			_spawn_slime("purple" if i == 2 else "orange", world.tile_to_world(outer_sky[green_sky + i]))
		return

	var inner_cells: Array[Vector2i] = world.get_open_spawn_cells(13.0, 32.0)
	inner_cells.shuffle()
	var green_count := mini(22, inner_cells.size())
	for i in range(green_count):
		_spawn_slime("green", world.tile_to_world(inner_cells[i]))

	var outer_cells: Array[Vector2i] = world.get_open_spawn_cells(34.0, 58.0)
	outer_cells.shuffle()
	var orange_count := mini(20, outer_cells.size())
	for i in range(orange_count):
		_spawn_slime("purple" if i % 7 == 6 else "orange", world.tile_to_world(outer_cells[i]))

func _replenish_enemies() -> void:
	if not Registry.scene(world.current_scene).get("has_enemies", false):
		return
	var sky: bool = world.current_scene == world.SCENE_SKY_CITY
	var vacancies: int = (10 if sky else 42) - world.enemy_container.get_child_count()
	if vacancies <= 0:
		return
	var occupied := {}
	for enemy in world.enemy_container.get_children():
		occupied[world.world_to_tile(enemy.global_position)] = true
	var min_distance := 9 if sky else 14
	var cells: Array[Vector2i] = world.get_open_spawn_cells(min_distance, 22 if sky else 58)
	var player_cell: Vector2i = world.world_to_tile(player.global_position)
	cells.shuffle()
	for cell in cells:
		if occupied.has(cell) or cell.distance_to(player_cell) < min_distance:
			continue
		if (sky and world.is_sky_safe_cell(cell)) or (not sky and cell.distance_to(world.get_spawn_tile()) < 14):
			continue
		var deep := sky or cell.distance_to(world.CORE_TILE) >= 34
		var kind := "green"
		if deep:
			kind = "purple" if randi_range(0, 4) == 0 else "orange"
		_spawn_slime(kind, world.tile_to_world(cell))
		vacancies -= 1
		if vacancies == 0:
			break

func _spawn_slime(kind: String, pos: Vector2) -> void:
	var slime := CharacterBody2D.new()
	slime.set_script(SlimeScript)
	slime.setup(kind, pos, world)
	world.enemy_container.add_child(slime)

func _spawn_boss_for_scene(scene_id: String) -> void:
	if not Registry.scene(scene_id).get("has_boss", false):
		return
	if not is_instance_valid(world) or not is_instance_valid(world.boss_container):
		return
	var is_sky: bool = (scene_id == world.SCENE_SKY_CITY)
	var boss_id := "sky_king" if is_sky else "dungeon_king"
	var spawn_cell := Vector2i(-1, -1)
	if is_sky:
		var preferred: Array[Vector2i] = [
			world.CORE_TILE + Vector2i(0, -11),
			world.CORE_TILE + Vector2i(-1, -11),
			world.CORE_TILE + Vector2i(1, -11),
			world.CORE_TILE + Vector2i(0, -13),
		]
		for c: Vector2i in preferred:
			if world.sky_walkable_cells.has(c) and not world.has_wall(c) and not world.placed_props.has(c):
				spawn_cell = c
				break
	else:
		var deep_cells: Array[Vector2i] = world.get_open_spawn_cells(36.0, 52.0)
		if deep_cells.is_empty():
			deep_cells = world.get_open_spawn_cells(22.0, 56.0)
		if not deep_cells.is_empty():
			spawn_cell = deep_cells[randi_range(0, deep_cells.size() - 1)]
	if spawn_cell == Vector2i(-1, -1):
		return
	var boss := CharacterBody2D.new()
	boss.set_script(SlimeKingScript)
	boss.setup(boss_id, world.tile_to_world(spawn_cell), world)
	boss.boss_defeated.connect(func(bname: String):
		if is_instance_valid(hud):
			hud.show_toast("【Boss 討伐成功】你擊敗了 %s！快拾取稀有戰利品！" % bname)
	)
	world.boss_container.add_child(boss)
