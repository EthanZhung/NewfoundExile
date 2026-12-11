extends RefCounted
## Per-frame weapon-hand anchors for character sprites (see tools/gen_hand_anchors.gd).
##
## Data: res://assets/characters/hand_anchors.json (generated) merged with
## res://assets/characters/hand_anchor_overrides.json (hand-tuned, optional).
## Keys: jobs/<job>/<gender>/<anim>_<dir> -> [[x, y], ...] one entry per animation frame,
## in player-local pixels (the same space as the old hard-coded _get_hand_pose values).

const ANCHORS_PATH := "res://assets/characters/hand_anchors.json"
const OVERRIDES_PATH := "res://assets/characters/hand_anchor_overrides.json"
const DIRS8: Array[String] = ["s", "se", "e", "ne", "n", "nw", "w", "sw"]
const BACK_DIRS: Array[String] = ["n", "ne", "nw"]

## Sprite placement shared by every 110x99 character canvas (PixelArt.CHARACTER_JOBS).
const SPRITE_OFFSET := Vector2(0.0, -25.0)
const SPRITE_SCALE := 0.84
const CANVAS_CENTER := Vector2(55.0, 49.5)

static var _data: Dictionary = {}
static var _loaded := false

## Which screen side the weapon hand is on for a facing (keeps the old convention:
## screen-right for s/n/east-ish, screen-left for west-ish).
static func weapon_side(dir: String) -> int:
	return -1 if dir in ["w", "sw", "nw"] else 1

static func is_back_facing(dir: String) -> bool:
	return dir in BACK_DIRS

static func canvas_to_local(p: Vector2) -> Vector2:
	return SPRITE_OFFSET + (p - CANVAS_CENTER) * SPRITE_SCALE

static func reload() -> void:
	_loaded = false
	_data.clear()
	_ensure_loaded()

static func _read_json(path: String) -> Dictionary:
	if not FileAccess.file_exists(path):
		return {}
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
	return parsed if parsed is Dictionary else {}

static func _ensure_loaded() -> void:
	if _loaded:
		return
	_loaded = true
	var base := _read_json(ANCHORS_PATH)
	var jobs: Dictionary = base.get("jobs", {}).duplicate(true)
	var over: Dictionary = _read_json(OVERRIDES_PATH).get("jobs", {})
	for job: String in over.keys():
		if not (over[job] is Dictionary):
			continue
		if not jobs.has(job):
			jobs[job] = {}
		for gender: String in over[job].keys():
			if not (over[job][gender] is Dictionary):
				continue
			if not jobs[job].has(gender):
				jobs[job][gender] = {}
			for key: String in over[job][gender].keys():
				jobs[job][gender][key] = over[job][gender][key]
	_data = jobs

static func has_job(job_id: String) -> bool:
	_ensure_loaded()
	return _data.has(job_id)

static func get_jobs() -> Array:
	_ensure_loaded()
	return _data.keys()

static func _frames_for(job_id: String, gender: String, key: String) -> Array:
	_ensure_loaded()
	var per_job: Dictionary = _data.get(job_id, {})
	if per_job.is_empty():
		return []
	var g := gender if per_job.has(gender) else ("male" if per_job.has("male") else str(per_job.keys()[0]))
	var per_gender: Dictionary = per_job.get(g, {})
	var arr: Variant = per_gender.get(key, [])
	return arr if arr is Array else []

static func frame_count(job_id: String, gender: String, anim_name: String) -> int:
	return _frames_for(job_id, gender, anim_name).size()

## Returns the anchor for an animation frame, linearly blended towards the next frame by
## `progress` (0..1) so the weapon glides between frames instead of snapping. `loop`
## wraps the last frame back to the first. Returns null when no data exists.
static func get_anchor(job_id: String, gender: String, anim_name: String, frame: int, progress: float = 0.0, loop: bool = false) -> Variant:
	var arr := _frames_for(job_id, gender, anim_name)
	if arr.is_empty():
		return null
	var n := arr.size()
	var f0 := clampi(frame, 0, n - 1)
	var p0 := _vec(arr[f0])
	if n == 1 or progress <= 0.0:
		return p0
	var f1 := f0 + 1
	if f1 >= n:
		if not loop:
			return p0
		f1 = 0
	return p0.lerp(_vec(arr[f1]), clampf(progress, 0.0, 1.0))

## The resting fist for a facing (idle frame), used when the playing animation has no data.
static func get_rest_anchor(job_id: String, gender: String, dir: String) -> Variant:
	return get_anchor(job_id, gender, "idle_" + dir, 0)

static func _vec(v: Variant) -> Vector2:
	if v is Array and (v as Array).size() >= 2:
		return Vector2(float(v[0]), float(v[1]))
	if v is Vector2:
		return v
	return Vector2.ZERO
