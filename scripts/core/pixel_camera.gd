extends Camera2D

## Player camera that keeps pixel art sharp (DEC-350).
## The zoom is picked so that zoom x window stretch is a whole number: every art pixel covers the
## same number of screen pixels. 1280x720 shows 2x, 1920x1080 shows 3x; both use zoom 3.0.
## With 2D pixel snap on, the renderer rounds every node's position to whole units of its parent:
## the player to whole world units (2-3 screen px), the camera scroll to whole screen px. Rounded
## apart, the player would shake by 1-2 px while walking. So every drawn frame the camera sits on the
## whole world unit under the player's drawn (interpolated) position, plus a smoothing lag that is
## also whole units: the player always lands on the same screen pixel. While the lag grows or
## shrinks the camera never steps back against the way the view is moving, so the ground does not
## hitch either.

## Art-to-design-pixel zoom the game was tuned for (DEC-342). The real zoom is rounded from it.
const BASE_ZOOM := 2.8
const SMOOTHING_SPEED := 9.0
## A jump longer than this in one physics tick is a teleport: the camera snaps instead of gliding.
const TELEPORT_PX := 96.0
## Windows below 480x270 (and the 64x64 headless test window) stop at this zoom instead of
## zooming in further to keep 1x.
const MAX_ZOOM := 4.0

## Where the smoothed view centre trails the player, in world units (not rounded), at the last two
## physics ticks; drawn in between like the player.
var _prev_lag := Vector2.ZERO
var _lag := Vector2.ZERO
## Player position at the last two physics ticks; it is drawn in between.
var _prev_target := Vector2.INF
var _last_target := Vector2.INF
## Smoothed view centre and placed camera position of the last drawn frame.
var _last_centre := Vector2.INF
var _placed := Vector2.INF

## Zoom that turns `base_zoom` into a whole-number scale on screen for this window stretch.
static func integer_zoom(base_zoom: float, stretch: float) -> float:
	return minf(MAX_ZOOM, maxf(1.0, roundf(base_zoom * stretch)) / stretch)

## Window stretch of `viewport` (1.0 at the 1920x1080 design size, 2/3 at 1280x720).
static func stretch_of(viewport: Viewport) -> float:
	var s := viewport.get_stretch_transform().get_scale().x
	return s if s > 0.0 else 1.0

## Zoom used for drawing world text sharp: the active camera's, or the one it would pick.
static func zoom_for(node: Node) -> float:
	if not node.is_inside_tree():
		return integer_zoom(BASE_ZOOM, 1.0)
	var viewport := node.get_viewport()
	var cam := viewport.get_camera_2d()
	if cam != null:
		return cam.zoom.x
	return integer_zoom(BASE_ZOOM, stretch_of(viewport))

## Draws a world-space Control at `zoom` and shrinks it back, so its text is not magnified.
## `shown_scale` is the size it should appear at in world units (its old `scale`).
static func sharpen_control(control: Control, shown_scale: float, zoom: float) -> void:
	var k := shown_scale * zoom
	control.scale = Vector2.ONE / zoom
	control.custom_minimum_size *= k
	var style := control.get_theme_stylebox("panel") as StyleBoxFlat
	if style != null:
		for side: int in [SIDE_LEFT, SIDE_TOP, SIDE_RIGHT, SIDE_BOTTOM]:
			style.set_border_width(side, roundi(style.get_border_width(side) * k))
			if style.get_content_margin(side) >= 0.0:
				style.set_content_margin(side, style.get_content_margin(side) * k)
		for corner: int in [CORNER_TOP_LEFT, CORNER_TOP_RIGHT, CORNER_BOTTOM_RIGHT, CORNER_BOTTOM_LEFT]:
			style.set_corner_radius(corner, roundi(style.get_corner_radius(corner) * k))
	for child: Node in control.get_children():
		if child is Label:
			var label := child as Label
			label.add_theme_font_size_override("font_size", roundi(label.get_theme_font_size("font_size") * k))
			if label.has_theme_constant_override("outline_size"):
				label.add_theme_constant_override("outline_size", roundi(label.get_theme_constant("outline_size") * k))

func _ready() -> void:
	position_smoothing_enabled = false
	top_level = true
	# Placed by hand every drawn frame from the player's interpolated position.
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	process_physics_priority = 100 # after the player moved this tick
	get_viewport().size_changed.connect(fit_zoom)
	fit_zoom()
	snap_to_player()

func fit_zoom() -> void:
	var z := integer_zoom(BASE_ZOOM, stretch_of(get_viewport()))
	zoom = Vector2(z, z)

## Screen pixels per world unit right now.
func screen_scale() -> float:
	return zoom.x * stretch_of(get_viewport())

func _physics_process(delta: float) -> void:
	var target_node := get_parent() as Node2D
	if target_node == null:
		return
	var target := target_node.global_position
	if not _last_target.is_finite() or target.distance_to(_last_target) > TELEPORT_PX:
		snap_to_player()
		return
	_prev_lag = _lag
	# Same curve as Camera2D smoothing: close a fixed share of the gap every tick.
	_lag -= target - _last_target
	_lag *= 1.0 - minf(1.0, SMOOTHING_SPEED * delta)
	_prev_target = _last_target
	_last_target = target
	_place()

## Centres the view on the player at once. Camera2D.reset_smoothing() does nothing here, since the
## smoothing is our own; Player.teleport_to() reaches this through reset_physics_interpolation().
func snap_to_player() -> void:
	var target_node := get_parent() as Node2D
	if target_node == null:
		return
	_lag = Vector2.ZERO
	_prev_lag = Vector2.ZERO
	_prev_target = target_node.global_position
	_last_target = _prev_target
	_placed = Vector2.INF
	_place()

func _notification(what: int) -> void:
	if what == NOTIFICATION_RESET_PHYSICS_INTERPOLATION and is_inside_tree():
		snap_to_player()

func _process(_delta: float) -> void:
	_place()

func _place() -> void:
	if not _last_target.is_finite():
		return
	var f := Engine.get_physics_interpolation_fraction()
	var drawn := _prev_target.lerp(_last_target, f)
	var lag := _prev_lag.lerp(_lag, f)
	var centre := drawn + lag
	var at := drawn.round() + lag.round()
	if _placed.is_finite():
		var heading := centre - _last_centre
		for axis in 2:
			if (at[axis] - _placed[axis]) * heading[axis] < 0.0:
				at[axis] = _placed[axis]
	_last_centre = centre
	_placed = at
	global_position = at
	force_update_scroll() # this frame, not the next one
