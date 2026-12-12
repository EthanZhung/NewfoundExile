extends RefCounted
## Weapon hold styles: how a held weapon rests, sways and attacks (data/config/weapon_hold_styles.json).
##
## A style is picked per weapon icon (icon_styles), else by an item's "hold_style" field,
## else by the weapon grip's texture orientation (orientation_defaults).

const CONFIG_PATH := "res://data/config/weapon_hold_styles.json"
const FRONT_DIRS: Array[String] = ["s", "se", "sw"]
const BACK_DIRS: Array[String] = ["n", "ne", "nw"]

const FALLBACK_STYLE := {
	"rest_rot": 0.2,
	"rest_rot_back": -0.18,
	"walk_sway": 0.11,
	"duration": 0.36,
	"anim_speed": 1.25,
	"swing_arc": true,
	"arc_t": 0.6,
	"keys": [
		{"t": 0.0, "rot": -1.05},
		{"t": 0.68, "rot": 1.35},
		{"t": 1.0, "rot": 0.3},
	],
}

static var _cfg: Dictionary = {}
static var _loaded := false

static func reload() -> void:
	_loaded = false
	_cfg.clear()
	_ensure_loaded()

static func _ensure_loaded() -> void:
	if _loaded:
		return
	_loaded = true
	if FileAccess.file_exists(CONFIG_PATH):
		var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(CONFIG_PATH))
		if parsed is Dictionary:
			_cfg = parsed

static func get_config() -> Dictionary:
	_ensure_loaded()
	return _cfg

static func follow_value(key: String, default_val: float) -> float:
	_ensure_loaded()
	return float(_cfg.get("follow", {}).get(key, default_val))

## -1 = use follow.show_held_overlay from the config; 0 / 1 = forced off / on (tests, tools).
static var _held_overlay_override: int = -1

## WP-005: whether the separate floating weapon sprite (inventory icon or _held art) is drawn
## over the character. Off by default: characters show only the weapon in their own body art.
static func held_overlay_enabled() -> bool:
	if _held_overlay_override >= 0:
		return _held_overlay_override == 1
	return follow_value("show_held_overlay", 1.0) >= 0.5

static func set_held_overlay_override(mode: int) -> void:
	_held_overlay_override = clampi(mode, -1, 1)

static func style_names() -> Array:
	_ensure_loaded()
	return _cfg.get("styles", {}).keys()

## Resolve the style name for a weapon. `info` is the ItemDB entry, `grip` the weapon grip entry.
static func style_name_for(icon_key: String, info: Dictionary = {}, grip: Dictionary = {}) -> String:
	_ensure_loaded()
	var styles: Dictionary = _cfg.get("styles", {})
	var explicit := str(info.get("hold_style", ""))
	if explicit != "" and styles.has(explicit):
		return explicit
	var by_icon: Dictionary = _cfg.get("icon_styles", {})
	if by_icon.has(icon_key) and styles.has(str(by_icon[icon_key])):
		return str(by_icon[icon_key])
	var by_orient: Dictionary = _cfg.get("orientation_defaults", {})
	var orient := str(grip.get("orientation", "up"))
	if by_orient.has(orient) and styles.has(str(by_orient[orient])):
		return str(by_orient[orient])
	return "one_hand" if styles.has("one_hand") else ""

## In-hand weapon sprite for an icon key (WP-003), or {} when no `_held` art exists.
## Returns {"tex": Texture2D, "grip_px": Vector2, "scale": float}.
static func get_held_sprite(icon_key: String, orientation: String = "up") -> Dictionary:
	_ensure_loaded()
	var cfg: Dictionary = _cfg.get("held_sprites", {})
	if cfg.is_empty() or icon_key == "":
		return {}
	var path := "%s/%s%s" % [str(cfg.get("dir", "res://assets/weapons/v2/held")), icon_key, str(cfg.get("suffix", "_held.png"))]
	if not ResourceLoader.exists(path):
		return {}
	var tex: Texture2D = load(path)
	if tex == null:
		return {}
	var grips: Dictionary = cfg.get("grip_px", {})
	var g: Variant = grips.get(orientation, grips.get("up", [48, 72]))
	var over: Dictionary = (cfg.get("overrides", {}) as Dictionary).get(icon_key, {})
	if over.has("grip_px"):
		g = over["grip_px"]
	var grip := Vector2(float(g[0]), float(g[1])) if g is Array and (g as Array).size() >= 2 else Vector2(48, 72)
	var sc := float(over.get("scale", cfg.get("scale", 0.84)))
	return {"tex": tex, "grip_px": grip, "scale": sc}

## WP-004: armed animation set for this job + weapon icon, or {} when the job
## should keep its normal frames plus the floating weapon overlay.
static func armed_set_for(job_id: String, icon_key: String) -> Dictionary:
	_ensure_loaded()
	if icon_key == "":
		return {}
	var sets: Variant = (_cfg.get("armed_sets", {}) as Dictionary).get(job_id, [])
	if not (sets is Array):
		return {}
	for entry: Variant in sets:
		if entry is Dictionary and icon_key in (entry.get("icons", []) as Array):
			return entry
	return {}

static func get_style(style_name: String) -> Dictionary:
	_ensure_loaded()
	var styles: Dictionary = _cfg.get("styles", {})
	if styles.has(style_name) and styles[style_name] is Dictionary:
		return styles[style_name]
	return FALLBACK_STYLE

static func rest_rot(style: Dictionary, dir: String) -> float:
	if dir in BACK_DIRS:
		return float(style.get("rest_rot_back", style.get("rest_rot", 0.0)))
	return float(style.get("rest_rot", 0.0))

static func keys_for(style: Dictionary, dir: String) -> Array:
	if dir in FRONT_DIRS and style.has("keys_front"):
		return style["keys_front"]
	if dir in BACK_DIRS and style.has("keys_back"):
		return style["keys_back"]
	return style.get("keys", [])

## Samples the attack keyframes at normalized time t. Missing channels default to neutral
## values (rot/fwd/lift/glow 0, scale 1, aim 1). Between keys the motion is smoothstepped.
static func sample(keys: Array, t: float) -> Dictionary:
	var out := {"rot": 0.0, "fwd": 0.0, "lift": 0.0, "scale": 1.0, "glow": 0.0, "aim": 1.0}
	if keys.is_empty():
		return out
	t = clampf(t, 0.0, 1.0)
	var a: Dictionary = keys[0]
	var b: Dictionary = keys[0]
	for i in range(keys.size()):
		var k: Dictionary = keys[i]
		if float(k.get("t", 0.0)) <= t:
			a = k
			b = keys[mini(i + 1, keys.size() - 1)]
	var ta := float(a.get("t", 0.0))
	var tb := float(b.get("t", 1.0))
	var u := 0.0 if tb <= ta else clampf((t - ta) / (tb - ta), 0.0, 1.0)
	u = u * u * (3.0 - 2.0 * u)
	for ch: String in out.keys():
		var dv: float = out[ch]
		out[ch] = lerpf(float(a.get(ch, dv)), float(b.get(ch, dv)), u)
	return out
