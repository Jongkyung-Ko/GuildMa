extends Control

## Occupied castle map. Central statue opens the guild menu.
## Hospital / blacksmith / shop / warehouse reuse village facilities. No inn.
## Accounting office lists tax from the three villages under this castle.

const I18n = preload("res://scripts/core/i18n.gd")
const MAP_HUMAN := "res://assets/backgrounds/siege/siege_battlefield_map.png"
const MAP_ELF := "res://assets/backgrounds/siege/siege_battlefield_map_elf.png"
const MAP_ORC := "res://assets/backgrounds/siege/siege_battlefield_map_orc.png"
const MAP_SIZE := Vector2(1671, 941)
const SaveSlotPanelScript = preload("res://scripts/ui/save_slot_panel.gd")

## Pixel hotspots on the 1671×941 castle plate.
const HOTSPOTS := [
	{"id": "guild", "label": "CASTLE_GUILD_STATUE", "pos": Vector2(770, 330), "hit": Vector2(140, 150)},
	{"id": "infirmary", "label": "COMMON_HOSPITAL", "pos": Vector2(500, 210), "hit": Vector2(170, 145)},
	{"id": "blacksmith", "label": "COMMON_BLACKSMITH", "pos": Vector2(505, 300), "hit": Vector2(155, 135)},
	{"id": "shop", "label": "COMMON_SHOP", "pos": Vector2(1095, 255), "hit": Vector2(145, 125)},
	{"id": "warehouse", "label": "COMMON_WAREHOUSE", "pos": Vector2(1092, 158), "hit": Vector2(158, 96)},
	{"id": "accounting", "label": "COMMON_TAX_OFFICE", "pos": Vector2(505, 475), "hit": Vector2(155, 135)},
	{"id": "workshop", "label": "COMMON_MANA_STONE_WORKSHOP", "pos": Vector2(1088, 430), "hit": Vector2(150, 130)},
	{"id": "mine", "label": "CASTLE_MINE_ENTRANCE", "pos": Vector2(1368, 742), "hit": Vector2(170, 130)},
	{"id": "gate", "label": "CASTLE_CASTLE_GATE", "pos": Vector2(770, 680), "hit": Vector2(150, 110)},
]

var castle_id: String = ""
var _map_host: Control
var _bg: TextureRect
var _hud_title: Label
var _hud_gold: Label
var _hud_time: Label
var _toast: Label


func _ready() -> void:
	castle_id = str(get_tree().root.get_meta("castle_town_id", get_tree().root.get_meta("castle_id", "eldria")))
	if castle_id == "":
		castle_id = "eldria"
	if GameState != null and not GameState.player_owns_castle(castle_id):
		SceneRouter.go_world_map()
		return
	_build()
	if GameState:
		GameState.state_changed.connect(_refresh_hud)
		GameState.message_emitted.connect(_on_message)
	resized.connect(_layout_map)
	call_deferred("_layout_map")
	_refresh_hud()


func _notification(what: int) -> void:
	if what == NOTIFICATION_TRANSLATION_CHANGED and _hud_title != null:
		_refresh_hud.call_deferred()


func _map_path() -> String:
	var world_id := "human"
	if GameState:
		world_id = str(GameState.get_castle_marker(castle_id).get("world_id", "human"))
		if world_id == "":
			world_id = GameState.world_id_for_village(str(get_tree().root.get_meta("village_town_id", "elderwood")))
	match world_id:
		"elf":
			return MAP_ELF
		"orc":
			return MAP_ORC
		_:
			return MAP_HUMAN


func _build() -> void:
	var under := ColorRect.new()
	under.color = Color(0.05, 0.07, 0.08)
	under.set_anchors_preset(PRESET_FULL_RECT)
	under.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(under)

	var clip := Control.new()
	clip.name = "CastleMapClip"
	clip.set_anchors_preset(PRESET_FULL_RECT)
	clip.clip_contents = true
	clip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(clip)

	_map_host = Control.new()
	_map_host.name = "CastleMap"
	_map_host.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_map_host.size = MAP_SIZE
	clip.add_child(_map_host)

	_bg = TextureRect.new()
	_bg.name = "CastleMapBg"
	_bg.size = MAP_SIZE
	_bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_bg.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_bg.stretch_mode = TextureRect.STRETCH_SCALE
	_bg.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	var path := _map_path()
	if ResourceLoader.exists(path) or FileAccess.file_exists(path):
		_bg.texture = load(path) as Texture2D
	_map_host.add_child(_bg)

	for spot in HOTSPOTS:
		_add_hotspot(spot)

	_build_hud()


