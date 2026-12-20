extends SceneTree

## World-map castle menu + occupying guild member browse captures.
## DISPLAY=:1 godot4 --path . --display-driver x11 -s res://scripts/core/capture_occupying_guilds.gd

const OUT_DIR := "docs/reviews/occupying-guilds/captures"
const ART := "/opt/cursor/artifacts/occupying-guilds"
const SIZES := [
	{"tag": "844x390", "size": Vector2i(844, 390)},
	{"tag": "1366x768", "size": Vector2i(1366, 768)},
]
const CASTLES := ["eldria", "icecrown", "abysscal"]


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	var ds := str(DisplayServer.get_name())
	print("=== OCCUPYING GUILD CAPTURE === DisplayServer=", ds)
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
		sr.go_world_map()
		await _settle()
		await _shot("world_map_main_%s.png" % spec["tag"], store)
		var wm := _find_world_map()
		if wm == null:
			printerr("FAIL world map missing")
			quit(1)
			return
		for castle_id in CASTLES:
			wm.call("_on_marker_pressed", castle_id, "castle")
			await _settle()
			await _shot("castle_menu_%s_%s.png" % [castle_id, spec["tag"]], store)
			wm.call("_open_guild_info")
			await _settle()
			await _shot("guild_info_%s_%s.png" % [castle_id, spec["tag"]], store)
			_scroll_guild_to_member(wm, "%s_dps_01" % castle_id)
			await _settle()
			await _shot("guild_info_%s_roster_%s.png" % [castle_id, spec["tag"]], store)
			wm.call("_close_guild_info")
			await _settle()
			await _shot("guild_info_closed_%s_%s.png" % [castle_id, spec["tag"]], store)

	print("=== OCCUPYING GUILD CAPTURE DONE ===")
	quit(0)


func _scroll_guild_to_member(wm: Node, member_id: String) -> void:
	var info: Node = wm.get("_guild_info")
	if info == null:
		return
	var buttons = info.get("_card_buttons")
	if typeof(buttons) != TYPE_DICTIONARY or not buttons.has(member_id):
		return
	var card := buttons[member_id] as Control
	var cards := info.find_child("MemberCards", true, false)
	if card == null or cards == null:
		return
	var scroll := cards.get_parent() as ScrollContainer
	if scroll:
		scroll.scroll_vertical = int(card.position.y)


func _find_world_map() -> Node:
	var current := root.get_tree().current_scene
	if current and current.has_method("_open_guild_info"):
		return current
	for c in root.get_children():
		if c.has_method("_open_guild_info"):
			return c
	return null


func _resize(sz: Vector2i) -> void:
	var win := root.get_window()
	if win:
		win.size = sz
	await process_frame
	await process_frame


func _settle() -> void:
	await process_frame
	await process_frame
	await process_frame
	await create_timer(0.35).timeout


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
