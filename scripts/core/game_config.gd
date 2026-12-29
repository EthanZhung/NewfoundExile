extends Node

const _SafeMath = preload("res://scripts/core/safe_math.gd")
const DEFAULT_BASE_DIR := "res://data/config"
const DOMAIN_FILES := {
	"combat": "combat_config.json",
	"jobs": "jobs_config.json",
	"equipment": "equipment_config.json",
	"skills": "skills_config.json",
	"world": "world_config.json",
	"loot": "loot_config.json",
	"enemies": "enemies_config.json",
}
const REQUIRED_JOBS := ["novice", "warrior", "ninja", "lancer", "mechanist", "druid", "mage"]
const REQUIRED_SLOTS := ["weapon", "armor", "pants", "boots", "gloves", "earring", "ring"]

var _sections: Dictionary = {}
var _load_errors: Dictionary = {}
var _fallbacks: Dictionary = {}

func _ready() -> void:
	reload_all(DEFAULT_BASE_DIR)

func reload_all(base_dir: String = DEFAULT_BASE_DIR) -> bool:
	_sections.clear()
	_load_errors.clear()
	_fallbacks.clear()
	for domain: String in DOMAIN_FILES.keys():
		var filename: String = DOMAIN_FILES[domain]
		var path := base_dir.path_join(filename)
		var errors: Array[String] = []
		var parsed: Variant = null
		var file := FileAccess.open(path, FileAccess.READ)
		if file == null:
			errors.append("missing or unreadable config file: %s" % path)
		else:
			var text := file.get_as_text()
			var json := JSON.new()
			var parse_err := json.parse(text)
			if parse_err != OK:
				errors.append("invalid JSON in %s (line %d): %s" % [path, json.get_error_line(), json.get_error_message()])
			elif not (json.data is Dictionary):
				errors.append("root JSON value must be an object in %s" % path)
			else:
				parsed = json.data
		if errors.is_empty():
			errors = _validate_domain(domain, parsed as Dictionary)
		if errors.is_empty():
			_sections[domain] = parsed
			_fallbacks[domain] = false
		else:
			_load_errors[domain] = errors
			_fallbacks[domain] = true
			_sections[domain] = _default_domain(domain)
			push_warning("[GameConfig] Domain '%s' fallback activated: %s" % [domain, "; ".join(errors)])
	return _load_errors.is_empty()

func get_section(domain: String) -> Dictionary:
	var sec: Variant = _sections.get(domain, null)
	if sec is Dictionary:
		return sec
	return {}

func get_value(domain: String, dot_path: String, default_val: Variant = null) -> Variant:
	var cur: Variant = _sections.get(domain, null)
	if cur == null:
		return default_val
	if dot_path.is_empty():
		return cur
	for part: String in dot_path.split("."):
		if cur is Dictionary:
			var d := cur as Dictionary
			if not d.has(part):
				return default_val
			cur = d[part]
		elif cur is Array and part.is_valid_int():
			var arr := cur as Array
			var idx := part.to_int()
			if idx < 0 or idx >= arr.size():
				return default_val
			cur = arr[idx]
		else:
			return default_val
	return cur

func get_load_errors() -> Dictionary:
	return _load_errors.duplicate(true)

func is_using_fallback(domain: String) -> bool:
	return bool(_fallbacks.get(domain, false))

func has_errors() -> bool:
	return not _load_errors.is_empty()

func _is_whole_int(v: Variant) -> bool:
	if typeof(v) == TYPE_INT:
		return true
	if typeof(v) == TYPE_FLOAT:
		var f := float(v)
		return not is_nan(f) and not is_inf(f) and absf(f - roundf(f)) < 0.0001
	return false

func _validate_domain(domain: String, data: Dictionary) -> Array[String]:
	match domain:
		"combat":
			return _validate_combat(data)
		"jobs":
			return _validate_jobs(data)
		"equipment":
			return _validate_equipment(data)
		"skills":
			return _validate_skills(data)
		"world":
			return _validate_world(data)
		"loot":
			return _validate_loot(data)
		"enemies":
			return _validate_enemies(data)
		_:
			return ["unknown domain: %s" % domain]

