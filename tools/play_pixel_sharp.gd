extends "res://tools/play_warrior.gd"
## Same playground as play_warrior.gd (same options and keys) for checking that the picture is sharp
## (DEC-350): the art is shown at a whole-number scale and walking does not shake by 1 px. Own save
## files (user://playtest_pixel_sharp.json). Started by play_pixel_sharp.cmd (1280x720 window) and
## play_pixel_sharp_1080.cmd (full screen, 1920x1080 on a 1080p monitor); --window=WxH picks any size.
## F11 toggles full screen; every window size change shows the camera zoom and the on-screen scale.

const Capture = preload("res://tools/capture_pixel_sharp.gd")

var _window := "1280x720"
var _shown_size := Vector2i.ZERO

func _init() -> void:
	_save_tag = "pixel_sharp"
	_hint = "F11 全螢幕　走動看畫面是否抖動　Q/W/R 打怪看傷害數字"
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--window="):
			_window = arg.substr(9)

func _process(delta: float) -> bool:
	if is_instance_valid(_player) and _window != "":
		var spec := _window
		_window = ""
		Capture.set_window(root, spec)
	if is_instance_valid(_player) and root.size != _shown_size:
		_shown_size = root.size
		var cam := _player.get_node_or_null("Camera2D") as Camera2D
		if cam != null and cam.has_method("screen_scale"):
			var text := "視窗 %dx%d　鏡頭 zoom %.2f　畫面 %.2f 倍" % [root.size.x, root.size.y, cam.zoom.x, float(cam.call("screen_scale"))]
			print("PIXEL_SHARP ", text)
			_say(text)
	return super._process(delta)
