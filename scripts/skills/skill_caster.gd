class_name SkillCaster
extends RefCounted

## SK-CORE-01: shared cast gate and cooldown/time bookkeeping for the job skills.
## Pure state (no scene access) so every rule is unit-testable:
##   * cast checks in a fixed order: alive/input lock -> data -> job -> unlock -> weapon -> busy ->
##     cooldown -> live summons;
##   * cooldown triggers: `on_cast` (starts immediately), `on_release` (starts when a hold/charge
##     ends), `on_all_summons_dead` (starts once, when the last summon is gone);
##   * a short global cast lock so a double key press or a retried HUD click never casts twice.

const SkillDataScript = preload("res://scripts/skills/skill_data.gd")

const STATE_READY := "ready"
const STATE_COOLDOWN := "cooldown"
const STATE_CHARGING := "charging"
const STATE_CHANNELING := "channeling"
const STATE_SUMMON_ACTIVE := "summon_active"
const STATE_RECAST := "recast"

## skill_id -> {"remaining": float, "total": float}
var _cooldowns: Dictionary = {}
## skill_id -> "release" | "summons" while a cooldown waits for its trigger
var _pending: Dictionary = {}
## skill_id -> {"remaining": float, "total": float, "name": String, "icon_id": String}
var _recasts: Dictionary = {}
var _cast_lock: float = 0.0
## Only one charge or channel may run at a time; it blocks every other engine cast.
var busy_skill_id: String = ""
var busy_state: String = ""
var busy_elapsed: float = 0.0

## ctx keys: job_id, job_tier, unlocked_skill_ids (Array), dead, input_locked, weapon_ok,
## weapon_message, live_summons (int, for the checked skill)
func check_cast(skill: Dictionary, ctx: Dictionary) -> Dictionary:
	if bool(ctx.get("dead", false)):
		return _fail("dead", "倒下時無法施放技能")
	if bool(ctx.get("input_locked", false)):
		return _fail("input_locked", "目前無法施放技能")
	if skill.is_empty():
		return _fail("no_skill", "此技能欄尚未設定技能")
	if SkillDataScript.is_disabled(skill):
		return _fail("disabled", "【%s】技能改版中，暫時無法使用" % SkillDataScript.normalize_slot(str(skill.get("slot", ""))))
	var sid := str(skill.get("id", ""))
	var name := str(skill.get("name", sid))
	var errors := SkillDataScript.validate_skill(skill, str(ctx.get("job_id", "")))
	if not errors.is_empty():
		var job_only := errors.size() == 1 and String(errors[0]).contains("belongs to")
		if job_only:
			return _fail("job_mismatch", "【%s】不是目前職業的技能" % name)
		return _fail("invalid_data", "【%s】技能資料異常，已取消施放" % name)
	var unlocked: Array = ctx.get("unlocked_skill_ids", []) as Array
	if not unlocked.has(sid):
		var tier := int(skill.get("unlock_tier", 0))
		return _fail("locked", "【%s】需完成%s後解鎖" % [name, _tier_label(tier)])
	if not bool(ctx.get("weapon_ok", true)):
		return _fail("weapon", str(ctx.get("weapon_message", "需裝備職業武器才能施放【%s】" % name)))
	if not busy_skill_id.is_empty():
		return _fail("busy", "正在%s，無法施放其他技能" % ("集氣" if busy_state == STATE_CHARGING else "連續施放"))
	if _cast_lock > 0.0:
		return _fail("cast_lock", "")
	if not has_recast(sid) and get_cooldown_remaining(sid) > 0.0:
		return _fail("cooldown", "【%s】冷卻中（剩餘 %.1f 秒）" % [name, get_cooldown_remaining(sid)])
	var block_recast := bool(SkillDataScript.get_mech(skill, "block_recast_while_alive", false))
	if block_recast and int(ctx.get("live_summons", 0)) > 0:
		return _fail("summon_alive", "【%s】的召喚物仍在場上" % name)
	var cap := int(SkillDataScript.get_mech_float(skill, "max_alive", 0.0))
	if cap > 0 and int(ctx.get("live_summons", 0)) >= cap:
		return _fail("summon_cap", "【%s】已達上限 %d 隻" % [name, cap])
	if _pending.get(sid, "") == "summons":
		# Summons are already gone but their cooldown has not been started yet (same frame).
		return _fail("summon_alive", "【%s】的召喚物仍在場上" % name)
	return {"ok": true, "reason": "", "message": ""}

static func _fail(reason: String, message: String) -> Dictionary:
	return {"ok": false, "reason": reason, "message": message}

static func _tier_label(tier: int) -> String:
	var names := ["初心者", "一轉", "二轉", "三轉", "四轉"]
	return names[clampi(tier, 0, names.size() - 1)]

