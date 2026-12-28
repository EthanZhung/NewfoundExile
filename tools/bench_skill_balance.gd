extends SceneTree

## SK-CD-HALF-02 reference balance bench (no pass threshold, not in the unit suite).
## A Lv.100 four-tier character of every job fights each boss with auto-battle (target, walk,
## basic attack, every ready skill in the job's priority order) until the boss dies. The boss
## acts and strikes back as usual; the player's HP is held at 1e9 every frame so a fight always
## reflects the real cast rhythm. Extra 60 s runs against an unkillable bear measure the druid
## Holy Guard invincibility coverage (and a summon uptime with unkillable summons), and 30 s single-skill runs measure how
## many tornadoes / vine fields / tri-element DoTs are up at once and the damage they deal.
##
## Run through the shared lock and isolated save folder (fixed 60 fps, as fast as the CPU allows):
##   powershell -File tools/run_all_checks.ps1 -Only bench_skill_balance
## Limit: summons inherit a share of the player's max HP, so the 1e9 HP makes them unkillable too.
## `summon_ratio` and the mechanist / druid damage are therefore not the real-game summon uptime.
## Output: one `BENCH_SKILL_BALANCE_ROW {json}` per run, a markdown summary, and the same
## summary + rows written to <evidence root>/skill_cooldown_half/<date_time>/ (DEC-362).

const Saves = preload("res://scripts/save_manager.gd")
const JobSystem = preload("res://scripts/core/job_system.gd")
const SkillData = preload("res://scripts/skills/skill_data.gd")
const EnemyStatus = preload("res://scripts/skills/enemy_skill_status.gd")
const EvidencePaths = preload("res://tools/evidence_paths.gd")

# --- bench parameters (reported with the results) --------------------------------------------
const LEVEL := 100
const TIER := 4
const SEEDS: Array[int] = [1101, 2202, 3303]
const JOBS: Array[String] = ["warrior", "ninja", "lancer", "mechanist", "druid", "mage"]
## Default job weapon (no equipment), no free stat points spent, auto potion / pickup off.
## A run that has not killed the boss by then stops; its kill time is projected from the DPS.
const MAX_FIGHT_SEC := 120.0
const UPTIME_SEC := 60.0
const OVERLAP_SEC := 30.0
const START_DISTANCE_PX := 120.0
const AUTO_TARGET_RADIUS_PX := 4000.0
const STEP := 1.0 / 60.0
## Player HP is held at this value every frame (no boss one-shot can end a run).
const IMMORTAL_HP := 1000000000
const TARGETS: Array[Dictionary] = [
	{"label": "地下城史萊姆王", "scene": "dungeon", "boss_id": "dungeon_king"},
	{"label": "天空史萊姆王", "scene": "dungeon", "boss_id": "sky_king"},
	{"label": "狂暴巨熊", "scene": "wild_emerald_boss", "boss_id": ""},
	{"label": "蒙面刀客", "scene": "wild_shadow_boss", "boss_id": ""},
	{"label": "骷髏魔法師", "scene": "wild_starlight_boss", "boss_id": ""},
]
## 60 s coverage runs: the boss HP is refilled every frame so the fight never ends.
const UPTIME_RUNS: Array[Dictionary] = [
	{"job": "druid", "scene": "wild_emerald_boss", "summon_skill": "SK-DRU-03", "invincible": true},
	{"job": "mechanist", "scene": "wild_emerald_boss", "summon_skill": "SK-MEC-03", "invincible": false},
]
## 30 s single-skill runs (no auto-battle, no basic attack): the skill is recast at the bear the
## moment it is ready; the bear's HP is refilled every frame and every lost HP point is counted.
const OVERLAP_RUNS: Array[Dictionary] = [
	{"job": "lancer", "slot": "e", "skill": "SK-LAN-03", "label": "龍捲風"},
	{"job": "mage", "slot": "w", "skill": "SK-MAG-03", "label": "蔓藤地獄"},
	{"job": "mage", "slot": "e", "skill": "SK-MAG-04", "label": "三重攻擊"},
]
## Skills whose cooldown is printed with the results, so a table always says which values it used.
const FINGERPRINT: Array[String] = ["SK-LAN-01", "SK-LAN-02", "SK-LAN-03", "SK-LAN-04", "SK-MEC-03", "SK-MEC-04",
	"SK-DRU-03", "SK-DRU-04", "SK-MAG-03", "SK-MAG-04", "SK-MAG-05", "SK-WAR-02", "SK-NIN-01"]

