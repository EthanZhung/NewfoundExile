class_name AccountSave
extends RefCounted

const _IdGen = preload("res://scripts/core/id_generator.gd")
const _Registry = preload("res://scripts/world_registry.gd")
const _ItemDB = preload("res://scripts/item_db.gd")
const _JobSystem = preload("res://scripts/core/job_system.gd")
const _EquipmentInstance = preload("res://scripts/equipment/equipment_instance.gd")
const _EquipmentGenerator = preload("res://scripts/equipment/equipment_generator.gd")
const _Appraisal = preload("res://scripts/equipment/appraisal.gd")

const _SkyLayout = preload("res://scripts/sky_layout.gd")

const ACCOUNT_VERSION := 3
const MAX_CHARACTER_SLOTS := 3
const MAX_LEVEL := 150
const INVENTORY_SIZE := 248 # player.TOTAL_SLOTS: 8 hotbar + 5 pages of 48 (BAG-001)
const OLD_INVENTORY_SIZE := 32 # 8 hotbar + 24, written before BAG-001
const MAX_PROCESSED_TX_IDS := 128

const VALID_JOBS := _JobSystem.VALID_JOBS
const EQUIPMENT_SLOTS := ["weapon", "armor", "pants", "boots", "gloves", "earring", "ring"]
const _INT_ITEM_KEYS := ["count", "level", "enhance_level", "affix_slots"]
const ALLOCATED_STAT_KEYS := ["attack", "defense", "max_hp", "hit", "evasion"]
const LEGACY_JOB_MAP := _JobSystem.LEGACY_JOB_MAP
const LEGACY_ITEM_COMPENSATION_GOLD := {
	"wood_pickaxe": 10,
	"copper_pickaxe": 30,
	"iron_pickaxe": 65,
	"torch": 3,
	"dirt": 1,
	"stone": 2,
	"wood_floor": 2,
	"wood_wall": 2,
	"workbench": 10,
	"copper_ore": 10,
	"iron_ore": 22,
}

static func create_empty_account() -> Dictionary:
	return {
		"account_version": ACCOUNT_VERSION,
		"active_slot": -1,
		"shared_stash": [],
		"sky_elite_regions": [],
		"settings": {
			"keybinds": {},
			"reduced_ancient_vfx": false,
		},
		"characters": [null, null, null],
		"processed_tx_ids": [],
		"migrated_from_legacy": false,
	}

static func _is_sky_arena(region: int) -> bool:
	return region >= _SkyLayout.FIRST_ARENA and region < _SkyLayout.FIRST_ARENA + _SkyLayout.QUADRANTS.size()

static func sky_elite_regions(account: Dictionary) -> Array[int]:
	var regions: Array[int] = []
	var saved: Variant = account.get("sky_elite_regions", [])
	if saved is Array:
		for value: Variant in saved:
			if not (value is int or value is float):
				continue
			var region := int(value)
			if region == value and _is_sky_arena(region) and not regions.has(region):
				regions.append(region)
	return regions

static func record_sky_elite(account: Dictionary, region: int) -> bool:
	if account.is_empty() or not _is_sky_arena(region):
		return false
	var regions := sky_elite_regions(account)
	if regions.has(region):
		return false
	regions.append(region)
	account["sky_elite_regions"] = regions
	return true

static func sky_city_2_unlocked(account: Dictionary) -> bool:
	return sky_elite_regions(account).size() == _SkyLayout.QUADRANTS.size()

static func _default_equipment(starter_weapon_id: String = "") -> Dictionary:
	var eq: Dictionary = {}
	for slot_key: String in EQUIPMENT_SLOTS:
		eq[slot_key] = null
	if not starter_weapon_id.is_empty():
		var created := _EquipmentGenerator.create_starter_weapon(starter_weapon_id)
		if not created.is_empty():
			eq["weapon"] = created
		else:
			eq["weapon"] = {
				"instance_id": _IdGen.next_equipment_id(),
				"id": starter_weapon_id,
				"slot": "weapon",
				"rarity": "common",
				"level": 1,
				"enhance_level": 0,
				"affix_slots": 1,
				"appraised": true,
				"locked": false,
				"base_stats": {},
				"affixes": [],
				"count": 1,
			}
	return eq

