extends SceneTree

## Capture the siege deploy dialog after auto-deploy.
## DISPLAY=:1 godot4 --path . --display-driver x11 -s res://scripts/core/capture_siege_auto_deploy.gd

const OUT_DIR := "/opt/cursor/artifacts/siege-auto-deploy"


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	DirAccess.make_dir_recursive_absolute(OUT_DIR)
	await _capture(Vector2i(1648, 928), "1648")
	await _capture(Vector2i(1366, 768), "1366")
	quit(0)


func _capture(size: Vector2i, tag: String) -> void:
	var win := root.get_window()
	if win:
		win.size = size
		win.content_scale_size = size
		win.content_scale_mode = Window.CONTENT_SCALE_MODE_CANVAS_ITEMS
		win.content_scale_aspect = Window.CONTENT_SCALE_ASPECT_EXPAND
	for child in root.get_children():
		if child.name != "" or true:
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
	await create_timer(0.6).timeout
	if scene.has_method("_open_deploy"):
		scene.call("_open_deploy")
	await process_frame
	await create_timer(0.35).timeout
	_save("before_%s.png" % tag)
	var deploy = scene.get("_deploy")
	var battle = scene.get("_battle")
	var note := ""
	if deploy != null and deploy.has_method("_on_auto"):
		deploy.call("_on_auto")
		var status = deploy.get("_status")
		if status != null:
			note = str(status.text)
		print(tag, " ", note)
	elif battle != null:
		note = str(battle.auto_deploy())
		print(tag, " ", note)
	await process_frame
	await create_timer(0.35).timeout
	_save("auto_%s.png" % tag)
	if deploy != null and deploy.has_method("_on_gate_pressed"):
		for gate in ["중문", "동문"]:
			deploy.call("_on_gate_pressed", gate)
			var status2 = deploy.get("_status")
			if status2 != null and note != "":
				status2.text = note
			await process_frame
			await create_timer(0.25).timeout
			_save("auto_%s_%s.png" % [tag, gate])
	scene.queue_free()
	await process_frame
	await process_frame


func _save(name: String) -> void:
	var img: Image = root.get_texture().get_image()
	var path := "%s/%s" % [OUT_DIR, name]
	if img == null:
		push_error("null image " + path)
		return
	img.save_png(path)
	print("WROTE ", path, " ", img.get_width(), "x", img.get_height())
