class_name IdGenerator
extends RefCounted

static var _seq: int = 0
static var _session_salt: int = 0

static func _ensure_salt() -> void:
	if _session_salt != 0:
		return
	var raw := (int(Time.get_unix_time_from_system()) ^ (OS.get_process_id() * 2654435761)) & 0x7fffffff
	_session_salt = raw if raw != 0 else 1

static func next_id(prefix: String) -> String:
	_ensure_salt()
	_seq += 1
	var tag := prefix.strip_edges()
	if tag.is_empty():
		tag = "id"
	return "%s_%x_%x_%x" % [tag, Time.get_ticks_usec(), _session_salt, _seq]

static func next_equipment_id() -> String:
	return next_id("eq")

static func next_drop_id() -> String:
	return next_id("drop")

static func next_dungeon_id() -> String:
	return next_id("dng")

static func next_character_id() -> String:
	return next_id("chr")

static func next_tx_id() -> String:
	return next_id("tx")
