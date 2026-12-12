extends SceneTree

# Generates clean weapon-removed 6-frame attack animations for swordsman_unarmed,
# scout_unarmed, wind_mage_unarmed (144 PNGs) AND extracts per-frame fist grip +
# swing angle metadata for all 4 classes into res://assets/characters/tool_swing_poses.json.

const ArtPaths := preload("res://tools/art_paths.gd")
const CHARACTER_DIR := "角色/職業角色"
const OUT_ROOT := "res://assets"

const CHAR_OUT_W := 110
const CHAR_OUT_H := 99
const WORK_W := 220
const WORK_H := 198
const SPRITE_SCALE := 0.84
const SPRITE_OFFSET_Y := -25.0

const CANON_DIRS := [
	{"src": "S_南", "dst": "s", "mirror_dst": ""},
	{"src": "SE_東南", "dst": "se", "mirror_dst": "sw"},
	{"src": "E_東", "dst": "e", "mirror_dst": "w"},
	{"src": "NE_東北", "dst": "ne", "mirror_dst": "nw"},
	{"src": "N_北", "dst": "n", "mirror_dst": ""},
]

func _init() -> void:
	# The armed 劍士/揮劍 set of the old one-gender swordsman is not in the library any more.
	# Without it the run stops here and keeps the current tool_swing_poses.json.
	if not ArtPaths.check([CHARACTER_DIR + "/劍士/揮劍", CHARACTER_DIR + "/刺客/雙刃斬", CHARACTER_DIR + "/風術師/法杖風擊"]):
		quit(1)
		return
	_run_all()
	quit(0)

# ---- Color & geometry helpers ----

func _strip_magenta(img: Image) -> void:
	var w := img.get_width(); var h := img.get_height()
	for y in range(h):
		for x in range(w):
			var c := img.get_pixel(x, y)
			if c.a > 0.05 and c.r > 0.85 and c.b > 0.85 and c.g < 0.25:
				img.set_pixel(x, y, Color(0, 0, 0, 0))

func _resize_clean(src: Image, tw: int, th: int) -> Image:
	var copy: Image = src.duplicate() as Image
	copy.resize(tw, th, Image.INTERPOLATE_LANCZOS)
	for y in range(th):
		for x in range(tw):
			var c := copy.get_pixel(x, y)
			if c.a < 0.08:
				copy.set_pixel(x, y, Color(0, 0, 0, 0))
	return copy

func _lum(c: Color) -> float:
	return c.r * 0.299 + c.g * 0.587 + c.b * 0.114

func _sat(c: Color) -> float:
	var mx := maxf(c.r, maxf(c.g, c.b))
	var mn := minf(c.r, minf(c.g, c.b))
	return 0.0 if mx < 0.001 else (mx - mn) / mx

func _is_silver_bright(c: Color) -> bool:
	if c.a < 0.35:
		return false
	return _lum(c) > 0.42 and _sat(c) < 0.19 and (c.r - c.b) < 0.05

func _is_silver_shaded(c: Color) -> bool:
	if c.a < 0.18:
		return false
	var l := _lum(c)
	return l >= 0.14 and l <= 0.98 and _sat(c) < 0.26 and (c.r - c.b) < 0.07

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
	return c.r > 0.60 and c.g > 0.40 and c.b > 0.32 and rg > 0.04 and rg < 0.30 and gb > 0.01 and gb < 0.19 and (c.r - c.b) < 0.38

func _is_dark_outline(c: Color) -> bool:
	return c.a >= 0.10 and _lum(c) < 0.27

func _is_cyan_crystal_strong(c: Color) -> bool:
	return c.a >= 0.35 and c.b > 0.48 and c.g > 0.38 and (c.b - c.r) > 0.24

func _is_cyan_crystal(c: Color) -> bool:
	return c.a >= 0.28 and c.b > 0.40 and c.g > 0.32 and (c.b - c.r) > 0.15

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

func _is_warm_brown_hair(c: Color) -> bool:
	return c.a >= 0.50 and c.r > 0.28 and c.r < 0.72 and (c.r - c.g) > 0.07 and (c.g - c.b) > 0.04 and _lum(c) < 0.48

func _is_staff_wood(c: Color) -> bool:
	if c.a < 0.35 or _is_skin(c) or _is_ivory_robe(c) or _is_silver_hair(c):
		return false
	var l := _lum(c)
	return l >= 0.07 and l <= 0.42 and c.r >= c.b + 0.025 and (c.r - c.g) >= 0.0 and (c.r - c.g) < 0.26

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

func _filter_small_components(mask: PackedByteArray, min_area: int) -> PackedByteArray:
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
		q.append(i); visited[i] = 1
		var head := 0
		while head < q.size():
			var cur := q[head]; head += 1
			comp.append(cur)
			var cx := cur % WORK_W; var cy := cur / WORK_W
			for dy: int in [-1, 0, 1]:
				for dx: int in [-1, 0, 1]:
					if dx == 0 and dy == 0:
						continue
					var nx := cx + dx; var ny := cy + dy
					if nx >= 0 and nx < WORK_W and ny >= 0 and ny < WORK_H:
						var ni := ny * WORK_W + nx
						if mask[ni] == 1 and visited[ni] == 0:
							visited[ni] = 1; q.append(ni)
		if comp.size() >= min_area:
			for p in comp:
				out[p] = 1
	return out

