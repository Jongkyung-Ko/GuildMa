extends SceneTree

## Capture siege GUI layout at design-scaled window.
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
	await create_timer(0.4).timeout

	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT_DIR))
	var img: Image = root.get_texture().get_image()
	var path := "%s/siege_layout_1648x928.png" % OUT_DIR
	img.save_png(path)
	print("WROTE ", path)
	quit(0)
