extends RefCounted

## What a hit looks like: white flash on the body, spark at the hit point and the damage number, all
## started in the same step as the damage itself. Tuning lives in combat_config.json (`hit_feedback`).
## With 減少特效靜態模式 the flash is faint, the spark is a still picture and the number does not pop.

const HitNumbers = preload("res://scripts/combat/hit_numbers.gd")
const HitSpark = preload("res://scripts/combat/hit_spark.gd")
const Tuning = preload("res://scripts/combat/hit_feedback_tuning.gd")
const Sfx = preload("res://scripts/core/sfx.gd")

## "+EXP" starts under the monster and stays below its numbers.
const EXP_OFFSET := Vector2(0.0, 16.0)
const FLASH_CODE := "shader_type canvas_item;
render_mode unshaded;
uniform float strength = 0.7;
void fragment() { COLOR.rgb = mix(COLOR.rgb, vec3(1.0), strength); }"

## The ninja's shadow: its number stands to the right and its spark is small and purple.
const ECHO_NUMBER_SHIFT_PX := 12.0
const ECHO_SPARK_SCALE := 0.6
const ECHO_SPARK_COLOR := Color("#b18cff")
## True while the damage being dealt comes from the shadow.
static var echo_look := false
## True while a hit that draws its own approved impact art is dealt (ninja v78: 擊中.png, X 斬,
## Thousand Cuts). The flash and the number stay; the generic spark would cover that art.
static var own_spark := false

static var _flash_materials: Dictionary = {}
static var _boxes: Dictionary = {}

## One landed hit. `body` is the monster's picture, `visible_hit` is false for fights far away that
## only need the flash.
static func show_hit(monster: Node2D, body: Sprite2D, world: Node, amount: int, is_crit: bool, visible_hit: bool, attacker: Node = null) -> void:
	flash(body)
	if not visible_hit:
		return
	Sfx.play_at(Sfx.hit_event(attacker, is_crit), monster.global_position)
	show_text(monster, world, str(amount) + ("!" if is_crit else ""),
		Color(str(Tuning.value("number_crit_color" if is_crit else "number_color"))), is_crit, true)
	var parent := _effects_parent(world)
	if parent == null or own_spark:
		return
	var old: Variant = monster.get_meta("hit_spark") if monster.has_meta("hit_spark") else null
	var spark := HitSpark.spawn(parent, monster, body_box(monster), is_crit)
	if echo_look and not is_same(spark, old): # not a spark shared with the ninja's own hit
		spark.scale = Vector2.ONE * ECHO_SPARK_SCALE
		spark.modulate = ECHO_SPARK_COLOR

## A line in the monster's own stack of numbers, above its name.
static func show_text(monster: Node2D, world: Node, text: String, color: Color, is_crit: bool = false, pops: bool = false) -> void:
	var parent := _effects_parent(world)
	if parent != null:
		HitNumbers.of(parent, monster).add_line(text, color, is_crit, pops and not Tuning.is_reduced(), ECHO_NUMBER_SHIFT_PX if echo_look else 0.0)

static func _effects_parent(world: Node) -> Node:
	var parent: Variant = world.get("props_container") if is_instance_valid(world) else null
	return parent as Node if is_instance_valid(parent) else null

static func flash(body: CanvasItem) -> void:
	var strength := Tuning.num("reduced_flash_strength" if Tuning.is_reduced() else "flash_strength")
	if not _flash_materials.has(strength):
		var shader := Shader.new()
		shader.code = FLASH_CODE
		var made := ShaderMaterial.new()
		made.shader = shader
		made.set_shader_parameter("strength", strength)
		_flash_materials[strength] = made
	if not is_flashing(body):
		body.set_meta("flash_over", body.material)
	body.material = _flash_materials[strength]
	if body.has_meta("flash_tween"):
		(body.get_meta("flash_tween") as Tween).kill()
	# Bound to the picture itself, so it also ends on a body that is left behind as a corpse.
	var tween := body.create_tween()
	tween.tween_interval(Tuning.num("flash_sec"))
	tween.tween_callback(body.set.bind("material", body.get_meta("flash_over")))
	body.set_meta("flash_tween", tween)

static func is_flashing(body: CanvasItem) -> bool:
	return body.material != null and body.material in _flash_materials.values()

## Drawn part of the monster's standing picture, in px around the monster's origin.
static func body_box(monster: Node2D) -> Rect2:
	return monster.call("get_body_box") if monster.has_method("get_body_box") else Rect2(-16, -32, 32, 32)

## Same, for one sprite: the opaque part of sheet frame 0.
static func sprite_box(sprite: Sprite2D, scale: float, offset: Vector2) -> Rect2:
	var tex := sprite.texture
	var cell := Vector2(tex.get_width() / float(sprite.hframes), tex.get_height() / float(sprite.vframes))
	var key := tex.get_rid()
	if not _boxes.has(key):
		var img := tex.get_image()
		if img.is_compressed():
			img.decompress()
		var density := img.get_width() / float(tex.get_width()) # 2 for the sharper pictures (DEC-386)
		var drawn := Rect2(img.get_region(Rect2i(Vector2i.ZERO, Vector2i(cell * density))).get_used_rect())
		_boxes[key] = Rect2(drawn.position / density, drawn.size / density)
	var used: Rect2 = _boxes[key]
	var origin := sprite.offset - (cell * 0.5 if sprite.centered else Vector2.ZERO)
	return Rect2((used.position + origin) * scale + offset, used.size * scale)
