extends SceneTree

# The source art library has one configured location (tools/art_library.json or the
# NEWFOUND_ART_ROOT environment variable). Runs without the library being present.

const ArtPaths := preload("res://tools/art_paths.gd")

var _checks := 0
var _failures := 0

func _init() -> void:
	var config: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(ArtPaths.CONFIG_PATH))
	var env_var: String = config["env_var"]
	var before := OS.get_environment(env_var)

	OS.unset_environment(env_var)
	_check(ArtPaths.root() == config["default_root"], "default root comes from the config file")
	OS.set_environment(env_var, "X:\\art library\\")
	_check(ArtPaths.root() == "X:/art library", "environment variable wins and is normalised")
	OS.set_environment(env_var, "  ")
	_check(ArtPaths.root() == config["default_root"], "blank environment variable is ignored")

	# The project itself stands in for a library, so a folder and a file are known to exist.
	OS.set_environment(env_var, ProjectSettings.globalize_path("res://"))
	_check(ArtPaths.missing(["tools", "project.godot"]).is_empty(), "existing folder and file are found")
	_check(ArtPaths.missing(["tools", "no_such_folder"]).size() == 1, "only the missing source is reported")

	if before == "":
		OS.unset_environment(env_var)
	else:
		OS.set_environment(env_var, before)

	_check_no_fixed_paths()

	print("verify_art_paths: %d checks, %d failures" % [_checks, _failures])
	quit(1 if _failures > 0 else 0)

# No importer may bring back its own absolute path. Comments with an --out= example are fine.
func _check_no_fixed_paths() -> void:
	var drive := RegEx.create_from_string("[\"'][A-Za-z]:[/\\\\]")
	var scanned := 0
	for file in DirAccess.get_files_at("res://tools"):
		if file.get_extension() not in ["gd", "py"] or file == "verify_art_paths.gd":
			continue
		scanned += 1
		var found := drive.search(FileAccess.get_file_as_string("res://tools/" + file))
		_check(found == null, "%s has no fixed absolute path" % file)
	_check(scanned > 10, "importer scripts were scanned")

func _check(ok: bool, what: String) -> void:
	_checks += 1
	if not ok:
		_failures += 1
		print("[FAIL] ", what)
