extends SceneTree
## Writes the 220x198 pictures of a packed high-definition set (assets/characters/v2_hd) as PNG,
## for tools/compose_held_weapon.py. Reads only; give an output folder outside the project.
##   godot --headless --path . --script res://tools/export_hd_frames.gd -- --set=warrior/male --anims=die_e --out=<folder>

const SCALE := 2 # the packed sheet has twice the pixels its regions are written in (tools/pack_hd_character.gd)

func _init() -> void:
	var opt := {"set": "", "anims": "", "out": ""}
	for arg in OS.get_cmdline_user_args():
		var pair := arg.trim_prefix("--").split("=", true, 1)
		if pair.size() == 2:
			opt[pair[0]] = pair[1]
	var frames := load("res://assets/characters/v2_hd/%s/sprite_frames.res" % opt["set"]) as SpriteFrames
	if frames == null or opt["out"] == "":
		push_error("[FAIL] need --set, --anims and --out")
		quit(1)
		return
	DirAccess.make_dir_recursive_absolute(opt["out"])
	for anim in String(opt["anims"]).split(","):
		if not frames.has_animation(anim):
			push_error("[FAIL] no animation %s" % anim)
			quit(1)
			return
		for f in frames.get_frame_count(anim):
			var tex := frames.get_frame_texture(anim, f) as AtlasTexture
			var sheet := tex.atlas.get_image()
			if sheet.is_compressed():
				sheet.decompress()
			sheet.convert(Image.FORMAT_RGBA8)
			var size := Vector2i(tex.get_size()) * SCALE
			var out := Image.create(size.x, size.y, false, Image.FORMAT_RGBA8)
			out.blit_rect(sheet, Rect2i(tex.region.position * SCALE, tex.region.size * SCALE), Vector2i(tex.margin.position * SCALE))
			out.save_png("%s/%s_%d.png" % [opt["out"], anim, f])
	quit()
