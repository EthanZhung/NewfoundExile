extends Node

## PERF-TEXT-01 / DEC-372: Chinese text without a per-label system font search.
## The project ships no Chinese font, so Godot looks one up in the operating system each time a text
## is shaped (1.5 to 2 ms per label, against 0.1 ms for Latin text). At start-up this asks Godot once
## which font it picks and registers that same font as a fallback of the default font, so the look
## stays the same. If the exact font cannot be found again nothing is registered.

const SAMPLE := "星"

## Font registered by install(); null while the engine still searches by itself.
var cjk_font: FontFile

func _ready() -> void:
	install()

func install() -> bool:
	var base := ThemeDB.fallback_font as FontFile
	if base == null or cjk_font != null:
		return cjk_font != null
	var picked := picked_font(SAMPLE)
	if not picked.is_valid() or base.get_rids().has(picked):
		return false # no Chinese font on this computer, or the default font already has the glyphs
	var ts := TextServerManager.get_primary_interface()
	var italic := bool(base.get_font_style() & TextServer.FONT_ITALIC)
	for path: String in OS.get_system_font_path_for_text(base.get_font_name(), SAMPLE,
			TranslationServer.get_locale(), "Hani", base.get_font_weight(), base.get_font_stretch(), italic):
		var font := FontFile.new()
		if font.load_dynamic_font(path) != OK:
			continue
		font.set_face_index(0, ts.font_get_face_index(picked))
		var rid: RID = font.get_rids()[0]
		if ts.font_get_name(rid) != ts.font_get_name(picked) or ts.font_get_weight(rid) != ts.font_get_weight(picked) \
				or not ts.font_has_char(rid, SAMPLE.unicode_at(0)):
			continue
		font.antialiasing = ts.font_get_antialiasing(picked)
		font.hinting = ts.font_get_hinting(picked)
		font.subpixel_positioning = ts.font_get_subpixel_positioning(picked)
		font.force_autohinter = ts.font_is_force_autohinter(picked)
		font.generate_mipmaps = ts.font_get_generate_mipmaps(picked)
		font.multichannel_signed_distance_field = ts.font_is_multichannel_signed_distance_field(picked)
		font.set_embolden(0, ts.font_get_embolden(picked))
		font.set_transform(0, ts.font_get_transform(picked))
		var fallbacks := base.fallbacks.duplicate()
		fallbacks.append(font)
		base.fallbacks = fallbacks
		cjk_font = font
		return true
	return false

## The font Godot draws `text` with, found by shaping it with the default font.
static func picked_font(text: String) -> RID:
	var ts := TextServerManager.get_primary_interface()
	var shaped := ts.create_shaped_text()
	ts.shaped_text_add_string(shaped, text, ThemeDB.fallback_font.get_rids(), 16)
	ts.shaped_text_shape(shaped)
	var out := RID()
	for glyph: Dictionary in ts.shaped_text_get_glyphs(shaped):
		out = glyph["font_rid"]
	ts.free_rid(shaped)
	return out