func _estimate_head_center(img: Image) -> Vector3:
	# Returns Vector3(cx, cy, head_bottom_y) from upper opaque hair/face region
	var top_y := WORK_H
	for y in range(WORK_H):
		var row_c := 0
		for x in range(WORK_W):
			if img.get_pixel(x, y).a > 0.5:
				row_c += 1
		if row_c >= 18:
			top_y = y
			break
	# For raised sword frames, sword tip is narrow (<16px wide), while head is >=26px wide!
	var head_top := top_y
	for y in range(WORK_H):
		var best_run := 0
		var run := 0
		for x in range(WORK_W):
			var c := img.get_pixel(x, y)
			if c.a > 0.5 and not _is_silver_bright(c):
				run += 1
				if run > best_run:
					best_run = run
			else:
				run = 0
		if best_run >= 22:
			head_top = y
			break
	var sx := 0.0; var sy := 0.0; var sc := 0.0
	for y in range(head_top, mini(WORK_H, head_top + 46)):
		for x in range(WORK_W):
			var c := img.get_pixel(x, y)
			if c.a > 0.5 and not _is_silver_bright(c) and not _is_gold_any(c) and not _is_cyan_crystal(c):
				sx += x; sy += y; sc += 1.0
	var cx := (sx / sc) if sc > 20.0 else 110.0
	var cy := (sy / sc) if sc > 20.0 else float(head_top + 24)
	return Vector3(cx, cy, float(head_top + 48))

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
				for step in range(1, 22):
					var nx := x + d0.x * step; var ny := y + d0.y * step
					if nx < 0 or nx >= WORK_W or ny < 0 or ny >= WORK_H:
						break
					if wmask[ny * WORK_W + nx] == 1:
						continue
					if img.get_pixel(nx, ny).a > 0.45:
						hit0 = true
					break
				for step in range(1, 22):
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
					for step in range(1, 24):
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
	var kept := _filter_small_components(op_mask, 600)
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

# ---- Class-specific attack weapon removal returning {img, wmask, grip_px, tip_px} ----

func _get_mask_components(mask: PackedByteArray, min_area: int = 10) -> Array:
	var comps: Array = []
	var visited := PackedByteArray()
	visited.resize(WORK_W * WORK_H)
	var q: Array[int] = []
	for i in range(WORK_W * WORK_H):
		if mask[i] == 0 or visited[i] == 1:
			continue
		q.clear()
		var comp: Array[int] = []
		q.append(i); visited[i] = 1
		var head_q := 0
		while head_q < q.size():
			var cur := q[head_q]; head_q += 1
			comp.append(cur)
			var cx := cur % WORK_W; var cy := cur / WORK_W
			for dy: int in [-1, 0, 1]:
				for dx: int in [-1, 0, 1]:
					if dx == 0 and dy == 0:
						continue
					var nx := cx + dx; var ny := cy + dy
					if nx >= 0 and nx < WORK_W and ny >= 0 and ny < WORK_H:
						var ni := ny * WORK_W + nx
						if mask[ni] == 1 and visited[ni] == 0:
							visited[ni] = 1; q.append(ni)
		if comp.size() >= min_area:
			comps.append(comp)
	return comps

func _extract_comp_grip_and_tip(img: Image, comp: Array, head: Vector3) -> Dictionary:
	# Compute grip (gold crossguard / adjacent non-face fist) and farthest blade tip within ONE component
	var comp_set := PackedByteArray()
	comp_set.resize(WORK_W * WORK_H)
	var wx_sum := 0.0; var wy_sum := 0.0
	var gold_x := 0.0; var gold_y := 0.0; var gold_c := 0.0
	for p: int in comp:
		comp_set[p] = 1
		var px := p % WORK_W; var py := p / WORK_W
		wx_sum += px; wy_sum += py
		if _is_gold_any(img.get_pixel(px, py)):
			gold_x += px; gold_y += py; gold_c += 1.0

	var w_cnt := float(comp.size())
	var w_center := Vector2(wx_sum / maxf(1.0, w_cnt), wy_sum / maxf(1.0, w_cnt))
	var hilt_anchor := Vector2(gold_x / gold_c, gold_y / gold_c) if gold_c >= 2.0 else w_center

	# Search skin pixels near hilt_anchor (strictly excluding face oval & neck center!)
	var gx_sum := 0.0; var gy_sum := 0.0; var g_cnt := 0.0
	var search_r := 15 if gold_c >= 2.0 else 10
	var x0 := maxi(2, int(hilt_anchor.x) - search_r)
	var x1 := mini(WORK_W - 3, int(hilt_anchor.x) + search_r)
	var y0 := maxi(2, int(hilt_anchor.y) - search_r)
	var y1 := mini(WORK_H - 3, int(hilt_anchor.y) + search_r)
	for y in range(y0, y1 + 1):
		for x in range(x0, x1 + 1):
			if comp_set[y * WORK_W + x] == 1:
				continue
			if not _is_skin(img.get_pixel(x, y)):
				continue
			# Exclude face oval + center neck
			if (x - head.x) * (x - head.x) + (y - head.y) * (y - head.y) < 21.5 * 21.5:
				continue
			if absf(float(x) - head.x) < 12.0 and float(y) < head.z + 5.0:
				continue
			var near_w := false
			for dy in range(-5, 6, 2):
				for dx in range(-5, 6, 2):
					var nx := clampi(x + dx, 0, WORK_W - 1)
					var ny := clampi(y + dy, 0, WORK_H - 1)
					if comp_set[ny * WORK_W + nx] == 1:
						near_w = true; break
				if near_w:
					break
			if near_w:
				gx_sum += float(x); gy_sum += float(y); g_cnt += 1.0

	var grip := hilt_anchor
	if g_cnt >= 3.0:
		grip = Vector2(gx_sum / g_cnt, gy_sum / g_cnt)
	elif gold_c >= 2.0:
		grip = hilt_anchor

	# Farthest pixel of THIS component from grip -> exact weapon tip!
	var tip := grip + Vector2(20.0, 0.0)
	var best_d2 := 0.0
	for p: int in comp:
		var px := float(p % WORK_W); var py := float(p / WORK_W)
		var d2 := (px - grip.x) * (px - grip.x) + (py - grip.y) * (py - grip.y)
		if d2 > best_d2:
			best_d2 = d2
			tip = Vector2(px, py)

	return {"grip": grip, "tip": tip, "has_weapon": comp.size() >= 10, "area": comp.size()}