static func _default_inventory() -> Array:
	var inv: Array = []
	for _i in range(INVENTORY_SIZE):
		inv.append({})
	return inv

static func _default_auto_battle() -> Dictionary:
	return {
		"enabled": false,
		"auto_potion_enabled": false,
		"auto_potion_hp_threshold": 0.40,
		"auto_target_enabled": false,
		"auto_pickup_enabled": false,
		"rarity_filters": {
			"common": true,
			"uncommon": true,
			"rare": true,
			"epic": true,
			"unique": true,
			"legendary": true,
			"ancient": true,
		},
		"non_equipment_filters": {
			"gold": true,
			"potion": true,
			"enhancement_stone": true,
			"reforge_stone": true,
			"magnifier": true,
			"atlas": true,
		},
	}

static func create_character(slot_index: int, name_str: String, gender: String, starter_weapon_id: String = "") -> Dictionary:
	var clean_name := name_str.strip_edges()
	if clean_name.is_empty():
		clean_name = "Adventurer"
	return {
		"character_id": _IdGen.next_character_id(),
		"slot_index": clampi(slot_index, 0, MAX_CHARACTER_SLOTS - 1),
		"name": clean_name,
		"gender": "female" if gender == "female" else "male",
		"level": 1,
		"exp": 0,
		"hp": 100,
		"job_id": "novice",
		"job_tier": 0,
		"unlocked_skill_ids": [],
		"unspent_stat_points": 0,
		"allocated_stats": {
			"attack": 0,
			"defense": 0,
			"max_hp": 0,
			"hit": 0,
			"evasion": 0,
		},
		"equipment": _default_equipment(starter_weapon_id),
		"inventory": _default_inventory(),
		"gold": 0,
		"auto_battle": _default_auto_battle(),
		"tutorial_completed": false,
		"current_scene": _Registry.SCENE_TUTORIAL,
		"world_state": {
			"core_is_active": false,
			"core_shards_inserted": 0,
			"opened_landmark_chests": {},
			"pending_chest_loot": {},
		},
		"bots": {},
	}

static func _is_whole_int(v: Variant) -> bool:
	var t := typeof(v)
	if t == TYPE_INT:
		return true
	if t == TYPE_FLOAT:
		var f := float(v)
		return not is_nan(f) and not is_inf(f) and absf(f - roundf(f)) < 0.0001
	return false

static func _validate_item_entry(entry: Variant, context: String, errors: Array[String]) -> void:
	if not (entry is Dictionary):
		errors.append("%s must be a dictionary" % context)
		return
	var d := entry as Dictionary
	if d.is_empty():
		errors.append("%s must not be empty" % context)
		return
	var has_inst := d.has("instance_id")
	if has_inst:
		if not (d["instance_id"] is String) or str(d["instance_id"]).strip_edges().is_empty():
			errors.append("%s.instance_id must be a non-empty string" % context)
	else:
		if not (d.get("id", null) is String) or str(d.get("id", "")).strip_edges().is_empty():
			errors.append("%s.id must be a non-empty string" % context)
		if not _is_whole_int(d.get("count", null)) or int(d["count"]) < 1:
			errors.append("%s.count must be a positive integer" % context)

## BAG-001: grows bags saved with the old 32 slots to the current size, in place; every item keeps
## its slot. Other sizes are left for validate_account() to refuse. Returns whether anything grew.
static func grow_old_inventories(data: Variant) -> bool:
	if not (data is Dictionary) or not ((data as Dictionary).get("characters", null) is Array):
		return false
	var grown := false
	for ch: Variant in (data as Dictionary)["characters"]:
		if ch is Dictionary and grow_old_slots((ch as Dictionary).get("inventory", null)):
			grown = true
	return grown

