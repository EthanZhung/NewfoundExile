extends "res://tools/play_warrior.gd"
## Same playground as play_warrior.gd, as a Lv.100 fourth-job lancer, to try the lancer's motion
## timeline (DEC-355). Own save files (user://playtest_lancer_motion*.json). Started by
## play_lancer_motion.cmd.

func _init() -> void:
	_job = "lancer"
	_save_tag = "lancer_motion"
	_hint = "Q 突刺（前衝）　W 霸王槍（兩段蓄力）　E 龍捲風（召風飄浮）　R 槍連擊（再按 R 停止）"
