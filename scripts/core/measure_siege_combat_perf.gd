extends SceneTree

## Measure siege combat frame time with a full auto-deployed army.
## DISPLAY=:1 godot4 --path . --display-driver x11 -s res://scripts/core/measure_siege_combat_perf.gd

const WARMUP_SEC := 1.2
const SAMPLE_SEC := 6.0


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	var win := root.get_window()
	if win:
		win.size = Vector2i(1648, 928)
		win.content_scale_size = Vector2i(1648, 928)
		win.content_scale_mode = Window.CONTENT_SCALE_MODE_CANVAS_ITEMS
		win.content_scale_aspect = Window.CONTENT_SCALE_ASPECT_EXPAND
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	Engine.max_fps = 0

	root.set_meta("village_town_id", "elderwood")
	root.set_meta("siege_castle_id", "eldria")
	root.set_meta("siege_village_id", "elderwood")
	var packed := load("res://scenes/siege/siege.tscn") as PackedScene
	var scene: Node = packed.instantiate()
	root.add_child(scene)
	await process_frame
	await process_frame
	await create_timer(0.4).timeout

	var battle = scene.get("_battle")
	if battle != null and battle.has_method("auto_deploy"):
		print("DEPLOY ", battle.auto_deploy())
	if scene.has_method("_begin_combat"):
		scene.call("_begin_combat")
	## Baseline samples used the pre-combat camera. Keep that view when asked,
	## so the CPU comparison is not mixed with the wider framed fight.
	if OS.get_environment("MEASURE_CAM") == "legacy":
		scene.set("_cam", Vector2(400, 840))
		if scene.has_method("_apply_camera"):
			scene.call("_apply_camera")
	await create_timer(WARMUP_SEC).timeout

	var samples: Array[float] = []
	var elapsed := 0.0
	while elapsed < SAMPLE_SEC:
		var t0 := Time.get_ticks_usec()
		await process_frame
		var dt_ms := float(Time.get_ticks_usec() - t0) / 1000.0
		samples.append(dt_ms)
		elapsed += dt_ms / 1000.0

	samples.sort()
	var sum := 0.0
	var over33 := 0
	var over50 := 0
	for ms in samples:
		sum += ms
		if ms > 33.0:
			over33 += 1
		if ms > 50.0:
			over50 += 1
	var n := samples.size()
	var avg := sum / float(maxi(n, 1))
	var p50 := samples[int(floor(float(n - 1) * 0.50))]
	var p95 := samples[int(floor(float(n - 1) * 0.95))]
	var worst := samples[n - 1]
	var fighters := 0
	var field = scene.get("_field")
	if field != null and field.get("fighters") is Dictionary:
		fighters = (field.fighters as Dictionary).size()
	_print_perf("live", samples, fighters)
	var actors = scene.get("_actors")
	if actors != null:
		actors.visible = false
		await create_timer(0.3).timeout
		_print_perf("actors_hidden", await _sample(2.0), fighters)
		actors.visible = true
	if field != null:
		field.set_physics_process(false)
		for f in field.fighters.values():
			if f != null and is_instance_valid(f):
				f.set_physics_process(false)
		await create_timer(0.3).timeout
		_print_perf("physics_off", await _sample(2.0), fighters)
	quit(0)


func _sample(seconds: float) -> Array[float]:
	var samples: Array[float] = []
	var elapsed := 0.0
	while elapsed < seconds:
		var t0 := Time.get_ticks_usec()
		await process_frame
		var dt_ms := float(Time.get_ticks_usec() - t0) / 1000.0
		samples.append(dt_ms)
		elapsed += dt_ms / 1000.0
	return samples


func _print_perf(tag: String, samples: Array[float], fighters: int) -> void:
	samples.sort()
	var sum := 0.0
	var over33 := 0
	var over50 := 0
	for ms in samples:
		sum += ms
		if ms > 33.0:
			over33 += 1
		if ms > 50.0:
			over50 += 1
	var n := samples.size()
	var avg := sum / float(maxi(n, 1))
	var p50 := samples[int(floor(float(n - 1) * 0.50))]
	var p95 := samples[int(floor(float(n - 1) * 0.95))]
	var worst := samples[n - 1]
	print("PERF %s frames=%d fighters=%d avg_ms=%.2f p50_ms=%.2f p95_ms=%.2f max_ms=%.2f over33=%d over50=%d fps=%.1f" % [
		tag, n, fighters, avg, p50, p95, worst, over33, over50, 1000.0 / maxf(avg, 0.001)
	])
