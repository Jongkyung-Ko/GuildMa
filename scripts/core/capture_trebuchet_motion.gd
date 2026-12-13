extends SceneTree

## Full-screen trebuchet attack frames and gate-bound stone flight.
## DISPLAY=:1 godot4 --path . --display-driver x11 -s res://scripts/core/capture_trebuchet_motion.gd

const OUT := "/opt/cursor/artifacts/trebuchet-motion"
const SIZES := [Vector2i(1648, 928), Vector2i(1366, 768)]
const GATES := ["서문", "동문", "중문"]

var _failed := 0


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	DirAccess.make_dir_recursive_absolute(OUT)
	for size in SIZES:
		await _run_size(size)
	print("=== RESULT: %s (%d fail) ===" % ["PASS" if _failed == 0 else "FAIL", _failed])
	quit(0 if _failed == 0 else 1)


func _run_size(size: Vector2i) -> void:
	var win := root.get_window()
	if win:
		win.size = size
		win.content_scale_size = size
		win.content_scale_mode = Window.CONTENT_SCALE_MODE_CANVAS_ITEMS
		win.content_scale_aspect = Window.CONTENT_SCALE_ASPECT_EXPAND

	var gs: Node = root.get_node("/root/GameState")
	gs.new_game()
	gs.gold = 99999
	gs.add_item("siege_trebuchet", 8)

	root.set_meta("village_town_id", "elderwood")
	root.set_meta("siege_castle_id", "eldria")
	root.set_meta("siege_village_id", "elderwood")

	var packed := load("res://scenes/siege/siege.tscn") as PackedScene
	var scene: Node = packed.instantiate()
	root.add_child(scene)
	await process_frame
	await process_frame
	await create_timer(0.45).timeout

	var battle = scene.get("_battle")
	if battle != null:
		var roster: Array = battle.roster
		var placed := 0
		for src in roster:
			if placed >= 3:
				break
			if str(battle.deploy("서문", str(src.get("id", "")))) == "":
				placed += 1
		if scene.has_method("_sync_tokens"):
			scene.call("_sync_tokens")

	if scene.has_method("_begin_combat"):
		scene.call("_begin_combat")
	await process_frame
	await create_timer(0.25).timeout

	var field = scene.get("_field")
	if field == null:
		_fail("field missing")
		scene.queue_free()
		return
	field.fighting = true

	for gate in GATES:
		await _capture_gate(scene, field, battle, gate, size)

	scene.queue_free()
	await process_frame
	await process_frame


func _capture_gate(scene: Node, field, battle, gate: String, size: Vector2i) -> void:
	await _clear_engines(field)
	if battle != null:
		battle.lord_gate = gate
	var dep: Dictionary = field.use_bag_item("siege_trebuchet")
	print("deploy ", gate, " ", size, " -> ", dep)
	if not bool(dep.get("ok", false)):
		_fail("%s deploy failed: %s" % [gate, dep])
		return
	await process_frame
	var eng = _latest_engine(field)
	if eng == null:
		_fail("%s engine missing" % gate)
		return
	_look_at(scene, battle, gate)
	await process_frame
	await process_frame
	print("frame ", gate, " ", size, " engine=", eng.position, " door=", eng._aim_point(), " flip=", eng._sprite.flip_h if eng._sprite else false, " tex=", eng._frame_index)
	var tag := "%s_%s" % [_gate_tag(gate), "%dx%d" % [size.x, size.y]]
	_snap("%s_00_windup" % tag)
	if int(eng._frame_index) < 0:
		_fail("%s attack frames did not start" % tag)
	## Frame 0 is already showing. Step the remaining throw.
	for i in range(1, 6):
		await create_timer(0.10).timeout
		_snap("%s_%02d_frame" % [tag, i])
	var waited := 0.0
	while waited < 0.45 and _count_projectiles(field, eng) <= 0:
		await create_timer(0.04).timeout
		waited += 0.04
	if _count_projectiles(field, eng) <= 0:
		_fail("%s stone did not leave the engine" % tag)
	else:
		_snap("%s_06_release" % tag)
		await create_timer(0.30).timeout
		_snap("%s_07_midflight" % tag)
		await create_timer(0.20).timeout
		_snap("%s_08_near_gate" % tag)
	await create_timer(0.28).timeout
	_snap("%s_09_recover" % tag)


func _look_at(scene: Node, battle, gate: String) -> void:
	## Camera uses plate coordinates. The gate anchor keeps the engine and door in frame.
	if battle == null or not scene.has_method("_camera_center_on"):
		return
	var gate_art := {
		"서문": Vector2(929, 1291),
		"동문": Vector2(3360, 1240),
		"중문": Vector2(1960, 2160),
	}
	var door: Vector2 = gate_art.get(gate, battle.ANCHOR.get(gate, Vector2(1960, 2160)))
	var engine_pos := Vector2(1960, 2385)
	var eng = _latest_engine_from_scene(scene)
	if eng != null:
		engine_pos = eng.position
	scene.set("_zoom", 1.05)
	scene.call("_camera_center_on", engine_pos.lerp(door, 0.5))
	if scene.has_method("_apply_camera"):
		scene.call("_apply_camera")


func _gate_tag(gate: String) -> String:
	match gate:
		"서문":
			return "west"
		"동문":
			return "east"
		_:
			return "center"


func _fail(msg: String) -> void:
	_failed += 1
	printerr("FAIL: ", msg)


func _clear_engines(field) -> void:
	var live: Array = field.active_engines()
	for eng in live:
		if eng != null and is_instance_valid(eng):
			field._on_engine_finished(eng)
			eng.queue_free()
	if field.actors != null:
		for c in field.actors.get_children():
			if c is Sprite2D and c.get_script() == null:
				c.queue_free()
	await process_frame
	await process_frame


func _latest_engine_from_scene(scene: Node):
	var field = scene.get("_field")
	if field == null:
		return null
	return _latest_engine(field)


func _latest_engine(field):
	var engines: Array = field.active_engines()
	if engines.is_empty():
		return null
	return engines[engines.size() - 1]


func _count_projectiles(field, eng) -> int:
	var n := 0
	if field == null or field.actors == null:
		return 0
	var body = eng._sprite if eng != null and is_instance_valid(eng) else null
	for c in field.actors.get_children():
		if c is Sprite2D and c != body and c.get_script() == null:
			n += 1
	return n


func _snap(name: String) -> void:
	var img: Image = root.get_texture().get_image()
	if img == null:
		_fail("null image for %s" % name)
		return
	var path := "%s/%s.png" % [OUT, name]
	img.save_png(path)
	print("saved ", path, " ", img.get_width(), "x", img.get_height())
