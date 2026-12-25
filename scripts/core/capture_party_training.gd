extends SceneTree

## Training hall party cards: idle and in-progress clocks.
## DISPLAY=:1 godot4 --path . --display-driver x11 -s res://scripts/core/capture_party_training.gd

const ART := "/opt/cursor/artifacts/party-training"
const SIZES := [
	{"tag": "844x390", "size": Vector2i(844, 390)},
	{"tag": "1366x768", "size": Vector2i(1366, 768)},
]


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	var ds := str(DisplayServer.get_name())
	print("=== PARTY TRAINING CAPTURE === DisplayServer=", ds)
	if ds == "headless":
		printerr("ABORT: headless — need real display for evidence PNGs")
		quit(2)
		return

	DirAccess.make_dir_recursive_absolute(ART)
	var gs: Node = root.get_node("/root/GameState")
	var sr: Node = root.get_node("/root/SceneRouter")

	for spec in SIZES:
		gs.call("new_game")
		await _resize(spec["size"])
		sr.call("go_facility", "training")
		await _settle()
		await _shot("training_idle_%s.png" % spec["tag"])
		await _scroll_content_end()
		await _shot("training_idle_scrolled_%s.png" % spec["tag"])

		var ids: Array = gs.call("list_guild_party_ids")
		if ids.size() > 0:
			gs.call("start_party_training", str(ids[0]))
		if ids.size() > 1:
			gs.call("start_party_training", str(ids[1]))
		gs.call("advance_game_minutes", 50)
		sr.call("go_facility", "training")
		await _settle()
		await _shot("training_running_%s.png" % spec["tag"])
		await _scroll_content_end()
		await _shot("training_running_scrolled_%s.png" % spec["tag"])

		gs.call("advance_game_minutes", int(gs.call("training_duration_min")))
		sr.call("go_facility", "training")
		await _settle()
		await _shot("training_done_%s.png" % spec["tag"])

	print("=== PARTY TRAINING CAPTURE DONE ===")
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
	print("saved ", name, " ", img.get_width(), "x", img.get_height())
