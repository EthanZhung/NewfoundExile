class_name WarriorV2Vfx
extends Node2D

## WAR-V2-ART (DEC-425): the effect pictures of one cast of a new warrior skill. Visual only: it never
## deals damage. WarriorV2Kit spawns one node per cast; what shows when, where and how large comes from
## data/config/skill_vfx_warrior_v2_clips.json (times in ms from the key press, the release or a hit).
##
## The pictures exist for e / s / n (west mirrors east). Things that fly or run along the aim are turned
## to the true aim angle; things drawn around the sword keep the size and direction of the body picture.

const CLIPS_PATH := "res://data/config/skill_vfx_warrior_v2_clips.json"
## Pictures drawn again for the female warrior; an id in here replaces the shared pictures of that id.
const FEMALE_CLIPS_PATH := "res://data/config/skill_vfx_warrior_v2_female_clips.json"
const ART_PATH := "res://data/config/warrior_v2_art.json"
const SHEET_FMT := "res://assets/vfx/skills/%s.webp"
const PX := 0.5 # the pictures have 2 px per world px
const DIR_VEC := {"e": Vector2.RIGHT, "w": Vector2.LEFT, "n": Vector2.UP, "s": Vector2.DOWN}

static var _defs: Dictionary = {} # gender -> "skill|ref|colour" -> Array of effects
static var _sheets: Dictionary = {}
static var _tuning: Dictionary = {}

var clock_ms := 0.0
var dir := Vector2.RIGHT
var dir4 := "e"
## Direction whose thunderbolt pictures fit the place the bolt strikes.
var bolt_dir4 := "e"
var feet := Vector2.ZERO # feet at the start of the cast
var spot := Vector2.ZERO # place aimed at (E), centre of the thunderbolt (R), feet of the enemy (hits)
var body_scale := 1.0
var tint := Color.WHITE
var strength := 1.0
## Length of the dash the W pictures are laid along.
var path_px := 210.0
## Q2: how long the dragon flies, and how much wider it is once empowered.
var flight_ms := 400.0
var dragon_size := 1.0
## R: colour of the current charge ("" = not charged yet).
var charge_color := ""
var show_body_sized := true
var screen_flash := false
var _follow: WeakRef = null
var _feet_offset := Vector2.ZERO
var _feet_before := Vector2.ZERO
var _effects: Array = []
var _end_ms := 0.0
var _layers: Dictionary = {}

# ---------------------------------------------------------------------------------------------
# Data
# ---------------------------------------------------------------------------------------------

static func tuning() -> Dictionary:
	if _tuning.is_empty():
		var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(ART_PATH))
		_tuning = parsed if parsed is Dictionary else {"body": {}}
	return _tuning

static func _read_effects(path: String) -> Array:
	if not FileAccess.file_exists(path):
		return []
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
	if not parsed is Dictionary:
		push_warning("[WarriorV2Vfx] cannot read %s" % path)
		return []
	return (parsed as Dictionary).get("effects", [])

static func _ensure_loaded() -> void:
	if not _defs.is_empty():
		return
	var shared := _read_effects(CLIPS_PATH)
	var redrawn := _read_effects(FEMALE_CLIPS_PATH)
	var ids := {}
	for e: Dictionary in redrawn:
		ids[e["id"]] = true
	_defs = {"male": _grouped(shared), "female": _grouped(shared.filter(func(e: Dictionary) -> bool: return not ids.has(e["id"])) + redrawn)}

static func _grouped(effects: Array) -> Dictionary:
	var out := {}
	for e: Dictionary in effects:
		var ref := "press" if str(e["ref"]) == "sword_land" else str(e["ref"])
		(out.get_or_add("%s|%s|%s" % [e["skill"], ref, e.get("color", "")], []) as Array).append(e)
	return out

static func effects_for(skill: String, ref: String, color: String = "", gender: String = "male") -> Array:
	_ensure_loaded()
	return (_defs["female" if gender == "female" else "male"] as Dictionary).get("%s|%s|%s" % [skill, ref, color], [])

static func sheet(sheet_name: String) -> Texture2D:
	if not _sheets.has(sheet_name):
		var path := SHEET_FMT % sheet_name
		_sheets[sheet_name] = load(path) as Texture2D if ResourceLoader.exists(path) else null
	return _sheets[sheet_name]

static func is_available() -> bool:
	return not effects_for("q1", "press").is_empty() and sheet("warrior_v2/q1") != null

## Loads every sheet up front, so the first cast does not hitch.
static func preload_sheets(gender: String) -> void:
	_ensure_loaded()
	for list: Array in (_defs["female" if gender == "female" else "male"] as Dictionary).values():
		for e: Dictionary in list:
			sheet(str(e["sheet"]))

# ---------------------------------------------------------------------------------------------
# Set-up
# ---------------------------------------------------------------------------------------------

