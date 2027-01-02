extends Control

const I18n = preload("res://scripts/core/i18n.gd")
const TutorialGuide = preload("res://scripts/ui/tutorial_guide.gd")

var _from_title: bool = true
var _window_buttons: Array[Button] = []
var _bgm_volume: HSlider
var _sfx_volume: HSlider
var _debug_check: CheckBox
var _tutorial_check: CheckBox
var _tutorial_row: Control
var _debug_hint: Label
var _debug_title: Label
var _debug_hold: Timer
var _debug_open: bool = false
var _pw_dialog: Control
var _pw_edit: LineEdit
var _pw_ok: Button
var _help_title: Label
var _help: Label
var _info: Label
var _panel: PanelContainer
var _lang := ""
var _box: VBoxContainer
var _debug_row: Control
var _big := false
var _focus_before: Control
var _debug_before := false

const PANEL_W := 560.0
const PANEL_W_BIG := 900.0 ## Phones shrink the 1280×720 design.
const DISPLAY_CONFIG := "user://display.cfg"
## Release builds (web too) hide the debug row until the title text is held this long.
const DEBUG_HOLD_SEC := 3.0
## SHA-256 of the 4-digit password. Never write the password itself anywhere.
const DEBUG_PW_HASH := "9642cc69668e22a357d0ae826b52dde2c54b15b2a4fa09c2555a9889cc713cad"
const DEBUG_PW_LEN := 4
const DEBUG_PW_TRIES := 3
## Kept on the root window, so both last until the game is closed and are never saved.
const DEBUG_UNLOCKED_META := "settings_debug_unlocked"
const DEBUG_FAILS_META := "settings_debug_fails"

## Tests and captures set this to see the release layout from a debug build.
static var treat_as_release: bool = false
## Tests swap in the hash of their own number.
static var debug_pw_hash: String = DEBUG_PW_HASH


## Called once at startup. Browsers only allow full screen after a click, so web is skipped.
static func apply_saved_window_mode() -> void:
	if OS.has_feature("web"):
		return
	var cfg := ConfigFile.new()
	if cfg.load(DISPLAY_CONFIG) == OK and bool(cfg.get_value("window", "fullscreen", false)):
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN)


static func save_window_mode(fullscreen: bool) -> void:
	var cfg := ConfigFile.new()
	cfg.load(DISPLAY_CONFIG) ## The language is stored in the same file.
	cfg.set_value("window", "fullscreen", fullscreen)
	cfg.save(DISPLAY_CONFIG)


func _ready() -> void:
	_from_title = bool(get_tree().root.get_meta("settings_from_title", true))
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	_focus_before = get_viewport().gui_get_focus_owner()
	_debug_before = GameState != null and GameState.is_debug_mode()
	_build()
	UIStyle.keep_focus_in(self)
	if not resized.is_connected(_fit_panel_center):
		resized.connect(_fit_panel_center)


func _notification(what: int) -> void:
	if what == NOTIFICATION_TRANSLATION_CHANGED and _panel != null and _lang != I18n.current():
		_rebuild.call_deferred()


func _rebuild() -> void:
	for c in get_children():
		remove_child(c)
		c.queue_free()
	_debug_hold = null
	_pw_dialog = null
	_build()


