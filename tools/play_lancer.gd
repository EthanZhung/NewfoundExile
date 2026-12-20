extends "res://tools/play_warrior.gd"
## Same playground as play_warrior.gd (same options and keys), as a Lv.100 fourth-job lancer with its
## own save files. Started by play_lancer_skills_polish.cmd.

func _init() -> void:
	_job = "lancer"
	_hint = "Q 突刺　W 霸王槍　E 龍捲風　R 槍連擊（再按 R 停止）"
