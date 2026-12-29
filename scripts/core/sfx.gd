extends Node

## Sound effects (SFX-001). Autoload "SfxPlayer"; scripts call the static functions through a preload, so
## files that load before the autoloads can use them too. Files are assets/audio/sfx/<event>_<n>.wav;
## loudness, variants and the shortest gap between two of the same sound are in data/config/sfx.json.

signal played(event: String)

const CONFIG_PATH := "res://data/config/sfx.json"
const FILE_FMT := "res://assets/audio/sfx/%s_%d.wav"
const BUS := &"SFX"
const NODE_NAME := "SfxPlayer"

var volume := 0.8
var config: Dictionary = {}

var _streams: Dictionary = {} # event -> Array[AudioStream]
var _clock := 0.0 # seconds of play, so a slow or recorded game keeps the same spacing
var _last_at: Dictionary = {} # event -> clock when it last played
var _last_pick: Dictionary = {}
var _flat: Array[AudioStreamPlayer] = [] # the player's own sounds
var _placed: Array[AudioStreamPlayer2D] = [] # sounds somewhere on the map
var _flat_next := 0
var _placed_next := 0
var _rng := RandomNumberGenerator.new() # its own, so sounds never shift the game's dice

static func instance() -> Node:
	var tree := Engine.get_main_loop() as SceneTree
	return tree.root.get_node_or_null(NODE_NAME) if tree != null else null

## A sound of the player itself: same loudness wherever the camera is.
static func play(event: String) -> void:
	var node := instance()
	if node != null:
		node.call("_play", event, null)

## A sound at a place on the map: quieter with distance, silent beyond `max_distance_px`.
static func play_at(event: String, pos: Vector2) -> void:
	var node := instance()
	if node != null:
		node.call("_play", event, pos)

## The sound of a hit by this attacker: `hit_by_job` in sfx.json, or the blade ("hit").
static func hit_event(attacker: Node, is_crit: bool) -> String:
	var node := instance()
	var by_job: Dictionary = (node.get("config") as Dictionary).get("hit_by_job", {}) if node != null else {}
	var job := str(attacker.get("job_id")) if is_instance_valid(attacker) else ""
	return str(by_job.get(job, "hit")) + ("_crit" if is_crit else "")

static func footstep(scene_id: String) -> void:
	var step := footstep_config()
	play("footstep_stone" if scene_id in (step.get("stone_scenes", []) as Array) else str(step.get("default", "footstep_grass")))

static func footstep_config() -> Dictionary:
	var node := instance()
	return (node.get("config") as Dictionary).get("footstep", {}) if node != null else {}

## 0 = off, 1 = full.
static func set_volume(value: float) -> void:
	var node := instance()
	if node != null:
		node.call("_apply_volume", value)

static func get_volume() -> float:
	var node := instance()
	return float(node.get("volume")) if node != null else 0.0

## The volume stored in an account's settings, or the default for a save without one.
static func saved_volume(settings: Variant) -> float:
	var node := instance()
	var fallback := float((node.get("config") as Dictionary).get("default_volume", 0.8)) if node != null else 0.8
	return clampf(float((settings as Dictionary).get("sfx_volume", fallback)), 0.0, 1.0) if settings is Dictionary else fallback

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(CONFIG_PATH))
	if parsed is Dictionary:
		config = parsed
	else:
		push_warning("[Sfx] cannot read %s, the game stays silent" % CONFIG_PATH)
	if AudioServer.get_bus_index(BUS) < 0:
		AudioServer.add_bus()
		AudioServer.set_bus_name(AudioServer.bus_count - 1, BUS)
	_apply_volume(float(config.get("default_volume", 0.8)))
	for event: String in config.get("events", {}):
		var list: Array[AudioStream] = []
		for i in range(int(config["events"][event].get("variants", 1))):
			var path := FILE_FMT % [event, i]
			if ResourceLoader.exists(path):
				list.append(load(path) as AudioStream)
			else:
				push_warning("[Sfx] missing %s" % path)
		_streams[event] = list
	for i in range(int(config.get("voices", 16))):
		var flat := AudioStreamPlayer.new()
		flat.bus = BUS
		add_child(flat)
		_flat.append(flat)
		var placed := AudioStreamPlayer2D.new()
		placed.bus = BUS
		placed.max_distance = float(config.get("max_distance_px", 700.0))
		placed.attenuation = float(config.get("attenuation", 1.0))
		add_child(placed)
		_placed.append(placed)

func _process(delta: float) -> void:
	_clock += delta

func _apply_volume(value: float) -> void:
	volume = clampf(value, 0.0, 1.0)
	var bus := AudioServer.get_bus_index(BUS)
	AudioServer.set_bus_mute(bus, volume <= 0.0)
	AudioServer.set_bus_volume_db(bus, linear_to_db(maxf(volume, 0.001)))

func _play(event: String, pos: Variant) -> void:
	var list: Array = _streams.get(event, [])
	if list.is_empty() or volume <= 0.0:
		return
	var spec: Dictionary = config["events"][event]
	if _clock - float(_last_at.get(event, -INF)) < float(spec.get("min_interval_sec", 0.0)):
		return
	_last_at[event] = _clock
	var pick := _rng.randi_range(0, list.size() - 1)
	if pick == int(_last_pick.get(event, -1)): # never the same recording twice in a row
		pick = (pick + 1) % list.size()
	_last_pick[event] = pick
	var voice: Node
	if pos is Vector2:
		voice = _placed[_placed_next]
		_placed_next = (_placed_next + 1) % _placed.size()
		(voice as AudioStreamPlayer2D).global_position = pos
	else:
		voice = _flat[_flat_next]
		_flat_next = (_flat_next + 1) % _flat.size()
	var jitter := float(spec.get("pitch_random", 0.0))
	voice.set("stream", list[pick])
	voice.set("volume_db", float(spec.get("volume_db", 0.0)))
	voice.set("pitch_scale", 1.0 + _rng.randf_range(-jitter, jitter))
	voice.call("play")
	played.emit(event)