## Call once the skill has actually fired (targets found, effect started).
func commit_cast(skill: Dictionary, is_recast: bool = false) -> void:
	var sid := str(skill.get("id", ""))
	if is_recast:
		_recasts.erase(sid)
		_cast_lock = SkillDataScript.get_mech_float(skill, "recast_lock_sec", 0.05)
		return
	_cast_lock = SkillDataScript.get_mech_float(skill, "cast_lock_sec", SkillDataScript.rt_float("cast_lock_sec", 0.3))
	match str(skill.get("cooldown_trigger", "on_cast")):
		"on_release":
			_pending[sid] = "release"
		"on_all_summons_dead":
			_pending[sid] = "summons"
		_:
			start_cooldown(skill)

func open_recast(skill_id: String, window_sec: float, recast_name: String = "", icon_id: String = "") -> void:
	if skill_id.is_empty() or window_sec <= 0.0 or not is_finite(window_sec):
		return
	_recasts[skill_id] = {
		"remaining": window_sec,
		"total": window_sec,
		"name": recast_name,
		"icon_id": icon_id,
	}

func close_recast(skill_id: String) -> void:
	_recasts.erase(skill_id)

func clear_all_recasts() -> void:
	_recasts.clear()

func has_recast(skill_id: String) -> bool:
	var rec: Variant = _recasts.get(skill_id, null)
	return rec is Dictionary and float((rec as Dictionary).get("remaining", 0.0)) > 0.0

func get_recast(skill_id: String) -> Dictionary:
	var rec: Variant = _recasts.get(skill_id, null)
	return (rec as Dictionary).duplicate() if rec is Dictionary else {}

func start_cooldown(skill: Dictionary) -> void:
	var sid := str(skill.get("id", ""))
	var total := maxf(0.0, float(skill.get("cooldown_sec", 0.0)))
	_pending.erase(sid)
	if total <= 0.0:
		_cooldowns.erase(sid)
		return
	_cooldowns[sid] = {"remaining": total, "total": total}

## Resolves a pending `on_release` / `on_all_summons_dead` cooldown exactly once.
func resolve_pending(skill: Dictionary, kind: String) -> bool:
	var sid := str(skill.get("id", ""))
	if _pending.get(sid, "") != kind:
		return false
	start_cooldown(skill)
	return true

func is_pending(skill_id: String) -> bool:
	return _pending.has(skill_id)

func begin_busy(skill_id: String, state: String) -> void:
	busy_skill_id = skill_id
	busy_state = state
	busy_elapsed = 0.0

func end_busy() -> void:
	busy_skill_id = ""
	busy_state = ""
	busy_elapsed = 0.0

## A charge interrupted before firing (death, scene change, UI) refunds: no cooldown, no lock.
func cancel_charge(skill: Dictionary) -> void:
	var sid := str(skill.get("id", ""))
	_pending.erase(sid)
	_cooldowns.erase(sid)
	_cast_lock = 0.0
	end_busy()

func tick(delta: float) -> void:
	if delta <= 0.0 or not is_finite(delta):
		return
	_cast_lock = maxf(0.0, _cast_lock - delta)
	if not busy_skill_id.is_empty():
		busy_elapsed += delta
	var done: Array = []
	for sid: Variant in _cooldowns.keys():
		var cd: Dictionary = _cooldowns[sid]
		cd["remaining"] = maxf(0.0, float(cd["remaining"]) - delta)
		if float(cd["remaining"]) <= 0.0:
			done.append(sid)
	for sid: Variant in done:
		_cooldowns.erase(sid)
	var expired_recasts: Array = []
	for sid: Variant in _recasts.keys():
		var rec: Dictionary = _recasts[sid]
		rec["remaining"] = maxf(0.0, float(rec["remaining"]) - delta)
		if float(rec["remaining"]) <= 0.0:
			expired_recasts.append(sid)
	for sid: Variant in expired_recasts:
		_recasts.erase(sid)

func get_cooldown_remaining(skill_id: String) -> float:
	var cd: Variant = _cooldowns.get(skill_id, null)
	return float((cd as Dictionary)["remaining"]) if cd is Dictionary else 0.0

func get_cooldown_total(skill_id: String) -> float:
	var cd: Variant = _cooldowns.get(skill_id, null)
	return float((cd as Dictionary)["total"]) if cd is Dictionary else 0.0

func get_state(skill_id: String) -> String:
	if busy_skill_id == skill_id:
		return busy_state
	if has_recast(skill_id):
		return STATE_RECAST
	if _pending.get(skill_id, "") == "summons":
		return STATE_SUMMON_ACTIVE
	if get_cooldown_remaining(skill_id) > 0.0:
		return STATE_COOLDOWN
	return STATE_READY

## Job change / character load: drop every timer and pending trigger.
func reset_all() -> void:
	_cooldowns.clear()
	_pending.clear()
	_recasts.clear()
	_cast_lock = 0.0
	end_busy()

func has_active_timers() -> bool:
	return not _cooldowns.is_empty() or not _pending.is_empty() or _cast_lock > 0.0 or not busy_skill_id.is_empty()
