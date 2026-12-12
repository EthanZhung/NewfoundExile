extends SceneTree

# RETIRED: the source sheet (初心者.png) is no longer in the art library, so this stops
# without changing anything. The novice sheet was replaced by assets/characters/v2, and the
# dungeon tiles and props now come from import_all_assets.gd (-- --dungeon-only).

const ArtPaths := preload("res://tools/art_paths.gd")

const OUT_ROOT := "res://assets"

const ROW_NAMES: Array[String] = [
	"down_idle", "down_walk", "down_run", "down_attack", "down_hurt", "down_die",
	"up_idle", "up_walk", "up_run", "up_attack", "up_hurt", "up_die",
	"side_idle", "side_walk", "side_run", "side_attack", "side_hurt", "side_die"
]

var _src_dir := ArtPaths.root()

func _init() -> void:
	if not ArtPaths.check(["初心者.png"]):
		quit(1)
		return
	DirAccess.make_dir_recursive_absolute(OUT_ROOT + "/characters/novice_male")
	DirAccess.make_dir_recursive_absolute(OUT_ROOT + "/characters/novice_female")
	DirAccess.make_dir_recursive_absolute(OUT_ROOT + "/tiles")
	DirAccess.make_dir_recursive_absolute(OUT_ROOT + "/props")

	_slice_novice()
	_process_tiles_and_props()
	print("ALL ASSETS SLICED AND NORMALIZED SUCCESSFULLY!")
	quit()

