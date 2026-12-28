class_name JobSystem
extends RefCounted

const VALID_JOBS: Array[String] = ["novice", "warrior", "ninja", "lancer", "mechanist", "druid", "mage"]
const ADVANCED_JOBS: Array[String] = ["warrior", "ninja", "lancer", "mechanist", "druid", "mage"]
const LEGACY_JOB_MAP: Dictionary = {
	"novice": "novice",
	"swordsman": "warrior",
	"scout": "ninja",
	"wind_mage": "mage",
}
const TIER_SLOT_ORDER: Array[String] = ["Q", "W", "E", "R"]
const TIER_NAMES: Array[String] = ["初心者", "一轉", "二轉", "三轉", "四轉"]
const DEFAULT_TIER_LEVELS: Array[int] = [10, 30, 60, 100]
const MAX_TIER := 4

static var _cached_sections: Dictionary = {}

static func _load_json_dict(path: String) -> Dictionary:
	var file := FileAccess.open(path, FileAccess.READ)
	if file == null:
		return {}
	var json := JSON.new()
	if json.parse(file.get_as_text()) != OK:
		return {}
	return json.data as Dictionary if json.data is Dictionary else {}

static func _get_config_section(domain: String, fallback_path: String) -> Dictionary:
	var loop := Engine.get_main_loop()
	if loop is SceneTree:
		var gc: Node = (loop as SceneTree).root.get_node_or_null("GameConfig")
		if gc != null and gc.has_method("get_section"):
			var sec: Variant = gc.call("get_section", domain)
			if sec is Dictionary and not (sec as Dictionary).is_empty():
				return sec as Dictionary
	if not _cached_sections.has(domain):
		_cached_sections[domain] = _load_json_dict(fallback_path)
	return _cached_sections[domain] as Dictionary

static func get_jobs_config(override_cfg: Dictionary = {}) -> Dictionary:
	if not override_cfg.is_empty():
		return override_cfg
	return _get_config_section("jobs", "res://data/config/jobs_config.json")

static func _get_skills_config() -> Dictionary:
	return _get_config_section("skills", "res://data/config/skills_config.json")

static func normalize_job_id(job_id: String) -> String:
	if LEGACY_JOB_MAP.has(job_id):
		return str(LEGACY_JOB_MAP[job_id])
	return job_id if job_id in VALID_JOBS else "novice"

static func is_advanced_job(job_id: String) -> bool:
	return job_id in ADVANCED_JOBS

static func get_tier_levels(override_cfg: Dictionary = {}) -> Array[int]:
	var cfg := get_jobs_config(override_cfg)
	var raw: Variant = cfg.get("tier_levels", null)
	if raw is Array and (raw as Array).size() == MAX_TIER:
		var out: Array[int] = []
		for v in (raw as Array):
			out.append(int(v))
		return out
	return DEFAULT_TIER_LEVELS.duplicate()

static func get_tier_required_level(tier: int, override_cfg: Dictionary = {}) -> int:
	if tier < 1 or tier > MAX_TIER:
		return -1
	var levels := get_tier_levels(override_cfg)
	return levels[tier - 1] if tier - 1 < levels.size() else -1

static func get_tier_name(tier: int) -> String:
	return TIER_NAMES[clampi(tier, 0, MAX_TIER)]

static func get_job_data(job_id: String, override_cfg: Dictionary = {}) -> Dictionary:
	var norm := normalize_job_id(job_id)
	var cfg := get_jobs_config(override_cfg)
	var jobs_dict: Variant = cfg.get("jobs", {})
	if jobs_dict is Dictionary and (jobs_dict as Dictionary).get(norm) is Dictionary:
		return ((jobs_dict as Dictionary)[norm] as Dictionary).duplicate(true)
	return {}

