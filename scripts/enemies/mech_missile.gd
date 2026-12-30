extends Node2D

## One missile of the big robot. Its red circle is on the ground from the start; the missile itself
## shows up for the last `FALL_SEC` and hits everyone inside the circle when it lands.

const FALL_SEC := 0.45
const FALL_PX := 300.0
const SHEET := "res://assets/enemies/effects/mech_missile.png"
const FRAMES := 2
const HEIGHT_PX := 72.0

var _boss: WeakRef
var _left := 1.0
var _radius := 76.0
var _damage_mult := 1.0
var _knockback := 200.0
var _picture: Sprite2D

func setup(boss: CharacterBody2D, at: Vector2, sec: float, radius: float, damage_mult: float, knockback: float) -> void:
	_boss = weakref(boss)
	position = at
	_left = sec
	_radius = radius
	_damage_mult = damage_mult
	_knockback = knockback
	TelegraphOverlay.create(boss, at, radius, sec)

func belongs_to(shooter: Variant) -> bool:
	return _boss != null and _boss.get_ref() == shooter

func _ready() -> void:
	add_to_group("projectiles")
	z_as_relative = false
	z_index = 12
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	_picture = Sprite2D.new()
	_picture.texture = load(SHEET)
	_picture.hframes = FRAMES
	_picture.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	_picture.scale = Vector2.ONE * (HEIGHT_PX / _picture.texture.get_height())
	var unshaded := CanvasItemMaterial.new()
	unshaded.light_mode = CanvasItemMaterial.LIGHT_MODE_UNSHADED
	_picture.material = unshaded
	_picture.visible = false
	add_child(_picture)

func _physics_process(delta: float) -> void:
	var boss: CharacterBody2D = _boss.get_ref() if _boss != null else null
	if not is_instance_valid(boss) or boss.is_queued_for_deletion() or boss.hp <= 0:
		queue_free()
		return
	_left -= delta
	_picture.visible = _left < FALL_SEC
	_picture.position.y = -HEIGHT_PX * 0.5 - FALL_PX * clampf(_left / FALL_SEC, 0.0, 1.0)
	_picture.frame = int(maxf(_left, 0.0) * 16.0) % FRAMES
	if _left <= 0.0:
		_land(boss)

func _land(boss: CharacterBody2D) -> void:
	for actor: Node2D in boss.hostile_actors():
		var offset := actor.global_position - global_position
		if offset.length() <= _radius:
			boss._strike_ultimate(actor, boss._ultimate_share(), _damage_mult, offset.normalized() * _knockback)
	var flash := Sprite2D.new()
	flash.texture = PixelArt.get_light_texture()
	flash.modulate = Color(1.0, 0.6, 0.3, 0.95)
	flash.scale = Vector2.ONE * (_radius * 2.0 / flash.texture.get_width())
	flash.add_to_group("projectiles") # cleared together with the shots
	get_parent().add_child(flash)
	flash.global_position = global_position
	flash.reset_physics_interpolation()
	var tween := flash.create_tween()
	tween.tween_property(flash, "modulate:a", 0.0, 0.35)
	tween.tween_callback(flash.queue_free)
	queue_free()