## `parts` = effects_for() lists to play. Set the public values before adding the node to the tree.
func setup(parts: Array, p_dir: Vector2, p_dir4: String, start_ms: float = 0.0) -> void:
	_effects = parts
	dir = p_dir
	dir4 = p_dir4
	bolt_dir4 = p_dir4
	clock_ms = start_ms
	for e: Dictionary in parts:
		_end_ms = INF if e["end_ms"] == null else maxf(_end_ms, float(e["end_ms"]))
		if e.has("sword_land_ms"):
			_end_ms = maxf(_end_ms, float((e["sword_land_ms"] as Array).back()) + float(e["end_ms"]))

## Keeps the "foot" pictures on `target`; `offset` = its feet from its position.
func follow(target: Node2D, offset: Vector2) -> void:
	_follow = weakref(target)
	_feet_offset = offset
	feet = target.global_position + offset
	_feet_before = feet

## The cast is over: its last pictures stay where they are instead of moving on with the body.
func pin() -> void:
	feet = _feet_now()
	_follow = null

func _ready() -> void:
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	process_physics_priority = 10 # after the player
	global_position = Vector2.ZERO
	var z: Dictionary = tuning().get("layer_z", {})
	for layer: String in ["ground", "back", "front"]:
		var n := Node2D.new()
		n.z_as_relative = false
		n.z_index = int(z.get(layer, {"ground": 1, "back": 3, "front": 6}[layer]))
		n.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
		var unshaded := CanvasItemMaterial.new()
		unshaded.light_mode = CanvasItemMaterial.LIGHT_MODE_UNSHADED
		n.material = unshaded
		n.draw.connect(_draw_layer.bind(n, layer))
		add_child(n)
		_layers[layer] = n

func _process(delta: float) -> void:
	clock_ms += delta * 1000.0
	if clock_ms >= _end_ms:
		queue_free()
		return
	for n: Node2D in _layers.values():
		n.queue_redraw()

func _feet_now() -> Vector2:
	if _follow == null or not is_inside_tree() or not get_tree().physics_interpolation:
		return feet
	return _feet_before.lerp(feet, Engine.get_physics_interpolation_fraction())

## The followed body moves on the physics tick and is drawn between two ticks; so are its pictures.
func _physics_process(_delta: float) -> void:
	_feet_before = feet
	var target: Variant = _follow.get_ref() if _follow != null else null
	if target is Node2D:
		feet = (target as Node2D).global_position + _feet_offset

# ---------------------------------------------------------------------------------------------
# Drawing
# ---------------------------------------------------------------------------------------------

## Value of [[ms, v, ...], ...] at `t`, linear between the keys; two keys on one ms are a jump.
static func key_at(keys: Array, t: float, part: int = 1) -> float:
	var shown := float(keys[0][part])
	for i in range(keys.size()):
		if t < float(keys[i][0]):
			if i == 0:
				return shown
			var a: Array = keys[i - 1]
			var k := (t - float(a[0])) / maxf(0.001, float(keys[i][0]) - float(a[0]))
			return lerpf(float(a[part]), float(keys[i][part]), k)
		shown = float(keys[i][part])
	return shown

static func picture_at(e: Dictionary, t: float) -> int:
	var count := (e["pictures"] as Array).size()
	if e.has("frame_at"):
		var shown := 0
		for i in range(count):
			if t >= float(e["frame_at"][i]):
				shown = i
		return shown
	if count == 1:
		return 0
	var from := float(e["start_ms"])
	if str(e.get("sync", "")) == "r_hold":
		from = float(tuning().get("r_hold_from_sec", 0.16)) * 1000.0
	var i := int(maxf(0.0, t - from) / float(e["frame_ms"])) + int(e.get("first_index", 0))
	return i % count if bool(e.get("loop", false)) else mini(i, count - 1)

func _draw_layer(on: Node2D, layer: String) -> void:
	var here := _feet_now()
	for e: Dictionary in _effects:
		if e.has("sword_land_ms"):
			for land: Variant in e["sword_land_ms"]:
				_draw_effect(on, layer, e, clock_ms - float(land), here)
		else:
			_draw_effect(on, layer, e, clock_ms, here)
	if layer == "front" and screen_flash:
		_draw_screen_flash(on, here)

