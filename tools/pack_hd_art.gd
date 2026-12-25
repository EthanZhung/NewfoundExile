extends SceneTree
## HD-ART-01 (DEC-386): small 2x pictures of tools/upscale_art.py <-> the game.
##
## --dump=<folder>  writes the pictures that PixelArt draws by code to <folder>/generated_1x/<key>.png
## --src=<folder>   packs every 2x picture into res://assets/hd/<path>.res; PixelArt.sharp() loads it and
##                  makes it report the normal size, so scale, offsets and collisions stay as they are
##
## godot --headless --path . --script res://tools/pack_hd_art.gd -- --src=<folder>

const GENERATED: Array[String] = ["slime_green", "slime_orange", "slime_purple", "slime_king_dungeon", "slime_king_sky"]
const OUT := "res://assets/hd/"

func _init() -> void:
	_run.call_deferred()

func _run() -> void:
	var art: Node = root.get_node("PixelArt")
	art.hd_art = {"maps": false, "monsters": false, "characters": false}
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--dump="):
			var folder := arg.substr(7).path_join("generated_1x")
			DirAccess.make_dir_recursive_absolute(folder)
			for key: String in GENERATED:
				(art.get_tex(key) as Texture2D).get_image().save_png(folder.path_join(key + ".png"))
		elif arg.begins_with("--src="):
			var src := arg.substr(6)
			var count := _pack(art, src, "")
			print("packed %d pictures" % count)
	quit(0)

func _pack(art: Node, src: String, folder: String) -> int:
	var count := 0
	for sub: String in DirAccess.get_directories_at(src.path_join(folder)):
		if sub != "generated_1x":
			count += _pack(art, src, folder.path_join(sub))
	for file: String in DirAccess.get_files_at(src.path_join(folder)):
		if not file.ends_with(".png"):
			continue
		var rel := folder.path_join(file)
		var img := Image.load_from_file(src.path_join(rel))
		var normal: Texture2D = art.get_tex(file.get_basename()) if folder == "generated" else load("res://assets/" + rel)
		if Vector2(img.get_size()) != normal.get_size() * 2.0:
			push_error("wrong size: %s" % rel)
			quit(1)
			return count
		var path := OUT + rel.get_basename() + ".res"
		DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(path.get_base_dir()))
		if ResourceSaver.save(ImageTexture.create_from_image(img), path, ResourceSaver.FLAG_COMPRESS) != OK:
			push_error("could not save %s" % path)
			quit(1)
			return count
		count += 1
	return count