func _validate_enemies(data: Dictionary) -> Array[String]:
	var errors: Array[String] = []
	for key: String in ["runtime", "monsters", "bosses", "encounters"]:
		if not (data.get(key, null) is Dictionary):
			errors.append("enemies.%s must be an object" % key)
	if not errors.is_empty():
		return errors
	for group: String in ["monsters", "bosses", "summons"]:
		for id: String in data.get(group, {}):
			var def: Variant = data[group][id]
			if not (def is Dictionary):
				errors.append("enemies.%s.%s must be an object" % [group, id])
				continue
			for key: String in ["speed", "hp_mult", "attack_mult", "attack_range", "windup_sec", "recover_sec"]:
				var v: Variant = (def as Dictionary).get(key, null)
				if not _SafeMath.is_finite_number(v) or float(v) <= 0.0:
					errors.append("enemies.%s.%s.%s must be > 0" % [group, id, key])
	for scene_id: String in data["encounters"]:
		var enc: Variant = data["encounters"][scene_id]
		if not (enc is Dictionary):
			errors.append("enemies.encounters.%s must be an object" % scene_id)
			continue
		for group: String in ["monsters", "bosses"]:
			for id: Variant in (enc as Dictionary).get(group, []):
				if not (data[group] as Dictionary).has(id):
					errors.append("enemies.encounters.%s refers to unknown %s '%s'" % [scene_id, group, id])
	for id: String in data["bosses"]:
		var own: Variant = data["bosses"][id].get("fight_hp_mult", 1.0) if data["bosses"][id] is Dictionary else 1.0
		if not (_is_level_table(own, true) if own is Array else _SafeMath.is_finite_number(own) and float(own) > 0.0):
			errors.append("enemies.bosses.%s.fight_hp_mult must be a number > 0 or a list of [level, number > 0]" % id)
	errors.append_array(_validate_boss_fight((data["runtime"] as Dictionary).get("boss_fight", {})))
	return errors

## BOSS-FIGHT-001: how long a boss fight lasts and what an ultimate does. A missing key uses the
## default in code.
func _validate_boss_fight(raw: Variant) -> Array[String]:
	var errors: Array[String] = []
	if not (raw is Dictionary):
		errors.append("enemies.runtime.boss_fight must be an object")
		return errors
	var bf := raw as Dictionary
	for table: Array in [["hp_mult_by_level", true], ["party_hp_by_level", false]]:
		if not _is_level_table(bf.get(table[0], [[1, 1.0]]), table[1]):
			errors.append("enemies.runtime.boss_fight.%s must be a list of [level, value] with rising levels" % table[0])
	for key: String in ["weak_damage_mult", "circle_radius_px", "circle_telegraph_sec"]:
		if not _SafeMath.is_finite_number(bf.get(key, 1.0)) or float(bf.get(key, 1.0)) <= 0.0:
			errors.append("enemies.runtime.boss_fight.%s must be > 0" % key)
	for key: String in ["weak_sec", "circle_damage_mult"]:
		if not _SafeMath.is_finite_number(bf.get(key, 0.0)) or float(bf.get(key, 0.0)) < 0.0:
			errors.append("enemies.runtime.boss_fight.%s must be >= 0" % key)
	var share: Variant = bf.get("ultimate_hp_share", 0.5)
	if not _SafeMath.is_finite_number(share) or float(share) < 0.0 or float(share) > 1.0:
		errors.append("enemies.runtime.boss_fight.ultimate_hp_share must be in [0, 1]")
	var jobs: Variant = bf.get("job_hp_mult", {})
	if not (jobs is Dictionary) or (jobs as Dictionary).values().any(func(v: Variant) -> bool: return not (_is_level_table(v, true) if v is Array else _SafeMath.is_finite_number(v) and float(v) > 0.0)):
		errors.append("enemies.runtime.boss_fight.job_hp_mult must map jobs to numbers > 0 or lists of [level, number > 0]")
	var below := 1.0
	var phases: Variant = bf.get("phases", [])
	for ph: Variant in phases if phases is Array else [null]:
		var at: Variant = (ph as Dictionary).get("hp_below") if ph is Dictionary else null
		if not _SafeMath.is_finite_number(at) or float(at) <= 0.0 or float(at) >= below:
			errors.append("enemies.runtime.boss_fight.phases must be a list with falling hp_below between 0 and 1")
			break
		below = float(at)
	return errors

