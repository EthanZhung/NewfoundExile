extends RefCounted

# Where the source art library (遊戲素材) lives. Every Godot importer asks this script.
#
# The library is NOT part of the repository. Its root is, in this order:
#   1. the environment variable NEWFOUND_ART_ROOT
#   2. "default_root" in tools/art_library.json
# tools/art_paths.py applies the same rule for the Python importers.

const CONFIG_PATH := "res://tools/art_library.json"

static func root() -> String:
	var config: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(CONFIG_PATH))
	var from_env := OS.get_environment(config["env_var"]).strip_edges()
	var path: String = from_env if from_env != "" else config["default_root"]
	return path.replace("\\", "/").trim_suffix("/")

# Files or folders (relative to the library root) that do not exist. Importers call this
# before they write or delete anything, so a missing source never leaves half an import.
static func missing(paths: Array) -> PackedStringArray:
	var out: PackedStringArray = []
	for rel: String in paths:
		var full := root().path_join(rel)
		if not DirAccess.dir_exists_absolute(full) and not FileAccess.file_exists(full):
			out.append(full)
	return out

# Prints what is missing. Returns true when every source is there.
static func check(paths: Array) -> bool:
	var gone := missing(paths)
	for full in gone:
		printerr("Art source not found: ", full)
	if not gone.is_empty():
		printerr("Nothing was changed. Set NEWFOUND_ART_ROOT to the 遊戲素材 folder, or edit ", CONFIG_PATH)
	return gone.is_empty()

# Contact sheets for a human to look at; never part of the game.
static func preview_dir() -> String:
	var dir := OS.get_temp_dir().path_join("newfound_art_preview")
	DirAccess.make_dir_recursive_absolute(dir)
	return dir
