extends SceneTree

# Modes (after --): --dungeon-only, --sky-only, --update-new, or none for everything.
# --update-new and the full run also REMOVE the old novice folders. They need the old
# one-gender character art; when any of it is missing nothing is changed.

const ArtPaths := preload("res://tools/art_paths.gd")
const CHARACTER_DIR := "角色/職業角色"
const DUNGEON_DIR := "地圖/地下城/透明素材"
const SKY_DIR := "地圖/天空之城/透明素材"
const OUT_ROOT := "res://assets"

# Unified canvas for ALL 4 RPG job classes (exact 10:9 ratio of 640x576):
# Standing height ~70px (AnimatedSprite2D scale=(0.84,0.84), position=(0,-25) -> feet at y=+7 on Shadow(0,7))
# Ground anchor: (320, 510) -> (55, 88)
const CHAR_OUT_W := 110
const CHAR_OUT_H := 99

# 2x supersampled working resolution for clean weapon removal & body inpainting
const WORK_W := 220
const WORK_H := 198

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

const CANON_DIRS := [
	{"src": "S_南", "dst": "s", "mirror_dst": ""},
	{"src": "SE_東南", "dst": "se", "mirror_dst": "sw"},
	{"src": "E_東", "dst": "e", "mirror_dst": "w"},
	{"src": "NE_東北", "dst": "ne", "mirror_dst": "nw"},
	{"src": "N_北", "dst": "n", "mirror_dst": ""},
]

const CLASSES := [
	{"src": "劍士", "dst": "swordsman", "attack_src": "揮劍", "needs_unarmed": true},
	{"src": "刺客", "dst": "scout", "attack_src": "雙刃斬", "needs_unarmed": true},
	{"src": "風術師", "dst": "wind_mage", "attack_src": "法杖風擊", "needs_unarmed": true},
	{"src": "初心者", "dst": "novice", "attack_src": "空手攻擊", "needs_unarmed": false},
]

var _magenta_cleaned: int = 0

func _init() -> void:
	if not ArtPaths.check(_needed_sources(OS.get_cmdline_user_args())):
		quit(1)
		return
	DirAccess.make_dir_recursive_absolute(OUT_ROOT + "/tiles")
	DirAccess.make_dir_recursive_absolute(OUT_ROOT + "/props")
	DirAccess.make_dir_recursive_absolute(OUT_ROOT + "/icons")
	DirAccess.make_dir_recursive_absolute(OUT_ROOT + "/sky_city/tiles")
	DirAccess.make_dir_recursive_absolute(OUT_ROOT + "/sky_city/props")

	var args := OS.get_cmdline_user_args()
	var sky_only := args.has("--sky-only")
	var dungeon_only := args.has("--dungeon-only")
	var update_new := args.has("--update-new")

	if sky_only:
		_import_sky_city_assets()
	elif dungeon_only:
		_import_dungeon_assets()
	elif update_new:
		_cleanup_legacy_characters()
		_import_single_class({"src": "初心者", "dst": "novice", "attack_src": "空手攻擊", "needs_unarmed": false}, true)
		_generate_all_unarmed_variants()
		_generate_class_weapon_icons()
	else:
		_cleanup_legacy_characters()
		_import_all_character_classes()
		_generate_all_unarmed_variants()
		_generate_class_weapon_icons()
		_import_dungeon_assets()
		_import_sky_city_assets()

	print("ALL ASSETS IMPORTED & NORMALIZED SUCCESSFULLY! (magenta pixels cleaned: %d)" % _magenta_cleaned)
	quit(0)

func _needed_sources(args: PackedStringArray) -> Array:
	if args.has("--sky-only"):
		return [SKY_DIR]
	if args.has("--dungeon-only"):
		return [DUNGEON_DIR]
	var needed := [] if args.has("--update-new") else [DUNGEON_DIR, SKY_DIR]
	for cls: Dictionary in CLASSES:
		for action: String in ["走路", "跳躍", "死亡", cls["attack_src"]]:
			needed.append("%s/%s/%s" % [CHARACTER_DIR, cls["src"], action])
	return needed

# ---------------------------------------------------------------------------
# Image Helpers (Premultiplied-Alpha Lanczos + Halo/Chroma-Key Prevention)
# ---------------------------------------------------------------------------

func _strip_magenta_if_any(img: Image) -> void:
	var w := img.get_width()
	var h := img.get_height()
	for y in range(h):
		for x in range(w):
			var c := img.get_pixel(x, y)
			if c.a > 0.05 and c.r > 0.82 and c.b > 0.82 and c.g < 0.25:
				img.set_pixel(x, y, Color(0, 0, 0, 0))
				_magenta_cleaned += 1

func _resize_clean(src: Image, dst_w: int, dst_h: int, alpha_cut: float = 0.08, solid_snap: float = 0.92) -> Image:
	var work: Image = src.duplicate() as Image
	if work.get_format() != Image.FORMAT_RGBA8:
		work.convert(Image.FORMAT_RGBA8)
	var sw := work.get_width()
	var sh := work.get_height()
	for y in range(sh):
		for x in range(sw):
			var c := work.get_pixel(x, y)
			if c.a <= 0.008:
				work.set_pixel(x, y, Color(0, 0, 0, 0))
			else:
				work.set_pixel(x, y, Color(c.r * c.a, c.g * c.a, c.b * c.a, c.a))
	work.resize(dst_w, dst_h, Image.INTERPOLATE_LANCZOS)
	for y in range(dst_h):
		for x in range(dst_w):
			var c := work.get_pixel(x, y)
			if c.a < alpha_cut:
				work.set_pixel(x, y, Color(0, 0, 0, 0))
			else:
				var inv_a := 1.0 / c.a
				var a_out := 1.0 if c.a > solid_snap else c.a
				work.set_pixel(x, y, Color(
					clampf(c.r * inv_a, 0.0, 1.0),
					clampf(c.g * inv_a, 0.0, 1.0),
					clampf(c.b * inv_a, 0.0, 1.0),
					a_out
				))
	return work

func _get_opaque_bbox(img: Image, thresh: float = 0.20) -> Rect2i:
	var w := img.get_width()
	var h := img.get_height()
	var minx := w; var maxx := -1; var miny := h; var maxy := -1
	for y in range(h):
		for x in range(w):
			if img.get_pixel(x, y).a > thresh:
				minx = mini(minx, x); maxx = maxi(maxx, x)
				miny = mini(miny, y); maxy = maxi(maxy, y)
	if maxx < minx or maxy < miny:
		return Rect2i(0, 0, w, h)
	return Rect2i(minx, miny, maxx - minx + 1, maxy - miny + 1)

func _trim_tight(img: Image, pad_out: int = 0) -> Image:
	var bb := _get_opaque_bbox(img, 0.15)
	var out := Image.create_empty(bb.size.x + pad_out * 2, bb.size.y + pad_out * 2, false, Image.FORMAT_RGBA8)
	out.fill(Color(0, 0, 0, 0))
	out.blit_rect(img, bb, Vector2i(pad_out, pad_out))
	return out

func _make_seamless_tile_32(src_path: String, dst_path: String, pad_in: int = 2) -> Image:
	var raw := Image.load_from_file(src_path)
	if raw == null:
		push_error("Missing tile: " + src_path)
		return null
	if raw.get_format() != Image.FORMAT_RGBA8:
		raw.convert(Image.FORMAT_RGBA8)
	var bb := _get_opaque_bbox(raw, 0.85)
	var x0 := mini(bb.position.x + pad_in, bb.end.x - 1)
	var y0 := mini(bb.position.y + pad_in, bb.end.y - 1)
	var cw := maxi(8, bb.size.x - pad_in * 2)
	var ch := maxi(8, bb.size.y - pad_in * 2)
	var cropped := Image.create_empty(cw, ch, false, Image.FORMAT_RGBA8)
	cropped.blit_rect(raw, Rect2i(x0, y0, cw, ch), Vector2i.ZERO)

	for _pass in range(12):
		var any_fixed := false
		var snap: Image = cropped.duplicate() as Image
		for y in range(ch):
			for x in range(cw):
				if snap.get_pixel(x, y).a < 0.95:
					var r_sum := 0.0; var g_sum := 0.0; var b_sum := 0.0; var w_sum := 0.0
					for dy: int in [-1, 0, 1]:
						for dx: int in [-1, 0, 1]:
							var nx := clampi(x + dx, 0, cw - 1)
							var ny := clampi(y + dy, 0, ch - 1)
							var nc := snap.get_pixel(nx, ny)
							if nc.a > 0.95:
								r_sum += nc.r; g_sum += nc.g; b_sum += nc.b; w_sum += 1.0
					if w_sum > 0.0:
						cropped.set_pixel(x, y, Color(r_sum / w_sum, g_sum / w_sum, b_sum / w_sum, 1.0))
						any_fixed = true
		if not any_fixed:
			break

	cropped.resize(32, 32, Image.INTERPOLATE_LANCZOS)
	for y in range(32):
		for x in range(32):
			var c := cropped.get_pixel(x, y)
			cropped.set_pixel(x, y, Color(c.r, c.g, c.b, 1.0))
	cropped.save_png(dst_path)
	return cropped

