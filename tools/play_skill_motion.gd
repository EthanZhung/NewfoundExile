extends "res://tools/play_warrior.gd"
## MOTION-1 playground: the warrior (躍擊 lifts and lands with a shake) and the ninja (雙重打擊
## steps in twice) in sky_city, next to a walkway edge over open sky, with walls in the town.
## Own save files (user://playtest_skill_motion*.json). Started by play_skill_motion.cmd.
##   godot --path . --script res://tools/play_skill_motion.gd [-- --job=ninja --gender=female --scene=dungeon]
## Keys: F9 = warrior / ninja, F10 = back to the walkway edge, F6 = 16 monsters around you,
## F7 = male / female, F8 = cannot die.

const HINTS := {
	"warrior": "E 躍擊（騰空＋落地震動）　Q 橫掃　R 震地",
	"ninja": "Q 雙重打擊（兩段小步前衝）　W 分身斬　R 閃現打擊",
}

func _init() -> void:
	_scene = "sky_city"
	_save_tag = "skill_motion"

func _initialize() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg == "--job=ninja":
			_job = "ninja"
	_hint = HINTS[_job]
	super._initialize()
	create_timer(2.2).timeout.connect(_to_edge)

func _process(delta: float) -> bool:
	if not is_instance_valid(_player):
		return false
	if _pressed(KEY_F9):
		_job = "ninja" if _job == "warrior" else "warrior"
		_hint = HINTS[_job]
		_player.call("set_character", _job, _gender)
		_give_skills()
		_say(_hint)
	if _pressed(KEY_F10):
		_to_edge()
	return super._process(delta)

## Two cells in from the east end of the sky walkway nearest the spawn: dash east to try the edge.
func _to_edge() -> void:
	if not is_instance_valid(_world):
		return
	var cells: Dictionary = _world.get("sky_walkable_cells")
	var spawn: Vector2i = _world.call("world_to_tile", _world.call("get_spawn_world_pos"))
	var best := Vector2i(-999, -999)
	for c: Vector2i in cells.keys():
		if cells.has(c + Vector2i(1, 0)) or bool(_world.call("has_wall", c + Vector2i(1, 0))):
			continue
		if not bool(_world.call("is_cell_walkable_for_bot", c - Vector2i(2, 0))):
			continue
		if best.x == -999 or Vector2(c - spawn).length() < Vector2(best - spawn).length():
			best = c
	if best.x == -999:
		return
	_player.call("teleport_to", _world.call("tile_to_world", best - Vector2i(2, 0)))
	print("PLAY at the walkway edge: cell %s, open sky east of %s" % [str(best - Vector2i(2, 0)), str(best)])
	_say(_hint + "　面向東邊衝刺可測浮橋邊緣　F9 劍士／忍者　F10 回到這裡　F6 召喚怪物")