var game: Node2D
var world: Node2D
var player: CharacterBody2D
var _casts: Dictionary = {}
var _rows: Array[Dictionary] = []
var _out: PackedStringArray = []

func _initialize() -> void:
	_run.call_deferred()

func _say(line: String) -> void:
	print(line)
	_out.append(line)

func _run() -> void:
	JobSystem._get_skills_config()["skills"]["SK-WAR-02"]["disabled"] = false # off in game (DEC-407); its mechanics stay covered
	var stamp := Time.get_ticks_usec()
	Saves.save_path = "user://bench_skill_balance_%d.json" % stamp
	Saves.account_path = "user://bench_skill_balance_account_%d.json" % stamp
	game = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	root.add_child(game)
	world = game.get_node("World")
	player = game.get_node("Player")
	for i in range(3):
		await physics_frame
	game.set("_autosave_enabled", false)
	player.engine_skill_cast.connect(func(_slot: String, sid: String) -> void:
		_casts[sid] = int(_casts.get(sid, 0)) + 1)
	var cds: PackedStringArray = []
	for sid: String in FINGERPRINT:
		cds.append("%s=%s" % [sid, str(SkillData.get_skill(sid).get("cooldown_sec"))])
	var params := "level=%d tier=%d seeds=%s max_fight=%.0fs uptime=%.0fs overlap=%.0fs physics_fps=%s cooldowns: %s" % [
		LEVEL, TIER, str(SEEDS), MAX_FIGHT_SEC, UPTIME_SEC, OVERLAP_SEC, str(Engine.physics_ticks_per_second), " ".join(cds)]
	_say("BENCH_SKILL_BALANCE params " + params)
	for target: Dictionary in TARGETS:
		for job: String in JOBS:
			for s: int in SEEDS:
				_add_row(await _fight(job, target, s, false))
	for run: Dictionary in UPTIME_RUNS:
		for s: int in SEEDS:
			var target := {"label": "巨熊（鎖血 60 秒）", "scene": run["scene"], "boss_id": ""}
			_add_row(await _fight(str(run["job"]), target, s, true, run))
	for run: Dictionary in OVERLAP_RUNS:
		for s: int in SEEDS:
			_add_row(await _overlap(run, s))
	_print_summary()
	var dir := EvidencePaths.new_run_dir("skill_cooldown_half")
	var written := false
	var f := FileAccess.open(dir.path_join("bench_skill_balance.md"), FileAccess.WRITE)
	if f != null:
		written = f.store_string("\n".join(_out) + "\n")
		f.close()
	if written:
		print("BENCH_SKILL_BALANCE written %s" % dir.path_join("bench_skill_balance.md"))
	else:
		printerr("[FAIL] cannot write bench output to %s" % dir)
	game.free()
	Saves.delete_save()
	Saves.delete_account_save()
	quit(0 if written else 1)

func _add_row(row: Dictionary) -> void:
	_rows.append(row)
	_say("BENCH_SKILL_BALANCE_ROW " + JSON.stringify(row))

## Opens the target scene with only its boss, the player placed next to it.
func _enter(job: String, target: Dictionary, s: int) -> Node2D:
	seed(s)
	game.set("_boss_back_at_ms", {})
	game.call("switch_scene", "village_warrior")
	await physics_frame
	_setup_player(job)
	seed(s)
	game.call("switch_scene", str(target["scene"]))
	await physics_frame
	(game.get("_respawn_timer") as Timer).stop()
	for bot: Node in get_nodes_in_group("bots"):
		bot.free()
	var boss := _pick_boss(str(target.get("boss_id", "")))
	if boss == null:
		return null
	for e: Node in get_nodes_in_group("enemies"):
		if e != boss:
			e.free()
	_place_player_near(boss)
	_keep_alive()
	return boss