## A list of [level, value] with rising levels; values are >= 0, or > 0 with `positive`.
func _is_level_table(points: Variant, positive: bool) -> bool:
	if not (points is Array) or (points as Array).is_empty():
		return false
	var last := 0.0
	for p: Variant in points:
		if not (p is Array) or (p as Array).size() != 2 or not _SafeMath.is_finite_number(p[0]) or not _SafeMath.is_finite_number(p[1]) \
				or float(p[0]) <= last or float(p[1]) < 0.0 or (positive and float(p[1]) == 0.0):
			return false
		last = float(p[0])
	return true

func _validate_combat(data: Dictionary) -> Array[String]:
	var errors: Array[String] = []
	var max_lv: Variant = data.get("max_level", null)
	if not _is_whole_int(max_lv) or int(max_lv) != 150:
		errors.append("combat.max_level must be 150")
	var sp: Variant = data.get("stat_points_per_level", null)
	if not _is_whole_int(sp) or int(sp) <= 0:
		errors.append("combat.stat_points_per_level must be a positive integer")
	var caps: Variant = data.get("caps", null)
	if not (caps is Dictionary):
		errors.append("combat.caps must be an object")
	else:
		var c := caps as Dictionary
		var crit_rate: Variant = c.get("crit_rate", null)
		if not _SafeMath.is_finite_number(crit_rate) or float(crit_rate) <= 0.0 or float(crit_rate) > 1.0:
			errors.append("combat.caps.crit_rate must be in (0.0, 1.0]")
		var elem_res: Variant = c.get("element_resist", null)
		if not _SafeMath.is_finite_number(elem_res) or float(elem_res) < 0.0 or float(elem_res) > 0.9:
			errors.append("combat.caps.element_resist must be in [0.0, 0.9]")
		var hit_min: Variant = c.get("hit_rate_min", null)
		var hit_max: Variant = c.get("hit_rate_max", null)
		if not _SafeMath.is_finite_number(hit_min) or not _SafeMath.is_finite_number(hit_max):
			errors.append("combat.caps hit_rate_min and hit_rate_max must be finite numbers")
		elif float(hit_min) <= 0.0 or float(hit_min) >= float(hit_max) or float(hit_max) > 1.0:
			errors.append("combat.caps must satisfy 0 < hit_rate_min < hit_rate_max <= 1.0")
	var curve: Variant = data.get("exp_curve", ExpCurve.FALLBACK)
	if not (curve is Dictionary):
		errors.append("combat.exp_curve must be an object")
	else:
		for key: String in ["base", "linear_per_level", "quad_per_level"]:
			var v: Variant = (curve as Dictionary).get(key, null)
			if not _is_whole_int(v) or int(v) < (1 if key == "base" else 0):
				errors.append("combat.exp_curve.%s must be a whole number of at least %d" % [key, 1 if key == "base" else 0])
		var early: Variant = (curve as Dictionary).get("early_mult", 1.0)
		if not _SafeMath.is_finite_number(early) or float(early) <= 0.0 or float(early) > 1.0:
			errors.append("combat.exp_curve.early_mult must be in (0.0, 1.0]")
	var mg: Variant = data.get("monster_growth", null)
	if not (mg is Dictionary):
		errors.append("combat.monster_growth must be an object")
	else:
		var m := mg as Dictionary
		var base_hp: Variant = m.get("normal_base_hp", null)
		if not _SafeMath.is_finite_number(base_hp) or float(base_hp) <= 0.0:
			errors.append("combat.monster_growth.normal_base_hp must be > 0")
		var exp_base: Variant = m.get("hp_exp_base", null)
		if not _SafeMath.is_finite_number(exp_base) or float(exp_base) < 1.0:
			errors.append("combat.monster_growth.hp_exp_base must be >= 1.0")
	errors.append_array(_validate_shield(data.get("shield", null)))
	return errors

