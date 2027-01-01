extends SceneTree

## Release-build debug entry: hold the settings title for 3 seconds, then enter the password.
## Uses made-up numbers with their own hash; the real password must not appear here.
## Set DEBUG_REVEAL_OUT=<dir> to also write captures (needs a display).
## godot4 --headless --path . -s res://scripts/core/validate_debug_reveal.gd

const SETTINGS_SCRIPT := "res://scripts/ui/settings_screen.gd"  ## loaded at run time: it needs the autoloads
const SIZES := [Vector2i(1366, 768), Vector2i(844, 390)]

const PW_HASH := "9642cc69668e22a357d0ae826b52dde2c54b15b2a4fa09c2555a9889cc713cad"
const GOOD := "0000"
const BAD := "1111"
const UNLOCKED := "settings_debug_unlocked"
const FAILS := "settings_debug_fails"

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


func _dialog(screen: Control) -> Control:
	var d := screen._pw_dialog as Control
	return d if d != null and is_instance_valid(d) else null


func _toast(screen: Control) -> String:
	var t := screen.get_node_or_null("SettingsToast")
	return "" if t == null else (t.get_child(0) as Label).text


func _forget() -> void:
	for key in [UNLOCKED, FAILS]:
		if root.has_meta(key):
			root.remove_meta(key)


## Press the window's own buttons, as a phone would.
func _tap(screen: Control, touch: bool, node_name: String) -> void:
	var b := screen.find_child(node_name, true, false) as Control
	for pressed in [true, false]:
		if touch: ## Through Input, so the engine turns it into a click as on a phone.
			var t := InputEventScreenTouch.new()
			t.position = root.get_final_transform() * (b.get_global_transform_with_canvas() * (b.size * 0.5))
			t.pressed = pressed
			Input.parse_input_event(t)
			Input.flush_buffered_events()
		else:
			_send(b, false, pressed)
		await process_frame


func _enter(screen: Control, touch: bool, digits: String) -> void:
	for d in digits:
		await _tap(screen, touch, "DebugPwKey" + d)
	await _tap(screen, touch, "DebugPwOk")


func _type(code: Key, unicode: int = 0) -> void:
	for pressed in [true, false]:
		var k := InputEventKey.new()
		k.keycode = code
		k.physical_keycode = code
		k.unicode = unicode
		k.pressed = pressed
		root.push_input(k, true)
	await process_frame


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
	_check(settings.DEBUG_PW_HASH == PW_HASH and settings.debug_pw_hash == PW_HASH, "the game uses the agreed hash")
	_check(GOOD.sha256_text() != PW_HASH and BAD.sha256_text() != PW_HASH, "test numbers are not the real password")
	settings.debug_pw_hash = GOOD.sha256_text()
	settings.treat_as_release = true
	for sz in SIZES:
		var tag := "%dx%d" % [sz.x, sz.y]
		var touch: bool = sz.x == 844
		root.size = sz
		screen = await _open()
		_check(not _shown(screen), "%s release starts hidden" % tag)
		_check(not screen._tutorial_check.is_visible_in_tree(), "%s tutorial row starts hidden" % tag)
		await _shot("settings_hidden_%s" % tag)
		await _hold(screen, touch, 1.5)
		await create_timer(2.0).timeout
		_check(not _shown(screen), "%s short hold does nothing" % tag)
		await _hold(screen, touch, 3.3)
		_check(_dialog(screen) != null and not _shown(screen), "%s 3s %s hold asks for the password" % [tag, "touch" if touch else "mouse"])
		var box := screen.find_child("DebugPwPanel", true, false) as Control
		_check(root.get_visible_rect().encloses(box.get_global_rect()), "%s password window inside viewport" % tag)
		_check(screen._pw_edit.secret, "%s input is masked" % tag)
		for d in "123":
			await _tap(screen, touch, "DebugPwKey" + d)
		await _shot("debug_password_%s" % tag)
		await _tap(screen, touch, "DebugPwOk")
		_check(_dialog(screen) != null and int(root.get_meta(FAILS, 0)) == 0, "%s three digits are not checked" % tag)
		await _tap(screen, touch, "DebugPwKeyBack")
		_check(screen._pw_edit.text == "12", "%s back key removes one digit" % tag)
		await _tap(screen, touch, "DebugPwCancel")
		_check(_dialog(screen) == null and not _shown(screen), "%s cancel keeps it hidden" % tag)
		await _hold(screen, touch, 3.3)
		await _enter(screen, touch, BAD)
		_check(not _shown(screen) and _toast(screen) == tr("SETTINGS_DEBUG_PW_WRONG"), "%s wrong password: %s" % [tag, _toast(screen)])
		await _enter(screen, touch, GOOD)
		_check(_shown(screen) and _dialog(screen) == null, "%s right password reveals" % tag)
		_check(screen._tutorial_check.is_visible_in_tree(), "%s the same password reveals the tutorial row" % tag)
		_check(_toast(screen) == tr("SETTINGS_DEBUG_MENU_OPEN"), "%s toast shown" % tag)
		_check(not _gs.is_debug_mode(), "%s reveal alone does not enable debug" % tag)
		var pr: Rect2 = screen._panel.get_global_rect()
		_check(root.get_visible_rect().encloses(pr), "%s panel inside viewport" % tag)
		_check(screen._help.visible == (sz.y >= 500), "%s help block rule kept" % tag)
		await _shot("settings_shown_%s" % tag)
		screen = await _open()
		_check(not _shown(screen), "%s reopening hides it again" % tag)
		await _hold(screen, touch, 3.3)
		_check(_shown(screen) and _dialog(screen) == null, "%s same run does not ask again" % tag)
		_forget()

	## Real keyboard, and the limit counted across reopened screens.
	screen = await _open()
	await _hold(screen, false, 3.3)
	await _type(KEY_A, 97)
	for _i in 4:
		await _type(KEY_1, 49)
	_check(screen._pw_edit.text == BAD, "keyboard takes digits only")
	await _type(KEY_ENTER)
	_check(int(root.get_meta(FAILS, 0)) == 1, "Enter submits")
	await _type(KEY_ESCAPE)
	_check(current_scene == screen and _dialog(screen) == null, "Esc closes only the password window")
	screen = await _open()
	await _hold(screen, false, 3.3)
	await _enter(screen, false, BAD)
	_check(_dialog(screen) != null, "second miss can try again")
	await _enter(screen, false, BAD)
	_check(_dialog(screen) == null and _toast(screen) == tr("SETTINGS_DEBUG_PW_WRONG"), "third miss closes the window")
	for reopened in [false, true]:
		if reopened:
			screen = await _open()
		await _hold(screen, false, 3.3)
		_check(_dialog(screen) == null and not _shown(screen) and _toast(screen) == tr("SETTINGS_DEBUG_PW_LOCKED"), "locked for this run (reopened: %s)" % reopened)

	_gs.set_debug_mode(true)
	screen = await _open()
	_check(_shown(screen), "reopening with debug on shows it at once")
	_gs.set_debug_mode(false)
	settings.treat_as_release = false
	settings.debug_pw_hash = PW_HASH
	_forget()
	print("RESULT: ", "PASS" if _ok else "FAIL")
	quit(0 if _ok else 1)
