extends SceneTree

## Full-screen castle occupation evidence (X11 display required).
## DISPLAY=:1 godot4 --path . --display-driver x11 -s res://scripts/core/capture_castle_occupation.gd

const ART := "/opt/cursor/artifacts/castle-occupation"
const OUT_DIR := "docs/reviews/castle-occupation/captures"
const SIZES := [
	{"tag": "844x390", "size": Vector2i(844, 390)},
	{"tag": "1366x768", "size": Vector2i(1366, 768)},
]


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	var ds := str(DisplayServer.get_name())
	print("=== CASTLE OCCUPATION CAPTURE === DisplayServer=", ds)
	if ds == "headless":
		printerr("ABORT: headless — need real display for evidence PNGs")
		quit(2)
		return

	DirAccess.make_dir_recursive_absolute(ART)
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://" + OUT_DIR))

	var gs: Node = root.get_node("/root/GameState")
	var sr: Node = root.get_node("/root/SceneRouter")
	gs.new_game()
	gs.capture_castle("eldria")
	gs.advance_game_minutes(180)

	for spec in SIZES:
		await _resize(spec["size"])
		sr.go_world_map()
		await _settle()
		var wm := _find_script("world_map_screen")
		if wm and wm.has_method("_select_marker"):
			wm.call("_select_marker", "eldria")
			await _settle()
		await _shot("world_map_owned_eldria_%s.png" % spec["tag"])

		sr.go_castle_town("eldria")
		await _settle()
		await _shot("castle_town_%s.png" % spec["tag"])

		sr.go_facility("accounting")
		await _settle()
		await _shot("accounting_%s.png" % spec["tag"])

		sr.go_facility("shop")
		await _settle()
		await _shot("castle_shop_%s.png" % spec["tag"])

		sr.go_facility("infirmary")
		await _settle()
		await _shot("castle_hospital_%s.png" % spec["tag"])

		sr.go_facility("blacksmith")
		await _settle()
		await _shot("castle_blacksmith_%s.png" % spec["tag"])

		sr.go_facility("guild")
		await _settle()
		await _shot("castle_guild_%s.png" % spec["tag"])

	print("=== CASTLE OCCUPATION CAPTURE DONE ===")
	quit(0)


func _resize(sz: Vector2i) -> void:
	var win := root.get_window()
	if win:
		win.size = sz
		win.content_scale_size = sz
	## Keep the pointer off hotspots so a hover plate cannot cover a label.
	root.get_viewport().warp_mouse(Vector2(8, 8))
	var ui := root.get_node_or_null("/root/UIStyle")
	if ui and ui.has_method("_apply_display_adapt"):
		ui.call("_apply_display_adapt")
	await process_frame
	await process_frame
	print("LOG: resize want=", sz, " win=", win.size if win else Vector2i.ZERO, " scale=", win.content_scale_size if win else Vector2i.ZERO)


func _settle() -> void:
	for _i in 8:
		await process_frame
	await create_timer(0.12).timeout


func _shot(name: String) -> void:
	await process_frame
	var img: Image = root.get_viewport().get_texture().get_image()
	if img == null:
		printerr("null image ", name)
		return
	img.save_png(ART + "/" + name)
	img.save_png(ProjectSettings.globalize_path("res://" + OUT_DIR + "/" + name))
	print("saved ", name, " ", img.get_width(), "x", img.get_height())


func _find_script(token: String) -> Node:
	var current := current_scene
	if current and str(current.get_script()).contains(token):
		return current
	for c in root.get_children():
		if c is Control and str(c.get_script()).contains(token):
			return c
	return current
