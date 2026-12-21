extends Node2D
## Player-local v78 presentation. Only the executor advances this clock or deals damage.
const Feedback = preload("res://scripts/combat/hit_feedback.gd")
const ROOT := "res://assets/ninja_v78/"
const GRID := {
	"basic": Vector2i(11, 8), "idle": Vector2i(6, 8), "walk": Vector2i(6, 8),
	"q": Vector2i(8, 4), "e": Vector2i(4, 4), "outline": Vector2i(4, 4), "r": Vector2i(5, 4),
	"slash": Vector2i(8, 7), "hit": Vector2i(8, 3), "fang": Vector2i(6, 5), "smoke": Vector2i(8, 8),
	"mark": Vector2i.ONE, "A_dash": Vector2i(11, 1), "B_rift": Vector2i(12, 1), "X_cut": Vector2i(12, 1),
	"thousand-cuts_1": Vector2i(6, 6), "thousand-cuts_2": Vector2i(6, 6),
}
const R_DELAYS := [20,20,30,20,20,20,30,20,20,20,20,30,20,20,20,30,20,20,20,20,30,20,20,20,30,20,20,20,20,30,20,20,20,30,20,20,20,20,30,20,20,20,20,30,20,20,20,20,30,20,20,20,20,30,20,20,20,40,20,10,20,20,30,20,20,20,20,30,20,20,20,20]
const CHEST := Vector2(0, -22)
const TINT_SHADER := """
shader_type canvas_item;
uniform vec3 ink;
uniform bool silhouette;
uniform bool glow;
uniform vec2 eye;
uniform float body_alpha = 0.72;
varying vec4 tint;
void vertex(){ tint = COLOR; }
void fragment(){
	vec4 c = texture(TEXTURE, UV);
	if(silhouette){
		vec2 p = TEXTURE_PIXEL_SIZE;
		float a = max(max(texture(TEXTURE, UV + vec2(p.x,0.)).a,texture(TEXTURE, UV - vec2(p.x,0.)).a),
			max(texture(TEXTURE, UV + vec2(0.,p.y)).a,texture(TEXTURE, UV - vec2(0.,p.y)).a));
		vec2 d = abs(UV / p - eye);
		float light = 1.0 - smoothstep(0.5, 2.5, length(vec2(d.x - 2.7, d.y * 1.5)));
		// Dark translucent body that keeps a faint read of the costume, solid teal rim, lit eyes.
		float shade = dot(c.rgb, vec3(0.299, 0.587, 0.114));
		vec3 inner = vec3(0.02, 0.055, 0.075) + ink * (0.16 * shade) + light * ink * 2.0;
		float rim = clamp(a - c.a, 0.0, 1.0);
		COLOR = vec4(mix(ink, inner, c.a), max(rim, c.a * mix(body_alpha, 1.0, light))) * tint;
	}else if(glow){
		// shadow-clone-sheet smoke is black with a purple rim: turn it into lit teal smoke.
		float level = max(max(c.r,c.g),c.b);
		COLOR = vec4(ink * (0.7 + 1.2 * level) + vec3(0.1) * level, c.a * 0.9) * tint;
	}else{
		float level = max(max(c.r,c.g),c.b);
		COLOR = vec4(mix(ink*level,vec3(1.),min(min(c.r,c.g),c.b)),c.a)*tint;
	}
}
"""
var body: Sprite2D
var clone: Sprite2D
var effects: Array[Dictionary] = []
var _outline: Sprite2D
var _path: Sprite2D
var _cuts: Sprite2D
var _sheet_cache: Dictionary = {}
var _marks: Dictionary = {}
var _teal: ShaderMaterial
var _purple: ShaderMaterial
var _red: ShaderMaterial
var _smoke: ShaderMaterial
var _rim: ShaderMaterial
var _actor: CharacterBody2D
var _previous_cast := -1
var _summoned := false
var _split: Sprite2D
var _last_cut := -1
var _blades: Array[Sprite2D] = []
var _tails := {}
var _follow := Vector2.ZERO
var _shadow_origin := Vector2.ZERO

