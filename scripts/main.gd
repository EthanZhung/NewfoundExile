extends Node2D

const SlimeScript = preload("res://scripts/slime.gd")
const SlimeKingScript = preload("res://scripts/slime_king.gd")
const WildSpawner = preload("res://scripts/enemies/wild_spawner.gd")
const Saves = preload("res://scripts/save_manager.gd")
const BotRosterScript = preload("res://scripts/bot_roster.gd")
const BotAdventurerScript = preload("res://scripts/bot_adventurer.gd")

const Registry = preload("res://scripts/world_registry.gd")
const InputCfg = preload("res://scripts/core/input_config.gd")
const AccountSaveScript = preload("res://scripts/core/account_save.gd")
const IdGen = preload("res://scripts/core/id_generator.gd")
const AtlasInstance = preload("res://scripts/dungeon/atlas_instance.gd")
const EquipmentInstance = preload("res://scripts/equipment/equipment_instance.gd")
const Sfx = preload("res://scripts/core/sfx.gd")

static var pending_account_slot: int = -1

@onready var world: Node2D = $World
@onready var player: CharacterBody2D = $Player
@onready var hud: CanvasLayer = $HUD
@onready var darkness: CanvasModulate = $CavernDarkness

var _sky_gradient_rect: TextureRect = null
var _scene_backgrounds: Dictionary[String, Texture2D] = {}
var _is_transitioning := false
## Boss maps: scene id -> time (ticks) from which the defeated boss may appear again.
var _boss_back_at_ms: Dictionary = {}
var tutorial_completed: bool:
	get:
		return is_instance_valid(world) and world.tutorial_completed
var _atlas_leave_until_ms := 0
var _save_pending := false
var _autosave_enabled := true
var _respawn_timer: Timer
var _bot_save_timer: Timer
var _hunt_timer: Timer
var _hunt_cursor := 0
var bot_roster := BotRosterScript.new()
var active_bots: Array[CharacterBody2D] = []
var active_account_slot: int = -1
var _account_data: Dictionary = {}

