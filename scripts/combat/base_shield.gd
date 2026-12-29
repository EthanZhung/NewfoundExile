extends RefCounted

## SHIELD-001 / DEC-371: the base shield every player-side character has (player and AI adventurers).
## - `max_layers` layers. Every real hit takes one layer, whatever its damage, and deals no HP damage.
##   MISS, hits blocked by invincibility, hits during the short post-hit invulnerability and
##   damage-over-time ticks never reach this object (the owner filters them first).
## - The hit that takes the last layer breaks the shield: a shockwave around the owner pushes
##   monsters within `shockwave_radius_px` `shockwave_push_px` away (no damage). Elites are pushed
##   too (`shockwave_push_elite`); bosses are only interrupted (`shockwave_push_boss`). In the sky
##   cities it only reaches monsters on the same island.
## - DEC-413: a damaged or broken shield comes back whole after `regen_unhit_sec` without being hit.
##   Every hit restarts that clock, blocked by the shield or not; nothing comes back in between.
##   MISS, hits stopped by invincibility and damage over time do not restart it. Death and changing
##   maps refill at once. Never saved: a loaded character always starts with a full shield.
## - Damage over time takes HP and no layer (`dot_takes_layer`).
## - All switchable: a blocked hit starts the player's short post-hit invulnerability
##   (`absorbed_hit_grants_invuln`, `absorbed_hit_invuln_sec`), does not knock back
##   (`absorbed_hit_knockback`) or flash red (`absorbed_hit_hurt_flash`).
## Values come from `shield` in combat_config.json; a missing key uses DEFAULTS.

const VfxScript = preload("res://scripts/combat/base_shield_vfx.gd")

const DEFAULTS := {
	"enabled": true,
	"max_layers": 3,
	"regen_unhit_sec": 10.0,
	"absorbed_hit_grants_invuln": true,
	"absorbed_hit_invuln_sec": 0.72,
	"absorbed_hit_knockback": false,
	"absorbed_hit_hurt_flash": false,
	"shockwave_radius_px": 120.0,
	"shockwave_push_px": 160.0,
	"shockwave_push_elite": true,
	"shockwave_push_boss": false,
	"dot_takes_layer": false,
	"text": "護盾",
	"text_color": "#7dd3fc",
	"text_size": 15,
	"vfx": {},
}

signal changed(layers: int, max_layers: int, regen_left: float)

var layers := 3
var max_layers := 3
## Seconds without a hit until the shield is full again; 0 while it is full.
var regen_left := 0.0
var _cfg: Dictionary
## The character wearing the shield and its always-on layer indicator (set by attach()).
var _owner: WeakRef
var _overlay: WeakRef
## Indicator hidden while the character is dead / downed.
var _hidden := false

static func config() -> Dictionary:
	var tree := Engine.get_main_loop() as SceneTree
	var gc: Node = tree.root.get_node_or_null("GameConfig") if tree != null and tree.root != null else null
	var section: Variant = gc.call("get_value", "combat", "shield", {}) if gc != null else {}
	var out := DEFAULTS.duplicate(true)
	if section is Dictionary:
		out.merge(section as Dictionary, true)
	return out

func _init(cfg: Dictionary = {}) -> void:
	_cfg = cfg if not cfg.is_empty() else config()
	max_layers = maxi(1, int(_cfg.get("max_layers", 3)))
	layers = max_layers

func cfg() -> Dictionary:
	return _cfg

## Puts the layer indicator on the character. Call once from its _ready().
func attach(owner: Node2D) -> void:
	_owner = weakref(owner)
	if is_enabled():
		_overlay = weakref(VfxScript.attach_layers(owner, _cfg, max_layers))
	_sync_overlay()

func overlay() -> Node2D:
	return _overlay.get_ref() as Node2D if _overlay != null else null

## Hides the layer indicator while the owner is dead or downed; the layers themselves are kept.
func set_hidden(hidden: bool) -> void:
	_hidden = hidden
	_sync_overlay()

func _sync_overlay() -> void:
	var o := overlay()
	if is_instance_valid(o):
		o.set_layers(layers if is_enabled() and not _hidden else 0)
	changed.emit(layers, max_layers, regen_left)

func is_enabled() -> bool:
	return bool(_cfg.get("enabled", true))

func is_broken() -> bool:
	return layers <= 0

func regen_total() -> float:
	return maxf(0.0, float(_cfg.get("regen_unhit_sec", 10.0)))

## Short post-hit invulnerability a blocked hit starts; 0 when `absorbed_hit_grants_invuln` is off.
func absorbed_invuln_sec() -> float:
	if not bool(_cfg.get("absorbed_hit_grants_invuln", true)):
		return 0.0
	return maxf(0.0, float(_cfg.get("absorbed_hit_invuln_sec", 0.72)))

func keeps_knockback() -> bool:
	return bool(_cfg.get("absorbed_hit_knockback", false))

func shows_hurt_flash() -> bool:
	return bool(_cfg.get("absorbed_hit_hurt_flash", false))