func _fight(job: String, target: Dictionary, s: int, uptime: bool, run: Dictionary = {}) -> Dictionary:
	var row := {"kind": "uptime" if uptime else "fight", "label": target["label"], "job": job, "seed": s, "uptime": uptime}
	var boss := await _enter(job, target, s)
	if boss == null:
		row["error"] = "boss not found"
		return row
	var boss_max := int(boss.get("max_hp"))
	var hp_last := int(boss.get("hp"))
	row["boss_level"] = int(boss.get("level") if "level" in boss else boss.get("boss_level"))
	row["boss_max_hp"] = boss_max
	_casts.clear()
	var ab: Node = player.get("auto_battle")
	ab.call("set_setting", "auto_potion_enabled", false)
	ab.call("set_setting", "auto_pickup_enabled", false)
	ab.call("set_setting", "auto_target_radius_px", AUTO_TARGET_RADIUS_PX)
	ab.call("set_enabled", true)
	var t := 0.0
	var inv_t := 0.0
	var summon_t := 0.0
	var limit := UPTIME_SEC if uptime else MAX_FIGHT_SEC
	var killed := false
	while t < limit:
		await physics_frame
		t += STEP
		if bool(player.get("_is_dead")):
			row["error"] = "player died"
			break
		_keep_alive()
		if not is_instance_valid(boss) or int(boss.get("hp")) <= 0:
			killed = true
			hp_last = 0
			break
		hp_last = int(boss.get("hp"))
		if uptime:
			boss.set("hp", int(boss.get("max_hp")))
			if float(player.get("skill_invincible_timer")) > 0.0:
				inv_t += STEP
			var ex: Variant = player.get("skill_executor")
			if ex != null and int(ex.call("count_live_summons", str(run["summon_skill"]))) > 0:
				summon_t += STEP
		if not bool(ab.get("enabled")):
			ab.call("set_enabled", true)
	ab.call("set_enabled", false)
	row["sec"] = snappedf(t, 0.01)
	row["killed"] = killed
	if not uptime:
		var dealt := boss_max - hp_last
		row["hp_left_pct"] = snappedf(100.0 * float(hp_last) / maxf(1.0, float(boss_max)), 0.01)
		row["dps"] = snappedf(float(dealt) / maxf(t, STEP), 0.1)
		# Kill time: measured when the boss died, else projected as max HP / DPS. A run without any
		# damage has none, so it gets no kill_sec and stays out of the kill-time statistics.
		if killed:
			row["kill_sec"] = snappedf(t, 0.01)
		elif dealt > 0:
			row["kill_sec"] = snappedf(float(boss_max) / (float(dealt) / t), 0.1)
	row["casts"] = _casts.duplicate()
	if uptime:
		row["invincible_ratio"] = snappedf(inv_t / maxf(t, STEP), 0.0001) if bool(run["invincible"]) else null
		row["summon_ratio"] = snappedf(summon_t / maxf(t, STEP), 0.0001)
	return row

## One skill recast on cooldown at the bear for OVERLAP_SEC: damage, casts and the most of it up
## at once (tornadoes alive, or that skill's DoTs running on the bear).
func _overlap(run: Dictionary, s: int) -> Dictionary:
	var sid := str(run["skill"])
	var row := {"kind": "overlap", "label": run["label"], "job": run["job"], "skill": sid, "seed": s, "uptime": true}
	var boss := await _enter(str(run["job"]), {"scene": "wild_emerald_boss", "boss_id": ""}, s)
	if boss == null:
		row["error"] = "boss not found"
		return row
	var status: Node = EnemyStatus.get_or_create(boss)
	var ex: Object = player.get("skill_executor")
	_casts.clear()
	var t := 0.0
	var dealt := 0
	var max_up := 0
	var max_dots := 0
	while t < OVERLAP_SEC:
		if player.skill_caster.get_state(sid) == "ready" and is_instance_valid(boss):
			player.skill_aim_override = boss.global_position
			player.call("try_use_skill_slot", run["slot"])
		await physics_frame
		t += STEP
		_keep_alive()
		if not is_instance_valid(boss):
			row["error"] = "boss gone"
			break
		dealt += maxi(0, int(boss.get("max_hp")) - int(boss.get("hp")))
		boss.set("hp", int(boss.get("max_hp")))
		var tornadoes := 0
		for tw: Variant in ex.get("_tornadoes"):
			if is_instance_valid((tw as Array)[0]):
				tornadoes += 1
		var dots := 0
		if is_instance_valid(status):
			for d: Dictionary in status.get("dots"):
				if str(d.get("skill_id", "")) == sid and int(d.get("ticks_left", 0)) > 0:
					dots += 1
		max_up = maxi(max_up, tornadoes)
		max_dots = maxi(max_dots, dots)
	player.skill_aim_override = Vector2.INF
	row["sec"] = snappedf(t, 0.01)
	row["damage"] = dealt
	row["dps"] = snappedf(float(dealt) / maxf(t, STEP), 0.1)
	row["casts"] = int(_casts.get(sid, 0))
	row["max_tornadoes"] = max_up
	row["max_dots"] = max_dots
	return row

func _keep_alive() -> void:
	player.max_hp = IMMORTAL_HP
	player.hp = IMMORTAL_HP