func _ready() -> void:
	randomize()
	InputCfg.ensure_actions_registered()
	var initial_reduced_ancient_vfx := false
	if Saves.has_account_save():
		var acc := Saves.load_account()
		if not acc.is_empty():
			var settings: Variant = acc.get("settings", {})
			if settings is Dictionary:
				var saved_keybinds: Variant = (settings as Dictionary).get("keybinds", {})
				if saved_keybinds is Dictionary and not (saved_keybinds as Dictionary).is_empty():
					InputCfg.import_keybinds(saved_keybinds as Dictionary)
				initial_reduced_ancient_vfx = bool((settings as Dictionary).get("reduced_ancient_vfx", false))
			Sfx.set_volume(Sfx.saved_volume(settings))
	EquipmentInstance.reduced_ancient_vfx = initial_reduced_ancient_vfx
	_adjust_window_to_screen()
	_ensure_backdrop()

	player.world_ref = world
	world.scene_change_requested.connect(_on_scene_change_requested)

	hud.setup(player, world, self, self)
	hud.set_reduced_ancient_vfx(initial_reduced_ancient_vfx)
	world.sky_progress_requested.connect(_show_sky_progress)
	world.shop_npc_interacted.connect(hud.open_shop_panel)
	world.star_guide_interacted.connect(hud.open_star_guide)
	world.instructor_interacted.connect(hud.open_instructor_dialogue)
	world.travel_npc_interacted.connect(hud.open_travel_npc_dialogue)
	world.stash_npc_interacted.connect(hud.open_stash_panel)
	world.return_portal_interacted.connect(hud.open_return_portal_menu)
	world.atlas_portal_interacted.connect(hud.open_atlas_menu)
	world.atlas_exit_interacted.connect(_on_atlas_exit_interacted)
	hud.atlas_open_requested.connect(open_atlas_dungeon)
	player.respawned.connect(_on_player_respawned)
	hud.village_teleport_requested.connect(_on_village_teleport_requested)
	hud.scene_teleport_requested.connect(_on_scene_teleport_requested)
	player.movement_action_performed.connect(hud.record_tutorial_move)
	world.progress_committed.connect(_schedule_save)
	hud.save_requested.connect(_manual_save)
	hud.restart_requested.connect(restart_adventure)
	if hud.has_signal("scene_switch_requested"):
		hud.scene_switch_requested.connect(toggle_scene)
	hud.keybinds_changed.connect(_on_keybinds_changed)
	hud.reduced_ancient_vfx_changed.connect(_on_reduced_ancient_vfx_changed)
	hud.sfx_volume_changed.connect(_on_sfx_volume_changed)
	hud.stash_deposit_requested.connect(deposit_item_to_stash)
	hud.stash_withdraw_requested.connect(withdraw_item_from_stash)
	hud.return_to_login_requested.connect(return_to_login_screen)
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

	var requested_slot := pending_account_slot
	pending_account_slot = -1
	var invalid_save := false
	if requested_slot >= 0:
		var loaded_account := load_account_slot(requested_slot)
		if not loaded_account:
			world.load_scene(Registry.SCENE_TUTORIAL)
			invalid_save = true
		_autosave_enabled = loaded_account
	else:
		var has_save := Saves.has_save()
		invalid_save = has_save and not Saves.load_game(player, world, bot_roster)
		if not has_save:
			world.load_scene(Registry.SCENE_TUTORIAL)
		elif invalid_save:
			world.load_scene(Registry.SCENE_DUNGEON)
		_autosave_enabled = not invalid_save
	_apply_scene_environment(world.current_scene, true)
	player.leveled_up.connect(func(_lv: int, _unlocked: bool): _schedule_save())
	player.job_advanced.connect(func(_job: String, _title: String): _schedule_save())
	player.inventory_changed.connect(_schedule_save)
	if player.has_signal("equipment_changed"):
		player.equipment_changed.connect(func(_eq: Dictionary): _schedule_save())
	player.progression_changed.connect(func(_level: int, _xp: int, _next: int, _gold: int): _schedule_save())
	player.stat_allocated.connect(func(_stat_key: String, _points: int): _schedule_save())
	_respawn_timer = Timer.new()
	_respawn_timer.wait_time = 20.0
	add_child(_respawn_timer)
	_respawn_timer.timeout.connect(_replenish_enemies)
	_respawn_timer.start()
	if invalid_save:
		hud.show_toast("存檔無法讀取，請於選單確認重新開始或手動儲存。")
	elif world.current_scene != Registry.SCENE_TUTORIAL:
		hud.show_toast("1 職業武器、Q/W/E/R 技能、%s 背包、%s 能力、%s 組隊、靠近按 %s 互動" % [
			InputCfg.get_action_key_label("toggle_backpack"),
			InputCfg.get_action_key_label("toggle_stats"),
			InputCfg.get_action_key_label("toggle_party_panel"),
			InputCfg.get_action_key_label("secondary_action"),
		])

func _schedule_bot_save() -> void:
	if _autosave_enabled:
		_bot_save_timer.start()

func _schedule_save() -> void:
	if _autosave_enabled and not _save_pending:
		_save_pending = true
		_flush_save.call_deferred()

func load_account_slot(slot_index: int) -> bool:
	var acc := Saves.load_account()
	if acc.is_empty():
		return false
	if slot_index < 0 or slot_index >= AccountSaveScript.MAX_CHARACTER_SLOTS:
		return false
	var chars: Variant = acc.get("characters", null)
	if not (chars is Array) or slot_index >= (chars as Array).size():
		return false
	var ch_raw: Variant = (chars as Array)[slot_index]
	if not (ch_raw is Dictionary):
		return false
	var ch := ch_raw as Dictionary
	_account_data = acc
	active_account_slot = slot_index
	_account_data["active_slot"] = slot_index
	var loaded_settings: Variant = _account_data.get("settings", {})
	var loaded_reduced := bool((loaded_settings as Dictionary).get("reduced_ancient_vfx", false)) if loaded_settings is Dictionary else false
	EquipmentInstance.reduced_ancient_vfx = loaded_reduced
	if is_instance_valid(hud) and hud.has_method("set_reduced_ancient_vfx"):
		hud.set_reduced_ancient_vfx(loaded_reduced)
	Sfx.set_volume(Sfx.saved_volume(loaded_settings))

	var ws_raw: Variant = ch.get("world_state", {})
	var ws: Dictionary = ws_raw as Dictionary if ws_raw is Dictionary else {}
	var opened_raw: Variant = ws.get("opened_landmark_chests", {})
	var pending_raw: Variant = ws.get("pending_chest_loot", {})
	world.opened_landmark_chests = (opened_raw as Dictionary).duplicate(true) if opened_raw is Dictionary else {}
	world.pending_chest_loot = (pending_raw as Dictionary).duplicate(true) if pending_raw is Dictionary else {}
	world.core_shards_inserted = clampi(int(ws.get("core_shards_inserted", 0)), 0, world.CORE_SHARDS_REQUIRED)
	world.core_is_active = bool(ws.get("core_is_active", false))
	world.tutorial_completed = bool(ch.get("tutorial_completed", false))

	var bots_raw: Variant = ch.get("bots", {})
	var bots_restored := bots_raw is Dictionary and not (bots_raw as Dictionary).is_empty() and bot_roster.deserialize(bots_raw as Dictionary)
	if not bots_restored:
		bot_roster.reset_defaults()

	var target_scene := str(ch.get("current_scene", Registry.SCENE_TUTORIAL))
	if not Registry.is_valid_scene(target_scene):
		target_scene = Registry.SCENE_TUTORIAL
	target_scene = Registry.save_scene_id(target_scene)
	if not world.load_scene(target_scene):
		return false

	player.apply_account_character(ch)
	return true

