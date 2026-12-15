extends SceneTree

## Capture siege zoom controls and multi-frame engine attacks.
## DISPLAY=:1 godot4 --path . --display-driver x11 -s res://scripts/core/capture_siege_zoom_engines.gd

const OUT := "/opt/cursor/artifacts/siege-zoom-engines"


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	DirAccess.make_dir_recursive_absolute(OUT)
	await _capture_zoom(Vector2i(1648, 928), "1648")
	await _capture_zoom(Vector2i(1366, 768), "1366")
	await _capture_engine("siege_ballista", "ballista")
	await _capture_engine("siege_battering_ram", "ram")
	await _capture_engine("siege_mortar", "mortar")
	quit(0)


func _capture_zoom(size: Vector2i, tag: String) -> void:
	var scene := await _boot_siege(size)
	await create_timer(0.5).timeout
	_save("zoom_default_%s.png" % tag)
	if scene.has_method("_zoom_button"):
		scene.call("_zoom_button", 0.48)
	await process_frame
	await process_frame
	_save("zoom_in_%s.png" % tag)
	if scene.has_method("_zoom_button"):
		scene.call("_zoom_button", -0.96)
	await process_frame
	await process_frame
	_save("zoom_out_%s.png" % tag)
	scene.queue_free()
	await process_frame
	await process_frame


func _capture_engine(item_id: String, tag: String) -> void:
	var scene := await _boot_siege(Vector2i(1648, 928))
	var battle = scene.get("_battle")
	var field = scene.get("_field")
	var gs = root.get_node_or_null("/root/GameState")
	if battle != null:
		battle.lord_gate = "중문"
	if gs != null:
		gs.add_item(item_id, 2)
	if scene.has_method("_camera_center_on") and battle != null:
		scene.call("_camera_center_on", battle.ANCHOR["중문"])
	await process_frame
	var res: Dictionary = scene.call("_use_siege_item", item_id)
	print(tag, " deploy ", res)
	await create_timer(0.35).timeout
	_save("engine_%s_attack.png" % tag)
	await create_timer(0.55).timeout
	_save("engine_%s_flight.png" % tag)
	## Second call must fail while the first engine is still alive.
	var blocked: Dictionary = scene.call("_use_siege_item", item_id)
	print(tag, " duplicate ", blocked)
	scene.queue_free()
	await process_frame
	await process_frame


func _boot_siege(size: Vector2i) -> Node:
	var win := root.get_window()
	if win:
		win.size = size
		win.content_scale_size = size
		win.content_scale_mode = Window.CONTENT_SCALE_MODE_CANVAS_ITEMS
		win.content_scale_aspect = Window.CONTENT_SCALE_ASPECT_EXPAND
	for child in root.get_children():
		if child is Node and child.has_meta("siege_capture"):
			child.queue_free()
	await process_frame
	root.set_meta("village_town_id", "elderwood")
	root.set_meta("siege_castle_id", "eldria")
	root.set_meta("siege_village_id", "elderwood")
	var packed := load("res://scenes/siege/siege.tscn") as PackedScene
	var scene: Node = packed.instantiate()
	scene.set_meta("siege_capture", true)
	root.add_child(scene)
	await process_frame
	await process_frame
	await create_timer(0.35).timeout
	return scene


func _save(name: String) -> void:
	var img: Image = root.get_texture().get_image()
	var path := "%s/%s" % [OUT, name]
	if img == null:
		printerr("NULL_IMAGE ", path)
		return
	var err := img.save_png(path)
	print("SAVED ", path, " err=", err, " size=", img.get_width(), "x", img.get_height())