func _make_prop_by_scale(src_path: String, dst_path: String, scale_f: float, canvas_size: Vector2i = Vector2i.ZERO, bottom_margin: int = 2) -> Image:
	var raw := Image.load_from_file(src_path)
	if raw == null:
		push_error("Missing prop: " + src_path)
		return null
	var tight := _trim_tight(raw, 0)
	var nw := maxi(8, int(round(tight.get_width() * scale_f)))
	var nh := maxi(8, int(round(tight.get_height() * scale_f)))
	var scaled := _resize_clean(tight, nw, nh)
	var out_img: Image = scaled
	if canvas_size != Vector2i.ZERO:
		out_img = Image.create_empty(canvas_size.x, canvas_size.y, false, Image.FORMAT_RGBA8)
		out_img.fill(Color(0, 0, 0, 0))
		var bb := _get_opaque_bbox(scaled, 0.15)
		var dx := (canvas_size.x - bb.size.x) / 2
		var dy := canvas_size.y - bottom_margin - bb.size.y
		out_img.blit_rect(scaled, bb, Vector2i(maxi(0, dx), maxi(0, dy)))
	out_img.save_png(dst_path)
	return out_img

func _make_prop_by_size(src_path: String, dst_path: String, target_w: int, target_h: int) -> Image:
	var raw := Image.load_from_file(src_path)
	if raw == null:
		push_error("Missing prop: " + src_path)
		return null
	var tight := _trim_tight(raw, 0)
	var scaled := _resize_clean(tight, target_w, target_h)
	scaled.save_png(dst_path)
	return scaled

func _make_checker(w: int, h: int, bg_mode: String = "dark") -> Image:
	var img := Image.create_empty(w, h, false, Image.FORMAT_RGBA8)
	for y in range(h):
		for x in range(w):
			var ck := ((x / 8) + (y / 8)) % 2 == 0
			if bg_mode == "dark":
				img.set_pixel(x, y, Color(0.16, 0.19, 0.25, 1.0) if ck else Color(0.11, 0.13, 0.18, 1.0))
			elif bg_mode == "sky":
				img.set_pixel(x, y, Color(0.58, 0.78, 0.96, 1.0) if ck else Color(0.52, 0.73, 0.93, 1.0))
			else:
				if y < h / 2:
					img.set_pixel(x, y, Color(0.17, 0.20, 0.27, 1.0) if ck else Color(0.13, 0.15, 0.21, 1.0))
				else:
					img.set_pixel(x, y, Color(0.58, 0.78, 0.96, 1.0) if ck else Color(0.52, 0.73, 0.93, 1.0))
	return img

# ---------------------------------------------------------------------------
# 1. Remove Superseded Legacy Character Folders (novice_male/female & novice_hd_*)
# ---------------------------------------------------------------------------

func _remove_dir_recursive(path: String) -> void:
	if not DirAccess.dir_exists_absolute(path):
		return
	var da := DirAccess.open(path)
	if da == null:
		return
	da.list_dir_begin()
	var fn := da.get_next()
	while fn != "":
		if fn != "." and fn != "..":
			var full := path + "/" + fn
			if da.current_is_dir():
				_remove_dir_recursive(full)
			else:
				DirAccess.remove_absolute(full)
		fn = da.get_next()
	da.list_dir_end()
	da = null
	DirAccess.remove_absolute(path)

func _cleanup_legacy_characters() -> void:
	for obsolete: String in ["novice_male", "novice_female", "novice_hd_male", "novice_hd_female"]:
		var p: String = OUT_ROOT + "/characters/" + obsolete
		if DirAccess.dir_exists_absolute(p):
			_remove_dir_recursive(p)
			print("Removed superseded character dir: ", p)

# ---------------------------------------------------------------------------
# 2. Import ALL 4 RPG Job Classes (swordsman, scout, wind_mage, novice)
# ---------------------------------------------------------------------------

func _import_single_class(cls: Dictionary, save_dedicated_preview: bool = false) -> int:
	var src_cls_dir: String = ArtPaths.root().path_join(CHARACTER_DIR).path_join(cls["src"])
	var dst_cls_dir: String = OUT_ROOT + "/characters/" + cls["dst"]
	DirAccess.make_dir_recursive_absolute(dst_cls_dir)

	var p_img := Image.load_from_file(src_cls_dir + "/角色.png")
	if p_img != null:
		_strip_magenta_if_any(p_img)
		var p_out := _resize_clean(p_img, CHAR_OUT_W, CHAR_OUT_H)
		p_out.save_png(dst_cls_dir + "/portrait.png")

	var actions := [
		{"src": "走路", "dst": "walk"},
		{"src": cls["attack_src"], "dst": "attack"},
		{"src": "跳躍", "dst": "jump"},
		{"src": "死亡", "dst": "die"},
	]

	var prev_img: Image = null
	if save_dedicated_preview:
		# Top 4 rows dark bg (walk_0, attack_3, jump_3, die_5), Bottom 2 rows sky bg (jump_0 idle, attack_3)
		prev_img = _make_checker(8 * CHAR_OUT_W, 6 * CHAR_OUT_H, "dark")
		for y in range(4 * CHAR_OUT_H, 6 * CHAR_OUT_H):
			for x in range(8 * CHAR_OUT_W):
				var ck := ((x / 8) + (y / 8)) % 2 == 0
				prev_img.set_pixel(x, y, Color(0.58, 0.78, 0.96, 1.0) if ck else Color(0.52, 0.73, 0.93, 1.0))

	var count := 0
	for ai in range(actions.size()):
		var act: Dictionary = actions[ai]
		for di in range(DIRS.size()):
			var d: Dictionary = DIRS[di]
			for f in range(6):
				var src_path := "%s/%s/%s/%02d.png" % [src_cls_dir, act["src"], d["src"], f + 1]
				var raw := Image.load_from_file(src_path)
				if raw == null:
					push_error("Missing char frame: " + src_path)
					continue
				_strip_magenta_if_any(raw)
				var dst_img := _resize_clean(raw, CHAR_OUT_W, CHAR_OUT_H)
				dst_img.save_png("%s/%s_%s_%d.png" % [dst_cls_dir, act["dst"], d["dst"], f])
				count += 1

				if prev_img != null:
					if act["dst"] == "walk" and f == 0:
						prev_img.blend_rect(dst_img, Rect2i(0, 0, CHAR_OUT_W, CHAR_OUT_H), Vector2i(di * CHAR_OUT_W, 0 * CHAR_OUT_H))
					elif act["dst"] == "attack" and f == 3:
						prev_img.blend_rect(dst_img, Rect2i(0, 0, CHAR_OUT_W, CHAR_OUT_H), Vector2i(di * CHAR_OUT_W, 1 * CHAR_OUT_H))
						prev_img.blend_rect(dst_img, Rect2i(0, 0, CHAR_OUT_W, CHAR_OUT_H), Vector2i(di * CHAR_OUT_W, 5 * CHAR_OUT_H))
					elif act["dst"] == "jump" and f == 3:
						prev_img.blend_rect(dst_img, Rect2i(0, 0, CHAR_OUT_W, CHAR_OUT_H), Vector2i(di * CHAR_OUT_W, 2 * CHAR_OUT_H))
					elif act["dst"] == "die" and f == 5:
						prev_img.blend_rect(dst_img, Rect2i(0, 0, CHAR_OUT_W, CHAR_OUT_H), Vector2i(di * CHAR_OUT_W, 3 * CHAR_OUT_H))
					elif act["dst"] == "jump" and f == 0:
						prev_img.blend_rect(dst_img, Rect2i(0, 0, CHAR_OUT_W, CHAR_OUT_H), Vector2i(di * CHAR_OUT_W, 4 * CHAR_OUT_H))

	if prev_img != null:
		prev_img.save_png("%s/preview_%s_new.png" % [ArtPaths.preview_dir(), cls["dst"]])
	print("Imported class '%s' -> %s (%d frames + portrait, %dx%d, anchor 55,88)" % [cls["src"], cls["dst"], count, CHAR_OUT_W, CHAR_OUT_H])
	return count

func _import_all_character_classes() -> void:
	var total := 0
	for cls in CLASSES:
		total += _import_single_class(cls, cls["dst"] == "novice")
	print("Total armed/base class frames imported: %d" % total)

