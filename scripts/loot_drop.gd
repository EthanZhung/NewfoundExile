extends Area2D

const EquipmentInstance = preload("res://scripts/equipment/equipment_instance.gd")

signal collected
signal expired

## LOOT-001: every drop counts its own lifetime from the moment it was spawned and removes
## itself once `ground_expiry_sec` (loot_config.json, default 30 s) has passed. Expiry and
## pickup are decided in the same physics step on the same node, so a drop can only ever
## end one way (collected XOR expired). The clock follows game time: it stops while the
## tree is paused. Ids in `ground_expiry_exempt_ids` (quest items) never expire.
const DEFAULT_EXPIRY_SEC := 30.0
const DEFAULT_WARN_SEC := 5.0

var item_id: String = "berry"
var amount: int = 1
var item_instance: Dictionary = {}
var _sprite: Sprite2D
var _label: Label = null
var _is_ancient: bool = false
var _last_reduced_vfx: bool = false
var _vel: Vector2 = Vector2.ZERO
var _age: float = 0.0
var pickup_delay: float = 0.25
var _retry_after: float = 0.0
var _player_ref: Node2D = null
var lifetime_sec: float = DEFAULT_EXPIRY_SEC
var expiry_warn_sec: float = DEFAULT_WARN_SEC
var expires: bool = true
var _resolved: bool = false # collected or expired; never both

func setup(p_item_id: String, p_amount: int, pos: Vector2, delay: float = 0.25, p_item_instance: Dictionary = {}) -> void:
	pickup_delay = delay
	item_instance = p_item_instance.duplicate(true) if not p_item_instance.is_empty() else {}
	item_id = p_item_id if not p_item_id.is_empty() else str(item_instance.get("id", "berry"))
	amount = maxi(1, p_amount)
	global_position = pos
	reset_physics_interpolation()
	var ang := randf() * TAU
	_vel = Vector2(cos(ang), sin(ang)) * randf_range(48.0, 100.0)

func _load_expiry_rules() -> void:
	lifetime_sec = DEFAULT_EXPIRY_SEC
	expiry_warn_sec = DEFAULT_WARN_SEC
	var cfg := get_node_or_null("/root/GameConfig")
	if cfg != null and cfg.has_method("get_value"):
		var v: Variant = cfg.call("get_value", "loot", "ground_expiry_sec", DEFAULT_EXPIRY_SEC)
		if (v is float or v is int) and float(v) > 0.0:
			lifetime_sec = float(v)
		var w: Variant = cfg.call("get_value", "loot", "ground_expiry_warn_sec", DEFAULT_WARN_SEC)
		if (w is float or w is int) and float(w) >= 0.0:
			expiry_warn_sec = float(w)
		var exempt: Variant = cfg.call("get_value", "loot", "ground_expiry_exempt_ids", [])
		if exempt is Array and (exempt as Array).has(item_id):
			expires = false

func get_age() -> float:
	return _age

func get_time_left() -> float:
	return INF if not expires else maxf(0.0, lifetime_sec - _age)

func is_expired() -> bool:
	return expires and _age >= lifetime_sec

## False once the drop has been picked up or has expired (also while it is being freed).
func is_available() -> bool:
	return not _resolved and not is_queued_for_deletion() and not is_expired()

## Single pickup gate shared by the magnet and tests: refuses expired or already-taken drops,
## so no frame can both hand the item over and delete it, or hand it over twice.
func try_collect(collector: Node) -> bool:
	if not is_available() or not is_instance_valid(collector):
		return false
	var picked := false
	if not item_instance.is_empty() and collector.has_method("pickup_item_entry"):
		picked = bool(collector.pickup_item_entry(item_instance))
	elif collector.has_method("pickup_item"):
		picked = bool(collector.pickup_item(item_id, amount))
	if picked:
		_resolved = true
		collected.emit()
		queue_free()
	return picked

## Advance the drop's own clock; returns true when it just expired (and is being removed).
func advance_expiry(delta: float) -> bool:
	if _resolved:
		return false
	_age += delta
	if is_expired():
		_resolved = true
		expired.emit()
		queue_free()
		return true
	return false

func _ready() -> void:
	add_to_group("loot_drops")
	_load_expiry_rules()
	collision_layer = 8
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

	if not item_instance.is_empty() and EquipmentInstance.is_equipment_entry(item_instance):
		var rarity_id := EquipmentInstance.normalize_rarity_id(str(item_instance.get("rarity", "common")))
		_is_ancient = (rarity_id == "ancient")
		_last_reduced_vfx = EquipmentInstance.reduced_ancient_vfx
		var label_col := EquipmentInstance.get_display_color(rarity_id, 0.0, _last_reduced_vfx)
		_label = Label.new()
		_label.name = "GroundEquipmentLabel"
		_label.text = EquipmentInstance.format_ground_label(item_instance)
		_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_label.add_theme_font_size_override("font_size", 11)
		_label.add_theme_color_override("font_color", label_col)
		_label.add_theme_color_override("font_outline_color", Color(0.03, 0.05, 0.09, 0.96))
		_label.add_theme_constant_override("outline_size", 3)
		_label.position = Vector2(-110, -28)
		_label.size.x = 220.0
		var unshaded := CanvasItemMaterial.new()
		unshaded.light_mode = CanvasItemMaterial.LIGHT_MODE_UNSHADED
		_label.material = unshaded
		_label.z_index = 6
		add_child(_label)

	_player_ref = get_tree().get_first_node_in_group("player")

func _physics_process(delta: float) -> void:
	if advance_expiry(delta) or _resolved:
		return
	if _vel.length() > 2.0:
		global_position += _vel * delta
		_vel = _vel.move_toward(Vector2.ZERO, 300.0 * delta)

	if is_instance_valid(_sprite):
		_sprite.position.y = sin(_age * 5.0) * 3.0
	# Blink during the last seconds so the player can see the drop is about to vanish.
	var left := get_time_left()
	if left <= expiry_warn_sec:
		modulate.a = 0.35 if int(left * 6.0) % 2 == 0 else 1.0
	elif modulate.a != 1.0:
		modulate.a = 1.0
	if _is_ancient and is_instance_valid(_label):
		var cur_reduced := EquipmentInstance.reduced_ancient_vfx
		if not cur_reduced or cur_reduced != _last_reduced_vfx:
			_last_reduced_vfx = cur_reduced
			_label.add_theme_color_override("font_color", EquipmentInstance.get_ancient_gradient_color(_age, cur_reduced))

	if _age < pickup_delay or _age < _retry_after or is_queued_for_deletion():
		return

	if not is_instance_valid(_player_ref):
		_player_ref = get_tree().get_first_node_in_group("player")
		return

	if _player_ref.has_method("allows_loot_magnet") and not bool(_player_ref.call("allows_loot_magnet", self)):
		return
	var dist := global_position.distance_to(_player_ref.global_position)
	if dist < 86.0:
		var dir := (_player_ref.global_position - global_position).normalized()
		global_position += dir * 260.0 * delta
		if dist < 18.0:
			if not try_collect(_player_ref):
				_retry_after = _age + 1.5