## SHIELD-001: optional `shield` block (base shield of every player-side character).
func _validate_shield(raw: Variant) -> Array[String]:
	var errors: Array[String] = []
	if raw == null:
		return errors
	if not (raw is Dictionary):
		errors.append("combat.shield must be an object")
		return errors
	var sh := raw as Dictionary
	var layers: Variant = sh.get("max_layers", 3)
	if not _is_whole_int(layers) or int(layers) < 1 or int(layers) > 99:
		errors.append("combat.shield.max_layers must be an integer in [1, 99]")
	for key: String in ["regen_unhit_sec", "absorbed_hit_invuln_sec", "shockwave_radius_px", "shockwave_push_px"]:
		var v: Variant = sh.get(key, 0.0)
		if not _SafeMath.is_finite_number(v) or float(v) < 0.0:
			errors.append("combat.shield.%s must be a finite number >= 0" % key)
	for key: String in ["enabled", "absorbed_hit_grants_invuln", "absorbed_hit_knockback", "absorbed_hit_hurt_flash", "shockwave_push_elite", "shockwave_push_boss", "dot_takes_layer"]:
		if sh.has(key) and typeof(sh[key]) != TYPE_BOOL:
			errors.append("combat.shield.%s must be true or false" % key)
	return errors

func _validate_jobs(data: Dictionary) -> Array[String]:
	var errors: Array[String] = []
	var tiers: Variant = data.get("tier_levels", null)
	if not (tiers is Array) or (tiers as Array).size() != 4:
		errors.append("jobs.tier_levels must be an array of 4 integers")
	else:
		var arr := tiers as Array
		var prev := 0
		for i in range(4):
			if not _is_whole_int(arr[i]) or int(arr[i]) <= prev:
				errors.append("jobs.tier_levels must be strictly ascending positive integers")
				break
			prev = int(arr[i])
	var jobs_dict: Variant = data.get("jobs", null)
	if not (jobs_dict is Dictionary):
		errors.append("jobs.jobs must be an object")
	else:
		var jd := jobs_dict as Dictionary
		for job_id: String in REQUIRED_JOBS:
			if not jd.has(job_id) or not (jd[job_id] is Dictionary):
				errors.append("jobs.jobs missing job object: %s" % job_id)
				continue
			var job := jd[job_id] as Dictionary
			var atk: Variant = job.get("base_weapon_attack", null)
			if not _SafeMath.is_finite_number(atk) or float(atk) <= 0.0:
				errors.append("jobs.jobs.%s.base_weapon_attack must be > 0" % job_id)
			var hit: Variant = job.get("base_weapon_hit", null)
			if not _SafeMath.is_finite_number(hit) or float(hit) <= 0.0:
				errors.append("jobs.jobs.%s.base_weapon_hit must be > 0" % job_id)
			var crit: Variant = job.get("base_weapon_crit_rate", null)
			if not _SafeMath.is_finite_number(crit) or float(crit) < 0.0 or float(crit) > 1.0:
				errors.append("jobs.jobs.%s.base_weapon_crit_rate must be in [0.0, 1.0]" % job_id)
			var growth: Variant = job.get("level_growth", null)
			if not (growth is Dictionary):
				errors.append("jobs.jobs.%s.level_growth must be an object" % job_id)
			else:
				for key: String in ["max_hp", "attack", "defense", "hit", "evasion"]:
					var per_level: Variant = (growth as Dictionary).get(key, null)
					if not _SafeMath.is_finite_number(per_level) or float(per_level) < 0.0:
						errors.append("jobs.jobs.%s.level_growth.%s must be a finite number >= 0" % [job_id, key])
	return errors