static func grow_old_slots(slots: Variant) -> bool:
	if not (slots is Array) or (slots as Array).size() != OLD_INVENTORY_SIZE:
		return false
	for _i in range(INVENTORY_SIZE - OLD_INVENTORY_SIZE):
		(slots as Array).append({})
	return true

static func validate_account(data: Variant) -> Array[String]:
	var errors: Array[String] = []
	if not (data is Dictionary):
		errors.append("account root must be a dictionary")
		return errors
	var d := data as Dictionary

	var ver: Variant = d.get("account_version", null)
	if not _is_whole_int(ver) or int(ver) != ACCOUNT_VERSION:
		errors.append("account_version must be %d" % ACCOUNT_VERSION)

	var active_slot: Variant = d.get("active_slot", null)
	if not _is_whole_int(active_slot) or int(active_slot) < -1 or int(active_slot) >= MAX_CHARACTER_SLOTS:
		errors.append("active_slot must be an integer in -1..%d" % (MAX_CHARACTER_SLOTS - 1))

	var stash: Variant = d.get("shared_stash", null)
	if not (stash is Array):
		errors.append("shared_stash must be an array")
	else:
		var stash_arr := stash as Array
		for i in range(stash_arr.size()):
			_validate_item_entry(stash_arr[i], "shared_stash[%d]" % i, errors)

	var settings: Variant = d.get("settings", null)
	if not (settings is Dictionary):
		errors.append("settings must be a dictionary")
	else:
		var sd := settings as Dictionary
		if sd.has("keybinds") and not (sd["keybinds"] is Dictionary):
			errors.append("settings.keybinds must be a dictionary")
		if sd.has("reduced_ancient_vfx") and not (sd["reduced_ancient_vfx"] is bool):
			errors.append("settings.reduced_ancient_vfx must be a bool")
		var sfx_volume: Variant = sd.get("sfx_volume", 1.0)
		if not (sfx_volume is int or sfx_volume is float) or not (float(sfx_volume) >= 0.0 and float(sfx_volume) <= 1.0):
			errors.append("settings.sfx_volume must be a number in [0, 1]")

	var tx_ids: Variant = d.get("processed_tx_ids", null)
	if not (tx_ids is Array):
		errors.append("processed_tx_ids must be an array")
	else:
		var tx_arr := tx_ids as Array
		if tx_arr.size() > MAX_PROCESSED_TX_IDS:
			errors.append("processed_tx_ids exceeds max size %d" % MAX_PROCESSED_TX_IDS)
		for i in range(tx_arr.size()):
			if not (tx_arr[i] is String) or str(tx_arr[i]).is_empty():
				errors.append("processed_tx_ids[%d] must be a non-empty string" % i)

	if not (d.get("migrated_from_legacy", null) is bool):
		errors.append("migrated_from_legacy must be a bool")

	var chars: Variant = d.get("characters", null)
	if not (chars is Array) or (chars as Array).size() != MAX_CHARACTER_SLOTS:
		errors.append("characters must be an array of length %d" % MAX_CHARACTER_SLOTS)
		return errors

	var char_arr := chars as Array
	for i in range(MAX_CHARACTER_SLOTS):
		var entry: Variant = char_arr[i]
		if entry == null:
			continue
		if not (entry is Dictionary):
			errors.append("characters[%d] must be null or a dictionary" % i)
			continue
		_validate_character(entry as Dictionary, i, errors)

	return errors

