extends SceneTree

## Capture closed vs breached (open) E/W gates + full map.
## DISPLAY=:1 godot4 --path . --display-driver x11 -s res://scripts/core/capture_siege_gate_states.gd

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
	var battle = scene.get("_battle")
	var field = scene.get("_field")
	if battle == null or field == null:
		push_error("missing battle/field")
		quit(1)
		return

	# Full map
	scene.set("_zoom", 0.25)
	scene.set("_cam", Vector2.ZERO)
	scene.call("_apply_camera")
	await process_frame
	await create_timer(0.25).timeout
	root.get_texture().get_image().save_png("%s/siege_map_full_1648x928.png" % OUT_DIR)
	print("WROTE full")

	# Closed west/east
	for gate in ["서문", "동문"]:
		battle.gate_hp[gate] = float(battle.GATE_HP_MAX)
		field.call("_refresh_door", gate)
	scene.set("_zoom", 1.35)
	scene.call("_camera_center_on", battle.ANCHOR["서문"])
	scene.call("_apply_camera")
	await process_frame
	await create_timer(0.2).timeout
	root.get_texture().get_image().save_png("%s/siege_gate_west_closed_1648x928.png" % OUT_DIR)
	print("WROTE west closed")

	scene.call("_camera_center_on", battle.ANCHOR["동문"])
	await process_frame
	await create_timer(0.2).timeout
	root.get_texture().get_image().save_png("%s/siege_gate_east_closed_1648x928.png" % OUT_DIR)
	print("WROTE east closed")

	# Breached / open
	for gate in ["서문", "동문"]:
		battle.gate_hp[gate] = 0.0
		field.call("_refresh_door", gate)
	scene.call("_camera_center_on", battle.ANCHOR["서문"])
	await process_frame
	await create_timer(0.2).timeout
	root.get_texture().get_image().save_png("%s/siege_gate_west_open_1648x928.png" % OUT_DIR)
	print("WROTE west open")

	scene.call("_camera_center_on", battle.ANCHOR["동문"])
	await process_frame
	await create_timer(0.2).timeout
	root.get_texture().get_image().save_png("%s/siege_gate_east_open_1648x928.png" % OUT_DIR)
	print("WROTE east open")

	quit()
