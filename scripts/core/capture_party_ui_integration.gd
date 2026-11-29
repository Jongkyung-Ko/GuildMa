extends SceneTree

## Before/after captures for the main-targeted party UI integration.
## Hall mission-party strip, then the party formation surface, at 1280×720, 1366×768, and 844×390.
## DISPLAY=:1 godot4 --path . --display-driver x11 --rendering-driver opengl3 --audio-driver Dummy -s res://scripts/core/capture_party_ui_integration.gd

const SIZES := [
	{"tag": "1280x720", "size": Vector2i(1280, 720)},
	{"tag": "1366x768", "size": Vector2i(1366, 768)},
	{"tag": "844x390", "size": Vector2i(844, 390)},
]

var _out_dir := ""
var _failed := 0


func _init() -> void:
	call_deferred("_run")


func _fail(msg: String) -> void:
	printerr("FAIL: ", msg)
	_failed += 1


func _run() -> void:
	_out_dir = OS.get_environment("OUT_DIR")
	if _out_dir == "":
		_out_dir = "/tmp/party-ui-integration"
	DirAccess.make_dir_recursive_absolute(_out_dir)
	var gs: Node = root.get_node("/root/GameState")
	gs.call("new_game")
	var win := root.get_window()
	for spec in SIZES:
		var tag: String = spec["tag"]
		win.mode = Window.MODE_WINDOWED
		win.size = spec["size"]
		await process_frame
		await process_frame
		var err := change_scene_to_file("res://scenes/facilities/guild_hall.tscn")
		if err != OK:
			_fail("load hall %s" % tag)
			continue
		for _i in 16:
			await process_frame
		var hall := _find_hall(root)
		if hall == null:
			_fail("hall missing %s" % tag)
			continue
		if hall.has_method("_fit_party_strip"):
			hall.call("_fit_party_strip")
			for _k in 4:
				await process_frame
		print("--- hall %s win=%s image-pending ---" % [tag, win.size])
		await _capture("hall_party_%s" % tag)
		if hall.has_method("_open_formation"):
			hall.call("_open_formation", "hunt")
		elif hall.has_method("_open_assign"):
			hall.call("_open_assign", "hunt")
		else:
			_fail("no party formation entry %s" % tag)
			continue
		for _j in 12:
			await process_frame
		await _capture("party_formation_%s" % tag)
	print("=== capture_party_ui_integration fails=%d ===" % _failed)
	quit(1 if _failed > 0 else 0)


func _find_hall(n: Node) -> Node:
	if n.has_method("_refresh_party_cards") and n.has_method("_set_mode"):
		return n
	for c in n.get_children():
		var f := _find_hall(c)
		if f:
			return f
	return null


func _capture(name: String) -> void:
	await process_frame
	var img: Image = root.get_texture().get_image()
	if img == null or img.get_width() < 2:
		_fail("null image %s" % name)
		return
	var path := _out_dir.path_join("%s.png" % name)
	if img.save_png(path) != OK:
		_fail("save %s" % path)
		return
	print("WROTE ", path, " ", img.get_width(), "x", img.get_height())
