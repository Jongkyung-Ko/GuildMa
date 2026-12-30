extends Control

const I18n = preload("res://scripts/core/i18n.gd")

var _from_title: bool = true
var _window_option: OptionButton
var _bgm_volume: HSlider
var _sfx_volume: HSlider
var _debug_check: CheckBox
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

const PANEL_W := 600.0
const PANEL_H := 560.0
const PANEL_MARGIN := 16.0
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
	_build()
	if not resized.is_connected(_fit_panel_center):
		resized.connect(_fit_panel_center)
	var win := get_window()
	if win and not win.size_changed.is_connected(_fit_panel_center):
		win.size_changed.connect(_fit_panel_center)
	call_deferred("_fit_panel_center")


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
	_fit_panel_center.call_deferred()


func _build() -> void:
	_lang = I18n.current()
	var bg := ColorRect.new()
	bg.color = Color(0.08, 0.09, 0.14)
	bg.set_anchors_preset(PRESET_FULL_RECT)
	add_child(bg)

	_panel = UIStyle.make_panel()
	_panel.name = "SettingsPanel"
	## Center anchors + half-size offsets (no fixed position like Vector2(340, 80)).
	_panel.set_anchors_preset(PRESET_CENTER)
	_panel.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_panel.grow_vertical = Control.GROW_DIRECTION_BOTH
	_panel.custom_minimum_size = Vector2(PANEL_W, PANEL_H)
	_apply_center_offsets(PANEL_W, PANEL_H)
	add_child(_panel)

	_box = VBoxContainer.new()
	_box.add_theme_constant_override("separation", 12)
	_panel.add_child(_box)

	var title := UIStyle.label(tr("COMMON_SETTINGS"), 28, UIStyle.GOLD_BRIGHT)
	title.name = "SettingsTitle"
	_box.add_child(title)

	var lang_row := UIStyle.language_row(15)
	var lang_label := UIStyle.label(tr("SETTINGS_LANGUAGE"), 16, UIStyle.TEXT_DIM)
	lang_label.custom_minimum_size.x = 96
	lang_row.add_child(lang_label)
	lang_row.move_child(lang_label, 0)
	_box.add_child(lang_row)

	_box.add_child(UIStyle.label(tr("SETTINGS_DISPLAY_MODE"), 16, UIStyle.TEXT_DIM))
	_window_option = OptionButton.new()
	_window_option.add_item(tr("SETTINGS_WINDOWED"), 0)
	_window_option.add_item(tr("SETTINGS_FULL_SCREEN"), 1)
	_window_option.selected = 1 if DisplayServer.window_get_mode() == DisplayServer.WINDOW_MODE_FULLSCREEN else 0
	_window_option.item_selected.connect(_on_window_mode)
	_box.add_child(_window_option)

	var bgm_v := 72.0
	var sfx_v := 85.0
	if AudioManager:
		bgm_v = AudioManager.bgm_linear * 100.0
		sfx_v = AudioManager.sfx_linear * 100.0

	_box.add_child(UIStyle.label(tr("SETTINGS_MUSIC_VOLUME"), 16, UIStyle.TEXT_DIM))
	_bgm_volume = HSlider.new()
	_bgm_volume.min_value = 0
	_bgm_volume.max_value = 100
	_bgm_volume.value = bgm_v
	_bgm_volume.value_changed.connect(_on_bgm_volume)
	_box.add_child(_bgm_volume)

	_box.add_child(UIStyle.label(tr("SETTINGS_SOUND_VOLUME"), 16, UIStyle.TEXT_DIM))
	_sfx_volume = HSlider.new()
	_sfx_volume.min_value = 0
	_sfx_volume.max_value = 100
	_sfx_volume.value = sfx_v
	_sfx_volume.value_changed.connect(_on_sfx_volume)
	_box.add_child(_sfx_volume)

	_debug_title = UIStyle.label(tr("SETTINGS_DEBUG"), 16, UIStyle.TEXT_DIM)
	_box.add_child(_debug_title)
	_debug_check = CheckBox.new()
	_debug_check.toggled.connect(_on_debug_toggled)
	_box.add_child(_debug_check)
	_sync_debug_check()
	_debug_hint = UIStyle.label(tr("SETTINGS_ON_ENTER_ANYWHERE_ALLIES_REVIVE_AT"), 13, UIStyle.TEXT_DIM)
	_debug_hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_box.add_child(_debug_hint)
	var release := treat_as_release or not OS.is_debug_build()
	_debug_open = not release or (GameState != null and GameState.is_debug_mode())
	_apply_debug_visible()
	if release:
		_wire_debug_hold(title)

	_help_title = UIStyle.label(tr("SETTINGS_CONTROLS"), 16, UIStyle.TEXT_DIM)
	_box.add_child(_help_title)
	_help = UIStyle.label(tr("SETTINGS_MOUSE_CLICK_BUILDINGS_AND_BUTTONS_HOVER") + (tr("SETTINGS_WEB_MUSIC_STARTS_AFTER_YOUR_FIRST") if OS.has_feature("web") else ""), 15, UIStyle.TEXT)
	_help.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_box.add_child(_help)

	_info = UIStyle.label(tr("SETTINGS_VOLUME_CHANGES_APPLY_RIGHT_AWAY"), 14, UIStyle.OK)
	_info.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_box.add_child(_info)

	var back := Button.new()
	back.text = tr("SETTINGS_BACK")
	UIStyle.apply_button(back)
	back.pressed.connect(_on_back)
	_box.add_child(back)


