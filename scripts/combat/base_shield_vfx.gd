extends Node2D

## SHIELD-001 effects, following the art order (A-SHIELD-01..03, docs/ART_PIPELINE.md). Each is a
## single-row transparent PNG sprite strip; file, frame count, frame size, anchor and offset are in
## combat_config.json `shield.vfx`, so finished art replaces the file without code changes:
##   layers  shield_layers_3.png  3 × 96×96,   anchor (48,48),   offset (0,-25)  frame N-1 = N layers
##   break   shield_break.png   8 × 256×256, anchor (128,128), offset (0,0)    drawn for radius 120
##   refill  shield_refill.png  8 × 160×160, anchor (80,80),   offset (0,-25)
## Drawn at 1x, independent of the character picture's 0.84 scale and flip, at z 5 (character 4,
## name tag and health bar 6). "layers" stays on the character and shows the current layer count
## (hidden at 0); a hit taken by the shield flashes it. "break" is a world node locked where the
## shield broke (it does not follow). "refill" follows the character and stands in for the layer
## ring while it plays (its last frame equals the full ring), so the ring is hidden meanwhile.
## Until the art exists a PLACEHOLDER is drawn in the same box: cyan ring segments, one per layer;
## an expanding cyan ring with shards; a closing ring. Visual only, never part of any rule.

const HdArt = preload("res://scripts/core/hd_art.gd")
const DEFAULT_CLIPS := {
	"layers": {"texture": "res://assets/vfx/shield/shield_layers.png", "frames": 5, "frame_size": [96, 96],
		"anchor": [48, 48], "offset": [0, -25], "alpha": 0.85},
	"break": {"texture": "res://assets/vfx/shield/shield_break.png", "frames": 8, "frame_size": [256, 256],
		"anchor": [128, 128], "offset": [0, 0], "design_radius_px": 120.0, "sec": 0.45},
	"refill": {"texture": "res://assets/vfx/shield/shield_refill.png", "frames": 8, "frame_size": [160, 160],
		"anchor": [80, 80], "offset": [0, -25], "sec": 0.5},
}

var mode := "layers"
var frames := 1
var frame_size := Vector2(96, 96)
var anchor := Vector2(48, 48)
var offset := Vector2.ZERO
var texture: Texture2D
var color := Color("#7dd3fc")
var duration := 0.5
## Extra scale; the break ring is drawn at shockwave radius / design radius.
var scale_mul := 1.0
var layer_count := 0
var max_layers := 3
var flash_sec := 0.18
var _flash_left := 0.0
var _age := 0.0
var _alpha := 1.0
## Seconds the layer ring stays hidden while a refill clip plays over it.
var _suppress_left := 0.0

static func clip_spec(cfg: Dictionary, clip: String) -> Dictionary:
	var out: Dictionary = (DEFAULT_CLIPS.get(clip, {}) as Dictionary).duplicate(true)
	var vfx: Variant = cfg.get("vfx", {})
	if vfx is Dictionary and (vfx as Dictionary).get(clip) is Dictionary:
		out.merge((vfx as Dictionary)[clip] as Dictionary, true)
	return out

static func _vec(v: Variant, fallback: Vector2) -> Vector2:
	if v is Array and (v as Array).size() >= 2:
		return Vector2(float(v[0]), float(v[1]))
	return fallback

static func load_texture(path: String) -> Texture2D:
	if path == "" or not ResourceLoader.exists(path):
		return null
	return HdArt.sharp(path, "effects")

static func _make(clip: String, cfg: Dictionary) -> Node2D:
	var spec := clip_spec(cfg, clip)
	var fx: Node2D = (load("res://scripts/combat/base_shield_vfx.gd") as GDScript).new()
	fx.name = "BaseShield_" + clip
	HdArt.smooth(fx, "effects")
	fx.mode = clip
	fx.frames = maxi(1, int(spec.get("frames", 1)))
	fx.frame_size = _vec(spec.get("frame_size"), Vector2(96, 96))
	fx.anchor = _vec(spec.get("anchor"), fx.frame_size * 0.5)
	fx.offset = _vec(spec.get("offset"), Vector2.ZERO)
	fx.duration = maxf(0.05, float(spec.get("sec", 0.5)))
	fx._alpha = clampf(float(spec.get("alpha", 1.0)), 0.0, 1.0)
	var vfx: Variant = cfg.get("vfx", {})
	var vd: Dictionary = vfx as Dictionary if vfx is Dictionary else {}
	fx.color = Color(str(vd.get("color", cfg.get("text_color", "#7dd3fc"))))
	fx.flash_sec = maxf(0.0, float(vd.get("block_flash_sec", 0.18)))
	fx.texture = load_texture(str(spec.get("texture", "")))
	if clip == "break":
		var design := maxf(1.0, float(spec.get("design_radius_px", 120.0)))
		fx.scale_mul = maxf(0.0, float(cfg.get("shockwave_radius_px", 120.0))) / design
	fx.position = fx.offset
	fx.z_index = int(spec.get("z", 5))
	return fx

