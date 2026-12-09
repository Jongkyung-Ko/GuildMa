extends SceneTree

## Capture siege GUI: default camera + panned camera.
## DISPLAY=:1 godot4 --path . --display-driver x11 -s res://scripts/core/capture_siege_layout.gd

const OUT_DIR := "res://docs/reviews/siege-gui/captures"


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	var win := root.get_window()
	if win:
		win.size = Vector2i(1648, 928)
		win.content_scale_size = Vector2i(1648, 928)
		win.content_scale_mode = Window.CONTENT_SCALE_MODE_CANVAS_ITEMS
		win.content_scale_aspect = Window.CONTENT_SCALE_ASPECT_EXPAND

	root.set_meta("village_town_id", "elderwood")
	root.set_meta("siege_castle_id", "eldria")
	root.set_meta("siege_village_id", "elderwood")

	var packed := load("res://scenes/siege/siege.tscn") as PackedScene
	var scene: Node = packed.instantiate()
	root.add_child(scene)
	await process_frame
	await process_frame
	await create_timer(0.5).timeout

	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT_DIR))
	var img: Image = root.get_texture().get_image()
	var path := "%s/siege_layout_1648x928.png" % OUT_DIR
	img.save_png(path)
	print("WROTE ", path)

	# Pan camera to another region and capture again.
	if scene.has_method("_apply_camera"):
		scene.set("_cam", Vector2(1800, 400))
		scene.set("_zoom", 1.0)
		scene.call("_apply_camera")
		await process_frame
		await create_timer(0.25).timeout
		var img2: Image = root.get_texture().get_image()
		var path2 := "%s/siege_layout_panned_1648x928.png" % OUT_DIR
		img2.save_png(path2)
		print("WROTE ", path2)

	# Side-panel interaction state (buff on + member detail).
	var side = scene.get("_side_panels")
	if side != null:
		side.call("_on_buff_clicked", "atk")
		side.call("_on_buff_clicked", "rally")
		side.call("_on_member_clicked", 0)
		side.call("_on_gate_clicked", "서문")
		await process_frame
		await create_timer(0.25).timeout
		var img3: Image = root.get_texture().get_image()
		var path3 := "%s/siege_panels_interact_1648x928.png" % OUT_DIR
		img3.save_png(path3)
		print("WROTE ", path3)

	quit(0)
