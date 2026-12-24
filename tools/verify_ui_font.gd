extends SceneTree
## DEC-372: the Chinese font registered at start-up is the one Godot would pick by itself, glyph for
## glyph, and Chinese labels no longer cost a system font search each.

const FOLDERS := ["res://scripts", "res://scripts/ui", "res://scripts/core", "res://scripts/enemies",
	"res://scripts/equipment", "res://scripts/skills", "res://scripts/combat", "res://data/config"]

var _checks := 0
var _failures := 0

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	var ui_font: Node = root.get_node("UiFont")
	var registered: FontFile = ui_font.cjk_font
	if registered == null:
		print("VERIFY_UI_FONT nothing registered: this computer has no separate Chinese font")
		ThemeDB.fallback_font.fallbacks = [] as Array[Font]
	else:
		_check(ThemeDB.fallback_font.fallbacks.has(registered), "the font is a fallback of the default font")
		_check(ui_font.install() and ThemeDB.fallback_font.fallbacks.count(registered) == 1, "installing again adds nothing")
		var fast := _label_ms("星環大陸裝備")
		var chars := _game_hanzi()
		var now := {}
		for c: String in chars:
			now[c] = _glyph(c)
		ThemeDB.fallback_font.fallbacks = [] as Array[Font]
		var other: Array[String] = []
		for c: String in chars:
			if _glyph(c) != now[c]:
				other.append(c)
		_check(chars.size() > 500 and other.is_empty(), "%d Chinese characters keep their font, glyph, width and height (changed: %s)" % [chars.size(), str(other)])
		var slow := _label_ms("星環大陸裝備")
		print("VERIFY_UI_FONT_PERF label_ms registered=%.3f system_search=%.3f" % [fast, slow])
		_check(fast <= slow * 1.5, "a Chinese label is not slower than before (%.3f / %.3f ms)" % [fast, slow])
	print("VERIFY_UI_FONT %d checks, %d failures" % [_checks, _failures])
	quit(1 if _failures > 0 else 0)

## Every Han character and full-width mark in the game's scripts and config. Symbols such as arrows
## are left out: they may come from the Chinese font now instead of a symbol font.
func _game_hanzi() -> Array:
	var out := {}
	for folder: String in FOLDERS:
		for file in DirAccess.get_files_at(folder):
			if file.get_extension() in ["gd", "json"]:
				for c in FileAccess.get_file_as_string(folder.path_join(file)):
					var u := c.unicode_at(0)
					if (u >= 0x3000 and u <= 0x9FFF) or (u >= 0xFF00 and u <= 0xFFEF):
						out[c] = true
	return out.keys()

func _glyph(text: String) -> String:
	var ts := TextServerManager.get_primary_interface()
	var shaped := ts.create_shaped_text()
	ts.shaped_text_add_string(shaped, text, ThemeDB.fallback_font.get_rids(), 20)
	ts.shaped_text_shape(shaped)
	var out := "%.2f/%.2f" % [ts.shaped_text_get_ascent(shaped), ts.shaped_text_get_descent(shaped)]
	for g: Dictionary in ts.shaped_text_get_glyphs(shaped):
		var font: RID = g["font_rid"]
		out += " %s %d %.2f" % [ts.font_get_name(font) if font.is_valid() else "none", int(g["index"]), float(g["advance"])]
	ts.free_rid(shaped)
	return out

func _label_ms(text: String) -> float:
	var best := INF
	for i in 40:
		var start := Time.get_ticks_usec()
		var label := Label.new()
		label.text = text + str(i)
		root.add_child(label)
		label.get_combined_minimum_size()
		best = minf(best, float(Time.get_ticks_usec() - start) / 1000.0)
		label.free()
	return best

func _check(ok: bool, context: String) -> void:
	_checks += 1
	if not ok:
		_failures += 1
		printerr("[FAIL] %s" % context)
