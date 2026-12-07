class_name InputConfig
extends RefCounted

const REBINDABLE_ACTIONS: Array[String] = [
	"skill_q",
	"skill_w",
	"skill_e",
	"skill_r",
	"toggle_stats",
	"toggle_forge",
	"toggle_world_map",
	"toggle_backpack",
	"toggle_party_panel",
	"secondary_action",
	"jump",
	"sprint",
]

const FIXED_KEY_ACTIONS: Array[String] = [
	"move_up",
	"move_down",
	"move_left",
	"move_right",
	"toggle_job_panel",
]

const RESERVED_KEYCODES: Array[int] = [
	KEY_NONE,
	KEY_ESCAPE,
	KEY_ENTER,
	KEY_KP_ENTER,
	KEY_F11,
	KEY_TAB,
	KEY_UP,
	KEY_DOWN,
	KEY_LEFT,
	KEY_RIGHT,
]

const ACTION_SPECS: Dictionary = {
	"move_up": {"label": "向上移動", "keys": [KEY_UP], "mouse_buttons": []},
	"move_down": {"label": "向下移動", "keys": [KEY_DOWN], "mouse_buttons": []},
	"move_left": {"label": "向左移動", "keys": [KEY_LEFT], "mouse_buttons": []},
	"move_right": {"label": "向右移動", "keys": [KEY_RIGHT], "mouse_buttons": []},
	"primary_action": {"label": "移動 / 攻擊", "keys": [], "mouse_buttons": [MOUSE_BUTTON_LEFT]},
	"secondary_action": {"label": "互動 (NPC/傳送門/拾取)", "keys": [KEY_F], "mouse_buttons": [MOUSE_BUTTON_RIGHT]},
	"skill_q": {"label": "一轉技能 (Q)", "keys": [KEY_Q], "mouse_buttons": []},
	"skill_w": {"label": "二轉技能 (W)", "keys": [KEY_W], "mouse_buttons": []},
	"skill_e": {"label": "三轉技能 (E)", "keys": [KEY_E], "mouse_buttons": []},
	"skill_r": {"label": "四轉技能 (R)", "keys": [KEY_R], "mouse_buttons": []},
	"toggle_stats": {"label": "角色能力值表", "keys": [KEY_S], "mouse_buttons": []},
	"toggle_forge": {"label": "強化鍛造系統", "keys": [KEY_O], "mouse_buttons": []},
	"toggle_world_map": {"label": "大地圖 / 切換場景", "keys": [KEY_M], "mouse_buttons": []},
	"toggle_backpack": {"label": "背包與裝備", "keys": [KEY_I, KEY_B], "mouse_buttons": []},
	"toggle_job_panel": {"label": "轉職祭壇", "keys": [KEY_J, KEY_G], "mouse_buttons": []},
	"toggle_party_panel": {"label": "組隊與冒險者", "keys": [KEY_P], "mouse_buttons": []},
	"jump": {"label": "跳躍", "keys": [KEY_SPACE], "mouse_buttons": []},
	"sprint": {"label": "衝刺", "keys": [KEY_SHIFT], "mouse_buttons": []},
}

static func _make_key_event(keycode: int) -> InputEventKey:
	var ev := InputEventKey.new()
	ev.keycode = keycode as Key
	return ev

static func _make_mouse_event(button_index: int) -> InputEventMouseButton:
	var ev := InputEventMouseButton.new()
	ev.button_index = button_index as MouseButton
	ev.button_mask = (1 << (button_index - 1)) as MouseButtonMask
	return ev

static func _apply_spec(action: String, spec: Dictionary) -> void:
	if not InputMap.has_action(action):
		InputMap.add_action(action, 0.5)
	else:
		InputMap.action_erase_events(action)
	var mouse_buttons: Array = spec.get("mouse_buttons", [])
	for mb in mouse_buttons:
		InputMap.action_add_event(action, _make_mouse_event(int(mb)))
	var keys: Array = spec.get("keys", [])
	for kc in keys:
		InputMap.action_add_event(action, _make_key_event(int(kc)))

static func _sync_active_skill_compat(keycode: int) -> void:
	if not InputMap.has_action("use_active_skill"):
		InputMap.add_action("use_active_skill", 0.5)
	else:
		InputMap.action_erase_events("use_active_skill")
	if keycode != KEY_NONE:
		InputMap.action_add_event("use_active_skill", _make_key_event(keycode))

static func ensure_actions_registered() -> void:
	for action: String in ACTION_SPECS.keys():
		if not InputMap.has_action(action):
			_apply_spec(action, ACTION_SPECS[action])
	if not InputMap.has_action("use_active_skill"):
		var q_key := get_action_keycode("skill_q")
		_sync_active_skill_compat(q_key if q_key != KEY_NONE else KEY_Q)

static func apply_defaults() -> void:
	for action: String in ACTION_SPECS.keys():
		_apply_spec(action, ACTION_SPECS[action])
	_sync_active_skill_compat(KEY_Q)

static func get_action_display_name(action: String) -> String:
	if ACTION_SPECS.has(action):
		return str(ACTION_SPECS[action].get("label", action))
	return action

static func get_action_keycode(action: String) -> int:
	if not InputMap.has_action(action):
		return KEY_NONE
	for ev in InputMap.action_get_events(action):
		if ev is InputEventKey:
			var kc: int = (ev as InputEventKey).keycode
			if kc != KEY_NONE:
				return kc
	return KEY_NONE

static func get_action_key_label(action: String) -> String:
	var kc := get_action_keycode(action)
	if kc == KEY_NONE:
		return "未綁定"
	return OS.get_keycode_string(kc as Key)

