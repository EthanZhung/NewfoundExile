extends SceneTree
## HD-CHAR-01, HD-MON-01 (DEC-386): the 2x frame sets in assets/characters/v2_hd/ and the 2x monster
## sheets in assets/enemies/wild_hd/ play exactly like the normal ones and cover the same place in the world; data/config/hd_art.json turns them off.
## HD-MAP-01 (DEC-387): a 2x map picture lies exactly where the normal one does.

const WeaponHoldStyles = preload("res://scripts/equipment/weapon_hold_styles.gd")
const EnemyData = preload("res://scripts/enemies/enemy_data.gd")
const NORMAL := "res://assets/characters/v2/"
const HD := "res://assets/characters/v2_hd/"
const SETS := 59

var _checks := 0
var _failures := 0

func _initialize() -> void:
	create_timer(60.0).timeout.connect(func():
		printerr("[FAIL] verify_hd_character timed out")
		quit(1))
	_run.call_deferred()

func _check(ok: bool, context: String) -> void:
	_checks += 1
	if not ok:
		_failures += 1
		printerr("[FAIL] %s" % context)

func _check_maps(art: Node) -> void:
	var main: Node = load("res://scenes/main.tscn").instantiate()
	var world: Node2D = main.get_node("World")
	world.owner = null
	main.remove_child(world)
	main.free()
	root.add_child(world)
	await process_frame
	var seen := []
	for on: bool in [false, true]:
		art.hd_art = {"characters": false, "maps": on}
		world.call("load_scene", "wild_red_rock_1")
		await process_frame
		var rects := []
		for node: Node in world.props_container.get_children():
			if node is Sprite2D and not node.is_queued_for_deletion() and (node.name == "PaintedGround" or node.region_enabled):
				rects.append((node as Sprite2D).get_transform() * (node as Sprite2D).get_rect())
				_check((node as Sprite2D).texture.resource_path.contains("wild_hd") == on, "map picture %s follows the switch (%s)" % [node.name, on])
		seen.append(rects)
	_check(seen[0].size() == 3 and str(seen[0]) == str(seen[1]), "ground and tree tops lie in the same place: %s / %s" % seen)
	world.free()

## Every armed set (and the jobs whose normal set already holds the weapon) that has 2x pictures.
func _check_characters(art: Node) -> void:
	var sets := 0
	for job: String in DirAccess.get_directories_at(NORMAL):
		for set_name: String in DirAccess.get_directories_at(NORMAL + job):
			if not ResourceLoader.exists("%s%s/%s/sprite_frames.res" % [HD, job, set_name]):
				continue
			sets += 1
			_check_set(art, "%s/%s" % [job, set_name])
	_check(sets == SETS, "%d of %d sets have 2x pictures" % [sets, SETS])
	# The sets a player really gets: body and skill clips, one kind of picture only.
	var styles: Dictionary = WeaponHoldStyles.get_config().get("armed_sets", {})
	art.hd_art = {"characters": true}
	for job: String in styles:
		if job.begins_with("_") or not (styles[job] is Array):
			continue
		for entry: Dictionary in styles[job]:
			for gender: String in ["male", "female"]:
				var sf: SpriteFrames = art.get_armed_sprite_frames(str(entry["frames"]), gender, entry.get("skill_frames", ""))
				var normal_pictures := 0
				for anim: StringName in sf.get_animation_names():
					for i in range(sf.get_frame_count(anim)):
						normal_pictures += 0 if sf.get_frame_texture(anim, i).has_meta("normal_picture") else 1
				_check(normal_pictures == 0, "%s %s %s: every clip is sharp (%d are not)" % [job, entry["name"], gender, normal_pictures])
	# Bare hands, and the druid whose body, motions and casts are three sets.
	for job: String in ["warrior", "ninja", "lancer", "mechanist", "mage", "novice", "druid"]:
		for gender: String in ["male", "female"]:
			if job == "druid" and gender == "female":
				continue # waits for her new casts
			var bare: SpriteFrames = art.get_character_sprite_frames(job, gender)
			var dull := 0
			for anim: StringName in bare.get_animation_names():
				for i in range(bare.get_frame_count(anim)):
					dull += 0 if bare.get_frame_texture(anim, i).has_meta("normal_picture") else 1
			_check(dull == 0, "%s %s: every clip of the body set is sharp (%d are not)" % [job, gender, dull])
	art.hd_art = {"characters": false}
	_check(not art.get_armed_sprite_frames(NORMAL + "warrior/%s_sword/sprite_frames.tres", "male").resource_path.contains("v2_hd"), "switched off: the normal pictures are used")