static func _validate_character(ch: Dictionary, expected_slot: int, errors: Array[String]) -> void:
	var prefix := "characters[%d]" % expected_slot

	var cid: Variant = ch.get("character_id", null)
	if not (cid is String) or str(cid).strip_edges().is_empty():
		errors.append("%s.character_id must be a non-empty string" % prefix)

	var slot_idx: Variant = ch.get("slot_index", null)
	if not _is_whole_int(slot_idx) or int(slot_idx) != expected_slot:
		errors.append("%s.slot_index must equal %d" % [prefix, expected_slot])

	var cname: Variant = ch.get("name", null)
	if not (cname is String) or str(cname).strip_edges().is_empty():
		errors.append("%s.name must be a non-empty string" % prefix)

	var gender: Variant = ch.get("gender", null)
	if not (gender is String) or (str(gender) != "male" and str(gender) != "female"):
		errors.append("%s.gender must be 'male' or 'female'" % prefix)

	var level: Variant = ch.get("level", null)
	if not _is_whole_int(level) or int(level) < 1 or int(level) > MAX_LEVEL:
		errors.append("%s.level must be in 1..%d" % [prefix, MAX_LEVEL])

	var exp_val: Variant = ch.get("exp", null)
	if not _is_whole_int(exp_val) or int(exp_val) < 0:
		errors.append("%s.exp must be a non-negative integer" % prefix)

	var hp_val: Variant = ch.get("hp", null)
	if not _is_whole_int(hp_val) or int(hp_val) < 1:
		errors.append("%s.hp must be >= 1" % prefix)

	var job_id: Variant = ch.get("job_id", null)
	if not (job_id is String) or not (str(job_id) in VALID_JOBS):
		errors.append("%s.job_id is invalid" % prefix)

	var job_tier: Variant = ch.get("job_tier", null)
	if not _is_whole_int(job_tier) or int(job_tier) < 0 or int(job_tier) > _JobSystem.MAX_TIER:
		errors.append("%s.job_tier must be in 0..%d" % [prefix, _JobSystem.MAX_TIER])
	elif job_id is String and str(job_id) in VALID_JOBS:
		if str(job_id) == "novice" and int(job_tier) != 0:
			errors.append("%s.job_tier must be 0 for novice" % prefix)
		elif str(job_id) != "novice" and int(job_tier) < 1:
			errors.append("%s.job_tier must be >= 1 for advanced job" % prefix)

	var skills: Variant = ch.get("unlocked_skill_ids", null)
	if not (skills is Array):
		errors.append("%s.unlocked_skill_ids must be an array" % prefix)
	else:
		for sk in (skills as Array):
			if not (sk is String) or str(sk).is_empty():
				errors.append("%s.unlocked_skill_ids must contain non-empty strings" % prefix)
				break

	var sp: Variant = ch.get("unspent_stat_points", null)
	if not _is_whole_int(sp) or int(sp) < 0:
		errors.append("%s.unspent_stat_points must be a non-negative integer" % prefix)

	var stats: Variant = ch.get("allocated_stats", null)
	if not (stats is Dictionary):
		errors.append("%s.allocated_stats must be a dictionary" % prefix)
	else:
		var sd := stats as Dictionary
		for stat_key: String in ALLOCATED_STAT_KEYS:
			var sv: Variant = sd.get(stat_key, null)
			if not _is_whole_int(sv) or int(sv) < 0:
				errors.append("%s.allocated_stats.%s must be a non-negative integer" % [prefix, stat_key])

	var eq: Variant = ch.get("equipment", null)
	if not (eq is Dictionary):
		errors.append("%s.equipment must be a dictionary" % prefix)
	else:
		var eqd := eq as Dictionary
		for slot_key: String in EQUIPMENT_SLOTS:
			if not eqd.has(slot_key):
				errors.append("%s.equipment missing slot '%s'" % [prefix, slot_key])
			elif eqd[slot_key] != null and not (eqd[slot_key] is Dictionary):
				errors.append("%s.equipment.%s must be null or a dictionary" % [prefix, slot_key])

	var inv: Variant = ch.get("inventory", null)
	if not (inv is Array) or (inv as Array).size() != INVENTORY_SIZE:
		errors.append("%s.inventory must be an array of size %d" % [prefix, INVENTORY_SIZE])
	else:
		var inv_arr := inv as Array
		for idx in range(INVENTORY_SIZE):
			if not (inv_arr[idx] is Dictionary):
				errors.append("%s.inventory[%d] must be a dictionary" % [prefix, idx])

	var gold: Variant = ch.get("gold", null)
	if not _is_whole_int(gold) or int(gold) < 0:
		errors.append("%s.gold must be a non-negative integer" % prefix)

	if not (ch.get("tutorial_completed", null) is bool):
		errors.append("%s.tutorial_completed must be a bool" % prefix)

	var scene_id: Variant = ch.get("current_scene", null)
	if not (scene_id is String) or not _Registry.is_valid_scene(str(scene_id)):
		errors.append("%s.current_scene is invalid" % prefix)

	if not (ch.get("world_state", null) is Dictionary):
		errors.append("%s.world_state must be a dictionary" % prefix)
	if not (ch.get("auto_battle", null) is Dictionary):
		errors.append("%s.auto_battle must be a dictionary" % prefix)
	if not (ch.get("bots", null) is Dictionary):
		errors.append("%s.bots must be a dictionary" % prefix)

