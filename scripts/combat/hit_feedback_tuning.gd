extends RefCounted

## Reads `hit_feedback` in combat_config.json; a missing key uses the value below.

const EquipmentInstance = preload("res://scripts/equipment/equipment_instance.gd")

const DEFAULTS := {
	"flash_sec": 0.07, "flash_strength": 0.7, "reduced_flash_strength": 0.3,
	"number_size": 15, "number_crit_size": 21, "number_pop": 1.7, "number_crit_pop": 1.9,
	"number_pop_sec": 0.12, "number_life_sec": 0.9, "number_fade_sec": 0.35, "number_rise_px": 24.0, "number_max_lines": 5,
	"number_color": "#ffffff", "number_crit_color": "#ffd21f",
	"spark_width_mult": 1.6, "spark_max_px": 150.0, "reduced_spark_frame": 2,
}

static func value(key: String) -> Variant:
	# Looked up in the tree, so scripts that load before the autoloads can still use this file.
	var tree := Engine.get_main_loop() as SceneTree
	var config: Node = tree.root.get_node_or_null("GameConfig") if tree != null else null
	var section: Variant = config.call("get_value", "combat", "hit_feedback", {}) if config != null else {}
	return (section as Dictionary).get(key, DEFAULTS.get(key)) if section is Dictionary else DEFAULTS.get(key)

static func num(key: String) -> float:
	return float(value(key))

static func is_reduced() -> bool:
	return EquipmentInstance.reduced_ancient_vfx
