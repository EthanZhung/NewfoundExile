extends CharacterBody2D

const HdArt = preload("res://scripts/core/hd_art.gd")
const SmoothPixels = preload("res://scripts/core/smooth_pixels.gd")
const WindProjectileScript = preload("res://scripts/wind_projectile.gd")
const InputCfg = preload("res://scripts/core/input_config.gd")
const IdGen = preload("res://scripts/core/id_generator.gd")
const AccountSaveScript = preload("res://scripts/core/account_save.gd")
const StatCalculator = preload("res://scripts/combat/stat_calculator.gd")
const CombatResolver = preload("res://scripts/combat/combat_resolver.gd")
const DelayedHit = preload("res://scripts/combat/delayed_hit.gd")
const HitFeedback = preload("res://scripts/combat/hit_feedback.gd")
const SafeMath = preload("res://scripts/core/safe_math.gd")
const JobSystemScript = preload("res://scripts/core/job_system.gd")
const EquipmentInstance = preload("res://scripts/equipment/equipment_instance.gd")
const EquipmentGenerator = preload("res://scripts/equipment/equipment_generator.gd")
const Enhancement = preload("res://scripts/equipment/enhancement.gd")
const Appraisal = preload("res://scripts/equipment/appraisal.gd")
const Reforge = preload("res://scripts/equipment/reforge.gd")
const HandAnchors = preload("res://scripts/equipment/hand_anchors.gd")
const WeaponHoldStyles = preload("res://scripts/equipment/weapon_hold_styles.gd")
const FistOverlay = preload("res://scripts/equipment/fist_overlay.gd")
const SkillDataScript = preload("res://scripts/skills/skill_data.gd")
const SkillCasterScript = preload("res://scripts/skills/skill_caster.gd")
const SkillExecutorScript = preload("res://scripts/skills/skill_executor.gd")
const SkillInputBufferScript = preload("res://scripts/skills/skill_input_buffer.gd")
const WarriorV2VfxScript = preload("res://scripts/skills/warrior_v2_vfx.gd")
const SkillVfxScript = preload("res://scripts/skills/skill_vfx.gd")
const AutoBattleScript = preload("res://scripts/combat/auto_battle_controller.gd")
const BaseShieldScript = preload("res://scripts/combat/base_shield.gd")
const Sfx = preload("res://scripts/core/sfx.gd")

signal inventory_changed
signal equipment_changed(equipment_slots: Dictionary)
signal hotbar_selected(idx: int)
signal hp_changed(hp: int, max_hp: int)
signal status_message(text: String)
signal moved_to_cell(cell: Vector2i)
signal appearance_changed(job_id: String, gender: String, display_name: String)

const SPEED := 180.0
const SPRINT_SPEED := 275.0
const MAX_HP := 100
const BACKPACK_PAGES := 5
const BACKPACK_PAGE_SIZE := 48
## Size of the saved bag too: AccountSave.INVENTORY_SIZE must match.
const TOTAL_SLOTS := BACKPACK_START + BACKPACK_PAGES * BACKPACK_PAGE_SIZE
const BACKPACK_START := 8
const MAX_LEVEL := 150
const JOB_ADVANCE_LEVEL := 10
const STAT_ALLOC_KEYS: Array[String] = ["attack", "defense", "max_hp", "hit", "evasion"]
const HOTBAR_SLOTS := 8
const JUMP_DURATION := 0.48
const ATTACK_DURATION := 0.44
const TOOL_SWING_DURATION := 0.36
const DEATH_DURATION := 1.05
const MOVE_ARRIVAL_TOLERANCE := 6.0
# Movement feel defaults; overridable via data/config/world_config.json -> player_movement
const DEFAULT_MOVE_ACCEL := 1800.0
const DEFAULT_MOVE_DECEL := 2400.0
const DEFAULT_FACING_HYSTERESIS_DEG := 10.0
const DEFAULT_MOUSE_FOLLOW_DEADZONE := 14.0
const DEFAULT_WALK_ANIM_SCALE_MIN := 0.6
const DEFAULT_WALK_ANIM_SCALE_MAX := 1.6

signal progression_changed(level: int, exp: int, exp_to_next: int, gold: int)
signal leveled_up(new_level: int, unlocked_job_advance: bool)
signal job_advanced(new_job_id: String, display_name: String)
signal item_picked_up(item_id: String, amount: int, placed_in_backpack: bool)
signal backpack_full
signal job_panel_requested
signal respawned
signal movement_action_performed(direction_key: String)
signal active_skill_updated(skill_name: String, cd_remaining: float, cd_total: float, buff_remaining: float)
signal skill_slot_triggered(slot_id: String)
## SK-CORE-01: emitted after a W/E/R job skill actually fired (cooldown committed or charge started).
signal engine_skill_cast(slot_id: String, skill_id: String)
## WAR-SK-V2 (DEC-426): emitted for skill SFX hooks so future audio playback plugs in directly.
signal skill_sfx_event(event_id: String, world_pos: Vector2)
signal stats_changed(stats: Dictionary, unspent_points: int, allocated: Dictionary)
signal stat_allocated(stat_key: String, points: int)
signal job_tier_changed(new_job_id: String, new_tier: int, unlocked_skills: Array[String])

var level := 1
var exp := 0
var gold := 0
var max_hp := MAX_HP
var base_attack := 0
var unspent_stat_points: int = 0
var allocated_stats: Dictionary = {"attack": 0, "defense": 0, "max_hp": 0, "hit": 0, "evasion": 0}
var computed_stats: Dictionary = {}
var _combat_params: CombatResolver.CombatParams = null
var _next_full_hint := 0
var _await_world_release := false
var ui_modal_open := false:
	set(value):
		if ui_modal_open and not value:
			_await_world_release = Input.is_action_pressed("primary_action")
		ui_modal_open = value
		if value:
			_stop_warrior_v2_cast()
			velocity = Vector2.ZERO
			_move_vel = Vector2.ZERO
var transition_locked := false:
	set(value):
		transition_locked = value
		if value:
			_stop_warrior_v2_cast()
			velocity = Vector2.ZERO
			_move_vel = Vector2.ZERO
		else:
			_await_world_release = Input.is_action_pressed("primary_action")

func latch_primary_release() -> void:
	_await_world_release = Input.is_action_pressed("primary_action")

var hp: int = MAX_HP
var selected_slot: int = 0
var slots: Array[Dictionary] = []
var job_id: String = "novice"
var job_tier: int = 0
var unlocked_skill_ids: Array[String] = []
var gender: String = "male"
var character_name: String = ""
var account_job_id: String = "novice"
var equipment_slots: Dictionary = {}
var starter_weapon_id: String = ""

var world_ref: Node2D
## Parent of the body art, the held weapon and the off-hand (MOTION-1): skill motion lifts, squashes
## and tilts it around the feet. Shadow, light, collision and the shadow partner stay outside.
var _body_root: Node2D
var _garden_seated_sprite: Sprite2D
var _sprite: AnimatedSprite2D
var _shadow: Sprite2D
var _tool_pivot: Node2D
var _tool_sprite: Sprite2D
var _offhand_sprite: Sprite2D
## Copy of the weapon fist drawn above the held weapon so the handle sits inside the hand (WP-003).
var _fist_sprite: Sprite2D
var _light: PointLight2D

# 8-direction facing: "s", "sw", "w", "nw", "n", "ne", "e", "se"
var _facing: String = "s"
var _using_unarmed_frames: bool = false
var _armed_set: Dictionary = {} # WP-004 armed animation set in use ({} = none)
var _armed_set_name: String = ""
var _action_cd: float = 0.0
var _swing_timer: float = 0.0
var _swing_uses_body_attack: bool = false
var _swing_arc_spawned: bool = false
## Wind-up skill swing: body frames are placed so `_skill_swing_frame` shows at `_skill_swing_hit`
## seconds (< 0 = normal animation speed).
var _skill_swing_hit: float = -1.0
var _skill_swing_frame: int = 3
## The skill's own body clip ("sweep" plays sweep_<dir>) and its hit frame; "" = attack swing only.
var _skill_swing_clip: String = ""
## Locked clip direction when a skill clip maps continuous aim to 4 cardinal directions ("" = _facing).
var _skill_swing_clip_dir: String = ""
## Clock of a basic attack swing (null for skills, which run on `_swing_timer`).
var _swing_blow: DelayedHit = null
## Counts body swings, so a skill that ends late can tell its own swing from the next one.
var _swing_serial := 0
var _skill_swing_clip_frame: int = 0
## [sec, frame] pairs of a skill that times every body frame itself ([] = one hit frame, see above).
var _skill_swing_keys: Array = []
## The same pairs for the skill's own clip, used instead when that clip is shown.
var _skill_swing_clip_keys: Array = []
var _skill_swing_clip_hold: float = 0.0
const BASIC_COMBO_WINDOW_SEC := 1.5
const ROYAL_COMBO_WINDOW_SEC := 1.2
const BASIC_COMBO_SPECS := [
	{"clip": "combo1", "hit_frame": 2, "dur": 0.48, "vfx_offset": 0},
	{"clip": "combo2", "hit_frame": 1, "dur": 0.44, "vfx_offset": 12},
	{"clip": "combo3", "hit_frame": 3, "dur": 0.82, "vfx_offset": 20},
]
var _basic_combo_step: int = 0
var _basic_combo_reset_timer: float = 0.0
var _basic_combo_vfx: Node2D = null
## Between two slashes the body stays in the last pose of the slash ("<combo clip>_<dir>", "" = off).
## Only when no further attack comes does it play `comboend_<dir>` and go back to standing.
var _combo_rest_anim: String = ""
var _combo_rest_dir: String = ""
var _combo_rest_t: float = 0.0
## The attack starting now follows directly on the pose of the third slash.
var _from_finisher: bool = false
## Pixels still missing to the locked target's attack range (INF = not chasing one).
var _chase_gap: float = INF
var _basic_combo_vfx_offset: int = 0
var _held_tool_stale: bool = false
var _swing_aim_dir: Vector2 = Vector2.DOWN
var _swing_duration: float = TOOL_SWING_DURATION
var _hold_style_name: String = "one_hand"
var _hold_style: Dictionary = {}
var _weapon_orientation: String = "up"
var _attack_timer: float = 0.0
var _jump_timer: float = 0.0
var _hurt_flash_timer: float = 0.0
var _invuln_timer: float = 0.0
## SHIELD-001 base shield (layers, refill clock, layer indicator); never saved.
var base_shield = BaseShieldScript.new()
var _death_timer: float = 0.0
var _is_dead: bool = false
var last_combat_target: WeakRef = null
var last_combat_time: float = 0.0
var last_attacker_enemy: WeakRef = null
var _hand_bob_time: float = 0.0
var _knock_vel: Vector2 = Vector2.ZERO
var _move_vel: Vector2 = Vector2.ZERO
var _move_tuning: Dictionary = {}
var _last_cell: Vector2i = Vector2i(-999, -999)
var _last_step := -1 # which half of the walk cycle last made a footstep, -1 = standing
var skill_cd: float = 0.0
var skill_cd_max: float = 0.0
var skill_buff_timer: float = 0.0
var _skill_speed_mult: float = 1.0
## Slow from a boss skill: share of speed lost and time left.
var enemy_slow_ratio := 0.0
var enemy_slow_timer := 0.0
var guaranteed_crit_timer: float = 0.0
## SK-CORE-01: data-driven job skills on the engine slots (W/E/R; Q keeps the legacy active skill).
var skill_caster: SkillCasterScript = SkillCasterScript.new()
var skill_executor: SkillExecutorScript = null
var skill_input_buffer: SkillInputBufferScript = SkillInputBufferScript.new()
## AUTO-001..004 player auto-battle (separate from the AI adventurer bots).
var auto_battle: AutoBattleScript = AutoBattleScript.new()
var skill_invincible_timer: float = 0.0
## Automation / test hooks: aim point used instead of the mouse, and a held channel key.
var skill_aim_override: Vector2 = Vector2.INF
var skill_hold_override: bool = false
var _shadow_sync_depth: int = 0
var _shadow_clone: AnimatedSprite2D = null
## Recent body poses [time, animation, frame], so the shadow swings as late as its blows land.
var _shadow_trail: Array = []
var _shadow_clock: float = 0.0
## SK-NIN-02 leap the shadow plays from a body hit on (DEC-346): seconds into it, e/w/n/s ("" = none).
var _shadow_chase_t: float = 0.0
var _shadow_chase_dir: String = ""
## Shadow ticks, so every enemy one blow hits in the same tick shares one leap and one look.
var _shadow_tick: int = 0
var _shadow_look_tick: int = -1
var _shadow_look: bool = false
var _skill_leaping: bool = false
## Skill motion (MOTION-1): dash velocity added to move_and_slide(), height of the lifted body.
var _skill_motion_vel: Vector2 = Vector2.ZERO
var _body_lift: float = 0.0
var _shake_left: float = 0.0
var _shake_sec: float = 0.0
var _shake_amp: float = 0.0
var _shake_hz: float = 0.0
var _move_target: Vector2 = Vector2.ZERO
var _has_move_target: bool = false
var _locked_target: WeakRef = null

func _ready() -> void:
	add_to_group("player")
	collision_layer = 2
	collision_mask = 1 | 16
	base_shield.attach(self)

	if has_node("Shadow"):
		_shadow = $Shadow
	else:
		_shadow = Sprite2D.new()
		_shadow.position = Vector2(0, 7)
		_shadow.z_index = 3
		add_child(_shadow)
	_shadow.texture = PixelArt.get_shadow_texture()

	if has_node("Sprite") and $Sprite is AnimatedSprite2D:
		_sprite = $Sprite
	else:
		_sprite = AnimatedSprite2D.new()
		_sprite.position = Vector2(0, -25)
		_sprite.scale = Vector2(0.84, 0.84)
		_sprite.z_index = 4
		add_child(_sprite)

	if has_node("ToolPivot"):
		_tool_pivot = $ToolPivot
		_tool_sprite = $ToolPivot/ToolSprite
	else:
		_tool_pivot = Node2D.new()
		_tool_pivot.position = Vector2(10.5, -17.8)
		_tool_pivot.z_index = 5
		add_child(_tool_pivot)
		_tool_sprite = Sprite2D.new()
		_tool_sprite.position = Vector2(5, -5)
		_tool_sprite.scale = Vector2(1.05, 1.05)
		_tool_pivot.add_child(_tool_sprite)

	_offhand_sprite = Sprite2D.new()
	_offhand_sprite.name = "OffhandSprite"
	_offhand_sprite.centered = true
	_offhand_sprite.visible = false
	_offhand_sprite.z_index = 5
	add_child(_offhand_sprite)

	_fist_sprite = Sprite2D.new()
	_fist_sprite.name = "FistFront"
	_fist_sprite.centered = false
	_fist_sprite.visible = false
	# Relative to the body sprite (z 4): 4 + 2 = 6, above a front-held weapon (z 5).
	_fist_sprite.z_index = 2
	_sprite.add_child(_fist_sprite)

	_body_root = Node2D.new()
	_body_root.name = "BodyRoot"
	add_child(_body_root)
	for picture: CanvasItem in [_sprite, _tool_sprite, _offhand_sprite, _fist_sprite]:
		SmoothPixels.apply(picture)
	for part: Node in [_sprite, _tool_pivot, _offhand_sprite]:
		part.reparent(_body_root, false)

	# SK-NIN-02 shadow partner: a tinted copy of the body sprite drawn behind the character.
	_shadow_clone = AnimatedSprite2D.new()
	_shadow_clone.name = "ShadowPartner"
	_shadow_clone.visible = false
	_shadow_clone.z_index = 3
	add_child(_shadow_clone)
	skill_executor = SkillExecutorScript.new(self, skill_caster)
	auto_battle.player = self
	add_child(auto_battle)

	if has_node("LanternLight"):
		_light = $LanternLight
	else:
		_light = PointLight2D.new()
		_light.color = Color("#ffd699")
		_light.energy = 0.56
		_light.texture_scale = 3.2
		_light.shadow_enabled = true
		_light.shadow_filter = PointLight2D.SHADOW_FILTER_PCF5
		_light.shadow_filter_smooth = 2.0
		add_child(_light)
	_light.texture = PixelArt.get_light_texture()

	if not has_node("Camera2D"):
		var cam: Camera2D = (load("res://scripts/core/pixel_camera.gd") as GDScript).new()
		cam.name = "Camera2D"
		add_child(cam)

	reset_new_character()

func get_default_weapon_id(p_job_id: String = "") -> String:
	var jid := job_id if p_job_id == "" else p_job_id
	return str(ItemDB.CLASS_SPECS.get(jid, ItemDB.CLASS_SPECS["novice"])["default_weapon"])

func is_locked_slot(idx: int) -> bool:
	return idx == 0

func _sync_default_weapon_slot() -> void:
	if slots.size() > 0:
		slots[0] = {"id": get_default_weapon_id(job_id), "count": 1}

func _is_using_default_weapon() -> bool:
	if selected_slot == 0:
		return true
	var item_id := get_selected_item_id()
	if item_id == "":
		return true
	var info := ItemDB.get_item(item_id)
	return str(info.get("category", "")) == "class_weapon"

func _apply_character_frames(force_reload: bool = false) -> void:
	if _sprite == null:
		return
	if not force_reload and is_skill_swinging():
		return # the weapon in hand changes after the swing
	var want_unarmed := not _is_using_default_weapon()
	var want_armed: Dictionary = {} if want_unarmed else _armed_set_for_displayed_weapon()
	var want_armed_name := str(want_armed.get("name", ""))
	if not force_reload and _sprite.sprite_frames != null and want_unarmed == _using_unarmed_frames and want_armed_name == _armed_set_name:
		return
	if skill_executor != null:
		skill_executor.motion.cancel() # new body art: no tilt or lift left over from the old one

	var prev_anim: StringName = _sprite.animation if _sprite.sprite_frames != null else &""
	var prev_frame: int = _sprite.frame
	var prev_progress: float = _sprite.frame_progress
	var was_playing: bool = _sprite.is_playing()

	_using_unarmed_frames = want_unarmed
	var meta: Dictionary = PixelArt.get_character_meta(job_id)
	var new_frames: SpriteFrames = null
	if not want_armed.is_empty():
		new_frames = PixelArt.get_armed_sprite_frames(str(want_armed.get("frames", "")), gender, want_armed.get("skill_frames", ""), str(want_armed.get("motion_frames", "")))
	if new_frames == null:
		want_armed = {}
		new_frames = PixelArt.get_character_sprite_frames(job_id, gender, want_unarmed)
	_armed_set = want_armed
	_armed_set_name = str(want_armed.get("name", ""))
	_sprite.sprite_frames = new_frames

	var offset_val: Variant = meta.get("sprite_offset", Vector2(0, -25))
	var scale_val: Variant = meta.get("sprite_scale", Vector2(0.84, 0.84))
	_sprite.position = offset_val if offset_val is Vector2 else Vector2(0, -25)
	_sprite.scale = scale_val if scale_val is Vector2 else Vector2(0.84, 0.84)

	if want_unarmed:
		_attack_timer = 0.0

	# Preserve walk/jump/die frame seamlessly when switching armed <-> unarmed (zero visual stutter)
	if not force_reload and prev_anim != &"" and new_frames.has_animation(prev_anim):
		if was_playing:
			_sprite.play(prev_anim)
		else:
			_sprite.animation = prev_anim
		var fc := new_frames.get_frame_count(prev_anim)
		if fc > 0:
			_sprite.set_frame_and_progress(mini(prev_frame, fc - 1), prev_progress)
	elif _is_dead:
		_play_anim("die_" + _facing)
	elif _jump_timer > 0.0 or _skill_leaping:
		_play_anim("jump_" + _facing)
	elif _attack_timer > 0.0 and not want_unarmed and new_frames.has_animation("attack_" + _facing):
		_play_anim("attack_" + _facing)
	elif _swing_timer > 0.0 and _swing_uses_body_attack and want_unarmed and new_frames.has_animation("attack_" + _facing):
		_play_anim("attack_" + _facing, float(_hold_style.get("anim_speed", 1.25)))
	else:
		_attack_timer = 0.0
		_play_anim("idle_" + _facing)

	if _tool_pivot != null and _tool_sprite != null:
		_refresh_held_tool()
	_refresh_offhand_sprite()

func get_available_jobs() -> Array[String]:
	return PixelArt.get_character_jobs()

func get_character_display_name() -> String:
	return PixelArt.get_character_display_name(job_id, gender)

func get_display_title() -> String:
	var base := "Lv.%d %s" % [level, get_character_display_name()]
	if job_tier > 0:
		base += "・%s" % get_job_tier_label()
	if character_name != "":
		return "%s｜%s" % [character_name, base]
	return base

func get_job_state() -> Dictionary:
	return {
		"level": level,
		"job_id": job_id,
		"job_tier": job_tier,
		"unlocked_skill_ids": unlocked_skill_ids.duplicate(),
	}

func get_job_tier_label() -> String:
	return JobSystemScript.get_tier_name(job_tier)

func has_unlocked_skill(skill_id: String) -> bool:
	return unlocked_skill_ids.has(skill_id)

func get_job_advancement_check(target_job: String, requested_tier: int = -1) -> Dictionary:
	var state := get_job_state()
	if requested_tier > 0:
		return JobSystemScript.can_advance_to_tier(state, target_job, requested_tier)
	return JobSystemScript.can_advance(state, target_job)

func _account_job_to_runtime(acc_job: String) -> String:
	var norm := ItemDB.normalize_v2_job(acc_job)
	return norm if ItemDB.CLASS_SPECS.has(norm) else "novice"

func _runtime_job_to_account(rt_job: String) -> String:
	var norm := ItemDB.normalize_v2_job(rt_job)
	return norm if norm in AccountSaveScript.VALID_JOBS else "novice"

func _ensure_equipment_slots() -> void:
	for slot_key: String in EquipmentInstance.SLOT_ORDER:
		if not equipment_slots.has(slot_key):
			equipment_slots[slot_key] = null

func get_equipped_item(slot_key: String) -> Dictionary:
	var raw: Variant = equipment_slots.get(slot_key, null)
	if raw is Dictionary and not (raw as Dictionary).is_empty():
		return raw as Dictionary
	return {}

func can_equip_entry(entry: Dictionary) -> Dictionary:
	return EquipmentInstance.can_equip(job_id, job_tier, entry)

func can_equip_item(item_id: String) -> Dictionary:
	var info := ItemDB.get_item(item_id)
	if info.is_empty():
		return {"ok": false, "reason": "unknown_item", "message": "未知物品"}
	var slot_id := str(info.get("slot", ""))
	if slot_id in EquipmentInstance.SLOT_ORDER and slot_id != "weapon":
		return {"ok": true, "reason": "", "message": ""}
	return JobSystemScript.validate_weapon_equip(job_id, job_tier, info)

func try_equip_starter_weapon(weapon_id: String) -> bool:
	var check := can_equip_item(weapon_id)
	if not bool(check.get("ok", false)):
		status_message.emit(str(check.get("message", "與目前職業不相符")))
		return false
	if not ItemDB.is_starter_weapon(weapon_id):
		return false
	_ensure_equipment_slots()
	starter_weapon_id = weapon_id
	var created := EquipmentGenerator.create_starter_weapon(weapon_id)
	equipment_slots["weapon"] = created if not created.is_empty() else {
		"instance_id": IdGen.next_equipment_id(),
		"id": weapon_id,
		"slot": "weapon",
		"rarity": "common",
		"level": 0,
		"enhance_level": 0,
		"affix_slots": 1,
		"appraised": true,
		"locked": false,
		"base_stats": {},
		"affixes": [],
		"count": 1,
	}
	recalculate_stats()
	_refresh_held_tool()
	inventory_changed.emit()
	equipment_changed.emit(equipment_slots.duplicate(true))
	return true

func equip_from_inventory(inv_index: int) -> Dictionary:
	if not _movable(inv_index) or slots[inv_index].is_empty():
		return {"ok": false, "reason": "empty_slot", "message": "目標欄位沒有裝備"}
	var raw_entry: Dictionary = slots[inv_index]
	if not EquipmentInstance.is_equipment_entry(raw_entry):
		return {"ok": false, "reason": "not_equipment", "message": "此物品無法穿戴至裝備欄"}
	var inst := EquipmentInstance.sanitize_instance(raw_entry)
	if inst.is_empty():
		return {"ok": false, "reason": "invalid_equipment", "message": "無效的裝備資料"}
	var check := EquipmentInstance.can_equip(job_id, job_tier, inst)
	if not bool(check.get("ok", false)):
		var msg := str(check.get("message", "與目前職業不相符"))
		status_message.emit(msg)
		return check
	_ensure_equipment_slots()
	var slot_key := str(inst["slot"])
	var previous: Variant = equipment_slots.get(slot_key, null)
	equipment_slots[slot_key] = inst.duplicate(true)
	if previous is Dictionary and not (previous as Dictionary).is_empty():
		slots[inv_index] = (previous as Dictionary).duplicate(true)
	else:
		slots[inv_index] = {}
	if slot_key == "weapon":
		var wid := str(inst["id"])
		starter_weapon_id = wid if (job_id == "novice" and ItemDB.is_starter_weapon(wid)) else ""
	var old_max_hp := max_hp
	_inventory_updated()
	if max_hp != old_max_hp:
		hp_changed.emit(hp, max_hp)
	equipment_changed.emit(equipment_slots.duplicate(true))
	status_message.emit("已穿戴 %s" % EquipmentInstance.format_display_name(inst))
	return {
		"ok": true,
		"reason": "",
		"message": "",
		"slot": slot_key,
		"equipped": (equipment_slots[slot_key] as Dictionary).duplicate(true),
		"swapped": (previous as Dictionary).duplicate(true) if previous is Dictionary else {},
	}

