extends SceneTree
## Generates per-frame weapon-hand anchors for the v2 character sprites.
##
## Usage (from the project folder):
##   godot --headless --path . --script res://tools/gen_hand_anchors.gd
##   godot --headless --path . --script res://tools/gen_hand_anchors.gd -- --sheets=<abs_dir>
##
## Output: res://assets/characters/hand_anchors.json
## Manual tweaks go in res://assets/characters/hand_anchor_overrides.json (never overwritten).
##
## How it works: every v2 frame is drawn unarmed with bare fists. The skin palette is sampled
## from the character's face (idle_s), then skin blobs inside the arm band of each frame are
## found and the blob furthest towards the weapon side is taken as the weapon fist. Each
## animation is then cleaned up: frames that failed or jumped too far from the direction's
## resting fist are replaced by interpolation, so the held weapon never snaps.

const HandAnchors = preload("res://scripts/equipment/hand_anchors.gd")

const JOBS: Array[String] = ["novice", "warrior", "ninja", "lancer", "mechanist", "druid", "mage"]
const GENDERS: Array[String] = ["male", "female"]
const ANIMS: Array[String] = ["idle", "walk", "attack", "jump"]
const FRAME_COUNT := 6
const CANVAS := Vector2i(110, 99)

## Arm band relative to the opaque bounding box of the frame (0 = top of hair, 1 = feet).
const BAND_TOP := 0.36
const BAND_BOTTOM := 0.70
## Max distance (canvas px) a frame may stray from the direction's resting fist before it is
## treated as a mis-detection. Attacks are allowed to reach much further (punch extension).
const MAX_DEV_PX := {"idle": 6.0, "walk": 7.0, "jump": 9.0, "attack": 26.0}
const SKIN_TOLERANCE := 28.0
const MIN_BLOB_PX := 3
## Edge mode (gloved/wrapped hands): narrower band so knees and shoulder pads are skipped.
const EDGE_BAND_TOP := 0.42
const EDGE_BAND_BOTTOM := 0.64
const EDGE_LOW_BIAS := 0.3
## A character uses skin mode when at least this share of its idle/walk frames find a fist.
const SKIN_MODE_MIN_RATE := 0.75

var _sheet_dir := ""
var _stats := {"frames": 0, "detected": 0, "repaired": 0}

func _initialize() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--sheets="):
			_sheet_dir = arg.substr(9)
	var out := {
		"version": 1,
		"generator": "tools/gen_hand_anchors.gd",
		"space": "player-local px (sprite offset (0,-25), scale 0.84, centered 110x99 canvas)",
		"jobs": {},
	}
	for job in JOBS:
		var per_gender := {}
		for gender in GENDERS:
			var dir_path := "res://assets/characters/v2/%s/%s" % [job, gender]
			if not FileAccess.file_exists(dir_path + "/jump_s_0.png"):
				continue
			per_gender[gender] = _process_character(job, gender, dir_path)
		if not per_gender.is_empty():
			out["jobs"][job] = per_gender
	var f := FileAccess.open(HandAnchors.ANCHORS_PATH, FileAccess.WRITE)
	f.store_string(JSON.stringify(out, "\t", false))
	f.close()
	for job in out["jobs"].keys():
		for g in out["jobs"][job].keys():
			print("  %s/%s mode=%s" % [job, g, out["jobs"][job][g]["_mode"]])
	print("GEN_HAND_ANCHORS frames=%d detected=%d repaired=%d -> %s" % [
		_stats["frames"], _stats["detected"], _stats["repaired"], HandAnchors.ANCHORS_PATH])
	quit(0)

func _load(path: String) -> Image:
	var img := Image.load_from_file(ProjectSettings.globalize_path(path))
	if img != null and img.is_compressed():
		img.decompress()
	if img != null:
		img.convert(Image.FORMAT_RGBA8)
	return img

func _src_name(anim: String) -> String:
	return "jump" if anim == "idle" else anim