static func _normalize_item_entry(entry: Dictionary, retired_affixes: Dictionary, has_retired: bool = true) -> void:
	if entry.is_empty():
		return
	for key: String in _INT_ITEM_KEYS:
		var v: Variant = entry.get(key)
		if typeof(v) == TYPE_FLOAT:
			var f := float(v)
			if not is_nan(f) and not is_inf(f) and absf(f - roundf(f)) < 0.0001:
				entry[key] = int(f)
	var bs: Variant = entry.get("base_stats")
	if bs is Dictionary:
		var bsd := bs as Dictionary
		for stat_key: String in _EquipmentInstance.INT_STAT_KEYS:
			var sv: Variant = bsd.get(stat_key)
			if typeof(sv) == TYPE_FLOAT:
				var sf := float(sv)
				if not is_nan(sf) and not is_inf(sf) and absf(sf - roundf(sf)) < 0.0001:
					bsd[stat_key] = int(sf)
	if has_retired and entry.has("affixes"):
		_Appraisal.replace_retired(entry, retired_affixes)

static func normalize_account(data: Dictionary) -> Dictionary:
	data["account_version"] = int(data["account_version"])
	data["active_slot"] = int(data["active_slot"])
	data["sky_elite_regions"] = sky_elite_regions(data)
	var retired_affixes := _Appraisal.retired_ids()
	var has_retired := not retired_affixes.is_empty()
	var chars: Array = data["characters"]
	for i in range(chars.size()):
		if chars[i] == null:
			continue
		var ch: Dictionary = chars[i]
		ch["slot_index"] = int(ch["slot_index"])
		ch["level"] = int(ch["level"])
		ch["exp"] = int(ch["exp"])
		ch["hp"] = int(ch["hp"])
		ch["job_tier"] = int(ch["job_tier"])
		ch["unspent_stat_points"] = int(ch["unspent_stat_points"])
		ch["gold"] = int(ch["gold"])
		var stats: Dictionary = ch["allocated_stats"]
		for stat_key: String in ALLOCATED_STAT_KEYS:
			stats[stat_key] = int(stats[stat_key])
		var ws: Dictionary = ch["world_state"]
		if ws.has("core_shards_inserted") and _is_whole_int(ws["core_shards_inserted"]):
			ws["core_shards_inserted"] = int(ws["core_shards_inserted"])
		var pending: Variant = ws.get("pending_chest_loot", null)
		if pending is Dictionary:
			for chest_key in (pending as Dictionary).keys():
				var loot: Variant = (pending as Dictionary)[chest_key]
				if loot is Dictionary:
					for item_id in (loot as Dictionary).keys():
						if _is_whole_int((loot as Dictionary)[item_id]):
							(loot as Dictionary)[item_id] = int((loot as Dictionary)[item_id])
		var eq: Variant = ch.get("equipment", null)
		if eq is Dictionary:
			for slot_key: String in EQUIPMENT_SLOTS:
				var eq_entry: Variant = (eq as Dictionary).get(slot_key, null)
				if eq_entry is Dictionary and not (eq_entry as Dictionary).is_empty():
					_normalize_item_entry(eq_entry as Dictionary, retired_affixes, has_retired)
		var inv: Array = ch["inventory"]
		for idx in range(inv.size()):
			var slot_d: Dictionary = inv[idx]
			if not slot_d.is_empty():
				_normalize_item_entry(slot_d, retired_affixes, has_retired)
	var stash: Array = data["shared_stash"]
	for s in stash:
		if s is Dictionary and not (s as Dictionary).is_empty():
			_normalize_item_entry(s as Dictionary, retired_affixes, has_retired)
	return data

