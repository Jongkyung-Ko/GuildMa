extends SceneTree

## Captures the siege bottom bar and the item light. PNGs go to OUT_DIR (default /tmp/cap).
## xvfb-run -a godot4 --path . --rendering-driver opengl3 -s res://scripts/core/capture_siege_bottom_bar.gd

var out_dir := OS.get_environment("OUT_DIR") if OS.get_environment("OUT_DIR") != "" else "/tmp/cap"


func _init() -> void:
	call_deferred("_run")


func _shot(tag: String) -> void:
	await process_frame
	await process_frame
	root.get_texture().get_image().save_png("%s/%s.png" % [out_dir, tag])


func _run() -> void:
	DirAccess.make_dir_recursive_absolute(out_dir)
	root.set_meta("village_town_id", "elderwood")
	root.set_meta("siege_castle_id", "eldria")
	root.set_meta("siege_village_id", "elderwood")
	var win := root.get_window()
	var lang := OS.get_environment("SHOT_LANG")
	if lang != "":
		TranslationServer.set_locale(lang)
	for size: Vector2i in [Vector2i(1648, 928), Vector2i(1366, 768), Vector2i(844, 390)]:
		win.size = size
		var scene: Node = load("res://scenes/siege/siege.tscn").instantiate()
		root.add_child(scene)
		await create_timer(1.0).timeout
		var tag := "%dx%d%s" % [size.x, size.y, "_" + lang if lang != "" else ""]
		await _shot("siege_" + tag)
		var side = scene._side_panels
		var row: Control = side._item_btns[1]
		var move := InputEventMouseMotion.new()
		move.position = root.get_final_transform() * row.get_global_transform_with_canvas() * (row.size * 0.5)
		move.global_position = move.position
		Input.parse_input_event(move)
		await create_timer(0.2).timeout
		await _shot("hover_" + tag)
		scene._begin_combat()
		await create_timer(0.3).timeout
		for press in [true, false]:
			var click := InputEventMouseButton.new()
			click.button_index = MOUSE_BUTTON_LEFT
			click.pressed = press
			click.position = move.position
			click.global_position = move.position
			Input.parse_input_event(click)
			await process_frame
		var light: Control = row.get_node("Flash")
		print("USED ", tag, " left=", side.items[1]["count"], " blinking=", row.has_meta("flash"))
		## The blink is caught at its peak whatever the frame rate.
		if row.has_meta("flash"):
			row.get_meta("flash").pause()
			light.modulate.a = 1.0
		await _shot("used_" + tag)
		if row.has_meta("flash"):
			row.get_meta("flash").play()
		await create_timer(1.0).timeout
		print("AFTER ", tag, " blinking=", row.has_meta("flash"), " alpha=", light.modulate.a)
		## The deploy button still takes clicks through its icon and text.
		var deploy: Control = scene._design.get_node("DeployButton")
		for press in [true, false]:
			var click := InputEventMouseButton.new()
			click.button_index = MOUSE_BUTTON_LEFT
			click.pressed = press
			click.position = root.get_final_transform() * deploy.get_global_transform_with_canvas() * (deploy.size * 0.5)
			click.global_position = click.position
			Input.parse_input_event(click)
			await process_frame
		print("DEPLOY OPEN ", tag, " ", scene._deploy.visible)
		scene.queue_free()
		await process_frame
	quit(0)
