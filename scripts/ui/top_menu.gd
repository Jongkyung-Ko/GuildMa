extends RefCounted

## Right end of the top bar on the town, world map, guild hall, castle and facility screens:
## the way out, then save, settings and title in the same order and place.

const SaveSlotPanelScript = preload("res://scripts/ui/save_slot_panel.gd")
const ConfirmDialog = preload("res://scripts/ui/guild_confirm_dialog.gd")

const BAR_SIDE := 12.0
const BAR_TOP := 8.0
const BAR_BOTTOM := 70.0


## Same frame and place on every screen.
static func place_bar(bar: PanelContainer) -> void:
	bar.add_theme_stylebox_override("panel", UIStyle.slim_panel_style())
	bar.set_anchors_preset(Control.PRESET_TOP_WIDE)
	bar.offset_left = BAR_SIDE
	bar.offset_right = -BAR_SIDE
	bar.offset_top = BAR_TOP
	bar.offset_bottom = BAR_BOTTOM


## The way out of the town and castle maps.
static func add_with_map(row: HBoxContainer, screen: Control, settings_return: String) -> void:
	_add(row, "WorldMapButton", "COMMON_WORLD_MAP", SceneRouter.go_world_map)
	_add_common(row, screen, settings_return)


## The way back to the town or castle the player came from.
static func add_with_hub(row: HBoxContainer, screen: Control, settings_return: String) -> void:
	_add(row, "BackToTown", SceneRouter.hub_label(), SceneRouter.go_hub)
	_add_common(row, screen, settings_return)


static func _add_common(row: HBoxContainer, screen: Control, settings_return: String) -> void:
	_add(row, "SaveButton", "COMMON_SAVE", func(): SaveSlotPanelScript.open(screen, "save"))
	_add(row, "SettingsButton", "COMMON_SETTINGS", func(): SceneRouter.go_settings(false, settings_return))
	_add(row, "TitleButton", "TOWN_TITLE", func(): _ask_title(screen))


static func _add(row: HBoxContainer, node_name: String, text: String, action: Callable) -> void:
	var box := row.get_node_or_null("TopMenu") as HBoxContainer
	if box == null:
		box = HBoxContainer.new()
		box.name = "TopMenu"
		box.add_theme_constant_override("separation", 14)
		row.add_child(box)
	var btn := Button.new()
	btn.name = node_name
	btn.text = text
	UIStyle.apply_slim_button(btn)
	btn.pressed.connect(action)
	box.add_child(btn)


static func _ask_title(screen: Control) -> void:
	ConfirmDialog.open(screen, screen.tr("TOWN_TITLE"), screen.tr("TITLE_SAVE_AND_LEAVE") % GameState.current_slot,
		screen.tr("SAVE_YES"), true, _leave_to_title, screen.tr("SAVE_NO"))


static func _leave_to_title() -> void:
	GameState.save_game()
	GameState.is_playing = false
	SceneRouter.go_title()
