extends Node2D

const ROOT := "res://assets/sky_city/royal/"
const BENCHES := [Vector2(-71, -306), Vector2(71, -306)]
const BED_CENTER := Vector2(78, 78)
const POOL_RADIUS := 64.0
const STONE_RADIUS := 11.0
const STONE_HALF_LINE := 28.0
const ARCH := Vector2(0, -301)
# Kept off the eight-tile lanes in front of the bridges.
const URN := Vector2(107, -314)
const PEGASUS := Vector2(54, 318)
const BED_SIDES := {"nw": Vector2(-1, -1), "ne": Vector2(1, -1), "sw": Vector2(-1, 1), "se": Vector2(1, 1)}
const SERVICE_PROPS := {
	"potions": Vector2(-296, -6), "herbs": Vector2(-282, 22), "shop_sign": Vector2(-329, -46),
	"telescope": Vector2(296, -18), "luggage": Vector2(288, 16), "directions": Vector2(335, -44),
}

var _gem: Sprite2D
var _reflection: Sprite2D
var _streams: Array[Sprite2D] = []
var _stream_frames: Array[Texture2D] = []
var _butterflies: Array[Sprite2D] = []
var _wing_frames: Array[Texture2D] = []
var _flowers: Array[Sprite2D] = []
var _petals: Array[Sprite2D] = []
var _glints: Array[Sprite2D] = []
var _motes: Array[Sprite2D] = []
var _time := 0.0


func _solid(shape: Shape2D, center: Vector2, angle := 0.0) -> void:
	var body := StaticBody2D.new()
	body.collision_layer = 16
	body.position = center
	body.rotation = angle
	var collider := CollisionShape2D.new()
	collider.shape = shape
	body.add_child(collider)
	add_child(body)


func _build_stonework() -> void:
	var basin := CircleShape2D.new()
	basin.radius = POOL_RADIUS
	_solid(basin, Vector2.ZERO)
	var curb := CapsuleShape2D.new()
	curb.radius = STONE_RADIUS
	curb.height = 2 * (STONE_HALF_LINE + STONE_RADIUS)
	for side: Vector2 in BED_SIDES.values():
		_solid(curb, BED_CENTER * side, side.x * side.y * PI / 4)


func blocks_walk(point: Vector2, radius: float) -> bool:
	if point.length() <= POOL_RADIUS + radius:
		return true
	var tangent := Vector2(1, -1).normalized() * STONE_HALF_LINE
	var closest := Geometry2D.get_closest_point_to_segment(point.abs(), BED_CENTER - tangent, BED_CENTER + tangent)
	return point.abs().distance_to(closest) <= STONE_RADIUS + radius


func setup(second: bool) -> void:
	_build_stonework()
	var season := "dusk" if second else "dawn"
	var wing := "violet" if second else "blue"
	for i in range(4):
		_stream_frames.append(load(ROOT + "fx/stream%d.png" % i))
		_wing_frames.append(load(ROOT + "fx/%s%d.png" % [wing, i]))
	_piece("core/fountain", Vector2.ZERO)
	if second:
		_reflection = _piece("details/dusk_reflection", Vector2(25, 11))
	_gem = _piece("details/wind_gem", Vector2(0, -81))
	for side in [-1, 1]:
		_streams.append(_piece("fx/stream0", Vector2(27 * side, -17)))
		_streams.append(_piece("fx/stream0", Vector2(40 * side, 31)))
		_piece("core/pegasus_left" if side < 0 else "core/pegasus_right", Vector2(PEGASUS.x * side, PEGASUS.y))
		_glints.append(_piece("details/wing_glint", Vector2((PEGASUS.x + 21) * side, PEGASUS.y - 27)))
		_piece("south/" + season + "_urn", Vector2(URN.x * side, URN.y))
	for bench: Vector2 in BENCHES:
		_piece("core/bench", bench)
	_piece("core/arch", ARCH)
	_piece("flora/" + season + "_vine", ARCH + Vector2.UP * 20)
	for direction: String in BED_SIDES:
		var folder := "flora/" if direction.begins_with("n") else "south/"
		var center: Vector2 = BED_CENTER * BED_SIDES[direction]
		_plant(folder + season + "_" + direction, center)
	for prop: String in SERVICE_PROPS:
		_piece("props/" + prop, SERVICE_PROPS[prop])
	_piece_from_texture(preload("res://assets/props/crate_single.png"), Vector2(-314, 21))
	for i in range(2):
		_butterflies.append(_piece("fx/" + wing + "0", Vector2.ZERO))
	for i in range(6):
		_petals.append(_piece("fx/petal%d" % [(2 if second else 0) + i % 2], ARCH))
	for i in range(10):
		var mote := _piece("details/mote", Vector2.ZERO)
		mote.modulate = Color("#ffd676") if second else Color.WHITE
		_motes.append(mote)
	_process(0.0)


func _piece(path: String, at: Vector2) -> Sprite2D:
	return _piece_from_texture(load(ROOT + path + ".png"), at)


func _piece_from_texture(texture: Texture2D, at: Vector2) -> Sprite2D:
	var piece := Sprite2D.new()
	piece.texture = texture
	piece.position = at
	add_child(piece)
	return piece


func _plant(path: String, center: Vector2) -> void:
	var flowers := _piece(path, center)
	var pivot := flowers.texture.get_height() * 0.4
	flowers.position.y += pivot
	flowers.offset.y = -pivot
	_flowers.append(flowers)


func set_effects_enabled(enabled: bool) -> void:
	set_process(enabled)
	for group in [_butterflies, _petals, _motes, _glints]:
		for effect: Sprite2D in group:
			effect.visible = enabled


func _process(delta: float) -> void:
	_time += delta
	var t := _time
	_gem.position.y = -81 + 3 * sin(t * 1.9)
	if _reflection:
		_reflection.modulate.a = 0.58 + 0.25 * sin(t * 3.1)
		_reflection.position.x = 25 + 3 * sin(t * 2.2)
	for i in _streams.size():
		_streams[i].texture = _stream_frames[(int(t * 10) + i) % 4]
	for i in _flowers.size():
		_flowers[i].skew = 0.022 * sin(t * 2.1 + i)
	for i in _butterflies.size():
		var phase := t * 1.3 + i * 2.7
		var insect := _butterflies[i]
		insect.texture = _wing_frames[(int(t * 13) + i) % 4]
		insect.position = BED_CENTER * (-1 if i == 0 else 1) + Vector2(37 * sin(phase), -28 + 14 * cos(phase * 1.7))
		insect.rotation = 0.4 * sin(phase * 1.5)
		_glints[i].modulate.a = pow(maxf(0.0, cos(t * 1.1 + i * PI)), 42.0)
	for i in _petals.size():
		var u := fposmod(t / 4.5 + i * 0.37, 1.0)
		var x := (-1 if i % 2 else 1) * (40 + 17 * sin(i + u * TAU))
		_petals[i].position = ARCH + Vector2(x, -48 + 124 * u)
		_petals[i].rotation = i + u * TAU
		_petals[i].modulate.a = sin(u * PI)
	for i in _motes.size():
		var u := fposmod(t / 3.8 + i * 0.63, 1.0)
		_motes[i].position = Vector2.from_angle(i * 2.4 + t * 0.05) * (127 + 22 * sin(i)) + Vector2.UP * 32 * u
		_motes[i].modulate.a = 0.78 * sin(u * PI)