func _sync_active_character_into_account() -> bool:
	if active_account_slot < 0 or active_account_slot >= AccountSaveScript.MAX_CHARACTER_SLOTS:
		return false
	if _account_data.is_empty():
		_account_data = Saves.load_account()
	if _account_data.is_empty():
		return false
	var chars: Array = _account_data.get("characters", [])
	if active_account_slot >= chars.size() or not (chars[active_account_slot] is Dictionary):
		return false
	var updated_ch: Dictionary = player.export_account_character(chars[active_account_slot] as Dictionary)
	updated_ch["tutorial_completed"] = bool(world.tutorial_completed)
	updated_ch["current_scene"] = Registry.save_scene_id(str(world.current_scene))
	updated_ch["world_state"] = {
		"core_is_active": bool(world.core_is_active),
		"core_shards_inserted": int(world.core_shards_inserted),
		"opened_landmark_chests": world.opened_landmark_chests.duplicate(true),
		"pending_chest_loot": world.pending_chest_loot.duplicate(true),
	}
	updated_ch["bots"] = bot_roster.serialize()
	chars[active_account_slot] = updated_ch
	_account_data["active_slot"] = active_account_slot
	return true

func save_active_account_slot() -> bool:
	if not _sync_active_character_into_account():
		return false
	return Saves.save_account(_account_data)

func get_shared_stash() -> Array:
	if active_account_slot >= 0 and not _account_data.is_empty():
		var stash: Variant = _account_data.get("shared_stash", [])
		return stash as Array if stash is Array else []
	var acc := Saves.load_account()
	if not acc.is_empty() and acc.get("shared_stash", null) is Array:
		return acc["shared_stash"] as Array
	return []

func _apply_account_inventory_to_player() -> void:
	var ch: Dictionary = _account_data["characters"][active_account_slot] as Dictionary
	var inv: Array = ch["inventory"] as Array
	player.apply_inventory_slots(inv)

func deposit_item_to_stash(inv_index: int) -> Dictionary:
	if not _sync_active_character_into_account():
		if is_instance_valid(hud):
			hud.set_stash_status("請從選角畫面進入角色以使用共用倉庫", true)
		return {"ok": false, "reason": "no_active_account_slot"}
	var res := AccountSaveScript.deposit_to_stash(_account_data, active_account_slot, inv_index, IdGen.next_tx_id())
	if not bool(res.get("ok", false)):
		if is_instance_valid(hud):
			hud.set_stash_status("無法存入該格物品", true)
			hud.refresh_stash_panel()
		return res
	Saves.save_account(_account_data)
	_apply_account_inventory_to_player()
	if is_instance_valid(hud):
		hud.refresh_stash_panel()
		hud.set_stash_status("已存入共用倉庫", false)
	return res

func withdraw_item_from_stash(stash_index: int) -> Dictionary:
	if not _sync_active_character_into_account():
		if is_instance_valid(hud):
			hud.set_stash_status("請從選角畫面進入角色以使用共用倉庫", true)
		return {"ok": false, "reason": "no_active_account_slot"}
	var res := AccountSaveScript.withdraw_from_stash(_account_data, active_account_slot, stash_index, IdGen.next_tx_id())
	if not bool(res.get("ok", false)):
		var reason := str(res.get("reason", ""))
		var err_msg := "背包已滿，無法取出" if reason == "inventory_full" else "無法取出該物品"
		if is_instance_valid(hud):
			hud.set_stash_status(err_msg, true)
			hud.refresh_stash_panel()
		return res
	Saves.save_account(_account_data)
	_apply_account_inventory_to_player()
	if is_instance_valid(hud):
		hud.refresh_stash_panel()
		hud.set_stash_status("已取出至背包", false)
	return res

