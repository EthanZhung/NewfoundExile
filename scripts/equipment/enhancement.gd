extends RefCounted
## ENH-001 / ENH-002: enhancement stone drops and enhancement rules (pure functions).
##
## Every number comes from config: drop chance and quantity from loot_config.json
## (`enhancement_stone_drop`), costs and per-level bonuses from equipment_config.json
## (`enhancement`). The player transaction that spends stones and gold lives in
## player.gd (`enhance_equipment`), which calls into here for the numbers.

const _SafeMath = preload("res://scripts/core/safe_math.gd")
const _Equip = preload("res://scripts/equipment/equipment_instance.gd")

const ITEM_ID := "enhancement_stone"

## Tests force the drop chance (e.g. 1.0) without touching the config file. < 0 = use config.
static var _drop_chance_override: float = -1.0

static func set_drop_chance_override(chance: float) -> void:
	_drop_chance_override = chance

static func loot_config() -> Dictionary:
	return _Equip._get_config_section("loot", "res://data/config/loot_config.json")

static func drop_config(override_loot_cfg: Dictionary = {}) -> Dictionary:
	var loot := override_loot_cfg if not override_loot_cfg.is_empty() else loot_config()
	var raw: Variant = loot.get("enhancement_stone_drop", {})
	var d: Dictionary = raw as Dictionary if raw is Dictionary else {}
	var lo := maxi(1, int(d.get("min_qty", 1)))
	var hi := maxi(lo, int(d.get("max_qty", 3)))
	var chance := clampf(float(d.get("chance", 0.15)), 0.0, 1.0)
	if _drop_chance_override >= 0.0:
		chance = clampf(_drop_chance_override, 0.0, 1.0)
	return {"chance": chance, "min_qty": lo, "max_qty": hi}

## How many stones one eligible kill drops: 0 (no drop) or min_qty..max_qty, each equally likely.
static func roll_stone_drop(rng: RandomNumberGenerator = null, override_loot_cfg: Dictionary = {}, chance_mult: float = 1.0) -> int:
	var cfg := drop_config(override_loot_cfg)
	var roll := rng.randf() if rng != null else randf()
	if roll >= float(cfg["chance"]) * chance_mult:
		return 0
	var lo := int(cfg["min_qty"])
	var hi := int(cfg["max_qty"])
	return rng.randi_range(lo, hi) if rng != null else randi_range(lo, hi)

## Spawns the stones for one kill at `pos` (no-op when the roll misses). Returns the quantity.
static func drop_stones_at(world: Node, pos: Vector2, chance_mult: float = 1.0) -> int:
	if world == null or not is_instance_valid(world) or not world.has_method("spawn_loot"):
		return 0
	var qty := roll_stone_drop(null, {}, chance_mult)
	if qty > 0:
		world.call("spawn_loot", ITEM_ID, qty, pos + Vector2(randf_range(-16.0, 16.0), randf_range(-12.0, 12.0)))
	return qty

static func enhancement_config(override_eq_cfg: Dictionary = {}) -> Dictionary:
	var raw: Variant = _Equip.get_equipment_config(override_eq_cfg).get("enhancement", {})
	return raw as Dictionary if raw is Dictionary else {}

## Stones and gold for one step up to `target_level` (k = floor((target - 1) / step), cost x 2^k).
static func cost_for_target(target_level: int, override_eq_cfg: Dictionary = {}) -> Dictionary:
	var enh := enhancement_config(override_eq_cfg)
	return _SafeMath.enhance_cost(
		target_level,
		int(enh.get("base_stones", 1)),
		int(enh.get("base_gold", 100)),
		int(enh.get("cost_double_step", 10)))

## ENH-005: everything the enhancements of this item have cost at today's prices.
static func total_cost(inst: Dictionary, override_eq_cfg: Dictionary = {}) -> Dictionary:
	var out := {"stones": 0, "gold": 0}
	for target in range(1, maxi(0, int(inst.get("enhance_level", 0))) + 1):
		var cost := cost_for_target(target, override_eq_cfg)
		for key: String in out:
			out[key] = mini(_SafeMath.MAX_SAFE_INT, int(out[key]) + int(cost.get(key, 0)))
	return out

static func multiplier(enhance_level: int, override_eq_cfg: Dictionary = {}) -> float:
	return _Equip._compute_enhance_multiplier(maxi(0, enhance_level), _Equip.get_equipment_config(override_eq_cfg))