# ---------------------------------------------------------------------------
# 3. Clean Unarmed / Tool-Ready Sprites for swordsman, scout, wind_mage
#    Processed at 2x supersampled (220x198) with body-aware inpainting,
#    then downsampled cleanly to 110x99 (exact anchor 55,88).
# ---------------------------------------------------------------------------

func _lum(c: Color) -> float:
	return c.r * 0.299 + c.g * 0.587 + c.b * 0.114

func _sat(c: Color) -> float:
	var mx := maxf(c.r, maxf(c.g, c.b))
	var mn := minf(c.r, minf(c.g, c.b))
	return 0.0 if mx < 0.001 else (mx - mn) / mx

func _is_silver_bright(c: Color) -> bool:
	if c.a < 0.35:
		return false
	return _lum(c) > 0.42 and _sat(c) < 0.18 and (c.r - c.b) < 0.045

func _is_silver_shaded(c: Color) -> bool:
	if c.a < 0.18:
		return false
	var l := _lum(c)
	return l >= 0.14 and l <= 0.96 and _sat(c) < 0.25 and (c.r - c.b) < 0.065

func _is_gold_any(c: Color) -> bool:
	if c.a < 0.18:
		return false
	var l := _lum(c)
	var rg := c.r - c.g
	var gb := c.g - c.b
	var rb := c.r - c.b
	return l > 0.18 and c.r > 0.28 and c.g > 0.20 and rb > 0.17 and gb > 0.09 and rg <= gb * 1.50

func _is_skin(c: Color) -> bool:
	if c.a < 0.35:
		return false
	var rg := c.r - c.g
	var gb := c.g - c.b
	if gb >= 0.16 and rg < gb * 0.95:
		return false
	return c.r > 0.62 and c.g > 0.42 and c.b > 0.34 and rg > 0.05 and rg < 0.28 and gb > 0.01 and gb < 0.18 and (c.r - c.b) < 0.36

func _is_dark_outline(c: Color) -> bool:
	return c.a >= 0.10 and _lum(c) < 0.26

func _is_cyan_crystal(c: Color) -> bool:
	return c.a >= 0.30 and c.b > 0.42 and c.g > 0.35 and (c.b - c.r) > 0.16

func _is_ivory_robe(c: Color) -> bool:
	if c.a < 0.45:
		return false
	return _lum(c) > 0.62 and (c.r - c.b) > 0.02 and (c.r - c.b) < 0.22 and _sat(c) < 0.25

func _is_silver_hair(c: Color) -> bool:
	if c.a < 0.45:
		return false
	return _lum(c) > 0.44 and _sat(c) < 0.18 and absf(c.r - c.b) < 0.09

func _is_navy_tunic(c: Color) -> bool:
	return c.a >= 0.40 and c.b > c.r + 0.05 and _lum(c) < 0.46

func _filter_small_mask_components(mask: PackedByteArray, min_area: int) -> PackedByteArray:
	var out := PackedByteArray()
	out.resize(WORK_W * WORK_H)
	var visited := PackedByteArray()
	visited.resize(WORK_W * WORK_H)
	var q: Array[int] = []
	for i in range(WORK_W * WORK_H):
		if mask[i] == 0 or visited[i] == 1:
			continue
		q.clear()
		var comp: Array[int] = []
		q.append(i)
		visited[i] = 1
		var head := 0
		while head < q.size():
			var cur := q[head]
			head += 1
			comp.append(cur)
			var cx := cur % WORK_W
			var cy := cur / WORK_W
			for dy: int in [-1, 0, 1]:
				for dx: int in [-1, 0, 1]:
					if dx == 0 and dy == 0:
						continue
					var nx := cx + dx
					var ny := cy + dy
					if nx >= 0 and nx < WORK_W and ny >= 0 and ny < WORK_H:
						var ni := ny * WORK_W + nx
						if mask[ni] == 1 and visited[ni] == 0:
							visited[ni] = 1
							q.append(ni)
		if comp.size() >= min_area:
			for p in comp:
				out[p] = 1
	return out

func _near_air(img: Image, x: int, y: int, radius: int) -> bool:
	for dy in range(-radius, radius + 1):
		var ny := y + dy
		if ny < 0 or ny >= WORK_H:
			return true
		for dx in range(-radius, radius + 1):
			var nx := x + dx
			if nx < 0 or nx >= WORK_W or img.get_pixel(nx, ny).a < 0.15:
				return true
	return false

func _apply_mask_and_inpaint(img: Image, wmask: PackedByteArray, outline_passes: int = 3) -> Image:
	var out: Image = img.duplicate() as Image
	for _p in range(outline_passes):
		var next_m := wmask.duplicate()
		for y in range(1, WORK_H - 1):
			for x in range(1, WORK_W - 1):
				var idx := y * WORK_W + x
				if wmask[idx] == 1:
					continue
				var c := img.get_pixel(x, y)
				if c.a < 0.05:
					continue
				if not _is_dark_outline(c) and c.a > 0.50:
					continue
				if wmask[idx - 1] == 1 or wmask[idx + 1] == 1 or wmask[idx - WORK_W] == 1 or wmask[idx + WORK_W] == 1:
					next_m[idx] = 1
		wmask = next_m

	var interior := PackedByteArray()
	interior.resize(WORK_W * WORK_H)
	const RAY_DIRS := [
		[Vector2i(1, 0), Vector2i(-1, 0)],
		[Vector2i(0, 1), Vector2i(0, -1)],
		[Vector2i(1, 1), Vector2i(-1, -1)],
		[Vector2i(1, -1), Vector2i(-1, 1)],
	]
	for y in range(WORK_H):
		for x in range(WORK_W):
			var idx := y * WORK_W + x
			if wmask[idx] == 0:
				continue
			var pair_hits := 0
			var vert_hit := false
			for pi in range(4):
				var d0: Vector2i = RAY_DIRS[pi][0]
				var d1: Vector2i = RAY_DIRS[pi][1]
				var hit0 := false; var hit1 := false
				for step in range(1, 20):
					var nx := x + d0.x * step; var ny := y + d0.y * step
					if nx < 0 or nx >= WORK_W or ny < 0 or ny >= WORK_H:
						break
					if wmask[ny * WORK_W + nx] == 1:
						continue
					if img.get_pixel(nx, ny).a > 0.45:
						hit0 = true
					break
				for step in range(1, 20):
					var nx := x + d1.x * step; var ny := y + d1.y * step
					if nx < 0 or nx >= WORK_W or ny < 0 or ny >= WORK_H:
						break
					if wmask[ny * WORK_W + nx] == 1:
						continue
					if img.get_pixel(nx, ny).a > 0.45:
						hit1 = true
					break
				if hit0 and hit1:
					pair_hits += 1
					if pi == 1:
						vert_hit = true
			if vert_hit or pair_hits >= 2:
				interior[idx] = 1

	for y in range(WORK_H):
		for x in range(WORK_W):
			var idx := y * WORK_W + x
			if wmask[idx] == 0:
				continue
			if interior[idx] == 0:
				out.set_pixel(x, y, Color(0, 0, 0, 0))
			else:
				var r_sum := 0.0; var g_sum := 0.0; var b_sum := 0.0; var w_sum := 0.0
				for d: Vector2i in [Vector2i(0, 1), Vector2i(0, -1), Vector2i(1, 0), Vector2i(-1, 0),
						Vector2i(1, 1), Vector2i(-1, -1), Vector2i(1, -1), Vector2i(-1, 1)]:
					for step in range(1, 22):
						var nx := x + d.x * step; var ny := y + d.y * step
						if nx < 0 or nx >= WORK_W or ny < 0 or ny >= WORK_H:
							break
						if wmask[ny * WORK_W + nx] == 1:
							continue
						var nc := img.get_pixel(nx, ny)
						if nc.a < 0.45:
							break
						var pick := nc
						if _lum(nc) < 0.18:
							var nx2 := clampi(nx + d.x * 2, 0, WORK_W - 1)
							var ny2 := clampi(ny + d.y * 2, 0, WORK_H - 1)
							if wmask[ny2 * WORK_W + nx2] == 0 and img.get_pixel(nx2, ny2).a > 0.65:
								pick = img.get_pixel(nx2, ny2)
						var wt := 1.0 / float(step)
						r_sum += pick.r * wt; g_sum += pick.g * wt; b_sum += pick.b * wt; w_sum += wt
						break
				if w_sum > 0.0:
					out.set_pixel(x, y, Color(r_sum / w_sum, g_sum / w_sum, b_sum / w_sum, 1.0))
				else:
					out.set_pixel(x, y, Color(0, 0, 0, 0))

	for _s in range(2):
		var snap: Image = out.duplicate() as Image
		for y in range(1, WORK_H - 1):
			for x in range(1, WORK_W - 1):
				if interior[y * WORK_W + x] == 0:
					continue
				var rs := 0.0; var gs := 0.0; var bs := 0.0; var ws := 0.0
				for dy: int in [-1, 0, 1]:
					for dx: int in [-1, 0, 1]:
						var nc := snap.get_pixel(x + dx, y + dy)
						if nc.a > 0.8:
							var wt := 2.0 if (dx == 0 and dy == 0) else 1.0
							rs += nc.r * wt; gs += nc.g * wt; bs += nc.b * wt; ws += wt
				if ws > 0.0:
					out.set_pixel(x, y, Color(rs / ws, gs / ws, bs / ws, 1.0))

	var op_mask := PackedByteArray()
	op_mask.resize(WORK_W * WORK_H)
	for y in range(WORK_H):
		for x in range(WORK_W):
			if out.get_pixel(x, y).a > 0.15:
				op_mask[y * WORK_W + x] = 1
	var kept := _filter_small_mask_components(op_mask, 90)
	for y in range(WORK_H):
		for x in range(WORK_W):
			var idx := y * WORK_W + x
			if op_mask[idx] == 1 and kept[idx] == 0:
				out.set_pixel(x, y, Color(0, 0, 0, 0))

	var snap2: Image = out.duplicate() as Image
	for y in range(1, WORK_H - 1):
		for x in range(1, WORK_W - 1):
			var idx := y * WORK_W + x
			if wmask[idx] == 0 or interior[idx] == 1:
				continue
			if snap2.get_pixel(x, y).a > 0.1:
				continue
			var touches_bright := false
			for d: Vector2i in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
				var nc := snap2.get_pixel(x + d.x, y + d.y)
				if nc.a > 0.75 and _lum(nc) > 0.23:
					touches_bright = true
					break
			if touches_bright:
				out.set_pixel(x, y, Color(0.16, 0.13, 0.14, 1.0))

	return out