func unequip_slot(slot_key: String) -> Dictionary:
	_ensure_equipment_slots()
	if not (slot_key in EquipmentInstance.SLOT_ORDER):
		return {"ok": false, "reason": "invalid_slot", "message": "無效的裝備部位"}
	var current := get_equipped_item(slot_key)
	if current.is_empty():
		return {"ok": false, "reason": "slot_empty", "message": "該裝備槽位目前為空"}
	var target_idx := _find_empty_movable_slot(true)
	if target_idx < 0:
		backpack_full.emit()
		status_message.emit("背包已滿，無法卸下裝備！")
		return {"ok": false, "reason": "inventory_full", "message": "背包已滿，無法卸下裝備！"}
	slots[target_idx] = current.duplicate(true)
	equipment_slots[slot_key] = null
	if slot_key == "weapon":
		starter_weapon_id = ""
	var old_max_hp := max_hp
	_inventory_updated()
	if max_hp != old_max_hp:
		hp_changed.emit(hp, max_hp)
	equipment_changed.emit(equipment_slots.duplicate(true))
	status_message.emit("已卸下 %s" % EquipmentInstance.format_display_name(current))
	return {
		"ok": true,
		"reason": "",
		"message": "",
		"slot": slot_key,
		"inventory_index": target_idx,
		"unequipped": slots[target_idx].duplicate(true),
	}

func apply_account_character(ch: Dictionary) -> void:
	character_name = str(ch.get("name", "冒險者"))
	account_job_id = str(ch.get("job_id", "novice"))
	var runtime_job := _account_job_to_runtime(account_job_id)
	var raw_eq: Variant = ch.get("equipment", {})
	equipment_slots = {}
	_ensure_equipment_slots()
	if raw_eq is Dictionary:
		for slot_key: String in EquipmentInstance.SLOT_ORDER:
			var eq_entry: Variant = (raw_eq as Dictionary).get(slot_key, null)
			if eq_entry is Dictionary and not (eq_entry as Dictionary).is_empty():
				var sanitized := EquipmentInstance.sanitize_instance(eq_entry as Dictionary)
				equipment_slots[slot_key] = sanitized if not sanitized.is_empty() else (eq_entry as Dictionary).duplicate(true)
	starter_weapon_id = ""
	var wpn_entry: Variant = equipment_slots.get("weapon", null)
	if runtime_job == "novice" and wpn_entry is Dictionary:
		var wid := str((wpn_entry as Dictionary).get("id", ""))
		if ItemDB.is_starter_weapon(wid):
			starter_weapon_id = wid
	var inv_raw: Variant = ch.get("inventory", [])
	var inv_slots: Array = (inv_raw as Array).duplicate(true) if inv_raw is Array else []
	restore_progress({
		"level": int(ch.get("level", 1)),
		"exp": int(ch.get("exp", 0)),
		"hp": int(ch.get("hp", MAX_HP)),
		"gold": int(ch.get("gold", 0)),
		"job_id": runtime_job,
		"job_tier": int(ch.get("job_tier", 1 if runtime_job != "novice" else 0)),
		"unlocked_skill_ids": ch.get("unlocked_skill_ids", []),
		"gender": str(ch.get("gender", "male")),
		"slots": inv_slots,
		"selected_slot": 0,
		"unspent_stat_points": int(ch.get("unspent_stat_points", 0)),
		"allocated_stats": ch.get("allocated_stats", {}),
	})
	equipment_changed.emit(equipment_slots.duplicate(true))
	auto_battle.load_from_save(ch.get("auto_battle", null), job_id)

## LOOT/AUTO: the ground-drop magnet asks before pulling a drop in (auto-pickup filters).
func allows_loot_magnet(drop: Node) -> bool:
	return auto_battle == null or auto_battle.allows_magnet(drop)

func export_account_character(base_ch: Dictionary) -> Dictionary:
	var out: Dictionary = base_ch.duplicate(true)
	if character_name != "":
		out["name"] = character_name
	out["gender"] = "female" if gender == "female" else "male"
	out["level"] = level
	out["exp"] = exp
	out["hp"] = maxi(1, hp)
	out["gold"] = maxi(0, gold)
	out["unspent_stat_points"] = maxi(0, unspent_stat_points)
	out["allocated_stats"] = allocated_stats.duplicate()
	var cloned := _clone_slots()
	var inv_out: Array = []
	for i in range(TOTAL_SLOTS):
		inv_out.append({} if i == 0 else cloned[i])
	out["inventory"] = inv_out
	var eq_out: Dictionary = {}
	var base_eq: Variant = base_ch.get("equipment", {})
	for slot_key: String in AccountSaveScript.EQUIPMENT_SLOTS:
		if equipment_slots.has(slot_key):
			var eq_val: Variant = equipment_slots[slot_key]
			eq_out[slot_key] = (eq_val as Dictionary).duplicate(true) if eq_val is Dictionary else null
		elif base_eq is Dictionary and (base_eq as Dictionary).has(slot_key):
			var base_val: Variant = (base_eq as Dictionary)[slot_key]
			eq_out[slot_key] = (base_val as Dictionary).duplicate(true) if base_val is Dictionary else null
		else:
			eq_out[slot_key] = null
	out["equipment"] = eq_out
	out["auto_battle"] = auto_battle.export_for_save()
	if _account_job_to_runtime(account_job_id) == job_id and account_job_id in AccountSaveScript.VALID_JOBS:
		out["job_id"] = account_job_id
	else:
		out["job_id"] = _runtime_job_to_account(job_id)
		account_job_id = str(out["job_id"])
	if str(out["job_id"]) == "novice":
		out["job_tier"] = 0
		out["unlocked_skill_ids"] = []
	else:
		out["job_tier"] = clampi(job_tier if job_tier > 0 else int(out.get("job_tier", 1)), 1, JobSystemScript.MAX_TIER)
		var sanitized := JobSystemScript.sanitize_job_state(str(out["job_id"]), int(out["job_tier"]), unlocked_skill_ids)
		out["unlocked_skill_ids"] = (sanitized["unlocked_skill_ids"] as Array[String]).duplicate()
	return out

func set_character(new_job_id: String, new_gender: String = "") -> void:
	leave_garden_bench()
	var jobs := PixelArt.get_character_jobs()
	job_id = new_job_id if new_job_id in jobs else "novice"
	if new_gender != "":
		gender = "female" if new_gender == "female" else "male"
	_attack_timer = 0.0
	_swing_timer = 0.0
	_swing_uses_body_attack = false
	_swing_arc_spawned = false
	_basic_combo_step = 0
	_basic_combo_reset_timer = 0.0
	_end_skill_swing()
	_sync_default_weapon_slot()
	_reset_skill_state()
	_reset_engine_skills()
	recalculate_stats()
	_apply_character_frames(true)
	inventory_changed.emit()
	appearance_changed.emit(job_id, gender, get_character_display_name())

func set_job(new_job_id: String) -> void:
	set_character(new_job_id, "")

func cycle_job() -> void:
	job_panel_requested.emit()

func toggle_gender() -> void:
	gender = "female" if gender == "male" else "male"
	var display_name := get_character_display_name()
	var meta: Dictionary = PixelArt.get_character_meta(job_id)
	if bool(meta.get("supports_gender", false)):
		_apply_character_frames(true)
		appearance_changed.emit(job_id, gender, display_name)
		status_message.emit("已切換角色外觀：%s" % display_name)
	else:
		appearance_changed.emit(job_id, gender, display_name)
		status_message.emit("%s為專屬統一外觀" % display_name)

func set_lantern_energy(energy_val: float) -> void:
	if _light != null:
		_light.energy = energy_val
		_light.visible = energy_val > 0.01

func reset_cell_tracking() -> void:
	_last_cell = Vector2i(-999, -999)

func trigger_jump() -> void:
	leave_garden_bench()
	if _is_dead or _jump_timer > 0.0:
		return
	if skill_executor != null and skill_executor.strike_locks_actions():
		return
	_attack_timer = 0.0
	_swing_timer = 0.0
	_swing_uses_body_attack = false
	_swing_arc_spawned = false
	_end_skill_swing()
	_jump_timer = JUMP_DURATION
	_play_anim("jump_" + _facing, 1.0, true)

func _play_anim(anim_name: String, speed_scale: float = 1.0, force_restart: bool = false) -> void:
	if _sprite == null or _sprite.sprite_frames == null:
		return
	if not _sprite.sprite_frames.has_animation(anim_name):
		return
	_sprite.speed_scale = speed_scale
	if force_restart or _sprite.animation != anim_name or not _sprite.is_playing():
		# Walk -> walk direction change: keep the stride phase instead of restarting at frame 0
		var keep_phase := not force_restart and _sprite.is_playing() \
			and String(_sprite.animation).begins_with("walk_") and anim_name.begins_with("walk_")
		var prev_frame: int = _sprite.frame
		var prev_progress: float = _sprite.frame_progress
		var prev_count: int = _sprite.sprite_frames.get_frame_count(_sprite.animation) if keep_phase else 0
		_sprite.play(anim_name)
		if keep_phase:
			var fc := _sprite.sprite_frames.get_frame_count(anim_name)
			if fc > 0 and fc == prev_count:
				_sprite.set_frame_and_progress(prev_frame, prev_progress)
			elif fc > 0 and prev_count > 0: # strides of different length: same share of the stride
				var at := (float(prev_frame) + prev_progress) / float(prev_count) * float(fc)
				_sprite.set_frame_and_progress(int(at) % fc, fposmod(at, 1.0))

const DIRS8: Array[String] = ["e", "se", "s", "sw", "w", "nw", "n", "ne"]

func _vec_to_dir8(v: Vector2) -> String:
	var oct: int = int(round(v.angle() / (PI * 0.25))) & 7
	return DIRS8[oct]

static func dir8_to_dir4(dir8: String) -> String:
	match dir8:
		"e", "ne", "se":
			return "e"
		"w", "nw", "sw":
			return "w"
		"n":
			return "n"
		_:
			return "s"

## Continuous aim vector -> nearest cardinal direction (exact 45 deg ties resolve horizontally).
static func vec_to_dir4(v: Vector2, fallback_dir8: String = "s") -> String:
	var length := v.length()
	if length <= 0.0001:
		return dir8_to_dir4(fallback_dir8)
	if absf(v.x) >= absf(v.y) - 0.00001 * length:
		return "e" if v.x >= 0.0 else "w"
	return "s" if v.y >= 0.0 else "n"

## 8-direction facing with a hysteresis band: keeps `current` while `v` stays within
## 22.5 deg + hysteresis of its center, so diagonal movement near a sector border does not flicker.
func _vec_to_dir8_sticky(v: Vector2, current: String) -> String:
	if v.length_squared() < 0.0001:
		return current
	var idx := DIRS8.find(current)
	if idx >= 0:
		var center := float(idx) * PI * 0.25
		var hyst := deg_to_rad(_get_move_tuning("facing_hysteresis_deg", DEFAULT_FACING_HYSTERESIS_DEG))
		if absf(angle_difference(center, v.angle())) <= PI * 0.125 + hyst:
			return current
	return _vec_to_dir8(v)

func _get_move_tuning(key: String, default_val: float) -> float:
	if _move_tuning.is_empty():
		var raw: Variant = GameConfig.get_value("world", "player_movement", {}) if GameConfig != null else {}
		_move_tuning = (raw as Dictionary).duplicate() if raw is Dictionary else {}
		_move_tuning["_loaded"] = true
	var val: Variant = _move_tuning.get(key, default_val)
	if typeof(val) == TYPE_INT or typeof(val) == TYPE_FLOAT:
		var f := float(val)
		if not is_nan(f) and not is_inf(f) and f >= 0.0:
			return f
	return default_val

func is_garden_seated() -> bool:
	return _garden_seated_sprite != null

func sit_on_garden_bench(seat_center: Vector2) -> bool:
	if _is_dead or ui_modal_open or transition_locked or _jump_timer > 0.0 or _swing_timer > 0.0:
		return false
	if skill_executor != null and (skill_executor.locks_movement() or skill_executor.strike_locks_actions()):
		return false
	var job := JobSystemScript.normalize_job_id(job_id)
	var pose := HdArt.sharp("res://assets/sky_city/royal/seated/%s_%s_sit.png" % [job, gender], "characters")
	if pose == null:
		return false
	clear_mouse_move_target()
	auto_battle.notify_manual_input()
	velocity = Vector2.ZERO
	_move_vel = Vector2.ZERO
	_knock_vel = Vector2.ZERO
	_facing = "s"
	if not is_garden_seated():
		_garden_seated_sprite = Sprite2D.new()
		_garden_seated_sprite.name = "GardenSeated"
		_garden_seated_sprite.z_index = 6
		add_child(_garden_seated_sprite)
		var seat_shadow := Sprite2D.new() # stays with the seat and goes when the sprite does
		seat_shadow.texture = _shadow.texture
		seat_shadow.position = Vector2(0, 37)
		seat_shadow.show_behind_parent = true
		_garden_seated_sprite.add_child(seat_shadow)
	_garden_seated_sprite.texture = pose
	_garden_seated_sprite.global_position = seat_center + Vector2(0, -12)
	_garden_seated_sprite.reset_physics_interpolation()
	_body_root.hide()
	_shadow.hide()
	_shadow_clone.hide()
	return true

func leave_garden_bench() -> void:
	if not is_garden_seated():
		return
	remove_child(_garden_seated_sprite)
	_garden_seated_sprite.queue_free()
	_garden_seated_sprite = null
	_body_root.show()
	_shadow.show()

## Teleport without the physics-interpolation smear and with the camera snapped to the new spot.
func teleport_to(world_pos: Vector2) -> void:
	leave_garden_bench()
	global_position = world_pos
	velocity = Vector2.ZERO
	_move_vel = Vector2.ZERO
	_knock_vel = Vector2.ZERO
	reset_physics_interpolation()
	var cam := get_node_or_null("Camera2D")
	if cam is Camera2D:
		(cam as Camera2D).reset_smoothing()
	stop_camera_shake()

func clear_mouse_move_target() -> void:
	_has_move_target = false
	_locked_target = null

func command_move_to(world_pos: Vector2) -> void:
	if _is_dead or ui_modal_open or transition_locked:
		return
	leave_garden_bench()
	_move_target = world_pos
	_has_move_target = true
	_locked_target = null

func command_attack_target(enemy: Node2D) -> void:
	if _is_dead or ui_modal_open or transition_locked:
		return
	if not is_instance_valid(enemy) or enemy.is_queued_for_deletion() or not enemy.is_inside_tree():
		return
	leave_garden_bench()
	_locked_target = weakref(enemy)
	_has_move_target = false

func get_primary_attack_range() -> float:
	var item_id := _get_displayed_weapon_id()
	var info := ItemDB.get_item(item_id)
	var spec: Dictionary = ItemDB.get_class_spec(job_id)
	var using_default_wpn := _is_using_default_weapon()
	if using_default_wpn and (bool(spec.get("ranged", false)) or bool(info.get("ranged", false))):
		return float(spec.get("projectile_range", 235.0))
	if using_default_wpn:
		return float(spec.get("reach", 62.0))
	return float(info.get("attack_range", 66.0))

func find_clickable_enemy_at(world_pos: Vector2, pick_radius: float = 28.0) -> Node2D:
	var best: Node2D = null
	var best_dist := pick_radius
	for node in get_tree().get_nodes_in_group("enemies"):
		if not (node is Node2D) or not is_instance_valid(node) or node.is_queued_for_deletion():
			continue
		var enemy := node as Node2D
		var dist := enemy.global_position.distance_to(world_pos)
		if dist <= best_dist:
			best_dist = dist
			best = enemy
	return best

func try_use_skill_slot(slot_id: String) -> bool:
	if _is_dead or ui_modal_open or transition_locked or InputCfg.is_text_input_focused(get_viewport()):
		return false
	leave_garden_bench()
	var normalized := slot_id.to_lower()
	if normalized == "q" and not uses_engine_q():
		# Legacy Q (novice 鼓舞衝刺, or Q taken out of runtime.engine_slots).
		if skill_executor != null and skill_executor.locks_movement():
			return false
		var sync_q := skill_executor != null and skill_executor.shadow_echoes("Q")
		if sync_q:
			_shadow_sync_depth += 1
		var used := try_use_active_skill()
		if sync_q:
			_shadow_sync_depth -= 1
		if used:
			skill_slot_triggered.emit("q")
			return true
		return false
	if normalized in ["q", "w", "e", "r"]:
		skill_slot_triggered.emit(normalized)
		return try_cast_engine_slot(normalized)
	return false

# ---------------------------------------------------------------------------------------------
# SK-CORE-01: engine job skills (W/E/R)
# ---------------------------------------------------------------------------------------------

func _reset_engine_skills() -> void:
	skill_caster.reset_all()
	skill_input_buffer.clear()
	if skill_executor != null:
		var held: Dictionary = skill_executor.get_channel_skill()
		skill_executor.reset()
		if not held.is_empty():
			skill_caster.start_cooldown(held) # a job change stops a held skill like any interruption
	skill_invincible_timer = 0.0
	_skill_leaping = false

func _is_warrior_v2() -> bool:
	return JobSystemScript.normalize_job_id(job_id) == "warrior" and SkillDataScript.is_warrior_v2_active()

## A menu stops the warrior's skill as it opens, not on the next tick: the pause menu has no next tick.
func _stop_warrior_v2_cast() -> void:
	skill_input_buffer.clear()
	if skill_executor != null and skill_executor.is_v2_casting():
		skill_executor.interrupt("ui")

## Leaving the window lets go of every key; that must not fire a charge (DEC-426).
func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT and skill_executor != null and skill_executor.is_v2_charging_by_key():
		_stop_warrior_v2_cast()

func get_engine_skill_id(slot_id: String) -> String:
	return SkillDataScript.get_skill_id_for_slot(job_id, slot_id)

## Q runs through the skill engine when Q is an engine slot and this job has a Q skill in
## skills_config.json; otherwise (novice) the legacy ItemDB active skill stays on Q.
func uses_engine_q() -> bool:
	return SkillDataScript.is_engine_slot("Q") and not get_engine_skill_id("Q").is_empty()

## The job's 0-tier basic-attack skill (SK-DRU-01 魔法彈 / SK-MAG-01 冰霜彈), or {} if none.
func get_basic_attack_skill() -> Dictionary:
	var bid := JobSystemScript.get_basic_skill_id(JobSystemScript.normalize_job_id(job_id))
	if bid.is_empty():
		return {}
	var skill := SkillDataScript.get_skill(bid)
	if skill.is_empty() or SkillDataScript.get_behaviour(skill) != "ranged_projectile":
		return {}
	return skill

func _on_basic_skill_hit(enemy: Node, _res: Dictionary, skill: Dictionary) -> void:
	if skill_executor != null and enemy is Node2D:
		skill_executor.apply_basic_on_hit(skill, enemy as Node2D)

func get_skill_aim_point() -> Vector2:
	if skill_aim_override != Vector2.INF:
		return skill_aim_override
	if not is_inside_tree():
		return Vector2.INF
	return get_global_mouse_position()

## The weapon that drives skills is the equipped weapon (or the job's default weapon), whatever
## hotbar slot is selected, so holding a potion never blocks a skill.
func get_skill_weapon_check() -> Dictionary:
	var eq := get_equipped_item("weapon")
	var wid := str(eq.get("id", "")) if not eq.is_empty() else get_default_weapon_id(job_id)
	var info := ItemDB.get_item(wid)
	var chk := JobSystemScript.validate_weapon_equip(job_id, job_tier, info)
	if not bool(chk.get("ok", false)):
		return {"ok": false, "message": "需裝備%s專屬武器才能施放技能" % get_character_display_name()}
	return {"ok": true, "message": ""}

func get_skill_cast_context(skill: Dictionary) -> Dictionary:
	var wchk := get_skill_weapon_check()
	var sid := str(skill.get("id", ""))
	return {
		"job_id": job_id,
		"job_tier": job_tier,
		"unlocked_skill_ids": unlocked_skill_ids,
		"dead": _is_dead,
		"input_locked": ui_modal_open or transition_locked,
		"weapon_ok": bool(wchk.get("ok", false)),
		"weapon_message": str(wchk.get("message", "")),
		"live_summons": skill_executor.count_live_summons(sid) if skill_executor != null else 0,
	}

## The key of a skill slot is down now (auto-battle and tests hold it through `skill_hold_override`).
func is_skill_slot_held(slot_id: String) -> bool:
	return skill_hold_override or Input.is_action_pressed("skill_" + slot_id.to_lower())

func is_super_armor() -> bool:
	return skill_executor != null and skill_executor.is_super_armor()

func try_cast_engine_slot(slot_id: String, automatic := false, aim_override_point := Vector2.INF) -> bool:
	var slot := slot_id.to_upper()
	if slot == "W" and skill_executor.is_spinning():
		return not automatic and skill_executor.request_spin_stop()
	if not automatic and skill_executor.request_channel_stop(slot):
		return true
	var sid := get_engine_skill_id(slot)
	if sid.is_empty():
		var tier := SkillDataScript.get_slot_tier(slot)
		status_message.emit("【%s】技能需完成%s後解鎖" % [slot, JobSystemScript.get_tier_name(tier)])
		return false
	var skill := SkillDataScript.get_skill(sid)
	var aim := aim_override_point if aim_override_point != Vector2.INF else get_skill_aim_point()
	if aim == Vector2.INF:
		aim = global_position + _facing_vector() * 80.0
	var chk := skill_caster.check_cast(skill, get_skill_cast_context(skill))
	if not bool(chk.get("ok", false)):
		if not automatic and aim_override_point == Vector2.INF and _is_warrior_v2() and str(chk.get("reason", "")) == "cast_lock":
			skill_input_buffer.push_skill(slot, aim, _facing_vector(), SkillDataScript.rt_float("input_buffer_sec", 0.12))
			return false
		var msg := str(chk.get("message", ""))
		if msg != "":
			status_message.emit(msg)
		return false
	if skill_executor.strike_locks_actions():
		if not automatic and aim_override_point == Vector2.INF and _is_warrior_v2():
			skill_input_buffer.push_skill(slot, aim, _facing_vector(), SkillDataScript.rt_float("input_buffer_sec", 0.12))
		return false
	var res: Dictionary = skill_executor.execute(skill, aim, automatic)
	if not bool(res.get("ok", false)):
		var fail_msg := str(res.get("message", ""))
		if fail_msg != "":
			status_message.emit(fail_msg)
		return false
	_basic_combo_step = 0
	_basic_combo_reset_timer = 0.0
	if not bool(res.get("deferred_commit", false)):
		skill_caster.commit_cast(skill, bool(res.get("is_recast", false)))
	var ok_msg := str(res.get("message", ""))
	if ok_msg != "":
		status_message.emit(ok_msg)
	engine_skill_cast.emit(slot.to_lower(), sid)
	return true

## HUD snapshot for one engine slot.
func get_engine_slot_state(slot_id: String) -> Dictionary:
	var slot := slot_id.to_upper()
	var sid := get_engine_skill_id(slot)
	var out := {
		"slot": slot,
		"skill_id": sid,
		"name": "",
		"unlocked": false,
		"state": "locked",
		"cd_remaining": 0.0,
		"cd_total": 0.0,
		"live_summons": 0,
		"unlock_level": 0,
		"tier_name": JobSystemScript.get_tier_name(SkillDataScript.get_slot_tier(slot)),
	}
	var tier := SkillDataScript.get_slot_tier(slot)
	var levels := JobSystemScript.get_tier_levels()
	if tier >= 1 and tier <= levels.size():
		out["unlock_level"] = levels[tier - 1]
	if sid.is_empty():
		return out
	var skill := SkillDataScript.get_skill(sid)
	if SkillDataScript.is_disabled(skill):
		out["state"] = "disabled"
		return out
	out["name"] = str(skill.get("name", sid))
	out["cooldown_sec"] = float(skill.get("cooldown_sec", 0.0))
	out["unlocked"] = unlocked_skill_ids.has(sid)
	if not bool(out["unlocked"]):
		return out
	out["state"] = skill_caster.get_state(sid)
	out["cd_remaining"] = skill_caster.get_cooldown_remaining(sid)
	out["cd_total"] = skill_caster.get_cooldown_total(sid)
	if skill_caster.has_recast(sid):
		var rec: Dictionary = skill_caster.get_recast(sid)
		out["recast_remaining"] = float(rec.get("remaining", 0.0))
		out["recast_total"] = float(rec.get("total", 0.0))
		out["recast_name"] = str(rec.get("name", ""))
		out["recast_icon_id"] = str(rec.get("icon_id", ""))
	out["max_summons"] = int(SkillDataScript.get_mech_float(skill, "max_alive", 0.0))
	out["live_summons"] = skill_executor.count_live_summons(sid) if skill_executor != null else 0
	if skill_executor != null and sid == skill_executor.shadow_skill_id and skill_executor.shadow_left > 0.0:
		out["buff_remaining"] = skill_executor.shadow_left
	return out

