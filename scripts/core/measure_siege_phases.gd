extends SceneTree

## Siege frame cost in three phases: opening, 50 vs 50 fight, gate breach (1366x768).
## FPS:        godot4 --path . --display-driver x11 --audio-driver Dummy -s res://scripts/core/measure_siege_phases.gd
## Categories: MEASURE_PROFILE=1 godot4 -d --fixed-fps 60 --path . ... (same script) | python3 tools/siege_profile_table.py
## The category run steps one physics tick per frame, so its numbers are ms per 60 FPS frame.

const PER_GATE := [17, 16, 16]
var _profile := false


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	seed(12345)
	_profile = OS.get_environment("MEASURE_PROFILE") == "1"
	var win := root.get_window()
	win.size = Vector2i(1366, 768)
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	Engine.max_fps = 0
	root.set_meta("village_town_id", "elderwood")
	root.set_meta("siege_castle_id", "eldria")
	root.set_meta("siege_village_id", "elderwood")
	var scene: Node = load("res://scenes/siege/siege.tscn").instantiate()
	root.add_child(scene)
	await _frames(20)
	var battle = scene.get("_battle")
	var field = scene.get("_field")
	field.set_performance_mode("off")
	fill_attackers(battle)
	field.sync()
	## Nobody falls during the samples, so every phase really holds 50 on each side.
	for f in field.fighters.values():
		f.hp_max = 999999.0
		f.hp = f.hp_max
	battle.lord["hp"] = 999999.0
	battle.lord["max_hp"] = 999999.0
	battle.GATE_HP_MAX = 999999.0
	for gate in battle.GATES:
		battle.gate_hp[gate] = battle.GATE_HP_MAX
	await _frames(10)

	scene.call("_begin_combat")
	await _measure("start", 3.0, field)
	await _wait(4.0)
	await _measure("fight", 8.0, field)
	battle.gate_hp["서문"] = 1.0
	await _measure("breach", 6.0, field)
	print("BREACHED ", field.is_breached("서문"))
	scene.queue_free()
	await process_frame
	quit()


static func fill_attackers(battle) -> void:
	battle.auto_deploy()
	var pool: Array = battle.roster.duplicate()
	var n := 0
	for g in battle.GATES.size():
		var gate: String = battle.GATES[g]
		while battle.attackers[gate].size() < PER_GATE[g]:
			var unit: Dictionary = battle._make_unit(pool[n % pool.size()], "fill_%d" % n, "atk")
			unit["source_id"] = "fill_%d" % n
			battle.attackers[gate].append(unit)
			n += 1


func _frames(n: int) -> void:
	for i in n:
		await process_frame


func _wait(sec: float) -> void:
	## Game time, so the fixed-step category run samples the same moments.
	await create_timer(sec).timeout


func _measure(label: String, sec: float, field) -> void:
	if _profile:
		print("PROFILE_BEGIN ", label)
		EngineDebugger.profiler_enable("scripts", true)
	var times: Array[float] = []
	var calls := 0.0
	var prims := 0.0
	var state := {"done": false}
	create_timer(sec).timeout.connect(func(): state.done = true)
	var frame0 := Engine.get_process_frames()
	var last := Time.get_ticks_usec()
	while not state.done:
		await process_frame
		var now := Time.get_ticks_usec()
		times.append(float(now - last) / 1000.0)
		last = now
		calls += RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME)
		prims += RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME)
	if _profile:
		EngineDebugger.profiler_enable("scripts", false)
		print("PROFILE_END %s frames=%d" % [label, Engine.get_process_frames() - frame0])
		return
	var n := times.size()
	var sum := 0.0
	for t in times:
		sum += t
	times.sort()
	## 1% low: average of the slowest 1% of frames, at least one frame.
	var worst := maxi(1, int(ceil(n * 0.01)))
	var worst_sum := 0.0
	for i in worst:
		worst_sum += times[n - 1 - i]
	var sides := [0, 0]
	for f in field.fighters.values():
		if is_instance_valid(f) and not f.is_dead:
			sides[1 if str(f.siege_side) == "def" else 0] += 1
	print("PHASE %s fps=%.1f low1=%.1f avg_ms=%.2f max_ms=%.2f frames=%d draw_calls=%d primitives=%d units=%d:%d" % [
		label, 1000.0 * n / sum, 1000.0 * worst / worst_sum, sum / n, times[n - 1], n,
		int(calls / n), int(prims / n), sides[0], sides[1]])
