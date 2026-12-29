extends RefCounted

const BotRosterScript = preload("res://scripts/bot_roster.gd")
const Registry = preload("res://scripts/world_registry.gd")
const AccountSaveScript = preload("res://scripts/core/account_save.gd")
const Appraisal = preload("res://scripts/equipment/appraisal.gd")

static var save_path := "user://savegame.json"
static var account_path := "user://account_save_v3.json"
## BAG-001: copy of the last account file with the old 32-slot bag, made before it is converted.
const OLD_BAG_BACKUP_SUFFIX := ".bag32.bak"

static func has_save() -> bool:
	return FileAccess.file_exists(save_path) or FileAccess.file_exists(save_path + ".bak")

static func delete_save() -> void:
	for path in [save_path, save_path + ".bak", save_path + ".tmp"]:
		if FileAccess.file_exists(path):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(path))

static func _read(path: String) -> Dictionary:
	if not FileAccess.file_exists(path):
		return {}
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
	if not parsed is Dictionary:
		return {}
	var version: Variant = parsed.get("version")
	if (not version is int and not version is float) or (version != 1 and version != 2):
		return {}
	parsed["version"] = int(version)
	if version == 2:
		var bot_data: Variant = parsed.get("bots")
		if not bot_data is Dictionary or not BotRosterScript.new(false).deserialize(bot_data):
			return {}
	for key in ["level", "exp", "hp", "gold", "selected_slot", "core_shards_inserted"]:
		if typeof(parsed.get(key)) not in [TYPE_FLOAT, TYPE_INT]:
			return {}
	if str(parsed.get("job_id", "")) not in ["novice", "swordsman", "scout", "wind_mage", "warrior", "ninja", "lancer", "mechanist", "druid", "mage"]:
		return {}
	if not Registry.is_valid_scene(str(parsed.get("current_scene", ""))) or not (parsed.get("slots") is Array):
		return {}
	var tutorial: Variant = parsed.get("tutorial_completed", true)
	if not tutorial is bool:
		return {}
	parsed["tutorial_completed"] = tutorial
	var level := int(parsed["level"])
	if level < 1 or level > 150 or (str(parsed["job_id"]) != "novice" and level < 10):
		return {}
	var raw_slots: Array = parsed["slots"]
	AccountSaveScript.grow_old_slots(raw_slots)
	if raw_slots.size() != AccountSaveScript.INVENTORY_SIZE or not (parsed.get("core_is_active") is bool):
		return {}
	parsed["level"] = level
	parsed["selected_slot"] = clampi(int(parsed["selected_slot"]), 0, 7)
	parsed["exp"] = 0 if level >= 150 else maxi(0, int(parsed["exp"]))
	parsed["hp"] = maxi(1, int(parsed["hp"]))
	parsed["gold"] = maxi(0, int(parsed["gold"]))
	parsed["gender"] = "female" if str(parsed.get("gender", "male")) == "female" else "male"
	parsed["unspent_stat_points"] = maxi(0, int(parsed.get("unspent_stat_points", 0)))
	var alloc_out: Dictionary = {}
	var raw_alloc: Variant = parsed.get("allocated_stats", {})
	var alloc_dict: Dictionary = raw_alloc as Dictionary if raw_alloc is Dictionary else {}
	for stat_key: String in AccountSaveScript.ALLOCATED_STAT_KEYS:
		alloc_out[stat_key] = maxi(0, int(alloc_dict.get(stat_key, 0)))
	parsed["allocated_stats"] = alloc_out
	var retired_affixes := Appraisal.retired_ids()
	for i in range(1, raw_slots.size()):
		var slot: Variant = raw_slots[i]
		if not (slot is Dictionary):
			return {}
		var slot_dict: Dictionary = slot
		if slot_dict.is_empty():
			continue
		var sid: String = str(slot_dict.get("id", ""))
		if AccountSaveScript.LEGACY_ITEM_COMPENSATION_GOLD.has(sid):
			raw_slots[i] = {}
			continue
		if not ItemDB.ITEMS.has(sid) or typeof(slot_dict.get("count")) not in [TYPE_INT, TYPE_FLOAT]:
			return {}
		var info: Dictionary = ItemDB.ITEMS[sid]
		var cnt: int = int(slot_dict["count"])
		if bool(info.get("class_default", false)) or cnt < 1 or cnt > int(info.get("max_stack", 99)):
			return {}
		slot_dict["count"] = cnt
		Appraisal.replace_retired(slot_dict, retired_affixes)
	if not (parsed.get("opened_landmark_chests") is Dictionary) or not (parsed.get("pending_chest_loot") is Dictionary):
		return {}
	var opened_chests: Dictionary = parsed["opened_landmark_chests"]
	var pending_loot: Dictionary = parsed["pending_chest_loot"]
	for chest_key in pending_loot.keys():
		var loot: Variant = pending_loot[chest_key]
		if not (loot is Dictionary) or not opened_chests.has(chest_key):
			return {}
		var loot_dict: Dictionary = loot
		for item_id in loot_dict.keys():
			if AccountSaveScript.LEGACY_ITEM_COMPENSATION_GOLD.has(item_id):
				loot_dict.erase(item_id)
				continue
			if not ItemDB.ITEMS.has(item_id) or typeof(loot_dict[item_id]) not in [TYPE_INT, TYPE_FLOAT] or int(loot_dict[item_id]) <= 0:
				return {}
			loot_dict[item_id] = int(loot_dict[item_id])
		if loot_dict.is_empty():
			pending_loot.erase(chest_key)
	return parsed