func _tick_engine_skills(delta: float) -> void:
	skill_caster.tick(delta)
	skill_input_buffer.tick(delta)
	if skill_invincible_timer > 0.0:
		skill_invincible_timer = maxf(0.0, skill_invincible_timer - delta)
	if skill_executor == null:
		return
	if ui_modal_open or transition_locked:
		skill_input_buffer.clear()
		skill_executor.interrupt_strike() # before the tick, so it cannot land under an opened UI
		if skill_executor.is_spinning() or skill_executor.is_leaping() or skill_executor.is_v2_dashing() or skill_executor.is_v2_thunder_blade():
			skill_executor.interrupt("ui")
	var hold := false
	var ch_slot := skill_executor.get_channel_slot()
	if ch_slot != "":
		hold = skill_hold_override or Input.is_action_pressed("skill_" + ch_slot.to_lower())
	var move_pressed := false
	if not ui_modal_open and not transition_locked and not _is_dead:
		move_pressed = Input.get_vector("move_left", "move_right", "move_up", "move_down").length() > 0.1 or _has_move_target
	skill_executor.physics_tick(delta, hold, move_pressed)
	if skill_input_buffer.has_entry() and not _is_dead and not ui_modal_open and not transition_locked \
			and not skill_executor.locks_movement() and not skill_executor.strike_locks_actions() \
			and skill_caster._cast_lock <= 0.0:
		var buffered := skill_input_buffer.consume()
		if str(buffered.get("kind", "")) == "skill":
			try_cast_engine_slot(str(buffered.get("slot", "")), false, buffered.get("aim_world", Vector2.INF))
		elif str(buffered.get("kind", "")) == "basic" and _action_cd <= 0.0:
			_do_primary_action(buffered.get("aim_world", global_position + _facing_vector() * 60.0))
	_update_shadow_clone(delta)

func apply_enemy_slow(ratio: float, sec: float) -> void:
	if _is_dead or sec <= 0.0:
		return
	if has_skill_invincibility():
		_float_message("無敵", Color("#fde68a"), 15)
		return
	if is_super_armor():
		_float_message("霸體", Color("#fde68a"), 15)
		return
	enemy_slow_ratio = clampf(ratio, 0.0, 0.9)
	enemy_slow_timer = sec
	_float_message("緩速", Color("#c084fc"), 15)

## Scene change (called by main before the new map loads): stop multi-frame skills, dismiss summons.
func on_scene_changing() -> void:
	leave_garden_bench()
	auto_battle.on_scene_changing()
	base_shield.refill(false)
	enemy_slow_timer = 0.0
	skill_input_buffer.clear()
	if skill_executor != null:
		skill_executor.interrupt("scene_change")
	stop_skill_swing()

func deal_skill_tick_damage(enemy: Node, mult: float, _kind: String = "", _skill_id: String = "") -> void:
	if skill_executor != null and enemy is Node2D:
		skill_executor.tick_damage(enemy as Node2D, mult)

func play_skill_pose(dir: Vector2, anim_speed: float = 1.3) -> void:
	if dir.length() > 0.01:
		_facing = _vec_to_dir8(dir)
	_start_weapon_swing()
	_swing_uses_body_attack = true
	_swing_arc_spawned = false
	_swing_aim_dir = dir if dir.length() > 0.01 else _facing_vector()
	_play_anim("attack_" + _facing, anim_speed, true)

## Body swing of a wind-up skill: the strike frame `hit_frame` shows exactly at `hit_sec`, the rest
## of the swing lasts until `end_sec`. `clip` is the skill's own animation; directions or weapons
## without that art play the attack swing.
func play_skill_swing(dir: Vector2, hit_sec: float, end_sec: float, hit_frame: int, clip: String = "", clip_hit_frame: int = 0, clip_hit_hold: float = 0.0, blow: DelayedHit = null, clip_4dir: bool = false) -> void:
	_skill_swing_clip_hold = clip_hit_hold
	_jump_timer = 0.0
	_begin_timed_swing(dir, hit_sec, end_sec, hit_frame, clip, clip_hit_frame, blow, [], clip_4dir)
	_swing_arc_spawned = true # the skill draws its own VFX, never a basic-attack arc

## Body swing of a skill that names the frame for every moment: `keys` = [[sec, frame], ...], played
## on `clock` until `end_sec`. `clip` is the skill's own body animation (falls back to attack_<dir>),
## timed by `clip_keys` when given; `clip_4dir` plays it in the nearest of e/w/n/s.
func play_skill_frames(dir: Vector2, end_sec: float, keys: Array, clock: DelayedHit, clip: String = "", clip_keys: Array = [], clip_4dir: bool = false) -> void:
	_jump_timer = 0.0
	_begin_timed_swing(dir, clock.hit_sec, end_sec, DelayedHit.basic_contact_frame(), clip, 0, clock, keys, clip_4dir, clip_keys)
	_swing_arc_spawned = true # the skill draws its own slash

## Fading copy of the body where it stands now.
func leave_afterimage(tint: Color) -> void:
	if _sprite == null or _sprite.sprite_frames == null or not is_instance_valid(get_parent()):
		return
	var ghost := Sprite2D.new()
	ghost.texture = _sprite.sprite_frames.get_frame_texture(_sprite.animation, _sprite.frame)
	ghost.flip_h = _sprite.flip_h
	ghost.offset = _sprite.offset
	ghost.centered = _sprite.centered
	ghost.z_index = 3
	ghost.modulate = Color(tint, 0.6)
	ghost.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	get_parent().add_child(ghost)
	ghost.global_transform = _sprite.global_transform
	var tw := ghost.create_tween()
	tw.tween_property(ghost, "modulate:a", 0.0, 0.25)
	tw.tween_callback(ghost.queue_free)

func _begin_timed_swing(dir: Vector2, hit_sec: float, end_sec: float, hit_frame: int, clip: String = "", clip_hit_frame: int = 0, blow: DelayedHit = null, keys: Array = [], clip_4dir: bool = false, clip_keys: Array = []) -> void:
	var prev_facing := _facing
	_attack_timer = 0.0
	play_skill_pose(dir)
	_swing_blow = blow
	_swing_serial += 1
	_swing_duration = maxf(0.05, end_sec)
	_swing_timer = _swing_duration
	_skill_swing_hit = hit_sec
	_skill_swing_frame = hit_frame
	_skill_swing_clip = clip
	_skill_swing_clip_dir = vec_to_dir4(dir, prev_facing) if (clip != "" and clip_4dir) else ""
	_skill_swing_clip_frame = clip_hit_frame
	_skill_swing_keys = keys
	_skill_swing_clip_keys = clip_keys
	if _jump_timer <= 0.0:
		_show_skill_swing_frame()

func begin_skill_spin() -> void:
	_attack_timer = 0.0
	_swing_timer = 0.0
	_swing_uses_body_attack = false
	_swing_arc_spawned = false
	_jump_timer = 0.0
	_end_skill_swing()
	_show_spin_pose(skill_executor.get_spin_pose())

## Fist positions of the slam art shown now ({} when this direction or weapon has no such art).
func get_slam_fist(skill_id: String) -> Dictionary:
	if _sprite == null or _sprite.sprite_frames == null or _skill_swing_clip == "" \
			or not _sprite.sprite_frames.has_animation("%s_%s" % [_skill_swing_clip, _facing]):
		return {}
	return SkillVfxScript.get_fist_points(skill_id, gender, _facing)

## Body of a timed spin: <clip>ready_<dir> -> <clip>_<dir> for each of the 8 directions ->
## <clip>end_<dir>. A direction or gender without that art shows the matching moment of the normal
## sword swing.
func _show_spin_pose(pose: Dictionary) -> void:
	if pose.is_empty() or _sprite == null or _sprite.sprite_frames == null:
		return
	_facing = str(pose["dir"])
	var phase := str(pose["phase"])
	if phase == "spin" and pose.has("idx12"):
		var anim12 := "%s12_%d" % [pose["clip"], int(pose["idx12"])]
		if _sprite.sprite_frames.has_animation(anim12):
			_play_anim(anim12, 0.0)
			_sprite.set_frame_and_progress(0, 0.0)
			return
	var anim := "%s%s_%s" % [pose["clip"], "" if phase == "spin" else phase, _facing]
	if _sprite.sprite_frames.has_animation(anim):
		var n := _sprite.sprite_frames.get_frame_count(anim)
		_play_anim(anim, 0.0)
		_sprite.set_frame_and_progress(mini(n - 1, int(float(pose["k"]) * n)), 0.0)
		return
	anim = "attack_" + _facing
	_play_anim(anim, 0.0)
	if _sprite.animation == anim:
		var last := _sprite.sprite_frames.get_frame_count(anim) - 1
		_sprite.set_frame_and_progress(mini(last, {"ready": 1, "spin": DelayedHit.basic_contact_frame(), "end": last}[phase]), 0.0)

## True when the armed set has the skill's own body clip `<clip>_<dir>`.
func has_skill_clip(clip: String, dir: String) -> bool:
	return clip != "" and _sprite != null and _sprite.sprite_frames != null and _sprite.sprite_frames.has_animation("%s_%s" % [clip, dir])

## Way the body faces in the 4-direction skill clip shown now (ZERO when none is shown).
func skill_clip_facing() -> Vector2:
	if _skill_swing_clip_dir == "" or _sprite == null or _sprite.animation != "%s_%s" % [_skill_swing_clip, _skill_swing_clip_dir]:
		return Vector2.ZERO
	return {"e": Vector2.RIGHT, "w": Vector2.LEFT, "n": Vector2.UP, "s": Vector2.DOWN}[_skill_swing_clip_dir]

func _swing_elapsed() -> float:
	return _swing_blow.t if _swing_blow != null else _swing_duration - _swing_timer

func _show_skill_swing_frame() -> void:
	if _sprite == null or _sprite.sprite_frames == null:
		return
	var clip_dir := _skill_swing_clip_dir if _skill_swing_clip_dir != "" else _facing
	var clip_anim := "%s_%s" % [_skill_swing_clip, clip_dir]
	var has_clip := _skill_swing_clip != "" and _sprite.sprite_frames.has_animation(clip_anim)
	if not _skill_swing_keys.is_empty():
		var key_anim := clip_anim if has_clip else "attack_" + _facing
		var keys := _skill_swing_clip_keys if has_clip and not _skill_swing_clip_keys.is_empty() else _skill_swing_keys
		var other := keyed_clip(keys, _swing_elapsed()) if has_clip else ""
		if other != "" and _sprite.sprite_frames.has_animation("%s_%s" % [other, clip_dir]):
			key_anim = "%s_%s" % [other, clip_dir]
		_play_anim(key_anim, 0.0)
		if _sprite.animation != key_anim:
			return
		var key_count := _sprite.sprite_frames.get_frame_count(key_anim)
		_sprite.set_frame_and_progress(mini(keyed_frame(keys, _swing_elapsed()), key_count - 1), 0.0)
		return
	if has_clip:
		_play_anim(clip_anim, 0.0)
		_sprite.set_frame_and_progress(_skill_clip_frame_at(clip_anim, _swing_elapsed()), 0.0)
		_sync_basic_combo_vfx()
		return
	var anim := "attack_" + _facing
	_play_anim(anim, 0.0)
	if _sprite.animation != anim:
		return
	var count := _sprite.sprite_frames.get_frame_count(anim)
	_sprite.set_frame_and_progress(DelayedHit.swing_frame(_swing_elapsed(), _skill_swing_hit, _swing_duration, _skill_swing_frame, count), 0.0)

## Frame of a skill clip at `t` seconds. The clip keeps its own frame times, stretched on each side
## of the hit so that its hit frame always starts at `_skill_swing_hit` and it ends with the swing.
## `_skill_swing_clip_hold` > 0 keeps the hit frame that long and squeezes the frames after it.
func _skill_clip_frame_at(anim: String, t: float) -> int:
	var sf := _sprite.sprite_frames
	var count := sf.get_frame_count(anim)
	var hit_frame := clampi(_skill_swing_clip_frame, 0, count - 1)
	var after := t >= _skill_swing_hit - 0.0001
	var first := hit_frame if after else 0
	var last := count - 1 if after else maxi(0, hit_frame - 1)
	var from := _skill_swing_hit if after else 0.0
	if after and _skill_swing_clip_hold > 0.0 and hit_frame < last:
		if t < from + _skill_swing_clip_hold - 0.0001:
			return hit_frame
		first += 1
		from += _skill_swing_clip_hold
	var total := 0.0
	for i in range(first, last + 1):
		total += sf.get_frame_duration(anim, i)
	var span := _swing_duration - from if after else _skill_swing_hit
	var left := (t - from) / maxf(0.001, span) * total + 0.001
	for i in range(first, last):
		left -= sf.get_frame_duration(anim, i)
		if left < 0.0:
			return i
	return last

## True from the start of a wind-up skill, timed spin or melee basic attack to the end of its swing.
func is_skill_swinging() -> bool:
	return (skill_executor != null and skill_executor.is_spinning()) or _skill_swing_hit >= 0.0 and _swing_timer > 0.0

## Ends the body swing of a skill now (a charge or hold stopped before its motion finished).
func stop_skill_swing() -> void:
	_swing_timer = 0.0
	_swing_uses_body_attack = false
	_swing_arc_spawned = false
	_end_skill_swing()

func _in_combo_finisher_pose() -> bool:
	var anim := _combo_rest_anim if _combo_rest_anim != "" else (String(_sprite.animation) if _swing_timer > 0.0 and _sprite != null else "")
	return anim.begins_with("combo3_")

func _start_combo_rest(clip: String, dir: String) -> void:
	if not has_skill_clip("comboend", dir) or not has_skill_clip(clip, dir):
		return
	_combo_rest_anim = "%s_%s" % [clip, dir]
	_combo_rest_dir = dir
	_combo_rest_t = 0.0

func _clear_combo_rest() -> void:
	_combo_rest_anim = ""

## Keeps the last slash pose for a moment, then lowers the sword. A short chase after a pushed target
## keeps the pose (steps after it) instead of flickering into the walk; the player's own movement ends it.
func _tick_combo_rest(delta: float, wants_move: bool) -> void:
	if _combo_rest_anim == "":
		return
	var hold := DelayedHit.combo_flow_value("rest_hold_sec")
	if wants_move:
		if not _is_short_chase() or _combo_rest_t >= DelayedHit.combo_flow_value("chase_hold_sec"):
			_clear_combo_rest()
			return
		_combo_rest_t += delta
		return
	if _locked_target != null and _action_cd > 0.0:
		_combo_rest_t = minf(_combo_rest_t, hold) # the next slash is about to start
		return
	_combo_rest_t += delta
	if _combo_rest_t >= hold + DelayedHit.combo_flow_value("rest_end_sec"):
		_clear_combo_rest()

func _is_short_chase() -> bool:
	return _chase_gap <= DelayedHit.combo_flow_value("chase_hold_px")

func _show_combo_rest() -> void:
	var sf := _sprite.sprite_frames
	var past := _combo_rest_t - DelayedHit.combo_flow_value("rest_hold_sec")
	var ending := past > 0.0 and _chase_gap == INF
	var anim := "comboend_" + _combo_rest_dir if ending else _combo_rest_anim
	if sf == null or not sf.has_animation(anim):
		_clear_combo_rest()
		return
	_play_anim(anim, 0.0)
	var count := sf.get_frame_count(anim)
	var k := past / maxf(0.01, DelayedHit.combo_flow_value("rest_end_sec"))
	_sprite.set_frame_and_progress(clampi(int(k * count), 0, count - 1) if ending else count - 1, 0.0)

func _sync_basic_combo_vfx() -> void:
	if is_instance_valid(_basic_combo_vfx) and _sprite != null:
		_basic_combo_vfx.call("show_frame", _basic_combo_vfx_offset + _sprite.frame)

func _clear_basic_combo_vfx() -> void:
	if is_instance_valid(_basic_combo_vfx):
		_basic_combo_vfx.queue_free()
	_basic_combo_vfx = null
	_basic_combo_vfx_offset = 0

func _end_skill_swing() -> void:
	_clear_basic_combo_vfx()
	_clear_combo_rest()
	if _skill_swing_hit >= 0.0:
		_skill_swing_hit = -1.0
		_swing_blow = null
		_skill_swing_clip = ""
		_skill_swing_clip_dir = ""
		_skill_swing_keys = []
		_skill_swing_clip_keys = []
		_sprite.stop() # rewinds, so a basic attack in the same direction starts at frame 0

func _face_dir(dir: Vector2) -> void:
	if dir.length() > 0.01:
		_facing = _vec_to_dir8(dir)

## The height of the leap is the skill's lift track (skills_config motion), not the jump timer.
func begin_skill_leap(dir: Vector2, _duration: float) -> void:
	_skill_leaping = true
	_face_dir(dir)
	clear_mouse_move_target()
	_jump_timer = 0.0
	_play_anim("jump_" + _facing, 1.0, true)

func end_skill_leap() -> void:
	_skill_leaping = false
	_jump_timer = 0.0

## Skill motion of this physics step: body `lift` px up, `squash` scale and `lean` radians around the
## feet, `vel` added to the walking velocity (MOTION-1, skill_motion.gd).
func apply_skill_motion(lift: float, squash: Vector2, lean: float, vel: Vector2) -> void:
	_body_lift = lift
	_body_root.position = Vector2(0.0, -lift)
	_body_root.scale = squash
	_body_root.rotation = lean
	_skill_motion_vel = vel

func reset_skill_motion() -> void:
	_body_lift = 0.0
	_skill_motion_vel = Vector2.ZERO
	_body_root.position = Vector2.ZERO
	_body_root.scale = Vector2.ONE
	_body_root.rotation = 0.0

func set_skill_facing(dir8: String) -> void:
	_facing = dir8

## Camera shake of `amp` px that dies down over `sec`. A new shake replaces a weaker one.
func shake_camera(amp: float, sec: float, hz: float) -> void:
	if amp <= 0.0 or sec <= 0.0:
		return
	if _shake_left > 0.0 and _shake_amp * _shake_left / _shake_sec > amp:
		return
	_shake_amp = amp
	_shake_sec = sec
	_shake_left = sec
	_shake_hz = hz

func stop_camera_shake() -> void:
	_shake_left = 0.0
	var cam := get_node_or_null("Camera2D") as Camera2D
	if cam != null:
		cam.offset = Vector2.ZERO

func _tick_camera_shake(delta: float) -> void:
	if _shake_left <= 0.0:
		return
	_shake_left = maxf(0.0, _shake_left - delta)
	var cam := get_node_or_null("Camera2D") as Camera2D
	if cam == null:
		return
	var t := (_shake_sec - _shake_left) * _shake_hz * TAU
	# Whole world units, so the pixel camera's snapped scroll stays sharp (DEC-350).
	cam.offset = (Vector2(sin(t), cos(t * 1.37)) * _shake_amp * (_shake_left / _shake_sec)).round()

func grant_skill_invincible(sec: float) -> void:
	if sec > 0.0 and is_finite(sec) and not _is_dead:
		skill_invincible_timer = maxf(skill_invincible_timer, sec)

func has_skill_invincibility() -> bool:
	return skill_invincible_timer > 0.0 or (skill_executor != null and skill_executor.ninja_guarded())

func receive_skill_heal(amount: int) -> int:
	if _is_dead or amount <= 0:
		return 0
	var before := hp
	hp = mini(max_hp, hp + amount)
	if not computed_stats.is_empty():
		computed_stats["hp"] = hp
	if hp != before:
		hp_changed.emit(hp, max_hp)
	return hp - before

func get_shadow_buff_left() -> float:
	return skill_executor.shadow_left if skill_executor != null else 0.0

func _update_shadow_clone(delta: float) -> void:
	if is_garden_seated():
		return
	if job_id == "ninja":
		_shadow_clone.visible = false
		return
	_shadow_tick += 1
	if _shadow_clone == null:
		return
	var active := skill_executor != null and skill_executor.shadow_left > 0.0 and not _is_dead and _sprite != null and _sprite.sprite_frames != null
	_shadow_clone.visible = active
	if not active:
		_shadow_trail.clear()
		_shadow_chase_dir = ""
		return
	if _shadow_clone.sprite_frames != _sprite.sprite_frames:
		_shadow_clone.sprite_frames = _sprite.sprite_frames
		_shadow_trail.clear()
	if ui_modal_open or transition_locked:
		_shadow_trail.clear() # its blows are gone too
	_shadow_clock += delta
	_shadow_trail.append([_shadow_clock, _sprite.animation, _sprite.frame])
	var since := _shadow_clock - SkillDataScript.rt_float("shadow.hit_delay_sec", 0.1) + DelayedHit.TIME_EPS
	while _shadow_trail.size() > 1 and float(_shadow_trail[1][0]) <= since:
		_shadow_trail.pop_front()
	# Follows the body at once, except for attacks: those it repeats a moment later.
	var pose: Array = _shadow_trail.back()
	var cur_anim := String(pose[1])
	var old_anim := String(_shadow_trail[0][1])
	for echoed: String in ["attack_", "shuriken_", "doublestrike_"]:
		if cur_anim.begins_with(echoed) or old_anim.begins_with(echoed):
			pose = _shadow_trail[0]
			break
	if _shadow_chase_dir != "":
		var chase_anim := "%s_%s" % [skill_executor.shadow_clip, _shadow_chase_dir]
		if _shadow_chase_t < skill_executor.shadow_clip_sec and _sprite.sprite_frames.has_animation(chase_anim):
			pose = [_shadow_clock, chase_anim, keyed_frame(skill_executor.shadow_clip_frames, _shadow_chase_t)]
			_shadow_chase_t += delta
		else:
			_shadow_chase_dir = ""
	if _shadow_clone.animation != pose[1]:
		_shadow_clone.animation = pose[1]
	_shadow_clone.frame = int(pose[2])
	_shadow_clone.flip_h = _sprite.flip_h
	_shadow_clone.scale = _sprite.scale
	var back := -_facing_vector() * SkillDataScript.rt_float("shadow.offset_px", 22.0)
	_shadow_clone.position = _sprite.position + Vector2(back.x, back.y * 0.6)
	var shown := clampf(skill_executor.shadow_age / maxf(0.01, SkillDataScript.rt_float("shadow.fade_in_sec", 0.12)), 0.0, 1.0)
	_shadow_clone.modulate = Color(0.22, 0.18, 0.42, SkillDataScript.rt_float("shadow.alpha", 0.55) * shown)

## Frame of [[sec, frame], ...] shown `t` seconds in.
static func keyed_frame(keys: Array, t: float) -> int:
	var shown := 0
	for key: Array in keys:
		if t >= float(key[0]) - DelayedHit.TIME_EPS:
			shown = int(key[1])
	return shown

## Clip of [[sec, frame, clip], ...] shown `t` seconds in: a key's third entry names another body
## clip of the same direction to take that frame from ("" = the skill's own clip).
static func keyed_clip(keys: Array, t: float) -> String:
	var shown := ""
	for key: Array in keys:
		if t >= float(key[0]) - DelayedHit.TIME_EPS:
			shown = str(key[2]) if key.size() > 2 else ""
	return shown

## SK-NIN-02 (DEC-346): the shadow leaps toward `dir` in its own e/w/n/s clip, with its smoky
## background and afterimages following it. Its blow lands shadow.hit_delay_sec later, on the
## clip's strike frame. False (old look, nothing drawn) when the clip or any of its layers is missing.
## The first call in a tick decides; later calls that tick (more enemies hit by the same blow)
## get the same answer and start no second leap.
func begin_shadow_chase(dir: Vector2) -> bool:
	if skill_executor == null or _shadow_clone == null or _sprite == null or _sprite.sprite_frames == null:
		return false
	if _shadow_look_tick == _shadow_tick:
		return _shadow_look
	var d := vec_to_dir4(dir, _facing)
	var sid := skill_executor.shadow_skill_id
	_shadow_look_tick = _shadow_tick
	_shadow_look = skill_executor.has_polish(sid, skill_executor.shadow_clip, d, ["back", "ghost", "hit"])
	if not _shadow_look:
		return false
	_shadow_chase_t = 0.0
	_shadow_chase_dir = d
	var follow := {"follow": _shadow_clone}
	skill_executor.play_body_art(sid, "ghost", "ghost_%s_%s" % [gender, d], _shadow_clone.global_position, follow)
	skill_executor.play_body_art(sid, "back", "back_" + d, _shadow_clone.global_position, follow)
	return true

## Runs `act`, whose hits the shadow repeats if the buff is up right now and covers `slot`.
func with_shadow_echo(slot: String, act: Callable) -> void:
	var echoed := skill_executor != null and skill_executor.shadow_echoes(slot)
	if echoed:
		_shadow_sync_depth += 1
	act.call()
	if echoed:
		_shadow_sync_depth -= 1

