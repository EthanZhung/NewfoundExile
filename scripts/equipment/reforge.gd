extends RefCounted
## AFX-004 / DIS-001: rules for rerolling potential and for dismantling gear (pure functions).
##
## Numbers come from equipment_config.json: `reforge.lock_costs` (stones by number of locked
## affixes) and `rarities[].dismantle_stones` (enhancement and reforge stones per item, each).
## The transactions live in player.gd: `reforge_equipment()` and `dismantle_equipment()`.

const _Equip = preload("res://scripts/equipment/equipment_instance.gd")
const _Appraisal = preload("res://scripts/equipment/appraisal.gd")
const _ItemDB = preload("res://scripts/item_db.gd")

const ITEM_ID := "reforge_stone"

## Only dropped gear counts: starter weapons and shop weapons would be an endless stone supply.
static func is_eligible(inst: Dictionary) -> bool:
	var id := str(inst.get("id", ""))
	return str(inst.get("instance_id", "")) != "" and (id in _ItemDB.V2_WEAPON_IDS or id in _ItemDB.V2_ARMOR_ACCESSORY_IDS)

## Affixes the item has when full.
static func affix_slots(inst: Dictionary) -> int:
	return maxi(1, int(inst.get("affix_slots", _Equip.get_rarity_meta(str(inst.get("rarity", "common"))).get("affix_count", 1))))

## Stones for one reroll with `locks` affixes kept; -1 when that many cannot be locked.
static func cost(locks: int, override_eq_cfg: Dictionary = {}) -> int:
	var raw: Variant = _Equip.get_equipment_config(override_eq_cfg).get("reforge", {})
	var costs: Variant = (raw as Dictionary).get("lock_costs", []) if raw is Dictionary else []
	if not (costs is Array) or locks < 0 or locks >= (costs as Array).size():
		return -1
	return int((costs as Array)[locks])

## Whether `inst` can be rerolled while keeping the affixes at `locked` (indexes), and the price.
static func preview(inst: Dictionary, locked: Array, stones_owned: int) -> Dictionary:
	var out := {"ok": false, "affordable": false, "reason": "", "message": "", "stones": 0, "stones_owned": stones_owned}
	if not is_eligible(inst):
		return _refuse(out, "not_eligible", "這件裝備無法重鑄")
	if _Appraisal.needs_appraisal(inst):
		return _refuse(out, "unappraised", "未鑑定，請先在背包用放大鏡鑑定")
	var have := (inst.get("affixes", []) as Array).size()
	var seen := {}
	for i: int in locked:
		if i < 0 or i >= mini(have, affix_slots(inst)) or seen.has(i):
			return _refuse(out, "bad_lock", "鎖定的潛能有誤，請重新選擇")
		seen[i] = true
	var price := cost(locked.size())
	if locked.size() > affix_slots(inst) - 1 or price < 0:
		return _refuse(out, "too_many_locks", "至少要留一條潛能不鎖定")
	out["ok"] = true
	out["stones"] = price
	if stones_owned < price:
		return _refuse(out, "not_enough_stones", "潛能重鑄石不足（需要 %d，持有 %d）" % [price, stones_owned])
	out["affordable"] = true
	return out

static func _refuse(out: Dictionary, reason: String, message: String) -> Dictionary:
	out["reason"] = reason
	out["message"] = message
	return out

## The item's affixes after a reroll at character level `level`; locked ones keep their place.
static func reroll(inst: Dictionary, locked: Array, level: int, rng: RandomNumberGenerator) -> Array:
	var old: Array = inst.get("affixes", [])
	var out := _Appraisal.roll_affixes(affix_slots(inst), level, rng)
	for i: int in locked:
		out[i] = (old[i] as Dictionary).duplicate(true)
	return out

static func dismantle_yield(inst: Dictionary) -> int:
	return maxi(1, int(_Equip.get_rarity_meta(str(inst.get("rarity", "common"))).get("dismantle_stones", 1)))