func _remove_swordsman_attack(img: Image) -> Dictionary:
	var head := _estimate_head_center(img)
	# Protect steel shoulder pauldrons tightly below head bottom
	var p_y0 := int(head.z) - 6
	var p_y1 := int(head.z) + 25
	var p_x0 := int(head.x) - 36
	var p_x1 := int(head.x) + 36

	var seed := PackedByteArray()
	seed.resize(WORK_W * WORK_H)
	for y in range(WORK_H):
		for x in range(WORK_W):
			if (x - head.x) * (x - head.x) + (y - head.y) * (y - head.y) < 20.0 * 20.0:
				continue
			if y >= p_y0 and y <= p_y1 and x >= p_x0 and x <= p_x1:
				continue
			if _is_silver_bright(img.get_pixel(x, y)):
				seed[y * WORK_W + x] = 1
	var wmask := _filter_small_components(seed, 18)

	# Keep ONLY the largest blade component (eliminates any stray silver pixel on sleeve/pauldron!)
	var blade_comps := _get_mask_components(wmask, 18)
	if blade_comps.size() > 1:
		var best_c: Array = blade_comps[0]
		for c: Array in blade_comps:
			if c.size() > best_c.size():
				best_c = c
		wmask.fill(0)
		for p: int in best_c:
			wmask[p] = 1

	# Grow into shaded silver blade + gold crossguard/pommel
	for _p in range(18):
		var nxt := wmask.duplicate()
		var changed := false
		for y in range(1, WORK_H - 1):
			for x in range(1, WORK_W - 1):
				var idx := y * WORK_W + x
				if wmask[idx] == 1:
					continue
				if (x - head.x) * (x - head.x) + (y - head.y) * (y - head.y) < 19.0 * 19.0:
					continue
				var c := img.get_pixel(x, y)
				if c.a < 0.14 or _is_skin(c) or _is_navy_tunic(c):
					continue
				if not (_is_silver_shaded(c) or _is_gold_any(c)):
					continue
				if y >= p_y0 and y <= p_y1 and x >= p_x0 and x <= p_x1 and not _near_air(img, x, y, 4):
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

	# Extract pose BEFORE pommel sweep so grip/tip strictly use the contiguous blade+crossguard
	var main_comps := _get_mask_components(wmask, 14)
	var pose_info: Dictionary = {"grip": Vector2(head.x + 14.0, head.z + 18.0), "tip": Vector2(head.x + 30.0, head.z + 18.0), "has_weapon": false}
	if not main_comps.is_empty():
		var best_mc: Array = main_comps[0]
		for c: Array in main_comps:
			if c.size() > best_mc.size():
				best_mc = c
		pose_info = _extract_comp_grip_and_tip(img, best_mc, head)

	# PCA axis sweep to catch gold pommel peeking out the back side of the fist!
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
			for step in range(-4, 34):
				var center := mean + axis * (start_t + end_sign * float(step))
				for perp in range(-12, 13):
					var p := center + Vector2(-axis.y, axis.x) * float(perp)
					var px := int(round(p.x)); var py := int(round(p.y))
					if px < 1 or px >= WORK_W - 1 or py < 1 or py >= WORK_H - 1:
						continue
					if py >= p_y0 and py <= p_y1 and px >= p_x0 and px <= p_x1:
						continue
					var c := img.get_pixel(px, py)
					if c.a < 0.12 or _is_skin(c) or _is_navy_tunic(c):
						continue
					if _is_gold_any(c) or _is_silver_shaded(c):
						if _near_air(img, px, py, 13):
							wmask[py * WORK_W + px] = 1

	var cleaned := _apply_mask_and_inpaint(img, wmask, 4)
	pose_info["img"] = cleaned
	return pose_info

