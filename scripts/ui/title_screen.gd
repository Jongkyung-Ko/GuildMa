extends Control

const I18n = preload("res://scripts/core/i18n.gd")

const SaveSlotPanelScript = preload("res://scripts/ui/save_slot_panel.gd")
const TutorialGuide = preload("res://scripts/ui/tutorial_guide.gd")
const GAME_INTRO_URL := "https://jongkyung-ko.github.io/GuildMa/home/"

const TITLE_FONT := "res://assets/fonts/NotoSerifKR-Bold-latin.otf"
const TITLE_AURORA := "res://shaders/title_aurora.gdshader"
const AURORA_SWEEP_SECONDS := 3.5
const MARGIN_LEFT := 72
const SUBTITLE := Color(0.81, 0.77, 0.71)

var _toast: Label
var _intro_played := false
var _first: Button
var _settings_btn: Button
var _lang := ""


func _ready() -> void:
	TutorialGuide.init_choice(GameState.has_save)
	_build()
	GameState.message_emitted.connect(_on_message)


func _notification(what: int) -> void:
	if what == NOTIFICATION_TRANSLATION_CHANGED and _toast != null and _lang != I18n.current():
		_rebuild.call_deferred()


func _rebuild() -> void:
	for c in get_children():
		remove_child(c)
		c.queue_free()
	_build()


func _build() -> void:
	_lang = I18n.current()
	var bg := TextureRect.new()
	bg.texture = load("res://assets/backgrounds/title_castle.png")
	bg.stretch_mode = TextureRect.STRETCH_SCALE
	bg.set_anchors_preset(PRESET_FULL_RECT)
	bg.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	bg.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	var scenery := ShaderMaterial.new()
	scenery.shader = load("res://shaders/title_background.gdshader")
	scenery.set_shader_parameter("lights", load("res://assets/backgrounds/title_lights.png"))
	scenery.set_shader_parameter("sky", load("res://assets/backgrounds/title_sky.png"))
	bg.material = scenery
	add_child(bg)

	add_child(UIStyle.shade(Vector2(1, 0), [0.0, 0.18, 0.34, 0.48], [0.86, 0.72, 0.28, 0.0]))
	add_child(UIStyle.shade(Vector2(0, 1), [0.84, 1.0], [0.0, 0.55]))

	# Phones shrink the 1280x720 design, so they get larger text and rows.
	var big: bool = UIStyle.is_mobile_like()

	var column := VBoxContainer.new()
	column.name = "Menu"
	column.anchor_top = 0.5
	column.anchor_bottom = 0.5
	column.offset_left = MARGIN_LEFT
	column.offset_right = MARGIN_LEFT + (300 if big else 210)
	column.grow_vertical = GROW_DIRECTION_BOTH
	column.add_theme_constant_override("separation", 0)
	add_child(column)

	column.add_child(UIStyle.language_row(22 if big else 13, 48 if big else 26))
	column.add_child(_gap(4 if big else 10))

	var brand := UIStyle.label("GuildMaster", 56 if big else 46, UIStyle.GOLD_BRIGHT)
	brand.add_theme_font_override("font", load(TITLE_FONT))
	brand.add_theme_color_override("font_shadow_color", Color(0.16, 0.1, 0.03))
	brand.add_theme_constant_override("shadow_offset_x", 0)
	brand.add_theme_constant_override("shadow_offset_y", 2)
	column.add_child(brand)
	_add_aurora(brand)

	var sub := UIStyle.label(tr("TITLE_GUILD_MASTER_TOWN_HUB"), 20 if big else 14, SUBTITLE)
	column.add_child(sub)
	column.add_child(_gap(16 if big else 30))

	_first = _menu_btn(tr("TITLE_NEW_GAME"), _on_new_game, big)
	column.add_child(_first)
	var cont := _menu_btn(tr("COMMON_CONTINUE"), _on_continue, big)
	if not GameState.has_save:
		cont.disabled = true
		cont.focus_mode = FOCUS_NONE
		cont.mouse_default_cursor_shape = CURSOR_ARROW
	column.add_child(cont)
	column.add_child(_menu_btn(tr("TITLE_ABOUT_THE_GAME"), _on_game_intro, big))
	_settings_btn = _menu_btn(tr("COMMON_SETTINGS"), _on_settings, big)
	column.add_child(_settings_btn)
	column.add_child(_menu_btn(tr("TITLE_CREDITS"), func(): SceneRouter.go_credits(), big))
	column.add_child(_gap(12))
	column.add_child(_menu_btn(tr("TITLE_QUIT"), func(): get_tree().quit(), big))

	var studio := UIStyle.label("Maspro Studio", 28 if big else 20, SUBTITLE)
	studio.name = "Studio"
	studio.add_theme_font_override("font", load(TITLE_FONT))
	studio.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.7))
	studio.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	studio.set_anchors_and_offsets_preset(PRESET_BOTTOM_WIDE)
	studio.offset_top = -84 if big else -76
	studio.offset_bottom = -40
	studio.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(studio)

	_toast = UIStyle.label("", 22 if big else 14, UIStyle.TEXT)
	_toast.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_toast.anchor_top = 1.0
	_toast.anchor_bottom = 1.0
	_toast.offset_left = MARGIN_LEFT
	_toast.offset_right = MARGIN_LEFT + 560
	_toast.offset_top = -24
	_toast.offset_bottom = -24
	_toast.grow_vertical = GROW_DIRECTION_BEGIN
	add_child(_toast)
	if GameState.save_was_reset:
		_toast.text = tr("TITLE_TOWN_GUILD_WARS_WERE_ADDED_SO")

	if get_tree().root.has_node("SettingsWindow"): ## Drawn again because the language changed there.
		column.hide()
	else:
		_first.grab_focus()


