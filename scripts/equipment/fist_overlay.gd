extends RefCounted
## Fist-front layer for held weapons (WP-003).
##
## v2 characters are drawn unarmed with solid fists and the weapon is an overlay sprite, so a
## weapon drawn on top of the body hides the fingers and looks like it floats next to the hand.
## This cuts the weapon fist out of the current body frame (skin-coloured blob around the hand
## anchor plus its 1px outline) so it can be drawn again *above* the weapon: the handle then
## disappears into the fist and the weapon reads as gripped.
##
## Results are cached per (frame texture, anchor pixel).

const MAX_RADIUS := 6.0
const SEED_RADIUS := 3
const CACHE_LIMIT := 512

static var _cache: Dictionary = {}
static var _images: Dictionary = {}

## Canvas pixel (110x99 frame space) for a player-local anchor.
static func local_to_canvas(p: Vector2, sprite_offset: Vector2, sprite_scale: float, canvas_center: Vector2) -> Vector2:
	return canvas_center + (p - sprite_offset) / maxf(0.001, sprite_scale)

static func clear_cache() -> void:
	_cache.clear()
	_images.clear()

## Returns {"tex": ImageTexture, "rect": Rect2i} with the fist patch for `frame_tex` around
## canvas pixel `center`, or an empty Dictionary when no fist is found there.
static func get_patch(frame_tex: Texture2D, center: Vector2) -> Dictionary:
	if frame_tex == null:
		return {}
	var cx := int(round(center.x))
	var cy := int(round(center.y))
	var key := "%s|%d|%d" % [_picture_id(frame_tex), cx, cy]
	if _cache.has(key):
		return _cache[key]
	var img := _image_for(frame_tex)
	var result := {}
	if img != null:
		result = _build_patch(img, Vector2i(cx, cy))
	if _cache.size() >= CACHE_LIMIT:
		_cache.clear()
	_cache[key] = result
	return result

## Frames cut from one sheet share its RID, so the place on the sheet belongs to the name.
static func _picture_id(tex: Texture2D) -> String:
	return "%d%s" % [tex.get_rid().get_id(), (tex as AtlasTexture).region if tex is AtlasTexture else ""]

static func _image_for(tex: Texture2D) -> Image:
	var rid := _picture_id(tex)
	var region := Rect2()
	if _images.has(rid):
		return _images[rid]
	# A 2x picture (DEC-386) is measured on the normal one: anchors and radii are in its pixels.
	if tex.has_meta("normal_picture"):
		region = tex.get_meta("normal_region", Rect2())
		tex = load(str(tex.get_meta("normal_picture")))
	var img: Image = tex.get_image()
	if img != null:
		if img.is_compressed():
			img = img.duplicate()
			img.decompress()
		if img.get_format() != Image.FORMAT_RGBA8:
			img = img.duplicate()
			img.convert(Image.FORMAT_RGBA8)
		if region.has_area():
			img = img.get_region(Rect2i(region))
	if _images.size() >= CACHE_LIMIT:
		_images.clear()
	_images[rid] = img
	return img

static func is_skin(c: Color) -> bool:
	if c.a < 0.6:
		return false
	return (c.h < 0.13 or c.h > 0.96) and c.s > 0.08 and c.s < 0.7 and c.v > 0.42

static func _build_patch(img: Image, center: Vector2i) -> Dictionary:
	var w := img.get_width()
	var h := img.get_height()
	# Seed: nearest skin pixel to the anchor.
	var seed := Vector2i(-1, -1)
	var best := 1e9
	for dy in range(-SEED_RADIUS, SEED_RADIUS + 1):
		for dx in range(-SEED_RADIUS, SEED_RADIUS + 1):
			var p := center + Vector2i(dx, dy)
			if p.x < 0 or p.y < 0 or p.x >= w or p.y >= h:
				continue
			if is_skin(img.get_pixelv(p)):
				var d := float(dx * dx + dy * dy)
				if d < best:
					best = d
					seed = p
	if seed.x < 0:
		return {}
	# Flood fill the skin blob, limited to MAX_RADIUS around the seed.
	var r2 := MAX_RADIUS * MAX_RADIUS
	var mask := {}
	var stack: Array[Vector2i] = [seed]
	while not stack.is_empty():
		var p: Vector2i = stack.pop_back()
		if mask.has(p):
			continue
		if p.x < 0 or p.y < 0 or p.x >= w or p.y >= h:
			continue
		if Vector2(p - seed).length_squared() > r2:
			continue
		if not is_skin(img.get_pixelv(p)):
			continue
		mask[p] = true
		stack.append(p + Vector2i(1, 0))
		stack.append(p + Vector2i(-1, 0))
		stack.append(p + Vector2i(0, 1))
		stack.append(p + Vector2i(0, -1))
	if mask.size() < 3:
		return {}
	# Add the fist's outline: opaque non-skin pixels touching the blob.
	var outline := {}
	for p: Vector2i in mask.keys():
		for off: Vector2i in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
			var q: Vector2i = p + off
			if q.x < 0 or q.y < 0 or q.x >= w or q.y >= h or mask.has(q):
				continue
			if img.get_pixelv(q).a >= 0.6:
				outline[q] = true
	var all_px: Array = mask.keys() + outline.keys()
	var min_p := Vector2i(w, h)
	var max_p := Vector2i(-1, -1)
	for p: Vector2i in all_px:
		min_p = Vector2i(mini(min_p.x, p.x), mini(min_p.y, p.y))
		max_p = Vector2i(maxi(max_p.x, p.x), maxi(max_p.y, p.y))
	var size := max_p - min_p + Vector2i.ONE
	var patch := Image.create(size.x, size.y, false, Image.FORMAT_RGBA8)
	patch.fill(Color(0, 0, 0, 0))
	for p: Vector2i in all_px:
		patch.set_pixelv(p - min_p, img.get_pixelv(p))
	var sum := Vector2.ZERO
	for p: Vector2i in mask.keys():
		sum += Vector2(p) + Vector2(0.5, 0.5)
	var centroid := sum / float(mask.size())
	return {"tex": ImageTexture.create_from_image(patch), "rect": Rect2i(min_p, size), "pixels": mask.size(), "centroid": centroid}