func _remove_scout_attack(img: Image, dir_name: String, frame_idx: int) -> Dictionary:
	var head := _estimate_head_center(img)
	var seed := PackedByteArray()
	seed.resize(WORK_W * WORK_H)
	for y in range(WORK_H):
		for x in range(WORK_W):
			if (x - head.x) * (x - head.x) + (y - head.y) * (y - head.y) < 22.0 * 22.0:
				continue
			if _is_silver_bright(img.get_pixel(x, y)):
				seed[y * WORK_W + x] = 1
	var wmask := _filter_small_components(seed, 10)

	for _p in range(14):
		var nxt := wmask.duplicate()
		var changed := false
		for y in range(1, WORK_H - 1):
			for x in range(1, WORK_W - 1):
				var idx := y * WORK_W + x
				if wmask[idx] == 1:
					continue
				if (x - head.x) * (x - head.x) + (y - head.y) * (y - head.y) < 20.0 * 20.0:
					continue
				var c := img.get_pixel(x, y)
				if c.a < 0.12 or _is_skin(c):
					continue
				if not (_is_silver_shaded(c) or _is_gold_any(c)):
					continue
				if _lum(c) > 0.56 and (c.r - c.b) > 0.07 and not _is_gold_any(c):
					continue
				if wmask[idx - 1] == 1 or wmask[idx + 1] == 1 or wmask[idx - WORK_W] == 1 or wmask[idx + WORK_W] == 1:
					nxt[idx] = 1
					changed = true
		wmask = nxt
		if not changed:
			break

	# Separate individual daggers so grip & tip strictly track ONE main-hand dagger (never average both hands!)
	var comps := _get_mask_components(wmask, 10)
	var pose_info: Dictionary = {"grip": Vector2(head.x + 20.0, head.z + 24.0), "tip": Vector2(head.x + 40.0, head.z + 20.0), "has_weapon": false}
	if not comps.is_empty():
		var best_score := -999999.0
		for c: Array in comps:
			var ci := _extract_comp_grip_and_tip(img, c, head)
			var g: Vector2 = ci["grip"] as Vector2
			var score := 0.0
			if dir_name in ["e", "se", "ne"]:
				if frame_idx == 2:
					# Frame 2 (03.png): pick the higher cocked arm for dramatic overhead windup
					score = -g.y * 2.0 + float(c.size()) * 0.05
				else:
					# Other frames: lead/forward viewer-right hand
					score = g.x * 2.0 - g.y * 0.6 + float(c.size()) * 0.05
			else:
				# S / N: consistent viewer-right hand (matches Scout idle anchor!)
				score = g.x * 2.5 - g.y * 0.3 + float(c.size()) * 0.05
			if score > best_score:
				best_score = score
				pose_info = ci

	var cleaned := _apply_mask_and_inpaint(img, wmask, 4)
	pose_info["img"] = cleaned
	return pose_info

