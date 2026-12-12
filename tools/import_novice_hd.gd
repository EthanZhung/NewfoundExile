extends SceneTree

# RETIRED: the source folder (初心者_高解析增高版) is no longer in the art library, so this
# stops without changing anything. Its output was replaced by assets/characters/v2.

const ArtPaths := preload("res://tools/art_paths.gd")
const SRC_SUBDIR := "初心者_高解析增高版"
const OUT_ROOT := "res://assets/characters"

const GENDERS := [
	{"src": "男性", "dst": "novice_hd_male"},
	{"src": "女性", "dst": "novice_hd_female"},
]

const ACTIONS := [
	{"src": "移動", "dst": "walk"},
	{"src": "跳躍", "dst": "jump"},
	{"src": "死亡", "dst": "die"},
]

const DIRS := [
	{"src": "S_南", "dst": "s"},
	{"src": "SW_西南", "dst": "sw"},
	{"src": "W_西", "dst": "w"},
	{"src": "NW_西北", "dst": "nw"},
	{"src": "N_北", "dst": "n"},
	{"src": "NE_東北", "dst": "ne"},
	{"src": "E_東", "dst": "e"},
	{"src": "SE_東南", "dst": "se"},
]

func _init() -> void:
	if not ArtPaths.check([SRC_SUBDIR]):
		quit(1)
		return
	var src_root := ArtPaths.root().path_join(SRC_SUBDIR)
	# Exact 1/6 downsample of 528x540 -> 88x90 using dead-center pixel sampling (x*6+3, y*6+3)
	# Preserves 100% razor-sharp pixel-art edges and exact ground anchor (264,456)/6 = (44,76)
	var out_w := 88
	var out_h := 90

	var prev := Image.create_empty(8 * out_w, 4 * out_h, false, Image.FORMAT_RGBA8)
	for py in range(prev.get_height()):
		for px in range(prev.get_width()):
			var ck := ((px / 8) + (py / 8)) % 2 == 0
			prev.set_pixel(px, py, Color(0.16, 0.19, 0.25, 1.0) if ck else Color(0.11, 0.13, 0.18, 1.0))

	var total := 0
	for gi in range(GENDERS.size()):
		var g = GENDERS[gi]
		var dst_dir: String = OUT_ROOT + "/" + g["dst"]
		DirAccess.make_dir_recursive_absolute(dst_dir)

		for a in ACTIONS:
			for di in range(DIRS.size()):
				var d = DIRS[di]
				for f in range(6):
					var src_path := "%s/%s/%s/%s/%02d.png" % [src_root, g["src"], a["src"], d["src"], f + 1]
					var src_img := Image.load_from_file(src_path)
					if src_img == null:
						push_error("Missing: " + src_path)
						continue
					var dst_img := Image.create_empty(out_w, out_h, false, Image.FORMAT_RGBA8)
					for y in range(out_h):
						var sy := mini(src_img.get_height() - 1, y * 6 + 3)
						for x in range(out_w):
							var sx := mini(src_img.get_width() - 1, x * 6 + 3)
							dst_img.set_pixel(x, y, src_img.get_pixel(sx, sy))
					var out_path := "%s/%s_%s_%d.png" % [dst_dir, a["dst"], d["dst"], f]
					dst_img.save_png(out_path)
					total += 1

					# Add frame 0 of walk & frame 2 of jump to preview sheet
					if a["dst"] == "walk" and f == 0:
						prev.blend_rect(dst_img, Rect2i(0, 0, out_w, out_h), Vector2i(di * out_w, (gi * 2) * out_h))
					elif a["dst"] == "jump" and f == 2:
						prev.blend_rect(dst_img, Rect2i(0, 0, out_w, out_h), Vector2i(di * out_w, (gi * 2 + 1) * out_h))

	prev.save_png(ArtPaths.preview_dir() + "/preview_novice_hd.png")
	print("Imported %d high-res 8-dir Novice frames (88x90, anchor 44,76)" % total)
	quit(0)