## The light crosses the logo when the title opens, not again when the language changes.
func _add_aurora(brand: Label) -> void:
	var aurora := ShaderMaterial.new()
	aurora.shader = load(TITLE_AURORA)
	aurora.set_shader_parameter("text_size", brand.get_minimum_size())
	brand.material = aurora
	if _intro_played:
		return
	_intro_played = true
	aurora.set_shader_parameter("sweep", -0.2)
	var tween := brand.create_tween()
	tween.tween_property(aurora, "shader_parameter/sweep", 1.4, AURORA_SWEEP_SECONDS) \
		.set_delay(0.4).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)


func _gap(height: int) -> Control:
	var gap := Control.new()
	gap.custom_minimum_size.y = height
	return gap


func _menu_btn(text: String, cb: Callable, big: bool) -> Button:
	var b := UIStyle.text_button(text, 28 if big else 17, 58 if big else 34)
	UIStyle.add_focus_mark(b)
	b.pressed.connect(cb)
	return b


## The slot window takes the place of the menu until it closes.
func _open_slots(mode: String) -> Control:
	var menu := get_node("Menu") as Control
	var from := get_viewport().gui_get_focus_owner()
	menu.hide()
	var panel := SaveSlotPanelScript.open(self, mode)
	panel.tree_exited.connect(func():
		if is_inside_tree() and is_instance_valid(menu) and menu.is_inside_tree():
			menu.show()
			if is_instance_valid(from) and from.is_inside_tree():
				from.grab_focus())
	return panel


## The settings window would cut the logo in half, so the menu waits until it closes.
func _on_settings() -> void:
	SceneRouter.go_settings(true)
	get_node("Menu").hide()
	get_tree().root.get_node("SettingsWindow").tree_exited.connect(func():
		if is_inside_tree():
			get_node("Menu").show()
			_settings_btn.grab_focus())


func _on_new_game() -> void:
	# Ensure BGM unlock even if the first click was only handled as a GUI press.
	if AudioManager:
		AudioManager.unlock_audio()
	## A new game takes the first empty slot. When all are used the player picks one to replace.
	var slot := GameState.first_empty_slot()
	if slot == 0:
		_open_slots("new").slot_chosen.connect(_start_new_game)
	else:
		_start_new_game(slot)


func _start_new_game(slot: int) -> void:
	GameState.new_game(slot)
	TutorialGuide.restart()
	SceneRouter.go_town()


func _on_continue() -> void:
	if AudioManager:
		AudioManager.unlock_audio()
	_open_slots("load").slot_chosen.connect(_load_slot)


func _on_game_intro() -> void:
	if OS.has_feature("web"):
		JavaScriptBridge.eval("window.open(%s, '_blank')" % JSON.stringify(GAME_INTRO_URL), true)
	else:
		OS.shell_open(GAME_INTRO_URL)


## A failed load says why through message_emitted.
func _load_slot(slot: int) -> void:
	if GameState.load_game(slot):
		SceneRouter.go_town()


func _on_message(text: String, is_error: bool) -> void:
	_toast.text = text
	_toast.add_theme_color_override("font_color", UIStyle.DANGER if is_error else UIStyle.OK)