func _process_character(job: String, gender: String, dir_path: String) -> Dictionary:
	var face := _load(dir_path + "/jump_s_0.png")
	var palette := _face_palette(face, false)
	var mode := "skin" if _skin_rate(dir_path, palette) >= SKIN_MODE_MIN_RATE else ""
	if mode == "":
		palette = _face_palette(face, true)
		mode = "skin_wide" if _skin_rate(dir_path, palette) >= SKIN_MODE_MIN_RATE else "edge"
	var result := {"_mode": mode}
	var debug_rows: Array = []
	for dir in HandAnchors.DIRS8:
		var side := HandAnchors.weapon_side(dir)
		var raw := {}
		for anim in ANIMS:
			var n := 1 if anim == "idle" else FRAME_COUNT
			var pts: Array = []
			var imgs: Array = []
			for i in range(n):
				var img := _load("%s/%s_%s_%d.png" % [dir_path, _src_name(anim), dir, i])
				imgs.append(img)
				pts.append(_detect(img, side, palette, mode) if img != null else null)
			raw[anim] = {"pts": pts, "imgs": imgs}
		# Resting fist for this direction = median of idle + walk detections.
		var rest_pool: Array = []
		for anim in ["idle", "walk"]:
			for p in raw[anim]["pts"]:
				if p != null:
					rest_pool.append(p)
		var rest: Vector2 = _median(rest_pool) if not rest_pool.is_empty() else _default_rest(dir, side)
		for anim in ANIMS:
			var cleaned := _clean(raw[anim]["pts"], rest, float(MAX_DEV_PX[anim]))
			if anim == "walk":
				# Walk cycles loop: a cyclic median removes single-frame mis-detections, then a
				# light blur keeps the fist swinging smoothly instead of twitching.
				cleaned = _smooth_cyclic(_median3_cyclic(cleaned))
			var arr: Array = []
			for p: Vector2 in cleaned:
				var local := HandAnchors.canvas_to_local(p)
				arr.append([snappedf(local.x, 0.1), snappedf(local.y, 0.1)])
			result["%s_%s" % [anim, dir]] = arr
			if _sheet_dir != "":
				debug_rows.append({"label": "%s_%s" % [anim, dir], "imgs": raw[anim]["imgs"], "raw": raw[anim]["pts"], "pts": cleaned})
	if _sheet_dir != "":
		_write_sheet(job, gender, debug_rows)
	return result

func _skin_rate(dir_path: String, palette: Array) -> float:
	var hits := 0
	var total := 0
	for dir in ["s", "se", "e", "w", "sw"]:
		var side := HandAnchors.weapon_side(dir)
		for i in range(FRAME_COUNT):
			var img := _load("%s/walk_%s_%d.png" % [dir_path, dir, i])
			if img == null:
				continue
			total += 1
			var used := img.get_used_rect()
			var p: Variant = _detect_skin(img, used, side, palette)
			# A "fist" sitting on the body centre line is almost always the face/neck palette
			# bleeding into clothing, not a real hand.
			if p != null and absf((p as Vector2).x - (used.position.x + used.size.x * 0.5)) >= 4.0:
				hits += 1
	return float(hits) / float(maxi(1, total))

func _default_rest(dir: String, side: int) -> Vector2:
	# Fallback when nothing is visible at all (pure back view): mirror of the generic novice fist.
	var y := 60.0
	return Vector2(55.0 + side * 12.0, y)

func _face_palette(img: Image, wide: bool) -> Array:
	var used := img.get_used_rect()
	var top := used.position.y
	var h := used.size.y
	var cx := used.position.x + used.size.x / 2
	var counts := {}
	for y in range(int(top + 0.14 * h), int(top + 0.30 * h)):
		for x in range(cx - 7, cx + 8):
			var c := img.get_pixel(x, y)
			if c.a < 0.78:
				continue
			if (c.h < 0.13 or c.h > 0.97) and c.s > 0.08 and c.s < 0.65 and c.v > 0.5:
				var key := c.to_rgba32()
				counts[key] = int(counts.get(key, 0)) + 1
	var keys := counts.keys()
	keys.sort_custom(func(a, b): return counts[a] > counts[b])
	var pal: Array = []
	for i in range(mini(8 if wide else 6, keys.size())):
		var c := Color.hex(keys[i])
		pal.append(c)
		if wide:
			# Fists are often a little more shaded / lit than the face.
			pal.append(c.darkened(0.22))
			pal.append(c.lightened(0.12))
	return pal