func _slice_novice() -> void:
	var img := Image.load_from_file(_src_dir + "/初心者.png")
	if img == null:
		push_error("Failed to load 初心者.png")
		return
	var h := img.get_height()
	var canvas_w := 64
	var canvas_h := 64

	# Preview sheet: 18 rows x 16 cols (male cols 0..7, female cols 8..15)
	var prev := Image.create_empty(16 * canvas_w, 18 * canvas_h, false, Image.FORMAT_RGBA8)
	for py in range(prev.get_height()):
		for px in range(prev.get_width()):
			var checker := ((px / 8) + (py / 8)) % 2 == 0
			prev.set_pixel(px, py, Color(0.16, 0.19, 0.25, 1.0) if checker else Color(0.11, 0.13, 0.18, 1.0))

	var sides := [
		{"name": "novice_male", "x0": 200, "x1": 700, "prev_col_offset": 0},
		{"name": "novice_female", "x0": 770, "x1": 1340, "prev_col_offset": 8}
	]

	for side in sides:
		var out_dir: String = OUT_ROOT + "/characters/" + side["name"]
		var x0: int = side["x0"]
		var x1: int = side["x1"]
		var col_off: int = side["prev_col_offset"]

		# Compute approximate row split lines first
		var row_counts: Array[int] = []
		row_counts.resize(h)
		for y in range(h):
			var c := 0
			for x in range(x0, x1):
				if img.get_pixel(x, y).a > 0.3:
					c += 1
			row_counts[y] = c

		var approx_splits: Array[int] = [0]
		for r in range(1, 20):
			var approx := int(round(3.0 + r * 50.8))
			var best_y := approx
			var best_c := 999999
			for dy in range(-8, 9):
				var yy := clampi(approx + dy, 0, h - 1)
				if row_counts[yy] < best_c:
					best_c = row_counts[yy]
					best_y = yy
			approx_splits.append(best_y)
		approx_splits.append(h)

		var total_frames := 0
		for r in range(18):
			var ry0 := approx_splits[r]
			var ry1 := approx_splits[r + 1]
			# Find horizontal frame segments using core vertical slice
			var core_y0 := clampi(ry0 + 6, 0, h - 1)
			var core_y1 := clampi(ry1 - 6, core_y0 + 1, h - 1)
			var frames_x: Array = []
			var in_f := false
			var fs := 0
			for x in range(x0, x1):
				var cnt := 0
				for y in range(core_y0, core_y1 + 1):
					if img.get_pixel(x, y).a > 0.25:
						cnt += 1
				var has := cnt > 2
				if has and not in_f:
					fs = x
					in_f = true
				elif not has and in_f:
					if x - fs >= 14:
						frames_x.append([fs, x - 1])
					in_f = false
			if in_f and x1 - fs >= 14:
				frames_x.append([fs, x1 - 1])

			var anim_name: String = ROW_NAMES[r]
			for fi in range(frames_x.size()):
				var fx0: int = maxi(x0, frames_x[fi][0] - 2)
				var fx1: int = mini(x1 - 1, frames_x[fi][1] + 2)

				# Refine top & bottom split locally for THIS frame only (prevents clipping tall hair/ponytail!)
				var local_y0 := ry0
				if r > 0:
					var best_top := ry0
					var best_top_c := 999999
					for dy in range(-8, 9):
						var yy := clampi(ry0 + dy, 0, h - 1)
						var c := 0
						for x in range(fx0, fx1 + 1):
							if img.get_pixel(x, yy).a > 0.25:
								c += 1
						if c < best_top_c or (c == best_top_c and abs(dy) < abs(best_top - ry0)):
							best_top_c = c
							best_top = yy
					local_y0 = best_top

				var local_y1 := ry1
				if r < 19:
					var best_bot := ry1
					var best_bot_c := 999999
					for dy in range(-8, 9):
						var yy := clampi(ry1 + dy, 0, h - 1)
						var c := 0
						for x in range(fx0, fx1 + 1):
							if img.get_pixel(x, yy).a > 0.25:
								c += 1
						if c < best_bot_c or (c == best_bot_c and abs(dy) < abs(best_bot - ry1)):
							best_bot_c = c
							best_bot = yy
					local_y1 = best_bot

				# Tight crop inside [fx0..fx1, local_y0..local_y1]
				var minx := fx1; var maxx := fx0; var miny := local_y1; var maxy := local_y0
				var found := false
				for y in range(local_y0, local_y1):
					for x in range(fx0, fx1 + 1):
						if img.get_pixel(x, y).a > 0.12:
							minx = mini(minx, x); maxx = maxi(maxx, x)
							miny = mini(miny, y); maxy = maxi(maxy, y)
							found = true
				if not found:
					continue

				var cw := maxx - minx + 1
				var ch := maxy - miny + 1
				var out_img := Image.create_empty(canvas_w, canvas_h, false, Image.FORMAT_RGBA8)
				out_img.fill(Color(0, 0, 0, 0))
				# Center horizontally, align feet to y = canvas_h - 4
				var dst_x := (canvas_w - cw) / 2
				var dst_y := (canvas_h - 4) - ch
				if dst_y < 0:
					dst_y = 0
				out_img.blit_rect(img, Rect2i(minx, miny, cw, ch), Vector2i(dst_x, dst_y))
				var save_path := "%s/%s_%d.png" % [out_dir, anim_name, fi]
				out_img.save_png(save_path)
				total_frames += 1

				if fi < 8:
					prev.blend_rect(out_img, Rect2i(0, 0, canvas_w, canvas_h), Vector2i((col_off + fi) * canvas_w, r * canvas_h))
		print("Sliced %s: %d frames" % [side["name"], total_frames])

	prev.save_png(ArtPaths.preview_dir() + "/preview_novice.png")
	print("Saved preview_novice.png")

func _trim_opaque_interior(img: Image, pad_in: int = 2) -> Image:
	# Crop out transparent outer margin, then inset slightly to ensure full-bleed seamless tile
	var w := img.get_width()
	var h := img.get_height()
	var minx := w; var maxx := 0; var miny := h; var maxy := 0
	for y in range(h):
		for x in range(w):
			if img.get_pixel(x, y).a > 0.85:
				minx = mini(minx, x); maxx = maxi(maxx, x)
				miny = mini(miny, y); maxy = maxi(maxy, y)
	if maxx <= minx or maxy <= miny:
		return img.duplicate()
	var x0 := mini(minx + pad_in, maxx)
	var y0 := mini(miny + pad_in, maxy)
	var cw := maxi(8, maxx - minx + 1 - pad_in * 2)
	var ch := maxi(8, maxy - miny + 1 - pad_in * 2)
	var sub := Image.create_empty(cw, ch, false, Image.FORMAT_RGBA8)
	sub.blit_rect(img, Rect2i(x0, y0, cw, ch), Vector2i.ZERO)
	return sub