func return_to_login_screen() -> void:
	if active_account_slot >= 0:
		save_active_account_slot()
	elif _autosave_enabled:
		Saves.save_game(player, world, bot_roster)
	get_tree().paused = false
	if is_instance_valid(hud):
		hud.close_panels()
	get_tree().change_scene_to_file("res://scenes/login_screen.tscn")

func _flush_save() -> void:
	if not _save_pending:
		return
	_save_pending = false
	var ok := save_active_account_slot() if active_account_slot >= 0 else Saves.save_game(player, world, bot_roster)
	if ok:
		_bot_save_timer.stop()
	else:
		hud.show_toast("無法儲存進度，請於暫停選單重試。")

func _manual_save() -> void:
	_save_pending = false
	var ok := save_active_account_slot() if active_account_slot >= 0 else Saves.save_game(player, world, bot_roster)
	if ok:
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
	var saved_name: String = player.character_name
	var saved_gender: String = player.gender
	var saved_starter: String = player.starter_weapon_id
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
	if active_account_slot >= 0:
		player.character_name = saved_name
		player.set_character("novice", saved_gender)
		if saved_starter != "":
			player.try_equip_starter_weapon(saved_starter)
	_apply_scene_environment(world.current_scene, true)
	_respawn_timer.start()
	var saved_ok := save_active_account_slot() if active_account_slot >= 0 else Saves.save_game(player, world, bot_roster)
	if saved_ok:
		_autosave_enabled = true
	hud.show_toast("已重新開始新冒險！回到星環原野、Lv.1 初心者與空背包。")

func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST and is_instance_valid(_bot_save_timer) and _autosave_enabled:
		if _save_pending or not _bot_save_timer.is_stopped():
			_save_pending = true
			_flush_save()

func _on_keybinds_changed(keybinds: Dictionary) -> void:
	if is_instance_valid(world) and world.has_method("refresh_interact_labels"):
		world.refresh_interact_labels()
	if active_account_slot >= 0 and not _account_data.is_empty():
		if not (_account_data.get("settings", null) is Dictionary):
			_account_data["settings"] = {"keybinds": {}, "reduced_ancient_vfx": false}
		_account_data["settings"]["keybinds"] = keybinds.duplicate(true)
		Saves.save_account(_account_data)
		return
	var account := Saves.load_account()
	if account.is_empty():
		account = AccountSaveScript.create_empty_account()
	if not (account.get("settings", null) is Dictionary):
		account["settings"] = {"keybinds": {}, "reduced_ancient_vfx": false}
	account["settings"]["keybinds"] = keybinds.duplicate(true)
	Saves.save_account(account)

func _on_reduced_ancient_vfx_changed(enabled: bool) -> void:
	EquipmentInstance.reduced_ancient_vfx = enabled
	if active_account_slot >= 0 and not _account_data.is_empty():
		if not (_account_data.get("settings", null) is Dictionary):
			_account_data["settings"] = {"keybinds": {}, "reduced_ancient_vfx": false}
		_account_data["settings"]["reduced_ancient_vfx"] = enabled
		Saves.save_account(_account_data)
		return
	var account := Saves.load_account()
	if account.is_empty():
		account = AccountSaveScript.create_empty_account()
	if not (account.get("settings", null) is Dictionary):
		account["settings"] = {"keybinds": {}, "reduced_ancient_vfx": false}
	account["settings"]["reduced_ancient_vfx"] = enabled
	Saves.save_account(account)

func _on_sfx_volume_changed(value: float) -> void:
	var in_game := active_account_slot >= 0 and not _account_data.is_empty()
	var account := _account_data if in_game else Saves.load_account()
	if account.is_empty():
		account = AccountSaveScript.create_empty_account()
	if not (account.get("settings", null) is Dictionary):
		account["settings"] = {"keybinds": {}, "reduced_ancient_vfx": false}
	account["settings"]["sfx_volume"] = value
	Saves.save_account(account)

func _unhandled_input(event: InputEvent) -> void:
	if _is_transitioning or get_tree().paused or player.ui_modal_open or InputCfg.is_text_input_focused(get_viewport()):
		return
	if event is InputEventKey and event.pressed and not event.echo:
		if event.is_action_pressed("toggle_world_map"):
			open_world_map()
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

