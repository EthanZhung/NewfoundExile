class_name ExpCurve
extends RefCounted

## PROG-001: EXP needed to go from `level` to the next one, for the player and the AI adventurers.
## need(L) = base + linear_per_level * (L - 1) + quad_per_level * (L - 1)^2   (combat_config.json `exp_curve`)
## Below `early_until_level` the need is multiplied by `early_mult`: a novice kills far fewer monsters
## per minute than after the first job. A monster of the player's level gives EXP in proportion to L,
## so with the square term every level takes a little longer than the one before.

const _SafeMath = preload("res://scripts/core/safe_math.gd")

const FALLBACK := {"base": 120, "linear_per_level": 60, "quad_per_level": 240, "early_until_level": 10, "early_mult": 0.5}

static func to_next(level: int, curve: Dictionary = {}) -> int:
	var cfg := curve if not curve.is_empty() else _config()
	var steps := maxi(1, level) - 1
	var linear := _SafeMath.safe_mul(steps, int(_num(cfg, "linear_per_level")))
	var quad := _SafeMath.safe_mul(_SafeMath.safe_mul(steps, steps), int(_num(cfg, "quad_per_level")))
	var need := _SafeMath.safe_add(_SafeMath.safe_add(int(_num(cfg, "base")), linear), quad)
	if level < int(_num(cfg, "early_until_level")):
		need = roundi(need * _num(cfg, "early_mult"))
	return maxi(1, need)

static func _num(cfg: Dictionary, key: String) -> float:
	return float(cfg.get(key, FALLBACK[key]))

static func _config() -> Dictionary:
	var tree := Engine.get_main_loop() as SceneTree
	var gc: Node = tree.root.get_node_or_null("GameConfig") if tree != null and tree.root != null else null
	var raw: Variant = (gc.call("get_section", "combat") as Dictionary).get("exp_curve", {}) if gc != null else {}
	return raw as Dictionary if raw is Dictionary and not (raw as Dictionary).is_empty() else FALLBACK
