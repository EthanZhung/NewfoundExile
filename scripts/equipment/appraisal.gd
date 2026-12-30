extends RefCounted
## AFX-001 / AFX-002: potential (affix) rolls, unappraised drops and magnifier rules (pure functions).
##
## Affixes are rolled once, when the item drops, and stored on the item. Appraising only reveals
## them, so nothing (reopening the UI, trading, the stash, reloading) can roll them again.
## Numbers come from equipment_config.json (`potential_affixes`, `rarities[].affix_count`,
## `rarities[].unappraised_rate`, `appraisal`) and loot_config.json (`magnifier_drop_chance`).
## The transaction that spends a magnifier is player.gd `appraise_equipment()`.

const _SafeMath = preload("res://scripts/core/safe_math.gd")
const _Equip = preload("res://scripts/equipment/equipment_instance.gd")
const _Enhancement = preload("res://scripts/equipment/enhancement.gd")

const ITEM_ID := "magnifier"
const _MAX_SAFE := float(_SafeMath.MAX_SAFE_INT)

## Tests force these without touching the config files. < 0 = use config.
static var _drop_chance_override: float = -1.0
static var _unappraised_rate_override: float = -1.0

class _AffixDef extends RefCounted:
	var id: String
	var lo: float
	var hi: float
	var step: float # > 0 only for percentages
	var growth: float # per level, flat values only

static var _pool: Array[_AffixDef] = []
static var _pool_source: Dictionary = {}
static var _rates: Dictionary = {} # rarity id -> unappraised_rate, filled as drops need it

static func set_drop_chance_override(chance: float) -> void:
	_drop_chance_override = chance

static func set_unappraised_rate_override(rate: float) -> void:
	_unappraised_rate_override = rate

static func appraisal_config(override_eq_cfg: Dictionary = {}) -> Dictionary:
	var raw: Variant = _Equip.get_equipment_config(override_eq_cfg).get("appraisal", {})
	return raw as Dictionary if raw is Dictionary else {}

static func shop_price() -> int:
	return maxi(1, int(appraisal_config().get("magnifier_shop_price", 50)))

## Affix definitions that can be rolled (the ones that name a stat). The config's own list is
## read once and kept as `_AffixDef` rows, because every drop rolls from it.
static func _compile_pool(eq_cfg: Dictionary) -> Array[_AffixDef]:
	var out: Array[_AffixDef] = []
	var raw: Variant = eq_cfg.get("potential_affixes", [])
	if not (raw is Array):
		return out
	var app: Variant = eq_cfg.get("appraisal", {})
	var step := maxf(0.0001, float((app as Dictionary).get("percent_step", 0.001))) if app is Dictionary else 0.001
	for entry in (raw as Array):
		if not (entry is Dictionary):
			continue
		var d := entry as Dictionary
		if str(d.get("id", "")) == "" or str(d.get("stat", "")) == "":
			continue
		var def := _AffixDef.new()
		def.id = str(d["id"])
		def.lo = float(d.get("min", 0.0))
		def.hi = float(d.get("max", def.lo))
		def.step = step if bool(d.get("is_percent", false)) else 0.0
		def.growth = float(d.get("level_growth_rate", 0.08)) if bool(d.get("scales_with_level", false)) else 0.0
		out.append(def)
	return out

static func affix_pool(override_eq_cfg: Dictionary = {}) -> Array[_AffixDef]:
	if not override_eq_cfg.is_empty():
		return _compile_pool(override_eq_cfg)
	var cfg := _Equip.get_equipment_config()
	if _pool.is_empty() or not is_same(_pool_source, cfg):
		_pool = _compile_pool(cfg)
		_pool_source = cfg
		_rates.clear()
	return _pool

## `count` affixes; the same type may appear more than once (DEC-305). Flat values grow with
## `level` and are whole numbers; percentages keep their fixed range, rounded to `percent_step`.
static func roll_affixes(count: int, level: int, rng: RandomNumberGenerator, override_eq_cfg: Dictionary = {}) -> Array:
	var out: Array = []
	var pool := affix_pool(override_eq_cfg)
	var size := pool.size()
	if size == 0:
		return out
	for i in range(count):
		var def := pool[rng.randi() % size]
		out.append({"id": def.id, "value": roll_value(def, level, rng)})
	return out

## Ids of potential that no longer exists, as a set. A whole save is checked at once, so the caller
## reads this once instead of once per item.
static func retired_ids() -> Dictionary:
	var out := {}
	var raw: Variant = _Equip.get_equipment_config().get("retired_affixes", [])
	if raw is Array:
		for id: Variant in raw:
			out[str(id)] = true
	return out