func _ready() -> void:
	_actor = get_parent() as CharacterBody2D
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	var shader := Shader.new()
	shader.code = TINT_SHADER
	_teal = _ink(shader, Color("#22f3ce"))
	_purple = _ink(shader, Color("#9836ff"))
	_red = _ink(shader, Color("#f71a47"))
	body = _layer(4)
	clone = _layer(3)
	clone.material = _teal.duplicate()
	(clone.material as ShaderMaterial).set_shader_parameter("silhouette", true)
	_outline = _layer(3)
	_smoke = _ink(shader, Color("#22f3ce"))
	_smoke.set_shader_parameter("glow", true)
	# 靈魂分裂: only the teal rim lights around the body, the costume stays visible inside.
	_rim = clone.material.duplicate()
	_rim.set_shader_parameter("body_alpha", 0.0)
	_rim.set_shader_parameter("eye", Vector2(-100, -100))
	_split = _layer(5)
	_split.material = _rim
	_path = _layer(6)
	_cuts = _layer(7)
	_blades = [_layer(6), _layer(7)]

func _ink(shader: Shader, col: Color) -> ShaderMaterial:
	var mat := ShaderMaterial.new()
	mat.shader = shader
	mat.set_shader_parameter("ink", Vector3(col.r, col.g, col.b))
	return mat

func _layer(depth: int) -> Sprite2D:
	var sp := Sprite2D.new()
	sp.z_index = depth
	sp.visible = false
	add_child(sp)
	return sp

func _frame(sp: Sprite2D, id: String, index: int, pose := false) -> void:
	var name_key := str(_actor.get("gender")) + "_" + id if pose else id
	if not _sheet_cache.has(name_key):
		_sheet_cache[name_key] = load(ROOT + name_key + ".png")
	var grid: Vector2i = GRID[id]
	sp.texture = _sheet_cache[name_key]
	sp.hframes = grid.x
	sp.vframes = grid.y
	sp.frame = index
	sp.visible = true

func _pose(sp: Sprite2D, id: String, dir: Vector2, index: int, feet: Vector2) -> void:
	var grid: Vector2i = GRID[id]
	var row: int = [0,4,1,5,2,6,3,7][posmod(roundi(dir.angle() * 4.0 / PI), 8)]
	if grid.y == 4:
		row = (0 if dir.x >= 0 else 2) if absf(dir.x) + 0.00001 >= absf(dir.y) else (1 if dir.y >= 0 else 3)
	_frame(sp, id, row * grid.x + index, true)
	var original := _actor.get("_sprite") as AnimatedSprite2D
	sp.global_position = feet + original.position
	sp.scale = original.scale
	if sp == clone:
		var eyes := Vector2(55, 32) + dir * Vector2(8, 2)
		if dir.y < -0.5:
			eyes = Vector2(-100, -100)
		(clone.material as ShaderMaterial).set_shader_parameter("eye", Vector2(index*110, row*99) + eyes)

func _effect(id: String, center: Vector2, scale_factor: float, first: int, last: int, duration: float, mat: Material = null) -> Sprite2D:
	var sp := _layer(10)
	_frame(sp, id, first)
	sp.global_position = center
	sp.scale = Vector2.ONE * scale_factor
	sp.material = mat
	effects.append({"sprite": sp, "id": id, "first": first, "last": last,
		"duration": duration, "elapsed": 0.0, "origin": center})
	return sp

func _tick_effects(delta: float) -> void:
	for i in range(effects.size() - 1, -1, -1):
		var fx := effects[i]
		var sp: Sprite2D = fx.sprite
		fx.elapsed += delta
		var progress := float(fx.elapsed) / float(fx.duration)
		if progress >= 1.0:
			sp.hide()
			sp.queue_free()
			effects.remove_at(i)
			continue
		sp.global_position = fx.origin
		if fx.has("end"):
			sp.global_position = sp.global_position.lerp(fx.end, progress)
			sp.modulate.a = 1.0 - progress
		if fx.has("r_time"):
			_r_frame(sp, float(fx.r_time) + float(fx.elapsed))
		else:
			sp.frame = int(fx.first) + floori(progress * float(fx.last - fx.first + 1))