func _remove_wind_mage_attack(img: Image) -> Dictionary:
	var head := _estimate_head_center(img)
	var wmask := PackedByteArray()
	wmask.resize(WORK_W * WORK_H)

	# 1) Locate bright cyan crystal anywhere on canvas
	var cry_seed := PackedByteArray()
	cry_seed.resize(WORK_W * WORK_H)
	for y in range(WORK_H):
		for x in range(WORK_W):
			if _is_cyan_crystal_strong(img.get_pixel(x, y)):
				cry_seed[y * WORK_W + x] = 1
	var cry_mask := _filter_small_components(cry_seed, 10)
	var cry_cnt := 0
	var cx_sum := 0.0; var cy_sum := 0.0
	for y in range(WORK_H):
		for x in range(WORK_W):
			if cry_mask[y * WORK_W + x] == 1:
				cry_cnt += 1; cx_sum += x; cy_sum += y
	if cry_cnt < 10:
		cry_seed.fill(0)
		for y in range(0, mini(WORK_H, 165)):
			for x in range(WORK_W):
				if _is_cyan_crystal(img.get_pixel(x, y)):
					cry_seed[y * WORK_W + x] = 1
		cry_mask = _filter_small_components(cry_seed, 8)
		cry_cnt = 0; cx_sum = 0.0; cy_sum = 0.0
		for y in range(WORK_H):
			for x in range(WORK_W):
				if cry_mask[y * WORK_W + x] == 1:
					cry_cnt += 1; cx_sum += x; cy_sum += y

	if cry_cnt == 0:
		return {"img": img.duplicate(), "grip": Vector2(head.x + 16.0, head.z + 20.0), "tip": Vector2(head.x + 36.0, head.z + 10.0), "has_weapon": false}

	for i in range(WORK_W * WORK_H):
		if cry_mask[i] == 1:
			wmask[i] = 1
	var cry_pt := Vector2(cx_sum / float(cry_cnt), cy_sum / float(cry_cnt))

	# 2) Grow from crystal into crystal white-highlight facets + gold cradle + directly connected upper shaft
	#    NOTE: inside d_cry <= 14px, do NOT reject white crystal highlights that look like silver hair!
	var q: Array[int] = []
	for i in range(WORK_W * WORK_H):
		if wmask[i] == 1:
			q.append(i)
	var head_q := 0
	while head_q < q.size():
		var cur := q[head_q]; head_q += 1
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
				if nc.a < 0.08 or _is_skin(nc) or _is_ivory_robe(nc):
					continue
				var d_cry := Vector2(nx, ny).distance_to(cry_pt)
				var in_head := (nx - head.x) * (nx - head.x) + (ny - head.y) * (ny - head.y) < 23.0 * 23.0
				if d_cry > 21.0 and _is_silver_hair(nc):
					continue
				if in_head and _is_silver_hair(nc) and d_cry > 12.0:
					continue
				if nc.g > nc.r + 0.05 and nc.b > nc.r + 0.04 and not _is_cyan_crystal(nc):
					continue
				var ok := false
				if d_cry <= 21.5:
					# Entire diamond crystal including top tip, specular highlights & crystal rim
					ok = _is_cyan_crystal(nc) or _is_gold_any(nc) or _is_dark_outline(nc) or ((not in_head) and _lum(nc) > 0.48 and _sat(nc) < 0.28)
				elif d_cry <= 30.0:
					ok = _is_gold_any(nc) or _is_cyan_crystal(nc) or _is_staff_wood(nc)
				else:
					ok = _is_gold_any(nc) or (_is_staff_wood(nc) and _near_air(img, nx, ny, 7))
				if ok:
					wmask[ni] = 1
					q.append(ni)

	# 3) Exact Staff Axis Lock via +/-30 deg RANSAC ray search from cry_pt through gold neck & wood shaft!
	var neck_x := 0.0; var neck_y := 0.0; var neck_c := 0.0
	for y in range(WORK_H):
		for x in range(WORK_W):
			if wmask[y * WORK_W + x] == 1:
				var d_cry := Vector2(x, y).distance_to(cry_pt)
				if d_cry >= 9.0 and d_cry <= 34.0:
					var c := img.get_pixel(x, y)
					if _is_gold_any(c) or _is_staff_wood(c):
						neck_x += x; neck_y += y; neck_c += 1.0
	var init_dir := (Vector2(head.x, head.z + 25.0) - cry_pt).normalized()
	if neck_c >= 4.0:
		var neck_v := Vector2(neck_x / neck_c, neck_y / neck_c) - cry_pt
		if neck_v.length() > 3.0:
			init_dir = neck_v.normalized()

	var base_ang := init_dir.angle()
	var best_dir := init_dir
	var best_score := -1.0
	for da in range(-30, 31, 2):
		var ang := base_ang + deg_to_rad(float(da))
		var u := Vector2(cos(ang), sin(ang))
		var n := Vector2(-u.y, u.x)
		var score := 0.0
		var air_run := 0
		for step in range(12, 146, 2):
			var center := cry_pt + u * float(step)
			var cx := int(round(center.x)); var cy := int(round(center.y))
			if cx < 1 or cx >= WORK_W - 1 or cy < 1 or cy >= WORK_H - 1:
				break
			var hit_opaque := false
			var hit_staff := false
			for perp in range(-3, 4):
				var p := center + n * float(perp)
				var px := int(round(p.x)); var py := int(round(p.y))
				if px < 0 or px >= WORK_W or py < 0 or py >= WORK_H:
					continue
				var c := img.get_pixel(px, py)
				if c.a > 0.25:
					hit_opaque = true
				if _is_staff_wood(c):
					score += 3.0; hit_staff = true
				elif _is_gold_any(c):
					score += 3.5; hit_staff = true
				elif _is_skin(c) and (px - head.x) * (px - head.x) + (py - head.y) * (py - head.y) >= 20.0 * 20.0:
					score += 0.8; hit_staff = true
			if not hit_opaque:
				air_run += 1
				if air_run >= 8:
					break
			elif hit_staff:
				air_run = 0
		if score > best_score:
			best_score = score
			best_dir = u

	# 4) Find exact end of staff (farthest wood/gold pixel along best_dir before continuous air)
	var best_n := Vector2(-best_dir.y, best_dir.x)
	var staff_end_t := 24.0
	var air_run := 0
	for step in range(12, 152):
		var center := cry_pt + best_dir * float(step)
		var cx := int(round(center.x)); var cy := int(round(center.y))
		if cx < 1 or cx >= WORK_W - 1 or cy < 1 or cy >= WORK_H - 1:
			break
		var any_opaque := false
		var any_wood_gold := false
		for perp in range(-7, 8):
			var p := center + best_n * float(perp)
			var px := int(round(p.x)); var py := int(round(p.y))
			if px < 0 or px >= WORK_W or py < 0 or py >= WORK_H:
				continue
			var c := img.get_pixel(px, py)
			if c.a > 0.20:
				any_opaque = true
			if _is_staff_wood(c) or _is_gold_any(c):
				any_wood_gold = true
		if any_wood_gold:
			staff_end_t = float(step)
			air_run = 0
		elif not any_opaque:
			air_run += 1
			if air_run >= 12:
				break

	# 5) Mask the entire straight staff shaft + gold butt-cap while cleanly protecting hands, face, ivory robe, hair
	for step in range(10, int(staff_end_t) + 6):
		var center := cry_pt + best_dir * float(step)
		var max_perp := 9 if step >= int(staff_end_t) - 22 else 8
		for perp in range(-max_perp, max_perp + 1):
			var p := center + best_n * float(perp)
			var px := int(round(p.x)); var py := int(round(p.y))
			if px < 1 or px >= WORK_W - 1 or py < 1 or py >= WORK_H - 1:
				continue
			var ni := py * WORK_W + px
			if wmask[ni] == 1:
				continue
			if (px - head.x) * (px - head.x) + (py - head.y) * (py - head.y) < 19.0 * 19.0:
				continue
			var nc := img.get_pixel(px, py)
			if nc.a < 0.08 or _is_skin(nc) or _is_ivory_robe(nc) or _is_silver_hair(nc):
				continue
			if nc.g > nc.r + 0.05 and nc.b > nc.r + 0.04 and not _is_cyan_crystal(nc):
				continue
			var ap := absf(float(perp))
			var exposed_rod := _near_air(img, px, py, 5)
			if _is_gold_any(nc):
				if ap <= 5.5 or exposed_rod or step >= int(staff_end_t) - 18:
					wmask[ni] = 1
			elif _is_staff_wood(nc):
				if ap <= 4.8 or exposed_rod:
					wmask[ni] = 1
			elif _is_dark_outline(nc):
				if ap <= 4.2 or exposed_rod:
					wmask[ni] = 1

	# Grow 3px into any remaining gold butt-cap pixels at the tail end of the staff
	var tail_pt := cry_pt + best_dir * staff_end_t
	for _gp in range(4):
		var nxt := wmask.duplicate()
		for y in range(1, WORK_H - 1):
			for x in range(1, WORK_W - 1):
				var idx := y * WORK_W + x
				if wmask[idx] == 1:
					continue
				if Vector2(x, y).distance_to(tail_pt) > 18.0:
					continue
				var c := img.get_pixel(x, y)
				if c.a < 0.12 or _is_skin(c) or _is_ivory_robe(c):
					continue
				if _is_gold_any(c) or _is_dark_outline(c):
					if wmask[idx - 1] == 1 or wmask[idx + 1] == 1 or wmask[idx - WORK_W] == 1 or wmask[idx + WORK_W] == 1:
						nxt[idx] = 1
		wmask = nxt

	# 6) Extract lead-hand grip along the exact staff centerline (closest fist to crystal!)
	var grip := cry_pt + best_dir * 42.0
	var fist_t_min := 9999.0
	var fist_pts: Array[Vector2] = []
	for step in range(14, int(staff_end_t) + 2):
		var center := cry_pt + best_dir * float(step)
		for perp in range(-8, 9):
			var p := center + best_n * float(perp)
			var px := int(round(p.x)); var py := int(round(p.y))
			if px < 1 or px >= WORK_W - 1 or py < 1 or py >= WORK_H - 1:
				continue
			if (px - head.x) * (px - head.x) + (py - head.y) * (py - head.y) < 20.0 * 20.0:
				continue
			if _is_skin(img.get_pixel(px, py)):
				fist_pts.append(Vector2(px, py))
				fist_t_min = minf(fist_t_min, float(step))
	if not fist_pts.is_empty():
		# Cluster the lead fist (within 18px of fist_t_min along shaft)
		var fx := 0.0; var fy := 0.0; var fc := 0.0
		for fp: Vector2 in fist_pts:
			var t := (fp - cry_pt).dot(best_dir)
			if t <= fist_t_min + 18.0:
				fx += fp.x; fy += fp.y; fc += 1.0
		if fc >= 2.0:
			grip = Vector2(fx / fc, fy / fc)

	var cleaned := _apply_mask_and_inpaint(img, wmask, 4)
	return {"img": cleaned, "grip": grip, "tip": cry_pt, "has_weapon": true}