func _remove_swordsman_weapon(img: Image, act: String) -> Image:
	var bb := _get_opaque_bbox(img, 0.25)
	var y_cut := bb.position.y + int(bb.size.y * (0.48 if act != "死亡" else 0.35))
	var seed := PackedByteArray()
	seed.resize(WORK_W * WORK_H)
	for y in range(y_cut, WORK_H):
		for x in range(WORK_W):
			if _is_silver_bright(img.get_pixel(x, y)):
				seed[y * WORK_W + x] = 1
	var wmask := _filter_small_mask_components(seed, 18)

	for _p in range(14):
		var nxt := wmask.duplicate()
		var changed := false
		for y in range(maxi(y_cut - 10, 1), WORK_H - 1):
			for x in range(1, WORK_W - 1):
				var idx := y * WORK_W + x
				if wmask[idx] == 1:
					continue
				var c := img.get_pixel(x, y)
				if c.a < 0.15 or _is_skin(c) or _is_navy_tunic(c):
					continue
				if not (_is_silver_shaded(c) or _is_gold_any(c)):
					continue
				if wmask[idx - 1] == 1 or wmask[idx + 1] == 1 or wmask[idx - WORK_W] == 1 or wmask[idx + WORK_W] == 1:
					if _is_gold_any(c):
						var navy_l := false; var navy_r := false
						for s in range(1, 5):
							if _is_navy_tunic(img.get_pixel(clampi(x - s, 0, WORK_W - 1), y)):
								navy_l = true
							if _is_navy_tunic(img.get_pixel(clampi(x + s, 0, WORK_W - 1), y)):
								navy_r = true
						if (navy_l and navy_r) and not _near_air(img, x, y, 5):
							continue
					nxt[idx] = 1
					changed = true
		wmask = nxt
		if not changed:
			break

	var pts: Array[Vector2] = []
	var mean := Vector2.ZERO
	for y in range(WORK_H):
		for x in range(WORK_W):
			if wmask[y * WORK_W + x] == 1:
				var v := Vector2(x, y)
				pts.append(v); mean += v
	if pts.size() >= 15:
		mean /= float(pts.size())
		var cxx := 0.0; var cyy := 0.0; var cxy := 0.0
		for v in pts:
			var d := v - mean
			cxx += d.x * d.x; cyy += d.y * d.y; cxy += d.x * d.y
		var angle := 0.5 * atan2(2.0 * cxy, cxx - cyy)
		var axis := Vector2(cos(angle), sin(angle))
		var min_t := 9999.0; var max_t := -9999.0
		for v in pts:
			var t := (v - mean).dot(axis)
			min_t = minf(min_t, t); max_t = maxf(max_t, t)
		for end_sign: float in [-1.0, 1.0]:
			var start_t := min_t if end_sign < 0.0 else max_t
			for step in range(-5, 28):
				var center := mean + axis * (start_t + end_sign * float(step))
				for perp in range(-10, 11):
					var p := center + Vector2(-axis.y, axis.x) * float(perp)
					var px := int(round(p.x)); var py := int(round(p.y))
					if px < 1 or px >= WORK_W - 1 or py < maxi(y_cut - 18, 1) or py >= WORK_H - 1:
						continue
					var c := img.get_pixel(px, py)
					if c.a < 0.12 or _is_skin(c) or _is_navy_tunic(c):
						continue
					if _lum(c) > 0.62 and (c.r - c.b) > 0.04 and (c.r - c.b) < 0.24 and not _is_gold_any(c):
						continue
					if _is_gold_any(c) or _is_silver_shaded(c):
						if _near_air(img, px, py, 9):
							var navy_l := false; var navy_r := false
							for s in range(1, 5):
								if _is_navy_tunic(img.get_pixel(clampi(px - s, 0, WORK_W - 1), py)):
									navy_l = true
								if _is_navy_tunic(img.get_pixel(clampi(px + s, 0, WORK_W - 1), py)):
									navy_r = true
							if not (navy_l and navy_r):
								wmask[py * WORK_W + px] = 1
	for _gp in range(2):
		var nxt2 := wmask.duplicate()
		for y in range(maxi(y_cut - 18, 1), WORK_H - 1):
			for x in range(1, WORK_W - 1):
				var idx := y * WORK_W + x
				if wmask[idx] == 1:
					continue
				var c := img.get_pixel(x, y)
				if c.a < 0.12 or _is_skin(c) or _is_navy_tunic(c):
					continue
				if _is_gold_any(c) and _near_air(img, x, y, 7):
					if wmask[idx - 1] == 1 or wmask[idx + 1] == 1 or wmask[idx - WORK_W] == 1 or wmask[idx + WORK_W] == 1:
						nxt2[idx] = 1
		wmask = nxt2

	return _apply_mask_and_inpaint(img, wmask, 4)

func _remove_scout_weapon(img: Image, act: String) -> Image:
	var bb := _get_opaque_bbox(img, 0.25)
	var y_cut := bb.position.y + int(bb.size.y * (0.44 if act != "死亡" else 0.0))
	var head_cx := -1.0; var head_cy := -1.0
	if act == "死亡":
		var sx := 0.0; var sy := 0.0; var sc := 0.0
		for y in range(WORK_H):
			for x in range(WORK_W):
				var c := img.get_pixel(x, y)
				if c.a > 0.6 and c.r > 0.48 and (c.r - c.g) > 0.14 and (c.r - c.b) > 0.24:
					sx += x; sy += y; sc += 1.0
		if sc > 10.0:
			head_cx = sx / sc; head_cy = sy / sc

	var seed := PackedByteArray()
	seed.resize(WORK_W * WORK_H)
	for y in range(y_cut, WORK_H):
		for x in range(WORK_W):
			if act == "死亡" and head_cx > 0.0:
				if (x - head_cx) * (x - head_cx) + (y - head_cy) * (y - head_cy) < 26.0 * 26.0:
					continue
			if _is_silver_bright(img.get_pixel(x, y)):
				seed[y * WORK_W + x] = 1

	var wmask := _filter_small_mask_components(seed, 10)
	for _p in range(12):
		var nxt := wmask.duplicate()
		var changed := false
		for y in range(maxi(y_cut - 6, 1), WORK_H - 1):
			for x in range(1, WORK_W - 1):
				var idx := y * WORK_W + x
				if wmask[idx] == 1:
					continue
				var c := img.get_pixel(x, y)
				if c.a < 0.12 or _is_skin(c):
					continue
				if not (_is_silver_shaded(c) or _is_gold_any(c)):
					continue
				if _lum(c) > 0.55 and (c.r - c.b) > 0.07 and not _is_gold_any(c):
					continue
				if wmask[idx - 1] == 1 or wmask[idx + 1] == 1 or wmask[idx - WORK_W] == 1 or wmask[idx + WORK_W] == 1:
					nxt[idx] = 1
					changed = true
		wmask = nxt
		if not changed:
			break

	return _apply_mask_and_inpaint(img, wmask, 4)