func impact(kind: String, pos: Vector2, echo: bool, enemy: Node2D = null) -> void:
	var center := pos + CHEST
	var radius := 36.0
	if is_instance_valid(enemy):
		var box := Feedback.body_box(enemy)
		center = pos + Vector2(0, box.get_center().y)
		radius = clampf(box.size.y * 0.86, 25.0, 63.0)
	if kind == "E":
		_effect("X_cut", center, radius / 80.0, 0, 11, 0.24).add_to_group("ninja_dash_cut")
	elif kind in ["basic", "Q"]:
		_effect("hit", center, 0.11, 0, 11, 0.27, _teal if echo else null)

func _line(sp: Sprite2D, start: Vector2, end: Vector2, height: float) -> void:
	sp.global_position = (start + end) * 0.5 + CHEST
	sp.rotation = (end - start).angle()
	sp.scale = Vector2(start.distance_to(end) / 512.0, height)

func burst(start: Vector2, end: Vector2) -> void:
	if start.distance_to(end) > 0.01:
		var sp := _effect("B_rift", (start + end) * 0.5 + CHEST, 1.0, 0, 11, 0.24)
		_line(sp, start, end, 0.62)

func transfer(start: Vector2, end: Vector2) -> void:
	var sp := _effect("A_dash", (start + end) * 0.5 + CHEST, 1.0, 0, 10, 0.06, _red)
	_line(sp, start, end, 0.42)
	_ghost(start, end, (end - start).normalized(), _red, 0.06)

func _ghost(start: Vector2, end: Vector2, dir: Vector2, mat: Material, duration: float) -> void:
	var sp := _layer(5)
	_pose(sp, "q", dir, 5, start)
	sp.material = mat
	effects.append({"sprite": sp, "id": "ghost", "origin": sp.global_position,
		"end": sp.global_position + end - start, "elapsed": 0.0, "duration": duration,
		"first": sp.frame, "last": sp.frame})

func _r_frame(sp: Sprite2D, elapsed: float) -> void:
	var ms := roundi(elapsed * 1000)
	var frame := 0
	while frame < 71 and ms >= R_DELAYS[frame]:
		ms -= int(R_DELAYS[frame])
		frame += 1
	_frame(sp, "thousand-cuts_1" if frame < 36 else "thousand-cuts_2", frame % 36)

func _finish_cast() -> void:
	for sp in _marks.values():
		sp.hide()
		sp.queue_free()
	_marks.clear()
	if _path.is_in_group("ninja_dash_trail"):
		_path.remove_from_group("ninja_dash_trail")
	for sp in [body, _outline, _path, _cuts, _blades[0], _blades[1]]:
		sp.hide()
	_actor.get("_body_root").show()
	_actor.get("_shadow").show()
	_previous_cast = -1
	_last_cut = -1
	_tails.clear()

func cancel() -> void:
	_finish_cast()
	clone.hide()
	_split.hide()
	_summoned = false
	for fx in effects:
		fx.sprite.hide()
		fx.sprite.queue_free()
	effects.clear()