# ---- Convert raw grip/tip on 220x198 into Player local pose ----

func _make_pose_dict(grip: Vector2, tip: Vector2, dir: String, flip_x: bool) -> Dictionary:
	var px := (grip.x - 110.0) * 0.42
	var py := SPRITE_OFFSET_Y + (grip.y - 99.0) * 0.42
	var v := tip - grip
	var world_ang := v.angle() if v.length() > 2.0 else 0.0
	var rot := wrapf(world_ang + (3.0 * PI * 0.25 if flip_x else PI * 0.25), -PI, PI)
	var z := 3 if dir in ["n", "ne", "nw"] else 5
	return {
		"x": snappedf(px, 0.1),
		"y": snappedf(py, 0.1),
		"rot": snappedf(rot, 0.001),
		"flip_x": flip_x,
		"z": z,
	}

func _mirror_pose(p: Dictionary, mirror_dir: String) -> Dictionary:
	var flip_m := not bool(p["flip_x"])
	return {
		"x": snappedf(-float(p["x"]), 0.1),
		"y": snappedf(float(p["y"]), 0.1),
		"rot": snappedf(wrapf(-float(p["rot"]), -PI, PI), 0.001),
		"flip_x": flip_m,
		"z": 3 if mirror_dir in ["n", "ne", "nw"] else 5,
	}

