extends SceneTree

## Demon king walk / strike / skill pack checks. Not a visual PASS.
## godot4 --headless --path . -s res://scripts/core/validate_demon_king_anim.gd

var _failed := 0
var _passed := 0


func _init() -> void:
	call_deferred("_run")


func _fail(msg: String) -> void:
	printerr("FAIL: ", msg)
	_failed += 1


func _pass(msg: String) -> void:
	print("PASS: ", msg)
	_passed += 1


func _finish() -> void:
	print("=== DEMON KING ANIM RESULT: %s (%d pass / %d fail) ===" % [
		"PASS" if _failed == 0 else "FAIL", _passed, _failed
	])
	quit(1 if _failed > 0 else 0)


func _run() -> void:
	print("=== DEMON KING ANIM VALIDATION ===")
	var root_dir := "res://assets/sprites/monsters/bosses/demon_king"
	if not (ResourceLoader.exists(root_dir + "/idle.png") or FileAccess.file_exists(root_dir + "/idle.png")):
		_fail("demon king idle.png missing")
	else:
		_pass("demon king idle.png kept")
	for anim in ["walk", "attack", "skill"]:
		for i in range(4):
			var p := "%s/%s/%s_%02d.png" % [root_dir, anim, anim, i]
			if not (ResourceLoader.exists(p) or FileAccess.file_exists(p)):
				_fail("missing %s" % p)
				_finish()
				return
		_pass("%s 4 frames present" % anim)
	if not SpriteFactory.has_boss_anim_pack("demon_king"):
		_fail("has_boss_anim_pack(demon_king) false")
		_finish()
		return
	_pass("has_boss_anim_pack(demon_king)")
	var sf: SpriteFrames = SpriteFactory.enemy_frames("bosses/demon_king")
	for anim in ["walk", "attack", "skill"]:
		var n := sf.get_frame_count(anim)
		if n != 4:
			_fail("%s frame count %d != 4" % [anim, n])
		else:
			_pass("%s frames=4 fps=%.1f loop=%s" % [
				anim, sf.get_animation_speed(anim), str(sf.get_animation_loop(anim))
			])
	if not sf.get_animation_loop("walk"):
		_fail("walk must loop")
	else:
		_pass("walk loops")
	if sf.get_animation_loop("attack") or sf.get_animation_loop("skill"):
		_fail("attack/skill must be non-loop")
	else:
		_pass("attack/skill non-loop")
	# Partial pack must not blank hit/death.
	if sf.get_frame_count("hit") < 1 or sf.get_frame_count("death") < 1:
		_fail("hit/death fell back to empty frames")
	else:
		var hit_tex: Texture2D = sf.get_frame_texture("hit", 0)
		if hit_tex == null or hit_tex.get_width() < 8:
			_fail("hit fallback texture too small")
		else:
			_pass("hit/death fall back to a real frame")
	# Fenrir pack stays intact.
	var fen: SpriteFrames = SpriteFactory.enemy_frames("bosses/fenrir")
	if fen.get_frame_count("attack") != 4 or fen.get_frame_count("walk") != 1:
		_fail("fenrir pack changed unexpectedly")
	else:
		_pass("fenrir attack pack and idle walk unchanged")
	_finish()