func advance(delta: float, cb: Dictionary, shadow_left: float, shadow_age: float) -> void:
	_tick_effects(delta)
	var id := int(cb.get("cast_id", -1))
	var kind := str(cb.get("kind", ""))
	var t := float(cb.clock.t) if not cb.is_empty() else 0.0
	var dir: Vector2 = cb.get("dir", Vector2.ZERO)
	if dir.is_zero_approx():
		dir = _actor.call("_facing_vector")
	var target: Node2D
	if cb.get("target") is WeakRef:
		target = cb.target.get_ref() as Node2D
	var feet := _actor.global_position
	var contact := feet + dir * 40.0
	if is_instance_valid(target):
		contact = target.global_position
	if id != _previous_cast:
		if _previous_cast != -1:
			_finish_cast()
		_previous_cast = id
		_shadow_origin = _follow
	if kind in ["basic","Q","E","R"]:
		_actor.get("_body_root").hide()
	var pending := kind in ["basic","Q"] and bool(cb.echo) and (t <= float(cb.times[-1]) + float(cb.delay) + 0.0001 or not _tails.has(true))
	_split.hide()
	if shadow_left > 0.0 or pending:
		if shadow_age < 0.22 and kind == "W":
			_pose(_split, "idle", dir, 0, feet)
			_split.modulate.a = 1.0 - smoothstep(0.0, 0.22, shadow_age)
		if not _summoned:
			_follow = Vector2.ZERO
			_summoned = true
			if shadow_age < 0.2:
				_effect("smoke", feet + CHEST, 0.29, 0, 5, 0.2, _smoke).z_index = 2
		var side := -dir * 34.0 + dir.orthogonal() * 10.0
		side.y *= 0.68
		if pending:
			var goal := (contact - feet).limit_length(65.0) - dir * 22.0 + dir.orthogonal() * 8.0
			_follow = _shadow_origin.lerp(goal, smoothstep(0.0, float(cb.times[0]) + float(cb.delay) - 0.04, t))
		elif kind == "E":
			_follow = _shadow_origin.lerp(Vector2.ZERO, smoothstep(0.0, 0.08, t))
		else:
			_follow = _follow.lerp(side, 1.0 - exp(-delta * 14.0))
		var moving := _actor.velocity.length() > 1.0
		_pose(clone, "walk" if moving else "idle", dir, int(shadow_age * (10.0 if moving else 5.0)) % 6, feet + _follow)
		if kind == "E" and t >= 0.08 or kind == "R" and t < float(cb.landing):
			clone.hide()
	elif _summoned:
		if clone.visible:
			_effect("smoke", clone.global_position, 0.28, 38, 59, 0.56, _smoke)
		_summoned = false
		clone.hide()
	match kind:
		"basic", "Q":
			if feet.distance_to(contact) > 85:
				contact = feet + dir * 40.0
			_attack(cb, t, dir, contact, false)
			if pending:
				_attack(cb, t - float(cb.delay), dir, contact, true)
			else:
				_blades[1].hide()
		"E":
			_dash(cb, t, dir)
		"R":
			_blink(cb, t, dir, contact)

func _attack(cb: Dictionary, t: float, dir: Vector2, contact: Vector2, echo: bool) -> void:
	var blade := _blades[1 if echo else 0]
	if t < 0:
		blade.hide()
		return
	var basic: bool = cb.kind == "basic"
	var unit := float(cb.times[-1]) / 0.7 if basic else 1.0
	var time := t / maxf(unit, 0.0001) + 0.00001
	var poses := [0,0.07,0.14,0.22,0.29,0.37,0.46,0.58,0.70,0.76,0.80] if basic else [0,0.045,0.09,0.165,0.225,0.33,0.39,0.42]
	var index := 0
	while index + 1 < poses.size() and time >= float(poses[index + 1]) - 0.0001:
		index += 1
	_pose(clone if echo else body, "basic" if basic else "q", dir, index, _actor.global_position + (_follow if echo else Vector2.ZERO))
	var frame: int
	var atlas := "slash" if basic else "fang"
	if basic:
		if time < 0.22:
			frame = floori(time / 0.22 * 4.0)
		elif time < 0.46:
			frame = 4 + floori((time - 0.22) / 0.24 * 9.0)
		elif time < 0.70:
			frame = 13 + floori((time - 0.46) / 0.24 * 10.0)
		else:
			frame = 23
	else:
		frame = clampi(roundi((time - 0.09) / 0.08) + 2, 0, 5)
	var scale_factor := 0.32 if basic else 0.33
	var pos := contact + CHEST - dir * 24.0 if basic else contact + CHEST
	var mat: Material = _teal if echo else (null if basic else _purple)
	var turn := dir.angle() if dir.x >= 0 else (-dir).angle()
	if time >= (0.7 if basic else 0.33) - 0.0001:
		if not _tails.has(echo):
			_tails[echo] = true
			var tail := _effect(atlas, pos, scale_factor, 23 if basic else 5, 50 if basic else 25, 0.56 if basic else 0.65, mat)
			tail.rotation = turn
			tail.flip_h = dir.x < 0
		blade.hide()
		return
	_frame(blade, atlas, frame)
	blade.material = mat
	blade.rotation = turn
	blade.flip_h = dir.x < 0
	blade.global_position = pos
	blade.scale = Vector2.ONE * scale_factor
	blade.z_index = 3 if dir.y < -0.5 else 6