func open_world_map() -> void:
	if _is_transitioning:
		return
	if world.current_scene == Registry.SCENE_TUTORIAL and not tutorial_completed:
		hud.show_toast("請先與星環引導者對話，選擇一座村莊出發。")
		return
	hud.open_world_map()

func toggle_scene() -> void:
	if _is_transitioning:
		return
	var current: String = world.current_scene
	if current == Registry.SCENE_TUTORIAL:
		hud.show_toast("請先與星環引導者對話，選擇一座村莊出發。")
	elif not Registry.village(current).is_empty():
		hud.show_toast("請透過村內的傳送門前往地下城或返回星環原野。")
	else:
		hud.show_toast("此區域無法直接切換地圖，請透過場內「領域傳送師」或「返回傳送門」移動。")

func _on_scene_teleport_requested(target_scene: String, banner_name: String) -> void:
	if _is_transitioning or not Registry.is_valid_scene(target_scene):
		return
	var title := banner_name if not banner_name.is_empty() else str(Registry.scene(target_scene).get("display_name", target_scene))
	teleport_to_scene(target_scene, title)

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
	if not Registry.wild(target_scene).is_empty():
		var enc: Dictionary = WildSpawner.active_encounter(target_scene, player.level)
		if not (enc.get("bosses", []) as Array).is_empty():
			var here: bool = world.boss_container.get_child_count() > 0
			hud.show_toast(("【%s】BOSS 領地 Lv.%d～%d，請準備好再靠近。" if here else "【%s】BOSS（Lv.%d～%d）剛被擊敗，稍後會重新出現。") \
				% [banner_name, int(enc.get("level_min", 1)), int(enc.get("level_max", 1))])
			return
		if (enc.get("monsters", []) as Array).is_empty():
			hud.show_toast("【%s】目前只開放場地，這裡的 BOSS 尚未登場。" % banner_name)
			return
		hud.show_toast("【%s】怪物 Lv.%d～%d，請準備好再深入。" % [banner_name, int(enc.get("level_min", 1)), int(enc.get("level_max", 1))])

func switch_scene(target_scene: String) -> void:
	if _is_transitioning or not _change_scene(target_scene):
		return
	if target_scene == Registry.SCENE_SKY_CITY:
		hud.show_toast("天空之城 1｜沿四座橋前往浮島，擊敗各島的精英。")
	elif target_scene == Registry.SCENE_DUNGEON:
		hud.show_toast("已進入【地下城】！可透過領域傳送師或返回傳送門移動。")

func _change_scene(target_scene: String) -> bool:
	if not Registry.is_valid_scene(target_scene) or target_scene == world.current_scene:
		return false
	var from_scene: String = world.current_scene
	_clear_adventurers()
	if is_instance_valid(player) and player.has_method("on_scene_changing"):
		player.on_scene_changing()
	if not world.load_scene(target_scene):
		return false
	var scene_meta := Registry.scene(target_scene)
	if not Registry.village(target_scene).is_empty():
		world.tutorial_completed = true
	if scene_meta.has_bots:
		bot_roster.roll_scene_roster(target_scene)
	_apply_scene_environment(target_scene, false, from_scene)
	_schedule_save()
	return true

func _apply_scene_environment(scene_id: String, is_initial: bool, from_scene: String = "") -> void:
	var meta: Dictionary = world.get_scene_meta()
	if is_instance_valid(darkness):
		darkness.color = meta.light_color

	if is_instance_valid(_sky_gradient_rect):
		if not _scene_backgrounds.has(scene_id):
			match scene_id:
				Registry.SCENE_SKY_CITY:
					_scene_backgrounds[scene_id] = load("res://assets/sky_city/dual/day.png")
				Registry.SCENE_SKY_RING:
					_scene_backgrounds[scene_id] = load("res://assets/sky_city/dual/dusk.png")
				_:
					_scene_backgrounds[scene_id] = _make_vertical_gradient(meta.sky_gradient, meta.sky_gradient_offsets)
		_sky_gradient_rect.texture = _scene_backgrounds[scene_id]

	if is_instance_valid(player):
		var arrival: Vector2 = world.get_arrival_world_pos(from_scene)
		if player.has_method("teleport_to"):
			player.teleport_to(arrival)
		else:
			player.global_position = arrival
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
			_fit_camera(cam as Camera2D, world.get_ground_rect() if meta.get("fit_camera_to_ground", false) else Rect2())
			(cam as Camera2D).reset_smoothing()

	world.reveal_around(world.world_to_tile(player.global_position), meta.reveal_radius)
	_spawn_enemies_for_scene(scene_id)
	_spawn_boss_for_scene(scene_id)
	_spawn_adventurers(scene_id)

	if is_instance_valid(hud) and hud.has_method("on_scene_changed"):
		hud.on_scene_changed(scene_id)
	elif not is_initial and is_instance_valid(hud):
		hud._minimap_dirty = true