func _build_novice_swing_poses() -> Dictionary:
	# Novice (110x99, offset (0,-25), scale 0.84): bare-fist punch frames 0..5
	# Frame 0: ready, Frame 1: coil, Frame 2: high windup raise, Frame 3: full chop strike, Frame 4: follow-through, Frame 5: recover
	var out: Dictionary = {}
	# Define canonical directions s, se, e, ne, n; mirror sw, w, nw cleanly!
	var canon := {
		"s": [
			{"x": 10.2, "y": -16.2, "rot": 0.25,  "flip_x": false, "z": 5},
			{"x": 9.5,  "y": -22.0, "rot": -0.60, "flip_x": false, "z": 5},
			{"x": 8.8,  "y": -26.5, "rot": -1.10, "flip_x": false, "z": 5},
			{"x": 7.0,  "y": -19.5, "rot": 1.35,  "flip_x": false, "z": 5},
			{"x": 8.5,  "y": -17.5, "rot": 1.05,  "flip_x": false, "z": 5},
			{"x": 10.2, "y": -16.2, "rot": 0.25,  "flip_x": false, "z": 5},
		],
		"se": [
			{"x": 9.2,  "y": -16.5, "rot": 0.20,  "flip_x": false, "z": 5},
			{"x": 7.5,  "y": -22.0, "rot": -0.70, "flip_x": false, "z": 5},
			{"x": 9.5,  "y": -26.5, "rot": -1.05, "flip_x": false, "z": 5},
			{"x": 15.5, "y": -22.5, "rot": 1.05,  "flip_x": false, "z": 5},
			{"x": 12.0, "y": -19.5, "rot": 0.85,  "flip_x": false, "z": 5},
			{"x": 9.2,  "y": -16.5, "rot": 0.22,  "flip_x": false, "z": 5},
		],
		"e": [
			{"x": 7.2,  "y": -16.8, "rot": 0.14,  "flip_x": false, "z": 5},
			{"x": 6.0,  "y": -22.5, "rot": -0.80, "flip_x": false, "z": 5},
			{"x": 10.5, "y": -26.5, "rot": -1.05, "flip_x": false, "z": 5},
			{"x": 17.2, "y": -25.8, "rot": 0.85,  "flip_x": false, "z": 5},
			{"x": 13.0, "y": -22.5, "rot": 0.70,  "flip_x": false, "z": 5},
			{"x": 7.2,  "y": -16.8, "rot": 0.20,  "flip_x": false, "z": 5},
		],
		"ne": [
			{"x": 8.8,  "y": -16.5, "rot": -0.15, "flip_x": false, "z": 3},
			{"x": 7.5,  "y": -22.0, "rot": -0.85, "flip_x": false, "z": 3},
			{"x": 10.5, "y": -26.5, "rot": -1.05, "flip_x": false, "z": 3},
			{"x": 16.0, "y": -26.0, "rot": 0.35,  "flip_x": false, "z": 3},
			{"x": 12.5, "y": -23.0, "rot": 0.15,  "flip_x": false, "z": 3},
			{"x": 8.8,  "y": -16.5, "rot": -0.10, "flip_x": false, "z": 3},
		],
		"n": [
			{"x": 10.0, "y": -16.2, "rot": -0.20, "flip_x": false, "z": 3},
			{"x": 10.5, "y": -22.5, "rot": -0.75, "flip_x": false, "z": 3},
			{"x": 11.5, "y": -26.5, "rot": -1.05, "flip_x": false, "z": 3},
			{"x": 15.5, "y": -26.5, "rot": -0.15, "flip_x": false, "z": 3},
			{"x": 12.5, "y": -23.0, "rot": -0.10, "flip_x": false, "z": 3},
			{"x": 10.0, "y": -16.2, "rot": -0.20, "flip_x": false, "z": 3},
		],
	}
	for k in canon.keys():
		out[k] = canon[k]
	for pair: Array in [["se", "sw"], ["e", "w"], ["ne", "nw"]]:
		var src_k: String = str(pair[0])
		var dst_k: String = str(pair[1])
		var arr: Array = []
		for p: Dictionary in canon[src_k]:
			arr.append(_mirror_pose(p, dst_k))
		out[dst_k] = arr
	return out

func _draw_line_px(img: Image, a: Vector2, b: Vector2, col: Color) -> void:
	var steps := maxi(1, int(a.distance_to(b)))
	var w := img.get_width(); var h := img.get_height()
	for i in range(steps + 1):
		var p := a.lerp(b, float(i) / float(steps))
		var x := int(round(p.x)); var y := int(round(p.y))
		if x >= 0 and x < w and y >= 0 and y < h:
			img.set_pixel(x, y, col)

func _draw_dot_px(img: Image, c: Vector2, r: int, col: Color) -> void:
	var w := img.get_width(); var h := img.get_height()
	var cx := int(round(c.x)); var cy := int(round(c.y))
	for dy in range(-r, r + 1):
		for dx in range(-r, r + 1):
			if dx * dx + dy * dy <= r * r:
				var x := cx + dx; var y := cy + dy
				if x >= 0 and x < w and y >= 0 and y < h:
					img.set_pixel(x, y, col)

func _make_checker(w: int, h: int, sky: bool = false) -> Image:
	var img := Image.create_empty(w, h, false, Image.FORMAT_RGBA8)
	for y in range(h):
		for x in range(w):
			var ck := ((x / 8) + (y / 8)) % 2 == 0
			if sky:
				img.set_pixel(x, y, Color(0.58, 0.78, 0.96, 1.0) if ck else Color(0.52, 0.73, 0.93, 1.0))
			else:
				img.set_pixel(x, y, Color(0.16, 0.19, 0.25, 1.0) if ck else Color(0.11, 0.13, 0.18, 1.0))
	return img