func _draw_effect(on: Node2D, layer: String, e: Dictionary, t: float, here: Vector2) -> void:
	var id := str(e["id"])
	var start := float(e["start_ms"])
	var stop := INF if e["end_ms"] == null else float(e["end_ms"])
	if id == "q2_dragon_loop":
		stop = 140.0 + flight_ms
	elif id == "q2_dragon_out":
		stop += 140.0 + flight_ms - start
		start = 140.0 + flight_ms
	if t < start or t >= stop:
		return
	if id.begins_with("r_aura_hold") and str(e["color"]) != charge_color:
		return
	var attach := str(e["attach"])
	var facing := bolt_dir4 if attach == "bolt" else dir4
	if not (("e" if facing == "w" else facing) in (e["dirs"] as Array)):
		return
	var body_sized := false
	for prefix: String in tuning().get("body_sized", []):
		body_sized = body_sized or id.begins_with(prefix)
	if body_sized and not show_body_sized:
		return
	var mirror := -1.0 if facing == "w" else 1.0
	var k := body_scale if body_sized else 1.0
	var base := here
	match attach:
		"world":
			base = feet
		"spot", "bolt", "target":
			base = spot
	var off := Vector2(float(e["offset"][0]) * mirror, float(e["offset"][1])) * k
	var shown_on := str(e["layer"])
	if shown_on == "ysort" or id.begins_with("e_giant"):
		shown_on = "front" if base.y + off.y > here.y else "back"
	if shown_on != layer:
		return

	var size := Vector2(mirror, 1.0) * (key_at(e["scale"], t) if e.has("scale") else 1.0) * k
	size.x *= key_at(e["scale_x"], t) if e.has("scale_x") else 1.0
	var angle := 0.0
	var alpha := (key_at(e["alpha"], t) if e.has("alpha") else 1.0) * strength
	var axis: Vector2 = DIR_VEC[facing]
	if e.has("rotation_deg"): # the dragon: drawn to the right, flies along the true aim
		angle = dir.angle()
		size = Vector2(1.0, -1.0 if dir.x < -0.01 and facing != "s" and facing != "n" else 1.0) * dragon_size
		if id == "q2_dragon_loop" or id == "q2_dragon_out":
			off += Vector2.ZERO if id == "q2_dragon_loop" else -axis * absf(off.dot(axis))
			off += dir * (float(tuning().get("q2_head_px", 92.5)) + minf(t - 140.0, flight_ms) * float(tuning().get("q2_px_per_ms", 0.8)))
	elif e.has("move"):
		off += Vector2(key_at(e["move"], t, 1) * mirror, key_at(e["move"], t, 2)) * k
	elif id.begins_with("w_"): # laid along the dash that was really made
		var along := off.dot(axis)
		var side := off - axis * along
		var full := float(tuning().get("w_path_px", 210.0))
		var ratio := path_px / full
		off = side + dir * (along * ratio if along >= 0.0 and along <= full else (along if along < 0.0 else path_px + along - full))
		if id.begins_with("w_trail"):
			size *= Vector2(ratio, 1.0) if axis.y == 0.0 else Vector2(1.0, ratio)
		if not (id.begins_with("w_rift") or id.begins_with("w_ghost")):
			angle = axis.angle_to(dir)
	elif id.begins_with("r_front_cut"):
		angle = axis.angle_to(dir)
		off = dir * absf(off.y)
	var u := t - start
	if e.has("grow_in") and u < float(e["grow_in"]["ms"]):
		var grow := lerpf(float(e["grow_in"]["from"]), 1.0, u / float(e["grow_in"]["ms"]))
		var pivot := Vector2(float(e["grow_in"]["pivot_world"][0]) * mirror, float(e["grow_in"]["pivot_world"][1])) * k
		off += pivot * (1.0 - grow)
		size *= grow
	if e.has("flip_h_every_ms") and int(u / float(e["flip_h_every_ms"])) % 2 == 1:
		size.x = -size.x
	if e.has("blink"):
		var slot := int(u / float(e["blink"][0][0])) % 2
		alpha *= float(e["blink"][slot][1])
		off.x += float(e["jitter_x_world"][slot])
	var tex := sheet(str(e["sheet"]))
	if tex == null or alpha <= 0.0:
		return
	var p: Array = e["pictures"][picture_at(e, t) if id != "q2_dragon_out" else mini(int(u / float(e["frame_ms"])), (e["pictures"] as Array).size() - 1)]
	on.draw_set_transform_matrix(Transform2D(angle, size * PX, 0.0, base + off))
	on.draw_texture_rect_region(tex, Rect2(p[4], p[5], p[2], p[3]), Rect2(p[0], p[1], p[2], p[3]), Color(tint, clampf(alpha, 0.0, 1.0)))

## The short white-out as the thunderbolt lands.
func _draw_screen_flash(on: Node2D, here: Vector2) -> void:
	var cfg: Dictionary = tuning().get("r_screen_flash", {})
	for slot: Array in cfg.get("ms", []):
		if clock_ms >= float(slot[0]) and clock_ms < float(slot[1]):
			on.draw_set_transform_matrix(Transform2D.IDENTITY)
			on.draw_rect(Rect2(here - Vector2(1500, 1500), Vector2(3000, 3000)), Color(tint, float(slot[2])) * Color(str(cfg.get("color", "#ffffff"))))