static func _all_conflict_actions() -> Array[String]:
	var all_actions: Array[String] = []
	for act: String in REBINDABLE_ACTIONS:
		all_actions.append(act)
	for act: String in FIXED_KEY_ACTIONS:
		all_actions.append(act)
	return all_actions

static func find_conflict(action: String, keycode: int) -> String:
	if keycode == KEY_NONE:
		return ""
	for other: String in _all_conflict_actions():
		if other == action or not InputMap.has_action(other):
			continue
		for ev in InputMap.action_get_events(other):
			if ev is InputEventKey and int((ev as InputEventKey).keycode) == keycode:
				return other
	return ""

static func _set_action_single_key(action: String, keycode: int, allow_backpack_b_compat: bool) -> void:
	var preserved_mouse: Array[InputEvent] = []
	if InputMap.has_action(action):
		for ev in InputMap.action_get_events(action):
			if ev is InputEventMouseButton:
				preserved_mouse.append(ev)
		InputMap.action_erase_events(action)
	else:
		InputMap.add_action(action, 0.5)
	if preserved_mouse.is_empty() and ACTION_SPECS.has(action):
		var default_mouse: Array = ACTION_SPECS[action].get("mouse_buttons", [])
		for mb in default_mouse:
			preserved_mouse.append(_make_mouse_event(int(mb)))
	for mev in preserved_mouse:
		InputMap.action_add_event(action, mev)
	InputMap.action_add_event(action, _make_key_event(keycode))
	if action == "toggle_backpack" and keycode == KEY_I and allow_backpack_b_compat:
		InputMap.action_add_event(action, _make_key_event(KEY_B))
	if action == "skill_q":
		_sync_active_skill_compat(keycode)

static func rebind_action(action: String, keycode: int) -> Dictionary:
	ensure_actions_registered()
	if not (action in REBINDABLE_ACTIONS):
		return {"ok": false, "reason": "invalid_action", "conflict_action": ""}
	if keycode in RESERVED_KEYCODES:
		return {"ok": false, "reason": "reserved_key", "conflict_action": ""}
	var conflict := find_conflict(action, keycode)
	if not conflict.is_empty():
		return {"ok": false, "reason": "conflict", "conflict_action": conflict}
	var allow_b_compat := action == "toggle_backpack" and keycode == KEY_I and find_conflict("toggle_backpack", KEY_B).is_empty()
	_set_action_single_key(action, keycode, allow_b_compat)
	return {"ok": true, "reason": "", "conflict_action": ""}

static func export_keybinds() -> Dictionary:
	ensure_actions_registered()
	var out: Dictionary = {}
	for action: String in REBINDABLE_ACTIONS:
		var kc := get_action_keycode(action)
		if kc != KEY_NONE:
			out[action] = OS.get_keycode_string(kc as Key)
	return out

static func _resolve_keycode(raw_value: Variant) -> int:
	if raw_value is int:
		return int(raw_value)
	if raw_value is float:
		var f := float(raw_value)
		if not is_nan(f) and not is_inf(f) and absf(f - roundf(f)) < 0.0001:
			return int(roundf(f))
		return KEY_NONE
	if raw_value is String:
		var s := (raw_value as String).strip_edges()
		if s.is_empty():
			return KEY_NONE
		return int(OS.find_keycode_from_string(s))
	return KEY_NONE

static func import_keybinds(keybinds: Dictionary) -> Dictionary:
	apply_defaults()
	var rejected: Array[String] = []
	var fixed_keys: Dictionary = {}
	for fixed_act: String in FIXED_KEY_ACTIONS:
		var keys: Array = ACTION_SPECS[fixed_act].get("keys", [])
		for kc in keys:
			fixed_keys[int(kc)] = fixed_act
	var candidates: Dictionary = {}
	for raw_action in keybinds.keys():
		var action := str(raw_action)
		if not (action in REBINDABLE_ACTIONS):
			rejected.append(action)
			continue
		var kc := _resolve_keycode(keybinds[raw_action])
		if kc == KEY_NONE or kc in RESERVED_KEYCODES or fixed_keys.has(kc):
			rejected.append(action)
			continue
		candidates[action] = kc
	var untouched_keys: Dictionary = {}
	for act: String in REBINDABLE_ACTIONS:
		if candidates.has(act):
			continue
		var keys: Array = ACTION_SPECS[act].get("keys", [])
		for kc in keys:
			untouched_keys[int(kc)] = act
	var accepted: Dictionary = {}
	var used_keys: Dictionary = {}
	for action: String in candidates.keys():
		var kc: int = int(candidates[action])
		if untouched_keys.has(kc) or used_keys.has(kc):
			rejected.append(action)
			continue
		accepted[action] = kc
		used_keys[kc] = action
	var b_used_elsewhere := false
	for act: String in accepted.keys():
		if act != "toggle_backpack" and int(accepted[act]) == KEY_B:
			b_used_elsewhere = true
			break
	if not b_used_elsewhere and untouched_keys.has(KEY_B) and str(untouched_keys[KEY_B]) != "toggle_backpack":
		b_used_elsewhere = true
	for action: String in accepted.keys():
		var kc: int = int(accepted[action])
		var allow_b_compat := action == "toggle_backpack" and kc == KEY_I and not b_used_elsewhere
		_set_action_single_key(action, kc, allow_b_compat)
	return {"applied": accepted.size(), "rejected": rejected}

static func is_text_input_focused(viewport: Viewport) -> bool:
	if viewport == null:
		return false
	var owner := viewport.gui_get_focus_owner()
	return owner is LineEdit or owner is TextEdit or owner is CodeEdit