## False: damage over time takes HP past the shield. True: every tick counts as a hit.
func dot_takes_layer() -> bool:
	return bool(_cfg.get("dot_takes_layer", false))

## One real hit. Returns {"absorbed": bool, "broke": bool}; when absorbed the hit deals no HP damage.
func absorb_hit() -> Dictionary:
	if not is_enabled() or layers <= 0:
		return {"absorbed": false, "broke": false}
	layers -= 1
	var broke := layers <= 0
	note_hit()
	_sync_overlay()
	return {"absorbed": true, "broke": broke}

## The owner was hit: the wait for the refill starts over. absorb_hit() calls it; the owner calls it
## for hits that reach its HP.
func note_hit() -> void:
	if layers < max_layers:
		regen_left = maxf(regen_total(), 0.001)

## Empties the shield as if broken, without a shockwave or effects (tests that check HP loss).
func drain() -> void:
	layers = 0
	note_hit()
	_sync_overlay()

## Advances the refill clock. Returns true when the layers changed.
func tick(delta: float) -> bool:
	if delta <= 0.0 or layers >= max_layers:
		return false
	regen_left = maxf(0.0, regen_left - delta)
	if regen_left > 0.0:
		return false
	refill()
	return true

## Back to full. The timed refill plays the refill effect; death, map change and load refill
## quietly (`play_fx` false). Returns true when anything changed.
func refill(play_fx: bool = true) -> bool:
	var was_full := layers == max_layers and regen_left <= 0.0
	layers = max_layers
	regen_left = 0.0
	if was_full:
		return false
	var o: Node2D = _owner.get_ref() as Node2D if _owner != null else null
	if play_fx and is_enabled() and is_instance_valid(o):
		VfxScript.spawn(o, null, "refill", _cfg)
	_sync_overlay()
	return true

## Shared hit handling for the player and AI adventurers: takes a layer, shows the "護盾" text and
## flashes the layer indicator and, on the breaking hit, fires the shockwave. Returns absorb_hit()'s result.
func absorb_on(owner: Node2D, world: Node) -> Dictionary:
	var r := absorb_hit()
	if not bool(r["absorbed"]):
		return r
	show_text(owner, world)
	var o := overlay()
	if is_instance_valid(o) and not bool(r["broke"]):
		o.flash()
	if bool(r["broke"]):
		r["shockwave"] = emit_shockwave(owner, world)
	return r

func show_text(owner: Node2D, world: Node) -> void:
	if is_instance_valid(world) and world.has_method("spawn_floating_text"):
		world.spawn_floating_text(owner.global_position + Vector2.UP * 48, str(_cfg.get("text", "護盾")),
			Color(str(_cfg.get("text_color", "#7dd3fc"))), int(_cfg.get("text_size", 15)))

## Pushes every live monster within the radius away from the owner; bosses are only interrupted.
## Sky cities: monsters on another island (or while the owner stands on a bridge) are left alone.
## Returns {"pushed": [monsters], "interrupted": [bosses]}.
func emit_shockwave(owner: Node2D, world: Node) -> Dictionary:
	var out := {"pushed": [], "interrupted": []}
	VfxScript.spawn(owner, world, "break", _cfg)
	if not owner.is_inside_tree():
		return out
	var radius := maxf(0.0, float(_cfg.get("shockwave_radius_px", 120.0)))
	var push_px := maxf(0.0, float(_cfg.get("shockwave_push_px", 160.0)))
	var centre := owner.global_position
	for node: Node in owner.get_tree().get_nodes_in_group("enemies"):
		if not (node is Node2D) or node.is_queued_for_deletion() or not node.has_method("receive_shield_shockwave"):
			continue
		var enemy := node as Node2D
		if bool(enemy.get("_is_dead")):
			continue
		var offset := enemy.global_position - centre
		if offset.length() > radius:
			continue
		if is_instance_valid(world) and world.has_method("allows_sky_combat") and not world.allows_sky_combat(centre, enemy.global_position):
			continue
		var dir := offset.normalized() if offset.length() > 0.5 else Vector2.RIGHT
		if enemy.is_in_group("bosses"):
			enemy.receive_shield_shockwave(dir, push_px if bool(_cfg.get("shockwave_push_boss", false)) else 0.0)
			(out["interrupted"] as Array).append(enemy)
		elif enemy.get("is_sky_elite") != true or bool(_cfg.get("shockwave_push_elite", true)):
			enemy.receive_shield_shockwave(dir, push_px)
			(out["pushed"] as Array).append(enemy)
	return out

## Starting knockback speed that, slowed by `decel` px/s² every physics tick the way monsters slow
## their knockback, travels `distance` px in total.
static func push_speed(distance: float, decel: float) -> float:
	if distance <= 0.0 or decel <= 0.0:
		return 0.0
	var step := decel / float(maxi(1, Engine.physics_ticks_per_second))
	# Sum over ticks of v, v - step, ... equals v²/(2a) + v/(2·tps); solve for v.
	return sqrt(2.0 * decel * distance + 0.25 * step * step) - 0.5 * step
