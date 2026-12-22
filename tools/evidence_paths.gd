extends RefCounted

# Where screenshots, recordings and their logs go. Evidence is NOT part of the repository (DEC-362).
#
# The root is, in this order:
#   1. the environment variable NEWFOUND_EVIDENCE_ROOT
#   2. "default_root" in tools/evidence_paths.json

const CONFIG_PATH := "res://tools/evidence_paths.json"

static func root() -> String:
	var config: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(CONFIG_PATH))
	var from_env := OS.get_environment(config["env_var"]).strip_edges()
	var path: String = from_env if from_env != "" else config["default_root"]
	return path.replace("\\", "/").trim_suffix("/")

# Creates and returns <root>/<topic>/<date_time>. A new folder per run, because nothing outside
# git can bring back older evidence that a second run would overwrite.
static func new_run_dir(topic: String) -> String:
	var stamp := Time.get_datetime_string_from_system().replace("-", "").replace(":", "").replace("T", "_")
	var dir := root().path_join(topic).path_join(stamp)
	var err := DirAccess.make_dir_recursive_absolute(dir)
	if err != OK:
		printerr("Cannot create evidence folder ", dir, ": ", error_string(err))
	return dir