func _build() -> void:
	_lang = I18n.current()
	_big = get_window().size.y < 500 or UIStyle.is_mobile_like()
	var bg := ColorRect.new()
	bg.color = Color(0, 0, 0, 0.5) if _is_window() else Color(0.08, 0.09, 0.14)
	bg.set_anchors_preset(PRESET_FULL_RECT)
	add_child(bg)

	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(center)
	_panel = PanelContainer.new()
	_panel.name = "SettingsPanel"
	_panel.custom_minimum_size.x = PANEL_W_BIG if _big else PANEL_W
	var style := UIStyle.window_style()
	style.content_margin_left = 36
	style.content_margin_right = 36
	style.content_margin_top = 16 if _big else 24
	style.content_margin_bottom = 12 if _big else 18
	_panel.add_theme_stylebox_override("panel", style)
	center.add_child(_panel)

	_box = VBoxContainer.new()
	_box.add_theme_constant_override("separation", 0)
	_panel.add_child(_box)

	var title := UIStyle.label(tr("COMMON_SETTINGS"), 34 if _big else 26, UIStyle.GOLD_BRIGHT)
	title.name = "SettingsTitle"
	title.add_theme_font_override("font", UIStyle.ui_font_bold)
	_box.add_child(title)
	_box.add_child(_gap(6 if _big else 12))
	_box.add_child(_line(0.55))

	var text_size := 25 if _big else 16
	var row_height := 58 if _big else 34
	var languages := UIStyle.language_row(text_size, row_height)
	_add_row(tr("SETTINGS_LANGUAGE"), languages)

	var modes := HBoxContainer.new()
	modes.add_theme_constant_override("separation", 20)
	_window_buttons.clear()
	for key in ["SETTINGS_WINDOWED", "SETTINGS_FULL_SCREEN"]:
		var b := UIStyle.text_button(tr(key), text_size, row_height)
		b.pressed.connect(_on_window_mode.bind(_window_buttons.size()))
		_window_buttons.append(b)
		modes.add_child(b)
	_mark_window_mode(1 if DisplayServer.window_get_mode() == DisplayServer.WINDOW_MODE_FULLSCREEN else 0)
	_add_row(tr("SETTINGS_DISPLAY_MODE"), modes)

	var bgm_v := 72.0
	var sfx_v := 85.0
	if AudioManager:
		bgm_v = AudioManager.bgm_linear * 100.0
		sfx_v = AudioManager.sfx_linear * 100.0
	_bgm_volume = _add_volume_row(tr("SETTINGS_MUSIC_VOLUME"), bgm_v, _on_bgm_volume)
	_sfx_volume = _add_volume_row(tr("SETTINGS_SOUND_VOLUME"), sfx_v, _on_sfx_volume)

	## Hidden together with the debug row: both open with the same hold and password.
	_tutorial_check = _make_check(text_size)
	_tutorial_check.name = "TutorialCheck"
	_tutorial_check.toggled.connect(_on_tutorial_toggled)
	_sync_tutorial_check()
	_tutorial_row = _add_row(tr("TUTORIAL_TITLE"), _tutorial_check).get_parent().get_parent()

	var debug_box := VBoxContainer.new()
	debug_box.add_theme_constant_override("separation", 2)
	_debug_check = _make_check(text_size)
	_debug_check.toggled.connect(_on_debug_toggled)
	debug_box.add_child(_debug_check)
	_sync_debug_check()
	_debug_hint = UIStyle.label(tr("SETTINGS_ON_ENTER_ANYWHERE_ALLIES_REVIVE_AT"), 19 if _big else 13, UIStyle.TEXT_DIM)
	_debug_hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	debug_box.add_child(_debug_hint)
	_debug_title = _add_row(tr("SETTINGS_DEBUG"), debug_box)
	_debug_row = _debug_title.get_parent().get_parent()
	var release := treat_as_release or not OS.is_debug_build()
	_debug_open = not release or (GameState != null and GameState.is_debug_mode())
	if release:
		_wire_debug_hold(title)

	_help = UIStyle.label(tr("SETTINGS_MOUSE_CLICK_BUILDINGS_AND_BUTTONS_HOVER") + (tr("SETTINGS_WEB_MUSIC_STARTS_AFTER_YOUR_FIRST") if OS.has_feature("web") else ""), 14, UIStyle.TEXT)
	_help.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_help_title = _add_row(tr("SETTINGS_CONTROLS"), _help)

	_box.add_child(_gap(6 if _big else 12))
	var foot := HBoxContainer.new()
	foot.add_theme_constant_override("separation", 24)
	_box.add_child(foot)
	var back := UIStyle.text_button(tr("COMMON_CLOSE"), 28 if _big else 17, row_height)
	back.name = "Close"
	back.custom_minimum_size.x = 160 if _big else 110
	UIStyle.add_focus_mark(back)
	back.pressed.connect(_on_back)
	foot.add_child(back)
	_info = UIStyle.label(tr("SETTINGS_VOLUME_CHANGES_APPLY_RIGHT_AWAY"), 19 if _big else 13, UIStyle.OK)
	_info.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_info.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_info.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	foot.add_child(_info)

	_fit_panel_center()
	(languages.get_node("Lang_%s" % _lang) as Button).grab_focus()


func _is_window() -> bool:
	return bool(get_meta("settings_as_overlay", false))


