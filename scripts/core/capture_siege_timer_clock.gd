extends SceneTree

## Capture top-bar timer chip after clock-visibility fix.
## DISPLAY=:1 godot4 --path . --display-driver x11 -s res://scripts/core/capture_siege_timer_clock.gd

const OUT := "/opt/cursor/artifacts/siege-timer-clock"


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	var win := root.get_window()
	if win:
		win.size = Vector2i(1648, 928)
		win.content_scale_size = Vector2i(1648, 928)
		win.content_scale_mode = Window.CONTENT_SCALE_MODE_CANVAS_ITEMS
		win.content_scale_aspect = Window.CONTENT_SCALE_ASPECT_EXPAND
	DirAccess.make_dir_recursive_absolute(OUT)
	root.set_meta("village_town_id", "elderwood")
	root.set_meta("siege_castle_id", "eldria")
	root.set_meta("siege_village_id", "elderwood")
	var packed := load("res://scenes/siege/siege.tscn") as PackedScene
	var scene: Node = packed.instantiate()
	root.add_child(scene)
	await process_frame
	await create_timer(0.45).timeout
	var img: Image = root.get_texture().get_image()
	img.save_png("%s/full.png" % OUT)
	var zoom := img.get_region(Rect2i(700, 0, 280, 70))
	zoom.save_png("%s/timer_zoom.png" % OUT)
	var chip := img.get_region(Rect2i(748, 4, 170, 58))
	chip.save_png("%s/timer_chip.png" % OUT)
	print("WROTE ", OUT)
	quit(0)
