extends SceneTree

## Full-screen elf/orc/human world map captures (X11 display required).
## DISPLAY=:1 godot4 --path . --display-driver x11 -s res://scripts/core/capture_other_world_maps.gd

const OUT_DIR := "docs/reviews/elf-orc-worlds/captures"
const ART := "/opt/cursor/artifacts/elf-orc-worlds"
const SIZES := [
	{"tag": "844x390", "size": Vector2i(844, 390)},
	{"tag": "1366x768", "size": Vector2i(1366, 768)},
]
const WORLDS := [
	{"id": "human", "castle": "eldria", "village": "elderwood"},
	{"id": "elf", "castle": "lunasil", "village": "silvaren"},
	{"id": "orc", "castle": "gromgar", "village": "bloodbanner"},
]


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	var ds := str(DisplayServer.get_name())
	print("=== OTHER WORLD MAP CAPTURE === DisplayServer=", ds)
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
	gs.new_game()

	for spec in SIZES:
		await _resize(spec["size"])
		for world in WORLDS:
			root.set_meta("village_town_id", "elderwood")
			sr.go_world_map()
			await _settle()
			var wm := _find_world_map()
			if wm == null:
				printerr("FAIL world map missing")
				quit(1)
				return
			if str(world["id"]) != "human" and wm.has_method("_switch_world"):
				wm.call("_switch_world", str(world["id"]))
				await _settle()
			var marker_n := 0
			if wm.get("_markers") is Array:
				marker_n = (wm.get("_markers") as Array).size()
			if marker_n != 12 or str(wm.get("_world_id")) != str(world["id"]):
				printerr("FAIL markers ", world["id"], " count=", marker_n, " world=", wm.get("_world_id"))
				quit(1)
				return
			await _shot("%s_main_%s.png" % [world["id"], spec["tag"]], store)
			if wm.has_method("_select_marker"):
				wm.call("_select_marker", str(world["castle"]))
				await _settle()
				await _shot("%s_castle_%s.png" % [world["id"], spec["tag"]], store)
				wm.call("_select_marker", str(world["village"]))
				await _settle()
				await _shot("%s_village_%s.png" % [world["id"], spec["tag"]], store)

	print("=== OTHER WORLD MAP CAPTURE DONE ===")
	quit(0)


func _find_world_map() -> Node:
	var current := root.get_tree().current_scene
	if current and str(current.name).begins_with("WorldMap"):
		return current
	for c in root.get_children():
		if c is Control and c.has_method("_select_marker"):
			return c
	return null


func _resize(size: Vector2i) -> void:
	var win := root.get_window()
	if win:
		win.size = size
	await process_frame
	await process_frame
	await process_frame


func _settle() -> void:
	for _i in range(8):
		await process_frame
	await create_timer(0.15).timeout


func _shot(filename: String, store: String) -> void:
	await process_frame
	var img: Image = root.get_viewport().get_texture().get_image()
	if img == null:
		printerr("FAIL null image ", filename)
		return
	var out := ProjectSettings.globalize_path("res://" + OUT_DIR + "/" + filename)
	img.save_png(out)
	img.save_png(ART + "/" + filename)
	if store != "":
		img.save_png(store.path_join(filename))
	print("SHOT ", filename, " ", img.get_width(), "x", img.get_height())
