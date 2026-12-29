extends SceneTree

## Elf / orc boss art: files, sizes, runtime choice, fallback. Not a visual PASS.
## godot4 --headless --path . -s res://scripts/core/validate_boss_world_variants.gd

const BOSSES := ["fenrir", "malkav", "malachi", "gorgon", "lilith", "bone_golem", "behemoth", "vorak", "morgana"]
const DIR := "res://assets/sprites/monsters/bosses"

var _ok := true


func _init() -> void:
	call_deferred("_run")


func _check(ok: bool, msg: String) -> void:
	if not ok or not msg.begins_with("-"):
		print("PASS: " if ok else "FAIL: ", msg)
	_ok = _ok and ok


func _pngs(dir: String) -> Array:
	var out: Array = []
	for sub in ["", "walk/", "attack/", "skill/", "hit/", "death/"]:
		var d := DirAccess.open(dir + "/" + sub)
		if d == null:
			continue
		for f in d.get_files():
			if f.ends_with(".png"):
				out.append(sub + f)
	return out


func _actor(boss_id: String) -> Node2D:
	var gs: Node = root.get_node("/root/GameState")
	var a: Node2D = load("res://scripts/combat/boss_actor.gd").new()
	root.add_child(a)
	a.setup_from_boss(gs.get_boss_def(boss_id))
	return a


func _run() -> void:
	var factory = load("res://scripts/combat/sprite_factory.gd")
	for id in BOSSES:
		var base := "%s/%s" % [DIR, id]
		var names := _pngs(base)
		var human := _actor(id)
		_check(factory.boss_root_path(id) == base, "- %s human keeps base art" % id)
		for world in ["elf", "orc"]:
			var wid := "%s_%s" % [world, id]
			var dir := "%s/%s" % [base, world]
			_check(_pngs(dir) == names, "%s has the same %d files" % [wid, names.size()])
			for n in names:
				var img := Image.load_from_file(ProjectSettings.globalize_path(dir + "/" + n))
				_check(img != null and img.get_size() == Vector2i(512, 512) and img.get_format() == Image.FORMAT_RGBA8, "- %s/%s 512 RGBA" % [wid, n])
			for kind in [wid, "boss_" + wid, "bosses/" + wid]:
				_check(factory.boss_root_path(kind) == dir, "- %s resolves" % kind)
			var a := _actor(wid)
			var sf: SpriteFrames = a._sprite.sprite_frames
			_check(sf.get_frame_texture("idle", 0).resource_path == dir + "/idle.png", "- %s actor idle" % wid)
			for anim in ["walk", "attack", "hit", "death"]:
				var hf: SpriteFrames = human._sprite.sprite_frames
				_check(sf.get_frame_count(anim) == hf.get_frame_count(anim), "- %s %s count" % [wid, anim])
				_check(sf.get_frame_texture(anim, 0).resource_path.begins_with(dir), "- %s %s art" % [wid, anim])
			var ratio: float = a._art_fit_scale / human._art_fit_scale
			_check(is_equal_approx(ratio, factory.WORLD_BOSS_DISPLAY_SCALE), "%s actor uses its art, scale x%.3f" % [wid, ratio])
			a.queue_free()
		human.queue_free()
	for id in ["demon_king", "volcano_warden"]:
		_check(factory.boss_root_path(id) == "%s/%s" % [DIR, id] and factory.boss_display_scale(id) == 1.0, "%s unchanged" % id)
	_check(factory.boss_root_path("elf_demon_king") == DIR + "/demon_king", "missing world art falls back to the base art")
	print("RESULT: ", "PASS" if _ok else "FAIL")
	quit(0 if _ok else 1)
