extends SceneTree
## Packs the 2x monster sheets of tools/import_hd_monsters.py into
## res://assets/enemies/wild_hd/<id>.res (HD-MON-01, DEC-386). EnemyData.sheet() makes them report the
## normal size after loading, so cells, feet, hit boxes and muzzles in enemy_clips.json stay valid.
##
## godot --headless --path . --script res://tools/pack_hd_monsters.gd -- --src=<folder>

const NORMAL := "res://assets/enemies/wild/%s.png"
const OUT := "res://assets/enemies/wild_hd"

func _init() -> void:
	var src := ""
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--src="):
			src = arg.substr(6)
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT))
	for file: String in DirAccess.get_files_at(src):
		if not file.ends_with(".png"):
			continue
		var id := file.get_basename()
		var img := Image.load_from_file(src.path_join(file))
		if Vector2(img.get_size()) != (load(NORMAL % id) as Texture2D).get_size() * 2.0:
			push_error("wrong size: %s" % file)
			quit(1)
			return
		if ResourceSaver.save(ImageTexture.create_from_image(img), "%s/%s.res" % [OUT, id], ResourceSaver.FLAG_COMPRESS) != OK:
			push_error("could not save %s" % id)
			quit(1)
			return
		print("%s %s" % [id, img.get_size()])
	print("DONE")
	quit(0)
