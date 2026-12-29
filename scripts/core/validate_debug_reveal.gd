extends SceneTree

## Release-build debug entry: hold the settings title for 3 seconds.
## Set DEBUG_REVEAL_OUT=<dir> to also write captures (needs a display).
## godot4 --headless --path . -s res://scripts/core/validate_debug_reveal.gd

const SETTINGS_SCRIPT := "res://scripts/ui/settings_screen.gd"  ## loaded at run time: it needs the autoloads
const SIZES := [Vector2i(1366, 768), Vector2i(844, 390)]

var _ok := true
var _gs: Node


func _init() -> void:
	call_deferred("_run")


func _check(ok: bool, msg: String) -> void:
	print("PASS: " if ok else "FAIL: ", msg)
	_ok = _ok and ok


func _open() -> Control:
	root.set_meta("settings_from_title", true)
	change_scene_to_file("res://scenes/title/settings.tscn")
	for _i in 12:
		await process_frame
	return current_scene as Control


func _send(title: Control, touch: bool, pressed: bool) -> void:
	var p := title.get_global_transform_with_canvas() * (title.size * 0.5)
	if touch:
		var t := InputEventScreenTouch.new()
		t.position = p
		t.pressed = pressed
		root.push_input(t, true)
	else:
		var m := InputEventMouseButton.new()
		m.button_index = MOUSE_BUTTON_LEFT
		m.position = p
		m.global_position = p
		m.pressed = pressed
		root.push_input(m, true)


func _hold(screen: Control, touch: bool, sec: float) -> void:
	var title := screen.find_child("SettingsTitle", true, false) as Control
	_send(title, touch, true)
	await create_timer(sec).timeout
	_send(title, touch, false)
	await process_frame


func _shown(screen: Control) -> bool:
	return screen._debug_check.is_visible_in_tree() and screen._debug_hint.is_visible_in_tree()


func _shot(tag: String) -> void:
	var dir := OS.get_environment("DEBUG_REVEAL_OUT")
	if dir == "":
		return
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("%s/%s.png" % [dir, tag])


func _run() -> void:
	_gs = root.get_node("/root/GameState")
	_gs.debug_mode = false
	var screen: Control = await _open()
	_check(_shown(screen) == OS.is_debug_build(), "debug build keeps the row visible")

	var settings: GDScript = load(SETTINGS_SCRIPT)
	settings.treat_as_release = true
	for sz in SIZES:
		var tag := "%dx%d" % [sz.x, sz.y]
		var touch: bool = sz.x == 844
		root.size = sz
		screen = await _open()
		_check(not _shown(screen), "%s release starts hidden" % tag)
		await _shot("settings_hidden_%s" % tag)
		await _hold(screen, touch, 1.5)
		await create_timer(2.0).timeout
		_check(not _shown(screen), "%s short hold does nothing" % tag)
		await _hold(screen, touch, 3.3)
		_check(_shown(screen), "%s 3s %s hold reveals" % [tag, "touch" if touch else "mouse"])
		_check(screen.find_child("SettingsToast", true, false) != null, "%s toast shown" % tag)
		_check(not _gs.is_debug_mode(), "%s reveal alone does not enable debug" % tag)
		var pr: Rect2 = screen._panel.get_global_rect()
		_check(root.get_visible_rect().encloses(pr), "%s panel inside viewport" % tag)
		_check(screen._help.visible == (sz.y >= 500), "%s help block rule kept" % tag)
		await _shot("settings_shown_%s" % tag)
		screen = await _open()
		_check(not _shown(screen), "%s reopening hides it again" % tag)

	_gs.set_debug_mode(true)
	screen = await _open()
	_check(_shown(screen), "reopening with debug on shows it at once")
	_gs.set_debug_mode(false)
	settings.treat_as_release = false
	print("RESULT: ", "PASS" if _ok else "FAIL")
	quit(0 if _ok else 1)
