class_name SkillInputBuffer
extends RefCounted

## Single-slot 0.12 s input buffer for skill and basic-attack presses (DEC-422).
## Keeps only the most recent press along with its aim point and direction at press time;
## consumed at most once on the first cancel/unlock tick, and cleared on expiry or interrupt.

const DEFAULT_WINDOW_SEC := 0.12

var _entry: Dictionary = {}

func push_skill(slot: String, aim_world: Vector2, dir: Vector2, window_sec: float = DEFAULT_WINDOW_SEC) -> void:
	_entry = {
		"kind": "skill",
		"slot": slot.strip_edges().to_lower(),
		"aim_world": aim_world,
		"dir": dir,
		"ttl": maxf(0.01, window_sec),
	}

func push_basic(aim_world: Vector2, dir: Vector2, window_sec: float = DEFAULT_WINDOW_SEC) -> void:
	_entry = {
		"kind": "basic",
		"slot": "",
		"aim_world": aim_world,
		"dir": dir,
		"ttl": maxf(0.01, window_sec),
	}

func has_entry() -> bool:
	return not _entry.is_empty() and float(_entry.get("ttl", 0.0)) > 0.0

func peek() -> Dictionary:
	return _entry if has_entry() else {}

func consume() -> Dictionary:
	if not has_entry():
		_entry = {}
		return {}
	var out: Dictionary = _entry
	_entry = {}
	return out

func tick(delta: float) -> void:
	if _entry.is_empty() or delta <= 0.0 or not is_finite(delta):
		return
	var left := float(_entry.get("ttl", 0.0)) - delta
	if left <= 0.0:
		_entry = {}
	else:
		_entry["ttl"] = left

func clear() -> void:
	_entry = {}