static func is_valid_legacy_v1_v2(legacy: Variant) -> bool:
	if not (legacy is Dictionary):
		return false
	var d := legacy as Dictionary
	var ver: Variant = d.get("version", null)
	if not _is_whole_int(ver) or (int(ver) != 1 and int(ver) != 2):
		return false
	var job_id: Variant = d.get("job_id", null)
	var jid := str(job_id)
	if not (job_id is String) or (not LEGACY_JOB_MAP.has(jid) and not (jid in VALID_JOBS)):
		return false
	var level: Variant = d.get("level", null)
	if not _is_whole_int(level) or int(level) < 1 or int(level) > MAX_LEVEL:
		return false
	for key: String in ["exp", "hp", "gold"]:
		var val: Variant = d.get(key, null)
		if not _is_whole_int(val):
			return false
	if int(d["exp"]) < 0 or int(d["hp"]) < 1 or int(d["gold"]) < 0:
		return false
	var scene_id: Variant = d.get("current_scene", null)
	if not (scene_id is String) or not _Registry.is_valid_scene(str(scene_id)):
		return false
	if d.has("tutorial_completed") and not (d["tutorial_completed"] is bool):
		return false
	var slots: Variant = d.get("slots", null)
	if not (slots is Array) or (slots as Array).size() not in [OLD_INVENTORY_SIZE, INVENTORY_SIZE]:
		return false
	var slot_arr := slots as Array
	for i in range(1, slot_arr.size()):
		var entry: Variant = slot_arr[i]
		if not (entry is Dictionary):
			return false
		var ed := entry as Dictionary
		if ed.is_empty():
			continue
		var sid: String = str(ed.get("id", ""))
		if sid.is_empty():
			return false
		if not LEGACY_ITEM_COMPENSATION_GOLD.has(sid) and not _ItemDB.ITEMS.has(sid):
			return false
		var cnt: Variant = ed.get("count", null)
		if not _is_whole_int(cnt) or int(cnt) < 1:
			return false
	if int(ver) == 2 and d.has("bots") and not (d["bots"] is Dictionary):
		return false
	if d.has("opened_landmark_chests") and not (d["opened_landmark_chests"] is Dictionary):
		return false
	if d.has("pending_chest_loot") and not (d["pending_chest_loot"] is Dictionary):
		return false
	return true

