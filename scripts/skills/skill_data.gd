class_name SkillData
extends RefCounted

## SK-CORE-01: single access point for the 26 job skills in `data/config/skills_config.json`.
## Looks skills up by job and slot (Q/W/E/R map to job tiers 1..4), validates each entry before
## it can be cast, and exposes the tunable `runtime` block with safe fallbacks so that no timing,
## range or VFX value has to be hard-coded in the executor.

const JobSystemScript = preload("res://scripts/core/job_system.gd")
const _SafeMath = preload("res://scripts/core/safe_math.gd")

const SLOT_ORDER: Array[String] = ["Q", "W", "E", "R"]
const DEFAULT_SLOT_TIERS: Dictionary = {"Q": 1, "W": 2, "E": 3, "R": 4}
const DEFAULT_ENGINE_SLOTS: Array[String] = ["W", "E", "R"]
const COOLDOWN_TRIGGERS: Array[String] = ["on_cast", "on_release", "on_all_summons_dead"]
const NUMERIC_FIELDS: Array[String] = [
	"damage_mult", "range_px", "radius_px", "cooldown_sec", "chain_radius_px", "duration_sec",
	"tick_interval_sec", "dot_mult_per_tick", "summon_hp_ratio", "summon_atk_ratio",
	"charge_sec", "max_channel_sec",
]
const INT_FIELDS: Array[String] = ["hits", "chain_max_bounces", "summon_count", "unlock_tier"]
## Every behaviour key the executor can run. A skill whose `mechanics.shape` / `mechanics.type`
## is missing from this list is rejected by `validate_skill()` instead of failing mid-cast.
const SUPPORTED_BEHAVIOURS: Array[String] = [
	"circle_self", "arc_front", "leap_slam", "single_target", "shadow_buff", "shadow_dash", "projectile_chain",
	"blink_strike", "line_pierce", "charged_single_target", "homing_tornado", "hold_channel_line", "hold_spin",
	"ranged_projectile", "lob_aoe", "summon", "telegraph_barrage", "party_heal", "party_invincible",
	"aoe_blast", "chain_lightning", "root_dot_aoe", "single_target_tri_element", "meteor_aoe",
	"warrior_v2_flame_dragon", "warrior_v2_dim_slash", "warrior_v2_holy_array", "warrior_v2_sky_swords",
]
## Runtime / test override for Warrior kit version ("" = read skills_config.json runtime.warrior_kit_version).
static var warrior_kit_override: String = ""
## Runtime / test override for Warrior v2 cooldown preset ("" = read skills_config.json runtime.warrior_v2_tuning).
static var warrior_v2_tuning_override: String = ""

## MOTION-1 (skill_motion.gd): the words a `mechanics.motion` block may use.
const MOTION_PHASES: Array[String] = ["cast", "charge", "release", "hit", "stab", "end"]
const MOTION_KEYS: Array[String] = ["move", "lock_sec", "tracks"]
## Per track type: its own number fields (finite, >= 0) and the other keys it may carry.
const MOTION_TRACKS: Dictionary = {
	"dash": {"numbers": ["dist_px", "dur", "min_px"], "other": ["ease", "dir", "stop_before_enemy"]},
	"lift": {"numbers": ["height_px", "dur"], "other": ["curve"]},
	"squash": {"numbers": ["sx", "sy", "dur"], "other": ["ease"]},
	"lean": {"numbers": ["deg", "dur"], "other": ["ease", "alt"]},
	"spin_facing": {"numbers": ["turns", "dur", "dirs"], "other": []},
	"shake": {"numbers": ["amp_px", "dur", "hz"], "other": []},
	"afterimage": {"numbers": ["count", "interval"], "other": ["tint"]},
}
const MOTION_TRACK_COMMON: Array[String] = ["on", "t", "type", "every"]
const MOTION_EASES: Array[String] = ["linear", "in", "out", "in_out"]
const MOTION_CURVES: Array[String] = ["arc", "hold", "rise", "fall"]
const MOTION_DASH_DIRS: Array[String] = ["aim", "back", "side_alt"]

static func get_config() -> Dictionary:
	return JobSystemScript._get_skills_config()

static func get_all_skills() -> Dictionary:
	var raw: Variant = get_config().get("skills", {})
	return raw as Dictionary if raw is Dictionary else {}

static func get_warrior_kit_version() -> String:
	if not warrior_kit_override.is_empty():
		return warrior_kit_override
	var v := str(get_runtime().get("warrior_kit_version", "legacy")).strip_edges().to_lower()
	return v if v in ["legacy", "v2"] else "legacy"