func _validate_equipment(data: Dictionary) -> Array[String]:
	var errors: Array[String] = []
	var slots: Variant = data.get("slots", null)
	if not (slots is Dictionary):
		errors.append("equipment.slots must be an object")
	else:
		var sd := slots as Dictionary
		for slot_id: String in REQUIRED_SLOTS:
			if not sd.has(slot_id):
				errors.append("equipment.slots missing key: %s" % slot_id)
	var rarities: Variant = data.get("rarities", null)
	if not (rarities is Array) or (rarities as Array).size() != 7:
		errors.append("equipment.rarities must be an array of 7 entries")
	else:
		var weights: Array = []
		for entry in (rarities as Array):
			if not (entry is Dictionary):
				weights.append(null)
				continue
			weights.append((entry as Dictionary).get("drop_weight", null))
		if not _SafeMath.validate_probability_weights(weights, 100.0, 0.01):
			errors.append("equipment.rarities drop_weight values must be positive finite numbers summing to 100.0")
		for entry in (rarities as Array):
			if entry is Dictionary and (entry as Dictionary).has("unappraised_rate"):
				var rate: Variant = (entry as Dictionary)["unappraised_rate"]
				if not _SafeMath.is_finite_number(rate) or float(rate) < 0.0 or float(rate) > 1.0:
					errors.append("equipment.rarities unappraised_rate must be in [0.0, 1.0]")
	var appraisal: Variant = data.get("appraisal", {})
	if not (appraisal is Dictionary):
		errors.append("equipment.appraisal must be an object")
	else:
		var price: Variant = (appraisal as Dictionary).get("magnifier_shop_price", 50)
		if not _is_whole_int(price) or int(price) < 1:
			errors.append("equipment.appraisal.magnifier_shop_price must be a positive integer")
	var affixes: Variant = data.get("potential_affixes", null)
	if not (affixes is Array) or (affixes as Array).size() < 18:
		errors.append("equipment.potential_affixes must be an array of at least 18 entries")
	else:
		var affix_arr := affixes as Array
		for i in range(affix_arr.size()):
			var entry: Variant = affix_arr[i]
			if not (entry is Dictionary):
				errors.append("equipment.potential_affixes[%d] must be an object" % i)
				continue
			var ad := entry as Dictionary
			var min_v: Variant = ad.get("min", null)
			var max_v: Variant = ad.get("max", null)
			if not _SafeMath.is_finite_number(min_v) or not _SafeMath.is_finite_number(max_v) or float(min_v) > float(max_v):
				errors.append("equipment.potential_affixes[%d] must have finite min <= max" % i)
	var reforge: Variant = data.get("reforge", null)
	if not (reforge is Dictionary):
		errors.append("equipment.reforge must be an object")
	else:
		var lock_costs: Variant = (reforge as Dictionary).get("lock_costs", null)
		if not (lock_costs is Array) or (lock_costs as Array).size() != 6:
			errors.append("equipment.reforge.lock_costs must be an array of 6 integers")
		else:
			var arr := lock_costs as Array
			var prev := 0
			for i in range(6):
				if not _is_whole_int(arr[i]) or int(arr[i]) <= prev:
					errors.append("equipment.reforge.lock_costs must be strictly ascending positive integers")
					break
				prev = int(arr[i])
	var enhancement: Variant = data.get("enhancement", null)
	if not (enhancement is Dictionary):
		errors.append("equipment.enhancement must be an object")
	else:
		var step: Variant = (enhancement as Dictionary).get("cost_double_step", null)
		if not _is_whole_int(step) or int(step) <= 0:
			errors.append("equipment.enhancement.cost_double_step must be > 0")
		var per_level: Variant = (enhancement as Dictionary).get("max_per_item_level", 1.0)
		if not (per_level is int or per_level is float) or not is_finite(float(per_level)) or float(per_level) < 0.0:
			errors.append("equipment.enhancement.max_per_item_level must be >= 0")
	return errors

func _validate_skills(data: Dictionary) -> Array[String]:
	var errors: Array[String] = []
	var skills_dict: Variant = data.get("skills", null)
	if not (skills_dict is Dictionary):
		errors.append("skills.skills must be an object")
		return errors
	var sd := skills_dict as Dictionary
	if sd.size() != 26:
		errors.append("skills.skills must contain exactly 26 entries (got %d)" % sd.size())
	for skill_id: Variant in sd.keys():
		var entry: Variant = sd[skill_id]
		if not (entry is Dictionary):
			errors.append("skills.skills.%s must be an object" % str(skill_id))
			continue
		var sk := entry as Dictionary
		var job_id: Variant = sk.get("job_id", null)
		if not (job_id is String) or not (str(job_id) in REQUIRED_JOBS):
			errors.append("skills.skills.%s has invalid job_id" % str(skill_id))
		var cd: Variant = sk.get("cooldown_sec", null)
		if not _SafeMath.is_finite_number(cd) or float(cd) < 0.0:
			errors.append("skills.skills.%s.cooldown_sec must be >= 0.0" % str(skill_id))
		var dmg: Variant = sk.get("damage_mult", null)
		if not _SafeMath.is_finite_number(dmg) or float(dmg) < 0.0:
			errors.append("skills.skills.%s.damage_mult must be >= 0.0" % str(skill_id))
		var tier: Variant = sk.get("unlock_tier", null)
		if not _is_whole_int(tier) or int(tier) < 0 or int(tier) > 4:
			errors.append("skills.skills.%s.unlock_tier must be an integer in 0..4" % str(skill_id))
	return errors