static func migrate_legacy_v1_v2(legacy: Dictionary) -> Dictionary:
	var account := create_empty_account()
	var gender := "female" if str(legacy.get("gender", "male")) == "female" else "male"
	var ch := create_character(0, str(legacy.get("name", "Adventurer")), gender)

	var legacy_job := str(legacy.get("job_id", "novice"))
	var mapped_job: String = _JobSystem.normalize_job_id(legacy_job)
	ch["job_id"] = mapped_job
	ch["job_tier"] = 1 if mapped_job != "novice" else 0
	ch["unlocked_skill_ids"] = _JobSystem.expected_unlocked_skills(mapped_job, int(ch["job_tier"]))
	ch["level"] = clampi(int(legacy.get("level", 1)), 1, MAX_LEVEL)
	ch["exp"] = maxi(0, int(legacy.get("exp", 0)))
	ch["hp"] = maxi(1, int(legacy.get("hp", 100)))
	ch["unspent_stat_points"] = maxi(0, int(legacy.get("unspent_stat_points", 0)))
	var legacy_alloc: Variant = legacy.get("allocated_stats", null)
	if legacy_alloc is Dictionary:
		for skey: String in ALLOCATED_STAT_KEYS:
			ch["allocated_stats"][skey] = maxi(0, int((legacy_alloc as Dictionary).get(skey, 0)))
	ch["tutorial_completed"] = bool(legacy.get("tutorial_completed", true))

	var scene_id := str(legacy.get("current_scene", _Registry.SCENE_TUTORIAL))
	ch["current_scene"] = scene_id if _Registry.is_valid_scene(scene_id) else _Registry.SCENE_TUTORIAL

	var compensation_gold := 0
	var migrated_inv := _default_inventory()
	var raw_slots: Variant = legacy.get("slots", [])
	if raw_slots is Array:
		var slot_arr := raw_slots as Array
		var limit := mini(slot_arr.size(), INVENTORY_SIZE)
		for i in range(1, limit):
			var entry: Variant = slot_arr[i]
			if not (entry is Dictionary):
				continue
			var ed := entry as Dictionary
			if ed.is_empty():
				continue
			var sid := str(ed.get("id", ""))
			var cnt := maxi(1, int(ed.get("count", 1)))
			if LEGACY_ITEM_COMPENSATION_GOLD.has(sid):
				compensation_gold += cnt * int(LEGACY_ITEM_COMPENSATION_GOLD[sid])
				continue
			if not _ItemDB.ITEMS.has(sid):
				continue
			var item_meta: Dictionary = _ItemDB.ITEMS[sid]
			if bool(item_meta.get("class_default", false)):
				continue
			var max_stack := int(item_meta.get("max_stack", 99))
			var category := str(item_meta.get("category", ""))
			if max_stack == 1 or category == "weapon" or category == "equipment":
				var inst := {
					"instance_id": _IdGen.next_equipment_id(),
					"id": sid,
					"count": 1,
					"category": category,
				}
				if item_meta.has("slot"):
					inst["slot"] = str(item_meta["slot"])
				migrated_inv[i] = inst
			else:
				migrated_inv[i] = {
					"id": sid,
					"count": mini(cnt, max_stack),
				}

	ch["inventory"] = migrated_inv
	ch["gold"] = maxi(0, int(legacy.get("gold", 0))) + compensation_gold

	var opened_chests: Dictionary = {}
	if legacy.get("opened_landmark_chests") is Dictionary:
		opened_chests = (legacy["opened_landmark_chests"] as Dictionary).duplicate(true)
	var cleaned_pending: Dictionary = {}
	if legacy.get("pending_chest_loot") is Dictionary:
		var raw_pending := legacy["pending_chest_loot"] as Dictionary
		for chest_key in raw_pending.keys():
			var loot: Variant = raw_pending[chest_key]
			if not (loot is Dictionary):
				continue
			var loot_out: Dictionary = {}
			for item_id in (loot as Dictionary).keys():
				var iid := str(item_id)
				if LEGACY_ITEM_COMPENSATION_GOLD.has(iid) or not _ItemDB.ITEMS.has(iid):
					continue
				var qty := int((loot as Dictionary)[item_id])
				if qty > 0:
					loot_out[iid] = qty
			if not loot_out.is_empty():
				cleaned_pending[chest_key] = loot_out

	ch["world_state"] = {
		"core_is_active": bool(legacy.get("core_is_active", false)),
		"core_shards_inserted": maxi(0, int(legacy.get("core_shards_inserted", 0))),
		"opened_landmark_chests": opened_chests,
		"pending_chest_loot": cleaned_pending,
	}

	if legacy.get("bots") is Dictionary:
		ch["bots"] = (legacy["bots"] as Dictionary).duplicate(true)

	account["characters"][0] = ch
	account["active_slot"] = 0
	account["migrated_from_legacy"] = true
	return account