## Per-level gain of the character itself (STAT-004), without the free stat points.
static func get_level_growth(job_id: String, override_cfg: Dictionary = {}) -> Dictionary:
	var jobs_dict: Variant = get_jobs_config(override_cfg).get("jobs", {})
	var job: Variant = (jobs_dict as Dictionary).get(normalize_job_id(job_id)) if jobs_dict is Dictionary else null
	var growth: Variant = (job as Dictionary).get("level_growth") if job is Dictionary else null
	return growth as Dictionary if growth is Dictionary else {}

static func get_weapon_category_info(job_id: String, override_cfg: Dictionary = {}) -> Dictionary:
	var norm := normalize_job_id(job_id)
	var data := get_job_data(norm, override_cfg)
	var examples: Array[String] = []
	var raw_ex: Variant = data.get("weapon_examples", [])
	if raw_ex is Array:
		for item in (raw_ex as Array):
			examples.append(str(item))
	var tier_skills: Dictionary = {}
	var raw_ts: Variant = data.get("tier_skills", {})
	if raw_ts is Dictionary:
		tier_skills = (raw_ts as Dictionary).duplicate(true)
	return {
		"job_id": norm,
		"name": str(data.get("name", norm)),
		"weapon_category": str(data.get("weapon_category", "")),
		"weapon_examples": examples,
		"base_weapon_attack": int(data.get("base_weapon_attack", 0)),
		"base_weapon_crit_rate": float(data.get("base_weapon_crit_rate", 0.0)),
		"base_weapon_hit": int(data.get("base_weapon_hit", 0)),
		"village_scene_id": str(data.get("village_scene_id", "")),
		"region_id": str(data.get("region_id", "")),
		"basic_skill_id": str(data.get("basic_skill_id", "")),
		"tier_skills": tier_skills,
	}

static func get_basic_skill_id(job_id: String, override_cfg: Dictionary = {}) -> String:
	var data := get_job_data(job_id, override_cfg)
	return str(data.get("basic_skill_id", ""))

static func get_skill_for_tier(job_id: String, tier: int, override_cfg: Dictionary = {}) -> String:
	if tier < 1 or tier > MAX_TIER:
		return ""
	var data := get_job_data(job_id, override_cfg)
	var tier_skills: Variant = data.get("tier_skills", {})
	if not (tier_skills is Dictionary):
		return ""
	var slot_key: String = TIER_SLOT_ORDER[tier - 1]
	return str((tier_skills as Dictionary).get(slot_key, ""))

## Name to show the player; "" for a skill that is switched off (`disabled`), so it is never advertised.
static func get_skill_display_name(skill_id: String) -> String:
	if skill_id.is_empty():
		return ""
	var cfg := _get_skills_config()
	var skills_dict: Variant = cfg.get("skills", {})
	if skills_dict is Dictionary and (skills_dict as Dictionary).get(skill_id) is Dictionary:
		if bool(((skills_dict as Dictionary)[skill_id] as Dictionary).get("disabled", false)):
			return ""
		var sname := str(((skills_dict as Dictionary)[skill_id] as Dictionary).get("name", ""))
		if not sname.is_empty():
			return sname
	return skill_id

static func _append_unique(target: Array[String], skill_id: String) -> void:
	var clean := skill_id.strip_edges()
	if not clean.is_empty() and not target.has(clean):
		target.append(clean)

static func expected_unlocked_skills(job_id: String, tier: int, override_cfg: Dictionary = {}) -> Array[String]:
	var out: Array[String] = []
	var norm := normalize_job_id(job_id)
	if norm == "novice" or tier <= 0:
		return out
	_append_unique(out, get_basic_skill_id(norm, override_cfg))
	for t in range(1, mini(tier, MAX_TIER) + 1):
		_append_unique(out, get_skill_for_tier(norm, t, override_cfg))
	return out

