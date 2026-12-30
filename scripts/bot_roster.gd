extends RefCounted

const MAPS := ["dungeon", "sky_city"]
const ACTIVE_COUNT := 5
const MAX_LEVEL := 30
const ADVANCE_LEVEL := 10
# ID, name, destination job, starting level, gender.
const CANDIDATES := {
	"dungeon": [
		["dg_01", "小嵐", "swordsman", 1, "female"],
		["dg_02", "石棠", "swordsman", 2, "male"],
		["dg_03", "阿岑", "swordsman", 3, "male"],
		["dg_04", "若柚", "swordsman", 1, "female"],
		["dg_05", "子牧", "scout", 2, "male"],
		["dg_06", "禾羽", "scout", 1, "female"],
		["dg_07", "小硯", "scout", 3, "male"],
		["dg_08", "秋梨", "scout", 2, "female"],
		["dg_09", "青禾", "wind_mage", 2, "female"],
		["dg_10", "阿泉", "wind_mage", 3, "male"],
		["dg_11", "米露", "wind_mage", 1, "female"],
	],
	"sky_city": [
		["sky_01", "霧晴", "swordsman", 8, "female"],
		["sky_02", "江朔", "scout", 9, "male"],
		["sky_03", "藍雀", "wind_mage", 8, "female"],
		["sky_04", "晨柏", "swordsman", 9, "male"],
		["sky_05", "雲蕨", "scout", 9, "female"],
		["sky_06", "白鋒", "swordsman", 10, "male"],
		["sky_07", "映嵐", "swordsman", 11, "female"],
		["sky_08", "星槐", "scout", 10, "male"],
		["sky_09", "飛鷺", "scout", 11, "female"],
		["sky_10", "夕霖", "wind_mage", 10, "female"],
		["sky_11", "渡雲", "wind_mage", 11, "male"],
	],
}

var roster: Dictionary = {}
var active_by_scene: Dictionary = {}
var last_by_scene: Dictionary = {}
var _identities: Dictionary = {}

func _init(initialize_defaults: bool = true) -> void:
	for scene_id: String in MAPS:
		for entry: Array in CANDIDATES[scene_id]:
			_identities[entry[0]] = {"id": entry[0], "scene": scene_id, "name": entry[1],
				"target_job": entry[2], "initial_level": entry[3], "gender": entry[4]}
	if initialize_defaults:
		reset_defaults()

func reset_defaults() -> void:
	roster.clear()
	active_by_scene.clear()
	last_by_scene.clear()
	for bot_id: String in _identities:
		var identity: Dictionary = _identities[bot_id]
		var start_level: int = identity.initial_level
		roster[bot_id] = {"level": start_level, "exp": 0, "job_id": _job_for(identity, start_level)}
	for scene_id: String in MAPS:
		roll_scene_roster(scene_id)
		last_by_scene[scene_id] = []

func roll_scene_roster(scene_id: String) -> Array[String]:
	var candidates: Array[String] = []
	if not CANDIDATES.has(scene_id):
		return candidates
	var previous: Array = last_by_scene.get(scene_id, [])
	if previous.is_empty():
		previous = active_by_scene.get(scene_id, [])
	for entry: Array in CANDIDATES[scene_id]:
		if entry[0] not in previous:
			candidates.append(entry[0])
	candidates.shuffle()
	var selected: Array[String] = candidates.slice(0, ACTIVE_COUNT)
	last_by_scene[scene_id] = selected.duplicate()
	active_by_scene[scene_id] = selected
	return selected.duplicate()

func get_bot_record(bot_id: String) -> Dictionary:
	if not roster.has(bot_id):
		return {}
	var result: Dictionary = _identities[bot_id].duplicate()
	result.merge(roster[bot_id])
	return result

static func exp_to_next(level: int) -> int:
	return ExpCurve.to_next(level)

func apply_bot_exp(bot_id: String, amount: int) -> Dictionary:
	if amount <= 0 or not roster.has(bot_id):
		return {}
	var record: Dictionary = roster[bot_id]
	var old_level: int = record.level
	var old_job: String = record.job_id
	if old_level == MAX_LEVEL:
		return {}
	var level := old_level
	var exp: int = record.exp + amount
	while level < MAX_LEVEL and exp >= exp_to_next(level):
		exp -= exp_to_next(level)
		level += 1
	record.level = level
	record.exp = 0 if level == MAX_LEVEL else exp
	record.job_id = _job_for(_identities[bot_id], level)
	return {"leveled_up": old_level != level, "new_level": level, "exp": record.exp,
		"auto_advanced": old_job != record.job_id, "new_job": record.job_id}

func serialize() -> Dictionary:
	return {"roster": roster.duplicate(true), "active_by_scene": active_by_scene.duplicate(true),
		"last_by_scene": last_by_scene.duplicate(true)}

func deserialize(data: Dictionary) -> bool:
	if not data.get("roster") is Dictionary or not data.get("active_by_scene") is Dictionary \
			or not data.get("last_by_scene") is Dictionary:
		return false
	var incoming: Dictionary = data.roster
	var active: Dictionary = data.active_by_scene
	var last: Dictionary = data.last_by_scene
	if incoming.size() != _identities.size() or active.size() != MAPS.size() or last.size() != MAPS.size():
		return false
	var checked: Dictionary = {}
	for bot_id: String in _identities:
		var entry: Variant = incoming.get(bot_id)
		if not entry is Dictionary or not _is_whole_number(entry.get("level")) or not _is_whole_number(entry.get("exp")):
			return false
		var level := int(entry.level)
		var exp := int(entry.exp)
		var identity: Dictionary = _identities[bot_id]
		if level < int(identity.initial_level) or level > MAX_LEVEL or exp < 0 \
				or exp >= (1 if level == MAX_LEVEL else exp_to_next(level)) or entry.get("job_id") != _job_for(identity, level):
			return false
		checked[bot_id] = {"level": level, "exp": exp, "job_id": entry.job_id}
	for scene_id: String in MAPS:
		if not _valid_selection(active.get(scene_id), scene_id, false) or not _valid_selection(last.get(scene_id), scene_id, true):
			return false
		if not last[scene_id].is_empty() and last[scene_id] != active[scene_id]:
			return false
	roster = checked
	active_by_scene = active.duplicate(true)
	last_by_scene = last.duplicate(true)
	return true

func _valid_selection(selection: Variant, scene_id: String, allow_empty: bool) -> bool:
	if not selection is Array:
		return false
	if allow_empty and selection.is_empty():
		return true
	if selection.size() != ACTIVE_COUNT:
		return false
	var seen := {}
	for bot_id: Variant in selection:
		if not bot_id is String or not _identities.has(bot_id) or _identities[bot_id].scene != scene_id or seen.has(bot_id):
			return false
		seen[bot_id] = true
	return true

static func _is_whole_number(value: Variant) -> bool:
	return value is int or (value is float and is_finite(value) and value == floorf(value))

static func _job_for(identity: Dictionary, level: int) -> String:
	return identity.target_job if level >= ADVANCE_LEVEL else "novice"
