extends SceneTree

# Evidence has one configured location outside the repository (tools/evidence_paths.json or the
# NEWFOUND_EVIDENCE_ROOT environment variable). Writes only to a temporary folder.

const EvidencePaths := preload("res://tools/evidence_paths.gd")

var _checks := 0
var _failures := 0

func _init() -> void:
	var config: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(EvidencePaths.CONFIG_PATH))
	var env_var: String = config["env_var"]
	var repo := ProjectSettings.globalize_path("res://").to_lower()

	OS.unset_environment(env_var)
	_check(EvidencePaths.root() == config["default_root"], "default root comes from the config file")
	_check(not (EvidencePaths.root().to_lower() + "/").begins_with(repo), "default root is outside the repository")
	OS.set_environment(env_var, "other\\evidence\\")
	_check(EvidencePaths.root() == "other/evidence", "environment variable wins and is normalised")

	var temp := OS.get_temp_dir().replace("\\", "/").path_join("verify_evidence_%d" % Time.get_ticks_usec())
	OS.set_environment(env_var, temp)
	var dir := EvidencePaths.new_run_dir("topic")
	_check(dir.get_base_dir() == temp + "/topic", "a run folder sits under its topic")
	_check(DirAccess.dir_exists_absolute(dir), "a missing folder is created")
	for made: String in [dir, temp + "/topic", temp]:
		DirAccess.remove_absolute(made)

	for file in DirAccess.get_files_at("res://tools"):
		if file.get_extension() in ["gd", "py", "cmd", "ps1"] and file != "verify_evidence_paths.gd":
			_check(not FileAccess.get_file_as_string("res://tools/" + file).contains("tools/evidence/"),
				"%s does not write evidence into the repository" % file)

	print("VERIFY_EVIDENCE_PATHS: %d checks, %d failures" % [_checks, _failures])
	quit(1 if _failures > 0 else 0)

func _check(ok: bool, what: String) -> void:
	_checks += 1
	if not ok:
		_failures += 1
		print("[FAIL] ", what)
