extends SceneTree

## South volcano castle floor pad: climb upward after a clear.
## DISPLAY=:1 godot4 --path . --display-driver x11 -s res://scripts/core/capture_volcano_floor_pad.gd
## Sizes: 844x390 and 1366x768. Does not claim visual PASS.

const OUT_DIR := "docs/reviews/south-volcano/captures"
const ART := "/opt/cursor/artifacts/south-volcano"
const DID := "den_south_volcano"
const SIZES := [
	{"tag": "844x390", "size": Vector2i(844, 390)},
	{"tag": "1366x768", "size": Vector2i(1366, 768)},
]


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	var ds := str(DisplayServer.get_name())
	print("=== VOLCANO FLOOR PAD CAPTURE === DisplayServer=", ds)
	if ds == "headless":
		printerr("ABORT: headless — need real display for evidence PNGs")
		quit(2)
		return

	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://" + OUT_DIR))
	DirAccess.make_dir_recursive_absolute(ART)

	var gs: Node = root.get_node("/root/GameState")
	for spec in SIZES:
		gs.new_game()
		gs.set_debug_mode(true)
		gs.ensure_dungeon_progress(DID)
		gs.mark_dungeon_floor_cleared(DID, 1)
		gs.mark_dungeon_floor_cleared(DID, 2)
		gs.dungeon_set_floor(DID, 2)
		await _resize(spec["size"])
		await _combat_shot("volcano_floor_pad_%s.png" % spec["tag"])

	print("=== VOLCANO FLOOR PAD CAPTURE DONE ===")
	quit(0)


func _combat_shot(filename: String) -> void:
	root.set_meta("dungeon_id", DID)
	root.set_meta("dungeon_floor", 2)
	root.set_meta("combat_hunt_id", "dungeon_%s_f2" % DID)
	root.set_meta("hunt_id", "")
	var combat: Node = load("res://scenes/combat/combat.tscn").instantiate()
	root.add_child(combat)
	for _i in range(24):
		await process_frame
	var tex: ViewportTexture = root.get_viewport().get_texture()
	if tex == null:
		printerr("FAIL no tex ", filename)
		combat.queue_free()
		return
	var img: Image = tex.get_image()
	if img == null or img.get_width() < 8:
		printerr("FAIL empty ", filename)
		combat.queue_free()
		return
	img.save_png(ProjectSettings.globalize_path("res://" + OUT_DIR + "/" + filename))
	img.save_png(ART.path_join(filename))
	print("SHOT ", filename, " ", img.get_width(), "x", img.get_height())
	combat.queue_free()
	await process_frame
	await process_frame


func _resize(sz: Vector2i) -> void:
	var win := root.get_window()
	if win:
		win.size = sz
	DisplayServer.window_set_size(sz)
	await process_frame
	await process_frame
