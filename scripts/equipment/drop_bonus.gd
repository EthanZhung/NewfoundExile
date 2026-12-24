extends RefCounted
## AFX-003: applies the player's 金幣掉落率 / 物品掉落率 (gold_drop_bonus / item_drop_bonus)
## to monster drops. Without a player the multiplier is 1.

static func gold_mult(player: Variant) -> float:
	return _mult(player, "gold_drop_bonus")

static func item_mult(player: Variant) -> float:
	return _mult(player, "item_drop_bonus")

## Gold after the bonus. The fraction is a chance of one more coin, so small piles gain too.
static func gold(amount: int, player: Variant) -> int:
	var mult := gold_mult(player)
	return amount if mult <= 1.0 else floori(float(amount) * mult + randf())

## Drop chance after the bonus, never above 100%.
static func chance(base: float, player: Variant) -> float:
	return clampf(base * item_mult(player), 0.0, 1.0)

static func _mult(player: Variant, key: String) -> float:
	if not is_instance_valid(player):
		return 1.0
	var stats: Variant = (player as Object).get("computed_stats")
	if not (stats is Dictionary):
		return 1.0
	var bonus := float((stats as Dictionary).get(key, 0.0))
	return 1.0 + bonus if is_finite(bonus) and bonus > 0.0 else 1.0