## SK-NIN-02: while the shadow buff is up, basic attacks and Q are echoed by the shadow for
## `shadow_damage_ratio` of the damage that actually landed.
func _queue_shadow_hit(enemy: Node, landed_damage: int, is_crit: bool, knockback: Vector2) -> void:
	if skill_executor == null or skill_executor.shadow_left <= 0.0 or landed_damage <= 0 or not is_inside_tree():
		return
	var dmg := maxi(1, int(floor(float(landed_damage) * skill_executor.shadow_ratio)))
	var enemy_ref: WeakRef = weakref(enemy)
	var delay := SkillDataScript.rt_float("shadow.hit_delay_sec", 0.1)
	# Each chase keeps its own look: the polished hit flash only follows a polished leap.
	var polished := enemy is Node2D and begin_shadow_chase((enemy as Node2D).global_position - global_position)
	var apply := func() -> void:
		var e: Variant = enemy_ref.get_ref()
		if e == null or not is_instance_valid(e) or (e as Node).is_queued_for_deletion() or int((e as Node).get("hp")) <= 0:
			return
		if _is_dead:
			return
		if (e as Node).has_method("get_combat_stats") and bool((e as Node).get_combat_stats(level).get("invincible", false)):
			HitFeedback.show_text(e as Node2D, world_ref, "無敵", Color("#38bdf8"))
			return
		HitFeedback.echo_look = true
		(e as Node).take_damage(dmg, knockback * 0.3, is_crit, self)
		HitFeedback.echo_look = false
		if polished:
			skill_executor.play_body_art(skill_executor.shadow_skill_id, "hit", "hit", (e as Node2D).global_position + Vector2(0, -12))
	if delay <= 0.0:
		apply.call()
	else:
		skill_executor.queue_shadow_hit(delay, apply)

func _unhandled_input(event: InputEvent) -> void:
	if _is_dead or ui_modal_open or transition_locked or InputCfg.is_text_input_focused(get_viewport()):
		return
	if event is InputEventMouseButton and event.pressed:
		if event.button_index == MOUSE_BUTTON_LEFT:
			var click_world: Vector2 = get_canvas_transform().affine_inverse() * event.position
			auto_battle.notify_manual_input()
			var clicked_enemy := find_clickable_enemy_at(click_world)
			if clicked_enemy != null:
				command_attack_target(clicked_enemy)
				if global_position.distance_to(clicked_enemy.global_position) <= get_primary_attack_range() and _action_cd <= 0.0:
					_do_primary_action(clicked_enemy.global_position)
			else:
				command_move_to(click_world)
			get_viewport().set_input_as_handled()
			return
		if event.button_index == MOUSE_BUTTON_WHEEL_UP:
			select_slot((selected_slot - 1 + HOTBAR_SLOTS) % HOTBAR_SLOTS)
			return
		if event.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			select_slot((selected_slot + 1) % HOTBAR_SLOTS)
			return
	if event is InputEventKey and event.pressed and not event.echo:
		var kc: int = event.keycode
		if kc >= KEY_1 and kc <= KEY_8:
			select_slot(kc - KEY_1)
			get_viewport().set_input_as_handled()
			return
	if not (event is InputEventMouseButton) and not event.is_echo():
		if event.is_action_pressed("secondary_action"):
			_do_secondary_action()
			get_viewport().set_input_as_handled()
			return
		if event.is_action_pressed("jump"):
			trigger_jump()
			get_viewport().set_input_as_handled()
			return
		if event.is_action_pressed("skill_q") or event.is_action_pressed("use_active_skill"):
			auto_battle.notify_manual_input()
			try_use_skill_slot("q")
			get_viewport().set_input_as_handled()
			return
		if event.is_action_pressed("skill_w"):
			auto_battle.notify_manual_input()
			try_use_skill_slot("w")
			get_viewport().set_input_as_handled()
			return
		if event.is_action_pressed("skill_e"):
			auto_battle.notify_manual_input()
			try_use_skill_slot("e")
			get_viewport().set_input_as_handled()
			return
		if event.is_action_pressed("skill_r"):
			auto_battle.notify_manual_input()
			try_use_skill_slot("r")
			get_viewport().set_input_as_handled()
			return

func select_slot(idx: int) -> void:
	if skill_executor != null and skill_executor.is_combo_active() and idx != selected_slot:
		return
	selected_slot = clampi(idx, 0, HOTBAR_SLOTS - 1)
	if not is_skill_swinging():
		if not _is_using_default_weapon():
			_attack_timer = 0.0
		_swing_timer = 0.0
		_swing_uses_body_attack = false
		_swing_arc_spawned = false
	_apply_character_frames(false)
	_refresh_held_tool()
	recalculate_stats()
	hotbar_selected.emit(selected_slot)

func _get_displayed_weapon_id() -> String:
	if _is_using_default_weapon():
		var eq_wpn := get_equipped_item("weapon")
		if not eq_wpn.is_empty():
			return str(eq_wpn.get("id", ""))
		if job_id == "novice" and starter_weapon_id != "":
			return starter_weapon_id
		return get_default_weapon_id(job_id)
	return get_selected_item_id()

## WP-004: armed set config for the weapon currently shown (body art holds it).
func _armed_set_for_displayed_weapon() -> Dictionary:
	var info := ItemDB.get_item(_get_displayed_weapon_id())
	return WeaponHoldStyles.armed_set_for(job_id, str(info.get("icon", "")))

## WP-004: with the weapon baked into the body art, item quality shows on the
## slash VFX instead: rarity colour of the equipped weapon (none = default tint).
func _armed_swing_tint() -> Color:
	var eq := get_equipped_item("weapon")
	if eq.is_empty() or not eq.has("rarity"):
		return Color(0, 0, 0, 0)
	var c := EquipmentInstance.get_display_color(str(eq["rarity"]), Time.get_ticks_msec() / 1000.0, EquipmentInstance.reduced_ancient_vfx)
	c.a = 0.92
	return c

func is_using_armed_set() -> bool:
	return not _armed_set.is_empty()

func _should_show_held_tool() -> bool:
	if _is_dead:
		return false
	if not WeaponHoldStyles.held_overlay_enabled():
		# WP-005: weapons are not drawn as a separate floating sprite; only the weapon in the
		# character art shows. Other held items (potions, materials) keep the old icon.
		var held_cat := str(ItemDB.get_item(_get_displayed_weapon_id()).get("category", ""))
		if held_cat == "weapon" or held_cat == "class_weapon" or _is_using_default_weapon():
			return false
	if not _armed_set.is_empty() and _is_using_default_weapon():
		return false # weapon is drawn into the armed body frames
	var meta: Dictionary = PixelArt.get_character_meta(job_id)
	var in_sprite := bool(meta.get("in_sprite_weapon", false))
	if _is_using_default_weapon():
		if in_sprite:
			return false
		var wid := _get_displayed_weapon_id()
		return wid != "" and wid != "class_unarmed"
	return get_selected_item_id() != ""

func _refresh_held_tool() -> void:
	if _tool_sprite == null:
		return
	_held_tool_stale = is_skill_swinging() # a slot picked during the swing shows after it
	if _held_tool_stale:
		return
	if not _should_show_held_tool():
		_tool_sprite.visible = false
		return
	var item_id := _get_displayed_weapon_id()
	var info := ItemDB.get_item(item_id)
	var icon_key: String = str(info.get("icon", "novice_club"))
	var cat: String = str(info.get("category", ""))
	var tex := PixelArt.get_tex(icon_key)
	_tool_sprite.texture = tex
	var sz: int = maxi(tex.get_width(), tex.get_height())
	var grip: Dictionary = PixelArt.get_weapon_grip(icon_key)

	var held := WeaponHoldStyles.get_held_sprite(icon_key, str(grip.get("orientation", "up")) if not grip.is_empty() else "up")
	if not held.is_empty():
		# Native-resolution in-hand art (WP-003): same pixel density as the body sprite.
		tex = held["tex"]
		_tool_sprite.texture = tex
		var hs: float = float(held["scale"])
		_tool_sprite.scale = Vector2(hs, hs)
		_tool_sprite.centered = true
		var hg: Vector2 = held["grip_px"]
		_tool_sprite.offset = Vector2(float(tex.get_width()) * 0.5 - hg.x, float(tex.get_height()) * 0.5 - hg.y)
		_tool_sprite.position = Vector2.ZERO
	elif not grip.is_empty():
		var world_size_px: float = float(grip.get("world_size_px", 26.0))
		var s: float = world_size_px / float(maxi(1, sz))
		_tool_sprite.scale = Vector2(s, s)
		_tool_sprite.centered = true
		var grip_px: Array = grip.get("grip_px", [])
		var gx: float = float(grip_px[0]) if grip_px.size() >= 2 else float(tex.get_width()) * 0.5
		var gy: float = float(grip_px[1]) if grip_px.size() >= 2 else float(tex.get_height()) * 0.5
		_tool_sprite.offset = Vector2(float(tex.get_width()) * 0.5 - gx, float(tex.get_height()) * 0.5 - gy)
		_tool_sprite.position = Vector2.ZERO
	else:
		_tool_sprite.centered = true
		_tool_sprite.offset = Vector2.ZERO
		if cat == "weapon":
			var s := clampf(18.0 / float(maxi(1, sz)), 0.05, 1.1)
			_tool_sprite.scale = Vector2(s, s)
			_tool_sprite.position = Vector2(5.0, -5.0)
		else:
			var s := clampf(13.0 / float(maxi(1, sz)), 0.05, 0.85)
			_tool_sprite.scale = Vector2(s, s)
			_tool_sprite.position = Vector2(2.0, -2.0)

	_weapon_orientation = str(grip.get("orientation", "up")) if not grip.is_empty() else "up"
	_hold_style_name = WeaponHoldStyles.style_name_for(icon_key, info, grip)
	_hold_style = WeaponHoldStyles.get_style(_hold_style_name)
	_tool_sprite.visible = true
	_update_held_tool_pose(false)

func has_round_shield() -> bool:
	return get_item_count("round_shield") > 0

func get_equipment_defense_bonus() -> int:
	var bonus := 0
	var seen := {}
	for i in range(1, TOTAL_SLOTS):
		if i >= slots.size():
			break
		var sid := str(slots[i].get("id", ""))
		if sid == "" or seen.has(sid):
			continue
		var info := ItemDB.get_item(sid)
		if str(info.get("category", "")) == "equipment":
			seen[sid] = true
			bonus += int(info.get("defense_bonus", 0))
	return bonus

func _refresh_offhand_sprite() -> void:
	if _offhand_sprite == null:
		return
	if _is_dead or not has_round_shield():
		_offhand_sprite.visible = false
		return
	var tex := PixelArt.get_tex("round_shield")
	var grip: Dictionary = PixelArt.get_weapon_grip("round_shield")
	var sz: int = maxi(tex.get_width(), tex.get_height())
	var world_size_px: float = float(grip.get("world_size_px", 18.0))
	var s: float = world_size_px / float(maxi(1, sz))
	_offhand_sprite.texture = tex
	_offhand_sprite.scale = Vector2(s, s)
	_offhand_sprite.centered = true
	var grip_px: Array = grip.get("grip_px", [])
	var gx: float = float(grip_px[0]) if grip_px.size() >= 2 else float(tex.get_width()) * 0.5
	var gy: float = float(grip_px[1]) if grip_px.size() >= 2 else float(tex.get_height()) * 0.5
	_offhand_sprite.offset = Vector2(float(tex.get_width()) * 0.5 - gx, float(tex.get_height()) * 0.5 - gy)
	_offhand_sprite.visible = true
	_update_offhand_pose(false)

func _update_offhand_pose(is_moving: bool) -> void:
	if _offhand_sprite == null:
		return
	if _is_dead or not has_round_shield():
		_offhand_sprite.visible = false
		return
	if not _offhand_sprite.visible or _offhand_sprite.texture == null:
		_refresh_offhand_sprite()
		return
	var hand := _get_weapon_hand(is_moving)
	var hand_pos: Vector2 = hand["pos"]
	# Shield sits on the opposite arm: mirror the weapon fist around the body centre line.
	_offhand_sprite.position = Vector2(-hand_pos.x * 0.92, hand_pos.y + 1.5)
	_offhand_sprite.z_index = 3 if HandAnchors.is_back_facing(_facing) else 5

func _get_hand_pose(dir: String, is_tool_or_wpn: bool) -> Dictionary:
	# Pixel-verified 8-direction fist anchors for unified 110x99 (offset (0,-25), scale 0.84) sprites
	match job_id:
		"swordsman":
			match dir:
				"s":
					return {"pos": Vector2(10.5, -17.8), "flip_x": false, "rot": 0.26 if is_tool_or_wpn else 0.0, "z": 5}
				"se":
					return {"pos": Vector2(9.8, -17.8), "flip_x": false, "rot": 0.20 if is_tool_or_wpn else 0.0, "z": 5}
				"e":
					return {"pos": Vector2(7.5, -17.8), "flip_x": false, "rot": 0.14 if is_tool_or_wpn else 0.0, "z": 5}
				"ne":
					return {"pos": Vector2(-9.0, -18.5), "flip_x": true, "rot": -0.15 if is_tool_or_wpn else 0.0, "z": 3}
				"n":
					return {"pos": Vector2(-10.5, -18.5), "flip_x": true, "rot": -0.20 if is_tool_or_wpn else 0.0, "z": 3}
				"nw":
					return {"pos": Vector2(9.0, -18.5), "flip_x": false, "rot": -0.15 if is_tool_or_wpn else 0.0, "z": 3}
				"w":
					return {"pos": Vector2(-7.5, -17.8), "flip_x": true, "rot": 0.14 if is_tool_or_wpn else 0.0, "z": 5}
				"sw":
					return {"pos": Vector2(-9.8, -17.8), "flip_x": true, "rot": 0.20 if is_tool_or_wpn else 0.0, "z": 5}
		"wind_mage":
			match dir:
				"s":
					return {"pos": Vector2(-11.2, -16.2), "flip_x": true, "rot": 0.26 if is_tool_or_wpn else 0.0, "z": 5}
				"se":
					return {"pos": Vector2(-8.2, -15.4), "flip_x": true, "rot": 0.20 if is_tool_or_wpn else 0.0, "z": 5}
				"e":
					return {"pos": Vector2(-5.8, -15.4), "flip_x": true, "rot": 0.14 if is_tool_or_wpn else 0.0, "z": 5}
				"ne":
					return {"pos": Vector2(-9.8, -16.2), "flip_x": true, "rot": -0.15 if is_tool_or_wpn else 0.0, "z": 3}
				"n":
					return {"pos": Vector2(-11.2, -17.0), "flip_x": true, "rot": -0.20 if is_tool_or_wpn else 0.0, "z": 3}
				"nw":
					return {"pos": Vector2(9.8, -16.2), "flip_x": false, "rot": -0.15 if is_tool_or_wpn else 0.0, "z": 3}
				"w":
					return {"pos": Vector2(5.8, -15.4), "flip_x": false, "rot": 0.14 if is_tool_or_wpn else 0.0, "z": 5}
				"sw":
					return {"pos": Vector2(8.2, -15.4), "flip_x": false, "rot": 0.20 if is_tool_or_wpn else 0.0, "z": 5}
		"scout":
			match dir:
				"s":
					return {"pos": Vector2(10.5, -17.0), "flip_x": false, "rot": 0.26 if is_tool_or_wpn else 0.0, "z": 5}
				"se":
					return {"pos": Vector2(9.8, -17.8), "flip_x": false, "rot": 0.20 if is_tool_or_wpn else 0.0, "z": 5}
				"e":
					return {"pos": Vector2(7.5, -17.8), "flip_x": false, "rot": 0.14 if is_tool_or_wpn else 0.0, "z": 5}
				"ne":
					return {"pos": Vector2(9.0, -17.8), "flip_x": false, "rot": -0.15 if is_tool_or_wpn else 0.0, "z": 3}
				"n":
					return {"pos": Vector2(10.5, -17.8), "flip_x": false, "rot": -0.20 if is_tool_or_wpn else 0.0, "z": 3}
				"nw":
					return {"pos": Vector2(-9.0, -17.8), "flip_x": true, "rot": -0.15 if is_tool_or_wpn else 0.0, "z": 3}
				"w":
					return {"pos": Vector2(-7.5, -17.8), "flip_x": true, "rot": 0.14 if is_tool_or_wpn else 0.0, "z": 5}
				"sw":
					return {"pos": Vector2(-9.8, -17.8), "flip_x": true, "rot": 0.20 if is_tool_or_wpn else 0.0, "z": 5}
		_:
			# Brand-new Novice (110x99, scale 0.84, y=-25) fist anchors
			match dir:
				"s":
					return {"pos": Vector2(10.2, -16.2), "flip_x": false, "rot": 0.26 if is_tool_or_wpn else 0.0, "z": 5}
				"se":
					return {"pos": Vector2(9.2, -16.5), "flip_x": false, "rot": 0.20 if is_tool_or_wpn else 0.0, "z": 5}
				"e":
					return {"pos": Vector2(7.2, -16.8), "flip_x": false, "rot": 0.14 if is_tool_or_wpn else 0.0, "z": 5}
				"ne":
					return {"pos": Vector2(8.8, -16.5), "flip_x": false, "rot": -0.15 if is_tool_or_wpn else 0.0, "z": 3}
				"n":
					return {"pos": Vector2(10.0, -16.2), "flip_x": false, "rot": -0.20 if is_tool_or_wpn else 0.0, "z": 3}
				"nw":
					return {"pos": Vector2(-8.8, -16.5), "flip_x": true, "rot": -0.15 if is_tool_or_wpn else 0.0, "z": 3}
				"w":
					return {"pos": Vector2(-7.2, -16.8), "flip_x": true, "rot": 0.14 if is_tool_or_wpn else 0.0, "z": 5}
				"sw":
					return {"pos": Vector2(-9.2, -16.5), "flip_x": true, "rot": 0.20 if is_tool_or_wpn else 0.0, "z": 5}
	return {"pos": Vector2(9.5, -17.0), "flip_x": false, "rot": 0.2, "z": 5}

func _update_held_tool_pose(is_moving: bool) -> void:
	_update_held_tool_pose_inner(is_moving)
	_update_fist_front()

## Redraws the weapon fist above the held weapon while the weapon is in front of the body,
## so the handle disappears into the hand instead of floating beside it (WP-003).
func _update_fist_front() -> void:
	if _fist_sprite == null:
		return
	if not _fist_sprite_wanted():
		_fist_sprite.visible = false
		return
	var anim := String(_sprite.animation)
	var p: Variant = HandAnchors.get_anchor(job_id, gender, anim, _sprite.frame, 0.0)
	if p == null:
		p = HandAnchors.get_rest_anchor(job_id, gender, _facing)
	var frame_tex: Texture2D = _sprite.sprite_frames.get_frame_texture(anim, _sprite.frame) if _sprite.sprite_frames != null and _sprite.sprite_frames.has_animation(anim) else null
	if p == null or frame_tex == null:
		_fist_sprite.visible = false
		return
	var canvas := FistOverlay.local_to_canvas(p, HandAnchors.SPRITE_OFFSET, HandAnchors.SPRITE_SCALE, HandAnchors.CANVAS_CENTER)
	var patch := FistOverlay.get_patch(frame_tex, canvas)
	if patch.is_empty():
		_fist_sprite.visible = false
		return
	var rect: Rect2i = patch["rect"]
	var tex_size := Vector2(frame_tex.get_width(), frame_tex.get_height())
	_fist_sprite.texture = patch["tex"]
	# Body sprite is centred on its canvas, so canvas px -> sprite-local = px - size/2 (+ its offset).
	_fist_sprite.position = Vector2(rect.position) - tex_size * 0.5 + _sprite.offset
	_fist_sprite.flip_h = false
	_fist_sprite.visible = true

## Offset (player-local px) from the stored hand anchor to the centre of the fist actually drawn
## in the current frame, so the handle sits in the middle of the hand (WP-003).
func _fist_center_correction(anim: String) -> Vector2:
	if WeaponHoldStyles.follow_value("fist_center_snap", 1.0) < 0.5 or _sprite == null or _sprite.sprite_frames == null:
		return Vector2.ZERO
	if not _sprite.sprite_frames.has_animation(anim):
		return Vector2.ZERO
	var a: Variant = HandAnchors.get_anchor(job_id, gender, anim, _sprite.frame, 0.0)
	if a == null:
		return Vector2.ZERO
	var frame_tex := _sprite.sprite_frames.get_frame_texture(anim, _sprite.frame)
	var canvas := FistOverlay.local_to_canvas(a, HandAnchors.SPRITE_OFFSET, HandAnchors.SPRITE_SCALE, HandAnchors.CANVAS_CENTER)
	var patch := FistOverlay.get_patch(frame_tex, canvas)
	if patch.is_empty():
		return Vector2.ZERO
	var d: Vector2 = (patch["centroid"] as Vector2 - canvas) * HandAnchors.SPRITE_SCALE
	var max_px := WeaponHoldStyles.follow_value("fist_center_max_px", 3.0)
	return d.limit_length(max_px)

func _fist_sprite_wanted() -> bool:
	if WeaponHoldStyles.follow_value("fist_front_layer", 1.0) < 0.5:
		return false
	if _tool_sprite == null or not _tool_sprite.visible or _sprite == null or not _sprite.visible:
		return false
	if _sprite.flip_h or not HandAnchors.has_job(job_id):
		return false
	var info := ItemDB.get_item(_get_displayed_weapon_id())
	var cat: String = str(info.get("category", ""))
	if not (cat == "weapon" or cat == "class_weapon"):
		return false
	if bool(_hold_style.get("no_fist_front", false)):
		return false
	# Only when the weapon is drawn over the body; behind it the body already covers the handle.
	return _tool_pivot.z_index > _sprite.z_index

func _update_held_tool_pose_inner(is_moving: bool) -> void:
	if _tool_pivot == null or _tool_sprite == null:
		return
	if not _held_tool_stale:
		_tool_sprite.visible = _should_show_held_tool()
	if not _tool_sprite.visible:
		return

	var item_id := _get_displayed_weapon_id()
	var info := ItemDB.get_item(item_id)
	var cat: String = str(info.get("category", ""))
	var is_tool_or_wpn := (cat == "weapon" or cat == "class_weapon")

	# Legacy jobs (in-sprite weapons, measured swing poses, no per-frame anchors) keep the
	# hand-measured one-handed swing they were tuned with.
	if is_tool_or_wpn and not HandAnchors.has_job(job_id) and _hold_style_name == "one_hand" \
			and _swing_timer > 0.0 and _swing_uses_body_attack and _sprite != null \
			and String(_sprite.animation).begins_with("attack_"):
		if _apply_legacy_swing_pose(item_id):
			return

	var hand := _get_weapon_hand(is_moving)
	var hand_pos: Vector2 = hand["pos"]
	var flip_x: bool = bool(hand["flip_x"])
	_tool_pivot.z_index = int(hand["z"])
	_tool_pivot.position = hand_pos

	if not is_tool_or_wpn:
		_tool_sprite.self_modulate = Color.WHITE
		_tool_pivot.scale = Vector2(-1.0 if flip_x else 1.0, 1.0)
		var local_rot := 0.0
		if _swing_timer > 0.0:
			var t := 1.0 - clampf(_swing_timer / maxf(0.01, _swing_duration), 0.0, 1.0)
			local_rot = lerpf(-1.05, 1.35, ease(t, 0.55))
		elif is_moving:
			local_rot = sin(_hand_bob_time) * 0.11
		_tool_pivot.rotation = -local_rot if flip_x else local_rot
		return

	if _hold_style.is_empty():
		_hold_style = WeaponHoldStyles.get_style(_hold_style_name)
	var style := _hold_style
	var rest_rot := WeaponHoldStyles.rest_rot(style, _facing)
	var facing_vec := _facing_vector()
	var rest_local := rest_rot
	if bool(style.get("rest_aim", false)):
		rest_local = _aim_local_angle(facing_vec) + rest_rot
	var fwd_dir := facing_vec
	var local_rot := rest_local
	var fwd := float(style.get("rest_fwd", 0.0))
	var lift := 0.0
	var scale_mult := 1.0
	var glow := 0.0

	if _swing_timer > 0.0 and _swing_duration > 0.0:
		var t := clampf(1.0 - (_swing_timer / _swing_duration), 0.0, 1.0)
		if _swing_blow != null:
			t = _blow_pose_t(style)
		var k := WeaponHoldStyles.sample(WeaponHoldStyles.keys_for(style, _facing), t)
		var aim_vec := _swing_aim_dir if _swing_aim_dir.length() > 0.01 else facing_vec
		fwd_dir = aim_vec.normalized()
		if bool(style.get("aim", false)):
			var aim_rot := _aim_local_angle(aim_vec) + float(k["rot"])
			var w := float(k["aim"])
			local_rot = aim_rot if w >= 0.999 else lerp_angle(rest_local, aim_rot, w)
		else:
			local_rot = float(k["rot"])
			# Wind-ups that tip the weapon back over the shoulder go behind the body.
			if _facing in ["e", "w"] and local_rot < WeaponHoldStyles.follow_value("behind_rot", -0.8):
				_tool_pivot.z_index = 3
		fwd += float(k["fwd"])
		lift += float(k["lift"])
		scale_mult = float(k["scale"])
		glow = float(k["glow"])
		if bool(style.get("swing_arc", false)) and not _swing_arc_spawned and t >= float(style.get("arc_t", 0.6)):
			_swing_arc_spawned = true
			_spawn_swing_arc(item_id, float(style.get("arc_scale", 1.0)))
	elif is_moving:
		local_rot += sin(_hand_bob_time) * float(style.get("walk_sway", 0.1))

	_tool_pivot.position = hand_pos + fwd_dir * fwd + Vector2(0.0, -lift)
	_tool_pivot.scale = Vector2((-1.0 if flip_x else 1.0) * scale_mult, scale_mult)
	_tool_pivot.rotation = -local_rot if flip_x else local_rot
	var g := 1.0 + maxf(0.0, glow)
	_tool_sprite.self_modulate = Color(g, g, g, 1.0)