## Keeps the view inside a painted scene. An empty rect removes the limits.
func _fit_camera(cam: Camera2D, bounds: Rect2) -> void:
	var free := not bounds.has_area()
	cam.limit_left = -10000000 if free else int(bounds.position.x)
	cam.limit_top = -10000000 if free else int(bounds.position.y)
	cam.limit_right = 10000000 if free else int(bounds.end.x)
	cam.limit_bottom = 10000000 if free else int(bounds.end.y)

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
	var solo: bool = world.current_scene == Registry.SCENE_SKY_CITY
	var limit := 2 if not solo and Registry.scene(world.current_scene).get("has_enemies", false) else 0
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

const SKY_DIRECTIONS := ["西北", "東北", "西南", "東南"]

func _show_sky_progress() -> void:
	if active_account_slot < 0:
		hud.show_toast("中央風晶｜請從登入畫面選擇帳號角色以保存討伐進度")
		return
	var completed := AccountSaveScript.sky_elite_regions(_account_data)
	var missing := PackedStringArray()
	for i in SKY_DIRECTIONS.size():
		if not completed.has(world.SkyLayout.FIRST_ARENA + i):
			missing.append(SKY_DIRECTIONS[i])
	var state := "尚缺 " + "、".join(missing)
	if AccountSaveScript.sky_city_2_unlocked(_account_data):
		state = "帳號已永久解鎖天空之城 2"
	hud.show_toast("風晶討伐 %d/4｜%s\n入場需求 Lv.60｜目前 Lv.%d" % [completed.size(), state, player.level])

func _on_sky_elite_defeated(region: int) -> void:
	if active_account_slot < 0:
		_show_sky_progress()
		return
	if not AccountSaveScript.record_sky_elite(_account_data, region):
		return
	if not save_active_account_slot():
		hud.show_toast("討伐進度尚未寫入，請在暫停選單重試儲存。")
		return
	_show_sky_progress()

## DUN-001 / DUN-004: opens a random dungeon at the atlas portal. Returns the refusal reason, or ""
## when the trip started. The atlas is only taken once the dungeon stands (_enter_atlas_dungeon).
func open_atlas_dungeon(p_seed: int = -1) -> String:
	if _is_transitioning or world.current_scene != Registry.SCENE_HUB or player.is_dead():
		return "busy"
	if player.level < AtlasInstance.min_player_level():
		hud.show_toast("Lv.%d 以上才能開啟輿圖副本。" % AtlasInstance.min_player_level())
		return "level"
	if player.get_item_count(AtlasInstance.ITEM_ID) < 1:
		hud.show_toast("沒有輿圖。打倒怪物有機率掉落。")
		return "no_atlas"
	var instance: AtlasInstance = AtlasInstance.create(player.level, p_seed)
	if instance == null:
		hud.show_toast("這次沒能開啟副本，輿圖沒有消耗，請再試一次。")
		return "generation_failed"
	_is_transitioning = true
	player.transition_locked = true
	_run_atlas_trip(instance)
	return ""

func _run_atlas_trip(instance: AtlasInstance) -> void:
	await hud.play_teleport_fade("輿圖展開中：【%s】…" % instance.theme_name(), _enter_atlas_dungeon.bind(instance))
	player.transition_locked = false
	_is_transitioning = false
	if world.current_scene == Registry.SCENE_ATLAS:
		hud.show_toast("【輿圖副本・%s】怪物與 BOSS 固定為 Lv.%d。" % [instance.theme_name(), instance.level])
	else:
		hud.show_toast("這次沒能開啟副本，輿圖沒有消耗，請再試一次。")

## Runs in one frame: either the dungeon is loaded and one atlas is gone, or neither happened.
func _enter_atlas_dungeon(instance: AtlasInstance) -> void:
	if player.get_item_count(AtlasInstance.ITEM_ID) < 1:
		return
	world.atlas_instance = instance
	if not _change_scene(Registry.SCENE_ATLAS):
		world.atlas_instance = null
		return
	player.consume_item(AtlasInstance.ITEM_ID, 1)

