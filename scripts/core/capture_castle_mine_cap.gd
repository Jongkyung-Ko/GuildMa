extends SceneTree

## Full-screen evidence: per-castle mine remaining (max 100) on the mine page.
## DISPLAY=:1 godot4 --path . --display-driver x11 -s res://scripts/core/capture_castle_mine_cap.gd

const ART := "/opt/cursor/artifacts/castle-mine-cap"
const OUT_DIR := "docs/reviews/castle-mine-cap/captures"
const SIZES := [
	{"tag": "844x390", "size": Vector2i(844, 390)},
	{"tag": "1366x768", "size": Vector2i(1366, 768)},
]


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	var ds := str(DisplayServer.get_name())
	print("=== CASTLE MINE CAP CAPTURE === DisplayServer=", ds)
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
	gs.mana_stones = 12
	var pids: Array = gs.list_guild_party_ids()
	var assigned := 0
	for raw in pids:
		if assigned >= 2:
			break
		if gs.toggle_mine_party(str(raw), "eldria"):
			assigned += 1

	for spec in SIZES:
		await _resize(spec["size"])
		sr.go_castle_town("eldria")
		await _settle()
		sr.go_facility("mine")
		await _settle()
		await _shot("mine_eldria_%s.png" % spec["tag"])

	gs.advance_game_minutes(60)
	await _resize(Vector2i(1366, 768))
	sr.go_castle_town("eldria")
	await _settle()
	sr.go_facility("mine")
	await _settle()
	await _shot("mine_eldria_after_1366x768.png")

	gs.capture_castle("lunasil")
	sr.go_castle_town("lunasil")
	await _settle()
	sr.go_facility("mine")
	await _settle()
	await _shot("mine_lunasil_1366x768.png")

	var depleted: Dictionary = gs.call("_ensure_castle_mine", "eldria")
	depleted["remaining"] = 0
	gs.state_changed.emit()
	await _resize(Vector2i(1366, 768))
	sr.go_castle_town("eldria")
	await _settle()
	sr.go_facility("mine")
	await _settle()
	await _shot("mine_eldria_depleted_1366x768.png")

	print("=== CASTLE MINE CAP CAPTURE DONE ===")
	quit(0)


func _resize(sz: Vector2i) -> void:
	var win := root.get_window()
	if win:
		win.size = sz
		win.content_scale_size = sz
	root.get_viewport().warp_mouse(Vector2(8, 8))
	var ui := root.get_node_or_null("/root/UIStyle")
	if ui and ui.has_method("_apply_display_adapt"):
		ui.call("_apply_display_adapt")
	await process_frame
	await process_frame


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