func _gap(height: int) -> Control:
	var gap := Control.new()
	gap.custom_minimum_size.y = height
	return gap


func _line(alpha: float) -> ColorRect:
	var line := ColorRect.new()
	line.color = Color(UIStyle.GOLD, alpha)
	line.custom_minimum_size.y = 2 if _big else 1
	return line


## Name on the left, control on the right, hairline below. Returns the name label, which turns gold
## while the control has the focus.
func _add_row(text: String, control: Control) -> Label:
	var row := VBoxContainer.new()
	row.add_theme_constant_override("separation", 5 if _big else 7)
	row.add_child(_gap(0))
	var cells := HBoxContainer.new()
	cells.add_theme_constant_override("separation", 16)
	row.add_child(cells)
	var name_label := UIStyle.label(text, 23 if _big else 15, UIStyle.TEXT_DIM)
	name_label.custom_minimum_size.x = 190 if _big else 120
	name_label.size_flags_vertical = Control.SIZE_FILL
	name_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	cells.add_child(name_label)
	control.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	cells.add_child(control)
	row.add_child(_line(0.16))
	_box.add_child(row)
	for part in [control] + control.find_children("*", "Control", true, false):
		if part.focus_mode == FOCUS_ALL:
			part.focus_entered.connect(func(): name_label.add_theme_color_override("font_color", UIStyle.GOLD_BRIGHT))
			part.focus_exited.connect(func(): name_label.add_theme_color_override("font_color", UIStyle.TEXT_DIM))
	return name_label


func _add_volume_row(text: String, value: float, changed: Callable) -> HSlider:
	var cells := HBoxContainer.new()
	cells.custom_minimum_size.y = 58 if _big else 34
	cells.add_theme_constant_override("separation", 16)
	var slider := HSlider.new()
	slider.min_value = 0
	slider.max_value = 100
	slider.value = value
	slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	slider.size_flags_vertical = Control.SIZE_FILL
	slider.mouse_default_cursor_shape = CURSOR_POINTING_HAND
	var track := StyleBoxFlat.new()
	track.bg_color = Color(UIStyle.TEXT_DIM, 0.3)
	track.content_margin_top = 2 if _big else 1
	track.content_margin_bottom = 2 if _big else 1
	var filled := track.duplicate() as StyleBoxFlat
	filled.bg_color = UIStyle.GOLD
	slider.add_theme_stylebox_override("slider", track)
	slider.add_theme_stylebox_override("grabber_area", filled)
	slider.add_theme_stylebox_override("grabber_area_highlight", filled)
	slider.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	slider.add_theme_icon_override("grabber", _knob(UIStyle.GOLD))
	slider.add_theme_icon_override("grabber_highlight", _knob(UIStyle.GOLD_BRIGHT))
	cells.add_child(slider)
	var number := UIStyle.label(str(int(value)), 23 if _big else 15, UIStyle.TEXT)
	number.custom_minimum_size.x = 52 if _big else 32
	number.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	number.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	cells.add_child(number)
	slider.value_changed.connect(func(v: float): number.text = str(int(v)))
	slider.value_changed.connect(changed)
	_add_row(text, cells)
	return slider


func _knob(tint: Color) -> GradientTexture2D:
	var side := 28 if _big else 14
	var texture := UIStyle.gradient(tint, Vector2(1, 0.5), [0.0, 0.86, 1.0], [1.0, 1.0, 0.0])
	texture.fill = GradientTexture2D.FILL_RADIAL
	texture.fill_from = Vector2(0.5, 0.5)
	texture.width = side
	texture.height = side
	return texture


func _make_check(text_size: int) -> CheckBox:
	var check := CheckBox.new()
	check.add_theme_font_size_override("font_size", text_size)
	for state in ["normal", "hover", "pressed", "hover_pressed", "focus"]:
		check.add_theme_stylebox_override(state, StyleBoxEmpty.new())
	check.add_theme_constant_override("h_separation", 16 if _big else 10)
	check.add_theme_icon_override("unchecked", _check_box(false))
	check.add_theme_icon_override("checked", _check_box(true))
	check.add_theme_color_override("font_pressed_color", UIStyle.GOLD_BRIGHT)
	check.add_theme_color_override("font_focus_color", UIStyle.GOLD_BRIGHT)
	return check