## Position in the hold-style keys during a basic attack: the strike key falls on the hit.
func _blow_pose_t(style: Dictionary) -> float:
	var strike_t := float(style.get("arc_t", 0.66))
	var t := _swing_blow.t
	if t < _swing_blow.hit_sec:
		return t / _swing_blow.hit_sec * strike_t
	return lerpf(strike_t, 1.0, clampf((t - _swing_blow.hit_sec) / maxf(0.01, _swing_duration - _swing_blow.hit_sec), 0.0, 1.0))

## Where the weapon fist is right now. Uses the per-frame anchors of the playing animation
## (blended towards the next frame) when the job has them, otherwise the legacy
## per-direction anchors with a synthetic walk bob / jump lift.
func _get_weapon_hand(is_moving: bool) -> Dictionary:
	var side := HandAnchors.weapon_side(_facing)
	var z := 3 if HandAnchors.is_back_facing(_facing) else 5
	if HandAnchors.has_job(job_id) and _sprite != null:
		var anim := String(_sprite.animation)
		var p: Variant = HandAnchors.get_anchor(job_id, gender, anim, _sprite.frame, _sprite.frame_progress, anim.begins_with("walk_"))
		if p == null:
			p = HandAnchors.get_rest_anchor(job_id, gender, _facing)
		if p != null:
			var pos: Vector2 = p
			pos += _fist_center_correction(anim)
			if anim.begins_with("idle_"):
				pos.y += sin(_hand_bob_time * 0.35) * WeaponHoldStyles.follow_value("idle_breath_px", 0.4)
			return {"pos": pos, "flip_x": side < 0, "z": z}
	var pose: Dictionary = _get_hand_pose(_facing, true)
	var jump_lift := 0.0
	if _jump_timer > 0.0:
		var jt := 1.0 - (_jump_timer / JUMP_DURATION)
		jump_lift = -sin(jt * PI) * 11.5
	var bob_amp := WeaponHoldStyles.follow_value("legacy_walk_bob_px", 1.3)
	var bob_y := sin(_hand_bob_time) * bob_amp if is_moving else sin(_hand_bob_time * 0.35) * 0.4
	return {"pos": (pose["pos"] as Vector2) + Vector2(0.0, bob_y + jump_lift), "flip_x": bool(pose["flip_x"]), "z": int(pose["z"])}

## Weapon angle (pivot-local, before mirroring) that points the weapon along `dir`.
## Straight up/down aims are pushed outwards so guns and lances never point into the body.
func _aim_local_angle(dir: Vector2) -> float:
	var side := float(HandAnchors.weapon_side(_facing))
	var v := dir.normalized() if dir.length() > 0.001 else Vector2(1.0, 0.0)
	v = Vector2(v.x * side, v.y)
	var min_side := WeaponHoldStyles.follow_value("aim_min_side", 0.45)
	if v.x < min_side:
		v.x = min_side
	v = v.normalized()
	var a := v.angle()
	if _weapon_orientation == "up":
		a += PI * 0.5
	return a

func _apply_legacy_swing_pose(item_id: String) -> bool:
	var f0: int = clampi(_sprite.frame, 0, 5)
	var f1: int = mini(5, f0 + 1)
	var prog: float = clampf(_sprite.frame_progress, 0.0, 1.0)
	var p0: Dictionary = PixelArt.get_tool_swing_pose(job_id, _facing, f0)
	var p1: Dictionary = PixelArt.get_tool_swing_pose(job_id, _facing, f1)
	if p0.is_empty():
		return false
	var final_pos: Vector2 = p0["pos"]
	var final_rot := float(p0["rot"])
	var flip0 := bool(p0["flip_x"])
	if not p1.is_empty() and f1 != f0:
		final_pos = final_pos.lerp(p1["pos"], prog)
		if flip0 == bool(p1["flip_x"]):
			final_rot = lerp_angle(final_rot, float(p1["rot"]), prog)
	_tool_pivot.position = final_pos
	_tool_pivot.scale = Vector2(-1.0 if flip0 else 1.0, 1.0)
	_tool_pivot.rotation = final_rot
	_tool_pivot.z_index = int(p0["z"])
	_tool_sprite.self_modulate = Color.WHITE
	if f0 >= 3 and not _swing_arc_spawned:
		_swing_arc_spawned = true
		_spawn_swing_arc(item_id)
	return true

## Starts the visual weapon swing for the current hold style and returns the body attack
## animation speed to use.
func _start_weapon_swing() -> float:
	_end_skill_swing()
	_swing_duration = float(_hold_style.get("duration", TOOL_SWING_DURATION))
	_swing_timer = _swing_duration
	return float(_hold_style.get("anim_speed", 1.25))

func get_weapon_hold_style() -> String:
	return _hold_style_name

func _spawn_swing_arc(item_id: String, scale_mult: float = 1.0, tint_override: Color = Color(0, 0, 0, 0), aim: Vector2 = Vector2.ZERO) -> void:
	if not is_inside_tree():
		return
	var arc := Sprite2D.new()
	arc.texture = PixelArt.get_tex("swing_arc")
	if aim == Vector2.ZERO:
		aim = _swing_aim_dir
	var dir := aim.normalized() if aim.length() > 0.01 else Vector2.DOWN
	if _facing in ["n", "ne", "nw"]:
		arc.z_index = 3
		arc.position = Vector2(0.0, -28.0) + dir * 18.0
	elif _facing in ["e", "w"]:
		arc.z_index = 6
		arc.position = Vector2(0.0, -23.0) + dir * 21.0
	else:
		arc.z_index = 6
		arc.position = Vector2(0.0, -15.0) + dir * 16.0
	var base_ang := dir.angle()
	var sweep_sign := -1.0 if _facing in ["sw", "w", "nw"] else 1.0
	if sweep_sign < 0.0:
		arc.scale = Vector2(0.76, -0.76)
	else:
		arc.scale = Vector2(0.76, 0.76)
	arc.rotation = base_ang - 0.36 * sweep_sign

	var tint := Color(1.0, 0.95, 0.78, 0.86)
	if item_id == "class_sword":
		tint = Color(1.0, 0.76, 0.34, 0.94)
		arc.scale *= 1.32
	elif item_id == "battle_axe":
		tint = Color(1.0, 0.58, 0.36, 0.94)
		arc.scale *= 1.18
	elif item_id == "scimitar":
		tint = Color(0.72, 0.96, 1.0, 0.92)
	elif item_id == "iron_sword":
		tint = Color(0.75, 0.95, 1.0, 0.90)
	elif item_id == "copper_sword":
		tint = Color(1.0, 0.74, 0.40, 0.90)
	arc.scale *= scale_mult
	if tint_override.a > 0.0:
		tint = tint_override
	arc.modulate = tint
	arc.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	add_child(arc)

	var tw := arc.create_tween()
	tw.set_parallel(true)
	tw.tween_property(arc, "rotation", base_ang + 0.44 * sweep_sign, 0.14).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	var end_scale := Vector2(1.16, -1.16) if sweep_sign < 0.0 else Vector2(1.16, 1.16)
	tw.tween_property(arc, "scale", end_scale, 0.14).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.tween_property(arc, "modulate:a", 0.0, 0.14).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tw.chain().tween_callback(arc.queue_free)

func get_selected_item_id() -> String:
	if selected_slot < 0 or selected_slot >= slots.size():
		return ""
	var s: Dictionary = slots[selected_slot]
	return str(s.get("id", ""))

func _physics_process(delta: float) -> void:
	if _is_dead:
		_death_timer -= delta
		_move_vel = Vector2.ZERO
		velocity = _knock_vel
		_knock_vel = _knock_vel.move_toward(Vector2.ZERO, 500.0 * delta)
		move_and_slide()
		_sprite.modulate = Color.WHITE
		if _death_timer <= 0.0:
			_respawn_at_core()
		return

	if _action_cd > 0.0:
		_action_cd -= delta
	if _basic_combo_reset_timer > 0.0:
		_basic_combo_reset_timer = maxf(0.0, _basic_combo_reset_timer - delta)
		if _basic_combo_reset_timer <= 0.0:
			_basic_combo_step = 0
	_tick_engine_skills(delta)
	base_shield.tick(delta)
	var skill_ticked := false
	if skill_cd > 0.0:
		skill_cd = maxf(0.0, skill_cd - delta)
		skill_ticked = true
	if skill_buff_timer > 0.0:
		skill_buff_timer = maxf(0.0, skill_buff_timer - delta)
		if skill_buff_timer <= 0.0:
			_skill_speed_mult = 1.0
			recalculate_stats()
		skill_ticked = true
	if guaranteed_crit_timer > 0.0:
		guaranteed_crit_timer = maxf(0.0, guaranteed_crit_timer - delta)
		skill_ticked = true
	if skill_ticked:
		_emit_skill_state()
	if _hurt_flash_timer > 0.0:
		_hurt_flash_timer -= delta
	if _invuln_timer > 0.0:
		_invuln_timer -= delta
		var blink_alpha := 0.6 if int(_invuln_timer * 18.0) % 2 == 0 else 1.0
		_sprite.modulate = Color(1.35, 0.65, 0.65, blink_alpha) if _hurt_flash_timer > 0.0 else Color(1.0, 1.0, 1.0, blink_alpha)
	elif skill_buff_timer > 0.0:
		_sprite.modulate = Color(0.88, 1.15, 1.05, 1.0)
	else:
		_sprite.modulate = Color.WHITE

	if ui_modal_open or transition_locked:
		_clear_basic_combo_vfx()
		if skill_executor != null and skill_executor.locks_movement():
			skill_executor.interrupt("ui")
		clear_mouse_move_target()
		velocity = Vector2.ZERO
		_move_vel = Vector2.ZERO
		_knock_vel = Vector2.ZERO
		_attack_timer = 0.0
		_swing_timer = 0.0
		_swing_uses_body_attack = false
		_swing_arc_spawned = false
		_end_skill_swing()
		_jump_timer = 0.0
		_shadow.scale = Vector2.ONE
		_shadow.modulate.a = 1.0
		_play_anim("idle_" + _facing)
		_update_held_tool_pose(false)
		_update_offhand_pose(false)
		return

	var key_dir := Input.get_vector("move_left", "move_right", "move_up", "move_down")
	var move_dir := Vector2.ZERO
	_chase_gap = INF
	var arrive_dist := INF
	if key_dir.length() > 0.01:
		leave_garden_bench()
		auto_battle.notify_manual_input()
		clear_mouse_move_target()
		move_dir = key_dir
	else:
		if _locked_target != null:
			var ref_obj: Variant = _locked_target.get_ref()
			if ref_obj is Node2D and is_instance_valid(ref_obj) and not (ref_obj as Node2D).is_queued_for_deletion() and (ref_obj as Node2D).is_inside_tree():
				var tgt := ref_obj as Node2D
				var to_tgt := tgt.global_position - global_position
				if to_tgt.length() > get_primary_attack_range() * 0.88:
					move_dir = to_tgt.normalized()
					_chase_gap = to_tgt.length() - get_primary_attack_range() * 0.88
				else:
					move_dir = Vector2.ZERO
					if _action_cd <= 0.0:
						_do_primary_action(tgt.global_position, false)
			else:
				_locked_target = null
		if _locked_target == null:
			var hold_in_deadzone := false
			if not _await_world_release and Input.is_action_pressed("primary_action") and _has_move_target:
				var hold_mouse := get_global_mouse_position()
				# Cursor right on top of the character: pause instead of spinning around it
				if hold_mouse.distance_to(global_position) <= _get_move_tuning("mouse_follow_deadzone_px", DEFAULT_MOUSE_FOLLOW_DEADZONE):
					hold_in_deadzone = true
				else:
					_move_target = hold_mouse
			if _has_move_target and not hold_in_deadzone:
				var to_goal := _move_target - global_position
				if to_goal.length() <= MOVE_ARRIVAL_TOLERANCE:
					_has_move_target = false
				else:
					move_dir = to_goal.normalized()
					arrive_dist = to_goal.length()

	if skill_executor != null and skill_executor.locks_movement():
		move_dir = Vector2.ZERO
		arrive_dist = INF
		_move_vel = Vector2.ZERO
		_knock_vel = Vector2.ZERO
	_tick_camera_shake(delta)

	if computed_stats.is_empty():
		recalculate_stats()
	var is_sprinting := Input.is_action_pressed("sprint")
	var cur_speed := (SPRINT_SPEED if is_sprinting else SPEED) * float(computed_stats.get("move_speed_mult", 1.0))
	if enemy_slow_timer > 0.0:
		enemy_slow_timer = maxf(0.0, enemy_slow_timer - delta)
		cur_speed *= 1.0 - enemy_slow_ratio
	if skill_executor != null:
		cur_speed *= skill_executor.motion.move_speed_mult()
	if _jump_timer > 0.0:
		_jump_timer = maxf(0.0, _jump_timer - delta)
		cur_speed *= 1.15
		var jt := 1.0 - (_jump_timer / JUMP_DURATION)
		var arc := sin(jt * PI)
		_shadow.scale = Vector2(1.0 - arc * 0.32, 1.0 - arc * 0.32)
		_shadow.modulate.a = 1.0 - arc * 0.35
	elif _body_lift > 0.0:
		var high := minf(1.0, _body_lift / maxf(1.0, SkillDataScript.rt_float("motion.shadow_full_lift_px", 20.0)))
		_shadow.scale = Vector2.ONE * (1.0 - high * 0.32)
		_shadow.modulate.a = 1.0 - high * 0.35
	else:
		_shadow.scale = Vector2.ONE
		_shadow.modulate.a = 1.0

	# Accelerate toward the desired velocity, brake when there is no input, and ease into
	# click-to-move destinations (v = sqrt(2 * decel * d)) so arrival never overshoots.
	var accel := _get_move_tuning("acceleration_px_s2", DEFAULT_MOVE_ACCEL)
	var decel := _get_move_tuning("deceleration_px_s2", DEFAULT_MOVE_DECEL)
	var desired_vel := move_dir * cur_speed
	if arrive_dist < INF and decel > 0.0:
		desired_vel = desired_vel.limit_length(sqrt(2.0 * decel * maxf(0.0, arrive_dist - MOVE_ARRIVAL_TOLERANCE * 0.5)))
	if accel <= 0.0:
		_move_vel = desired_vel
	elif desired_vel.length_squared() > 0.0001:
		_move_vel = _move_vel.move_toward(desired_vel, accel * delta)
	else:
		_move_vel = _move_vel.move_toward(Vector2.ZERO, decel * delta) if decel > 0.0 else Vector2.ZERO
	velocity = _move_vel + _knock_vel + _skill_motion_vel
	_knock_vel = _knock_vel.move_toward(Vector2.ZERO, 620.0 * delta)
	var dashing := _skill_motion_vel != Vector2.ZERO and skill_executor != null
	var before_step := global_position
	if dashing: # the whole step of a skill dash, walking included, is checked from here
		velocity = skill_executor.clamp_motion_velocity(velocity)
	move_and_slide()
	if dashing and not skill_executor.body_fits(global_position):
		global_position = before_step # sliding along a wall must not end on a cell with no floor
	var cam := get_node_or_null("Camera2D")
	if cam != null and "follow_tight" in cam: # a leap or dash carries the view along, no trailing
		cam.set("follow_tight", dashing or (skill_executor != null and (skill_executor.is_leaping() or skill_executor.is_v2_dashing())))
	# Drop the velocity component pushing into walls so releasing input doesn't "unstick" with a lurch
	if get_slide_collision_count() > 0:
		for ci in range(get_slide_collision_count()):
			var n := get_slide_collision(ci).get_normal()
			if _move_vel.dot(n) < 0.0:
				_move_vel = _move_vel.slide(n)
	_report_movement_actions(move_dir, get_position_delta())
	if _has_move_target and not Input.is_action_pressed("primary_action") and get_position_delta().length() < 0.25:
		_has_move_target = false

	if world_ref:
		var cur_cell: Vector2i = world_ref.world_to_tile(global_position)
		if cur_cell != _last_cell:
			_last_cell = cur_cell
			world_ref.reveal_around(cur_cell, 7)
			moved_to_cell.emit(cur_cell)

	var mouse_pos := get_global_mouse_position()
	var aim_vec := mouse_pos - global_position
	var is_moving := move_dir.length() > 0.1 or _move_vel.length() > 25.0
	var facing_vec := move_dir if move_dir.length() > 0.1 else _move_vel
	var walk_scale := clampf(_move_vel.length() / maxf(1.0, SPEED), \
		_get_move_tuning("walk_anim_scale_min", DEFAULT_WALK_ANIM_SCALE_MIN), \
		_get_move_tuning("walk_anim_scale_max", DEFAULT_WALK_ANIM_SCALE_MAX))
	_hand_bob_time += delta * (13.0 if is_sprinting else (9.5 if is_moving else 4.0))

	if _swing_timer > 0.0:
		var in_combo_recovery := _swing_blow != null and not _swing_blow.is_pending() and _skill_swing_clip.begins_with("combo")
		if move_dir.length() > 0.1 and ((in_combo_recovery and not _is_short_chase()) or (skill_executor != null and (skill_executor.is_strike_recovering() or skill_executor.is_cast_clip_walkable()))):
			_end_skill_swing() # walk instead of sliding while finishing a combo or skill
			_swing_timer = 0.0
		_swing_timer = maxf(0.0, _swing_timer - delta)
		if _swing_blow != null and _swing_blow.reached(_swing_duration):
			_swing_timer = 0.0
		if _swing_timer <= 0.0:
			_swing_uses_body_attack = false
			_swing_arc_spawned = false
			var done_clip := _skill_swing_clip
			var done_dir := _skill_swing_clip_dir
			_end_skill_swing()
			if in_combo_recovery and (move_dir.length() <= 0.1 or _is_short_chase()):
				_start_combo_rest(done_clip, done_dir)
	else:
		_tick_combo_rest(delta, move_dir.length() > 0.1)
	if _attack_timer > 0.0:
		_attack_timer = maxf(0.0, _attack_timer - delta)

	_apply_character_frames(false)
	if _held_tool_stale:
		_refresh_held_tool()

	# Update 8-direction facing & play matching character animation
	if skill_executor != null and skill_executor.is_spinning():
		_show_spin_pose(skill_executor.get_spin_pose())
	elif _jump_timer > 0.0 or _skill_leaping:
		if is_moving:
			_facing = _vec_to_dir8_sticky(facing_vec, _facing)
		_play_anim("jump_" + _facing, 1.0)
	elif _attack_timer > 0.0 and not _using_unarmed_frames:
		_play_anim("attack_" + _facing, 1.0)
	elif _swing_timer > 0.0 and _swing_uses_body_attack and _skill_swing_hit >= 0.0:
		_show_skill_swing_frame()
	elif _swing_timer > 0.0 and _swing_uses_body_attack:
		_play_anim("attack_" + _facing, float(_hold_style.get("anim_speed", 1.25)))
	elif _swing_timer > 0.0:
		if aim_vec.length() > 4.0:
			_facing = _vec_to_dir8(aim_vec)
		if is_moving:
			_play_anim("walk_" + _facing, 1.2)
		else:
			_play_anim("idle_" + _facing, 1.0)
	elif _combo_rest_anim != "":
		_show_combo_rest()
	elif is_moving:
		_facing = _vec_to_dir8_sticky(facing_vec, _facing)
		_play_anim("walk_" + _facing, walk_scale)
	else:
		_play_anim("idle_" + _facing, 1.0)

	_tick_footsteps()
	_update_held_tool_pose(is_moving)
	_update_offhand_pose(is_moving)

	if not Input.is_action_pressed("primary_action"):
		_await_world_release = false

## A foot lands at the start of each half of the walk cycle: every walk sheet begins with the legs wide
## apart and swaps legs halfway. Counted as a share of the cycle, so the number of pictures is free.
func _tick_footsteps() -> void:
	var step := Sfx.footstep_config()
	var walking := _sprite != null and _sprite.sprite_frames != null and String(_sprite.animation).begins_with("walk_") \
		and get_position_delta().length() >= float(step.get("min_move_px", 0.5))
	if not walking:
		_last_step = -1
		return
	var share := (_sprite.frame + _sprite.frame_progress) / maxf(1.0, _sprite.sprite_frames.get_frame_count(_sprite.animation))
	var current := int(share * float(step.get("steps_per_cycle", 2)))
	if current != _last_step:
		_last_step = current
		Sfx.footstep(str(world_ref.current_scene) if is_instance_valid(world_ref) else "")

func _report_movement_actions(requested: Vector2, traveled: Vector2) -> void:
	if requested.x < 0.0 and traveled.x < -0.01:
		movement_action_performed.emit("move_left")
	elif requested.x > 0.0 and traveled.x > 0.01:
		movement_action_performed.emit("move_right")
	if requested.y < 0.0 and traveled.y < -0.01:
		movement_action_performed.emit("move_up")
	elif requested.y > 0.0 and traveled.y > 0.01:
		movement_action_performed.emit("move_down")

func _respawn_at_core() -> void:
	_is_dead = false
	base_shield.refill(false)
	base_shield.set_hidden(false)
	clear_mouse_move_target()
	hp = max_hp
	_knock_vel = Vector2.ZERO
	_invuln_timer = 1.0
	_attack_timer = 0.0
	_jump_timer = 0.0
	_swing_timer = 0.0
	_swing_uses_body_attack = false
	_swing_arc_spawned = false
	_basic_combo_step = 0
	_basic_combo_reset_timer = 0.0
	_end_skill_swing()
	_facing = "s"
	_reset_skill_state()
	recalculate_stats()
	hp = max_hp
	if not computed_stats.is_empty():
		computed_stats["hp"] = hp
	if world_ref:
		if world_ref.has_method("get_spawn_world_pos"):
			teleport_to(world_ref.get_spawn_world_pos())
		else:
			teleport_to(world_ref.tile_to_world(world_ref.CORE_TILE + Vector2i(0, 2)))
	_move_vel = Vector2.ZERO
	hp_changed.emit(hp, max_hp)
	_apply_character_frames(true)
	_play_anim("idle_" + _facing)
	_refresh_held_tool()
	_refresh_offhand_sprite()
	status_message.emit("你在冒險途中倒下了，已回到此區域的入口！")
	respawned.emit()

## `pressed` is false when a locked target keeps the attacks going: only a real press is buffered.
func _do_primary_action(mouse_pos: Vector2, pressed := true) -> void:
	leave_garden_bench()
	if skill_executor != null and (skill_executor.locks_movement() or skill_executor.strike_locks_actions()):
		if not _is_dead and not ui_modal_open and not transition_locked and pressed and _is_warrior_v2():
			skill_input_buffer.push_basic(mouse_pos, _facing_vector(), SkillDataScript.rt_float("input_buffer_sec", 0.12))
		return
	_swing_serial += 1
	_from_finisher = _in_combo_finisher_pose()
	_end_skill_swing()
	if _held_tool_stale:
		_apply_character_frames(false)
		_refresh_held_tool()
	if computed_stats.is_empty():
		recalculate_stats()
	var item_id := _get_displayed_weapon_id()
	var info := ItemDB.get_item(item_id)
	var cat: String = str(info.get("category", ""))
	var spec: Dictionary = ItemDB.get_class_spec(job_id)
	var using_default_wpn := _is_using_default_weapon()
	var fallback_atk: int = int(computed_stats.get("attack", 12))
	var aim_vec := mouse_pos - global_position
	var aim_dir := aim_vec.normalized() if aim_vec.length() > 0.01 else Vector2.DOWN
	_facing = _vec_to_dir8(aim_dir)

	var is_weapon := (not using_default_wpn) and cat == "weapon"
	var is_ranged_cast := using_default_wpn and (bool(spec.get("ranged", false)) or bool(info.get("ranged", false)))
	var overlay_weapon_swing := _should_show_held_tool() and (cat == "weapon" or cat == "class_weapon")

	if using_default_wpn:
		_action_cd = float(spec.get("atk_cd", 0.28))
	elif info.has("attack_cooldown"):
		_action_cd = float(info["attack_cooldown"])
	elif item_id == "novice_dagger":
		_action_cd = 0.22
	elif is_weapon:
		_action_cd = 0.28
	else:
		_action_cd = 0.25

	if is_ranged_cast:
		var basic_skill := get_basic_attack_skill()
		if basic_skill.is_empty():
			_spawn_wind_projectile(aim_dir, fallback_atk, guaranteed_crit_timer > 0.0, spec, 1.0)
		else:
			# 0-tier basic skill: range and multiplier come from skills_config.json; the attack
			# interval stays the class attack cooldown (mechanics.uses_attack_speed).
			var bolt_spec := spec.duplicate()
			bolt_spec["projectile_range"] = float(basic_skill.get("range_px", spec.get("projectile_range", 235.0)))
			bolt_spec["vfx_id"] = str(basic_skill.get("id", ""))
			var bolt := _spawn_wind_projectile(aim_dir, fallback_atk, guaranteed_crit_timer > 0.0, bolt_spec, float(basic_skill.get("damage_mult", 1.0)))
			if bolt != null:
				bolt.set_meta("skill_id", str(basic_skill.get("id", "")))
				var tint := SkillDataScript.get_vfx_color(str(basic_skill.get("id", "")))
				if not SkillVfxScript.has_entry(str(basic_skill.get("id", "")), "missile"):
					bolt.modulate = Color(1, 1, 1).lerp(tint, 0.55)
				if SkillDataScript.get_mech_float(basic_skill, "freeze_chance", 0.0) > 0.0:
					bolt.set("on_hit", _on_basic_skill_hit.bind(basic_skill))
	else:
		_start_melee_attack(aim_dir, item_id, info, spec, using_default_wpn)
		return

	if overlay_weapon_swing:
		_apply_character_frames(false)
		_attack_timer = 0.0
		var swing_anim_speed := _start_weapon_swing()
		_swing_uses_body_attack = true
		_swing_arc_spawned = false
		_swing_aim_dir = aim_dir
		_play_anim("attack_" + _facing, swing_anim_speed, true)
		_update_held_tool_pose(false)
	else:
		_apply_character_frames(false)
		_attack_timer = minf(ATTACK_DURATION, _action_cd + 0.12)
		_swing_timer = 0.0
		_swing_uses_body_attack = false
		_swing_arc_spawned = false
		_swing_aim_dir = aim_dir
		_play_anim("attack_" + _facing, 1.0, true)

