extends SceneTree

## Start a siege, let fighters close on the gates, then capture and measure gaps.
## DISPLAY=:1 godot4 --path . --display-driver x11 -s res://scripts/core/capture_siege_overlap.gd

const OUT_DIR := "res://docs/reviews/siege-gui/captures"
const GAP := 76.0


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
	await create_timer(0.45).timeout

	var battle = scene.get("_battle")
	var field = scene.get("_field")
	if battle == null or field == null:
		push_error("missing battle/field")
		quit(1)
		return

	var placed := 0
	for src in battle.roster:
		if placed >= 8:
			break
		var err := str(battle.deploy("서문", str(src.get("id", ""))))
		if err == "":
			placed += 1
	scene.call("_sync_tokens")
	if scene.has_method("_begin_combat"):
		scene.call("_begin_combat")
	await process_frame
	await create_timer(0.2).timeout

	## Let the live physics tick close the crowd. Manual 0.05s steps pack bodies
	## tighter than the fight the player sees, so the capture waits on real frames.
	await create_timer(2.0).timeout
	if field.has_method("separate_fighters"):
		field.separate_fighters()
	if field.has_method("layout_nameplates"):
		field.layout_nameplates()

	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT_DIR))
	_report(field)
	scene.set("_zoom", 1.25)
	scene.call("_camera_center_on", battle.ANCHOR["서문"])
	scene.call("_apply_camera")
	await process_frame
	await create_timer(0.2).timeout
	if field.has_method("layout_nameplates"):
		field.layout_nameplates()
	root.get_texture().get_image().save_png("%s/siege_overlap_west_1648x928.png" % OUT_DIR)
	print("WROTE west")

	scene.call("_camera_center_on", battle.ANCHOR["중문"])
	await process_frame
	await create_timer(0.15).timeout
	if field.has_method("layout_nameplates"):
		field.layout_nameplates()
	root.get_texture().get_image().save_png("%s/siege_overlap_center_1648x928.png" % OUT_DIR)
	print("WROTE center")

	scene.call("_camera_center_on", battle.ANCHOR["동문"])
	await process_frame
	await create_timer(0.15).timeout
	if field.has_method("layout_nameplates"):
		field.layout_nameplates()
	root.get_texture().get_image().save_png("%s/siege_overlap_east_1648x928.png" % OUT_DIR)
	print("WROTE east")

	scene.set("_zoom", 0.25)
	scene.set("_cam", Vector2.ZERO)
	scene.call("_apply_camera")
	await process_frame
	await create_timer(0.2).timeout
	if field.has_method("layout_nameplates"):
		field.layout_nameplates()
	root.get_texture().get_image().save_png("%s/siege_overlap_full_1648x928.png" % OUT_DIR)
	print("WROTE full")
	quit()


func _report(field) -> void:
	for gate in ["서문", "중문", "동문"]:
		var units: Array = []
		for f in field.fighters_on(gate):
			if f != null and is_instance_valid(f) and not f.is_dead:
				units.append(f)
		var best := INF
		var close := 0
		for i in units.size():
			for j in range(i + 1, units.size()):
				var d: float = units[i].position.distance_to(units[j].position)
				best = minf(best, d)
				if d + 0.5 < GAP:
					close += 1
		print("GAP %s n=%d min=%.1f pairs_under=%.0f %d" % [gate, units.size(), best if units.size() > 1 else -1.0, GAP, close])