func _setup_player(job: String) -> void:
	player.set("_is_dead", false)
	player.ui_modal_open = false
	player.transition_locked = false
	player.call("set_character", job)
	player.level = LEVEL
	player.job_tier = TIER
	player.unlocked_skill_ids = JobSystem.expected_unlocked_skills(job, TIER)
	player.equipment_slots["weapon"] = null
	player.call("recalculate_stats")
	player.hp = player.max_hp
	player.skill_caster.reset_all()
	player.skill_hold_override = false
	player.skill_aim_override = Vector2.INF

func _pick_boss(boss_id: String) -> Node2D:
	for b: Node in world.boss_container.get_children():
		if boss_id.is_empty():
			if b.is_in_group("enemies"):
				return b as Node2D
		elif str(b.get("boss_id")) == boss_id:
			return b as Node2D
	return null

func _place_player_near(boss: Node2D) -> void:
	var spot := boss.global_position + Vector2(START_DISTANCE_PX, 0)
	for k in range(8):
		var p := boss.global_position + Vector2.RIGHT.rotated(TAU * float(k) / 8.0) * START_DISTANCE_PX
		if bool(world.call("is_cell_walkable_for_bot", world.call("world_to_tile", p))):
			spot = p
			break
	player.call("teleport_to", spot)
	player.velocity = Vector2.ZERO

func _print_summary() -> void:
	_say("")
	_say("## 平衡基準（種子 %s，Lv.%d %d 轉，預設職業武器、未配點）" % [str(SEEDS), LEVEL, TIER])
	_say("| 目標 | 職業 | 擊殺秒數平均 | 最小 | 最大 | DPS 平均 | 實際擊殺 |")
	_say("|---|---|---:|---:|---:|---:|---|")
	for target: Dictionary in TARGETS:
		for job: String in JOBS:
			var secs: Array[float] = []
			var dps: Array[float] = []
			var kills := 0
			for r: Dictionary in _rows:
				if r["kind"] == "fight" and r["label"] == target["label"] and r["job"] == job and r.has("dps"):
					if r.has("kill_sec"):
						secs.append(float(r["kill_sec"]))
					dps.append(float(r["dps"]))
					kills += 1 if bool(r["killed"]) else 0
			_say("| %s | %s | %s | %.0f | %d/%d |" % [target["label"], job, _stats(secs), _avg(dps), kills, dps.size()])
	_say("（未在 %.0f 秒內擊殺者以 最大 HP ÷ DPS 推估擊殺秒數，零傷害的場次不列入擊殺秒數）" % MAX_FIGHT_SEC)
	_say("")
	_say("| 60 秒量測 | 平均 | 最小 | 最大 |")
	_say("|---|---:|---:|---:|")
	for run: Dictionary in UPTIME_RUNS:
		var keys := ["summon_ratio"]
		if bool(run["invincible"]):
			keys.push_front("invincible_ratio")
		for key: String in keys:
			var vals: Array[float] = []
			for r: Dictionary in _rows:
				if r["kind"] == "uptime" and r["job"] == run["job"] and r.get(key) != null:
					vals.append(float(r[key]) * 100.0)
			_say("| %s %s %% | %s |" % [run["job"], key, _stats(vals)])
	_say("")
	_say("| %.0f 秒單技能（巨熊鎖血） | 施放次數平均 | 同時存在龍捲風最多 | 同技能 DoT 同時最多 | 傷害平均 | DPS 平均 |" % OVERLAP_SEC)
	_say("|---|---:|---:|---:|---:|---:|")
	for run: Dictionary in OVERLAP_RUNS:
		var casts: Array[float] = []
		var dmg: Array[float] = []
		var dps: Array[float] = []
		var mt := 0
		var md := 0
		for r: Dictionary in _rows:
			if r["kind"] == "overlap" and r["skill"] == run["skill"] and r.has("damage"):
				casts.append(float(r["casts"]))
				dmg.append(float(r["damage"]))
				dps.append(float(r["dps"]))
				mt = maxi(mt, int(r["max_tornadoes"]))
				md = maxi(md, int(r["max_dots"]))
		_say("| %s %s | %.1f | %d | %d | %.0f | %.0f |" % [run["label"], run["skill"], _avg(casts), mt, md, _avg(dmg), _avg(dps)])

func _avg(vals: Array[float]) -> float:
	var total := 0.0
	for v in vals:
		total += v
	return total / maxf(1.0, vals.size())

func _stats(vals: Array[float]) -> String:
	if vals.is_empty():
		return "- | - | -"
	var total := 0.0
	for v in vals:
		total += v
	return "%.1f | %.1f | %.1f" % [total / vals.size(), vals.min(), vals.max()]
