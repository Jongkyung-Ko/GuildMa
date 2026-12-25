extends SceneTree

## Full-screen castle mine and workshop evidence (X11 display required).
## DISPLAY=:1 godot4 --path . --display-driver x11 -s res://scripts/core/capture_castle_mine.gd

const ART := "/opt/cursor/artifacts/castle-mine"
const OUT_DIR := "docs/reviews/castle-mine/captures"
const SIZES := [
	{"tag": "844x390", "size": Vector2i(844, 390)},
	{"tag": "1366x768", "size": Vector2i(1366, 768)},
]


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	var ds := str(DisplayServer.get_name())
	print("=== CASTLE MINE CAPTURE === DisplayServer=", ds)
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
	var cap_pids: Array = gs.list_guild_party_ids()
	if cap_pids.size() > 0:
		gs.toggle_mine_party(str(cap_pids[0]))
	gs.advance_game_minutes(60)

	for spec in SIZES:
		await _resize(spec["size"])
		sr.go_castle_town("eldria")
		await _settle()
		await _shot("castle_town_%s.png" % spec["tag"])

		sr.go_facility("mine")
		await _settle()
		await _shot("mine_%s.png" % spec["tag"])
		await _scroll_content_end()
		await _shot("mine_scrolled_%s.png" % spec["tag"])

		sr.go_facility("workshop")
		await _settle()
		await _shot("workshop_%s.png" % spec["tag"])
		await _scroll_content_end()
		await _shot("workshop_scrolled_%s.png" % spec["tag"])

		sr.go_facility("guild")
		await _settle()
		await _shot("guild_mana_%s.png" % spec["tag"])

	gs.capture_castle("lunasil")
	await _resize(Vector2i(1366, 768))
	sr.go_castle_town("lunasil")
	await _settle()
	await _shot("castle_town_elf_1366x768.png")
	gs.capture_castle("kargash")
	sr.go_castle_town("kargash")
	await _settle()
	await _shot("castle_town_orc_1366x768.png")

	print("=== CASTLE MINE CAPTURE DONE ===")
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


func _scroll_content_end() -> void:
	var scene := current_scene
	if scene == null:
		return
	var scroll := _find_scroll(scene)
	if scroll == null:
		return
	scroll.scroll_vertical = int(scroll.get_v_scroll_bar().max_value)
	await process_frame
	await process_frame


func _find_scroll(node: Node) -> ScrollContainer:
	if node is ScrollContainer and str(node.name) != "FacilityNavScroll":
		return node
	for child in node.get_children():
		var found := _find_scroll(child)
		if found != null:
			return found
	return null


func _shot(name: String) -> void:
	await process_frame
	var img: Image = root.get_viewport().get_texture().get_image()
	if img == null:
		printerr("null image ", name)
		return
	img.save_png(ART + "/" + name)
	img.save_png(ProjectSettings.globalize_path("res://" + OUT_DIR + "/" + name))
	print("saved ", name, " ", img.get_width(), "x", img.get_height())