static func save_game(player: Node, world: Node, bot_roster: RefCounted = null) -> bool:
	var serialized_slots: Array = []
	for s: Dictionary in player.slots:
		serialized_slots.append(s.duplicate(true))
	var data := {
		"version": 2 if bot_roster != null else 1,
		"job_id": str(player.job_id),
		"gender": str(player.gender),
		"level": int(player.level),
		"exp": int(player.exp),
		"hp": maxi(1, int(player.hp)),
		"gold": int(player.gold),
		"unspent_stat_points": maxi(0, int(player.unspent_stat_points)) if "unspent_stat_points" in player else 0,
		"allocated_stats": (player.allocated_stats as Dictionary).duplicate(true) if "allocated_stats" in player else {"attack": 0, "defense": 0, "max_hp": 0, "hit": 0, "evasion": 0},
		"selected_slot": int(player.selected_slot),
		"slots": serialized_slots,
		"current_scene": Registry.save_scene_id(str(world.current_scene)),
		"tutorial_completed": bool(world.tutorial_completed),
		"core_is_active": bool(world.core_is_active),
		"core_shards_inserted": int(world.core_shards_inserted),
		"opened_landmark_chests": world.opened_landmark_chests.duplicate(true),
		"pending_chest_loot": world.pending_chest_loot.duplicate(true),
	}
	if bot_roster != null:
		data["bots"] = bot_roster.serialize()
	var tmp := save_path + ".tmp"
	var file := FileAccess.open(tmp, FileAccess.WRITE)
	if file == null:
		return false
	file.store_string(JSON.stringify(data))
	file.flush()
	var error := file.get_error()
	file.close()
	if error != OK or _read(tmp).is_empty():
		return false

	var abs_save := ProjectSettings.globalize_path(save_path)
	var abs_bak := ProjectSettings.globalize_path(save_path + ".bak")
	var abs_tmp := ProjectSettings.globalize_path(tmp)

	if not _read(save_path).is_empty():
		if FileAccess.file_exists(save_path + ".bak"):
			DirAccess.remove_absolute(abs_bak)
		if DirAccess.copy_absolute(abs_save, abs_bak) != OK:
			return false
	if FileAccess.file_exists(save_path):
		DirAccess.remove_absolute(abs_save)
	return DirAccess.rename_absolute(abs_tmp, abs_save) == OK

static func load_game(player: Node, world: Node, bot_roster: RefCounted = null) -> bool:
	var data := _read(save_path)
	if data.is_empty():
		data = _read(save_path + ".bak")
	if data.is_empty():
		return false
	if bot_roster != null:
		if data["version"] == 2:
			if not bot_roster.deserialize(data["bots"]):
				return false
		else:
			bot_roster.reset_defaults()
	world.opened_landmark_chests = data["opened_landmark_chests"].duplicate(true)
	world.pending_chest_loot = data["pending_chest_loot"].duplicate(true)
	world.core_shards_inserted = clampi(int(data["core_shards_inserted"]), 0, world.CORE_SHARDS_REQUIRED)
	world.core_is_active = bool(data["core_is_active"])
	world.tutorial_completed = data["tutorial_completed"]
	if not world.load_scene(Registry.save_scene_id(str(data["current_scene"]))):
		return false
	player.restore_progress(data)
	return true

static func has_account_save() -> bool:
	return FileAccess.file_exists(account_path) or FileAccess.file_exists(account_path + ".bak")