func _make_tile_32(src_file: String, dst_name: String, pad_in: int = 2) -> Image:
	var img := Image.load_from_file(_src_dir + "/" + src_file)
	if img == null:
		push_error("Missing tile: " + src_file)
		return null
	var trimmed := _trim_opaque_interior(img, pad_in)
	trimmed.resize(32, 32, Image.INTERPOLATE_LANCZOS)
	# Force full opacity on floor/wall tiles so zero seams show
	for y in range(32):
		for x in range(32):
			var c := trimmed.get_pixel(x, y)
			if c.a < 1.0:
				trimmed.set_pixel(x, y, Color(c.r, c.g, c.b, 1.0))
	trimmed.save_png(OUT_ROOT + "/tiles/" + dst_name)
	return trimmed

func _make_prop_scaled(src_file: String, dst_name: String, scale_f: float, canvas_size: Vector2i = Vector2i.ZERO) -> Image:
	var img := Image.load_from_file(_src_dir + "/" + src_file)
	if img == null:
		push_error("Missing prop: " + src_file)
		return null
	var nw := maxi(8, int(round(img.get_width() * scale_f)))
	var nh := maxi(8, int(round(img.get_height() * scale_f)))
	img.resize(nw, nh, Image.INTERPOLATE_LANCZOS)
	var out_img: Image = img
	if canvas_size != Vector2i.ZERO:
		out_img = Image.create_empty(canvas_size.x, canvas_size.y, false, Image.FORMAT_RGBA8)
		out_img.fill(Color(0, 0, 0, 0))
		var dx := (canvas_size.x - nw) / 2
		var dy := canvas_size.y - nh - 2
		out_img.blit_rect(img, Rect2i(0, 0, nw, nh), Vector2i(maxi(0, dx), maxi(0, dy)))
	out_img.save_png(OUT_ROOT + "/props/" + dst_name)
	return out_img

