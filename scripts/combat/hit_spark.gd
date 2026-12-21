extends Node2D

## Impact spark on a monster: plays its frames once on the body, then goes away. Art and frame time
## come from hit_spark_clips.json (tools/import_hit_sparks.py). Without the art a plain star is drawn.

const Tuning = preload("res://scripts/combat/hit_feedback_tuning.gd")
const CLIPS_PATH := "res://data/config/hit_spark_clips.json"
const PLACEHOLDER_SEC := 0.12

static var _clips: Dictionary = {}
static var _loaded := false
static var _flip_parity := false

var is_crit := false
var _flipped := false
var _monster: WeakRef
var _center := Vector2.ZERO
var _width := 48.0
var _clip: Dictionary = {}
var _tex: Texture2D
var _t := 0.0
var _born := 0
var _fresh := true

static func clip(crit: bool, flipped: bool = false) -> Dictionary:
	if not _loaded:
		_loaded = true
		var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(CLIPS_PATH)) if FileAccess.file_exists(CLIPS_PATH) else null
		_clips = (parsed as Dictionary).get("clips", {}) if parsed is Dictionary else {}
	var base := "crit" if crit else "normal"
	if flipped and _clips.has(base + "_flipped"):
		return _clips[base + "_flipped"]
	return _clips.get(base, {})

## Several hits of one skill in the same step share one spark (the crit one wins).
static func spawn(parent: Node, monster: Node2D, box: Rect2, crit: bool) -> Node2D:
	var now := Engine.get_physics_frames()
	var old: Variant = monster.get_meta("hit_spark") if monster.has_meta("hit_spark") else null
	if is_instance_valid(old) and int((old as Node).get("_born")) == now:
		if crit and not bool((old as Node).get("is_crit")):
			(old as Node).call("_use", true)
		return old
	var made: Node2D = (load("res://scripts/combat/hit_spark.gd") as GDScript).new()
	_flip_parity = not _flip_parity
	made.set("_born", now)
	made.set("_flipped", _flip_parity)
	made.set("_monster", weakref(monster))
	made.set("_center", Vector2(0.0, box.get_center().y))
	made.set("_width", minf(box.size.x * Tuning.num("spark_width_mult"), Tuning.num("spark_max_px")))
	made.call("_use", crit)
	made.z_index = 20 # in front of monsters and their names, behind the numbers (31)
	made.process_physics_priority = 100 # after the monster moved
	var unshaded := CanvasItemMaterial.new()
	unshaded.light_mode = CanvasItemMaterial.LIGHT_MODE_UNSHADED
	made.material = unshaded
	parent.add_child(made)
	made.global_position = monster.global_position + (made.get("_center") as Vector2)
	made.reset_physics_interpolation()
	monster.set_meta("hit_spark", made)
	return made

func _use(crit: bool) -> void:
	is_crit = crit
	_clip = clip(crit, _flipped)
	var path := str(_clip.get("sheet", ""))
	_tex = load(path) as Texture2D if path != "" and ResourceLoader.exists(path) else null
	queue_redraw()

func length_sec() -> float:
	return PLACEHOLDER_SEC if _tex == null else int(_clip["frames"]) * float(_clip["frame_ms"]) / 1000.0

func frame() -> int:
	if _tex == null:
		return 0
	if Tuning.is_reduced():
		return clampi(int(Tuning.num("reduced_spark_frame")), 0, int(_clip["frames"]) - 1)
	return mini(int(_clip["frames"]) - 1, int(_t * 1000.0 / float(_clip["frame_ms"]) + 0.001))

func _physics_process(_delta: float) -> void:
	var monster: Variant = _monster.get_ref()
	if is_instance_valid(monster) and (monster as Node2D).is_inside_tree():
		global_position = (monster as Node2D).global_position + _center

func _process(delta: float) -> void:
	if _fresh:
		_fresh = false # frame 1 is always drawn, together with the number and the flash
		return
	_t += delta
	if _t >= length_sec():
		queue_free()
		return
	queue_redraw()

func _draw() -> void:
	if _tex == null:
		_draw_placeholder()
		return
	var cell := Vector2(_clip["cell"][0], _clip["cell"][1])
	var origin := Vector2(_clip["origin"][0], _clip["origin"][1])
	var canvas := float(_clip["canvas"])
	var f := frame()
	var cols := int(_clip["cols"])
	var px := _width / canvas
	draw_texture_rect_region(_tex, Rect2((origin - Vector2.ONE * canvas * 0.5) * px, cell * px),
		Rect2(Vector2(f % cols, f / cols) * cell, cell))

func _draw_placeholder() -> void:
	var r := _width * (0.36 if is_crit else 0.18)
	var col := Color("#ffd21f") if is_crit else Color.WHITE
	for i in range(4):
		var arm := Vector2.RIGHT.rotated(PI * 0.25 * i) * (r if i % 2 == 0 else r * 0.6)
		draw_line(-arm, arm, col, 2.0)