## Basic melee attack. Weapon and direction are fixed now; who is hit, the damage, the number, the
## flash and the slash arc all happen together when the blade reaches the contact frame.
func _start_melee_attack(aim_dir: Vector2, item_id: String, info: Dictionary, spec: Dictionary, using_default_wpn: bool) -> void:
	var reach: float = float(spec.get("reach", 62.0)) if using_default_wpn else float(info.get("attack_range", 66.0))
	var dot_thresh: float = float(spec.get("dot_thresh", 0.15)) if using_default_wpn else 0.12
	var kb_force: float = float(spec.get("knockback", 230.0)) if using_default_wpn else float(info.get("knockback", 230.0))
	if job_id == "ninja" and (using_default_wpn or str(info.get("category", "")) in ["weapon", "class_weapon"]):
		var base := SkillDataScript.rt_float("ninja_basic.reference_interval_sec", 0.2)
		_action_cd *= SkillDataScript.rt_float("ninja_basic.cycle_sec", 1.0) / maxf(0.001, base)
		skill_executor.begin_ninja_basic(aim_dir, reach, dot_thresh, _action_cd)
		return
	var arc := _melee_arc(item_id, info, using_default_wpn)
	_apply_character_frames(false)
	var hit_sec := DelayedHit.basic_hit_sec(job_id, _action_cd)
	var attack := snapshot_attack()
	var dir4 := vec_to_dir4(aim_dir, _facing)
	var use_combo := job_id == "warrior" and not _armed_set.is_empty() and has_skill_clip("combo1", dir4)
	var combo_entry := "back" if dir4 == "n" else "front"
	var combo_clip := "%s_%s" % [combo_entry, dir4]
	# Royal Swordsman art: the fire is drawn into the slashes, and only that set can lower the sword (comboend).
	var baked_slash := use_combo and has_skill_clip("comboend", dir4)
	var has_combo_vfx := use_combo and not baked_slash and SkillVfxScript.has_entry("SK-WAR-BASIC", combo_entry, combo_clip)
	if baked_slash or has_combo_vfx:
		arc = {}
	var combo_step := _basic_combo_step if use_combo else 0
	# Coming straight out of the wide third cut the sword is on the other side: bring it back first.
	var from_finisher := baked_slash and combo_step == 0 and _from_finisher and has_skill_clip("combo1back", dir4)
	var combo_dmg_mult := DelayedHit.warrior_combo_damage_mult(combo_step) if use_combo else 1.0
	var finished_combo := use_combo and combo_step == BASIC_COMBO_SPECS.size() - 1
	if finished_combo:
		hit_sec = DelayedHit.warrior_combo3_hit_sec(hit_sec)
		kb_force *= 1.25
	var land := func() -> void:
		if not arc.is_empty():
			_spawn_swing_arc(str(arc["item"]), float(arc["scale"]), arc["tint"], aim_dir)
		with_shadow_echo("basic", _land_melee_attack.bind(aim_dir, reach, dot_thresh, kb_force, attack, combo_dmg_mult))
	var blow: DelayedHit = skill_executor.begin_basic_hit(hit_sec, land)
	if use_combo:
		var c_spec: Dictionary = BASIC_COMBO_SPECS[combo_step]
		var contact := DelayedHit.male_combo_contact_frame(combo_step) if baked_slash else int(c_spec["hit_frame"])
		_basic_combo_step = (combo_step + 1) % BASIC_COMBO_SPECS.size()
		_basic_combo_reset_timer = ROYAL_COMBO_WINDOW_SEC if baked_slash else BASIC_COMBO_WINDOW_SEC
		if finished_combo:
			_action_cd = maxf(_action_cd, DelayedHit.warrior_combo_finish_cd_sec())
		var swing_dur := _action_cd if finished_combo else float(c_spec["dur"])
		if finished_combo and not baked_slash:
			swing_dur += 0.05 # the older art has no resting pose: hold the last one until the next slash replaces it
		_begin_timed_swing(aim_dir, hit_sec, swing_dur, DelayedHit.basic_contact_frame(), "combo1back" if from_finisher else str(c_spec["clip"]), contact, blow, [], true)
		if has_combo_vfx:
			_basic_combo_vfx = skill_executor.play_body_art("SK-WAR-BASIC", combo_entry, combo_clip, global_position + _sprite.position, {"follow": self, "offset": _sprite.position})
			_basic_combo_vfx_offset = int(c_spec["vfx_offset"])
			_sync_basic_combo_vfx()
	else:
		_basic_combo_step = 0
		_begin_timed_swing(aim_dir, hit_sec, minf(ATTACK_DURATION, _action_cd + 0.12), DelayedHit.basic_contact_frame(), "", 0, blow)
	_swing_arc_spawned = true # drawn by `land`, not by the weapon pose
	_update_held_tool_pose(false)

func _land_melee_attack(aim_dir: Vector2, reach: float, dot_thresh: float, kb_force: float, attack: Dictionary, dmg_mult: float = 1.0) -> void:
	var hit_any := false
	for enemy in get_tree().get_nodes_in_group("enemies"):
		if not is_instance_valid(enemy) or enemy.is_queued_for_deletion():
			continue
		var to_e: Vector2 = enemy.global_position - global_position
		if to_e.length() <= reach and (to_e.length() < 24.0 or to_e.normalized().dot(aim_dir) > dot_thresh):
			apply_attack_result(enemy, resolve_attack_against(enemy, dmg_mult, attack), aim_dir * kb_force)
			hit_any = true
	if hit_any and dmg_mult > 1.15:
		shake_camera(3.2, 0.14, 24.0)

## Slash arc of the weapon in use ({} = none).
func _melee_arc(item_id: String, info: Dictionary, using_default_wpn: bool) -> Dictionary:
	if using_default_wpn and not _should_show_held_tool():
		if job_id in ["swordsman", "warrior"]:
			return {"item": "class_sword", "scale": 1.0, "tint": Color(0, 0, 0, 0)}
		if bool(_armed_set.get("swing_arc", false)):
			return {"item": item_id, "scale": float(_armed_set.get("swing_arc_scale", 1.0)), "tint": _armed_swing_tint()}
		return {}
	if not str(info.get("category", "")) in ["weapon", "class_weapon"] or bool(info.get("ranged", false)):
		return {}
	var icon_key := str(info.get("icon", item_id))
	var hold := WeaponHoldStyles.get_style(WeaponHoldStyles.style_name_for(icon_key, info, PixelArt.get_weapon_grip(icon_key)))
	if not bool(hold.get("swing_arc", false)):
		return {}
	var overlay_scale := float(hold.get("arc_scale", 1.0)) if _should_show_held_tool() else 1.0
	return {"item": item_id, "scale": overlay_scale, "tint": Color(0, 0, 0, 0)}

func _spawn_wind_projectile(aim_dir: Vector2, damage: int, is_crit: bool, spec: Dictionary, p_skill_mult: float = 1.0) -> Node2D:
	if not is_inside_tree():
		return null
	var bolt := Node2D.new()
	bolt.set_script(WindProjectileScript)
	var spd: float = float(spec.get("projectile_speed", 430.0))
	var rng_px: float = float(spec.get("projectile_range", 235.0))
	var kb: float = float(spec.get("knockback", 265.0))
	var spawn_pos := global_position + aim_dir * 16.0
	bolt.setup(spawn_pos, aim_dir, damage, is_crit, world_ref, spd, rng_px, kb, self, true, p_skill_mult)
	bolt.visual_offset = Vector2(0.0, -12.0)
	bolt.vfx_id = str(spec.get("vfx_id", ""))
	var parent_node: Node = world_ref.projectile_container if is_instance_valid(world_ref) else get_parent()
	if not is_instance_valid(parent_node):
		bolt.free()
		return null
	parent_node.add_child(bolt)
	return bolt

func _reset_skill_state() -> void:
	var art_ids: Array = [JobSystemScript.get_basic_skill_id(job_id)]
	for tier in range(1, JobSystemScript.MAX_TIER + 1):
		art_ids.append(JobSystemScript.get_skill_for_tier(job_id, tier))
	SkillVfxScript.preload_skills(art_ids)
	if _is_warrior_v2():
		WarriorV2VfxScript.preload_sheets(gender)
	var spec := ItemDB.get_active_skill(job_id)
	skill_cd = 0.0
	skill_cd_max = float(spec.get("cooldown", 6.0))
	skill_buff_timer = 0.0
	_skill_speed_mult = 1.0
	guaranteed_crit_timer = 0.0
	_emit_skill_state()

func _emit_skill_state() -> void:
	var spec := ItemDB.get_active_skill(job_id)
	active_skill_updated.emit(str(spec.get("name", "主動技")), skill_cd, maxf(0.1, skill_cd_max), maxf(skill_buff_timer, guaranteed_crit_timer))

func get_active_skill_spec() -> Dictionary:
	return ItemDB.get_active_skill(job_id)

func can_use_active_skill() -> bool:
	return not _is_dead and not ui_modal_open and not transition_locked and skill_cd <= 0.0

func _facing_vector() -> Vector2:
	var idx := ["e", "se", "s", "sw", "w", "nw", "n", "ne"].find(_facing)
	if idx < 0:
		return Vector2.DOWN
	return Vector2.RIGHT.rotated(float(idx) * PI * 0.25)

func try_use_active_skill() -> bool:
	if _is_dead or ui_modal_open or transition_locked:
		return false
	leave_garden_bench()
	var skill := ItemDB.get_active_skill(job_id)
	var skill_name: String = str(skill.get("name", "主動技"))
	if skill_cd > 0.0:
		status_message.emit("%s冷卻中（剩餘 %.1f 秒）" % [skill_name, skill_cd])
		return false

	var cd_val := float(skill.get("cooldown", 6.0))
	skill_cd = cd_val
	skill_cd_max = cd_val
	var accent := Color(str(skill.get("accent", "#38bdf8")))
	var class_spec := ItemDB.get_class_spec(job_id)

	match job_id:
		"swordsman", "warrior":
			var radius := float(skill.get("radius", 108.0))
			var dmg_mult := float(skill.get("damage_mult", 1.85))
			var kb_force := float(skill.get("knockback", 340.0))
			var hit_count := 0
			for enemy in get_tree().get_nodes_in_group("enemies"):
				if not is_instance_valid(enemy) or enemy.is_queued_for_deletion():
					continue
				var offset: Vector2 = enemy.global_position - global_position
				if offset.length() <= radius:
					var push_dir := offset.normalized() if offset.length() > 1.0 else _facing_vector()
					var res := resolve_attack_against(enemy, dmg_mult, {"guaranteed_crit": job_id == "swordsman"})
					apply_attack_result(enemy, res, push_dir * kb_force)
					if bool(res.get("hit", false)):
						hit_count += 1
			_spawn_whirlwind_vfx()
			_celebrate(accent)
			_attack_timer = ATTACK_DURATION
			_play_anim("attack_" + _facing, 1.35, true)
			_float_message("%s!" % skill_name, accent, 18)
			status_message.emit("施放【%s】命中 %d 個敵人！" % [skill_name, hit_count])
		"ninja":
			var reach := float(skill.get("reach", 84.0))
			var dmg_mult := float(skill.get("damage_mult", 0.95))
			var kb_force := float(skill.get("knockback", 180.0))
			var aim_dir := _facing_vector()
			var hit_count := 0
			for enemy in get_tree().get_nodes_in_group("enemies"):
				if not is_instance_valid(enemy) or enemy.is_queued_for_deletion():
					continue
				var offset: Vector2 = enemy.global_position - global_position
				if offset.length() <= reach and (offset.length() < 24.0 or offset.normalized().dot(aim_dir) > 0.1):
					for _strike in range(2):
						if not is_instance_valid(enemy) or enemy.is_queued_for_deletion():
							break
						var res := resolve_attack_against(enemy, dmg_mult)
						apply_attack_result(enemy, res, aim_dir * kb_force * 0.5)
						if bool(res.get("hit", false)):
							hit_count += 1
			_celebrate(accent)
			_start_weapon_swing()
			_swing_uses_body_attack = true
			_swing_arc_spawned = false
			_swing_aim_dir = _facing_vector()
			_play_anim("attack_" + _facing, 1.4, true)
			_float_message("%s!" % skill_name, accent, 18)
			status_message.emit("施放【%s】造成 %d 段命中！" % [skill_name, hit_count])
		"lancer":
			var reach := float(skill.get("reach", 135.0))
			var dmg_mult := float(skill.get("damage_mult", 1.5))
			var kb_force := float(skill.get("knockback", 260.0))
			var aim_dir := _facing_vector()
			var hit_count := 0
			for enemy in get_tree().get_nodes_in_group("enemies"):
				if not is_instance_valid(enemy) or enemy.is_queued_for_deletion():
					continue
				var offset: Vector2 = enemy.global_position - global_position
				if offset.length() <= reach and (offset.length() < 24.0 or offset.normalized().dot(aim_dir) > 0.55):
					var res := resolve_attack_against(enemy, dmg_mult)
					apply_attack_result(enemy, res, aim_dir * kb_force)
					if bool(res.get("hit", false)):
						hit_count += 1
			_celebrate(accent)
			_start_weapon_swing()
			_swing_uses_body_attack = true
			_swing_arc_spawned = false
			_swing_aim_dir = _facing_vector()
			_play_anim("attack_" + _facing, 1.3, true)
			_float_message("%s!" % skill_name, accent, 18)
			status_message.emit("施放【%s】貫通 %d 個敵人！" % [skill_name, hit_count])
		"mechanist":
			var dmg_mult := float(skill.get("damage_mult", 0.9))
			var dmg := maxi(1, int(round(float(int(get_combat_stats().get("attack", 12))) * dmg_mult)))
			var aim_dir := (get_global_mouse_position() - global_position).normalized()
			if aim_dir.length() < 0.01:
				aim_dir = _facing_vector()
			_facing = _vec_to_dir8(aim_dir)
			for i in range(2):
				var spread := -0.06 if i == 0 else 0.06
				_spawn_wind_projectile(aim_dir.rotated(spread), dmg, false, class_spec, dmg_mult)
			_celebrate(accent)
			_start_weapon_swing()
			_swing_uses_body_attack = true
			_swing_arc_spawned = false
			_swing_aim_dir = _facing_vector()
			_play_anim("attack_" + _facing, 1.25, true)
			_float_message("%s!" % skill_name, accent, 18)
			status_message.emit("施放【%s】連續射擊 2 發！" % skill_name)
		"druid":
			var heal_amt := maxi(10, int(get_combat_stats().get("attack", 12)))
			var before_hp := hp
			hp = mini(max_hp, hp + heal_amt)
			if not computed_stats.is_empty():
				computed_stats["hp"] = hp
			var gained := hp - before_hp
			if gained > 0:
				hp_changed.emit(hp, max_hp)
			_celebrate(accent)
			_float_message("%s +%d HP" % [skill_name, gained], accent, 17)
			status_message.emit("施放【%s】回復 %d 點生命值！" % [skill_name, gained])
		"mage":
			var rng_px := float(skill.get("range", 280.0))
			var chain_r := float(skill.get("chain_radius", 160.0))
			var dmg_mult := float(skill.get("damage_mult", 1.8))
			var primary: Node2D = null
			var best_dist := rng_px
			for enemy in get_tree().get_nodes_in_group("enemies"):
				if not (enemy is Node2D) or not is_instance_valid(enemy) or enemy.is_queued_for_deletion():
					continue
				var d := global_position.distance_to((enemy as Node2D).global_position)
				if d <= best_dist:
					best_dist = d
					primary = enemy as Node2D
			var hit_count := 0
			if primary != null:
				var res1 := resolve_attack_against(primary, dmg_mult)
				apply_attack_result(primary, res1, (primary.global_position - global_position).normalized() * 180.0)
				if bool(res1.get("hit", false)):
					hit_count += 1
				var secondary: Node2D = null
				var best_chain := chain_r
				for enemy in get_tree().get_nodes_in_group("enemies"):
					if enemy == primary or not (enemy is Node2D) or not is_instance_valid(enemy) or enemy.is_queued_for_deletion():
						continue
					var d2 := primary.global_position.distance_to((enemy as Node2D).global_position)
					if d2 <= best_chain:
						best_chain = d2
						secondary = enemy as Node2D
				if secondary != null:
					var res2 := resolve_attack_against(secondary, dmg_mult)
					apply_attack_result(secondary, res2, (secondary.global_position - primary.global_position).normalized() * 140.0)
					if bool(res2.get("hit", false)):
						hit_count += 1
			_celebrate(accent)
			_start_weapon_swing()
			_swing_uses_body_attack = true
			_swing_arc_spawned = false
			_swing_aim_dir = _facing_vector()
			_play_anim("attack_" + _facing, 1.2, true)
			_float_message("%s!" % skill_name, accent, 18)
			status_message.emit("施放【%s】命中 %d 個目標！" % [skill_name, hit_count])
		"scout":
			var dur := float(skill.get("buff_duration", 3.5))
			skill_buff_timer = dur
			guaranteed_crit_timer = dur
			_skill_speed_mult = float(skill.get("speed_mult", 1.32))
			recalculate_stats()
			var move_input := Input.get_vector("move_left", "move_right", "move_up", "move_down")
			var dash_dir := move_input.normalized() if move_input.length() > 0.1 else _facing_vector()
			_facing = _vec_to_dir8(dash_dir)
			var dash_dist := float(skill.get("dash_distance", 84.0))
			move_and_collide(dash_dir * dash_dist)
			_celebrate(accent)
			_float_message("%s！必暴擊" % skill_name, accent, 17)
			status_message.emit("施放【%s】！%.1f 秒內必定暴擊且移速提升！" % [skill_name, dur])
		"wind_mage":
			var bolt_count := int(skill.get("bolt_count", 6))
			var dmg_mult := float(skill.get("damage_mult", 1.25))
			var dmg := maxi(1, int(round(float(int(get_combat_stats().get("attack", 12))) * dmg_mult)))
			var base_angle := _facing_vector().angle()
			for i in range(bolt_count):
				var dir := Vector2.RIGHT.rotated(base_angle + TAU * float(i) / float(bolt_count))
				_spawn_wind_projectile(dir, dmg, false, class_spec, dmg_mult)
			_celebrate(accent)
			_attack_timer = ATTACK_DURATION
			_play_anim("attack_" + _facing, 1.15, true)
			_float_message("%s!" % skill_name, accent, 18)
			status_message.emit("施放【%s】！釋放 %d 道穿透風刃！" % [skill_name, bolt_count])
		_:
			var dur := float(skill.get("buff_duration", 2.5))
			skill_buff_timer = dur
			_skill_speed_mult = float(skill.get("speed_mult", 1.38))
			recalculate_stats()
			var heal_amt := int(skill.get("heal", 20))
			var before_hp := hp
			hp = mini(max_hp, hp + heal_amt)
			if not computed_stats.is_empty():
				computed_stats["hp"] = hp
			var gained := hp - before_hp
			if gained > 0:
				hp_changed.emit(hp, max_hp)
			_celebrate(accent)
			_float_message("%s +%d HP" % [skill_name, gained] if gained > 0 else "%s!" % skill_name, accent, 17)
			status_message.emit("施放【%s】！移速提升 %.1f 秒%s" % [skill_name, dur, ("並回復 %d HP" % gained) if gained > 0 else ""])

	_emit_skill_state()
	return true

func _spawn_whirlwind_vfx() -> void:
	if not is_inside_tree():
		return
	for i in range(4):
		var arc := Sprite2D.new()
		arc.texture = PixelArt.get_tex("swing_arc")
		var ang := float(i) * PI * 0.5
		arc.z_index = 6
		arc.position = Vector2(0.0, -18.0) + Vector2.RIGHT.rotated(ang) * 26.0
		arc.rotation = ang
		arc.scale = Vector2(1.45, 1.45)
		arc.modulate = Color(1.0, 0.72, 0.25, 0.95)
		arc.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
		add_child(arc)
		var tw := arc.create_tween()
		tw.set_parallel(true)
		tw.tween_property(arc, "rotation", ang + PI * 0.75, 0.24).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		tw.tween_property(arc, "scale", Vector2(2.15, 2.15), 0.24).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		tw.tween_property(arc, "modulate:a", 0.0, 0.24).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
		tw.chain().tween_callback(arc.queue_free)

## DEC-349: the interact key uses the closest target around the player, never the mouse position.
func _do_secondary_action() -> void:
	if ui_modal_open or transition_locked or world_ref == null:
		return
	world_ref.interact_nearest(self)

func record_combat_hit(enemy: Node) -> void:
	last_combat_target = weakref(enemy)
	last_combat_time = Time.get_ticks_msec() / 1000.0

func clear_combat_targets() -> void:
	clear_mouse_move_target()
	last_combat_target = null
	last_attacker_enemy = null
	last_combat_time = 0.0

func is_dead() -> bool:
	return _is_dead

func can_invite_bot_level(bot_level: int) -> bool:
	return level >= JOB_ADVANCE_LEVEL or bot_level <= maxi(level + 3, 5)

func _apply_hp_loss(dmg: int, knockback: Vector2, source_enemy: Node = null) -> void:
	leave_garden_bench()
	if is_instance_valid(source_enemy):
		last_attacker_enemy = weakref(source_enemy)
	hp = maxi(0, hp - dmg)
	if not computed_stats.is_empty():
		computed_stats["hp"] = hp
	_invuln_timer = 0.72
	_hurt_flash_timer = 0.22
	_knock_vel = Vector2.ZERO if is_super_armor() else knockback
	hp_changed.emit(hp, max_hp)
	if hp <= 0:
		_is_dead = true
		Sfx.play("death_female" if gender == "female" else "death_male")
		base_shield.refill(false)
		base_shield.set_hidden(true)
		enemy_slow_timer = 0.0
		skill_input_buffer.clear()
		if skill_executor != null:
			skill_executor.interrupt("death")
		skill_invincible_timer = 0.0
		clear_mouse_move_target()
		_death_timer = DEATH_DURATION
		_jump_timer = 0.0
		_swing_timer = 0.0
		_swing_uses_body_attack = false
		_swing_arc_spawned = false
		_end_skill_swing()
		_attack_timer = 0.0
		_tool_sprite.visible = false
		if _offhand_sprite != null:
			_offhand_sprite.visible = false
		_play_anim("die_" + _facing, 1.0, true)

## `is_dot`: a damage-over-time tick. It is not a hit: it takes HP past the base shield (switchable:
## `shield.dot_takes_layer`) and past the short post-hit invulnerability, and starts neither that
## invulnerability nor a knockback. Skill invincibility still blocks it.
func take_damage(amount: int, knockback: Vector2, source_enemy: Node = null, is_dot: bool = false) -> void:
	if is_instance_valid(world_ref) and world_ref.has_method("allows_sky_hit") and not world_ref.allows_sky_hit(source_enemy, self):
		return
	var plain_dot: bool = is_dot and not base_shield.dot_takes_layer()
	if _is_dead or (_invuln_timer > 0.0 and not plain_dot):
		return
	if has_skill_invincibility():
		_float_message("無敵", Color("#fde68a"), 15)
		return
	if not plain_dot and _absorb_with_shield(knockback, source_enemy):
		return
	var mitigated := maxi(1, amount - get_equipment_defense_bonus())
	var invuln_before := _invuln_timer
	var knock_before := _knock_vel
	if not plain_dot:
		base_shield.note_hit()
	_apply_hp_loss(mitigated, knockback, source_enemy)
	if not plain_dot and not _is_dead:
		Sfx.play("hurt")
	if plain_dot:
		_invuln_timer = invuln_before
		_knock_vel = knock_before

func take_combat_hit(attacker_stats: Dictionary, skill_mult: float, knockback: Vector2, source_enemy: Node = null, rng_rolls: Dictionary = {}) -> Dictionary:
	if is_instance_valid(world_ref) and world_ref.has_method("allows_sky_hit") and not world_ref.allows_sky_hit(source_enemy, self):
		return {"hit": false, "ignored": true}
	if _is_dead or _invuln_timer > 0.0:
		return {"hit": false, "ignored": true}
	var defender_stats := get_combat_stats()
	if has_skill_invincibility():
		defender_stats = defender_stats.duplicate()
		defender_stats["invincible"] = true
	var res := CombatResolver.resolve_hit(attacker_stats, defender_stats, {"skill_mult": skill_mult}, rng_rolls, _get_combat_params())
	if not bool(res.get("hit", false)):
		_invuln_timer = 0.25
		_float_message("MISS", Color("#38bdf8"), 15)
		return res
	if bool(res.get("invincible_blocked", false)):
		_float_message("無敵", Color("#38bdf8"), 15)
		return res
	if _absorb_with_shield(knockback, source_enemy):
		res["shield_absorbed"] = true
		return res
	base_shield.note_hit()
	_apply_hp_loss(int(res.get("total_damage", 1)), knockback, source_enemy)
	if not _is_dead:
		Sfx.play("hurt")
	return res

