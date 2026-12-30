extends Control

const I18n = preload("res://scripts/core/i18n.gd")

const SaveSlotPanelScript = preload("res://scripts/ui/save_slot_panel.gd")
const GAME_INTRO_URL := "https://jongkyung-ko.github.io/GuildMa/home/"

var _toast: Label
var _lang := ""


func _ready() -> void:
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
	bg.texture = load("res://assets/backgrounds/title_bg.png")
	bg.stretch_mode = TextureRect.STRETCH_SCALE
	bg.set_anchors_preset(PRESET_FULL_RECT)
	bg.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	add_child(bg)

	var dim := ColorRect.new()
	dim.color = Color(0, 0, 0, 0.35)
	dim.set_anchors_preset(PRESET_FULL_RECT)
	add_child(dim)

	var center := VBoxContainer.new()
	# Keep menu on-screen at 1280x720 and when the window is maximized.
	center.anchor_left = 0.5
	center.anchor_right = 0.5
	center.anchor_top = 0.5
	center.anchor_bottom = 0.5
	center.offset_left = -200
	center.offset_right = 200
	center.offset_top = -280
	center.offset_bottom = 280
	center.add_theme_constant_override("separation", 14)
	add_child(center)

	var brand := UIStyle.label("GuildMaster", 56, UIStyle.GOLD_BRIGHT)
	brand.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	center.add_child(brand)

	var sub := UIStyle.label(tr("TITLE_GUILD_MASTER_TOWN_HUB"), 20, UIStyle.TEXT_DIM)
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	center.add_child(sub)

	center.add_child(Control.new()) # spacer

	var panel := UIStyle.make_panel()
	center.add_child(panel)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 10)
	panel.add_child(box)

	box.add_child(_menu_btn(tr("TITLE_NEW_GAME"), _on_new_game))
	var cont := _menu_btn(tr("COMMON_CONTINUE"), _on_continue)
	cont.disabled = not GameState.has_save
	box.add_child(cont)
	box.add_child(_menu_btn(tr("TITLE_ABOUT_THE_GAME"), _on_game_intro))
	box.add_child(_menu_btn(tr("COMMON_SETTINGS"), func(): SceneRouter.go_settings(true)))
	box.add_child(_menu_btn(tr("TITLE_CREDITS"), func(): SceneRouter.go_credits()))
	box.add_child(_menu_btn(tr("TITLE_QUIT"), func(): get_tree().quit()))
	box.add_child(UIStyle.language_row(16))

	_toast = UIStyle.label("", 14, UIStyle.TEXT)
	_toast.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_toast.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	center.add_child(_toast)
	if GameState.save_was_reset:
		_toast.text = tr("TITLE_TOWN_GUILD_WARS_WERE_ADDED_SO")


func _menu_btn(text: String, cb: Callable) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = Vector2(0, 44)
	UIStyle.apply_button(b)
	b.pressed.connect(cb)
	return b


func _on_new_game() -> void:
	# Ensure BGM unlock even if the first click was only handled as a GUI press.
	if AudioManager:
		AudioManager.unlock_audio()
	## A new game takes the first empty slot. When all are used the player picks one to replace.
	var slot := GameState.first_empty_slot()
	if slot == 0:
		SaveSlotPanelScript.open(self, "new").slot_chosen.connect(_start_new_game)
	else:
		_start_new_game(slot)


func _start_new_game(slot: int) -> void:
	GameState.new_game(slot)
	SceneRouter.go_town()


func _on_continue() -> void:
	if AudioManager:
		AudioManager.unlock_audio()
	SaveSlotPanelScript.open(self, "load").slot_chosen.connect(_load_slot)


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
