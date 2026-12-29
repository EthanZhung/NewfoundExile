extends RefCounted

## One melee blow between the moment it starts and the moment it lands. Warrior skills, the player's
## basic attack and AI adventurers all settle their damage through this, so a blow lands exactly once
## or, when cancelled, not at all.

const TIME_EPS := 0.0001
const DEFAULT_HIT_SEC := 0.1
const DEFAULT_CONTACT_FRAME := 3
const DEFAULT_MALE_COMBO_CONTACT := {"e": [5, 4, 5], "w": [5, 4, 5], "n": [5, 7, 5], "s": [5, 7, 5]}
const DEFAULT_COMBO_FLOW := {"rest_hold_sec": 0.12, "rest_end_sec": 0.14, "chase_hold_px": 60.0, "chase_hold_sec": 0.4}

var hit_sec := 0.0
var t := 0.0
var _land := Callable()

static func start(p_hit_sec: float, land: Callable) -> RefCounted:
	var blow := new()
	blow.hit_sec = maxf(0.0, p_hit_sec)
	blow._land = land
	return blow

static func _basic_config() -> Dictionary:
	# Looked up in the tree, so scripts that load before the autoloads can still use this file.
	var tree := Engine.get_main_loop() as SceneTree
	var config: Node = tree.root.get_node_or_null("GameConfig") if tree != null else null
	var section: Variant = config.call("get_value", "combat", "basic_attack", {}) if config != null else {}
	return section as Dictionary if section is Dictionary else {}

## Seconds from the start of a basic melee attack to its contact frame. Never later than a fixed part
## of the attack interval, so fast weapons still show the contact before the next swing.
static func basic_hit_sec(job_id: String, interval: float) -> float:
	var cfg := _basic_config()
	var per_job: Dictionary = cfg.get("hit_sec", {})
	var sec := float(per_job.get(job_id, per_job.get("default", DEFAULT_HIT_SEC)))
	return clampf(sec, 0.0, maxf(0.0, interval) * float(cfg.get("max_interval_part", 0.5)))

static func basic_contact_frame() -> int:
	return int(_basic_config().get("contact_frame", DEFAULT_CONTACT_FRAME))

static func warrior_combo_finish_cd_sec() -> float:
	return maxf(0.0, float(_basic_config().get("warrior_combo_finish_cd_sec", 1.05)))

static func warrior_combo3_hit_sec(fallback_sec: float = 0.24) -> float:
	return maxf(0.05, float(_basic_config().get("warrior_combo3_hit_sec", fallback_sec)))

static func warrior_combo_damage_mult(stage_idx: int) -> float:
	var mults: Variant = _basic_config().get("warrior_combo_damage_mults", [1.0, 1.0, 1.6])
	if mults is Array and stage_idx >= 0 and stage_idx < (mults as Array).size():
		return maxf(0.1, float((mults as Array)[stage_idx]))
	return 1.6 if stage_idx == 2 else 1.0

## Frame of the male warrior's slash `stage_idx` (0..2) in direction `dir4` (e, w, n, s) that touches the enemy.
static func male_combo_contact_frame(stage_idx: int, dir4: String) -> int:
	var fallback: Array = DEFAULT_MALE_COMBO_CONTACT.get(dir4, DEFAULT_MALE_COMBO_CONTACT["s"])
	var per_dir: Variant = _basic_config().get("male_combo_contact_frames")
	var frames: Variant = (per_dir as Dictionary).get(dir4) if per_dir is Dictionary else null
	if not frames is Array or (frames as Array).size() != fallback.size():
		frames = fallback
	return int((frames as Array)[clampi(stage_idx, 0, fallback.size() - 1)])

## How the warrior's slashes join (see combat_config.json basic_attack.combo_flow).
static func combo_flow_value(key: String) -> float:
	var flow: Variant = _basic_config().get("combo_flow", {})
	return maxf(0.0, float((flow as Dictionary).get(key, DEFAULT_COMBO_FLOW[key]) if flow is Dictionary else DEFAULT_COMBO_FLOW[key]))

func is_pending() -> bool:
	return _land.is_valid()

func tick(delta: float) -> void:
	t += delta
	if reached(hit_sec):
		settle()

func reached(sec: float) -> bool:
	return t >= sec - TIME_EPS

## Lands the blow now. Cleared before the damage runs, so nothing can make it land twice.
func settle() -> void:
	if not is_pending():
		return
	var land := _land
	_land = Callable()
	land.call()

## Returns true when damage that had not landed yet was dropped.
func cancel() -> bool:
	var was_pending := is_pending()
	_land = Callable()
	return was_pending

## Body frame at `time` of a swing whose `contact` frame must start exactly at `hit` seconds and whose
## last frame ends at `end`. Frame 0 is the resting pose, so the wind-up starts on frame 1.
static func swing_frame(time: float, hit: float, end: float, contact: int, count: int) -> int:
	contact = clampi(contact, 0, count - 1)
	if time < hit - TIME_EPS:
		return mini(contact, 1 + int(time / hit * float(contact - 1)))
	var k := (time - hit) / maxf(0.01, end - hit)
	return mini(count - 1, contact + int(k * float(count - contact)))