func _remove_wind_mage_weapon(img: Image, act: String) -> Image:
	var wmask := PackedByteArray()
	wmask.resize(WORK_W * WORK_H)

	var cry_seed := PackedByteArray()
	cry_seed.resize(WORK_W * WORK_H)
	for y in range(WORK_H):
		for x in range(WORK_W):
			if act != "死亡" and (x < 115 or y > 130):
				continue
			if _is_cyan_crystal(img.get_pixel(x, y)):
				cry_seed[y * WORK_W + x] = 1
	var cry_mask := _filter_small_mask_components(cry_seed, 8)

	var cx_sum := 0.0; var cy_sum := 0.0; var cry_cnt := 0
	for y in range(WORK_H):
		for x in range(WORK_W):
			if cry_mask[y * WORK_W + x] == 1:
				wmask[y * WORK_W + x] = 1
				cx_sum += x; cy_sum += y; cry_cnt += 1
	if cry_cnt == 0:
		return img.duplicate() as Image
	var cry_x := cx_sum / float(cry_cnt)
	var cry_y := cy_sum / float(cry_cnt)

	if act != "死亡":
		var q: Array[int] = []
		for i in range(WORK_W * WORK_H):
			if wmask[i] == 1:
				q.append(i)
		var head := 0
		while head < q.size():
			var cur := q[head]
			head += 1
			var cx := cur % WORK_W
			var cy := cur / WORK_W
			for dy: int in [-1, 0, 1]:
				for dx: int in [-1, 0, 1]:
					if dx == 0 and dy == 0:
						continue
					var nx := cx + dx; var ny := cy + dy
					if nx < maxi(112, int(cry_x) - 22) or nx >= WORK_W or ny < 0 or ny >= WORK_H:
						continue
					var ni := ny * WORK_W + nx
					if wmask[ni] == 1:
						continue
					var nc := img.get_pixel(nx, ny)
					if nc.a < 0.08 or _is_skin(nc) or _is_ivory_robe(nc) or _is_silver_hair(nc):
						continue
					if nx < int(cry_x) - 12 and ny > int(cry_y) + 35:
						continue
					wmask[ni] = 1
					q.append(ni)

		var hx_sum := 0.0; var hy_sum := 0.0; var h_cnt := 0
		var hand_bot := int(cry_y) + 35
		for y in range(int(cry_y) + 20, mini(WORK_H, int(cry_y) + 90)):
			for x in range(maxi(0, int(cry_x) - 18), mini(WORK_W, int(cry_x) + 12)):
				if _is_skin(img.get_pixel(x, y)):
					hx_sum += x; hy_sum += y; h_cnt += 1
					hand_bot = maxi(hand_bot, y)
		var hand_x := (hx_sum / float(h_cnt)) if h_cnt > 0 else cry_x
		var hand_y := (hy_sum / float(h_cnt)) if h_cnt > 0 else (cry_y + 45.0)
		var slope := (hand_x - cry_x) / maxf(1.0, hand_y - cry_y)

		# Scan ALL rows from hand_bot + 1 down to WORK_H - 1 (no early gap cutoff!)
		# so even a bottom gold finial separated by a robe graze is cleanly removed without touching boots!
		var cur_x := hand_x
		for y in range(hand_bot + 1, WORK_H):
			var exp_x := cry_x + slope * float(y - cry_y)
			var search_cx := int(round(lerpf(cur_x, exp_x, 0.35)))
			var best_l := -1; var best_r := -1; var best_dist := 999
			var x := maxi(0, search_cx - 8)
			var x_end := mini(WORK_W - 1, search_cx + 8)
			while x <= x_end:
				var c := img.get_pixel(x, y)
				var valid := c.a >= 0.12 and not _is_skin(c) and not _is_ivory_robe(c) and not (c.g > c.r + 0.05 and c.b > c.r + 0.04)
				if valid:
					var rl := x
					while rl > 0 and img.get_pixel(rl - 1, y).a >= 0.15:
						rl -= 1
					var rr := x
					while rr < WORK_W - 1 and img.get_pixel(rr + 1, y).a >= 0.15:
						rr += 1
					var seg_w := rr - rl + 1
					var mid := (rl + rr) / 2
					var dist := absi(mid - search_cx)
					if seg_w <= 12 and dist < best_dist:
						best_l = rl; best_r = rr; best_dist = dist
					elif seg_w > 12 and rr >= search_cx - 2 and rr <= search_cx + 7:
						var trim_l := maxi(rl, search_cx - 3)
						var trim_r := mini(rr, search_cx + 5)
						if trim_r >= trim_l and (trim_r - trim_l + 1) <= 8:
							var has_gold_or_pole := false
							for tx in range(trim_l, trim_r + 1):
								var tc := img.get_pixel(tx, y)
								if _is_gold_any(tc) or _is_dark_outline(tc):
									has_gold_or_pole = true
							if has_gold_or_pole and best_l == -1:
								best_l = trim_l; best_r = trim_r; best_dist = 0
					x = rr + 1
				else:
					x += 1
			if best_l >= 0:
				for mx in range(best_l, best_r + 1):
					var mc := img.get_pixel(mx, y)
					if not _is_skin(mc) and not _is_ivory_robe(mc):
						wmask[y * WORK_W + mx] = 1
				cur_x = 0.5 * float(best_l + best_r)
	else:
		var q: Array[int] = []
		for i in range(WORK_W * WORK_H):
			if wmask[i] == 1:
				q.append(i)
		var head := 0
		while head < q.size():
			var cur := q[head]
			head += 1
			var cx := cur % WORK_W; var cy := cur / WORK_W
			for dy: int in [-1, 0, 1]:
				for dx: int in [-1, 0, 1]:
					if dx == 0 and dy == 0:
						continue
					var nx := cx + dx; var ny := cy + dy
					if nx < 0 or nx >= WORK_W or ny < 0 or ny >= WORK_H:
						continue
					var ni := ny * WORK_W + nx
					if wmask[ni] == 1:
						continue
					var nc := img.get_pixel(nx, ny)
					if nc.a < 0.08 or _is_skin(nc) or _is_ivory_robe(nc) or _is_silver_hair(nc):
						continue
					if nc.g > nc.r + 0.05 and nc.b > nc.r + 0.04 and not _is_cyan_crystal(nc):
						continue
					var d_cry := sqrt((nx - cry_x) * (nx - cry_x) + (ny - cry_y) * (ny - cry_y))
					var ok := (d_cry <= 24.0) or _is_gold_any(nc) or _is_cyan_crystal(nc)
					if not ok:
						var air_dirs := 0
						for d: Vector2i in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
							for s in range(1, 9):
								var rx := nx + d.x * s; var ry := ny + d.y * s
								if rx < 0 or rx >= WORK_W or ry < 0 or ry >= WORK_H or img.get_pixel(rx, ry).a < 0.15:
									air_dirs += 1; break
						if air_dirs >= 2:
							ok = true
					if ok:
						wmask[ni] = 1
						q.append(ni)

		var far_pt := Vector2(cry_x, cry_y)
		var max_d2 := 0.0
		for y in range(WORK_H):
			for x in range(WORK_W):
				if wmask[y * WORK_W + x] == 1:
					var d2 := (x - cry_x) * (x - cry_x) + (y - cry_y) * (y - cry_y)
					if d2 > max_d2:
						max_d2 = d2; far_pt = Vector2(x, y)
		if max_d2 > 25.0:
			var rod_dir := (far_pt - Vector2(cry_x, cry_y)).normalized()
			for step in range(1, 115):
				var p := far_pt + rod_dir * float(step)
				var px := int(round(p.x)); var py := int(round(p.y))
				if px < 1 or px >= WORK_W - 1 or py < 1 or py >= WORK_H - 1:
					break
				for oy in range(-7, 8):
					for ox in range(-7, 8):
						var xx := clampi(px + ox, 0, WORK_W - 1)
						var yy := clampi(py + oy, 0, WORK_H - 1)
						var ni := yy * WORK_W + xx
						if wmask[ni] == 1:
							continue
						var nc := img.get_pixel(xx, yy)
						if nc.a < 0.10 or _is_skin(nc) or _is_ivory_robe(nc) or _is_silver_hair(nc):
							continue
						if _is_gold_any(nc):
							wmask[ni] = 1
						else:
							var air_dirs := 0
							for d: Vector2i in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
								for s in range(1, 10):
									var rx := xx + d.x * s; var ry := yy + d.y * s
									if rx < 0 or rx >= WORK_W or ry < 0 or ry >= WORK_H or img.get_pixel(rx, ry).a < 0.15:
										air_dirs += 1; break
							if air_dirs >= 2:
								wmask[ni] = 1

	return _apply_mask_and_inpaint(img, wmask, 3)

