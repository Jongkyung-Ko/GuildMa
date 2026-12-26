extends SceneTree

## Repeatable siege performance measurement before and after a gate breach.
## DISPLAY=:1 godot4 --path . --display-driver x11 --audio-driver Dummy -s res://scripts/core/benchmark_siege_performance.gd

const Zones := preload("res://scripts/ui/siege_zones.gd")


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	seed(12345)
	var win := root.get_window()
	win.size = Vector2i(1366, 768)
	win.content_scale_size = Vector2i(1366, 768)
	win.content_scale_mode = Window.CONTENT_SCALE_MODE_CANVAS_ITEMS
	win.content_scale_aspect = Window.CONTENT_SCALE_ASPECT_EXPAND
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	Engine.max_fps = 0
	root.set_meta("village_town_id", "elderwood")
	root.set_meta("siege_castle_id", "eldria")
	root.set_meta("siege_village_id", "elderwood")
	var scene: Node = load("res://scenes/siege/siege.tscn").instantiate()
	root.add_child(scene)
	await process_frame
	await process_frame
	await create_timer(0.3).timeout

	var battle = scene.get("_battle")
	var field = scene.get("_field")
	battle.auto_deploy()
	var template: Dictionary = {}
	for gate in battle.GATES:
		if not battle.attackers[gate].is_empty():
			template = battle.attackers[gate][0]
			break
	if not template.is_empty():
		for gate in battle.GATES:
			var i := 0
			while battle.attackers[gate].size() < 10:
				var extra: Dictionary = template.duplicate(true)
				extra["uid"] = "bench_%s_%d" % [gate, i]
				extra["source_id"] = extra["uid"]
				battle.attackers[gate].append(extra)
				i += 1
	field.sync()
	if OS.get_environment("SIEGE_HIDE_OVERHEAD") == "1":
		field.set_overhead_display(false, false)
	var mode := OS.get_environment("SIEGE_PERFORMANCE_MODE")
	if mode != "" and field.has_method("set_performance_mode"):
		field.set_performance_mode(mode)
	for f in field.fighters.values():
		if is_instance_valid(f):
			f.hp = 99999.0
			f.hp_max = 99999.0
	battle.lord["hp"] = 99999.0
	battle.lord["max_hp"] = 99999.0
	scene.call("_begin_combat")
	scene.set("_zoom", 0.42)
	scene.call("_camera_center_on", Vector2(2154, 1500))
	await _measure("gates", scene, field)

	battle.gate_hp["중문"] = 0.0
	field.call("_refresh_door", "중문")
	battle.tower_hp = float(battle.TOWER_HP_MAX) * 0.82
	scene.call("_move_lord", "탑")
	field.tick_tower_support(0.2)
	field.sync()
	var index := 0
	for f in field.fighters.values():
		if not is_instance_valid(f) or f.is_dead:
			continue
		if str(f.siege_side) != "def" or bool(f.supporting_tower) or Zones.is_tower(str(f.gate_id)):
			if str(f.siege_side) != "def":
				f.gate_id = "중문"
			var angle := TAU * float(index) / 60.0
			var radius := 230.0 + float(index % 4) * 40.0
			var spot: Vector2 = Zones.clamp_point(Zones.TOWER_CENTER + Vector2(cos(angle), sin(angle)) * radius, [Zones.TOWER_RECT])
			f.position = spot
			f.home = spot
			index += 1
	field.call("_invalidate_gate_cache")
	scene.set("_zoom", 0.85)
	scene.call("_camera_center_on", Vector2(2154, 1500))
	await _measure("tower", scene, field)
	scene.queue_free()
	await process_frame
	quit()


