extends Node2D

const HdArt = preload("res://scripts/core/hd_art.gd")
const Layout = preload("res://scripts/sky_layout.gd")
const Shade = preload("res://scripts/sky_garden_shade.gd")
const GARDENS := preload("res://assets/sky_city/dual/gardens.png")
const ROOT := "res://assets/sky_city/royal/"
const BENCHES := [Vector2(-80, -322), Vector2(80, -322)]
## Where the player stands to use a bench, from the middle of the seat.
const BENCH_FRONT := Vector2(0, 20)
const BED_CENTER := Vector2(78, 78)
const POOL_RADIUS := 64.0
const STONE_RADIUS := 11.0
const STONE_HALF_LINE := 28.0
const ARCH := Vector2(0, -307)
const PAVILION_WIDTH := 265.0
const PAVILION := Vector2(0, -327)
## Outline of the stairs in gardens.png, leaving out the vines and rock around them.
const PAVILION_STEPS: PackedVector2Array = [
	Vector2(238, 980), Vector2(400, 980), Vector2(400, 1052), Vector2(366, 1054), Vector2(350, 1066),
	Vector2(351, 1079), Vector2(290, 1079), Vector2(287, 1066), Vector2(270, 1053), Vector2(238, 1052),
]
# Everything below is kept off the eight-tile lanes in front of the bridges.
const URN := Vector2(126, -338)
const PEGASUS := Vector2(80, 346)
## The side lamps stand on their cell's collider but are drawn further out, clear of the props.
const SIDE_LAMP := Vector2(62, -18)
const BED_SIDES := {"nw": Vector2(-1, -1), "ne": Vector2(1, -1), "sw": Vector2(-1, 1), "se": Vector2(1, 1)}
## Slants the troughs onto their 45 degree collision capsules.
const BED_SHEAR := {"n": 0.22, "s": 0.34}
## Lifts the pictures so the foot of the stone meets the lower edge of the capsule.
const BED_LIFT := {"n": 16.0, "s": 18.0}
const SERVICE_PROPS := {
	"potions": Vector2(-306, -4), "herbs": Vector2(-300, 38), "shop_sign": Vector2(-350, -40),
	"telescope": Vector2(304, -20), "luggage": Vector2(334, 32), "directions": Vector2(350, -38),
}
const CRATE := Vector2(-338, 30)
## Flower heads of the urns, set by hand along the outer edges of the east terrace (mirrored west).
const EDGE_BLOOMS := [Vector2(314, -88), Vector2(333, -80), Vector2(349, -58), Vector2(368, -47)]
const BLOOM_REGION := Rect2(0, 0, 40, 24)
## Foot of the urns, reused as the stand of every lamp.
const STAND_REGION := Rect2(10, 24, 20, 18)
const LAMP_STAND := Vector2(0, 28)
const SOUTH_LAMP := Vector2(0, -22)
## Hanging ends of the arch vine under the same terrace and beside the south waterfall.
const GARLANDS := [Vector2(323, 96), Vector2(350, 76), Vector2(388, 44), Vector2(56, 420), Vector2(130, 428)]
const GARLAND_REGION := Rect2(0, 48, 30, 65)
## Falling water: the upper bowl spills left and right, the pool spills over its front rim.
const STREAMS := [Vector2(-30, -14), Vector2(30, -14), Vector2(-46, 36), Vector2(46, 36)]
const STREAM_SCALE := 1.25

var _shade: Node2D
var _ripples: Node2D
var _gem: Sprite2D
var _reflections: Array[Sprite2D] = []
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
	HdArt.smooth(self, "maps")
	_build_stonework()
	var season := "dusk" if second else "dawn"
	var wing := "violet" if second else "blue"
	for i in range(4):
		_stream_frames.append(HdArt.sharp(ROOT + "fx/stream%d.png" % i, "maps"))
		_wing_frames.append(HdArt.sharp(ROOT + "fx/%s%d.png" % [wing, i], "maps"))
	_shade = Shade.new()
	add_child(_shade)
	_shade.setup(second)
	_build_rest_area(season)
	_build_beds(season)
	_build_fountain(second)
	_build_south(season)
	_build_services(season)
	for i in range(2):
		_butterflies.append(_piece("fx/" + wing + "0", Vector2.ZERO))
	for i in range(6):
		_petals.append(_piece("fx/petal%d" % [(2 if second else 0) + i % 2], ARCH))
	for i in range(10):
		var mote := _piece("details/mote", Vector2.ZERO)
		mote.modulate = Color("#ffd676") if second else Color.WHITE
		_motes.append(mote)
	_process(0.0)


