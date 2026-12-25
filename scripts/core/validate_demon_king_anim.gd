extends SceneTree

## Demon king walk / strike / skill / hit / death pack checks. Not a visual PASS.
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
	for anim in ["hit", "death"]:
		for i in range(4):
			var hp := "%s/%s/%s_%02d.png" % [root_dir, anim, anim, i]
			if not (ResourceLoader.exists(hp) or FileAccess.file_exists(hp)):
				_fail("missing %s" % hp)
				_finish()
				return
		if sf.get_frame_count(anim) != 4:
			_fail("%s frame count %d != 4" % [anim, sf.get_frame_count(anim)])
		else:
			_pass("%s frames=4 fps=%.1f loop=%s" % [
				anim, sf.get_animation_speed(anim), str(sf.get_animation_loop(anim))
			])
	if sf.get_animation_speed("hit") != 10.0:
		_fail("hit fps %.1f != 10" % sf.get_animation_speed("hit"))
	else:
		_pass("hit fps=10")
	if sf.get_animation_speed("death") != 6.0:
		_fail("death fps %.1f != 6" % sf.get_animation_speed("death"))
	else:
		_pass("death fps=6")
	if sf.get_animation_loop("hit") or sf.get_animation_loop("death"):
		_fail("hit/death must be non-loop")
	else:
		_pass("hit/death non-loop")
	# Fenrir pack stays intact.
	var fen: SpriteFrames = SpriteFactory.enemy_frames("bosses/fenrir")
	if fen.get_frame_count("attack") != 4 or fen.get_frame_count("walk") != 1:
		_fail("fenrir pack changed unexpectedly")
	else:
		_pass("fenrir attack pack and idle walk unchanged")
	_finish()
