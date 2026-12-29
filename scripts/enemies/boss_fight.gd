extends RefCounted

## BOSS-FIGHT-001 (DEC-414): how long and how a boss fight runs. Numbers: `runtime.boss_fight` in
## enemies_config.json.
## - `hp_mult_by_level` multiplies the boss HP of the growth formula, because the damage of players
##   does not grow at the same pace as that formula. Between two points it is interpolated.
##   `fight_hp_mult` corrects a single boss, a number or a list by level: at low levels the bandit
##   chief can hardly be hit while he spins.
## - `party_hp_by_level`: extra HP per party member, as a share of the HP for one player.
## - `job_hp_mult`: the HP for one player of this job (1 = not listed), a number or a list by level.
##   Lancers, warriors and ninjas deal so much less damage that the same boss would keep them busy two
##   to seven times as long; druids pull ahead of everyone from the second advancement on.
## - `phases`: from which HP share on ultimates come faster and red circles follow the target.
## - `ultimate_hp_share`: an ultimate that hits the player costs this share of the maximum HP and
##   goes past the shield.
## - `weak_sec` / `weak_damage_mult`: the boss is open for a moment after every ultimate.

const EnemyDataScript = preload("res://scripts/enemies/enemy_data.gd")

static func config() -> Dictionary:
	return EnemyDataScript._dict(EnemyDataScript.runtime(), "boss_fight")

static func num(key: String, fallback: float) -> float:
	return float(config().get(key, fallback))

## Value at `level` on a list of [level, value] points; flat before the first and after the last.
static func at_level(points: Variant, level: int, fallback: float) -> float:
	if not (points is Array) or (points as Array).is_empty():
		return fallback
	var before: Array = points[0]
	for p: Array in points:
		if level <= int(p[0]):
			var span := float(p[0]) - float(before[0])
			return float(p[1]) if span <= 0.0 else lerpf(float(before[1]), float(p[1]), (level - float(before[0])) / span)
		before = p
	return float(before[1])

static func number_or_table(value: Variant, level: int) -> float:
	return at_level(value, level, 1.0) if value is Array else float(value)

## Boss HP for one player whose job has no entry in `job_hp_mult`.
static func boss_hp(id: String, level: int) -> int:
	return maxi(1, roundi(EnemyDataScript.compute_hp(id, level) * at_level(config().get("hp_mult_by_level"), level, 1.0)
		* number_or_table(EnemyDataScript.definition(id).get("fight_hp_mult", 1.0), level)))

## What the player's side multiplies the boss HP by: the job of the player plus every AI adventurer
## in the party.
static func side_mult(tree: SceneTree, level: int) -> float:
	var player := tree.get_first_node_in_group("player")
	var job := str(player.get("job_id")) if player != null else ""
	var members := 0
	for bot: Node in tree.get_nodes_in_group("bots"):
		if bot.get("in_party") == true:
			members += 1
	return side_mult_for(level, job, members)

static func side_mult_for(level: int, job: String, members: int) -> float:
	return maxf(0.05, number_or_table(EnemyDataScript._dict(config(), "job_hp_mult").get(job, 1.0), level)) \
		+ maxi(0, members) * maxf(0.0, at_level(config().get("party_hp_by_level"), level, 0.0))

## Phase entries of the config, in the order in which they are reached.
static func phases() -> Array:
	return config().get("phases", [])