## BOSS-FIGHT-001: a boss ultimate. Costs `share` of the maximum HP whatever the shield, the defense
## or the short post-hit invulnerability; only skill invincibility stops it. Returns true when it hit.
func take_unblockable_hit(share: float, knockback: Vector2, source_enemy: Node = null) -> bool:
	if _is_dead:
		return false
	if has_skill_invincibility():
		_float_message("無敵", Color("#38bdf8"), 15)
		return false
	base_shield.note_hit()
	_apply_hp_loss(maxi(1, roundi(max_hp * share)), knockback, source_enemy)
	if not _is_dead:
		Sfx.play("hurt")
	return true

## SHIELD-001: a real hit while the base shield has layers takes one layer and no HP. By default
## (DEC-371, switchable in `shield`) the short post-hit invulnerability still starts, so a crowd
## cannot strip every layer in one instant, and the hit neither knocks back nor flashes red.
func _absorb_with_shield(knockback: Vector2, source_enemy: Node) -> bool:
	if not bool(base_shield.absorb_on(self, world_ref)["absorbed"]):
		return false
	Sfx.play("shield_block")
	leave_garden_bench()
	if is_instance_valid(source_enemy):
		last_attacker_enemy = weakref(source_enemy)
	var invuln: float = base_shield.absorbed_invuln_sec()
	if invuln > 0.0:
		_invuln_timer = invuln
	if base_shield.keeps_knockback() and not is_super_armor():
		_knock_vel = knockback
	if base_shield.shows_hurt_flash():
		_hurt_flash_timer = 0.22
	return true

## Attack values of this moment. Passed as extra_spec of a hit that lands later, so switching the
## hotbar weapon in between does not change the damage.
func snapshot_attack() -> Dictionary:
	return {"attacker_stats": get_combat_stats(), "guaranteed_crit": guaranteed_crit_timer > 0.0}

func resolve_attack_against(enemy: Node, skill_mult: float = 1.0, extra_spec: Dictionary = {}, rng_rolls: Dictionary = {}) -> Dictionary:
	var attacker: Dictionary = extra_spec["attacker_stats"] if extra_spec.has("attacker_stats") else get_combat_stats()
	var defender: Dictionary
	if is_instance_valid(enemy) and enemy.has_method("get_combat_stats"):
		defender = enemy.get_combat_stats(level)
	else:
		defender = {
			"level": 1,
			"defense": 0,
			"evasion": 0,
			"crit_resist": 0.0,
			"hp": int(enemy.get("hp")) if (is_instance_valid(enemy) and "hp" in enemy) else 100,
		}
	var spec := extra_spec.duplicate()
	spec["skill_mult"] = skill_mult
	if not spec.erase("attacker_stats") and guaranteed_crit_timer > 0.0:
		spec["guaranteed_crit"] = true
	return CombatResolver.resolve_hit(attacker, defender, spec, rng_rolls, _get_combat_params())

func apply_attack_result(enemy: Node, res: Dictionary, knockback: Vector2) -> void:
	if not is_instance_valid(enemy) or enemy.is_queued_for_deletion():
		return
	if is_instance_valid(world_ref) and world_ref.has_method("allows_sky_hit") and not world_ref.allows_sky_hit(self, enemy):
		return
	if not bool(res.get("hit", false)):
		HitFeedback.show_text(enemy, world_ref, "MISS", Color("#94a3b8"))
		return
	if bool(res.get("invincible_blocked", false)):
		HitFeedback.show_text(enemy, world_ref, "無敵", Color("#38bdf8"))
		return
	record_combat_hit(enemy)
	# Ninja hits drain from the life the enemy really lost (overkill excluded); a target without
	# an hp field counts its whole hit.
	var tracks_hp := res.has("ninja_drain") and "hp" in enemy
	var hp_before := int(enemy.get("hp")) if tracks_hp else 0
	enemy.take_damage(int(res.get("total_damage", 1)), knockback, bool(res.get("is_crit", false)), self)
	if _shadow_sync_depth > 0 and skill_executor != null and skill_executor.shadow_left > 0.0:
		_queue_shadow_hit(enemy, int(res.get("total_damage", 1)), bool(res.get("is_crit", false)), knockback)
	var heal := int(res.get("lifesteal_heal", 0))
	if res.has("ninja_drain"):
		var effective := int(res["total_damage"])
		if tracks_hp:
			var remaining := maxi(0, int(enemy.get("hp"))) if is_instance_valid(enemy) else 0
			effective = clampi(hp_before - remaining, 0, effective)
		res["effective"] = effective
		# The fraction left over carries to the cast's next blow, so small echoes still add up.
		var owed := effective * float(res["ninja_drain"]) + float(res.get("ninja_drain_carry", 0.0))
		heal = floori(owed + 0.000001)
		res["ninja_drain_rest"] = maxf(0.0, owed - heal)
	if heal > 0 and not _is_dead:
		var before := hp
		hp = mini(max_hp, hp + heal)
		if not computed_stats.is_empty():
			computed_stats["hp"] = hp
		if hp > before:
			hp_changed.emit(hp, max_hp)

func get_item_count(item_id: String) -> int:
	var total := 0
	for i in range(1, TOTAL_SLOTS):
		var s: Dictionary = slots[i]
		if s.get("id", "") == item_id:
			total += int(s.get("count", 0))
	return total

func consume_item(item_id: String, amount: int) -> bool:
	if get_item_count(item_id) < amount:
		return false
	var rem := amount
	# Never clear Slot 0 (locked class default weapon)
	for i in range(1, TOTAL_SLOTS):
		if slots[i].get("id", "") == item_id:
			var cur: int = int(slots[i]["count"])
			var take := mini(cur, rem)
			cur -= take
			rem -= take
			if cur <= 0:
				slots[i] = {}
			else:
				slots[i]["count"] = cur
			if rem <= 0:
				break
	recalculate_stats()
	inventory_changed.emit()
	_apply_character_frames(false)
	_refresh_held_tool()
	_refresh_offhand_sprite()
	return true

func reset_new_character() -> void:
	clear_mouse_move_target()
	character_name = ""
	account_job_id = "novice"
	equipment_slots = {}
	_ensure_equipment_slots()
	starter_weapon_id = ""
	unspent_stat_points = 0
	allocated_stats = {"attack": 0, "defense": 0, "max_hp": 0, "hit": 0, "evasion": 0}
	var empty_slots: Array[Dictionary] = []
	empty_slots.resize(TOTAL_SLOTS)
	for i in range(TOTAL_SLOTS):
		empty_slots[i] = {}
	restore_progress({
		"level": 1,
		"exp": 0,
		"hp": MAX_HP,
		"gold": 0,
		"job_id": "novice",
		"job_tier": 0,
		"unlocked_skill_ids": [],
		"gender": "male",
		"slots": empty_slots,
		"selected_slot": 0,
		"unspent_stat_points": 0,
		"allocated_stats": {"attack": 0, "defense": 0, "max_hp": 0, "hit": 0, "evasion": 0},
	})

func apply_inventory_slots(inv_slots: Array) -> void:
	slots.resize(TOTAL_SLOTS)
	for i in range(1, TOTAL_SLOTS):
		if i < inv_slots.size() and inv_slots[i] is Dictionary:
			slots[i] = (inv_slots[i] as Dictionary).duplicate(true)
		else:
			slots[i] = {}
	_inventory_updated()

func _clone_slots() -> Array[Dictionary]:
	var copy: Array[Dictionary] = []
	copy.resize(TOTAL_SLOTS)
	for i in range(TOTAL_SLOTS):
		if i < slots.size() and not slots[i].is_empty():
			copy[i] = slots[i].duplicate(true)
		else:
			copy[i] = {}
	return copy

func _get_combat_config() -> Dictionary:
	var tree := get_tree()
	if tree != null and tree.root != null:
		var gc := tree.root.get_node_or_null("GameConfig")
		if gc != null and gc.has_method("get_section"):
			var sec: Variant = gc.call("get_section", "combat")
			if sec is Dictionary:
				return sec as Dictionary
	return {}

func _get_combat_params() -> CombatResolver.CombatParams:
	if _combat_params != null:
		return _combat_params
	var cfg := _get_combat_config()
	if not cfg.is_empty():
		_combat_params = CombatResolver.compile_params(cfg)
		return _combat_params
	return CombatResolver.compile_params({})

func get_max_level() -> int:
	return int(_get_combat_config().get("max_level", MAX_LEVEL))

func _sanitize_allocated_stats(raw: Variant) -> Dictionary:
	var out: Dictionary = {}
	var src: Dictionary = raw as Dictionary if raw is Dictionary else {}
	for key: String in STAT_ALLOC_KEYS:
		out[key] = maxi(0, int(src.get(key, 0)))
	return out

func restore_progress(data: Dictionary) -> void:
	var cap_lv := get_max_level()
	level = clampi(int(data.get("level", 1)), 1, cap_lv)
	exp = maxi(0, int(data.get("exp", 0))) if level < cap_lv else 0
	gold = maxi(0, int(data.get("gold", 0)))
	unspent_stat_points = maxi(0, int(data.get("unspent_stat_points", 0)))
	allocated_stats = _sanitize_allocated_stats(data.get("allocated_stats", {}))
	var raw_slots: Array = data.get("slots", [])
	slots.resize(TOTAL_SLOTS)
	for i in range(TOTAL_SLOTS):
		if i < raw_slots.size() and raw_slots[i] is Dictionary:
			slots[i] = (raw_slots[i] as Dictionary).duplicate(true)
		else:
			slots[i] = {}
	selected_slot = clampi(int(data.get("selected_slot", 0)), 0, HOTBAR_SLOTS - 1)
	_is_dead = false
	base_shield.refill(false) # never saved: a loaded character starts with a full shield
	base_shield.set_hidden(false)
	clear_mouse_move_target()
	_invuln_timer = 0.0
	_hurt_flash_timer = 0.0
	_jump_timer = 0.0
	_action_cd = 0.0
	_knock_vel = Vector2.ZERO
	_move_vel = Vector2.ZERO
	velocity = Vector2.ZERO
	_facing = "s"
	var norm_job := JobSystemScript.normalize_job_id(str(data.get("job_id", "novice")))
	account_job_id = norm_job
	set_character(norm_job, str(data.get("gender", "male")))
	var raw_tier: int = int(data.get("job_tier", 1 if job_id != "novice" else 0))
	var raw_skills: Variant = data.get("unlocked_skill_ids", [])
	var skills_arr: Array = raw_skills as Array if raw_skills is Array else []
	var sanitized_job := JobSystemScript.sanitize_job_state(job_id, raw_tier, skills_arr)
	job_tier = int(sanitized_job["job_tier"])
	unlocked_skill_ids = (sanitized_job["unlocked_skill_ids"] as Array[String]).duplicate()
	hp = clampi(int(data.get("hp", max_hp)), 1, max_hp)
	select_slot(selected_slot)
	_refresh_offhand_sprite()
	hp_changed.emit(hp, max_hp)
	progression_changed.emit(level, exp, get_exp_to_next(), gold)

func recalculate_stats(emit_signal: bool = true) -> void:
	_ensure_equipment_slots()
	var cfg := _get_combat_config()
	var spec: Dictionary = ItemDB.get_class_spec(job_id)
	var eq_agg := EquipmentInstance.aggregate_equipped_stats(equipment_slots)
	var flat: Dictionary = (eq_agg["flat"] as Dictionary).duplicate()
	var pct: Dictionary = (eq_agg["pct"] as Dictionary).duplicate()
	var has_eq_weapon: bool = bool(eq_agg["has_weapon"])
	var using_default := _is_using_default_weapon()

	if using_default:
		if not has_eq_weapon:
			var fallback_id := starter_weapon_id if (job_id == "novice" and starter_weapon_id != "") else get_default_weapon_id(job_id)
			if fallback_id != "" and fallback_id != "class_unarmed":
				var winfo := ItemDB.get_item(fallback_id)
				var cat := str(winfo.get("category", ""))
				if cat == "weapon" or cat == "class_weapon":
					flat["attack"] = int(flat.get("attack", 0)) + int(winfo.get("attack", winfo.get("damage", 0)))
					flat["hit"] = int(flat.get("hit", 0)) + int(winfo.get("hit_bonus", 0))
					flat["weapon_crit_rate"] = float(flat.get("weapon_crit_rate", 0.0)) + float(winfo.get("crit_bonus", 0.0))
	else:
		var sel_slot: Dictionary = slots[selected_slot] if (selected_slot >= 0 and selected_slot < slots.size()) else {}
		var active_id := str(sel_slot.get("id", ""))
		if active_id != "" and active_id != "class_unarmed":
			var winfo := ItemDB.get_item(active_id)
			var cat := str(winfo.get("category", ""))
			if cat == "weapon" or cat == "class_weapon":
				if has_eq_weapon:
					var eq_wpn := get_equipped_item("weapon")
					var eq_wpn_stats := EquipmentInstance.get_effective_stats(eq_wpn)
					flat["attack"] = int(flat.get("attack", 0)) - int(eq_wpn_stats.get("attack", 0))
					flat["hit"] = int(flat.get("hit", 0)) - int(eq_wpn_stats.get("hit", 0))
					flat["weapon_crit_rate"] = float(flat.get("weapon_crit_rate", 0.0)) - float(eq_wpn_stats.get("crit_rate", 0.0))
				if sel_slot.has("base_stats") and sel_slot["base_stats"] is Dictionary and not (sel_slot["base_stats"] as Dictionary).is_empty():
					var hot_stats := EquipmentInstance.get_effective_stats(sel_slot)
					flat["attack"] = int(flat.get("attack", 0)) + int(hot_stats.get("attack", 0))
					flat["hit"] = int(flat.get("hit", 0)) + int(hot_stats.get("hit", 0))
					flat["weapon_crit_rate"] = float(flat.get("weapon_crit_rate", 0.0)) + float(hot_stats.get("crit_rate", 0.0))
				else:
					flat["attack"] = int(flat.get("attack", 0)) + int(winfo.get("attack", winfo.get("damage", 0)))
					flat["hit"] = int(flat.get("hit", 0)) + int(winfo.get("hit_bonus", 0))
					flat["weapon_crit_rate"] = float(flat.get("weapon_crit_rate", 0.0)) + float(winfo.get("crit_bonus", 0.0))

	var class_crit_bonus := maxf(0.0, float(spec.get("crit_chance", 0.05)) - 0.05)
	var move_speed_pct := (float(spec.get("speed_mult", 1.0)) * (_skill_speed_mult if skill_buff_timer > 0.0 else 1.0)) - 1.0
	flat["max_hp"] = int(flat.get("max_hp", 0)) + int(spec.get("hp_bonus", 0))
	flat["attack"] = int(flat.get("attack", 0)) + int(spec.get("atk_bonus", 0))
	flat["defense"] = int(flat.get("defense", 0)) + get_equipment_defense_bonus()
	flat["crit_rate"] = float(flat.get("crit_rate", 0.0)) + class_crit_bonus
	flat["move_speed_pct"] = float(flat.get("move_speed_pct", 0.0)) + move_speed_pct

	computed_stats = StatCalculator.compute_stats({
		"level": level,
		"level_growth": JobSystemScript.get_level_growth(job_id),
		"allocated_points": allocated_stats,
		"flat": flat,
		"pct": pct,
		"current_hp": hp,
	}, cfg)
	max_hp = int(computed_stats["max_hp"])
	hp = int(computed_stats["hp"])
	var gains_v: Variant = cfg.get("stat_point_gains", {})
	var atk_gain: int = int((gains_v as Dictionary).get("attack", 1)) if gains_v is Dictionary else 1
	base_attack = int(allocated_stats.get("attack", 0)) * atk_gain + int(spec.get("atk_bonus", 0))
	if emit_signal:
		stats_changed.emit(computed_stats, unspent_stat_points, allocated_stats.duplicate())

func get_combat_stats() -> Dictionary:
	if computed_stats.is_empty():
		recalculate_stats()
	var stats := computed_stats.duplicate()
	stats["hp"] = hp
	stats["max_hp"] = max_hp
	stats["level"] = level
	stats["invincible"] = false
	return stats

func allocate_stat(stat_key: String, points: int = 1) -> bool:
	if points <= 0 or not (stat_key in STAT_ALLOC_KEYS) or unspent_stat_points < points:
		return false
	unspent_stat_points -= points
	allocated_stats[stat_key] = int(allocated_stats.get(stat_key, 0)) + points
	var old_max_hp := max_hp
	recalculate_stats()
	if max_hp != old_max_hp:
		hp_changed.emit(hp, max_hp)
	stat_allocated.emit(stat_key, points)
	return true

func get_exp_to_next(lv: int = -1) -> int:
	var curve: Variant = _get_combat_config().get("exp_curve", {})
	return ExpCurve.to_next(level if lv < 0 else lv, curve as Dictionary if curve is Dictionary else {})

func _float_message(message: String, tint: Color, size: int = 16) -> void:
	if is_instance_valid(world_ref) and world_ref.has_method("spawn_floating_text"):
		world_ref.spawn_floating_text(global_position + Vector2.UP * 48, message, tint, size)

func gain_exp(amount: int) -> void:
	var cap_lv := get_max_level()
	if amount <= 0 or level >= cap_lv:
		if level >= cap_lv:
			exp = 0
		return
	exp = SafeMath.safe_add(exp, amount)
	var old_level := level
	while level < cap_lv and exp >= get_exp_to_next():
		exp -= get_exp_to_next()
		level += 1
	if level >= cap_lv:
		level = cap_lv
		exp = 0
	var gained := level - old_level
	if gained > 0:
		var pts_per_lv := int(_get_combat_config().get("stat_points_per_level", 5))
		unspent_stat_points += gained * pts_per_lv
		recalculate_stats(false)
		hp = max_hp
		if not computed_stats.is_empty():
			computed_stats["hp"] = hp
		hp_changed.emit(hp, max_hp)
		Sfx.play("level_up")
		_float_message("LEVEL UP! Lv.%d" % level, Color.GOLD, 23)
		_celebrate(Color.GOLD)
		var unlocked := old_level < JobSystemScript.get_tier_required_level(1) and can_advance_job()
		if unlocked:
			status_message.emit("已達 Lv.10，可前往對應職業村莊向教官轉職！")
		leveled_up.emit(level, unlocked)
		stats_changed.emit(computed_stats, unspent_stat_points, allocated_stats.duplicate())
	progression_changed.emit(level, exp, get_exp_to_next(), gold)

func _celebrate(tint: Color) -> void:
	var burst := CPUParticles2D.new()
	burst.one_shot = true
	burst.amount = 20
	burst.lifetime = 0.65
	burst.explosiveness = 1.0
	burst.spread = 180.0
	burst.initial_velocity_min = 30.0
	burst.initial_velocity_max = 65.0
	burst.gravity = Vector2(0, -30)
	burst.color = tint
	burst.z_index = 8
	add_child(burst)
	burst.position = Vector2.UP * 20
	burst.finished.connect(burst.queue_free)
	burst.emitting = true

func add_gold(amount: int) -> void:
	if amount > 0:
		gold += amount
		progression_changed.emit(level, exp, get_exp_to_next(), gold)

func spend_gold(amount: int) -> bool:
	if amount <= 0:
		return true
	if gold < amount:
		return false
	gold -= amount
	progression_changed.emit(level, exp, get_exp_to_next(), gold)
	return true

## ENH-002: the item at a forge location. `where` is "equipped" (key = slot id such as "weapon")
## or "bag" (key = inventory index). Returns {} when there is no equipment there.
func get_forge_item(where: String, key: Variant) -> Dictionary:
	if where == "equipped":
		return get_equipped_item(str(key))
	if where == "bag":
		var idx := int(key)
		if _movable(idx) and EquipmentInstance.is_equipment_entry(slots[idx]):
			return slots[idx]
	return {}

## Every piece of equipment the forge panel can enhance: the seven worn slots first, then the bag.
func list_forge_items() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	_ensure_equipment_slots()
	for slot_key: String in EquipmentInstance.SLOT_ORDER:
		var worn := get_equipped_item(slot_key)
		if EquipmentInstance.is_equipment_entry(worn):
			out.append({"where": "equipped", "key": slot_key, "item": worn})
	for i in range(1, TOTAL_SLOTS):
		if EquipmentInstance.is_equipment_entry(slots[i]):
			out.append({"where": "bag", "key": i, "item": slots[i]})
	return out

## ENH-002: one enhancement step, all or nothing. Every check runs before anything changes; then
## stones and gold are taken, the item's level and stats are updated and the signals fire once.
## `expected_level` is the level the caller saw: a repeated click or a retry that arrives after
## the first one went through no longer matches and is refused, so one click = at most one step.
func enhance_equipment(where: String, key: Variant, expected_level: int) -> Dictionary:
	var item := get_forge_item(where, key)
	if item.is_empty():
		return {"ok": false, "reason": "not_equipment", "message": "請選擇一件裝備"}
	var cur := maxi(0, int(item.get("enhance_level", 0)))
	if cur != expected_level:
		return {"ok": false, "reason": "stale", "message": "裝備狀態已變更，請重新確認"}
	var stones_owned := get_item_count(Enhancement.ITEM_ID)
	var pv := Enhancement.preview(item, stones_owned, gold)
	if not bool(pv.get("ok", false)) or not bool(pv.get("affordable", false)):
		var msg := str(pv.get("message", "無法強化"))
		status_message.emit(msg)
		return {"ok": false, "reason": str(pv.get("reason", "")), "message": msg}
	var need_stones := int(pv["stones"])
	var need_gold := int(pv["gold"])
	var updated := item.duplicate(true)
	updated["enhance_level"] = int(pv["target_level"])
	updated["base_stats"] = (pv["next_stats"] as Dictionary).duplicate(true)
	# Commit: nothing below can fail (amounts were checked above).
	_take_items_silent(Enhancement.ITEM_ID, need_stones)
	gold -= need_gold
	if where == "equipped":
		equipment_slots[str(key)] = updated
	else:
		slots[int(key)] = updated
	var old_max_hp := max_hp
	_inventory_updated()
	if max_hp != old_max_hp:
		hp_changed.emit(hp, max_hp)
	if where == "equipped":
		equipment_changed.emit(equipment_slots.duplicate(true))
	progression_changed.emit(level, exp, get_exp_to_next(), gold)
	var msg_ok := "強化成功！%s" % EquipmentInstance.format_display_name(updated)
	status_message.emit(msg_ok)
	return {
		"ok": true, "reason": "", "message": msg_ok,
		"item": updated.duplicate(true),
		"spent_stones": need_stones, "spent_gold": need_gold,
	}

## AFX-002: spends one magnifier to reveal an item's potential, all or nothing. The potential was
## fixed when the item dropped; nothing is rolled here. `where` / `key` as in get_forge_item().
## `instance_id` is the item the caller saw, so a late click cannot appraise whatever was moved
## into that slot; an item that is already appraised is refused and costs nothing.
func appraise_equipment(where: String, key: Variant, instance_id: String) -> Dictionary:
	var item := get_forge_item(where, key)
	if item.is_empty():
		return {"ok": false, "reason": "not_equipment", "message": "請選擇一件裝備"}
	if str(item.get("instance_id", "")) != instance_id:
		return {"ok": false, "reason": "stale", "message": "裝備狀態已變更，請重新確認"}
	if not Appraisal.needs_appraisal(item):
		return {"ok": false, "reason": "already_appraised", "message": "這件裝備已經鑑定過"}
	if get_item_count(Appraisal.ITEM_ID) < 1:
		var msg := "放大鏡不足，可向補給商人購買"
		status_message.emit(msg)
		return {"ok": false, "reason": "no_magnifier", "message": msg}
	var updated := item.duplicate(true)
	updated["appraised"] = true
	# Commit: nothing below can fail.
	_take_items_silent(Appraisal.ITEM_ID, 1)
	if where == "equipped":
		equipment_slots[str(key)] = updated
	else:
		slots[int(key)] = updated
	var old_max_hp := max_hp
	_inventory_updated()
	if max_hp != old_max_hp:
		hp_changed.emit(hp, max_hp)
	if where == "equipped":
		equipment_changed.emit(equipment_slots.duplicate(true))
	var msg_ok := "鑑定完成！%s" % EquipmentInstance.format_display_name(updated)
	status_message.emit(msg_ok)
	return {"ok": true, "reason": "", "message": msg_ok, "item": updated.duplicate(true)}

## AFX-004: spends reforge stones to reroll every affix that is not locked, all or nothing.
## `seen_affixes` is what the caller showed: a repeated click or a retry no longer matches after
## the first one went through and is refused. `locked` holds the indexes to keep.
func reforge_equipment(where: String, key: Variant, instance_id: String, seen_affixes: Array, locked: Array, rng: RandomNumberGenerator = null) -> Dictionary:
	var item := get_forge_item(where, key)
	if item.is_empty() or str(item.get("instance_id", "")) != instance_id or item.get("affixes", []) != seen_affixes:
		return {"ok": false, "reason": "stale", "message": "裝備狀態已變更，請重新確認"}
	var pv := Reforge.preview(item, locked, get_item_count(Reforge.ITEM_ID))
	if not bool(pv["affordable"]):
		return {"ok": false, "reason": str(pv["reason"]), "message": str(pv["message"])}
	if rng == null:
		rng = RandomNumberGenerator.new()
		rng.randomize()
	var updated := item.duplicate(true)
	updated["affixes"] = Reforge.reroll(item, locked, level, rng)
	# Commit: nothing below can fail.
	_take_items_silent(Reforge.ITEM_ID, int(pv["stones"]))
	if where == "equipped":
		equipment_slots[str(key)] = updated
	else:
		slots[int(key)] = updated
	var old_max_hp := max_hp
	_inventory_updated()
	if max_hp != old_max_hp:
		hp_changed.emit(hp, max_hp)
	if where == "equipped":
		equipment_changed.emit(equipment_slots.duplicate(true))
	return {"ok": true, "reason": "", "message": "重鑄完成，已換上新潛能", "item": updated.duplicate(true), "spent_stones": int(pv["stones"])}