func _generate_all_unarmed_variants() -> void:
	# Contact sheet: 3 classes x 4 rows (idle_0, walk_0, jump_3, die_5) x 8 directions
	var dark_prev := _make_checker(8 * CHAR_OUT_W, 12 * CHAR_OUT_H, "dark")
	var sky_prev := _make_checker(8 * CHAR_OUT_W, 6 * CHAR_OUT_H, "sky")
	var dir_to_col := {"s": 0, "sw": 1, "w": 2, "nw": 3, "n": 4, "ne": 5, "e": 6, "se": 7}

	var unarmed_classes := [
		{"src": "劍士", "dst": "swordsman_unarmed", "ci": 0},
		{"src": "刺客", "dst": "scout_unarmed", "ci": 1},
		{"src": "風術師", "dst": "wind_mage_unarmed", "ci": 2},
	]
	var actions := [
		{"src": "走路", "dst": "walk"},
		{"src": "跳躍", "dst": "jump"},
		{"src": "死亡", "dst": "die"},
	]

	var total := 0
	for cls in unarmed_classes:
		var cls_cn: String = cls["src"]
		var dst_dir: String = OUT_ROOT + "/characters/" + cls["dst"]
		var ci: int = cls["ci"]
		DirAccess.make_dir_recursive_absolute(dst_dir)
		var cls_cnt := 0

		for act in actions:
			var act_src: String = act["src"]
			var act_dst: String = act["dst"]
			for cd in CANON_DIRS:
				var d_src: String = cd["src"]
				var d_dst: String = cd["dst"]
				var m_dst: String = cd["mirror_dst"]
				for f in range(6):
					var src_path := "%s/%s/%s/%s/%02d.png" % [ArtPaths.root().path_join(CHARACTER_DIR), cls_cn, act_src, d_src, f + 1]
					var raw := Image.load_from_file(src_path)
					if raw == null:
						push_error("Missing unarmed src: " + src_path)
						continue
					_strip_magenta_if_any(raw)
					var hi := _resize_clean(raw, WORK_W, WORK_H)
					var cleaned: Image
					if cls_cn == "劍士":
						cleaned = _remove_swordsman_weapon(hi, act_src)
					elif cls_cn == "斥候":
						cleaned = _remove_scout_weapon(hi, act_src)
					else:
						cleaned = _remove_wind_mage_weapon(hi, act_src)
					var lo := _resize_clean(cleaned, CHAR_OUT_W, CHAR_OUT_H)
					lo.save_png("%s/%s_%s_%d.png" % [dst_dir, act_dst, d_dst, f])
					cls_cnt += 1

					# Also export idle_<dir>_0.png from cleaned jump_<dir>_0 (neutral planted-feet stance)
					if act_dst == "jump" and f == 0:
						lo.save_png("%s/idle_%s_0.png" % [dst_dir, d_dst])
						cls_cnt += 1

					# Preview stamp for canonical direction
					var col: int = dir_to_col[d_dst]
					if act_dst == "jump" and f == 0:
						dark_prev.blend_rect(lo, Rect2i(0, 0, CHAR_OUT_W, CHAR_OUT_H), Vector2i(col * CHAR_OUT_W, (ci * 4 + 0) * CHAR_OUT_H))
						sky_prev.blend_rect(lo, Rect2i(0, 0, CHAR_OUT_W, CHAR_OUT_H), Vector2i(col * CHAR_OUT_W, (ci * 2 + 0) * CHAR_OUT_H))
					elif act_dst == "walk" and f == 0:
						dark_prev.blend_rect(lo, Rect2i(0, 0, CHAR_OUT_W, CHAR_OUT_H), Vector2i(col * CHAR_OUT_W, (ci * 4 + 1) * CHAR_OUT_H))
						sky_prev.blend_rect(lo, Rect2i(0, 0, CHAR_OUT_W, CHAR_OUT_H), Vector2i(col * CHAR_OUT_W, (ci * 2 + 1) * CHAR_OUT_H))
					elif act_dst == "jump" and f == 3:
						dark_prev.blend_rect(lo, Rect2i(0, 0, CHAR_OUT_W, CHAR_OUT_H), Vector2i(col * CHAR_OUT_W, (ci * 4 + 2) * CHAR_OUT_H))
					elif act_dst == "die" and f == 5:
						dark_prev.blend_rect(lo, Rect2i(0, 0, CHAR_OUT_W, CHAR_OUT_H), Vector2i(col * CHAR_OUT_W, (ci * 4 + 3) * CHAR_OUT_H))

					# Horizontal mirror for SW, W, NW (exact match to source mirroring!)
					if m_dst != "":
						var mir: Image = lo.duplicate() as Image
						mir.flip_x()
						mir.save_png("%s/%s_%s_%d.png" % [dst_dir, act_dst, m_dst, f])
						cls_cnt += 1
						if act_dst == "jump" and f == 0:
							mir.save_png("%s/idle_%s_0.png" % [dst_dir, m_dst])
							cls_cnt += 1
						var mcol: int = dir_to_col[m_dst]
						if act_dst == "jump" and f == 0:
							dark_prev.blend_rect(mir, Rect2i(0, 0, CHAR_OUT_W, CHAR_OUT_H), Vector2i(mcol * CHAR_OUT_W, (ci * 4 + 0) * CHAR_OUT_H))
							sky_prev.blend_rect(mir, Rect2i(0, 0, CHAR_OUT_W, CHAR_OUT_H), Vector2i(mcol * CHAR_OUT_W, (ci * 2 + 0) * CHAR_OUT_H))
						elif act_dst == "walk" and f == 0:
							dark_prev.blend_rect(mir, Rect2i(0, 0, CHAR_OUT_W, CHAR_OUT_H), Vector2i(mcol * CHAR_OUT_W, (ci * 4 + 1) * CHAR_OUT_H))
							sky_prev.blend_rect(mir, Rect2i(0, 0, CHAR_OUT_W, CHAR_OUT_H), Vector2i(mcol * CHAR_OUT_W, (ci * 2 + 1) * CHAR_OUT_H))
						elif act_dst == "jump" and f == 3:
							dark_prev.blend_rect(mir, Rect2i(0, 0, CHAR_OUT_W, CHAR_OUT_H), Vector2i(mcol * CHAR_OUT_W, (ci * 4 + 2) * CHAR_OUT_H))
						elif act_dst == "die" and f == 5:
							dark_prev.blend_rect(mir, Rect2i(0, 0, CHAR_OUT_W, CHAR_OUT_H), Vector2i(mcol * CHAR_OUT_W, (ci * 4 + 3) * CHAR_OUT_H))

		total += cls_cnt
		print("Generated unarmed '%s' (%d PNGs, 110x99, anchor 55,88)" % [cls["dst"], cls_cnt])

	dark_prev.save_png(ArtPaths.preview_dir() + "/preview_unarmed_dark.png")
	sky_prev.save_png(ArtPaths.preview_dir() + "/preview_unarmed_sky.png")
	print("Total unarmed PNGs generated: %d" % total)

# ---------------------------------------------------------------------------
# 4. Crisp 32x32 Slot 1 Class Default Weapon Icons (assets/icons/)
# ---------------------------------------------------------------------------

func _icon_px(img: Image, x: int, y: int, col: Color) -> void:
	if x >= 0 and y >= 0 and x < img.get_width() and y < img.get_height():
		img.set_pixel(x, y, col)

func _icon_rect(img: Image, x: int, y: int, w: int, h: int, col: Color) -> void:
	for py in range(y, y + h):
		for px in range(x, x + w):
			_icon_px(img, px, py, col)

func _icon_outline(img: Image, outline_col: Color) -> void:
	var w := img.get_width(); var h := img.get_height()
	var snap: Image = img.duplicate() as Image
	for y in range(h):
		for x in range(w):
			if snap.get_pixel(x, y).a > 0.1:
				continue
			for d: Vector2i in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
				var nx := x + d.x; var ny := y + d.y
				if nx >= 0 and ny >= 0 and nx < w and ny < h and snap.get_pixel(nx, ny).a > 0.5:
					img.set_pixel(x, y, outline_col)
					break