func _fill_atlas_dungeon() -> void:
	var instance: AtlasInstance = world.atlas_instance
	for row: Dictionary in instance.plan["monsters"]:
		WildSpawner.spawn_monster(world, str(row["id"]), instance.level, str(row["rarity"]), world.tile_to_world(row["cell"]))
	var boss := WildSpawner.spawn_boss(world, str(instance.plan["boss_id"]), instance.level, world.tile_to_world(instance.plan["boss"]))
	boss.boss_defeated.connect(func(bname: String) -> void:
		instance.cleared = true
		world.refresh_atlas_exit()
		hud.show_toast("【副本完成】你擊敗了 %s！BOSS 房的傳送門已開啟。" % bname))

## Leaving ends the instance, so walking out before the boss is beaten takes a second press.
func _on_atlas_exit_interacted(from_boss_room: bool) -> void:
	var cleared: bool = world.atlas_instance.cleared
	if from_boss_room and not cleared:
		hud.show_toast("打倒這裡的 BOSS 後，傳送門才會開啟。")
		return
	if not cleared and Time.get_ticks_msec() >= _atlas_leave_until_ms:
		_atlas_leave_until_ms = Time.get_ticks_msec() + int(float(AtlasInstance.config().get("leave_confirm_sec", 4.0)) * 1000.0)
		hud.show_toast("BOSS 還沒打倒。離開後副本就會關閉，輿圖不會退還。再按一次離開。")
		return
	_leave_atlas_dungeon()

func _leave_atlas_dungeon() -> void:
	_atlas_leave_until_ms = 0
	teleport_to_scene(Registry.SCENE_HUB, Registry.scene(Registry.SCENE_HUB).display_name)

## DEC-414: a fall uses up a revival and starts again at the entrance; without one it ends the dungeon.
func _on_player_respawned() -> void:
	if world.current_scene != Registry.SCENE_ATLAS:
		return
	var instance: AtlasInstance = world.atlas_instance
	if instance.revives_left > 0:
		instance.revives_left -= 1
		hud.show_toast("你在副本入口復活了，還能復活 %d 次。BOSS 的血量不會恢復。" % instance.revives_left)
		return
	hud.show_toast("復活次數用完了，副本已關閉，正在返回星環城。")
	_leave_atlas_dungeon()

func _spawn_enemies_for_scene(scene_id: String) -> void:
	if not Registry.scene(scene_id).get("has_enemies", false):
		return
	if scene_id == Registry.SCENE_ATLAS:
		_fill_atlas_dungeon()
		return
	if scene_id == Registry.SCENE_SKY_CITY:
		WildSpawner.fill_sky(world, player, _on_sky_elite_defeated)
		return
	if not Registry.wild(scene_id).is_empty():
		WildSpawner.fill_zones(world, scene_id, player)
		_fill_boss_territory(scene_id)
		return
	var pop := _dungeon_population()
	var inner_cells: Array[Vector2i] = _monster_cells(13.0, 32.0)
	inner_cells.shuffle()
	var green_count := mini(int(pop.get("inner_green", 28)), inner_cells.size())
	for i in range(green_count):
		_spawn_slime("green", world.tile_to_world(inner_cells[i]))

	var outer_cells: Array[Vector2i] = _monster_cells(34.0, 58.0)
	outer_cells.shuffle()
	var orange_count := mini(int(pop.get("outer", 24)), outer_cells.size())
	for i in range(orange_count):
		var deep_pos: Vector2 = world.tile_to_world(outer_cells[i])
		if not WildSpawner.try_spawn_monster(world, scene_id, player.level, deep_pos):
			_spawn_slime("purple" if i % 7 == 6 else "orange", deep_pos)

func _dungeon_population() -> Dictionary:
	var pop: Variant = GameConfig.get_section("world").get("dungeon_population", {})
	return pop if pop is Dictionary else {}

## Open spawn cells outside the scene's safe zone (DEC-345).
func _monster_cells(min_dist: float, max_dist: float) -> Array[Vector2i]:
	var cells: Array[Vector2i] = []
	for cell in world.get_open_spawn_cells(min_dist, max_dist):
		if not world.is_safe_cell(cell):
			cells.append(cell)
	return cells

