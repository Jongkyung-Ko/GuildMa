extends SceneTree

## Full-screen siege combat captures after the combat-loop cost cuts.
## DISPLAY=:1 godot4 --path . --display-driver x11 -s res://scripts/core/capture_siege_combat_perf.gd

const OUT_DIR := "/opt/cursor/artifacts/siege-combat-perf"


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
	await create_timer(0.5).timeout
	var battle = scene.get("_battle")
	if battle != null and battle.has_method("auto_deploy"):
		print(tag, " ", battle.auto_deploy())
	if scene.has_method("_begin_combat"):
		scene.call("_begin_combat")
	await create_timer(1.4).timeout
	_save("combat_start_%s.png" % tag)
	await create_timer(2.4).timeout
	_save("combat_live_%s.png" % tag)
	scene.queue_free()
	await process_frame
	await process_frame


func _save(name: String) -> void:
	var img: Image = root.get_texture().get_image()
	var path := "%s/%s" % [OUT_DIR, name]
	if img == null:
		printerr("NULL_IMAGE ", path)
		return
	var err := img.save_png(path)
	print("SAVED ", path, " err=", err, " size=", img.get_width(), "x", img.get_height())