func _build_rest_area(season: String) -> void:
	# The pavilion without its floating rock; its steps run out onto the paving behind the arch.
	var unit := PAVILION_WIDTH / 627.0
	var middle := Vector2(313.5, 940.5)
	var building := Rect2(0, 627, 627, 353)
	_cut(GARDENS, building, PAVILION + (building.get_center() - middle) * unit).scale = Vector2.ONE * unit
	var steps := Polygon2D.new()
	steps.texture = GARDENS
	steps.uv = PAVILION_STEPS
	steps.polygon = PAVILION_STEPS
	steps.transform = Transform2D(0.0, Vector2.ONE * unit, 0.0, PAVILION - middle * unit)
	add_child(steps)
	for bench: Vector2 in BENCHES:
		_piece("core/bench", bench)
		_shade.contact(bench + Vector2(3, 21), 35, 0.2)
	for side in [-1, 1]:
		_shade.cast(_piece("south/" + season + "_urn", Vector2(URN.x * side, URN.y)), 19, 11)
	var arch := _piece("core/arch", ARCH)
	for side in [-1, 1]:
		_shade.cast_part(arch.texture, Rect2(2 if side < 0 else 91, 46, 25, 84), ARCH + Vector2(45 * side, 63))
		_shade.contact(ARCH + Vector2(45 * side, 63), 15)
	var glow := _piece_from_texture(PixelArt.get_light_texture(), PAVILION + Vector2(0, 2))
	glow.scale = Vector2(0.75, 0.75)
	glow.modulate = Color("#ffb95a70") if season == "dusk" else Color("#ffd98a48")
	var add := CanvasItemMaterial.new()
	add.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	glow.material = add
	_piece("flora/" + season + "_vine", ARCH + Vector2.UP * 20)


func _build_beds(season: String) -> void:
	for direction: String in BED_SIDES:
		var north := direction.begins_with("n")
		var path := ("flora/" if north else "south/") + season + "_" + direction
		var side: Vector2 = BED_SIDES[direction]
		var bed := Node2D.new()
		bed.position = BED_CENTER * side - Vector2(0, BED_LIFT[direction[0]])
		# The NW and SE troughs climb to the right (screen y falls), the other two descend.
		bed.transform.x.y = -BED_SHEAR[direction[0]] * side.x * side.y
		add_child(bed)
		# Darker copies behind give the stone its depth and fill out the flowers.
		var base := _plant(bed, path, Vector2(0, 7))
		base.modulate = Color("#a899a8")
		var back := _plant(bed, path, Vector2(0, -9))
		back.modulate = Color("#dde4dc")
		_plant(bed, path, Vector2.ZERO)
		_shade.cast_under(bed, base, 34)


func _build_fountain(second: bool) -> void:
	var fountain := _piece("core/fountain", Vector2.ZERO)
	fountain.material = Shade.rich_stone()
	_shade.cast(fountain, 40, 62)
	if second:
		for at in [Vector2(34, 6), Vector2(-36, 2), Vector2(14, 25), Vector2(-16, 22), Vector2(4, -43)]:
			var gleam := _piece("details/dusk_reflection", at)
			gleam.scale = Vector2.ONE * (0.8 if at.y < -40 else 1.35)
			_reflections.append(gleam)
	_ripples = Node2D.new()
	_ripples.draw.connect(_draw_ripples)
	add_child(_ripples)
	for at: Vector2 in STREAMS:
		var stream := _piece("fx/stream0", at)
		stream.scale = Vector2.ONE * STREAM_SCALE
		_streams.append(stream)
	_gem = _piece("details/wind_gem", Vector2(0, -81))


func _build_south(season: String) -> void:
	for side in [-1, 1]:
		var at := Vector2(PEGASUS.x * side, PEGASUS.y)
		_shade.cast(_piece("core/pegasus_left" if side < 0 else "core/pegasus_right", at), 47, 27)
		_glints.append(_piece("details/wing_glint", at + Vector2(27 * side, -40)))
		_shade.cast(_piece("south/" + season + "_urn", Vector2(62 * side, 278)), 19, 11)


func _build_services(season: String) -> void:
	var blooms: Texture2D = HdArt.sharp(ROOT + "south/" + season + "_urn.png", "maps")
	var vine: Texture2D = HdArt.sharp(ROOT + "flora/" + season + "_vine.png", "maps")
	for side in [-1, 1]:
		for at: Vector2 in EDGE_BLOOMS:
			_cut(blooms, BLOOM_REGION, at * Vector2(side, 1)).flip_h = side < 0
		for at: Vector2 in GARLANDS:
			_cut(vine, GARLAND_REGION, at * Vector2(side, 1)).flip_h = side > 0
			_cut(blooms, BLOOM_REGION, (at - Vector2(0, 30)) * Vector2(side, 1)).flip_h = side < 0
		_stand(blooms, Vector2(320 * side, 0) + SIDE_LAMP * Vector2(side, 1))
	_stand(blooms, Vector2(0, 320) + SOUTH_LAMP)
	if season == "dusk":
		_stand(blooms, Vector2(0, 256) + SOUTH_LAMP)
	for prop: String in SERVICE_PROPS:
		var piece := _piece("props/" + prop, SERVICE_PROPS[prop])
		_shade.cast(piece, piece.texture.get_height() * 0.5 - 3, piece.texture.get_width() * 0.4)
	_shade.cast(_piece_from_texture(HdArt.sharp("res://assets/props/crate_single.png", "maps"), CRATE), 13, 12)
	for side in [-1, 1]:
		_shade.contact(Vector2(256 * side, 6), 15)


