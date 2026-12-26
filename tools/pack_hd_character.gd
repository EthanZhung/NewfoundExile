extends SceneTree
## Packs 2x frames (tools/import_hd_character.py) into
## res://assets/characters/v2_hd/<job>/<set>/sprite_frames.res (HD-CHAR-01, DEC-386).
##
## Animation names, order, speed, loop and frame times are copied from the normal set. Every
## picture has twice the pixels and is cut to the figure, which saves two thirds of the video memory;
## an AtlasTexture around it gives back the empty margin. PixelArt makes the picture report the normal
## size after loading, so scale, offsets, hit boxes, shadows and hand anchors need no change (the
## override is not kept in the file). A frame without a 2x picture stops the set.
##
## godot --headless --path . --script res://tools/pack_hd_character.gd -- --src=<folder> [--only=<job>/<set>]

const NORMAL := "res://assets/characters/v2/"
const OUT := "res://assets/characters/v2_hd/"

func _init() -> void:
	var src := ""
	var only := ""
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--src="):
			src = arg.substr(6)
		elif arg.begins_with("--only="):
			only = arg.substr(7)
	var failed := 0
	for job: String in DirAccess.get_directories_at(NORMAL):
		for set_name: String in DirAccess.get_directories_at(NORMAL + job):
			var rel := "%s/%s" % [job, set_name]
			if (only == "" or only == rel) and ResourceLoader.exists("%s%s/sprite_frames.tres" % [NORMAL, rel]):
				failed += 0 if _pack(src, rel) else 1
	print("DONE, %d sets skipped" % failed)
	quit(0 if failed == 0 or only == "" else 1)

func _pack(src: String, rel_set: String) -> bool:
	var normal := load("%s%s/sprite_frames.tres" % [NORMAL, rel_set]) as SpriteFrames
	var out := SpriteFrames.new()
	out.remove_animation("default")
	var made := {}
	var pictures := {}
	for anim: StringName in normal.get_animation_names():
		out.add_animation(anim)
		out.set_animation_loop(anim, normal.get_animation_loop(anim))
		out.set_animation_speed(anim, normal.get_animation_speed(anim))
		for i in range(normal.get_frame_count(anim)):
			var tex := normal.get_frame_texture(anim, i)
			var on_sheet := tex as AtlasTexture # the druid's motions and casts are sheets
			var sheet := on_sheet.atlas.resource_path if on_sheet != null else tex.resource_path
			var region := on_sheet.region if on_sheet != null else Rect2()
			var rel := sheet.trim_prefix(NORMAL)
			var file := src.path_join(rel)
			if on_sheet != null:
				rel += str(region)
			if not made.has(rel):
				if not pictures.has(file):
					pictures[file] = Image.load_from_file(file) if FileAccess.file_exists(file) else null
				var img: Image = pictures[file]
				if on_sheet != null and img != null:
					img = img.get_region(Rect2i(region.position * 2.0, region.size * 2.0))
				if img == null or Vector2(img.get_size()) != tex.get_size() * 2.0:
					print("SKIPPED %s: no 2x picture for %s" % [rel_set, rel])
					return false
				made[rel] = _cut(img, tex.get_size(), sheet, region)
			out.add_frame(anim, made[rel], normal.get_frame_duration(anim, i))
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT + rel_set))
	var path := "%s%s/sprite_frames.res" % [OUT, rel_set]
	if ResourceSaver.save(out, path, ResourceSaver.FLAG_COMPRESS) != OK:
		push_error("could not save %s" % path)
		return false
	print("%s: %d pictures" % [path, made.size()])
	return true

## The figure with one empty normal pixel around it, on whole normal pixels.
func _cut(img: Image, size: Vector2, normal: String, normal_region: Rect2) -> AtlasTexture:
	var used := Rect2(img.get_used_rect())
	var from := ((used.position / 2.0).floor() - Vector2.ONE).max(Vector2.ZERO)
	var to := ((used.end / 2.0).ceil() + Vector2.ONE).min(size)
	var framed := AtlasTexture.new()
	framed.atlas = ImageTexture.create_from_image(img.get_region(Rect2i(from * 2.0, (to - from) * 2.0)))
	framed.region = Rect2(Vector2.ZERO, to - from)
	framed.margin = Rect2(from, size - (to - from))
	framed.set_meta("normal_picture", normal) # fist_overlay.gd measures on it
	if normal_region.has_area():
		framed.set_meta("normal_region", normal_region)
	return framed