func _validate_world(data: Dictionary) -> Array[String]:
	var errors: Array[String] = []
	var regions: Variant = data.get("regions", null)
	if not (regions is Array) or (regions as Array).size() != 6:
		errors.append("world.regions must be an array of 6 entries")
	else:
		var reg_arr := regions as Array
		for i in range(reg_arr.size()):
			var entry: Variant = reg_arr[i]
			if not (entry is Dictionary):
				errors.append("world.regions[%d] must be an object" % i)
				continue
			var reg := entry as Dictionary
			var maps: Variant = reg.get("wild_maps", null)
			if not (maps is Array) or (maps as Array).size() != 3:
				errors.append("world.regions[%d].wild_maps must be an array of 3 entries" % i)
			var boss: Variant = reg.get("wild_boss", null)
			if not (boss is Dictionary) or (boss as Dictionary).is_empty():
				errors.append("world.regions[%d].wild_boss must be a non-empty object" % i)
	var map: Variant = data.get("world_map", {})
	if not (map is Dictionary):
		errors.append("world.world_map must be an object")
	else:
		for group: String in ["villages", "wild"]:
			var places: Variant = (map as Dictionary).get(group, {})
			if not (places is Dictionary):
				errors.append("world.world_map.%s must be an object" % group)
				continue
			for id: String in places:
				if not (places[id] is Array) or (places[id] as Array).size() != 2:
					errors.append("world.world_map.%s.%s must be [x, y]" % [group, id])
	var atlas: Variant = data.get("atlas_dungeon", null)
	if not (atlas is Dictionary):
		errors.append("world.atlas_dungeon must be an object")
	else:
		var themes: Variant = (atlas as Dictionary).get("themes", null)
		if not (themes is Array) or (themes as Array).is_empty():
			errors.append("world.atlas_dungeon.themes must be a non-empty array")
		else:
			for theme: Variant in themes:
				for key: String in ["floor", "wall", "monsters", "bosses"]:
					var pool: Variant = (theme as Dictionary).get(key, null) if theme is Dictionary else null
					if not (pool is Array) or (pool as Array).is_empty():
						errors.append("world.atlas_dungeon.themes[].%s must be a non-empty array" % key)
		for key: String in ["area_tiles", "boss_room_tiles", "rooms", "room_width_tiles", "room_height_tiles", "monsters_per_room"]:
			var pair: Variant = (atlas as Dictionary).get(key, null)
			if not (pair is Array) or (pair as Array).size() != 2 or not (pair as Array).all(func(n: Variant) -> bool:
					return _SafeMath.is_finite_number(n) and float(n) >= 1.0):
				errors.append("world.atlas_dungeon.%s must be two numbers >= 1" % key)
	var interaction: Variant = data.get("interaction", null)
	if not (interaction is Dictionary):
		errors.append("world.interaction must be an object")
	else:
		for key: String in ["npc_radius", "portal_radius", "object_radius", "core_radius", "npc_priority_margin"]:
			var n: Variant = (interaction as Dictionary).get(key, null)
			if not _SafeMath.is_finite_number(n) or float(n) <= 0.0:
				errors.append("world.interaction.%s must be > 0" % key)
	var zones: Variant = data.get("safe_zones", {})
	if not (zones is Dictionary):
		errors.append("world.safe_zones must be an object")
	else:
		for scene_id: String in zones:
			var zone: Variant = zones[scene_id]
			var radius: Variant = (zone as Dictionary).get("radius_tiles", null) if zone is Dictionary else null
			if not _SafeMath.is_finite_number(radius) or float(radius) <= 0.0:
				errors.append("world.safe_zones.%s.radius_tiles must be > 0" % scene_id)
	var pop: Variant = data.get("dungeon_population", null)
	if not (pop is Dictionary):
		errors.append("world.dungeon_population must be an object")
	else:
		for key: String in ["inner_green", "outer", "max_alive", "boss_min_separation_tiles"]:
			var n: Variant = (pop as Dictionary).get(key, null)
			if not _SafeMath.is_finite_number(n) or float(n) < 0.0:
				errors.append("world.dungeon_population.%s must be >= 0" % key)
		if not ((pop as Dictionary).get("bosses", null) is Array):
			errors.append("world.dungeon_population.bosses must be an array")
	return errors