func _generate_class_weapon_icons() -> void:
	var out_dir := OUT_ROOT + "/icons"
	var outline := Color("#1e1619")
	var icons: Array[Image] = []

	# 1. class_sword.png (劍士長劍 — straight silver blade, gold crossguard & pommel)
	var sw := Image.create_empty(32, 32, false, Image.FORMAT_RGBA8)
	sw.fill(Color(0, 0, 0, 0))
	for i in range(15):
		var bx := 11 + i
		var by := 20 - i
		_icon_px(sw, bx - 1, by - 1, Color("#f1f5f9"))
		_icon_px(sw, bx, by - 1, Color("#e2e8f0"))
		_icon_px(sw, bx - 1, by, Color("#cbd5e1"))
		_icon_px(sw, bx, by, Color("#94a3b8"))
		_icon_px(sw, bx + 1, by, Color("#64748b"))
	# Tip
	_icon_px(sw, 26, 5, Color("#ffffff"))
	_icon_px(sw, 26, 4, Color("#e2e8f0"))
	_icon_px(sw, 27, 4, Color("#f8fafc"))
	# Gold crossguard
	for k in range(-4, 5):
		_icon_px(sw, 11 + k, 20 + k, Color("#facc15"))
		_icon_px(sw, 10 + k, 21 + k, Color("#ca8a04"))
	# Leather grip
	for g in range(1, 5):
		_icon_px(sw, 10 - g, 21 + g, Color("#6b4226"))
		_icon_px(sw, 11 - g, 21 + g, Color("#4a2c18"))
	# Gold pommel
	_icon_rect(sw, 4, 25, 3, 3, Color("#eab308"))
	_icon_px(sw, 5, 25, Color("#fef08a"))
	_icon_outline(sw, outline)
	sw.save_png(out_dir + "/class_sword.png")
	icons.append(sw)

	# 2. class_daggers.png (斥候雙刀 — crossed twin silver daggers with gold guards & brown leather grips)
	var dg := Image.create_empty(32, 32, false, Image.FORMAT_RGBA8)
	dg.fill(Color(0, 0, 0, 0))
	# Back dagger (top-left to bottom-right)
	for i in range(12):
		var bx := 6 + i; var by := 6 + i
		_icon_px(dg, bx, by, Color("#cbd5e1"))
		_icon_px(dg, bx + 1, by, Color("#94a3b8"))
		_icon_px(dg, bx, by + 1, Color("#64748b"))
	_icon_px(dg, 5, 5, Color("#f8fafc"))
	for k in range(-3, 4):
		_icon_px(dg, 18 + k, 18 - k, Color("#d97706"))
		_icon_px(dg, 19 + k, 19 - k, Color("#eab308"))
	for g in range(1, 5):
		_icon_px(dg, 19 + g, 19 + g, Color("#6b4226"))
		_icon_px(dg, 20 + g, 19 + g, Color("#4a2c18"))
	_icon_rect(dg, 24, 24, 3, 2, Color("#eab308"))
	# Front dagger (top-right to bottom-left)
	for i in range(12):
		var bx := 25 - i; var by := 6 + i
		_icon_px(dg, bx, by, Color("#f1f5f9"))
		_icon_px(dg, bx - 1, by, Color("#e2e8f0"))
		_icon_px(dg, bx, by + 1, Color("#94a3b8"))
	_icon_px(dg, 26, 5, Color("#ffffff"))
	for k in range(-3, 4):
		_icon_px(dg, 13 + k, 18 + k, Color("#facc15"))
		_icon_px(dg, 12 + k, 19 + k, Color("#b45309"))
	for g in range(1, 5):
		_icon_px(dg, 12 - g, 19 + g, Color("#7c4a2a"))
		_icon_px(dg, 11 - g, 19 + g, Color("#4a2c18"))
	_icon_rect(dg, 5, 24, 3, 2, Color("#facc15"))
	_icon_outline(dg, outline)
	dg.save_png(out_dir + "/class_daggers.png")
	icons.append(dg)

	# 3. class_staff.png (風晶法杖 — dark wood staff with gold cradle & glowing cyan wind crystal)
	var st := Image.create_empty(32, 32, false, Image.FORMAT_RGBA8)
	st.fill(Color(0, 0, 0, 0))
	# Dark wood shaft diagonal bottom-left -> top-right
	for i in range(17):
		var sx := 5 + i; var sy := 26 - i
		_icon_px(st, sx, sy, Color("#6e472b"))
		_icon_px(st, sx + 1, sy, Color("#4a2e1a"))
		_icon_px(st, sx, sy + 1, Color("#3b2313"))
	# Bottom gold finial
	_icon_rect(st, 3, 26, 3, 3, Color("#eab308"))
	_icon_px(st, 4, 26, Color("#fef08a"))
	# Gold ornate cradle around crystal
	for pt: Vector2i in [
		Vector2i(19, 10), Vector2i(20, 11), Vector2i(21, 12), Vector2i(22, 12),
		Vector2i(18, 9), Vector2i(18, 8), Vector2i(19, 7),
		Vector2i(23, 12), Vector2i(24, 11), Vector2i(25, 10), Vector2i(25, 9),
	]:
		_icon_px(st, pt.x, pt.y, Color("#eab308"))
	_icon_px(st, 20, 10, Color("#fef08a"))
	_icon_px(st, 23, 11, Color("#fef08a"))
	# Cyan diamond wind crystal
	for py in range(4, 11):
		for px in range(20, 27):
			var d := absi(px - 23) + absi(py - 7)
			if d <= 3:
				var col := Color("#38bdf8")
				if d <= 1:
					col = Color("#e0f2fe")
				elif px <= 23 and py <= 7:
					col = Color("#7dd3fc")
				elif px > 23 and py > 7:
					col = Color("#0284c7")
				_icon_px(st, px, py, col)
	_icon_outline(st, outline)
	st.save_png(out_dir + "/class_staff.png")
	icons.append(st)

	# 4. class_unarmed.png (空手 — crisp warm adventurer bare fist with dark cloth wrist wrap)
	var ua := Image.create_empty(32, 32, false, Image.FORMAT_RGBA8)
	ua.fill(Color(0, 0, 0, 0))
	# Wrist wrap (matching Novice's dark cloth wrist wrap + russet trim)
	_icon_rect(ua, 10, 21, 12, 6, Color("#4b3c3b"))
	_icon_rect(ua, 11, 22, 10, 2, Color("#6b5552"))
	_icon_rect(ua, 10, 25, 12, 2, Color("#9a4030"))
	# Palm & curled fingers (warm peach skin)
	_icon_rect(ua, 8, 10, 16, 11, Color("#e8b08a"))
	_icon_rect(ua, 9, 9, 14, 9, Color("#f5c8a8"))
	# Knuckle highlights along top
	for kx in [9, 13, 17, 20]:
		_icon_rect(ua, kx, 9, 2, 3, Color("#fde2cc"))
	# Finger crease shadows
	for cx in [12, 16, 19]:
		_icon_rect(ua, cx, 10, 1, 5, Color("#b87c5a"))
	# Thumb wrapped across front
	_icon_rect(ua, 8, 14, 9, 4, Color("#f2be9a"))
	_icon_rect(ua, 9, 14, 6, 2, Color("#fde2cc"))
	_icon_rect(ua, 8, 18, 9, 1, Color("#b87c5a"))
	# Shading on lower palm
	_icon_rect(ua, 17, 17, 6, 4, Color("#cf9470"))
	_icon_outline(ua, outline)
	ua.save_png(out_dir + "/class_unarmed.png")
	icons.append(ua)

	# Contact sheet of all 4 icons scaled 3x on dark hotbar slot tiles
	var prev := _make_checker(4 * 120, 120, "dark")
	for i in range(icons.size()):
		var im: Image = icons[i].duplicate() as Image
		im.resize(96, 96, Image.INTERPOLATE_NEAREST)
		prev.blend_rect(im, Rect2i(0, 0, 96, 96), Vector2i(i * 120 + 12, 12))
	prev.save_png(ArtPaths.preview_dir() + "/preview_class_icons.png")
	print("Generated 4 crisp 32x32 class weapon icons in assets/icons/")

# ---------------------------------------------------------------------------
# 5. Dungeon Assets (Tiles + Props)
# ---------------------------------------------------------------------------