func _apply_center_offsets(w: float, h: float) -> void:
	if _panel == null:
		return
	_panel.offset_left = -w * 0.5
	_panel.offset_top = -h * 0.5
	_panel.offset_right = w * 0.5
	_panel.offset_bottom = h * 0.5
	## Lock drawn size to the centered offsets (PanelContainer otherwise grows with content).
	_panel.size = Vector2(w, h)


func _fit_panel_center() -> void:
	## Keep 600×560 on 1280×720; shrink on short windows so the panel stays on-screen and centered.
	if _panel == null or not is_instance_valid(_panel):
		return
	var avail := size
	var win := get_window()
	if avail.x < 8.0 or avail.y < 8.0:
		if win != null:
			avail = Vector2(win.size)
	var w := minf(PANEL_W, maxf(280.0, avail.x - PANEL_MARGIN * 2.0))
	var h := minf(PANEL_H, maxf(240.0, avail.y - PANEL_MARGIN * 2.0))
	_panel.custom_minimum_size = Vector2(w, h)
	_panel.clip_contents = true
	_panel.set_anchors_preset(PRESET_CENTER)
	_panel.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_panel.grow_vertical = Control.GROW_DIRECTION_BOTH
	_apply_center_offsets(w, h)
	## Short landscape (844×390): hide the long help block so debug + back stay visible.
	var win_h := avail.y
	if win != null and win.size.y > 0:
		win_h = float(win.size.y)
	var compact := win_h < 500.0
	if compact:
		h = minf(h, 292.0)
		_panel.custom_minimum_size = Vector2(w, h)
		_apply_center_offsets(w, h)
	if _help_title:
		_help_title.visible = not compact
	if _help:
		_help.visible = not compact
	if _box:
		_box.add_theme_constant_override("separation", 8 if compact else 12)
	_apply_debug_visible()


func _apply_debug_visible() -> void:
	for c in [_debug_title, _debug_check, _debug_hint]:
		if c:
			c.visible = _debug_open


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
	var panel := UIStyle.make_panel()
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
	if idx == 1:
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN)
		_info.text = tr("SETTINGS_SWITCHED_TO_FULL_SCREEN")
	else:
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
		DisplayServer.window_set_size(Vector2i(1280, 720))
		_info.text = tr("SETTINGS_SWITCHED_TO_WINDOWED_MODE")
	call_deferred("_fit_panel_center")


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
	## Overlay opened on top of an active screen (e.g. mid-siege) — just close it.
	if bool(get_meta("settings_as_overlay", false)):
		var host := get_parent()
		if host != null and host.has_method("close_settings_overlay"):
			host.close_settings_overlay()
		else:
			queue_free()
		return
	var ret := str(get_tree().root.get_meta("settings_return", ""))
	get_tree().root.set_meta("settings_return", "")
	if _from_title:
		SceneRouter.go_title()
	elif ret == "guild":
		SceneRouter.go_facility("guild")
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
		if _pw_dialog != null:
			_close_pw_dialog()
		else:
			_on_back()
