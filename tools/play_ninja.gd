extends "res://tools/play_warrior.gd"
## Same playground as play_warrior.gd (same options and keys), as a Lv.100 fourth-job ninja with its
## own save files. Started by play_ninja.cmd.

func _init() -> void:
	_job = "ninja"
	_hint = "Q 雙重打擊　W 分身斬　E 連鎖手里劍　R 閃現打擊"
