extends SceneTree

## Hits pause the battle for a moment on a fast device, and never slow it down on a slow one.
## godot4 --headless --path . -s res://scripts/core/validate_hit_stop.gd

var _failed := 0


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	root.get_node("/root/GameState").new_game()
	root.get_node("/root/SceneRouter").go_hunt("beginner_forest", true)
	for i in 80:
		await process_frame
		if current_scene != null and current_scene.has_method("request_hit_stop"):
			break
	var combat := current_scene
	combat.set_process(false)
	Engine.time_scale = 1.0
	combat._last_frame_sec = 1.0 / 60.0
	combat.request_hit_stop(0.05)
	_expect(Engine.time_scale < 0.5, "60 fps: a hit pauses the battle")
	for i in 5:
		combat._process(Engine.time_scale / 60.0)
	_expect(is_equal_approx(Engine.time_scale, 1.0), "60 fps: the pause ends within 5 frames")
	combat._last_frame_sec = 0.1
	combat.request_hit_stop(0.05)
	_expect(is_equal_approx(Engine.time_scale, 1.0), "10 fps: a hit leaves the battle speed alone")
	print("=== HIT STOP RESULT: %s ===" % ("PASS" if _failed == 0 else "FAIL"))
	quit(mini(_failed, 1))


func _expect(ok: bool, what: String) -> void:
	if not ok:
		_failed += 1
	print("%s: %s" % ["PASS" if ok else "FAIL", what])