func _replenish_enemies() -> void:
	if not Registry.scene(world.current_scene).get("has_enemies", false):
		return
	if world.current_scene == Registry.SCENE_ATLAS:
		return # one atlas, one set of monsters
	if world.current_scene == Registry.SCENE_SKY_CITY:
		WildSpawner.fill_sky(world, player, _on_sky_elite_defeated)
		return
	if not Registry.wild(world.current_scene).is_empty():
		WildSpawner.fill_zones(world, world.current_scene, player)
		_fill_boss_territory(world.current_scene)
		return
	var vacancies: int = int(_dungeon_population().get("max_alive", 52)) - world.enemy_container.get_child_count()
	if vacancies <= 0:
		return
	var occupied := {}
	for enemy in world.enemy_container.get_children():
		occupied[world.world_to_tile(enemy.global_position)] = true
	var min_distance := 14
	var cells: Array[Vector2i] = _monster_cells(min_distance, 58)
	var player_cell: Vector2i = world.world_to_tile(player.global_position)
	cells.shuffle()
	for cell in cells:
		if occupied.has(cell) or cell.distance_to(player_cell) < min_distance:
			continue
		if cell.distance_to(world.get_spawn_tile()) < 14:
			continue
		var deep := cell.distance_to(world.CORE_TILE) >= 34
		var kind := "green"
		if deep:
			kind = "purple" if randi_range(0, 4) == 0 else "orange"
		if not (deep and WildSpawner.try_spawn_monster(world, world.current_scene, player.level, world.tile_to_world(cell))):
			_spawn_slime(kind, world.tile_to_world(cell))
		vacancies -= 1
		if vacancies == 0:
			break

func _spawn_slime(kind: String, pos: Vector2) -> void:
	var slime := CharacterBody2D.new()
	slime.set_script(SlimeScript)
	slime.setup(kind, pos, world)
	world.enemy_container.add_child(slime)

## A killed boss stays away for `boss_respawn_sec`, also when the player leaves and comes back.
func _fill_boss_territory(scene_id: String) -> void:
	if Time.get_ticks_msec() < int(_boss_back_at_ms.get(scene_id, 0)):
		return
	var boss := WildSpawner.spawn_territory_boss(world, scene_id, player)
	if boss == null:
		return
	boss.boss_defeated.connect(func(bname: String) -> void:
		var wait_sec := float(WildSpawner.active_encounter(scene_id, player.level).get("boss_respawn_sec", 120.0))
		_boss_back_at_ms[scene_id] = Time.get_ticks_msec() + int(wait_sec * 1000.0)
		_on_boss_defeated(bname))

func _spawn_boss_for_scene(scene_id: String) -> void:
	if not Registry.scene(scene_id).get("has_boss", false):
		return
	if not is_instance_valid(world) or not is_instance_valid(world.boss_container):
		return
	# Dungeon slime kings (the Sky City king moved here when Sky City became a town, DEC-345),
	# each in its own deep area outside the safe zone.
	var pop := _dungeon_population()
	var bosses: Array = pop.get("bosses", ["dungeon_king"])
	var separation := float(pop.get("boss_min_separation_tiles", 12))
	var deep_cells: Array[Vector2i] = _monster_cells(36.0, 52.0)
	if deep_cells.is_empty():
		deep_cells = _monster_cells(22.0, 56.0)
	deep_cells.shuffle()
	var used: Array[Vector2i] = []
	for boss_id: Variant in bosses:
		if not SlimeKingScript.BOSS_CONFIGS.has(str(boss_id)):
			continue
		var spawn_cell := Vector2i(-1, -1)
		for c: Vector2i in deep_cells:
			if used.all(func(u: Vector2i) -> bool: return c.distance_to(u) >= separation):
				spawn_cell = c
				break
		if spawn_cell == Vector2i(-1, -1):
			continue
		used.append(spawn_cell)
		var boss := CharacterBody2D.new()
		boss.set_script(SlimeKingScript)
		boss.setup(str(boss_id), world.tile_to_world(spawn_cell), world)
		boss.boss_defeated.connect(_on_boss_defeated)
		world.boss_container.add_child(boss)
	var wild_boss := WildSpawner.try_spawn_boss(world, scene_id, player.level, _monster_cells(34.0, 58.0))
	if wild_boss != null:
		wild_boss.boss_defeated.connect(_on_boss_defeated)

func _on_boss_defeated(bname: String) -> void:
	if is_instance_valid(hud):
		hud.show_toast("【Boss 討伐成功】你擊敗了 %s！快拾取稀有戰利品！" % bname)