## The stock empty box is too dark for this window.
func _check_box(on: bool) -> ImageTexture:
	var side := 26 if _big else 16
	var edge := 2 if _big else 1
	var image := Image.create(side, side, false, Image.FORMAT_RGBA8)
	image.fill(UIStyle.GOLD)
	image.fill_rect(Rect2i(edge, edge, side - edge * 2, side - edge * 2), UIStyle.SHADE)
	if on:
		image.fill_rect(Rect2i(edge * 4, edge * 4, side - edge * 8, side - edge * 8), UIStyle.GOLD_BRIGHT)
	return ImageTexture.create_from_image(image)


func _mark_window_mode(idx: int) -> void:
	for i in _window_buttons.size():
		UIStyle.mark_chosen(_window_buttons[i], i == idx)


## The window is centred by its container. Short windows (844×390) leave the help out.
func _fit_panel_center() -> void:
	if _help != null:
		_help_title.get_parent().get_parent().visible = get_window().size.y >= 500
		_help.visible = get_window().size.y >= 500
	_apply_debug_visible()


func _apply_debug_visible() -> void:
	if _debug_row != null:
		_debug_row.visible = _debug_open
		_tutorial_row.visible = _debug_open


func _wire_debug_hold(title: Label) -> void:
	## Only the text itself is the hold target, not the whole row.
	title.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	title.mouse_filter = Control.MOUSE_FILTER_STOP
	title.gui_input.connect(_on_title_input.bind(title))
	_debug_hold = Timer.new()
	_debug_hold.one_shot = true
	_debug_hold.wait_time = DEBUG_HOLD_SEC
	_debug_hold.timeout.connect(_on_debug_hold_done)
	add_child(_debug_hold)


func _on_title_input(event: InputEvent, title: Label) -> void:
	## A touch may arrive both as a touch and as an emulated mouse press; do not restart the hold.
	var press: bool = event is InputEventScreenTouch \
			or (event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT)
	if press:
		if not event.pressed:
			_debug_hold.stop()
		elif not _debug_open and _debug_hold.is_stopped():
			_debug_hold.start()
	elif event is InputEventMouseMotion or event is InputEventScreenDrag:
		if not Rect2(Vector2.ZERO, title.size).grow(12.0).has_point(event.position):
			_debug_hold.stop()


func _on_debug_hold_done() -> void:
	if _debug_open or _pw_dialog != null:
		return
	var root := get_tree().root
	if bool(root.get_meta(DEBUG_UNLOCKED_META, false)):
		_reveal_debug()
	elif int(root.get_meta(DEBUG_FAILS_META, 0)) >= DEBUG_PW_TRIES:
		_show_toast(tr("SETTINGS_DEBUG_PW_LOCKED"), UIStyle.DANGER)
	else:
		_open_pw_dialog()