static func sanitize_job_state(job_id: String, job_tier: int, unlocked_skills: Array, override_cfg: Dictionary = {}) -> Dictionary:
	var norm := normalize_job_id(job_id)
	if norm == "novice":
		var empty_skills: Array[String] = []
		return {
			"job_id": "novice",
			"job_tier": 0,
			"unlocked_skill_ids": empty_skills,
		}
	var clamped_tier := clampi(job_tier if job_tier > 0 else 1, 1, MAX_TIER)
	var merged := expected_unlocked_skills(norm, clamped_tier, override_cfg)
	# A saved skill that now belongs to a later advancement of this job is dropped (DEC-335 swapped
	# two warrior skills); it comes back with that advancement.
	var later: Array[String] = []
	for t in range(clamped_tier + 1, MAX_TIER + 1):
		later.append(get_skill_for_tier(norm, t, override_cfg))
	for entry in unlocked_skills:
		if entry is String and not later.has(str(entry).strip_edges()):
			_append_unique(merged, str(entry))
	return {
		"job_id": norm,
		"job_tier": clamped_tier,
		"unlocked_skill_ids": merged,
	}

static func _sanitize_from_state(state: Dictionary, override_cfg: Dictionary = {}) -> Dictionary:
	var raw_skills: Variant = state.get("unlocked_skill_ids", [])
	var skills_arr: Array = raw_skills as Array if raw_skills is Array else []
	return sanitize_job_state(
		str(state.get("job_id", "novice")),
		int(state.get("job_tier", 0)),
		skills_arr,
		override_cfg
	)

static func _reject(reason: String, message: String, target_job: String = "", next_tier: int = 0, required_level: int = 0) -> Dictionary:
	var empty_skills: Array[String] = []
	return {
		"ok": false,
		"reason": reason,
		"message": message,
		"target_job": target_job,
		"next_tier": next_tier,
		"required_level": required_level,
		"new_skill_ids": empty_skills,
	}

static func _can_advance_sanitized(level: int, cur: Dictionary, instructor_job_id: String, override_cfg: Dictionary = {}) -> Dictionary:
	var cur_job: String = str(cur["job_id"])
	var cur_tier: int = int(cur["job_tier"])
	var target_job := normalize_job_id(instructor_job_id)
	if not is_advanced_job(target_job):
		return _reject("invalid_job", "無效的職業目標")
	if cur_job == "novice":
		var req_lv := get_tier_required_level(1, override_cfg)
		if req_lv <= 0:
			return _reject("invalid_config", "無效的轉職等級設定", target_job, 1)
		if level < req_lv:
			return _reject(
				"level_too_low",
				"需達 Lv.%d 才能一轉（目前 Lv.%d）" % [req_lv, level],
				target_job,
				1,
				req_lv
			)
		return {
			"ok": true,
			"reason": "",
			"message": "",
			"target_job": target_job,
			"next_tier": 1,
			"required_level": req_lv,
			"new_skill_ids": expected_unlocked_skills(target_job, 1, override_cfg),
		}
	if cur_job != target_job:
		return _reject("wrong_instructor", "已轉職其他職業，請前往所屬職業教官處進階", target_job)
	if cur_tier >= MAX_TIER:
		return _reject("max_tier", "已完成最高四轉", cur_job, MAX_TIER, 0)
	var next_tier := cur_tier + 1
	var next_req := get_tier_required_level(next_tier, override_cfg)
	if next_req <= 0:
		return _reject("invalid_config", "無效的轉職等級設定", cur_job, next_tier)
	if level < next_req:
		return _reject(
			"level_too_low",
			"需達 Lv.%d 才能%s（目前 Lv.%d）" % [next_req, get_tier_name(next_tier), level],
			cur_job,
			next_tier,
			next_req
		)
	var new_skills: Array[String] = []
	_append_unique(new_skills, get_skill_for_tier(cur_job, next_tier, override_cfg))
	return {
		"ok": true,
		"reason": "",
		"message": "",
		"target_job": cur_job,
		"next_tier": next_tier,
		"required_level": next_req,
		"new_skill_ids": new_skills,
	}

static func can_advance(state: Dictionary, instructor_job_id: String, override_cfg: Dictionary = {}) -> Dictionary:
	return _can_advance_sanitized(int(state.get("level", 1)), _sanitize_from_state(state, override_cfg), instructor_job_id, override_cfg)