func _import_dungeon_assets() -> void:
	var src_dir := ArtPaths.root().path_join(DUNGEON_DIR)
	var tiles_spec := [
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
		["12_水域_北側石岸.png", "water_shore_n.png", 2],
		["13_水域_東北石岸.png", "water_shore_ne.png", 2],
		["14_水域_東南石岸.png", "water_shore_se.png", 2],
		["15_水域_瀑布.png", "water_waterfall.png", 2],
		["17_石牆_上排短牆一.png", "wall_stone_0.png", 3],
		["20_石牆_上排短牆二.png", "wall_stone_1.png", 3],
		["23_石牆_下排短牆一.png", "wall_stone_2.png", 3],
		["24_石牆_下排短牆二.png", "wall_stone_3.png", 3],
	]
	for t in tiles_spec:
		_make_seamless_tile_32(src_dir + "/" + t[0], OUT_ROOT + "/tiles/" + t[1], t[2])

	var bridge := Image.load_from_file(src_dir + "/34_木橋_橫向.png")
	if bridge:
		var bw := bridge.get_width(); var bh := bridge.get_height()
		var plank := Image.create_empty(bw - 36, bh - 26, false, Image.FORMAT_RGBA8)
		plank.blit_rect(bridge, Rect2i(18, 13, bw - 36, bh - 26), Vector2i.ZERO)
		plank.resize(32, 32, Image.INTERPOLATE_LANCZOS)
		for y in range(32):
			for x in range(32):
				var c := plank.get_pixel(x, y)
				plank.set_pixel(x, y, Color(c.r, c.g, c.b, 1.0))
		plank.save_png(OUT_ROOT + "/tiles/floor_wood.png")

	var props_spec := [
		["31_拱門_藍寶石石拱.png", "archway.png", 0.65, Vector2i.ZERO],
		["32_拱門_木門關閉.png", "door_closed.png", 0.60, Vector2i(66, 66)],
		["33_拱門_木門開啟.png", "door_open.png", 0.60, Vector2i(66, 66)],
		["34_木橋_橫向.png", "bridge_h.png", 0.62, Vector2i.ZERO],
		["35_木橋_縱向.png", "bridge_v.png", 0.62, Vector2i.ZERO],
		["36_木橋_窄段.png", "bridge_narrow.png", 0.62, Vector2i.ZERO],
		["37_壁掛石座.png", "wall_sconce.png", 0.62, Vector2i.ZERO],
		["38_火把_小火焰.png", "torch_0.png", 0.62, Vector2i(32, 42)],
		["39_火把_中火焰.png", "torch_1.png", 0.62, Vector2i(32, 42)],
		["40_火把_大火焰.png", "torch_2.png", 0.62, Vector2i(32, 42)],
		["41_寶箱_關閉.png", "chest_closed.png", 0.65, Vector2i(44, 40)],
		["42_寶箱_開啟.png", "chest_open.png", 0.65, Vector2i(44, 40)],
		["43_藍水晶_大.png", "crystal_blue_lg.png", 0.65, Vector2i.ZERO],
		["44_藍水晶_中.png", "crystal_blue_md.png", 0.65, Vector2i.ZERO],
		["45_藍水晶_小.png", "crystal_blue_sm.png", 0.65, Vector2i.ZERO],
		["46_紫水晶_大.png", "crystal_purple_lg.png", 0.65, Vector2i.ZERO],
		["47_紫水晶_中.png", "crystal_purple_md.png", 0.65, Vector2i.ZERO],
		["48_紫水晶_小.png", "crystal_purple_sm.png", 0.65, Vector2i.ZERO],
		["49_岩石_岩塊一.png", "rock_0.png", 0.62, Vector2i.ZERO],
		["50_岩石_岩塊二.png", "rock_1.png", 0.62, Vector2i.ZERO],
		["51_岩石_大岩.png", "rock_lg.png", 0.62, Vector2i.ZERO],
		["52_岩石_小岩.png", "rock_sm.png", 0.62, Vector2i.ZERO],
		["55_岩石_帶碎礫岩塊.png", "rock_cluster.png", 0.62, Vector2i.ZERO],
		["56_岩石_碎岩堆.png", "rock_pile.png", 0.58, Vector2i.ZERO],
		["57_石柱_完整.png", "pillar_intact.png", 0.65, Vector2i.ZERO],
		["58_石柱_斷柱.png", "pillar_broken.png", 0.65, Vector2i.ZERO],
		["59_石柱_倒塌.png", "pillar_fallen.png", 0.62, Vector2i.ZERO],
		["60_青苔_葉叢一.png", "moss_0.png", 0.62, Vector2i.ZERO],
		["61_青苔_散葉.png", "moss_1.png", 0.62, Vector2i.ZERO],
		["62_青苔_葉叢二.png", "moss_2.png", 0.62, Vector2i.ZERO],
		["63_藤蔓_枝葉.png", "vine_branch.png", 0.62, Vector2i.ZERO],
		["64_藤蔓_短雙垂.png", "vine_short.png", 0.62, Vector2i.ZERO],
		["65_藤蔓_單條垂掛.png", "vine_single.png", 0.62, Vector2i.ZERO],
		["66_藤蔓_長雙垂.png", "vine_long.png", 0.62, Vector2i.ZERO],
		["67_陶罐_大.png", "pot_lg.png", 0.62, Vector2i.ZERO],
		["68_陶罐_小.png", "pot_sm.png", 0.62, Vector2i.ZERO],
		["69_木箱_單箱.png", "crate_single.png", 0.62, Vector2i.ZERO],
		["70_木箱_堆疊.png", "crate_stack.png", 0.62, Vector2i.ZERO],
		["71_旗幟_完整.png", "banner_intact.png", 0.62, Vector2i.ZERO],
		["72_旗幟_破損.png", "banner_torn.png", 0.62, Vector2i.ZERO],
	]
	for p in props_spec:
		_make_prop_by_scale(src_dir + "/" + p[0], OUT_ROOT + "/props/" + p[1], p[2], p[3])

# ---------------------------------------------------------------------------
# 6. Sky City Assets (Tiles + Props)
# ---------------------------------------------------------------------------

func _import_sky_city_assets() -> void:
	var src_dir := ArtPaths.root().path_join(SKY_DIR)
	var tile_out := OUT_ROOT + "/sky_city/tiles"
	var prop_out := OUT_ROOT + "/sky_city/props"

	var t_white := _make_seamless_tile_32(src_dir + "/01_白石地磚.png", tile_out + "/sky_floor_white.png", 7)
	_make_seamless_tile_32(src_dir + "/02_風紋地磚.png", tile_out + "/sky_floor_wind.png", 6)
	_make_seamless_tile_32(src_dir + "/03_苔花地磚.png", tile_out + "/sky_floor_flower.png", 7)
	var t_gold := _make_seamless_tile_32(src_dir + "/04_金邊石磚.png", tile_out + "/sky_floor_gold.png", 6)

	var raw_rail := Image.load_from_file(src_dir + "/05_白石欄杆.png")
	if raw_rail:
		var scaled_r := _resize_clean(_trim_tight(raw_rail, 0), 32, 18)
		var t_rail := Image.create_empty(32, 32, false, Image.FORMAT_RGBA8)
		t_rail.fill(Color(0, 0, 0, 0))
		t_rail.blit_rect(scaled_r, Rect2i(0, 0, 32, 18), Vector2i(0, 12))
		t_rail.save_png(tile_out + "/sky_wall_rail.png")

	var t_wall := Image.create_empty(32, 32, false, Image.FORMAT_RGBA8)
	if t_white != null and t_gold != null:
		for y in range(16):
			for x in range(32):
				var c := t_white.get_pixel(x, (y * 2) % 32)
				var boost := 1.12 if (y >= 1 and y <= 3) else 1.04
				t_wall.set_pixel(x, y, Color(clampf(c.r * boost, 0, 1), clampf(c.g * boost, 0, 1), clampf(c.b * boost, 0, 1), 1.0))
		for y in range(16, 32):
			var src_y := clampi(18 + int(round((y - 16) * 13.0 / 15.0)), 18, 31)
			var shade := 0.80 if y >= 28 else (0.86 if y >= 20 else 0.92)
			for x in range(32):
				var c := t_gold.get_pixel(x, src_y)
				t_wall.set_pixel(x, y, Color(c.r * shade, c.g * shade * 0.99, clampf(c.b * (shade + 0.04), 0, 1), 1.0))
		for x in range(32):
			var c_top := t_wall.get_pixel(x, 0)
			t_wall.set_pixel(x, 0, Color(c_top.r * 0.68, c_top.g * 0.66, c_top.b * 0.65, 1.0))
			var c_lip := t_wall.get_pixel(x, 15)
			t_wall.set_pixel(x, 15, Color(c_lip.r * 0.58, c_lip.g * 0.56, c_lip.b * 0.58, 1.0))
			var c_bot := t_wall.get_pixel(x, 31)
			t_wall.set_pixel(x, 31, Color(c_bot.r * 0.52, c_bot.g * 0.50, c_bot.b * 0.54, 1.0))
		t_wall.save_png(tile_out + "/sky_wall_stone.png")

	var sky_props_spec := [
		["05_白石欄杆.png", "sky_railing.png", 64, 34],
		["06_風紋石柱.png", "sky_pillar.png", 30, 66],
		["07_風晶拱門.png", "sky_archway.png", 108, 108],
		["08_青苔斷柱.png", "sky_pillar_broken.png", 46, 62],
		["09_花園浮島.png", "sky_island.png", 128, 120],
		["10_白石拱橋.png", "sky_bridge.png", 96, 62],
		["11_浮空岩塊.png", "sky_rock.png", 64, 64],
		["12_浮島瀑布.png", "sky_waterfall.png", 80, 94],
		["13_風晶簇.png", "sky_crystal.png", 48, 58],
		["14_雲朵.png", "sky_cloud.png", 112, 74],
		["15_藍金旗幟.png", "sky_banner.png", 36, 44],
		["16_風晶提燈.png", "sky_lantern.png", 22, 44],
	]
	for p in sky_props_spec:
		_make_prop_by_size(src_dir + "/" + p[0], prop_out + "/" + p[1], p[2], p[3])