func _add_hotspot(spot: Dictionary) -> void:
	var hit: Vector2 = spot.get("hit", Vector2(120, 120))
	var root := Control.new()
	root.name = "Hotspot_%s" % str(spot.get("id", ""))
	root.position = spot.get("pos", Vector2.ZERO)
	root.custom_minimum_size = hit
	root.size = hit
	root.mouse_filter = Control.MOUSE_FILTER_STOP
	_map_host.add_child(root)

	var plate := ColorRect.new()
	plate.color = Color(0.05, 0.07, 0.12, 0.0)
	plate.size = hit
	plate.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(plate)

	var tag := PanelContainer.new()
	tag.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var tag_style := StyleBoxFlat.new()
	tag_style.bg_color = Color(0.06, 0.07, 0.12, 0.88)
	tag_style.border_color = UIStyle.GOLD
	tag_style.set_border_width_all(1)
	tag_style.set_corner_radius_all(4)
	tag_style.content_margin_left = 6
	tag_style.content_margin_right = 6
	tag_style.content_margin_top = 2
	tag_style.content_margin_bottom = 2
	tag.add_theme_stylebox_override("panel", tag_style)
	var label := UIStyle.label(str(spot.get("label", "")), 18, UIStyle.GOLD_BRIGHT)
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tag.add_child(label)
	tag.position = Vector2(4, 4)
	root.add_child(tag)

	var btn := Button.new()
	btn.flat = true
	btn.size = hit
	btn.modulate = Color(1, 1, 1, 0)
	btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	## Labels already name each hotspot. A tooltip popup is drawn in map space
	## and can land as a second faded label under the statue.
	btn.tooltip_text = ""
	root.add_child(btn)

	var sid := str(spot.get("id", ""))
	btn.mouse_entered.connect(func():
		plate.color = Color(0.95, 0.82, 0.35, 0.22)
	)
	btn.mouse_exited.connect(func():
		plate.color = Color(0.05, 0.07, 0.12, 0.0)
	)
	btn.pressed.connect(func():
		_on_hotspot(sid)
	)


func _on_hotspot(spot_id: String) -> void:
	if AudioManager:
		AudioManager.play_ui_click()
	match spot_id:
		"gate":
			SceneRouter.go_world_map()
		"guild", "infirmary", "blacksmith", "shop", "warehouse", "accounting", "workshop", "mine":
			SceneRouter.go_facility(spot_id)
		_:
			pass


func _build_hud() -> void:
	var top := UIStyle.make_panel()
	top.set_anchors_preset(PRESET_TOP_WIDE)
	top.offset_left = 12
	top.offset_right = -12
	top.offset_top = 8
	top.offset_bottom = 64
	add_child(top)

	var hud_margin := MarginContainer.new()
	hud_margin.set_anchors_preset(PRESET_FULL_RECT)
	hud_margin.add_theme_constant_override("margin_left", 12)
	hud_margin.add_theme_constant_override("margin_right", 12)
	hud_margin.add_theme_constant_override("margin_top", 6)
	hud_margin.add_theme_constant_override("margin_bottom", 6)
	top.add_child(hud_margin)

	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 16)
	hud_margin.add_child(row)

	_hud_title = UIStyle.label("", 18, UIStyle.GOLD_BRIGHT)
	row.add_child(_hud_title)
	_hud_gold = UIStyle.label("", 16, UIStyle.GOLD_BRIGHT)
	row.add_child(_hud_gold)
	_hud_time = UIStyle.label("", 16, UIStyle.TEXT)
	row.add_child(_hud_time)

	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(spacer)

	var map_btn := Button.new()
	map_btn.text = "COMMON_WORLD_MAP"
	UIStyle.apply_button(map_btn)
	map_btn.pressed.connect(func(): SceneRouter.go_world_map())
	row.add_child(map_btn)

	var save_btn := Button.new()
	save_btn.text = "COMMON_SAVE"
	UIStyle.apply_button(save_btn)
	save_btn.pressed.connect(func(): SaveSlotPanelScript.open(self, "save"))
	row.add_child(save_btn)

	var toast_bar := UIStyle.make_panel()
	toast_bar.set_anchors_preset(PRESET_BOTTOM_WIDE)
	toast_bar.offset_left = 12
	toast_bar.offset_right = -12
	toast_bar.offset_top = -40
	toast_bar.offset_bottom = -8
	add_child(toast_bar)
	_toast = UIStyle.label("CASTLE_THE_CENTRAL_STATUE_OPENS_THE_GUILD", 14, UIStyle.TEXT)
	_toast.set_anchors_preset(PRESET_FULL_RECT)
	_toast.offset_left = 12
	_toast.offset_right = -12
	_toast.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_toast.clip_text = true
	toast_bar.add_child(_toast)


func _layout_map() -> void:
	if _map_host == null:
		return
	## Cover the viewport so the castle plate fills the screen without side bars.
	var scale := maxf(size.x / MAP_SIZE.x, size.y / MAP_SIZE.y)
	scale = maxf(scale, 0.01)
	_map_host.scale = Vector2(scale, scale)
	var drawn := MAP_SIZE * scale
	_map_host.position = Vector2((size.x - drawn.x) * 0.5, (size.y - drawn.y) * 0.5)


func _refresh_hud() -> void:
	var cname := castle_id
	if GameState:
		cname = str(GameState.get_castle_marker(castle_id).get("name_ko", castle_id))
		_hud_title.text = tr("CASTLE_GUILD") % I18n.a([cname, GameState.guild_name])
		_hud_gold.text = tr("CASTLE_GOLD_G_MANA_STONES") % [GameState.gold, GameState.mana_stones]
		_hud_time.text = GameState.time_text()
	else:
		_hud_title.text = cname


func _on_message(text: String, _is_error: bool) -> void:
	if _toast:
		_toast.text = text


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		SceneRouter.go_world_map()
		get_viewport().set_input_as_handled()