## The always-on layer indicator, a child of the character.
static func attach_layers(owner: Node2D, cfg: Dictionary, p_max_layers: int) -> Node2D:
	var fx := _make("layers", cfg)
	fx.max_layers = p_max_layers
	fx.layer_count = p_max_layers
	owner.add_child(fx)
	return fx

## One-shot "break" (placed in the world at the owner) or "refill" (follows the owner).
static func spawn(owner: Node2D, world: Node, clip: String, cfg: Dictionary) -> Node2D:
	if not is_instance_valid(owner) or not owner.is_inside_tree():
		return null
	var fx := _make(clip, cfg)
	if clip == "refill":
		owner.add_child(fx)
		for child in owner.get_children():
			if child != fx and child.get_script() == fx.get_script() and child.mode == "layers":
				child.suppress(fx.duration)
		return fx
	var parent: Node = null
	if is_instance_valid(world):
		var props: Variant = world.get("props_container")
		parent = props as Node if is_instance_valid(props) else world
	if parent == null:
		parent = owner.get_parent()
	parent.add_child(fx)
	fx.global_position = owner.global_position + fx.offset
	return fx

func is_placeholder() -> bool:
	return texture == null

func set_layers(n: int) -> void:
	layer_count = clampi(n, 0, max_layers)
	visible = layer_count > 0
	queue_redraw()

func suppress(sec: float) -> void:
	_suppress_left = maxf(_suppress_left, sec)
	queue_redraw()

func is_drawn() -> bool:
	return visible and (mode != "layers" or (layer_count > 0 and _suppress_left <= 0.0))

func flash() -> void:
	_flash_left = flash_sec
	queue_redraw()

func _process(delta: float) -> void:
	if mode == "layers":
		if _flash_left > 0.0 or _suppress_left > 0.0:
			_flash_left = maxf(0.0, _flash_left - delta)
			_suppress_left = maxf(0.0, _suppress_left - delta)
			queue_redraw()
		return
	_age += delta
	if _age >= duration:
		queue_free()
		return
	queue_redraw()

func current_frame() -> int:
	if mode == "layers":
		return clampi(layer_count - 1, 0, frames - 1)
	return mini(frames - 1, int(clampf(_age / duration, 0.0, 1.0) * frames))

func _draw() -> void:
	if mode == "layers" and (layer_count <= 0 or _suppress_left > 0.0):
		return
	var pop := 1.0 + (0.12 * _flash_left / flash_sec if flash_sec > 0.0 else 0.0)
	# Finished art always draws at 1x; only the placeholder ring pops on a blocked hit.
	var k := scale_mul * (pop if mode == "layers" and texture == null else 1.0)
	if texture != null:
		var f := current_frame()
		var src := Rect2(Vector2(f * frame_size.x, 0.0), frame_size)
		var tint := Color(1, 1, 1, _alpha) if _flash_left <= 0.0 else Color(1.6, 1.6, 1.6, 1.0)
		draw_texture_rect_region(texture, Rect2(-anchor * k, frame_size * k), src, tint)
		return
	var t := clampf(_age / duration, 0.0, 1.0)
	match mode:
		"layers":
			_draw_layers_placeholder(k)
		"break":
			_draw_break_placeholder(t)
		_:
			_draw_refill_placeholder(t)

## Ring around the body cut into max_layers arcs; lit arcs = layers left.
func _draw_layers_placeholder(k: float) -> void:
	var r := minf(frame_size.x, frame_size.y) * 0.42 * k
	var lit := Color(color, _alpha) if _flash_left <= 0.0 else Color(1, 1, 1, 1)
	var gap := 0.12
	var seg := TAU / float(maxi(1, max_layers))
	for i in max_layers:
		var a0 := -PI / 2.0 + seg * i + gap * 0.5
		var on := i < layer_count
		draw_arc(Vector2.ZERO, r, a0, a0 + seg - gap, 10, lit if on else Color(color, 0.18 * _alpha), 3.0 if on else 1.5, true)

func _draw_break_placeholder(t: float) -> void:
	var r := 120.0 * scale_mul * (0.15 + 0.85 * sqrt(t))
	var a := 1.0 - t
	draw_circle(Vector2.ZERO, r, Color(color, 0.12 * a))
	draw_arc(Vector2.ZERO, r, 0.0, TAU, 48, Color(color, 0.95 * a), 4.0, true)
	draw_arc(Vector2.ZERO, r * 0.8, 0.0, TAU, 40, Color(1, 1, 1, 0.5 * a), 1.5, true)
	for i in 8:
		var ang := TAU * float(i) / 8.0 + 0.2
		var d := Vector2(cos(ang), sin(ang))
		draw_line(d * r * 0.55, d * r * 0.75, Color(color, a), 2.0)

func _draw_refill_placeholder(t: float) -> void:
	var r := minf(frame_size.x, frame_size.y) * 0.5 * (1.0 - 0.55 * t)
	var a := sin(t * PI)
	draw_arc(Vector2.ZERO, r, 0.0, TAU, 40, Color(color, 0.9 * a), 3.0, true)
	draw_circle(Vector2.ZERO, r * 0.6, Color(color, 0.15 * a))