## The web build has no phone keyboard, so the window brings its own number pad.
## Text and pad sit side by side to fit 844×390, drawn larger there so the keys suit a finger.
func _open_pw_dialog() -> void:
	var k := 1.7 if get_window().size.y < 500 else 1.0
	_pw_dialog = ColorRect.new()
	_pw_dialog.name = "DebugPwDialog"
	_pw_dialog.color = Color(0, 0, 0, 0.6)
	add_child(_pw_dialog)
	_pw_dialog.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	var center := CenterContainer.new()
	_pw_dialog.add_child(center)
	center.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	var panel := PanelContainer.new()
	var style := UIStyle.window_style()
	style.set_content_margin_all(20)
	panel.add_theme_stylebox_override("panel", style)
	panel.name = "DebugPwPanel"
	center.add_child(panel)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 20)
	panel.add_child(row)

	var left := VBoxContainer.new()
	left.custom_minimum_size.x = 210 * k
	left.alignment = BoxContainer.ALIGNMENT_CENTER
	left.add_theme_constant_override("separation", 14)
	row.add_child(left)
	var title := UIStyle.label(tr("SETTINGS_DEBUG_PW_TITLE"), int(20 * k), UIStyle.GOLD_BRIGHT)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	left.add_child(title)
	_pw_edit = LineEdit.new()
	_pw_edit.name = "DebugPwEdit"
	_pw_edit.secret = true
	_pw_edit.max_length = DEBUG_PW_LEN
	_pw_edit.alignment = HORIZONTAL_ALIGNMENT_CENTER
	_pw_edit.virtual_keyboard_enabled = false
	_pw_edit.context_menu_enabled = false
	_pw_edit.custom_minimum_size.y = 48 * k
	_pw_edit.add_theme_font_size_override("font_size", int(26 * k))
	_pw_edit.text_changed.connect(_on_pw_changed)
	_pw_edit.text_submitted.connect(func(_text: String): _submit_pw())
	_pw_edit.gui_input.connect(_on_pw_gui_input)
	left.add_child(_pw_edit)
	var buttons := HBoxContainer.new()
	buttons.add_theme_constant_override("separation", 10)
	left.add_child(buttons)
	_pw_ok = _pw_button(tr("COMMON_OK"), "DebugPwOk", _submit_pw, k)
	_pw_ok.disabled = true
	buttons.add_child(_pw_ok)
	buttons.add_child(_pw_button(tr("COMMON_CANCEL"), "DebugPwCancel", _close_pw_dialog, k))

	var pad := GridContainer.new()
	pad.columns = 3
	pad.add_theme_constant_override("h_separation", 8)
	pad.add_theme_constant_override("v_separation", 8)
	row.add_child(pad)
	for key in ["1", "2", "3", "4", "5", "6", "7", "8", "9", "", "0", "←"]:
		if key == "":
			pad.add_child(Control.new())
			continue
		var b := _pw_button(key, "DebugPwKey" + ("Back" if key == "←" else key), _on_pw_key.bind(key), k)
		b.custom_minimum_size = Vector2(64, 48) * k
		pad.add_child(b)
	_pw_edit.grab_focus()


func _pw_button(text: String, node_name: String, action: Callable, k: float) -> Button:
	var b := Button.new()
	b.name = node_name
	b.text = text
	b.focus_mode = Control.FOCUS_NONE ## Typing on a real keyboard keeps working.
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b.custom_minimum_size.y = 48 * k
	UIStyle.apply_button(b)
	b.add_theme_font_size_override("font_size", int(16 * k))
	b.pressed.connect(action)
	return b


## The focused input swallows Esc before _unhandled_input sees it.
func _on_pw_gui_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		_pw_edit.accept_event()
		_close_pw_dialog()


func _on_pw_key(key: String) -> void:
	var text := _pw_edit.text
	_pw_edit.text = text.left(-1) if key == "←" else (text + key).left(DEBUG_PW_LEN)
	_on_pw_changed(_pw_edit.text)


func _on_pw_changed(text: String) -> void:
	var digits := ""
	for c in text:
		if c >= "0" and c <= "9":
			digits += c
	if digits != text:
		_pw_edit.text = digits
	_pw_edit.caret_column = digits.length()
	_pw_ok.disabled = digits.length() != DEBUG_PW_LEN


func _submit_pw() -> void:
	if _pw_edit.text.length() != DEBUG_PW_LEN:
		return
	var root := get_tree().root
	if _pw_edit.text.sha256_text() == debug_pw_hash:
		root.set_meta(DEBUG_UNLOCKED_META, true)
		_close_pw_dialog()
		_reveal_debug()
		return
	var fails := int(root.get_meta(DEBUG_FAILS_META, 0)) + 1
	root.set_meta(DEBUG_FAILS_META, fails)
	if fails >= DEBUG_PW_TRIES:
		_close_pw_dialog()
	else:
		_pw_edit.text = ""
		_on_pw_changed("")
	_show_toast(tr("SETTINGS_DEBUG_PW_WRONG"), UIStyle.DANGER)


func _close_pw_dialog() -> void:
	if _pw_dialog != null:
		_pw_dialog.queue_free()
	_pw_dialog = null


func _reveal_debug() -> void:
	if _debug_open:
		return
	_debug_open = true
	_sync_debug_check()
	_fit_panel_center()
	_show_toast(tr("SETTINGS_DEBUG_MENU_OPEN"))


func _show_toast(text: String, color: Color = UIStyle.OK) -> void:
	var old := get_node_or_null("SettingsToast")
	if old != null:
		old.free()
	var toast := UIStyle.make_panel()
	toast.name = "SettingsToast"
	toast.mouse_filter = Control.MOUSE_FILTER_IGNORE
	toast.add_child(UIStyle.label(text, 18, color))
	add_child(toast)
	toast.set_anchors_and_offsets_preset(PRESET_CENTER_TOP, PRESET_MODE_MINSIZE, 6)
	var tw := toast.create_tween()
	tw.tween_interval(1.8)
	tw.tween_property(toast, "modulate:a", 0.0, 0.4)
	tw.tween_callback(toast.queue_free)