func _dash(cb: Dictionary, t: float, dir: Vector2) -> void:
	var feet := _actor.global_position
	var appear := float(cb.appear)
	var hidden := t >= 0.08 and t < appear
	body.visible = not hidden
	_outline.visible = not hidden
	_actor.get("_shadow").visible = not hidden
	if not hidden:
		var pose := (0 if t < 0.04 else 1) if t < appear else (2 if t < appear + 0.06 else 3)
		_pose(body, "e", dir, pose, feet)
		_pose(_outline, "outline", dir, pose, feet)
	if hidden:
		if not _path.is_in_group("ninja_dash_trail"):
			_path.add_to_group("ninja_dash_trail")
		_frame(_path, "A_dash", clampi(int((t - 0.08) / 0.02), 0, 10))
		_line(_path, cb.start, feet, 0.38)
	else:
		_path.hide()
	for key in cb.crossed:
		var enemy := (cb.crossed[key] as WeakRef).get_ref() as Node2D
		if not is_instance_valid(enemy):
			if _marks.has(key):
				_marks[key].hide()
			continue
		if not _marks.has(key):
			_marks[key] = _layer(9)
			_frame(_marks[key], "mark", 0)
			_marks[key].scale = Vector2.ONE * 0.52
		_marks[key].global_position = enemy.global_position + Vector2(0, Feedback.body_box(enemy).get_center().y)

func _blink(cb: Dictionary, t: float, dir: Vector2, contact: Vector2) -> void:
	var landing := float(cb.landing)
	var feet := _actor.global_position
	var time := t if t < landing else 1.16 + (t - landing)
	var center := contact + CHEST
	if t < 0.22:
		center = cb.start + CHEST
	if t >= landing:
		center = cb.get("last_pos", contact) + CHEST
	_actor.get("_shadow").visible = t >= landing
	body.visible = t >= landing - 0.16
	if body.visible:
		var fall := clampf((landing - t) / 0.16, 0, 1)
		_pose(body, "r", dir, 3 if t >= landing + 0.075 else clampi(int((1.0-fall)*3),0,3), feet - Vector2(0, 68.0 * fall))
		if t >= landing + 0.09:
			_pose(body, "r", dir, 4, feet)
	while _last_cut < 9 and t + 0.0001 >= float(cb.times[_last_cut + 1]) and float(cb.times[_last_cut + 1]) < landing:
		_last_cut += 1
		var offset := Vector2.RIGHT.rotated(_last_cut * 2.4) * 30.0
		var mat := _teal if _summoned and _last_cut % 2 == 1 else _red
		_ghost(contact + offset, contact - offset * 0.6, -offset.normalized(), mat, 0.115)
	_cuts.material = _teal if _summoned and _last_cut % 2 == 1 and t < landing - 0.16 else null
	if time < 1.26 - 0.0001:
		_r_frame(_cuts, time)
		_cuts.scale = Vector2.ONE * 0.31
		_cuts.global_position = center
	elif not _tails.has("r"):
		_tails["r"] = true
		_cuts.hide()
		var tail := _effect("thousand-cuts_2", center, 0.31, 0, 35, 0.34)
		effects.back()["r_time"] = 1.26
		_r_frame(tail, 1.26)

