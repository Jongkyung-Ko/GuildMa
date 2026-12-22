extends SceneTree

## Human world map with the south volcano lair selected.
## DISPLAY=:1 godot4 --path . --display-driver x11 -s res://scripts/core/capture_south_volcano_map.gd
## Required sizes: 844x390 and 1366x768. Does not claim visual PASS.

const OUT_DIR := "docs/reviews/south-volcano/captures"
const ART := "/opt/cursor/artifacts/south-volcano"
const SIZES := [
	{"tag": "844x390", "size": Vector2i(844, 390)},
	{"tag": "1366x768", "size": Vector2i(1366, 768)},
]


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	var ds := str(DisplayServer.get_name())
	print("=== SOUTH VOLCANO MAP CAPTURE === DisplayServer=", ds)
	if ds == "headless":
		printerr("ABORT: headless — need real display for evidence PNGs")
		quit(2)
		return

	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://" + OUT_DIR))
	DirAccess.make_dir_recursive_absolute(ART)
	var store := OS.get_environment("STORE_DIR")
	if store != "":
		DirAccess.make_dir_recursive_absolute(store)

	var gs: Node = root.get_node("/root/GameState")
	var sr: Node = root.get_node("/root/SceneRouter")

	for spec in SIZES:
		gs.new_game()
		await _resize(spec["size"])
		sr.go_world_map()
		await _settle()
		await _shot("world_map_main_%s.png" % spec["tag"], store)
		var wm := _find_world_map()
		if wm == null or not wm.has_method("_select_marker"):
			printerr("FAIL: world map missing")
			quit(1)
			return
		wm.call("_select_marker", "deadcrown")
		await _settle()
		await _shot("world_map_deadcrown_%s.png" % spec["tag"], store)
		wm.call("_select_marker", "south_volcano")
		await _settle()
		await _shot("world_map_volcano_locked_%s.png" % spec["tag"], store)

		for m in gs.members:
			m["level"] = 100
		gs.castle_owners["abysscal"] = "player"
		wm.call("_select_marker", "south_volcano")
		await _settle()
		await _shot("world_map_volcano_open_%s.png" % spec["tag"], store)

	print("=== SOUTH VOLCANO MAP CAPTURE DONE ===")
	quit(0)


func _find_world_map() -> Node:
	var current := root.get_tree().current_scene
	if current and current.has_method("_select_marker"):
		return current
	for c in root.get_children():
		if c is Control and c.has_method("_select_marker"):
			return c
	return null


func _resize(sz: Vector2i) -> void:
	var win := root.get_window()
	if win:
		win.size = sz
	DisplayServer.window_set_size(sz)
	await process_frame
	await process_frame


func _settle() -> void:
	await process_frame
	await process_frame
	await process_frame
	await create_timer(0.2).timeout


func _shot(name: String, store: String) -> void:
	await process_frame
	await process_frame
	var tex: ViewportTexture = root.get_viewport().get_texture()
	if tex == null:
		printerr("FAIL no tex ", name)
		return
	var img: Image = tex.get_image()
	if img == null or img.get_width() < 8:
		printerr("FAIL empty image ", name)
		return
	img.save_png(ProjectSettings.globalize_path("res://" + OUT_DIR + "/" + name))
	img.save_png(ART.path_join(name))
	if store != "":
		img.save_png(store.path_join(name))
	print("SHOT ", name, " ", img.get_width(), "x", img.get_height())