static func delete_account_save() -> void:
	for path in [account_path, account_path + ".bak", account_path + ".tmp", account_path + OLD_BAG_BACKUP_SUFFIX]:
		if FileAccess.file_exists(path):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(path))

static func _parse_json_text(text: String) -> Variant:
	if text.is_empty():
		return null
	var json := JSON.new()
	if json.parse(text) != OK:
		return null
	return json.data

static func _parse_json_file(path: String) -> Variant:
	var file := FileAccess.open(path, FileAccess.READ)
	if file == null:
		return null
	var length := file.get_length()
	var text := file.get_buffer(length).get_string_from_utf8() if length > 0 else ""
	file.close()
	return _parse_json_text(text)

static func read_account_file(path: String) -> Dictionary:
	var parsed: Variant = _parse_json_file(path)
	if not (parsed is Dictionary):
		return {}
	var grown := AccountSaveScript.grow_old_inventories(parsed)
	if not AccountSaveScript.validate_account(parsed).is_empty():
		return {}
	if grown:
		_keep_old_bag_copy(path)
	return AccountSaveScript.normalize_account(parsed as Dictionary)

static func _keep_old_bag_copy(path: String) -> void:
	var from_bak := path.ends_with(".bak")
	var copy := path.trim_suffix(".bak") + OLD_BAG_BACKUP_SUFFIX
	if from_bak and FileAccess.file_exists(copy):
		return
	if DirAccess.copy_absolute(ProjectSettings.globalize_path(path), ProjectSettings.globalize_path(copy)) != OK:
		push_warning("[SaveManager] could not back up %s before growing the bag" % path)

static func save_account(account: Dictionary, target_path: String = "") -> bool:
	var path := account_path if target_path.is_empty() else target_path
	if not AccountSaveScript.validate_account(account).is_empty():
		return false
	var tmp := path + ".tmp"
	var file := FileAccess.open(tmp, FileAccess.WRITE_READ)
	if file == null:
		return false
	var payload := JSON.stringify(account)
	file.store_string(payload)
	file.flush()
	var error := file.get_error()
	file.seek(0)
	var readback := file.get_as_text()
	file.close()
	var abs_tmp := ProjectSettings.globalize_path(tmp)
	if error != OK or readback != payload:
		if FileAccess.file_exists(tmp):
			DirAccess.remove_absolute(abs_tmp)
		return false

	var abs_path := ProjectSettings.globalize_path(path)
	var abs_bak := ProjectSettings.globalize_path(path + ".bak")
	var current_valid := false
	if FileAccess.file_exists(path):
		var current_raw: Variant = _parse_json_file(path)
		AccountSaveScript.grow_old_inventories(current_raw)
		current_valid = current_raw is Dictionary and AccountSaveScript.validate_account(current_raw).is_empty()
	if current_valid:
		if FileAccess.file_exists(path + ".bak"):
			DirAccess.remove_absolute(abs_bak)
		if DirAccess.rename_absolute(abs_path, abs_bak) != OK:
			return false
	elif FileAccess.file_exists(path):
		DirAccess.remove_absolute(abs_path)
	return DirAccess.rename_absolute(abs_tmp, abs_path) == OK

static func load_account(target_path: String = "") -> Dictionary:
	var path := account_path if target_path.is_empty() else target_path
	var data := read_account_file(path)
	if data.is_empty():
		data = read_account_file(path + ".bak")
	return data

static func migrate_legacy_save_to_v3(legacy_path: String = "", target_account_path: String = "") -> Dictionary:
	var src_path := save_path if legacy_path.is_empty() else legacy_path
	var dst_path := account_path if target_account_path.is_empty() else target_account_path
	var existing := read_account_file(dst_path)
	if not existing.is_empty():
		return {"ok": true, "status": "already_v3", "account": existing}
	if not FileAccess.file_exists(src_path):
		return {"ok": false, "status": "invalid_legacy"}
	var raw: Variant = _parse_json_file(src_path)
	if not AccountSaveScript.is_valid_legacy_v1_v2(raw):
		return {"ok": false, "status": "invalid_legacy"}
	var migrated := AccountSaveScript.migrate_legacy_v1_v2(raw as Dictionary)
	if not save_account(migrated, dst_path):
		return {"ok": false, "status": "write_failed"}
	for old_file in [src_path, src_path + ".bak", src_path + ".tmp"]:
		if FileAccess.file_exists(old_file):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(old_file))
	return {
		"ok": true,
		"status": "migrated",
		"account": migrated,
	}
