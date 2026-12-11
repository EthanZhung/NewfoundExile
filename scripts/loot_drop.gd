extends Area2D

signal collected

var item_id: String = "berry"
var amount: int = 1
var _sprite: Sprite2D
var _vel: Vector2 = Vector2.ZERO
var _age: float = 0.0
var pickup_delay: float = 0.25
var _retry_after: float = 0.0
var _player_ref: Node2D = null

func setup(p_item_id: String, p_amount: int, pos: Vector2, delay: float = 0.25) -> void:
	pickup_delay = delay
	item_id = p_item_id
	amount = p_amount
	global_position = pos
	reset_physics_interpolation()
	var ang := randf() * TAU
	_vel = Vector2(cos(ang), sin(ang)) * randf_range(48.0, 100.0)

func _ready() -> void:
	collision_layer = 8 # Layer 4: Pickups
	collision_mask = 0
	var shape := CollisionShape2D.new()
	var circle := CircleShape2D.new()
	circle.radius = 11.0
	shape.shape = circle
	add_child(shape)

	_sprite = Sprite2D.new()
	var info := ItemDB.get_item(item_id)
	var icon_key: String = info.get("icon", "item_berry")
	var tex := PixelArt.get_tex(icon_key)
	_sprite.texture = tex
	var sz: int = maxi(tex.get_width(), tex.get_height())
	var s := clampf(20.0 / float(maxi(1, sz)), 0.05, 1.35)
	_sprite.scale = Vector2(s, s)
	add_child(_sprite)

	_player_ref = get_tree().get_first_node_in_group("player")

func _physics_process(delta: float) -> void:
	_age += delta
	if _vel.length() > 2.0:
		global_position += _vel * delta
		_vel = _vel.move_toward(Vector2.ZERO, 300.0 * delta)

	if is_instance_valid(_sprite):
		_sprite.position.y = sin(_age * 5.0) * 3.0

	if _age < pickup_delay or _age < _retry_after or is_queued_for_deletion():
		return

	if not is_instance_valid(_player_ref):
		_player_ref = get_tree().get_first_node_in_group("player")
		return

	var dist := global_position.distance_to(_player_ref.global_position)
	if dist < 86.0:
		var dir := (_player_ref.global_position - global_position).normalized()
		global_position += dir * 260.0 * delta
		if dist < 18.0:
			if _player_ref.has_method("pickup_item"):
				if _player_ref.pickup_item(item_id, amount):
					collected.emit()
					queue_free()
				else:
					_retry_after = _age + 1.5