static func _has_processed_tx(account: Dictionary, tx_id: String) -> bool:
	var tx_list: Variant = account.get("processed_tx_ids", [])
	return tx_list is Array and (tx_list as Array).has(tx_id)

static func _record_tx_id(account: Dictionary, tx_id: String) -> void:
	if not (account.get("processed_tx_ids", null) is Array):
		account["processed_tx_ids"] = []
	var tx_list: Array = account["processed_tx_ids"]
	tx_list.append(tx_id)
	while tx_list.size() > MAX_PROCESSED_TX_IDS:
		tx_list.pop_front()

static func deposit_to_stash(account: Dictionary, slot_index: int, inv_index: int, tx_id: String) -> Dictionary:
	if tx_id.strip_edges().is_empty():
		return {"ok": false, "reason": "invalid_tx_id"}
	if _has_processed_tx(account, tx_id):
		return {"ok": true, "already_applied": true}
	var chars: Variant = account.get("characters", null)
	if not (chars is Array) or slot_index < 0 or slot_index >= (chars as Array).size():
		return {"ok": false, "reason": "invalid_slot_index"}
	var ch: Variant = (chars as Array)[slot_index]
	if not (ch is Dictionary):
		return {"ok": false, "reason": "empty_character_slot"}
	var inv: Variant = (ch as Dictionary).get("inventory", null)
	if not (inv is Array) or inv_index < 0 or inv_index >= (inv as Array).size():
		return {"ok": false, "reason": "invalid_inventory_index"}
	var inv_arr := inv as Array
	var item: Variant = inv_arr[inv_index]
	if not (item is Dictionary) or (item as Dictionary).is_empty():
		return {"ok": false, "reason": "empty_inventory_slot"}
	if not (account.get("shared_stash", null) is Array):
		account["shared_stash"] = []
	(account["shared_stash"] as Array).append((item as Dictionary).duplicate(true))
	inv_arr[inv_index] = {}
	_record_tx_id(account, tx_id)
	return {"ok": true, "already_applied": false}

static func withdraw_from_stash(account: Dictionary, slot_index: int, stash_index: int, tx_id: String) -> Dictionary:
	if tx_id.strip_edges().is_empty():
		return {"ok": false, "reason": "invalid_tx_id"}
	if _has_processed_tx(account, tx_id):
		return {"ok": true, "already_applied": true}
	var chars: Variant = account.get("characters", null)
	if not (chars is Array) or slot_index < 0 or slot_index >= (chars as Array).size():
		return {"ok": false, "reason": "invalid_slot_index"}
	var ch: Variant = (chars as Array)[slot_index]
	if not (ch is Dictionary):
		return {"ok": false, "reason": "empty_character_slot"}
	var stash: Variant = account.get("shared_stash", null)
	if not (stash is Array) or stash_index < 0 or stash_index >= (stash as Array).size():
		return {"ok": false, "reason": "invalid_stash_index"}
	var stash_arr := stash as Array
	var item: Variant = stash_arr[stash_index]
	if not (item is Dictionary) or (item as Dictionary).is_empty():
		return {"ok": false, "reason": "empty_stash_entry"}
	var inv: Variant = (ch as Dictionary).get("inventory", null)
	if not (inv is Array) or (inv as Array).size() != INVENTORY_SIZE:
		return {"ok": false, "reason": "invalid_inventory"}
	var inv_arr := inv as Array
	var target_idx := -1
	for i in range(1, INVENTORY_SIZE):
		if inv_arr[i] is Dictionary and (inv_arr[i] as Dictionary).is_empty():
			target_idx = i
			break
	if target_idx == -1:
		return {"ok": false, "reason": "inventory_full"}
	inv_arr[target_idx] = (item as Dictionary).duplicate(true)
	stash_arr.remove_at(stash_index)
	_record_tx_id(account, tx_id)
	return {"ok": true, "already_applied": false, "inventory_index": target_idx}
