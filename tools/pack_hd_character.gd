extends SceneTree
## Packs the 2x frames written by tools/import_hd_character.py into
## res://assets/characters/v2_hd/warrior/<set>/sprite_frames.res (HD-CHAR-01, DEC-382).
##
## Animation names, order, speed, loop and frame times are copied from the normal set. Every
## picture has twice the pixels. PixelArt makes it report the normal size after loading, so scale,
## offsets, hit boxes, shadows and hand anchors need no change (the override is not kept in the file).
##
## godot --headless --path . --script res://tools/pack_hd_character.gd -- --src=<folder>

const NORMAL := "res://assets/characters/v2/warrior/%s/sprite_frames.tres"
const OUT := "res://assets/characters/v2_hd/warrior/%s"
const SETS := ["male_sword", "male_sword_combo", "male_sword_slam", "male_sword_sweep", "male_sword_whirl"]

func _init() -> void:
	var src := ""
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--src="):
			src = arg.substr(6)
	for set_name: String in SETS:
		if not _pack(src, set_name):
			quit(1)
			return
	print("DONE")
	quit(0)

func _pack(src: String, set_name: String) -> bool:
	var normal := load(NORMAL % set_name) as SpriteFrames
	var out := SpriteFrames.new()
	out.remove_animation("default")
	var made := {}
	for anim: StringName in normal.get_animation_names():
		out.add_animation(anim)
		out.set_animation_loop(anim, normal.get_animation_loop(anim))
		out.set_animation_speed(anim, normal.get_animation_speed(anim))
		for i in range(normal.get_frame_count(anim)):
			var tex := normal.get_frame_texture(anim, i)
			var rel := tex.resource_path.trim_prefix("res://assets/characters/v2/warrior/")
			if not made.has(rel):
				var img := Image.load_from_file(src.path_join(rel))
				if img == null or Vector2(img.get_size()) != tex.get_size() * 2.0:
					push_error("missing or wrong size: %s" % rel)
					return false
				made[rel] = ImageTexture.create_from_image(img)
				made[rel].set_meta("normal_picture", tex.resource_path) # fist_overlay.gd measures on it
			out.add_frame(anim, made[rel], normal.get_frame_duration(anim, i))
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT % set_name))
	var path := (OUT % set_name) + "/sprite_frames.res"
	if ResourceSaver.save(out, path, ResourceSaver.FLAG_COMPRESS) != OK:
		push_error("could not save %s" % path)
		return false
	print("%s: %d pictures" % [path, made.size()])
	return true