func _stand(urn: Texture2D, lamp: Vector2) -> void:
	_cut(urn, STAND_REGION, lamp + LAMP_STAND)
	_shade.contact(lamp + LAMP_STAND + Vector2(0, 7), 11)


func _piece(path: String, at: Vector2) -> Sprite2D:
	return _piece_from_texture(HdArt.sharp(ROOT + path + ".png", "maps"), at)


func _piece_from_texture(texture: Texture2D, at: Vector2) -> Sprite2D:
	var piece := Sprite2D.new()
	piece.texture = texture
	piece.position = at
	add_child(piece)
	return piece


func _cut(texture: Texture2D, region: Rect2, at: Vector2) -> Sprite2D:
	var piece := _piece_from_texture(texture, at)
	piece.region_enabled = true
	piece.region_rect = region
	return piece


func _plant(bed: Node2D, path: String, at: Vector2) -> Sprite2D:
	var flowers := Sprite2D.new()
	flowers.texture = HdArt.sharp(ROOT + path + ".png", "maps")
	var pivot := flowers.texture.get_height() * 0.4
	flowers.position = at + Vector2(0, pivot)
	flowers.offset.y = -pivot
	bed.add_child(flowers)
	_flowers.append(flowers)
	return flowers


func set_effects_enabled(enabled: bool) -> void:
	set_process(enabled)
	_ripples.visible = enabled
	for group in [_butterflies, _petals, _motes, _glints]:
		for effect: Sprite2D in group:
			effect.visible = enabled


## Rings spreading where the four streams land.
func _draw_ripples() -> void:
	for i in STREAMS.size():
		var at: Vector2 = STREAMS[i] + Vector2(0, 19)
		for ring in 2:
			var u := fposmod(_time * 0.9 + i * 0.31 + ring * 0.5, 1.0)
			_ripples.draw_set_transform(at, 0.0, Vector2(1, 0.42))
			_ripples.draw_arc(Vector2.ZERO, 8 + 13 * u, 0, TAU, 20, Color(0.93, 1.0, 1.0, 0.8 * (1.0 - u)), 2.0)
	_ripples.draw_set_transform(Vector2.ZERO)


func _process(delta: float) -> void:
	_time += delta
	var t := _time
	_gem.position.y = -81 + 3 * sin(t * 1.9)
	_ripples.queue_redraw()
	for i in _reflections.size():
		_reflections[i].modulate.a = 0.78 + 0.22 * sin(t * 3.1 + i * 2)
		_reflections[i].offset.x = 3 * sin(t * 2.2 + i)
	for i in _streams.size():
		_streams[i].texture = _stream_frames[(int(t * 10) + i) % 4]
	for i in _flowers.size():
		_flowers[i].skew = 0.022 * sin(t * 2.1 + i / 3)
	for i in _butterflies.size():
		var phase := t * 1.3 + i * 2.7
		var insect := _butterflies[i]
		insect.texture = _wing_frames[(int(t * 13) + i) % 4]
		insect.position = BED_CENTER * (-1 if i == 0 else 1) * 1.12 + Vector2(22 * sin(phase), -22 + 12 * cos(phase * 1.7))
		insect.rotation = 0.4 * sin(phase * 1.5)
		_glints[i].modulate.a = pow(maxf(0.0, cos(t * 1.1 + i * PI)), 42.0)
	for i in _petals.size():
		var u := fposmod(t / 4.5 + i * 0.37, 1.0)
		var x := (-1 if i % 2 else 1) * (40 + 17 * sin(i + u * TAU))
		_petals[i].position = ARCH + Vector2(x, -48 + 116 * u)
		_petals[i].rotation = i + u * TAU
		_petals[i].modulate.a = sin(u * PI)
	for i in _motes.size():
		var u := fposmod(t / 3.8 + i * 0.63, 1.0)
		_motes[i].position = Vector2.from_angle(i * 2.4 + t * 0.05) * (127 + 22 * sin(i)) + Vector2.UP * 32 * u
		_motes[i].modulate.a = 0.78 * sin(u * PI)