func _run_all() -> void:
	var specs: Array[Dictionary] = [
		{"job": "swordsman", "cn": "劍士", "act": "揮劍", "dst": "swordsman_unarmed"},
		{"job": "scout", "cn": "刺客", "act": "雙刃斬", "dst": "scout_unarmed"},
		{"job": "wind_mage", "cn": "風術師", "act": "法杖風擊", "dst": "wind_mage_unarmed"},
	]

	# Preview sheet: 3 classes x 3 key dirs (s, e, n) x 6 frames = 9 rows x 6 cols
	var prev_dark := _make_checker(6 * CHAR_OUT_W, 9 * CHAR_OUT_H, false)
	var prev_sky := _make_checker(6 * CHAR_OUT_W, 9 * CHAR_OUT_H, true)
	var prev_vec := _make_checker(6 * CHAR_OUT_W, 9 * CHAR_OUT_H, false)
	var prev_diag := _make_checker(6 * CHAR_OUT_W, 6 * CHAR_OUT_H, true)
	var all_poses: Dictionary = {}
	var total_png := 0

	for si in range(specs.size()):
		var sp: Dictionary = specs[si]
		var job: String = str(sp["job"])
		var cn: String = str(sp["cn"])
		var act_cn: String = str(sp["act"])
		var dst_dir: String = OUT_ROOT + "/characters/" + str(sp["dst"])
		DirAccess.make_dir_recursive_absolute(dst_dir)

		var job_poses: Dictionary = {}
		for cd: Dictionary in CANON_DIRS:
			var d_src: String = str(cd["src"])
			var d_dst: String = str(cd["dst"])
			var m_dst: String = str(cd["mirror_dst"])
			var dir_frames: Array = []
			var mir_frames: Array = []

			# Determine clean flip_x for this class & direction
			var flip_c := false
			if job == "swordsman" and d_dst == "s":
				flip_c = true # Swordsman's sword hand is viewer-left on S (viewer-right on N/E/SE/NE)

			for f in range(6):
				var src_path := "%s/%s/%s/%s/%02d.png" % [ArtPaths.root().path_join(CHARACTER_DIR), cn, act_cn, d_src, f + 1]
				var raw := Image.load_from_file(src_path)
				if raw == null:
					push_error("Missing attack frame: " + src_path)
					continue
				_strip_magenta(raw)
				var hi := _resize_clean(raw, WORK_W, WORK_H)
				var res: Dictionary
				if job == "swordsman":
					res = _remove_swordsman_attack(hi)
				elif job == "scout":
					res = _remove_scout_attack(hi, d_dst, f)
				else:
					res = _remove_wind_mage_attack(hi)

				var res_img: Image = res["img"] as Image
				var res_grip: Vector2 = res["grip"] as Vector2
				var res_tip: Vector2 = res["tip"] as Vector2

				var lo := _resize_clean(res_img, CHAR_OUT_W, CHAR_OUT_H)
				lo.save_png("%s/attack_%s_%d.png" % [dst_dir, d_dst, f])
				total_png += 1

				var pose := _make_pose_dict(res_grip, res_tip, d_dst, flip_c)
				dir_frames.append(pose)

				# Stamp preview for s (row +0), e (row +1), n (row +2)
				var row_off := -1
				if d_dst == "s":
					row_off = 0
				elif d_dst == "e":
					row_off = 1
				elif d_dst == "n":
					row_off = 2
				if row_off >= 0:
					var ox := f * CHAR_OUT_W
					var oy := (si * 3 + row_off) * CHAR_OUT_H
					prev_dark.blend_rect(lo, Rect2i(0, 0, CHAR_OUT_W, CHAR_OUT_H), Vector2i(ox, oy))
					prev_sky.blend_rect(lo, Rect2i(0, 0, CHAR_OUT_W, CHAR_OUT_H), Vector2i(ox, oy))
					prev_vec.blend_rect(lo, Rect2i(0, 0, CHAR_OUT_W, CHAR_OUT_H), Vector2i(ox, oy))
					var g_lo := Vector2(ox, oy) + res_grip * 0.5
					var t_lo := Vector2(ox, oy) + res_tip * 0.5
					_draw_line_px(prev_vec, g_lo, t_lo, Color(1.0, 0.9, 0.15, 1.0))
					_draw_dot_px(prev_vec, g_lo, 2, Color(0.15, 1.0, 0.35, 1.0))
					_draw_dot_px(prev_vec, t_lo, 2, Color(1.0, 0.25, 0.25, 1.0))
				elif d_dst == "se" or d_dst == "ne":
					var dr := 0 if d_dst == "se" else 1
					prev_diag.blend_rect(lo, Rect2i(0, 0, CHAR_OUT_W, CHAR_OUT_H), Vector2i(f * CHAR_OUT_W, (si * 2 + dr) * CHAR_OUT_H))

				if m_dst != "":
					var mir: Image = lo.duplicate() as Image
					mir.flip_x()
					mir.save_png("%s/attack_%s_%d.png" % [dst_dir, m_dst, f])
					total_png += 1
					mir_frames.append(_mirror_pose(pose, m_dst))

			job_poses[d_dst] = dir_frames
			if m_dst != "":
				job_poses[m_dst] = mir_frames

		all_poses[job] = job_poses
		print("Generated unarmed attack frames for %s (48 PNGs + 8x6 poses)" % job)

	all_poses["novice"] = _build_novice_swing_poses()

	var json_path := OUT_ROOT + "/characters/tool_swing_poses.json"
	var jf := FileAccess.open(json_path, FileAccess.WRITE)
	jf.store_string(JSON.stringify(all_poses, "\t"))
	jf.close()

	prev_dark.save_png(ArtPaths.preview_dir() + "/preview_unarmed_attack.png")
	prev_sky.save_png(ArtPaths.preview_dir() + "/preview_unarmed_attack_sky.png")
	prev_vec.save_png(ArtPaths.preview_dir() + "/preview_swing_vectors.png")
	prev_diag.save_png(ArtPaths.preview_dir() + "/preview_unarmed_attack_diag.png")
	print("DONE: %d unarmed attack PNGs + %s + preview sheets" % [total_png, json_path])