func _process_tiles_and_props() -> void:
	var tiles_list := [
		["01_石地板_素面.png", "floor_stone_0.png", 2],
		["02_石地板_角落青苔.png", "floor_stone_1.png", 2],
		["03_石地板_裂紋青苔.png", "floor_stone_2.png", 2],
		["04_石地板_碎石紋.png", "floor_stone_3.png", 2],
		["05_石地板_菱形浮雕.png", "floor_stone_rune.png", 2],
		["06_土地板_細礫.png", "floor_dirt_0.png", 2],
		["07_土地板_碎石.png", "floor_dirt_1.png", 2],
		["08_土地板_粗石.png", "floor_dirt_2.png", 2],
		["09_土地板_零星青苔.png", "floor_grass_0.png", 2],
		["10_土地板_斑駁青苔.png", "floor_grass_1.png", 2],
		["11_水域_水面.png", "floor_water.png", 2],
		["17_石牆_上排短牆一.png", "wall_stone_0.png", 3],
		["20_石牆_上排短牆二.png", "wall_stone_1.png", 3],
		["23_石牆_下排短牆一.png", "wall_stone_2.png", 3],
		["24_石牆_下排短牆二.png", "wall_stone_3.png", 3],
	]
	var tile_imgs: Array[Image] = []
	for t in tiles_list:
		var im := _make_tile_32(t[0], t[1], t[2])
		if im:
			tile_imgs.append(im)

	# Special: wood floor tile cropped cleanly from inner wood planks (no bridge railings)
	var bridge := Image.load_from_file(_src_dir + "/34_木橋_橫向.png")
	if bridge:
		var bw := bridge.get_width()
		var bh := bridge.get_height()
		var plank := Image.create_empty(bw - 36, bh - 26, false, Image.FORMAT_RGBA8)
		plank.blit_rect(bridge, Rect2i(18, 13, bw - 36, bh - 26), Vector2i.ZERO)
		plank.resize(32, 32, Image.INTERPOLATE_LANCZOS)
		plank.save_png(OUT_ROOT + "/tiles/floor_wood.png")
		tile_imgs.append(plank)

	# Props scaled to 32px tile world (~0.62x of ~60px source tile)
	var prop_imgs: Array[Image] = []
	var props_spec := [
		["38_火把_小火焰.png", "torch_0.png", 0.62, Vector2i(32, 42)],
		["39_火把_中火焰.png", "torch_1.png", 0.62, Vector2i(32, 42)],
		["40_火把_大火焰.png", "torch_2.png", 0.62, Vector2i(32, 42)],
		["41_寶箱_關閉.png", "chest_closed.png", 0.65, Vector2i(44, 40)],
		["42_寶箱_開啟.png", "chest_open.png", 0.65, Vector2i(44, 40)],
		["43_藍水晶_大.png", "crystal_blue_lg.png", 0.65, Vector2i.ZERO],
		["44_藍水晶_中.png", "crystal_blue_md.png", 0.65, Vector2i.ZERO],
		["46_紫水晶_大.png", "crystal_purple_lg.png", 0.65, Vector2i.ZERO],
		["47_紫水晶_中.png", "crystal_purple_md.png", 0.65, Vector2i.ZERO],
		["57_石柱_完整.png", "pillar_intact.png", 0.65, Vector2i.ZERO],
		["58_石柱_斷柱.png", "pillar_broken.png", 0.65, Vector2i.ZERO],
		["59_石柱_倒塌.png", "pillar_fallen.png", 0.62, Vector2i.ZERO],
		["49_岩石_岩塊一.png", "rock_0.png", 0.62, Vector2i.ZERO],
		["56_岩石_碎岩堆.png", "rock_pile.png", 0.58, Vector2i.ZERO],
		["60_青苔_葉叢一.png", "moss_0.png", 0.62, Vector2i.ZERO],
		["61_青苔_散葉.png", "moss_1.png", 0.62, Vector2i.ZERO],
		["67_陶罐_大.png", "pot_lg.png", 0.62, Vector2i.ZERO],
		["68_陶罐_小.png", "pot_sm.png", 0.62, Vector2i.ZERO],
		["69_木箱_單箱.png", "crate_single.png", 0.62, Vector2i.ZERO],
		["70_木箱_堆疊.png", "crate_stack.png", 0.62, Vector2i.ZERO],
		["71_旗幟_完整.png", "banner_intact.png", 0.62, Vector2i.ZERO],
		["72_旗幟_破損.png", "banner_torn.png", 0.62, Vector2i.ZERO],
		["31_拱門_藍寶石石拱.png", "archway.png", 0.65, Vector2i.ZERO],
	]
	for p in props_spec:
		var im := _make_prop_scaled(p[0], p[1], p[2], p[3])
		if im:
			prop_imgs.append(im)

	# Build preview sheet for tiles & props
	var pw := 1024
	var ph := 320
	var prev := Image.create_empty(pw, ph, false, Image.FORMAT_RGBA8)
	for py in range(ph):
		for px in range(pw):
			var checker := ((px / 8) + (py / 8)) % 2 == 0
			prev.set_pixel(px, py, Color(0.16, 0.19, 0.25, 1.0) if checker else Color(0.11, 0.13, 0.18, 1.0))

	# Row 1: 32x32 tiles scaled 1.5x (48x48) for easy inspection
	for i in range(tile_imgs.size()):
		var t_copy := tile_imgs[i].duplicate()
		t_copy.resize(48, 48, Image.INTERPOLATE_NEAREST)
		prev.blend_rect(t_copy, Rect2i(0, 0, 48, 48), Vector2i(16 + i * 56, 16))

	# Row 2 & 3: props
	var cx := 16
	var cy := 90
	for im in prop_imgs:
		if cx + im.get_width() + 16 > pw:
			cx = 16
			cy += 96
		prev.blend_rect(im, Rect2i(0, 0, im.get_width(), im.get_height()), Vector2i(cx, cy))
		cx += im.get_width() + 14

	prev.save_png(ArtPaths.preview_dir() + "/preview_tiles_props.png")
	print("Saved preview_tiles_props.png (%d tiles, %d props)" % [tile_imgs.size(), prop_imgs.size()])