## Base stats the item would have at `new_level`. The stats locked in when the item dropped stay
## the reference: when today's config still reproduces that snapshot, the stat is recomputed with
## the formula in one rounding (spec 5.1); when it does not (the config changed since the drop),
## the snapshot itself is scaled by the multiplier ratio so the drop-time numbers are kept.
static func enhanced_base_stats(inst: Dictionary, new_level: int, override_eq_cfg: Dictionary = {}) -> Dictionary:
	var tid := str(inst.get("id", ""))
	var equip_lv := maxi(0, int(inst.get("level", 0)))
	var rarity := str(inst.get("rarity", "common"))
	var cur_level := maxi(0, int(inst.get("enhance_level", 0)))
	var stored: Dictionary = _Equip.get_effective_stats(inst, override_eq_cfg)
	var at_cur := _Equip.compute_base_stats(tid, equip_lv, rarity, cur_level, override_eq_cfg)
	var at_new := _Equip.compute_base_stats(tid, equip_lv, rarity, maxi(0, new_level), override_eq_cfg)
	if stored.is_empty() and at_new.is_empty():
		return {}
	var ratio := multiplier(new_level, override_eq_cfg) / maxf(0.0001, multiplier(cur_level, override_eq_cfg))
	var out: Dictionary = {}
	for key: String in _Equip.INT_STAT_KEYS:
		if not stored.has(key) and not at_new.has(key):
			continue
		var snap := int(stored.get(key, 0))
		if at_cur.has(key) and int(at_cur[key]) == snap and at_new.has(key):
			out[key] = int(at_new[key])
		else:
			var scaled := float(snap) * ratio
			out[key] = _SafeMath.MAX_SAFE_INT if (is_inf(scaled) or scaled >= float(_SafeMath.MAX_SAFE_INT)) else maxi(0, roundi(scaled))
	# Rates (crit) are not scaled by enhancement; keep the snapshot value.
	if stored.has("crit_rate"):
		out["crit_rate"] = float(stored["crit_rate"])
	elif at_new.has("crit_rate"):
		out["crit_rate"] = float(at_new["crit_rate"])
	return out

## Everything the forge panel shows for one item: current/next stats, cost and whether the next
## step is possible at all. `stones_owned` / `gold_owned` decide `affordable` and the reason.
## DEC-412: the highest enhancement of an item is its own level x `max_per_item_level` (0 = no limit).
## An item that is already above it keeps its level and its stats; it only cannot go further.
static func level_cap(inst: Dictionary, override_eq_cfg: Dictionary = {}) -> int:
	var per_level := float(enhancement_config(override_eq_cfg).get("max_per_item_level", 1.0))
	if per_level <= 0.0:
		return _SafeMath.MAX_SAFE_INT - 1
	return floori(maxi(0, int(inst.get("level", 0))) * per_level)

static func preview(inst: Dictionary, stones_owned: int, gold_owned: int, override_eq_cfg: Dictionary = {}) -> Dictionary:
	if not _Equip.is_equipment_entry(inst):
		return {"ok": false, "reason": "not_equipment", "message": "請選擇一件裝備"}
	var cur := maxi(0, int(inst.get("enhance_level", 0)))
	if cur >= _SafeMath.MAX_SAFE_INT - 1:
		return {"ok": false, "reason": "max_level", "message": "已達強化上限", "current_level": cur}
	var cap := level_cap(inst, override_eq_cfg)
	if cur >= cap:
		var lv := maxi(0, int(inst.get("level", 0)))
		return {"ok": false, "reason": "item_level_cap", "current_level": cur,
			"message": "新手裝備無法強化" if cap <= 0 else "已達上限：Lv.%d 裝備最多強化到 +%d" % [lv, cap]}
	var target := cur + 1
	var cost := cost_for_target(target, override_eq_cfg)
	var next_stats := enhanced_base_stats(inst, target, override_eq_cfg)
	var out := {
		"ok": true,
		"current_level": cur,
		"target_level": target,
		"cap": cap,
		"current_stats": _Equip.get_effective_stats(inst, override_eq_cfg),
		"next_stats": next_stats,
		"stones": int(cost.get("stones", 1)),
		"gold": int(cost.get("gold", 0)),
		"capped": bool(cost.get("capped", false)),
		"stones_owned": stones_owned,
		"gold_owned": gold_owned,
		"affordable": true,
		"reason": "",
		"message": "",
	}
	if next_stats.is_empty():
		out["ok"] = false
		out["affordable"] = false
		out["reason"] = "no_stats"
		out["message"] = "這件裝備無法強化"
	elif bool(cost.get("capped", false)):
		out["affordable"] = false
		out["reason"] = "cost_capped"
		out["message"] = "強化費用超出上限"
	elif stones_owned < int(out["stones"]):
		out["affordable"] = false
		out["reason"] = "not_enough_stones"
		out["message"] = "強化石不足（需要 %d，持有 %d）" % [int(out["stones"]), stones_owned]
	elif gold_owned < int(out["gold"]):
		out["affordable"] = false
		out["reason"] = "not_enough_gold"
		out["message"] = "金幣不足（需要 %d，持有 %d）" % [int(out["gold"]), gold_owned]
	return out
