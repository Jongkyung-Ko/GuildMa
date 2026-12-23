extends SceneTree

## Settings captures for debug-mode UI.
## DISPLAY=:1 godot4 --path . --display-driver x11 -s res://scripts/core/capture_debug_settings.gd

const SIZES := [
	{"tag": "844x390", "size": Vector2i(844, 390)},
	{"tag": "1366x768", "size": Vector2i(1366, 768)},
]

var _failed := 0
var _out := "/opt/cursor/artifacts/debug-settings"


func _init() -> void:
	call_deferred("_run")


func _fail(msg: String) -> void:
	printerr("FAIL: ", msg)
	_failed += 1


func _pass(msg: String) -> void:
	print("PASS: ", msg)


func _run() -> void:
	DirAccess.make_dir_recursive_absolute(_out)
	var gs: Node = root.get_node_or_null("/root/GameState")
	var win := root.get_window()
	for spec in SIZES:
		var tag: String = spec["tag"]
		win.size = spec["size"]
		await process_frame
		await process_frame
		if gs:
			gs.debug_mode = false
		root.set_meta("settings_from_title", true)
		var err := change_scene_to_file("res://scenes/title/settings.tscn")
		if err != OK:
			_fail("load settings %s" % tag)
			continue
		for _i in 12:
			await process_frame
		await _capture("settings_debug_off_%s" % tag)
		if gs:
			gs.set_debug_mode(true)
		var screen := _find_settings(root)
		if screen != null and screen.has_method("_sync_debug_check"):
			screen.call("_sync_debug_check")
		for _j in 8:
			await process_frame
		await _capture("settings_debug_on_%s" % tag)
		_pass("captured %s" % tag)
	print("=== DEBUG SETTINGS CAPTURE: %s ===" % ("PASS" if _failed == 0 else "FAIL"))
	quit(1 if _failed > 0 else 0)


func _find_settings(n: Node) -> Node:
	if n.get_script() and str(n.get_script().resource_path).ends_with("settings_screen.gd"):
		return n
	for c in n.get_children():
		var f := _find_settings(c)
		if f:
			return f
	return null


func _find_checkbox(n: Node) -> CheckBox:
	if n is CheckBox:
		return n as CheckBox
	for c in n.get_children():
		var f := _find_checkbox(c)
		if f:
			return f
	return null


func _capture(name: String) -> void:
	await process_frame
	var img: Image = root.get_texture().get_image()
	if img == null or img.get_width() < 2:
		_fail("null image %s" % name)
		return
	var art := "%s/%s.png" % [_out, name]
	img.save_png(art)
	print("WROTE ", art, " ", img.get_width(), "x", img.get_height())