func _on_window_mode(idx: int) -> void:
	save_window_mode(idx == 1)
	_mark_window_mode(idx)
	if idx == 1:
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN)
		_info.text = tr("SETTINGS_SWITCHED_TO_FULL_SCREEN")
	else:
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
		DisplayServer.window_set_size(Vector2i(1280, 720))
		_info.text = tr("SETTINGS_SWITCHED_TO_WINDOWED_MODE")


func _on_bgm_volume(v: float) -> void:
	if AudioManager:
		AudioManager.set_bgm_volume(v / 100.0)
	_info.text = tr("SETTINGS_MUSIC_VOLUME_2") % int(v)


func _on_sfx_volume(v: float) -> void:
	if AudioManager:
		AudioManager.set_sfx_volume(v / 100.0)
		AudioManager.play_ui_click()
	_info.text = tr("SETTINGS_SOUND_VOLUME_2") % int(v)


func _sync_debug_check() -> void:
	if _debug_check == null:
		return
	var on := GameState != null and GameState.is_debug_mode()
	_debug_check.set_pressed_no_signal(on)
	_debug_check.text = tr("SETTINGS_DEBUG_MODE_ON") if on else tr("SETTINGS_DEBUG_MODE_OFF")


func _sync_tutorial_check() -> void:
	var on := TutorialGuide.is_enabled()
	_tutorial_check.set_pressed_no_signal(on)
	_tutorial_check.text = tr("SETTINGS_TUTORIAL_ON") if on else tr("SETTINGS_TUTORIAL_OFF")


func _on_tutorial_toggled(on: bool) -> void:
	TutorialGuide.set_enabled(on)
	_sync_tutorial_check()
	_info.text = tr("SETTINGS_TUTORIAL_STARTS_IN_TOWN") if on else tr("SETTINGS_TUTORIAL_IS_OFF")
	if AudioManager:
		AudioManager.play_ui_click()


func _on_debug_toggled(on: bool) -> void:
	if GameState:
		GameState.set_debug_mode(on)
	_sync_debug_check()
	if on:
		_info.text = tr("SETTINGS_DEBUG_MODE_ALL_PLACES_OPEN_TOWNS")
	else:
		_info.text = tr("SETTINGS_DEBUG_MODE_IS_OFF_GOLD_AND")
	if AudioManager:
		AudioManager.play_ui_click()


func _on_back() -> void:
	if _is_window():
		var host := get_parent()
		if host != null and host.has_method("close_settings_overlay"):
			host.close_settings_overlay()
			return
		hide()
		queue_free()
		if is_instance_valid(_focus_before) and _focus_before.is_visible_in_tree():
			_focus_before.grab_focus.call_deferred()
		## Debug mode opens places and fills the purse, so the screen behind is loaded again.
		if _from_title or GameState == null or GameState.is_debug_mode() == _debug_before:
			get_tree().root.set_meta("settings_return", "")
			return
	var ret := str(get_tree().root.get_meta("settings_return", ""))
	get_tree().root.set_meta("settings_return", "")
	if _from_title:
		SceneRouter.go_title()
	elif ret == "guild":
		SceneRouter.go_facility("guild")
	elif ret == "facility":
		SceneRouter.go_facility(str(get_tree().root.get_meta("facility_id", "guild")))
	elif ret == "castle":
		SceneRouter.go_hub()
	elif ret == "world_map":
		## go_world_map() resets the view to the world the player stands in.
		var root := get_tree().root
		var view := str(root.get_meta("world_map_view_id", "human"))
		SceneRouter.go_world_map()
		root.set_meta("world_map_view_id", view)
	elif ret == "siege":
		var castle := str(get_tree().root.get_meta("siege_castle_id", ""))
		var village := str(get_tree().root.get_meta("siege_village_id", ""))
		SceneRouter.go_siege(castle, village)
	else:
		SceneRouter.go_town()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		if _pw_dialog != null:
			_close_pw_dialog()
		else:
			_on_back()