static func get_warrior_v2_tuning() -> String:
	if not warrior_v2_tuning_override.is_empty():
		return warrior_v2_tuning_override
	var v := str(get_runtime().get("warrior_v2_tuning", "fast")).strip_edges().to_lower()
	return v if v in ["fast", "proposal"] else "fast"

static func is_warrior_v2_active() -> bool:
	return get_warrior_kit_version() == "v2"

static func get_skill(skill_id: String) -> Dictionary:
	if is_warrior_v2_active() and skill_id.begins_with("SK-WAR-"):
		var v2_map: Variant = get_config().get("warrior_v2_skills", {})
		if v2_map is Dictionary and (v2_map as Dictionary).has(skill_id):
			var sk: Dictionary = ((v2_map as Dictionary)[skill_id] as Dictionary).duplicate(true)
			var tuning_key := get_warrior_v2_tuning()
			var presets: Variant = get_runtime().get("warrior_v2_presets", {})
			if presets is Dictionary and (presets as Dictionary).has(tuning_key):
				var p_entry: Variant = ((presets as Dictionary)[tuning_key] as Dictionary).get(skill_id, null)
				if p_entry is Dictionary:
					for k: Variant in (p_entry as Dictionary).keys():
						sk[k] = (p_entry as Dictionary)[k]
			return sk
	var raw: Variant = get_all_skills().get(skill_id, null)
	return (raw as Dictionary).duplicate(true) if raw is Dictionary else {}

static func get_runtime() -> Dictionary:
	var raw: Variant = get_config().get("runtime", {})
	return raw as Dictionary if raw is Dictionary else {}

## Reads a runtime number (dot path such as "summon.attack_interval_sec"). Non-finite or negative
## values fall back to `default_val` so a typo in the JSON cannot freeze or crash a cast.
static func rt_float(dot_path: String, default_val: float) -> float:
	var cur: Variant = get_runtime()
	for part: String in dot_path.split("."):
		if not (cur is Dictionary) or not (cur as Dictionary).has(part):
			return default_val
		cur = (cur as Dictionary)[part]
	if not _SafeMath.is_finite_number(cur) or float(cur) < 0.0:
		return default_val
	return float(cur)

static func rt_bool(dot_path: String, default_val: bool) -> bool:
	var cur: Variant = get_runtime()
	for part: String in dot_path.split("."):
		if not (cur is Dictionary) or not (cur as Dictionary).has(part):
			return default_val
		cur = (cur as Dictionary)[part]
	return bool(cur) if cur is bool else default_val

static func get_vfx_color(skill_id: String, fallback: Color = Color("#38bdf8")) -> Color:
	var colors: Variant = get_runtime().get("vfx_colors", {})
	if colors is Dictionary and (colors as Dictionary).has(skill_id):
		var hex := str((colors as Dictionary)[skill_id])
		if Color.html_is_valid(hex):
			return Color(hex)
	return fallback

static func normalize_slot(slot: String) -> String:
	return slot.strip_edges().to_upper()

static func get_slot_tier(slot: String) -> int:
	var key := normalize_slot(slot)
	var tiers: Variant = get_runtime().get("slot_tiers", {})
	if tiers is Dictionary and (tiers as Dictionary).has(key) and _SafeMath.is_finite_number((tiers as Dictionary)[key]):
		return clampi(int((tiers as Dictionary)[key]), 0, JobSystemScript.MAX_TIER)
	return int(DEFAULT_SLOT_TIERS.get(key, 0))

## Slots driven by this engine. Q keeps the existing per-job active skill until it is migrated.
static func get_engine_slots() -> Array[String]:
	var out: Array[String] = []
	var raw: Variant = get_runtime().get("engine_slots", null)
	if raw is Array:
		for v: Variant in raw:
			var key := normalize_slot(str(v))
			if key in SLOT_ORDER and not (key in out):
				out.append(key)
	if out.is_empty():
		out = DEFAULT_ENGINE_SLOTS.duplicate()
	return out

static func is_engine_slot(slot: String) -> bool:
	return normalize_slot(slot) in get_engine_slots()

## Skill id configured for `job_id` on `slot` (empty for novice or an unknown slot).
static func get_skill_id_for_slot(job_id: String, slot: String) -> String:
	var tier := get_slot_tier(slot)
	if tier <= 0:
		return ""
	return JobSystemScript.get_skill_for_tier(JobSystemScript.normalize_job_id(job_id), tier)

static func get_behaviour(skill: Dictionary) -> String:
	var mech: Variant = skill.get("mechanics", {})
	if not (mech is Dictionary):
		return ""
	var md := mech as Dictionary
	if md.has("shape"):
		return str(md["shape"])
	return str(md.get("type", ""))