func _measure(label: String, scene: Node, field) -> void:
	for i in 10:
		await process_frame
	var frames := 0
	var times: Array[float] = []
	var start := Time.get_ticks_usec()
	var last := start
	var physics_start := Engine.get_physics_frames()
	while Time.get_ticks_usec() - start < 3000000:
		await process_frame
		var now := Time.get_ticks_usec()
		times.append(float(now - last) / 1000.0)
		last = now
		frames += 1
	var elapsed := float(Time.get_ticks_usec() - start) / 1000000.0
	times.sort()
	var alive := 0
	for f in field.fighters.values():
		if is_instance_valid(f) and not f.is_dead:
			alive += 1
	print("BENCH %s live fps=%.2f avg_ms=%.2f p95_ms=%.2f fighters=%d physics_ticks=%d" % [
		label, float(frames) / elapsed, elapsed * 1000.0 / maxf(1.0, frames),
		times[mini(times.size() - 1, int(times.size() * 0.95))], alive,
		Engine.get_physics_frames() - physics_start
	])

	scene.set_process(false)
	field.set_physics_process(false)
	for f in field.fighters.values():
		if is_instance_valid(f):
			f.set_physics_process(false)
	await process_frame

	var results := {}
	var t := Time.get_ticks_usec()
	for i in 10:
		field.separate_fighters()
	results["separation"] = float(Time.get_ticks_usec() - t) / 10000.0

	t = Time.get_ticks_usec()
	for i in 10:
		for f in field.fighters.values():
			if is_instance_valid(f) and not f.is_dead:
				f._pick_foe()
	results["targeting"] = float(Time.get_ticks_usec() - t) / 10000.0

	t = Time.get_ticks_usec()
	for i in 10:
		if field.has_method("sync_frame"):
			field.sync_frame(1.0 / 60.0)
		else:
			field.sync()
	results["sync"] = float(Time.get_ticks_usec() - t) / 10000.0

	t = Time.get_ticks_usec()
	for i in 10:
		for f in field.fighters.values():
			if is_instance_valid(f) and not f.is_dead:
				f._physics_process(1.0 / 60.0)
	results["fighters"] = float(Time.get_ticks_usec() - t) / 10000.0

	t = Time.get_ticks_usec()
	for f in field.fighters.values():
		if is_instance_valid(f) and not f.is_dead:
			f._spawn_skill_fx(f, "hit")
	results["skill_effects"] = float(Time.get_ticks_usec() - t) / 1000.0

	t = Time.get_ticks_usec()
	for f in field.fighters.values():
		if is_instance_valid(f) and not f.is_dead:
			f.take_damage(2.0)
	results["hit_numbers"] = float(Time.get_ticks_usec() - t) / 1000.0

	t = Time.get_ticks_usec()
	for i in 10:
		field.layout_nameplates()
	results["nameplates"] = float(Time.get_ticks_usec() - t) / 10000.0

	t = Time.get_ticks_usec()
	for i in 10:
		field._guard_nameplates()
	results["guard"] = float(Time.get_ticks_usec() - t) / 10000.0

	field.layout_nameplates()
	var numbers: Array = []
	for f in field.fighters.values():
		if is_instance_valid(f) and not f.is_dead and numbers.size() < 30:
			var n := Node2D.new()
			field.actors.add_child(n)
			n.position = f.position + Vector2(0, -52)
			numbers.append(n)
	t = Time.get_ticks_usec()
	for i in 5:
		for n in numbers:
			field.place_damage_number(n, "55", 16)
	results["damage_numbers"] = float(Time.get_ticks_usec() - t) / 5000.0
	for n in numbers:
		n.queue_free()

	t = Time.get_ticks_usec()
	for i in 10:
		scene.set("_member_sig", "")
		scene.call("_push_gate_status")
		scene.call("_push_members_if_needed")
		scene.call("_refresh_bottom_live")
	results["panels"] = float(Time.get_ticks_usec() - t) / 10000.0
	print("BENCH %s components_ms %s" % [label, JSON.stringify(results)])

	field.set_physics_process(true)
	for f in field.fighters.values():
		if is_instance_valid(f) and not f.is_dead:
			f.set_physics_process(true)
	scene.set_process(true)
