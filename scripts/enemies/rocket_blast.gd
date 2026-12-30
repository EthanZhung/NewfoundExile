extends Node2D

## The explosion of a rocket: six frames. Only a picture, the rocket deals the damage.

const SHEET := preload("res://assets/enemies/effects/rocket_blast.png")
const FRAME_MS: Array[int] = [45, 70, 80, 90, 100, 120]
## Where the centre of the blast is in a frame, and how much of its width the fireball fills.
const CENTRE := Vector2(0.5, 0.625)
const FILL := 0.65

var _radius := 40.0
var _age := 0.0
var _picture: Sprite2D

func setup(at: Vector2, radius: float) -> void:
	position = at
	_radius = radius

func _ready() -> void:
	add_to_group("projectiles") # cleared together with the shots
	z_as_relative = false
	z_index = 12
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	var unshaded := CanvasItemMaterial.new()
	unshaded.light_mode = CanvasItemMaterial.LIGHT_MODE_UNSHADED
	var side := SHEET.get_width() / float(FRAME_MS.size())
	_picture = Sprite2D.new()
	_picture.texture = SHEET
	_picture.hframes = FRAME_MS.size()
	_picture.material = unshaded
	_picture.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	_picture.scale = Vector2.ONE * (_radius * 2.0 / (side * FILL))
	_picture.offset = (Vector2(0.5, 0.5) - CENTRE) * side
	add_child(_picture)

func _process(delta: float) -> void:
	_age += delta * 1000.0
	var left := _age
	for i in range(FRAME_MS.size()):
		if left < FRAME_MS[i]:
			_picture.frame = i
			return
		left -= FRAME_MS[i]
	queue_free()
