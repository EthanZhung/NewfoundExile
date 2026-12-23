extends "res://tools/play_warrior.gd"

var _overview: Camera2D


func _init() -> void:
	_scene = "sky_city"
	_save_tag = "sky_garden_%d" % Time.get_ticks_usec()
	_hint = "皇家花園試玩　F5 切換雙城　F9 全景　F7 切換性別　靠近北側長椅按互動鍵坐下"


func _process(delta: float) -> bool:
	if is_instance_valid(_player) and _pressed(KEY_F5):
		var next := "sky_city_2" if _world.current_scene == "sky_city" else "sky_city"
		current_scene.call("switch_scene", next)
		_say(_hint)
		print("PLAY garden: ", _world.current_scene)
	if is_instance_valid(_player) and _pressed(KEY_F9):
		if _overview and _overview.is_current():
			_player.get_node("Camera2D").make_current()
		elif _world.current_scene in ["sky_city", "sky_city_2"]:
			if not _overview:
				_overview = Camera2D.new()
				current_scene.add_child(_overview)
			_overview.position = _world.tile_to_world(_world.CORE_TILE)
			_overview.zoom = Vector2.ONE * root.get_visible_rect().size.y / 1100.0
			_overview.make_current()
	if _overview and _overview.is_current() and _world.current_scene not in ["sky_city", "sky_city_2"]:
		_player.get_node("Camera2D").make_current()
	return super._process(delta)