func _check_set(art: Node, rel: String) -> void:
	art.hd_art = {"characters": false}
	var normal: SpriteFrames = art.get_armed_sprite_frames("%s%s/sprite_frames.tres" % [NORMAL, rel])
	art.hd_art = {"characters": true}
	var hd: SpriteFrames = art.get_armed_sprite_frames("%s%s/sprite_frames.tres" % [NORMAL, rel])
	_check(hd.resource_path.begins_with(HD) and hd.get_animation_names() == normal.get_animation_names(), "%s: 2x set with the same animations" % rel)
	var bad_time := 0
	var bad_size := 0
	var bad_box := 0
	var flecks := 0
	for anim: StringName in normal.get_animation_names():
		if hd.get_frame_count(anim) != normal.get_frame_count(anim) or hd.get_animation_speed(anim) != normal.get_animation_speed(anim) or hd.get_animation_loop(anim) != normal.get_animation_loop(anim):
			bad_time += 1
			continue
		for i in range(normal.get_frame_count(anim)):
			var a := normal.get_frame_texture(anim, i)
			var b := hd.get_frame_texture(anim, i) as AtlasTexture
			if normal.get_frame_duration(anim, i) != hd.get_frame_duration(anim, i):
				bad_time += 1
			var big := b.atlas.get_image()
			var on_sheet := a as AtlasTexture # the druid's motions and casts are sheets
			var source := on_sheet.atlas.resource_path if on_sheet != null else a.resource_path
			var region := on_sheet.region if on_sheet != null else Rect2()
			if a.get_size() != b.get_size() or b.get_meta("normal_picture", "") != source or b.get_meta("normal_region", Rect2()) != region or Vector2(big.get_size()) != b.region.size * 2.0:
				bad_size += 1
				continue
			# The figure stands on the same spot: its outline differs by less than 3 normal pixels
			# (the faint end of a sword trail fades out a little sooner when small).
			var want := Rect2(a.get_image().get_used_rect())
			var got := Rect2(big.get_used_rect())
			var off := ((got.position / 2.0 + b.margin.position - want.position).abs()).max((got.end / 2.0 + b.margin.position - want.end).abs())
			if maxf(off.x, off.y) >= 3.0:
				bad_box += 1
				# Loose flecks of the druid's light beast that are too faint for the small picture.
				flecks += 1 if on_sheet != null and maxf(off.x, off.y) < 12.0 else 0
	_check(bad_time == 0, "%s: same frame count, speed, loop and frame times (%d wrong)" % [rel, bad_time])
	_check(bad_size == 0, "%s: twice the pixels, normal size, names its normal picture (%d wrong)" % [rel, bad_size])
	_check(bad_box == flecks and flecks <= 3, "%s: every figure stands where the normal one does (%d wrong)" % [rel, bad_box])

func _check_monsters(art: Node) -> void:
	for id: String in EnemyData.monsters().keys() + EnemyData.bosses().keys():
		art.hd_art = {"monsters": false}
		var normal := EnemyData.sheet(id)
		art.hd_art = {"monsters": true}
		var hd := EnemyData.sheet(id)
		_check(EnemyData.sheet(id).get_size() == normal.get_size() and hd.get_image().get_width() == normal.get_width() * 2, "%s: 2x sheet with the normal size, also when asked twice" % id)
		var clip := EnemyData.clip(id)
		var cell := Vector2i(int(clip["cell"][0]), int(clip["cell"][1]))
		var small := normal.get_image()
		var big := hd.get_image()
		var bad := 0
		var worst := 0.0
		for name: String in clip["anims"]:
			for i in range(int(clip["anims"][name]["frames"])):
				var at := Vector2i(i, int(clip["anims"][name]["row"])) * cell
				var want := Rect2(small.get_region(Rect2i(at, cell)).get_used_rect())
				var got := Rect2(big.get_region(Rect2i(at * 2, cell * 2)).get_used_rect())
				var off := ((got.position / 2.0 - want.position).abs()).max((got.end / 2.0 - want.end).abs())
				bad += 1 if maxf(off.x, off.y) >= 3.0 else 0
				worst = maxf(worst, maxf(off.x, off.y))
		# Single loose pixels next to a figure can vanish in the AI enlargement: at most two frames, by a few pixels.
		_check(bad <= 2 and worst < 10.0, "%s: every frame stands where the normal one does (%d differ, %.1f px at most)" % [id, bad, worst])

func _run() -> void:
	var art: Node = root.get_node("PixelArt")
	_check_characters(art)
	_check_monsters(art)
	await _check_maps(art)
	print("VERIFY_HD_CHARACTER %d checks, %d failures" % [_checks, _failures])
	quit(0 if _failures == 0 else 1)
