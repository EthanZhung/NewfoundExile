extends RefCounted
## HD-ART-01 (DEC-386): a 2x picture in place of a normal one. It reports the normal size, so every
## scale, region, offset and collision that was made for the normal picture stays valid.
## Made by tools/upscale_art.py, tools/draw_slimes.py (8x and 4x) and tools/pack_hd_art.gd; switched in data/config/hd_art.json.

const NORMAL_DIR := "res://assets/"
const HD_DIR := "res://assets/hd/"

static func enabled(kind: String) -> bool:
	var tree := Engine.get_main_loop() as SceneTree
	var art: Node = tree.root.get_node_or_null("PixelArt") if tree != null else null
	return art != null and bool(art.call("hd_enabled", kind))

## The 2x picture of `path` when there is one and its kind is switched on, else null.
static func find(path: String, kind: String) -> Texture2D:
	var hd_path := HD_DIR + path.trim_prefix(NORMAL_DIR).get_basename() + ".res"
	if not enabled(kind) or not ResourceLoader.exists(hd_path):
		return null
	var tex := load(hd_path) as ImageTexture
	if tex != null and not tex.has_meta("world_size"): # once per load, the file cannot store it
		tex.set_meta("world_size", true)
		tex.set_size_override(Vector2i(tex.get_size() / float(tex.get_meta("density", 2))))
	return tex

static func sharp(path: String, kind: String) -> Texture2D:
	var tex := find(path, kind)
	if tex != null:
		return tex
	return load(path) as Texture2D if ResourceLoader.exists(path) else null

## 2x pictures are smooth drawings: whole-pixel sampling would make their lines uneven.
static func smooth(item: CanvasItem, kind: String) -> void:
	if enabled(kind):
		item.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