func _validate_loot(data: Dictionary) -> Array[String]:
	var errors: Array[String] = []
	var expiry: Variant = data.get("ground_expiry_sec", null)
	if not _SafeMath.is_finite_number(expiry) or float(expiry) <= 0.0:
		errors.append("loot.ground_expiry_sec must be > 0.0")
	var stone: Variant = data.get("enhancement_stone_drop", null)
	if not (stone is Dictionary):
		errors.append("loot.enhancement_stone_drop must be an object")
	else:
		var st := stone as Dictionary
		var chance: Variant = st.get("chance", null)
		if not _SafeMath.is_finite_number(chance) or float(chance) <= 0.0 or float(chance) > 1.0:
			errors.append("loot.enhancement_stone_drop.chance must be in (0.0, 1.0]")
		var min_q: Variant = st.get("min_qty", null)
		var max_q: Variant = st.get("max_qty", null)
		if not _is_whole_int(min_q) or not _is_whole_int(max_q) or int(min_q) < 1 or int(min_q) > int(max_q):
			errors.append("loot.enhancement_stone_drop requires 1 <= min_qty <= max_qty")
	var magnifier: Variant = data.get("magnifier_drop_chance", 0.03)
	if not _SafeMath.is_finite_number(magnifier) or float(magnifier) < 0.0 or float(magnifier) > 1.0:
		errors.append("loot.magnifier_drop_chance must be in [0.0, 1.0]")
	var atlas: Variant = data.get("atlas_drop_chance", 0.02)
	if not _SafeMath.is_finite_number(atlas) or float(atlas) < 0.0 or float(atlas) > 1.0:
		errors.append("loot.atlas_drop_chance must be in [0.0, 1.0]")
	var auto_def: Variant = data.get("auto_battle_defaults", null)
	if not (auto_def is Dictionary):
		errors.append("loot.auto_battle_defaults must be an object")
	else:
		var hp_thresh: Variant = (auto_def as Dictionary).get("auto_potion_hp_threshold", null)
		if not _SafeMath.is_finite_number(hp_thresh) or float(hp_thresh) <= 0.0 or float(hp_thresh) > 1.0:
			errors.append("loot.auto_battle_defaults.auto_potion_hp_threshold must be in (0.0, 1.0]")
	return errors