static func _can_advance_to_tier_sanitized(level: int, cur: Dictionary, instructor_job_id: String, requested_tier: int, override_cfg: Dictionary = {}) -> Dictionary:
	if requested_tier < 1 or requested_tier > MAX_TIER:
		return _reject("invalid_tier", "無效的轉職階級")
	var cur_job: String = str(cur["job_id"])
	var cur_tier: int = int(cur["job_tier"])
	var target_job := normalize_job_id(instructor_job_id)
	if cur_job != "novice" and target_job != cur_job:
		return _can_advance_sanitized(level, cur, instructor_job_id, override_cfg)
	if requested_tier <= cur_tier:
		return _reject("already_unlocked", "已完成該階轉職，不可重複解鎖", cur_job, requested_tier)
	if requested_tier != cur_tier + 1:
		return _reject("tier_skip_forbidden", "必須依序完成前置轉職，不可跳轉", target_job, requested_tier)
	return _can_advance_sanitized(level, cur, instructor_job_id, override_cfg)

static func can_advance_to_tier(state: Dictionary, instructor_job_id: String, requested_tier: int, override_cfg: Dictionary = {}) -> Dictionary:
	return _can_advance_to_tier_sanitized(int(state.get("level", 1)), _sanitize_from_state(state, override_cfg), instructor_job_id, requested_tier, override_cfg)

static func apply_advance(state: Dictionary, instructor_job_id: String, requested_tier: int = -1, override_cfg: Dictionary = {}) -> Dictionary:
	var level := int(state.get("level", 1))
	var cur := _sanitize_from_state(state, override_cfg)
	var check := _can_advance_to_tier_sanitized(level, cur, instructor_job_id, requested_tier, override_cfg) if requested_tier > 0 else _can_advance_sanitized(level, cur, instructor_job_id, override_cfg)
	if not bool(check.get("ok", false)):
		return check
	var merged: Array[String] = (cur["unlocked_skill_ids"] as Array[String]).duplicate()
	var newly: Array[String] = []
	for sid: String in (check["new_skill_ids"] as Array[String]):
		if not merged.has(sid):
			merged.append(sid)
			newly.append(sid)
	var next_tier := int(check["next_tier"])
	return {
		"ok": true,
		"reason": "",
		"message": "",
		"job_id": str(check["target_job"]),
		"job_tier": next_tier,
		"unlocked_skill_ids": merged,
		"newly_unlocked_skills": newly,
		"is_first_advancement": next_tier == 1,
		"required_level": int(check["required_level"]),
	}

static func validate_weapon_equip(job_id: String, job_tier: int, item_info: Dictionary, override_cfg: Dictionary = {}) -> Dictionary:
	if item_info.is_empty():
		return {"ok": false, "reason": "unknown_item", "message": "未知物品"}
	var norm_job := normalize_job_id(job_id)
	if str(item_info.get("class_limit", "")) == "novice" and (norm_job != "novice" or job_tier > 0):
		return {"ok": false, "reason": "job_mismatch", "message": "與目前職業不相符"}
	var job_limit := str(item_info.get("job_limit", "")).strip_edges()
	if not job_limit.is_empty():
		if not (job_limit in VALID_JOBS) and not LEGACY_JOB_MAP.has(job_limit):
			return {"ok": false, "reason": "job_mismatch", "message": "與目前職業不相符"}
		if norm_job != normalize_job_id(job_limit):
			return {"ok": false, "reason": "job_mismatch", "message": "與目前職業不相符"}
	if str(item_info.get("category", "")) == "weapon" and item_info.has("weapon_category") and str(item_info.get("class_limit", "")) != "novice":
		if norm_job == "novice":
			return {"ok": false, "reason": "job_mismatch", "message": "與目前職業不相符"}
		var expected_cat := str(get_weapon_category_info(norm_job, override_cfg).get("weapon_category", ""))
		if not expected_cat.is_empty() and str(item_info["weapon_category"]) != expected_cat:
			return {"ok": false, "reason": "job_mismatch", "message": "與目前職業不相符"}
	return {"ok": true, "reason": "", "message": ""}