## DIS-001: turns bag items into stones. One item that is missing, locked or not eligible, or no
## room for the stones, refuses the whole batch and changes nothing.
func dismantle_equipment(instance_ids: Array) -> Dictionary:
	var updated := _clone_slots()
	var wanted := {}
	for id: Variant in instance_ids:
		wanted[str(id)] = true
	var stones := 0
	var found := 0
	for i in range(1, TOTAL_SLOTS):
		var item := updated[i]
		if not wanted.has(str(item.get("instance_id", ""))) or not Reforge.is_eligible(item):
			continue
		if bool(item.get("locked", false)):
			return {"ok": false, "reason": "locked", "message": "鎖定的裝備無法分解"}
		stones += Reforge.dismantle_yield(item)
		found += 1
		updated[i] = {}
	if found == 0 or found != wanted.size():
		return {"ok": false, "reason": "stale", "message": "背包內容已變更，請重新勾選"}
	for id: String in [Enhancement.ITEM_ID, Reforge.ITEM_ID]:
		if not _insert_into(updated, id, stones, true):
			return {"ok": false, "reason": "inventory_full", "message": "背包空間不足，放不下分解得到的石頭"}
	slots = updated
	_inventory_updated()
	return {"ok": true, "reason": "", "message": "已分解 %d 件，獲得強化石 ×%d、潛能重鑄石 ×%d" % [found, stones, stones], "count": found, "stones": stones}

## Locked gear cannot be dismantled or sold.
func set_equipment_locked(where: String, key: Variant, instance_id: String, locked: bool) -> bool:
	var item := get_forge_item(where, key)
	if item.is_empty() or str(item.get("instance_id", "")) != instance_id:
		return false
	item["locked"] = locked
	inventory_changed.emit()
	return true

## Removes `amount` of an item from the bag (never slot 0) without emitting signals; callers
## check the count first and emit once after the whole change.
func _take_items_silent(item_id: String, amount: int) -> void:
	var rem := amount
	for i in range(1, TOTAL_SLOTS):
		if rem <= 0:
			break
		if str(slots[i].get("id", "")) == item_id:
			var cur: int = int(slots[i].get("count", 0))
			var take := mini(cur, rem)
			cur -= take
			rem -= take
			if cur <= 0:
				slots[i] = {}
			else:
				slots[i]["count"] = cur

func buy_shop_item(item_id: String, amount: int, total_cost: int) -> bool:
	if amount <= 0 or total_cost < 0 or ItemDB.get_item(item_id).is_empty():
		return false
	if gold < total_cost:
		status_message.emit("金幣不足！（需要 %d G，目前 %d G）" % [total_cost, gold])
		return false
	var updated := _clone_slots()
	if not _insert_into(updated, item_id, amount, true):
		backpack_full.emit()
		status_message.emit("背包空間不足，無法購買！")
		return false
	gold -= total_cost
	slots = updated
	_inventory_updated()
	progression_changed.emit(level, exp, get_exp_to_next(), gold)
	_float_message("-%d G" % total_cost, Color("#fde047"), 14)
	status_message.emit("已購買 %s ×%d（花費 %d G）" % [ItemDB.get_item_name(item_id), amount, total_cost])
	return true

func sell_slot_item(idx: int, sell_all: bool = false) -> int:
	if not _movable(idx) or slots[idx].is_empty():
		return 0
	var entry: Dictionary = slots[idx]
	var item_id := str(entry.get("id", ""))
	if bool(entry.get("locked", false)):
		status_message.emit("這件裝備已鎖定，無法出售。")
		return 0
	var unit_price := ItemDB.get_sell_price_for_entry(entry)
	if unit_price <= 0:
		status_message.emit("此物品無法出售。")
		return 0
	var cur_count := int(entry.get("count", 1))
	var sell_count := cur_count if sell_all else 1
	var earned := unit_price * sell_count
	var display_name := EquipmentInstance.format_display_name(entry) if EquipmentInstance.is_equipment_entry(entry) else ItemDB.get_item_name(item_id)
	cur_count -= sell_count
	if cur_count <= 0:
		slots[idx] = {}
	else:
		slots[idx]["count"] = cur_count
	gold += earned
	_inventory_updated()
	progression_changed.emit(level, exp, get_exp_to_next(), gold)
	_float_message("+%d G" % earned, Color.GOLD, 14)
	status_message.emit("已出售 %s ×%d，獲得 %d G" % [display_name, sell_count, earned])
	return earned

## SHOP-001: sells the ticked entries in one step, all or nothing. Each request is {"slot", "id",
## "count", "instance_id"} as the shop window showed it; when any of them no longer matches (sold
## already, moved, used up) nothing is sold, so a repeated click cannot sell something else.
func sell_entries(requests: Array) -> Dictionary:
	var total := 0
	var seen := {}
	for r: Dictionary in requests:
		var idx := int(r.get("slot", -1))
		if not _movable(idx) or seen.has(idx) or slots[idx].is_empty() \
				or str(slots[idx].get("id", "")) != str(r.get("id", "")) \
				or int(slots[idx].get("count", 1)) != int(r.get("count", 0)) \
				or str(slots[idx].get("instance_id", "")) != str(r.get("instance_id", "")):
			return {"ok": false, "reason": "stale", "message": "背包內容已變更，請重新確認"}
		if bool(slots[idx].get("locked", false)):
			return {"ok": false, "reason": "locked", "message": "鎖定的裝備無法出售"}
		var unit_price := ItemDB.get_sell_price_for_entry(slots[idx])
		if unit_price <= 0:
			return {"ok": false, "reason": "unsellable", "message": "勾選的物品裡有無法出售的東西"}
		seen[idx] = true
		total += unit_price * int(slots[idx].get("count", 1))
	if seen.is_empty():
		return {"ok": false, "reason": "no_selection", "message": "請先勾選要賣的物品"}
	for idx: int in seen:
		slots[idx] = {}
	gold += total
	_inventory_updated()
	progression_changed.emit(level, exp, get_exp_to_next(), gold)
	_float_message("+%d G" % total, Color.GOLD, 14)
	var msg := "已出售 %d 格物品，獲得 %d G" % [seen.size(), total]
	status_message.emit(msg)
	return {"ok": true, "reason": "", "message": msg, "count": seen.size(), "gold": total}

func can_advance_job(target_job: String = "") -> bool:
	if not target_job.is_empty():
		return bool(get_job_advancement_check(target_job).get("ok", false))
	if job_id == "novice":
		return level >= JobSystemScript.get_tier_required_level(1)
	return bool(get_job_advancement_check(job_id).get("ok", false))

## ENH-005: what the first advancement takes away and gives back. The starter weapon cannot be
## enhanced any more (DEC-412), but older saves may hold one that was: its stones and gold return.
## {"weapon": name or "", "enhance_level", "stones", "gold", "fits": the stones fit into the bag}
func get_starter_weapon_handover() -> Dictionary:
	var out := {"weapon": "", "enhance_level": 0, "stones": 0, "gold": 0, "fits": true}
	var worn: Variant = equipment_slots.get("weapon", null)
	if job_id != "novice":
		return out
	if worn is Dictionary and ItemDB.is_starter_weapon(str((worn as Dictionary).get("id", ""))):
		out["weapon"] = ItemDB.get_item_name(str(worn["id"]))
		out["enhance_level"] = maxi(0, int(worn.get("enhance_level", 0)))
		out.merge(Enhancement.total_cost(worn), true)
		out["fits"] = int(out["stones"]) == 0 or _insert_into(_clone_slots(), Enhancement.ITEM_ID, int(out["stones"]), true)
	elif starter_weapon_id != "":
		out["weapon"] = ItemDB.get_item_name(starter_weapon_id)
	return out

func advance_job(target_job: String, requested_tier: int = -1) -> bool:
	var resolved_job := ItemDB.normalize_v2_job(target_job)
	var res := JobSystemScript.apply_advance(get_job_state(), resolved_job, requested_tier)
	if not bool(res.get("ok", false)):
		status_message.emit(str(res.get("message", "目前無法轉職")))
		return false
	var handover := get_starter_weapon_handover()
	if not bool(handover["fits"]):
		status_message.emit("背包放不下要退還的 %d 顆強化石，請先空出一格再轉職。" % int(handover["stones"]))
		return false
	job_tier = int(res["job_tier"])
	unlocked_skill_ids = (res["unlocked_skill_ids"] as Array[String]).duplicate()
	var is_first: bool = bool(res.get("is_first_advancement", false))
	if is_first:
		if starter_weapon_id != "":
			starter_weapon_id = ""
		var wpn_entry: Variant = equipment_slots.get("weapon", null)
		if wpn_entry is Dictionary and ItemDB.is_starter_weapon(str((wpn_entry as Dictionary).get("id", ""))):
			equipment_slots["weapon"] = null
		account_job_id = _runtime_job_to_account(resolved_job)
		selected_slot = 0
		set_character(resolved_job)
		select_slot(0)
		equipment_changed.emit(equipment_slots.duplicate(true))
		if int(handover["stones"]) > 0:
			pickup_item(Enhancement.ITEM_ID, int(handover["stones"]))
		if int(handover["gold"]) > 0:
			add_gold(int(handover["gold"]))
	hp = max_hp
	if not computed_stats.is_empty():
		computed_stats["hp"] = hp
	hp_changed.emit(hp, max_hp)
	stats_changed.emit(computed_stats, unspent_stat_points, allocated_stats.duplicate())
	_celebrate(Color.AQUAMARINE)
	var tier_label := get_job_tier_label()
	_float_message("%s成功！" % tier_label, Color.AQUAMARINE, 22)
	progression_changed.emit(level, exp, get_exp_to_next(), gold)
	job_advanced.emit(job_id, get_character_display_name())
	job_tier_changed.emit(job_id, job_tier, unlocked_skill_ids.duplicate())
	var skill_names: Array[String] = []
	for sid: String in (res.get("newly_unlocked_skills", []) as Array[String]):
		var unlocked_name := JobSystemScript.get_skill_display_name(sid)
		if not unlocked_name.is_empty():
			skill_names.append(unlocked_name)
	var unlocked_suffix := "，解鎖技能：%s" % "、".join(skill_names) if not skill_names.is_empty() else ""
	if is_first:
		status_message.emit("已完成一轉成為【%s】，獲得專屬武器：%s%s！" % [get_character_display_name(), ItemDB.get_item_name(get_default_weapon_id(job_id)), unlocked_suffix]
			+ (" 已退還新手武器的強化石 %d 顆與 %d G。" % [int(handover["stones"]), int(handover["gold"])] if int(handover["stones"]) > 0 else ""))
	else:
		status_message.emit("【%s】%s成功%s！" % [get_character_display_name(), tier_label, unlocked_suffix])
	return true

## Test tool (debug builds only): raises the level to the fourth-job requirement and finishes
## all four advancements of `target_job`, also from another job. Empty `target_job` = level only.
func debug_max_out(target_job: String = "") -> bool:
	if not OS.is_debug_build() or _is_dead:
		return false
	var target_level := mini(JobSystemScript.get_tier_required_level(JobSystemScript.MAX_TIER), get_max_level())
	while level < target_level:
		gain_exp(get_exp_to_next() - exp)
	if target_job.is_empty():
		return true
	if not JobSystemScript.is_advanced_job(target_job):
		return false
	if job_id != "novice" and job_id != target_job:
		# The old job's weapon cannot stay on; with a full bag the job is kept.
		if not get_equipped_item("weapon").is_empty() and not bool(unequip_slot("weapon").get("ok", false)):
			return false
		job_id = "novice"
		job_tier = 0
		unlocked_skill_ids.clear()
	while job_tier < JobSystemScript.MAX_TIER:
		if not advance_job(target_job):
			return false
	return true

func _insert_into(target: Array[Dictionary], item_id: String, amount: int, prefer_backpack: bool) -> bool:
	var info := ItemDB.get_item(item_id)
	if amount <= 0 or info.is_empty() or bool(info.get("class_default", false)):
		return false
	var limit: int = int(info.get("max_stack", 99))
	var remaining := amount
	for i in range(1, TOTAL_SLOTS):
		if str(target[i].get("id", "")) == item_id:
			var cur_cnt: int = int(target[i].get("count", 0))
			var add := mini(limit - cur_cnt, remaining)
			if add > 0:
				target[i]["count"] = cur_cnt + add
				remaining -= add
				if remaining == 0:
					return true
	var indices: Array = []
	if prefer_backpack:
		for i in range(BACKPACK_START, TOTAL_SLOTS):
			indices.append(i)
		for i in range(1, HOTBAR_SLOTS):
			indices.append(i)
	else:
		for i in range(1, TOTAL_SLOTS):
			indices.append(i)
	for i_val in indices:
		var idx: int = int(i_val)
		if target[idx].is_empty():
			var add := mini(remaining, limit)
			target[idx] = {"id": item_id, "count": add}
			remaining -= add
			if remaining == 0:
				return true
	return false

func can_pickup_item(item_id: String, amount: int) -> bool:
	if item_id == "gold_coin":
		return amount > 0
	return _insert_into(_clone_slots(), item_id, amount, true)

func pickup_item(item_id: String, amount: int, prefer_backpack: bool = true) -> bool:
	if amount <= 0 or ItemDB.get_item(item_id).is_empty():
		return false
	if item_id == "gold_coin":
		add_gold(amount)
		_float_message("+%d G" % amount, Color.GOLD)
		item_picked_up.emit(item_id, amount, false)
		return true
	var updated := _clone_slots()
	if not _insert_into(updated, item_id, amount, prefer_backpack):
		if Time.get_ticks_msec() >= _next_full_hint:
			_next_full_hint = Time.get_ticks_msec() + 1500
			backpack_full.emit()
			status_message.emit("背包已滿！請按 %s 整理或丟棄物品" % InputCfg.get_action_key_label("toggle_backpack"))
		return false
	var entered_bag := false
	for i in range(BACKPACK_START, TOTAL_SLOTS):
		if slots[i] != updated[i]:
			entered_bag = true
			break
	slots = updated
	_inventory_updated()
	item_picked_up.emit(item_id, amount, entered_bag)
	_float_message("+%s ×%d" % [ItemDB.get_item_name(item_id), amount], Color.LIGHT_GREEN, 13)
	return true

func _is_unique_entry(entry: Dictionary) -> bool:
	return not entry.is_empty() and (entry.has("instance_id") or EquipmentInstance.is_equipment_entry(entry))

func _find_empty_movable_slot(prefer_backpack: bool) -> int:
	if prefer_backpack:
		for i in range(BACKPACK_START, TOTAL_SLOTS):
			if slots[i].is_empty():
				return i
		for i in range(1, HOTBAR_SLOTS):
			if slots[i].is_empty():
				return i
	else:
		for i in range(1, TOTAL_SLOTS):
			if slots[i].is_empty():
				return i
	return -1

func pickup_item_entry(entry: Dictionary, prefer_backpack: bool = true) -> bool:
	if entry.is_empty():
		return false
	if not EquipmentInstance.is_equipment_entry(entry):
		return pickup_item(str(entry.get("id", "")), int(entry.get("count", 1)), prefer_backpack)
	var sanitized := EquipmentInstance.sanitize_instance(entry)
	if sanitized.is_empty():
		return false
	var target_idx := _find_empty_movable_slot(prefer_backpack)
	if target_idx < 0:
		if Time.get_ticks_msec() >= _next_full_hint:
			_next_full_hint = Time.get_ticks_msec() + 1500
			backpack_full.emit()
			status_message.emit("背包已滿！請按 %s 整理或丟棄物品" % InputCfg.get_action_key_label("toggle_backpack"))
		return false
	slots[target_idx] = sanitized
	_inventory_updated()
	var entered_bag := target_idx >= BACKPACK_START
	item_picked_up.emit(str(sanitized["id"]), 1, entered_bag)
	var tint := EquipmentInstance.get_display_color(str(sanitized["rarity"]), 0.0, EquipmentInstance.reduced_ancient_vfx)
	_float_message("+%s" % EquipmentInstance.format_display_name(sanitized), tint, 13)
	return true

func _inventory_updated() -> void:
	_apply_character_frames(false)
	_refresh_held_tool()
	_refresh_offhand_sprite()
	recalculate_stats()
	inventory_changed.emit()

func _movable(i: int) -> bool:
	return i > 0 and i < TOTAL_SLOTS

func _transfer(source: int, destination: int) -> void:
	var from: Dictionary = slots[source]
	var to: Dictionary = slots[destination]
	if _is_unique_entry(from):
		if to.is_empty():
			slots[destination] = from.duplicate(true)
			slots[source] = {}
		return
	var limit := int(ItemDB.get_item(str(from.id)).max_stack)
	var amount := mini(int(from.get("count", 1)), limit - int(to.get("count", 0)))
	slots[destination] = {"id": from.id, "count": int(to.get("count", 0)) + amount}
	from["count"] = int(from.get("count", 1)) - amount
	if int(from["count"]) <= 0:
		slots[source] = {}

func swap_or_merge_slots(a: int, b: int) -> bool:
	if not _movable(a) or not _movable(b) or a == b or slots[a].is_empty():
		return false
	var can_merge: bool = not _is_unique_entry(slots[a]) and not _is_unique_entry(slots[b]) \
		and str(slots[a].get("id", "")) == str(slots[b].get("id", "")) \
		and int(ItemDB.get_item(str(slots[a].get("id", ""))).get("max_stack", 1)) > 1
	if can_merge:
		_transfer(a, b)
	else:
		var temp := slots[a]
		slots[a] = slots[b]
		slots[b] = temp
	_inventory_updated()
	return true

## BAG-001: puts a slot's item on another bag page: onto a matching stack with room for all of it,
## otherwise into the first empty slot there.
func move_slot_to_page(idx: int, page: int) -> bool:
	if not _movable(idx) or slots[idx].is_empty() or page < 0 or page >= BACKPACK_PAGES:
		return false
	var first := BACKPACK_START + page * BACKPACK_PAGE_SIZE
	if idx >= first and idx < first + BACKPACK_PAGE_SIZE:
		return false
	var target := -1
	var unique := _is_unique_entry(slots[idx])
	var max_stack := int(ItemDB.get_item(str(slots[idx].get("id", ""))).get("max_stack", 1))
	for i in range(first, first + BACKPACK_PAGE_SIZE):
		if slots[i].is_empty():
			if target < 0:
				target = i
		elif not unique and not _is_unique_entry(slots[i]) and str(slots[i].get("id", "")) == str(slots[idx].get("id", "")) \
				and int(slots[i].get("count", 1)) + int(slots[idx].get("count", 1)) <= max_stack:
			target = i
			break
	if target < 0:
		status_message.emit("第 %d 頁已滿" % (page + 1))
		return false
	_transfer(idx, target)
	_inventory_updated()
	return true

func get_page_used_count(page: int) -> int:
	var used := 0
	var first := BACKPACK_START + page * BACKPACK_PAGE_SIZE
	for i in range(first, first + BACKPACK_PAGE_SIZE):
		if not slots[i].is_empty():
			used += 1
	return used

func quick_move_slot(idx: int) -> bool:
	if not _movable(idx) or slots[idx].is_empty():
		return false
	var destinations := range(1, HOTBAR_SLOTS) if idx >= BACKPACK_START else range(BACKPACK_START, TOTAL_SLOTS)
	if _is_unique_entry(slots[idx]):
		for i in destinations:
			if slots[i].is_empty():
				slots[i] = slots[idx].duplicate(true)
				slots[idx] = {}
				_inventory_updated()
				return true
		return false
	var before := int(slots[idx].get("count", 1))
	for empties in [false, true]:
		for i in destinations:
			if slots[i].is_empty() == empties and (empties or (not _is_unique_entry(slots[i]) and slots[i].get("id") == slots[idx].id)):
				_transfer(idx, i)
				if slots[idx].is_empty():
					_inventory_updated()
					return true
	if int(slots[idx].get("count", 0)) != before:
		_inventory_updated()
		return true
	return false

func use_slot_item(idx: int) -> bool:
	if not _movable(idx) or slots[idx].is_empty() or _is_dead:
		return false
	var item_id := str(slots[idx].get("id", ""))
	var info := ItemDB.get_item(item_id)
	var heal := int(info.get("heal", 0))
	if heal <= 0:
		return false
	if hp >= max_hp:
		status_message.emit("生命值已滿")
		return false
	var before_hp := hp
	hp = mini(max_hp, hp + heal)
	if not computed_stats.is_empty():
		computed_stats["hp"] = hp
	var actual_heal := hp - before_hp
	slots[idx]["count"] = int(slots[idx].get("count", 1)) - 1
	if int(slots[idx]["count"]) <= 0:
		slots[idx] = {}
	_inventory_updated()
	hp_changed.emit(hp, max_hp)
	_float_message("+%d HP" % actual_heal, Color("#4ade80"), 15)
	status_message.emit("已使用%s，回復 %d 點生命值" % [ItemDB.get_item_name(item_id), actual_heal])
	return true

func drop_slot_item(idx: int, drop_all: bool = true) -> bool:
	if not _movable(idx) or slots[idx].is_empty() or not is_instance_valid(world_ref):
		return false
	var angle := ["e", "se", "s", "sw", "w", "nw", "n", "ne"].find(_facing) * PI / 4.0
	var drop_pos := global_position + Vector2.RIGHT.rotated(angle) * 20
	if _is_unique_entry(slots[idx]):
		var dropped := slots[idx].duplicate(true)
		world_ref.spawn_loot(str(dropped.get("id", "")), 1, drop_pos, 1.2, dropped)
		slots[idx] = {}
		_inventory_updated()
		return true
	var count := int(slots[idx].get("count", 1)) if drop_all else 1
	world_ref.spawn_loot(str(slots[idx].get("id", "")), count, drop_pos, 1.2)
	slots[idx]["count"] = int(slots[idx].get("count", 1)) - count
	if int(slots[idx]["count"]) <= 0:
		slots[idx] = {}
	_inventory_updated()
	return true

func get_backpack_capacity() -> int:
	return TOTAL_SLOTS - BACKPACK_START

func get_backpack_used_count() -> int:
	var count := 0
	for i in range(BACKPACK_START, TOTAL_SLOTS):
		if not slots[i].is_empty():
			count += 1
	return count

func sort_backpack() -> void:
	var unique_entries: Array[Dictionary] = []
	var totals: Dictionary = {}
	for i in range(BACKPACK_START, TOTAL_SLOTS):
		var slot: Dictionary = slots[i]
		if slot.is_empty():
			continue
		if _is_unique_entry(slot):
			unique_entries.append(slot.duplicate(true))
		else:
			var sid := str(slot.get("id", ""))
			totals[sid] = int(totals.get(sid, 0)) + int(slot.get("count", 1))
		slots[i] = {}

	unique_entries.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		var ia := ItemDB.get_item(str(a.get("id", "")))
		var ib := ItemDB.get_item(str(b.get("id", "")))
		var ca := ItemDB.get_category_sort_order(str(ia.get("category", "")))
		var cb := ItemDB.get_category_sort_order(str(ib.get("category", "")))
		if ca != cb:
			return ca < cb
		var sa := EquipmentInstance.SLOT_ORDER.find(EquipmentInstance.resolve_slot(a))
		var sb := EquipmentInstance.SLOT_ORDER.find(EquipmentInstance.resolve_slot(b))
		if sa != sb:
			return sa < sb
		var ra := EquipmentInstance.get_rarity_tier(str(a.get("rarity", "common")))
		var rb := EquipmentInstance.get_rarity_tier(str(b.get("rarity", "common")))
		if ra != rb:
			return ra > rb
		var la := int(a.get("level", 0))
		var lb := int(b.get("level", 0))
		if la != lb:
			return la > lb
		return str(a.get("id", "")) < str(b.get("id", ""))
	)

	var keys := totals.keys()
	keys.sort_custom(func(a: String, b: String) -> bool:
		var x := ItemDB.get_category_sort_order(str(ItemDB.get_item(a).get("category", "")))
		var y := ItemDB.get_category_sort_order(str(ItemDB.get_item(b).get("category", "")))
		return a < b if x == y else x < y
	)

	var cursor := BACKPACK_START
	for u: Dictionary in unique_entries:
		if cursor >= TOTAL_SLOTS:
			break
		slots[cursor] = u
		cursor += 1
	for id: String in keys:
		var max_stk := maxi(1, int(ItemDB.get_item(id).get("max_stack", 99)))
		while int(totals[id]) > 0 and cursor < TOTAL_SLOTS:
			var amount := mini(int(totals[id]), max_stk)
			slots[cursor] = {"id": id, "count": amount}
			totals[id] = int(totals[id]) - amount
			cursor += 1
	_inventory_updated()