static func get_mech(skill: Dictionary, key: String, default_val: Variant) -> Variant:
	var mech: Variant = skill.get("mechanics", {})
	if mech is Dictionary and (mech as Dictionary).has(key):
		return (mech as Dictionary)[key]
	return default_val

static func get_mech_float(skill: Dictionary, key: String, default_val: float) -> float:
	var v: Variant = get_mech(skill, key, default_val)
	if not _SafeMath.is_finite_number(v) or float(v) < 0.0:
		return default_val
	return float(v)

## Returns the list of problems that make a skill unsafe to cast (empty means castable data).
static func validate_skill(skill: Dictionary, expected_job: String = "", expected_slot: String = "") -> Array[String]:
	var errors: Array[String] = []
	if skill.is_empty():
		errors.append("skill is missing")
		return errors
	var sid := str(skill.get("id", ""))
	if sid.is_empty():
		errors.append("id is missing")
	var job := str(skill.get("job_id", ""))
	if not (job in JobSystemScript.ADVANCED_JOBS):
		errors.append("%s: invalid job_id '%s'" % [sid, job])
	elif not expected_job.is_empty() and job != JobSystemScript.normalize_job_id(expected_job):
		errors.append("%s: belongs to %s, not %s" % [sid, job, expected_job])
	var slot := normalize_slot(str(skill.get("slot", "")))
	if not expected_slot.is_empty() and slot != normalize_slot(expected_slot):
		errors.append("%s: slot %s does not match %s" % [sid, slot, normalize_slot(expected_slot)])
	for key: String in NUMERIC_FIELDS:
		var v: Variant = skill.get(key, null)
		if not _SafeMath.is_finite_number(v) or float(v) < 0.0:
			errors.append("%s.%s must be a finite number >= 0" % [sid, key])
	for key: String in INT_FIELDS:
		var v: Variant = skill.get(key, null)
		if not _SafeMath.is_finite_number(v) or float(v) < 0.0 or not is_equal_approx(float(v), floorf(float(v))):
			errors.append("%s.%s must be a whole number >= 0" % [sid, key])
	var trigger := str(skill.get("cooldown_trigger", ""))
	if not (trigger in COOLDOWN_TRIGGERS):
		errors.append("%s.cooldown_trigger '%s' is not supported" % [sid, trigger])
	var behaviour := get_behaviour(skill)
	if not (behaviour in SUPPORTED_BEHAVIOURS):
		errors.append("%s: behaviour '%s' has no executor" % [sid, behaviour])
	if errors.is_empty():
		if trigger == "on_all_summons_dead" and int(skill.get("summon_count", 0)) <= 0:
			errors.append("%s: summon cooldown needs summon_count >= 1" % sid)
		if behaviour in ["hold_channel_line", "hold_spin"] and float(skill.get("tick_interval_sec", 0.0)) <= 0.0:
			errors.append("%s: channel needs tick_interval_sec > 0" % sid)
		if behaviour in ["homing_tornado", "root_dot_aoe"] and float(skill.get("tick_interval_sec", 0.0)) <= 0.0:
			errors.append("%s: periodic skill needs tick_interval_sec > 0" % sid)
	var mech: Variant = skill.get("mechanics", {})
	if mech is Dictionary and (mech as Dictionary).has("motion"):
		for e: String in validate_motion((mech as Dictionary)["motion"]):
			errors.append("%s.motion: %s" % [sid, e])
	return errors