## DEC-408: swaps potential that no longer exists (`retired`, from retired_ids()) on a saved item for another
## type, so the item keeps its number of affixes. The new one depends only on the item and the
## position, so loading the same save again always gives the same result. Returns whether `inst` changed.
static func replace_retired(inst: Dictionary, retired: Dictionary) -> bool:
	var affixes: Variant = inst.get("affixes", null)
	if not (affixes is Array) or retired.is_empty():
		return false
	var changed := false
	for i in range((affixes as Array).size()):
		var old: Variant = affixes[i]
		if not (old is Dictionary) or not retired.has(old.get("id")):
			continue
		var rng := RandomNumberGenerator.new()
		rng.seed = hash("%s:%d" % [str(inst.get("instance_id", inst.get("id", ""))), i])
		var rolled := roll_affixes(1, maxi(0, int(inst.get("level", 1))), rng)
		if rolled.is_empty():
			continue
		affixes[i] = rolled[0]
		changed = true
	return changed

static func roll_value(def: _AffixDef, level: int, rng: RandomNumberGenerator) -> float:
	var v := def.lo + rng.randf() * (def.hi - def.lo)
	if def.step > 0.0:
		return clampf(snappedf(v, def.step), def.lo, def.hi)
	return minf(roundf(v * (1.0 + level * def.growth)), _MAX_SAFE)

static func unappraised_rate(rarity_id: String, override_eq_cfg: Dictionary = {}) -> float:
	if _unappraised_rate_override >= 0.0:
		return clampf(_unappraised_rate_override, 0.0, 1.0)
	if override_eq_cfg.is_empty() and _rates.has(rarity_id):
		return _rates[rarity_id]
	var rate := clampf(float(_Equip.get_rarity_meta(rarity_id, override_eq_cfg).get("unappraised_rate", 0.0)), 0.0, 1.0)
	if override_eq_cfg.is_empty():
		_rates[rarity_id] = rate
	return rate

## Gives a freshly dropped item its affixes and decides whether it needs appraising. Changes
## and returns `inst`.
static func roll_drop(inst: Dictionary, rng: RandomNumberGenerator, override_eq_cfg: Dictionary = {}) -> Dictionary:
	if inst.is_empty():
		return inst
	var affixes := roll_affixes(int(inst.get("affix_slots", 1)), int(inst.get("level", 1)), rng, override_eq_cfg)
	inst["affixes"] = affixes
	inst["appraised"] = affixes.is_empty() or rng.randf() >= unappraised_rate(str(inst.get("rarity", "common")), override_eq_cfg)
	return inst

static func needs_appraisal(inst: Dictionary) -> bool:
	return _Equip.is_equipment_entry(inst) and not bool(inst.get("appraised", true))

static func drop_chance(chance_mult: float = 1.0, override_loot_cfg: Dictionary = {}) -> float:
	if _drop_chance_override >= 0.0:
		return clampf(_drop_chance_override, 0.0, 1.0)
	var loot := override_loot_cfg if not override_loot_cfg.is_empty() else _Enhancement.loot_config()
	return clampf(float(loot.get("magnifier_drop_chance", 0.03)) * chance_mult, 0.0, 1.0)

## Rolls one kill's magnifier and puts it on the ground at `pos`. Returns true when one dropped.
static func drop_magnifier_at(world: Node, pos: Vector2, chance_mult: float = 1.0) -> bool:
	if world == null or not is_instance_valid(world) or not world.has_method("spawn_loot"):
		return false
	if randf() >= drop_chance(chance_mult):
		return false
	world.call("spawn_loot", ITEM_ID, 1, pos + Vector2(randf_range(-16.0, 16.0), randf_range(-12.0, 12.0)))
	return true

## "HP + 312" / "攻擊力 + 12.5%". Unknown ids fall back to a stored label or the id.
static func affix_text(affix: Dictionary) -> String:
	var def: Dictionary = _Equip._get_affix_lookup().get(str(affix.get("id", "")), {})
	var label := str(def.get("label", affix.get("label", affix.get("id", ""))))
	if not label.contains("#"):
		return label
	var value := float(affix.get("value", 0.0))
	if bool(affix.get("is_percent", def.get("is_percent", false))):
		return label.replace("#", String.num(value * 100.0, 1).trim_suffix(".0"))
	return label.replace("#", str(roundi(value)))