func _is_skin(c: Color, pal: Array) -> bool:
	var tol := SKIN_TOLERANCE / 255.0
	var tol2 := tol * tol
	for p: Color in pal:
		var dr := c.r - p.r
		var dg := c.g - p.g
		var db := c.b - p.b
		if dr * dr + dg * dg + db * db <= tol2:
			return true
	return false

## Fist detection. Mode "skin": skin-coloured blob on the weapon side (bare hands).
## Mode "edge": outermost silhouette point of the arm band on the weapon side (gloved hands).
func _detect(img: Image, side: int, pal: Array, mode: String) -> Variant:
	_stats["frames"] += 1
	var used := img.get_used_rect()
	if used.size.y <= 0:
		return null
	var p: Variant = _detect_skin(img, used, side, pal) if mode.begins_with("skin") else _detect_edge(img, used, side)
	if p != null:
		_stats["detected"] += 1
	return p

func _detect_skin(img: Image, used: Rect2i, side: int, pal: Array) -> Variant:
	if pal.is_empty():
		return null
	var y0 := int(used.position.y + BAND_TOP * used.size.y)
	var y1 := int(used.position.y + BAND_BOTTOM * used.size.y)
	var body_cx := float(used.position.x) + float(used.size.x) * 0.5
	var mask := {}
	for y in range(y0, y1):
		for x in range(img.get_width()):
			var c := img.get_pixel(x, y)
			if c.a >= 0.78 and _is_skin(c, pal):
				mask[Vector2i(x, y)] = true
	var seen := {}
	var best_c := Vector2.ZERO
	var best_score := -INF
	for start: Vector2i in mask.keys():
		if seen.has(start):
			continue
		var stack: Array[Vector2i] = [start]
		seen[start] = true
		var sum := Vector2.ZERO
		var count := 0
		while not stack.is_empty():
			var q: Vector2i = stack.pop_back()
			sum += Vector2(q)
			count += 1
			for dx in [-1, 0, 1]:
				for dy in [-1, 0, 1]:
					var nb := Vector2i(q.x + dx, q.y + dy)
					if mask.has(nb) and not seen.has(nb):
						seen[nb] = true
						stack.append(nb)
		if count < MIN_BLOB_PX:
			continue
		var c := sum / float(count)
		# Only fists on the weapon side of the body count; never fall back to the other hand.
		if (c.x - body_cx) * side < -1.5:
			continue
		var score := c.x * side
		if score > best_score:
			best_score = score
			best_c = c
	if best_score == -INF:
		return null
	return best_c + Vector2(0.5, 0.5)

func _detect_edge(img: Image, used: Rect2i, side: int) -> Variant:
	var y0 := int(used.position.y + EDGE_BAND_TOP * used.size.y)
	var y1 := int(used.position.y + EDGE_BAND_BOTTOM * used.size.y)
	var best := Vector2i(-1, -1)
	var best_score := -INF
	for y in range(y0, y1):
		var xs := range(img.get_width() - 1, -1, -1) if side > 0 else range(img.get_width())
		for x in xs:
			if img.get_pixel(x, y).a >= 0.5:
				var score := float(x * side) + EDGE_LOW_BIAS * float(y - y0)
				if score > best_score:
					best_score = score
					best = Vector2i(x, y)
				break
	if best.x < 0:
		return null
	# Centre of the fist: average the opaque pixels within a small box just inside the edge.
	var sum := Vector2.ZERO
	var count := 0
	for y in range(best.y - 2, best.y + 3):
		for x in range(best.x - side * 4, best.x + side):
			if x < 0 or y < 0 or x >= img.get_width() or y >= img.get_height():
				continue
			if img.get_pixel(x, y).a >= 0.5:
				sum += Vector2(x, y)
				count += 1
	if count == 0:
		return Vector2(best) + Vector2(0.5, 0.5)
	return sum / float(count) + Vector2(0.5, 0.5)

