extends SceneTree

const ASSETS := {
	"origin_floor": ["res://assets/onboarding/origin_floor.png", Vector2i(32, 32)],
	"origin_wall": ["res://assets/onboarding/origin_wall.png", Vector2i(32, 32)],
	"village_warrior_floor": ["res://assets/villages/tiles/village_warrior_floor.png", Vector2i(32, 32)],
	"village_warrior_wall": ["res://assets/villages/tiles/village_warrior_wall.png", Vector2i(32, 32)],
	"village_ninja_floor": ["res://assets/villages/tiles/village_ninja_floor.png", Vector2i(32, 32)],
	"village_ninja_wall": ["res://assets/villages/tiles/village_ninja_wall.png", Vector2i(32, 32)],
	"village_lancer_floor": ["res://assets/villages/tiles/village_lancer_floor.png", Vector2i(32, 32)],
	"village_lancer_wall": ["res://assets/villages/tiles/village_lancer_wall.png", Vector2i(32, 32)],
	"village_mechanist_floor": ["res://assets/villages/tiles/village_mechanist_floor.png", Vector2i(32, 32)],
	"village_mechanist_wall": ["res://assets/villages/tiles/village_mechanist_wall.png", Vector2i(32, 32)],
	"village_druid_floor": ["res://assets/villages/tiles/village_druid_floor.png", Vector2i(32, 32)],
	"village_druid_wall": ["res://assets/villages/tiles/village_druid_wall.png", Vector2i(32, 32)],
	"village_mage_floor": ["res://assets/villages/tiles/village_mage_floor.png", Vector2i(32, 32)],
	"village_mage_wall": ["res://assets/villages/tiles/village_mage_wall.png", Vector2i(32, 32)],
	"star_guide_npc": ["res://assets/onboarding/star_guide_npc.png", Vector2i(48, 56)],
	"star_guide_portrait": ["res://assets/onboarding/star_guide_portrait.png", Vector2i(96, 96)],
	"star_ring_circle": ["res://assets/onboarding/star_ring_circle.png", Vector2i(96, 96)],
	"instructor_warrior": ["res://assets/villages/props/instructor_warrior.png", Vector2i(48, 56)],
	"instructor_ninja": ["res://assets/villages/props/instructor_ninja.png", Vector2i(48, 56)],
	"instructor_lancer": ["res://assets/villages/props/instructor_lancer.png", Vector2i(48, 56)],
	"instructor_mechanist": ["res://assets/villages/props/instructor_mechanist.png", Vector2i(48, 56)],
	"instructor_druid": ["res://assets/villages/props/instructor_druid.png", Vector2i(48, 56)],
	"instructor_mage": ["res://assets/villages/props/instructor_mage.png", Vector2i(48, 56)],
}

func _initialize() -> void:
	_verify.call_deferred()

func _verify() -> void:
	var pixel_art := root.get_node_or_null("PixelArt")
	# This check measures the normal pictures; verify_hd_character compares the 2x ones with them (DEC-392).
	if pixel_art != null:
		pixel_art.hd_art = {"characters": false, "monsters": false, "maps": false, "effects": false}
	if pixel_art == null:
		push_error("PixelArt autoload is unavailable.")
		quit(1)
		return
	var failed := 0
	for key: String in ASSETS:
		var entry: Array = ASSETS[key]
		var source := Image.load_from_file(ProjectSettings.globalize_path(entry[0]))
		var texture := pixel_art.call("get_tex", key) as Texture2D
		var actual := texture.get_image() if texture != null else null
		if not pixel_art.call("has_asset_key", key) or source == null or actual == null:
			push_error("Missing resource for %s: %s" % [key, entry[0]])
			failed += 1
			continue
		if source.get_size() != entry[1] or actual.get_size() != entry[1]:
			push_error("Wrong size for %s: source %s, PixelArt %s" % [key, source.get_size(), actual.get_size()])
			failed += 1
			continue
		if not _matches_png(source, actual):
			push_error("PixelArt did not return the PNG for %s: %s" % [key, entry[0]])
			failed += 1
	print("VERIFY_ONBOARDING_ASSETS %d checks, %d failures" % [ASSETS.size(), failed])
	quit(0 if failed == 0 else 1)

func _matches_png(source: Image, actual: Image) -> bool:
	var visible := false
	for y: int in range(source.get_height()):
		for x: int in range(source.get_width()):
			var ground_truth := source.get_pixel(x, y)
			var loaded := actual.get_pixel(x, y)
			if absf(ground_truth.a - loaded.a) > 0.01:
				return false
			if ground_truth.a > 0.7:
				visible = true
				if absf(ground_truth.r - loaded.r) > 0.02 or absf(ground_truth.g - loaded.g) > 0.02 or absf(ground_truth.b - loaded.b) > 0.02:
					return false
	return visible