func _default_domain(domain: String) -> Dictionary:
	match domain:
		"combat":
			return {
				"max_level": 150,
				"stat_points_per_level": 5,
				"caps": {
					"crit_rate": 1.0,
					"crit_resist": 1.0,
					"lifesteal": 1.0,
					"element_resist": 0.9,
					"hit_rate_min": 0.05,
					"hit_rate_max": 1.0,
				},
				"monster_growth": {
					"normal_base_hp": 38.0,
					"boss_base_hp": 680.0,
					"hp_linear_per_level": 0.15,
					"hp_exp_base": 1.03,
				},
				"shield": {
					"enabled": true,
					"max_layers": 3,
					"regen_unhit_sec": 10.0,
					"absorbed_hit_grants_invuln": true,
					"absorbed_hit_invuln_sec": 0.72,
					"absorbed_hit_knockback": false,
					"absorbed_hit_hurt_flash": false,
					"shockwave_radius_px": 120.0,
					"shockwave_push_px": 160.0,
					"shockwave_push_elite": true,
					"shockwave_push_boss": false,
					"dot_takes_layer": false,
				},
			}
		"jobs":
			return {
				"tier_levels": [10, 30, 60, 100],
				"jobs": {
					"novice": {"base_weapon_attack": 3, "base_weapon_hit": 50, "base_weapon_crit_rate": 0.05, "level_growth": {"max_hp": 6.0, "attack": 0.5, "defense": 0.3, "hit": 0.75, "evasion": 0.75}},
					"warrior": {"base_weapon_attack": 10, "base_weapon_hit": 80, "base_weapon_crit_rate": 0.10, "level_growth": {"max_hp": 12.0, "attack": 0.8, "defense": 0.7, "hit": 0.75, "evasion": 0.75}},
					"ninja": {"base_weapon_attack": 7, "base_weapon_hit": 100, "base_weapon_crit_rate": 0.20, "level_growth": {"max_hp": 7.0, "attack": 1.0, "defense": 0.4, "hit": 2.0, "evasion": 2.5}},
					"lancer": {"base_weapon_attack": 5, "base_weapon_hit": 80, "base_weapon_crit_rate": 0.25, "level_growth": {"max_hp": 10.0, "attack": 0.9, "defense": 0.6, "hit": 1.25, "evasion": 1.25}},
					"mechanist": {"base_weapon_attack": 6, "base_weapon_hit": 100, "base_weapon_crit_rate": 0.20, "level_growth": {"max_hp": 8.0, "attack": 1.1, "defense": 0.4, "hit": 2.0, "evasion": 1.5}},
					"druid": {"base_weapon_attack": 3, "base_weapon_hit": 130, "base_weapon_crit_rate": 0.30, "level_growth": {"max_hp": 10.0, "attack": 0.8, "defense": 0.6, "hit": 1.5, "evasion": 1.5}},
					"mage": {"base_weapon_attack": 3, "base_weapon_hit": 130, "base_weapon_crit_rate": 0.30, "level_growth": {"max_hp": 7.0, "attack": 1.3, "defense": 0.3, "hit": 2.0, "evasion": 1.5}},
				},
			}
		"equipment":
			var affixes: Array = []
			for i in range(21):
				affixes.append({"id": "affix_%02d" % (i + 1), "min": 1.0, "max": 10.0})
			return {
				"slots": {
					"weapon": {"class_restricted": true},
					"armor": {"class_restricted": false},
					"pants": {"class_restricted": false},
					"boots": {"class_restricted": false},
					"gloves": {"class_restricted": false},
					"earring": {"class_restricted": false},
					"ring": {"class_restricted": false},
				},
				"rarities": [
					{"id": "common", "drop_weight": 55.0, "stat_mult": 1.0, "affix_count": 1},
					{"id": "uncommon", "drop_weight": 25.0, "stat_mult": 1.2, "affix_count": 2},
					{"id": "rare", "drop_weight": 12.0, "stat_mult": 1.5, "affix_count": 3},
					{"id": "epic", "drop_weight": 5.0, "stat_mult": 1.9, "affix_count": 4},
					{"id": "unique", "drop_weight": 2.0, "stat_mult": 2.4, "affix_count": 5},
					{"id": "legendary", "drop_weight": 0.8, "stat_mult": 3.0, "affix_count": 6},
					{"id": "ancient", "drop_weight": 0.2, "stat_mult": 4.0, "affix_count": 6},
				],
				"potential_affixes": affixes,
				"reforge": {"lock_costs": [1, 2, 6, 18, 54, 162]},
				"enhancement": {"cost_double_step": 10, "max_per_item_level": 1.0, "base_stones": 1, "base_gold": 100},
			}
		"skills":
			var default_skills: Dictionary = {}
			var counts := {"warrior": 4, "ninja": 4, "lancer": 4, "mechanist": 4, "druid": 5, "mage": 5}
			for job_id: String in counts.keys():
				var count: int = counts[job_id]
				for idx in range(count):
					var tier := idx if count == 5 else idx + 1
					default_skills["%s_skill_%d" % [job_id, idx + 1]] = {
						"job_id": job_id,
						"cooldown_sec": 1.0,
						"damage_mult": 1.0,
						"unlock_tier": tier,
					}
			return {"skills": default_skills}
		"world":
			var regions: Array = []
			for i in range(6):
				regions.append({
					"id": "region_%d" % (i + 1),
					"wild_maps": ["map_%d_1" % (i + 1), "map_%d_2" % (i + 1), "map_%d_3" % (i + 1)],
					"wild_boss": {"id": "boss_%d" % (i + 1), "name": "Boss %d" % (i + 1)},
				})
			return {
				"regions": regions,
				"atlas_dungeon": {}, # no themes: an atlas cannot be opened, and none is spent
				"interaction": {"npc_radius": 64.0, "portal_radius": 72.0, "object_radius": 56.0,
					"core_radius": 92.0, "npc_priority_margin": 8.0},
				"safe_zones": {"dungeon": {"radius_tiles": 9}},
				"dungeon_population": {"inner_green": 28, "outer": 24, "max_alive": 52,
					"bosses": ["dungeon_king", "sky_king"], "boss_min_separation_tiles": 12},
			}
		"loot":
			return {
				"ground_expiry_sec": 30.0,
				"enhancement_stone_drop": {"chance": 0.15, "min_qty": 1, "max_qty": 3},
				"auto_battle_defaults": {"auto_potion_hp_threshold": 0.40},
			}
		_:
			return {}