func _median(pts: Array) -> Vector2:
	var xs: Array = []
	var ys: Array = []
	for p: Vector2 in pts:
		xs.append(p.x)
		ys.append(p.y)
	xs.sort()
	ys.sort()
	return Vector2(xs[xs.size() / 2], ys[ys.size() / 2])

func _clean(pts: Array, rest: Vector2, max_dev: float) -> Array:
	var n := pts.size()
	var ok: Array = []
	for p in pts:
		ok.append(p != null and (p as Vector2).distance_to(rest) <= max_dev)
	var out: Array = []
	for i in range(n):
		if ok[i]:
			out.append(pts[i])
			continue
		_stats["repaired"] += 1
		var prev := -1
		var next := -1
		for k in range(i - 1, -1, -1):
			if ok[k]:
				prev = k
				break
		for k in range(i + 1, n):
			if ok[k]:
				next = k
				break
		if prev >= 0 and next >= 0:
			var t := float(i - prev) / float(next - prev)
			out.append((pts[prev] as Vector2).lerp(pts[next], t))
		elif prev >= 0:
			out.append(pts[prev])
		elif next >= 0:
			out.append(pts[next])
		else:
			out.append(rest)
	return out

func _median3_cyclic(pts: Array) -> Array:
	var n := pts.size()
	if n < 3:
		return pts
	var out: Array = []
	for i in range(n):
		var a: Vector2 = pts[(i - 1 + n) % n]
		var b: Vector2 = pts[i]
		var c: Vector2 = pts[(i + 1) % n]
		out.append(Vector2(_mid(a.x, b.x, c.x), _mid(a.y, b.y, c.y)))
	return out

func _mid(a: float, b: float, c: float) -> float:
	return maxf(minf(a, b), minf(maxf(a, b), c))

func _smooth_cyclic(pts: Array) -> Array:
	var n := pts.size()
	if n < 3:
		return pts
	var out: Array = []
	for i in range(n):
		var a: Vector2 = pts[(i - 1 + n) % n]
		var b: Vector2 = pts[i]
		var c: Vector2 = pts[(i + 1) % n]
		out.append(a * 0.25 + b * 0.5 + c * 0.25)
	return out

func _write_sheet(job: String, gender: String, rows: Array) -> void:
	const CW := 60
	const CH := 70
	const CROP := Rect2i(25, 18, 60, 70)
	const ZOOM := 3
	var sheet := Image.create(CW * FRAME_COUNT, CH * rows.size(), false, Image.FORMAT_RGBA8)
	sheet.fill(Color(0.16, 0.35, 0.16))
	for r in range(rows.size()):
		var row: Dictionary = rows[r]
		for c in range(row["imgs"].size()):
			var img: Image = row["imgs"][c]
			if img == null:
				continue
			var cell := Vector2i(c * CW, r * CH)
			sheet.blend_rect(img, CROP, cell)
			var raw = row["raw"][c]
			if raw != null:
				_mark(sheet, cell + Vector2i((raw as Vector2) - Vector2(CROP.position)), Color(1, 1, 0))
			_mark(sheet, cell + Vector2i((row["pts"][c] as Vector2) - Vector2(CROP.position)), Color(1, 0, 1))
	sheet.resize(sheet.get_width() * ZOOM, sheet.get_height() * ZOOM, Image.INTERPOLATE_NEAREST)
	DirAccess.make_dir_recursive_absolute(_sheet_dir)
	sheet.save_png("%s/hand_anchors_%s_%s.png" % [_sheet_dir, job, gender])

func _mark(img: Image, p: Vector2i, col: Color) -> void:
	for d in [Vector2i(-2, 0), Vector2i(2, 0), Vector2i(0, -2), Vector2i(0, 2), Vector2i(-1, -1), Vector2i(1, 1), Vector2i(1, -1), Vector2i(-1, 1)]:
		var q: Vector2i = p + d
		if q.x >= 0 and q.y >= 0 and q.x < img.get_width() and q.y < img.get_height():
			img.set_pixelv(q, col)