## Problems of a `mechanics.motion` block (empty = safe to play). Limits come from runtime.motion:
## max_dash_px (all dashes together), max_lean_deg, squash_min / squash_max, max_lift_px, max_shake_px.
static func validate_motion(motion: Variant) -> Array[String]:
	var errors: Array[String] = []
	if not (motion is Dictionary):
		return ["must be an object"]
	var md := motion as Dictionary
	for key: Variant in md.keys():
		if not (str(key) in MOTION_KEYS):
			errors.append("unknown key '%s'" % str(key))
	var move := str(md.get("move", "free"))
	if not (move in ["lock", "free"]):
		var mult := move.substr(5)
		if not move.begins_with("slow:") or not mult.is_valid_float() or float(mult) <= 0.0 or float(mult) > 1.0:
			errors.append("move '%s' must be lock, free or slow:<0..1>" % move)
	if md.has("lock_sec") and not _non_negative(md["lock_sec"]):
		errors.append("lock_sec must be a finite number >= 0")
	var tracks: Variant = md.get("tracks", [])
	if not (tracks is Array):
		errors.append("tracks must be an array")
		return errors
	var dash_total := 0.0
	for i in range((tracks as Array).size()):
		var tr: Variant = (tracks as Array)[i]
		if not (tr is Dictionary):
			errors.append("track %d must be an object" % i)
			continue
		var td := tr as Dictionary
		var type := str(td.get("type", ""))
		var where := "track %d (%s)" % [i, type]
		if not MOTION_TRACKS.has(type):
			errors.append("%s: unknown type" % where)
			continue
		var spec: Dictionary = MOTION_TRACKS[type]
		for key: Variant in td.keys():
			if not (str(key) in MOTION_TRACK_COMMON or str(key) in spec["numbers"] or str(key) in spec["other"]):
				errors.append("%s: unknown key '%s'" % [where, str(key)])
		if not (str(td.get("on", "")) in MOTION_PHASES):
			errors.append("%s: on '%s' is not a cast phase" % [where, str(td.get("on", ""))])
		if not _non_negative(td.get("t", 0.0)):
			errors.append("%s: t must be a finite number >= 0" % where)
		if td.has("every") and (not _non_negative(td["every"]) or int(td["every"]) < 1 or not is_equal_approx(float(td["every"]), floorf(float(td["every"])))):
			errors.append("%s: every must be a whole number >= 1" % where)
		var bad_number := false
		for key: String in spec["numbers"]:
			if td.has(key) and not _non_negative(td[key]):
				errors.append("%s: %s must be a finite number >= 0" % [where, key])
				bad_number = true
		if bad_number:
			continue
		if type != "afterimage" and float(td.get("dur", 0.0)) <= 0.0:
			errors.append("%s: dur must be > 0" % where)
		if td.has("ease") and not (str(td["ease"]) in MOTION_EASES):
			errors.append("%s: ease '%s' is not one of %s" % [where, str(td["ease"]), str(MOTION_EASES)])
		match type:
			"dash":
				dash_total += float(td.get("dist_px", 0.0))
				if not (str(td.get("dir", "aim")) in MOTION_DASH_DIRS):
					errors.append("%s: dir '%s' is not one of %s" % [where, str(td.get("dir", "")), str(MOTION_DASH_DIRS)])
			"lift":
				if not (str(td.get("curve", "arc")) in MOTION_CURVES):
					errors.append("%s: curve '%s' is not one of %s" % [where, str(td.get("curve", "")), str(MOTION_CURVES)])
				if float(td.get("height_px", 0.0)) > rt_float("motion.max_lift_px", 32.0):
					errors.append("%s: height_px is above runtime.motion.max_lift_px" % where)
			"squash":
				var lo := rt_float("motion.squash_min", 0.85)
				var hi := rt_float("motion.squash_max", 1.2)
				for key: String in ["sx", "sy"]:
					var v := float(td.get(key, 1.0))
					if v < lo - 0.0001 or v > hi + 0.0001:
						errors.append("%s: %s %.2f is outside %.2f..%.2f" % [where, key, v, lo, hi])
			"lean":
				if float(td.get("deg", 0.0)) > rt_float("motion.max_lean_deg", 12.0) + 0.0001:
					errors.append("%s: deg is above runtime.motion.max_lean_deg" % where)
			"spin_facing":
				if not (int(td.get("dirs", 8)) in [4, 8]):
					errors.append("%s: dirs must be 4 or 8" % where)
			"shake":
				if float(td.get("amp_px", 0.0)) > rt_float("motion.max_shake_px", 4.0):
					errors.append("%s: amp_px is above runtime.motion.max_shake_px" % where)
			"afterimage":
				if int(td.get("count", 1)) < 1:
					errors.append("%s: count must be >= 1" % where)
				if td.has("tint") and not Color.html_is_valid(str(td["tint"])):
					errors.append("%s: tint '%s' is not a colour" % [where, str(td["tint"])])
	if dash_total > rt_float("motion.max_dash_px", 96.0):
		errors.append("dashes cover %.0f px, above runtime.motion.max_dash_px" % dash_total)
	return errors

static func _non_negative(v: Variant) -> bool:
	return _SafeMath.is_finite_number(v) and float(v) >= 0.0

## Validates every configured job skill; used by tests and logged once by the caster.
static func validate_all() -> Dictionary:
	var report := {}
	for sid: Variant in get_all_skills().keys():
		var sk := get_skill(str(sid))
		var errs := validate_skill(sk)
		if str(sk.get("slot", "")).to_lower() != "basic":
			var tier_sid := JobSystemScript.get_skill_for_tier(str(sk.get("job_id", "")), get_slot_tier(str(sk.get("slot", ""))))
			if tier_sid != str(sid):
				errs.append("%s: jobs_config tier_skills points to '%s'" % [str(sid), tier_sid])
		if not errs.is_empty():
			report[str(sid)] = errs
	return report
