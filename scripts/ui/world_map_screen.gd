extends Control

## World map: painted continent + data-driven village/castle/lair markers.
## Each village enters one hunt and one dungeon (data/world/village_boss_links.json).
## Geographic difficulty: Central → North → South (design villages 1–3 / 4–6 / 7–9).
## Levels follow GuildMaster_Member_Monster_Stats_v1.2.md §4 (hunt) and §5.2 (dungeon boss).

const I18n = preload("res://scripts/core/i18n.gd")
const MARKERS_PATH := "res://data/world/world_map_markers.json"
const BG_PATH := "res://assets/backgrounds/world_map_background.jpg"
const LifeShader = preload("res://shaders/world_map_life.gdshader")
## Blue frame lines of this screen, and the look of a chosen or pressed button: fill, border.
const LINE := Color(0.31, 0.45, 0.69)
const CHOSEN := [Color(0.16, 0.3, 0.56), Color(0.56, 0.76, 1.0)]
## Motion maps by world, built in tools/world_map/. "set" holds the other shader values of that world.
const LIFE_PATH := "res://assets/effects/world_map/%s_%s.png"
const LIFE := {
	"human": {"maps": ["flow", "light", "air"], "set": {
		"crater": Vector2(1149, 452), "vents": [Vector4(1149, 452, 1.0, 0.0)],
	}},
	"elf": {"maps": ["flow", "light", "air", "glow", "mote"], "set": {"lake_shine": 0.13}},
	"orc": {"maps": ["flow", "light", "air", "glow", "mote"], "set": {
		"crater": Vector2(1117, 448), "ash": 1.0, "flake_color": Color(0.5, 0.42, 0.37), "fog_color": Color(0.42, 0.39, 0.38),
		"vents": [
			Vector4(1117, 448, 1.12, -0.45), Vector4(250, 106, 0.7, 0.75), Vector4(1056, 150, 0.7, 0.75),
			Vector4(727, 86, 0.5, 0.7), Vector4(1024, 112, 0.45, 0.55), Vector4(451, 60, 0.35, 0.6),
		],
	}},
}
const PartyMemberInfoPanelScript = preload("res://scripts/ui/party_member_info_panel.gd")
## Design plate matches map art aspect (1024×576) scaled into 1280×720 shell.
const MAP_DESIGN := Vector2(1280, 720)
const GUILD_MARK := "res://assets/ui/guild/guild_mark.png"
const GUILDWAR_SWORD := "res://assets/icons/world_map/guildwar_sword.png"
## Head and crown inside the 512×512 lord portraits.
const LORD_FACE := Rect2(66, 0, 380, 380)
## Brightened, because the button color below darkens the see-through face.
const LORD_TINT := Color(1.12, 1.12, 1.12, 0.72)

var _markers: Array = []
var _home_id: String = "elderwood"
var _selected_id: String = ""
var _map_host: Control
var _bg: TextureRect
var _panel: PanelContainer
var _panel_title: Label
var _panel_region: Label
var _panel_kind: Label
var _panel_body: Label
var _panel_bosses: Label
var _travel_btn: Button
var _party_btn: Button
var _dungeon_btn: Button
var _town_btn: Button
var _siege_btn: Button
var _guild_btn: Button
var _guildwar_btn: Button
var _status_label: Label
var _marker_buttons: Dictionary = {}
var _guild_overlay: Control
var _guild_info: Control
var _guild_castle_id: String = ""
var _party_menu: Control
var _toast: Label
var _toast_left := 0.0
var _world_id: String = "human"
var _world_title: Label
var _bg_path: String = BG_PATH
var _lang := ""


func _ready() -> void:
	_load_markers()
	_build_ui()
	resized.connect(_layout_map)
	call_deferred("_layout_map")
	if GameState:
		GameState.message_emitted.connect(_on_message)
	# BGM is started by SceneRouter.go_world_map() → AudioManager.on_enter_world_map().


func _load_markers() -> void:
	## Drop the local list first. `_markers` used to alias GameState's cached
	## array, so clear() erased that world's markers after a world switch.
	_markers = []
	var here := "elderwood"
	if get_tree() != null:
		here = str(get_tree().root.get_meta("village_town_id", "elderwood"))
	if GameState:
		_world_id = GameState.world_id_for_village(here)
		var view := str(get_tree().root.get_meta("world_map_view_id", _world_id)) if get_tree() != null else _world_id
		if GameState.world_def(view).is_empty():
			view = _world_id
		_world_id = view
	var data: Dictionary = {}
	if GameState:
		data = GameState.world_map_for(_world_id)
	if data.is_empty():
		if not FileAccess.file_exists(MARKERS_PATH):
			push_warning("WorldMap: missing markers JSON")
			return
		var f := FileAccess.open(MARKERS_PATH, FileAccess.READ)
		if f == null:
			push_warning("WorldMap: cannot open markers JSON")
			return
		var parsed = JSON.parse_string(f.get_as_text())
		if typeof(parsed) != TYPE_DICTIONARY:
			return
		data = parsed
	_home_id = str(data.get("home_marker_id", "elderwood"))
	_bg_path = str(data.get("background", BG_PATH))
	var list = data.get("markers", [])
	if typeof(list) == TYPE_ARRAY:
		_markers = list.duplicate(true)


func _notification(what: int) -> void:
	if what == NOTIFICATION_TRANSLATION_CHANGED and _toast != null:
		_rebuild.call_deferred()


## Build the screen again in the new language, on the same world and with the same place selected.
func _rebuild() -> void:
	if not is_inside_tree() or _lang == I18n.current():
		return
	var info_open := _guild_overlay != null and is_instance_valid(_guild_overlay) and _guild_overlay.visible
	var party_open := _party_menu != null and is_instance_valid(_party_menu)
	for c in get_children():
		remove_child(c)
		c.queue_free()
	_guild_overlay = null
	_guild_info = null
	_party_menu = null
	_marker_buttons.clear()
	get_tree().root.set_meta("world_map_select_id", _selected_id)
	_build_ui()
	_layout_map()
	if info_open:
		_open_guild_info()
	elif party_open:
		_open_party_menu()


func _build_ui() -> void:
	_lang = I18n.current()
	var under := ColorRect.new()
	under.color = Color(0.04, 0.05, 0.08)
	under.set_anchors_preset(PRESET_FULL_RECT)
	under.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(under)

	_map_host = Control.new()
	_map_host.name = "MapHost"
	_map_host.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_map_host.custom_minimum_size = MAP_DESIGN
	_map_host.size = MAP_DESIGN
	add_child(_map_host)

	_bg = TextureRect.new()
	_bg.name = "WorldMapBg"
	_bg.set_anchors_preset(PRESET_FULL_RECT)
	_bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_paint_map()
	_map_host.add_child(_bg)

	for m in _markers:
		if typeof(m) != TYPE_DICTIONARY:
			continue
		_add_marker(_map_host, m)

	_build_top_bar()
	_build_select_panel()
	var here := str(get_tree().root.get_meta("village_town_id", _home_id))
	if get_tree().root.has_meta("world_map_select_id"):
		here = str(get_tree().root.get_meta("world_map_select_id"))
		get_tree().root.remove_meta("world_map_select_id")
	if _find_marker(here).is_empty():
		here = _home_id
	_select_marker(here)


func _refresh_world_title() -> void:
	if _world_title == null:
		return
	var world_name := tr("WORLD_HUMAN_WORLD")
	if GameState:
		world_name = str(GameState.world_def(_world_id).get("name_ko", world_name))
	_world_title.text = world_name


func _switch_world(world_id: String) -> void:
	if world_id == "" or world_id == _world_id:
		_refresh_world_buttons()
		return
	if AudioManager:
		AudioManager.play_ui_click()
	_world_id = world_id
	if get_tree() != null:
		get_tree().root.set_meta("world_map_view_id", world_id)
	_load_markers()
	_rebuild_map_markers()
	_refresh_world_title()
	_refresh_world_buttons()
	_select_marker(_home_id)
	call_deferred("_layout_map")


func _refresh_world_buttons() -> void:
	for child in get_children():
		_mark_world_buttons(child)


func _mark_world_buttons(node: Node) -> void:
	if node is Button and str(node.name).begins_with("WorldBtn_"):
		var wid := str(node.name).substr(9)
		(node as Button).button_pressed = wid == _world_id
	for child in node.get_children():
		_mark_world_buttons(child)


func _rebuild_map_markers() -> void:
	if _map_host == null:
		return
	for mid in _marker_buttons.keys():
		var root: Control = _marker_buttons[mid]
		if root != null and is_instance_valid(root):
			root.queue_free()
	_marker_buttons.clear()
	_paint_map()
	for m in _markers:
		if typeof(m) != TYPE_DICTIONARY:
			continue
		_add_marker(_map_host, m)


## The painting of this world, moving where it has motion maps (LIFE).
func _paint_map() -> void:
	if _bg == null:
		return
	var tex: Texture2D = null
	if ResourceLoader.exists(_bg_path) or FileAccess.file_exists(_bg_path):
		tex = load(_bg_path) as Texture2D
	UIStyle.apply_cover_texture(_bg, tex)
	_bg.material = null
	if not LIFE.has(_world_id):
		return
	var mat := ShaderMaterial.new()
	mat.shader = LifeShader
	for map_name: String in LIFE[_world_id]["maps"]:
		mat.set_shader_parameter(map_name, load(LIFE_PATH % [_world_id, map_name]))
	## Every world smokes with the billow cut from the human painting, the crispest one.
	mat.set_shader_parameter("puff", load(LIFE_PATH % ["human", "puff"]))
	var extra: Dictionary = LIFE[_world_id]["set"]
	for key: String in extra:
		mat.set_shader_parameter(key, extra[key])
	mat.set_shader_parameter("vent_count", extra.get("vents", []).size())
	_bg.material = mat
	## Slow currents move by less than a pixel at a time.
	_bg.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR


func _build_top_bar() -> void:
	var top := _make_panel()
	top.set_anchors_preset(PRESET_TOP_WIDE)
	top.offset_left = 10
	top.offset_right = -10
	top.offset_top = 8
	top.offset_bottom = 64
	add_child(top)

	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 14)
	top.add_child(row)

	_world_title = UIStyle.label(tr("COMMON_WORLD_MAP"), 20, UIStyle.GOLD_BRIGHT)
	row.add_child(_world_title)
	row.add_child(UIStyle.label(tr("WORLD_CHOOSE_A_TOWN_TO_ENTER_SWORDS"), 13, UIStyle.TEXT_DIM))
	if GameState:
		for world in GameState.list_worlds():
			if typeof(world) != TYPE_DICTIONARY:
				continue
			var wid := str(world.get("id", ""))
			var btn := Button.new()
			btn.name = "WorldBtn_%s" % wid
			btn.text = str(world.get("short_ko", wid))
			btn.toggle_mode = true
			btn.button_pressed = wid == _world_id
			_style_button(btn)
			var world_copy := wid
			btn.pressed.connect(func():
				_switch_world(world_copy)
			)
			row.add_child(btn)

	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(spacer)
	_refresh_world_title()

	var home_btn := Button.new()
	home_btn.text = tr("WORLD_TO_HOME_TOWN")
	_style_button(home_btn)
	home_btn.pressed.connect(_return_home)
	row.add_child(home_btn)

	var settings_btn := Button.new()
	settings_btn.name = "SettingsButton"
	settings_btn.text = tr("COMMON_SETTINGS")
	settings_btn.focus_mode = Control.FOCUS_NONE
	_style_button(settings_btn)
	settings_btn.pressed.connect(_open_settings)
	row.add_child(settings_btn)

	var back_btn := Button.new()
	back_btn.text = tr("COMMON_BACK_TO_TOWN")
	_style_button(back_btn)
	back_btn.pressed.connect(_return_home)
	row.add_child(back_btn)


func _build_select_panel() -> void:
	_panel = _make_panel()
	_panel.name = "SelectPanel"
	_panel.anchor_left = 1.0
	_panel.anchor_right = 1.0
	_panel.anchor_top = 0.0
	_panel.anchor_bottom = 1.0
	_panel.offset_left = -320
	_panel.offset_right = -12
	_panel.offset_top = 76
	_panel.offset_bottom = -16
	_panel.clip_contents = true
	add_child(_panel)

	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 8)
	_panel.add_child(box)

	box.add_child(UIStyle.label(tr("WORLD_SELECTION"), 14, UIStyle.TEXT_DIM))
	_panel_title = UIStyle.label("—", 22, UIStyle.GOLD_BRIGHT)
	_panel_title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	box.add_child(_panel_title)
	_panel_region = UIStyle.label("", 14, UIStyle.TEXT)
	box.add_child(_panel_region)
	_panel_kind = UIStyle.label("", 13, UIStyle.TEXT_DIM)
	_panel_kind.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	box.add_child(_panel_kind)

	var sep := ColorRect.new()
	sep.color = Color(LINE, 0.45)
	sep.custom_minimum_size = Vector2(0, 1)
	box.add_child(sep)

	var info_scroll := ScrollContainer.new()
	info_scroll.name = "SelectInfoScroll"
	info_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	info_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	info_scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
	box.add_child(info_scroll)

	var info_box := VBoxContainer.new()
	info_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	info_box.add_theme_constant_override("separation", 8)
	info_scroll.add_child(info_box)

	_panel_body = UIStyle.label("", 14, UIStyle.TEXT)
	_panel_body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_panel_body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	info_box.add_child(_panel_body)

	_panel_bosses = UIStyle.label("", 14, UIStyle.GOLD_BRIGHT)
	_panel_bosses.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_panel_bosses.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	info_box.add_child(_panel_bosses)

	_status_label = UIStyle.label(
		tr("WORLD_CHOOSE_A_TOWN_THEN_PRESS_ENTER"),
		12,
		UIStyle.TEXT_DIM
	)
	_status_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_status_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_status_label.clip_text = true
	_status_label.max_lines_visible = 2
	## Keep the action hint outside the scroll so short landscape windows do not clip it.
	box.add_child(_status_label)

	_town_btn = Button.new()
	_town_btn.text = tr("COMMON_ENTER_TOWN")
	_town_btn.custom_minimum_size = Vector2(0, 36)
	_style_button(_town_btn, true)
	_town_btn.pressed.connect(_open_village_town)
	box.add_child(_town_btn)

	_party_btn = Button.new()
	_party_btn.name = "ExpeditionPartyBtn"
	_party_btn.text = tr("WORLD_EXPEDITION_PARTY")
	_party_btn.custom_minimum_size = Vector2(0, 36)
	_style_button(_party_btn)
	_party_btn.pressed.connect(_open_party_menu)
	box.add_child(_party_btn)

	_dungeon_btn = Button.new()
	_dungeon_btn.text = tr("WORLD_ENTER_DUNGEON")
	_dungeon_btn.custom_minimum_size = Vector2(0, 36)
	_style_button(_dungeon_btn, true)
	_dungeon_btn.pressed.connect(_start_dungeon)
	box.add_child(_dungeon_btn)

	_siege_btn = Button.new()
	_siege_btn.text = tr("WORLD_JOIN_SIEGE")
	_siege_btn.custom_minimum_size = Vector2(0, 42)
	_style_button(_siege_btn, true)
	_siege_btn.pressed.connect(_enter_siege)
	box.add_child(_siege_btn)

	_guildwar_btn = Button.new()
	_guildwar_btn.name = "GuildwarBtn"
	_guildwar_btn.text = tr("WORLD_CHALLENGE_TO_GUILD_WAR")
	_guildwar_btn.custom_minimum_size = Vector2(0, 42)
	_guildwar_btn.visible = false
	_style_button(_guildwar_btn, true)
	_guildwar_btn.pressed.connect(func(): SceneRouter.go_guildwar(_selected_id))
	box.add_child(_guildwar_btn)

	_guild_btn = Button.new()
	_guild_btn.name = "GuildInfoBtn"
	_guild_btn.text = tr("COMMON_GUILD_INFO")
	_guild_btn.custom_minimum_size = Vector2(0, 42)
	_style_button(_guild_btn)
	_guild_btn.pressed.connect(_open_guild_info)
	box.add_child(_guild_btn)

	_travel_btn = Button.new()
	_travel_btn.text = tr("WORLD_BACK_TO_HOME_TOWN")
	_travel_btn.custom_minimum_size = Vector2(0, 42)
	_style_button(_travel_btn)
	_travel_btn.pressed.connect(_return_home)
	box.add_child(_travel_btn)

	_toast = UIStyle.label("", 18, UIStyle.OK)
	_toast.name = "Toast"
	_toast.visible = false
	_toast.z_index = 50
	_toast.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var toast_style := UIStyle.panel_style()
	toast_style.set_content_margin_all(10)
	_toast.add_theme_stylebox_override("normal", toast_style)
	add_child(_toast)


func _make_panel() -> PanelContainer:
	var panel := PanelContainer.new()
	var box := UIStyle.panel_style()
	box.bg_color = Color(0.045, 0.068, 0.12, 0.95)
	box.border_color = Color(LINE, 0.6)
	box.set_border_width_all(1)
	box.set_corner_radius_all(8)
	panel.add_theme_stylebox_override("panel", box)
	return panel


## [fill, border]
func _button_box(look: Array) -> StyleBoxFlat:
	var box := UIStyle.button_normal()
	box.bg_color = look[0]
	box.border_color = look[1]
	box.set_border_width_all(1)
	box.set_corner_radius_all(6)
	return box


## Slim blue buttons of this screen. The main action of the selected place is filled brighter.
func _style_button(btn: Button, main := false) -> void:
	UIStyle.apply_button(btn)
	btn.add_theme_stylebox_override("normal", _button_box([Color(0.13, 0.27, 0.53), Color(0.42, 0.62, 0.95)] if main else [Color(0.075, 0.115, 0.2), Color(LINE, 0.75)]))
	btn.add_theme_stylebox_override("hover", _button_box([Color(0.18, 0.35, 0.66), Color(0.6, 0.79, 1.0)] if main else [Color(0.115, 0.18, 0.31), Color(0.5, 0.68, 0.94)]))
	btn.add_theme_stylebox_override("pressed", _button_box(CHOSEN))
	btn.add_theme_stylebox_override("hover_pressed", _button_box(CHOSEN))
	btn.add_theme_stylebox_override("disabled", _button_box([Color(0.06, 0.075, 0.11), Color(0.2, 0.25, 0.34)]))
	btn.add_theme_color_override("font_color", Color(0.88, 0.93, 1.0))
	btn.add_theme_color_override("font_disabled_color", Color(0.52, 0.58, 0.68))
	for state in ["font_hover_color", "font_pressed_color", "font_hover_pressed_color"]:
		btn.add_theme_color_override(state, Color.WHITE)


func _process(delta: float) -> void:
	if _toast_left <= 0.0:
		return
	_toast_left -= delta
	if _toast_left <= 0.0:
		_toast.visible = false


func _on_message(text: String, is_error: bool) -> void:
	if text == "" or _toast == null:
		return
	_toast.text = text
	_toast.add_theme_color_override("font_color", UIStyle.DANGER if is_error else UIStyle.OK)
	_toast.reset_size()
	_toast.position = Vector2(maxf(8.0, (size.x - 330.0 - _toast.size.x) * 0.5), size.y - _toast.size.y - 24.0)
	_toast.visible = true
	_toast_left = 2.5


func _add_marker(host: Node, m: Dictionary) -> void:
	var mid := str(m.get("id", ""))
	if mid == "":
		return
	var kind := str(m.get("kind", "village"))
	var is_castle := kind == "castle"
	var is_lair := kind == "lair"
	var is_home := bool(m.get("is_home", false)) or mid == _home_id
	var locked := kind == "village" and _is_locked(mid)
	var ours := _is_ours(mid, kind)
	var hit := Vector2(56, 56) if (is_castle or is_lair) else Vector2(44, 44)

	var root := Control.new()
	root.name = "Marker_%s" % mid
	root.custom_minimum_size = hit
	root.size = hit
	root.mouse_filter = Control.MOUSE_FILTER_STOP
	host.add_child(root)

	var plate := Panel.new()
	plate.set_anchors_preset(PRESET_FULL_RECT)
	plate.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var style := StyleBoxFlat.new()
	if is_castle:
		if ours:
			style.bg_color = Color(0.18, 0.42, 0.28, 0.9)
			style.border_color = UIStyle.GOLD_BRIGHT
		else:
			style.bg_color = Color(0.55, 0.18, 0.16, 0.88)
			style.border_color = Color(1.0, 0.72, 0.35)
	elif is_lair:
		style.bg_color = Color(0.62, 0.22, 0.08, 0.92)
		style.border_color = Color(1.0, 0.55, 0.18)
	elif locked:
		style.bg_color = Color(0.2, 0.19, 0.2, 0.92)
		style.border_color = Color(0.62, 0.3, 0.26)
	elif is_home:
		style.bg_color = Color(0.18, 0.42, 0.28, 0.9)
		style.border_color = UIStyle.GOLD_BRIGHT
	else:
		style.bg_color = Color(0.14, 0.18, 0.28, 0.88)
		style.border_color = UIStyle.GOLD
	style.set_border_width_all(2)
	style.set_corner_radius_all(8 if (is_castle or is_lair) else hit.x * 0.5)
	if not (is_castle or is_lair):
		## A see-through fill shows a seam down the middle of a full circle.
		style.bg_color.a = 1.0
		style.corner_detail = 16
	plate.add_theme_stylebox_override("panel", style)
	root.add_child(plate)

	var glyph := Label.new()
	glyph.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	glyph.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	glyph.set_anchors_preset(PRESET_FULL_RECT)
	glyph.text = tr("WORLD_V") if is_lair else (tr("WORLD_H") if is_home else tr("WORLD_T"))
	glyph.add_theme_color_override("font_color", Color(1, 0.96, 0.88))
	glyph.mouse_filter = Control.MOUSE_FILTER_IGNORE
	UIStyle.apply_font(glyph, 13 if (is_castle or is_lair) else 12)
	root.add_child(glyph)
	if ours:
		glyph.text = ""
		_add_marker_icon(root, "GuildMark", GUILD_MARK, hit, 7.0 if is_castle else 6.0)
	elif is_castle:
		glyph.text = ""
		_add_lord_face(root, mid)
	elif locked:
		glyph.text = ""
		_add_marker_icon(root, "GuildwarMark", GUILDWAR_SWORD, hit, 7.0)

	var name_ko := str(m.get("name_ko", m.get("name", mid)))
	var tag := UIStyle.label(name_ko, 14 if is_lair else 12, UIStyle.GOLD_BRIGHT)
	var label_off := Vector2(-10, -18)
	var raw_off = m.get("label_offset", [])
	if typeof(raw_off) == TYPE_ARRAY and raw_off.size() >= 2:
		label_off = Vector2(float(raw_off[0]), float(raw_off[1]))
	## The lair name ends just left of its marker. Longer names start further left.
	var lair_w := 68.0
	if is_lair:
		lair_w = maxf(lair_w, UIStyle.draw_font().get_string_size(I18n.t(name_ko), HORIZONTAL_ALIGNMENT_LEFT, -1, 14).x + 4.0)
		label_off.x -= lair_w - 68.0
	tag.position = label_off
	tag.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if is_lair:
		var backing := ColorRect.new()
		backing.name = "NameBacking"
		backing.color = Color(0.05, 0.04, 0.03, 0.78)
		backing.mouse_filter = Control.MOUSE_FILTER_IGNORE
		backing.position = label_off + Vector2(-4, -2)
		backing.size = Vector2(lair_w + 8.0, 22)
		root.add_child(backing)
	root.add_child(tag)

	var ring := Panel.new()
	ring.name = "SelectRing"
	ring.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ring.visible = false
	ring.position = Vector2(-4, -4)
	ring.size = hit + Vector2(8, 8)
	var ring_style := StyleBoxFlat.new()
	ring_style.bg_color = Color(0, 0, 0, 0)
	ring_style.border_color = Color(1.0, 0.92, 0.45, 1)
	ring_style.set_border_width_all(3)
	ring_style.set_corner_radius_all(10 if (is_castle or is_lair) else int(hit.x * 0.5) + 4)
	ring.add_theme_stylebox_override("panel", ring_style)
	root.add_child(ring)
	root.move_child(ring, 0)
	if is_castle:
		_add_castle_banner(root, mid, hit, label_off.y)

	var btn := Button.new()
	btn.flat = true
	btn.set_anchors_preset(PRESET_FULL_RECT)
	btn.modulate = Color(1, 1, 1, 0)
	btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	if is_castle or is_lair:
		btn.tooltip_text = name_ko
	elif locked:
		btn.tooltip_text = tr("WORLD_ENTER_AFTER_WINNING_THE_GUILD_WAR") % I18n.a(name_ko)
	else:
		btn.tooltip_text = name_ko
	root.add_child(btn)

	var id_copy := mid
	var kind_copy := kind
	btn.pressed.connect(func():
		_on_marker_pressed(id_copy, kind_copy)
	)
	btn.mouse_entered.connect(func():
		plate.modulate = Color(1.15, 1.1, 0.95, 1)
	)
	btn.mouse_exited.connect(func():
		plate.modulate = Color(1.25, 1.15, 0.85, 1) if _selected_id == id_copy else Color(1, 1, 1, 1)
	)

	_marker_buttons[mid] = root
	# Stash normalized pos for layout.
	root.set_meta("norm_pos", _norm_pos(m.get("pos", [0.5, 0.5])))
	root.set_meta("hit", hit)


## Taken by the player guild: a captured castle, or a village won in a guild war.
func _is_ours(mid: String, kind: String) -> bool:
	if GameState == null:
		return false
	if kind == "castle":
		return GameState.player_owns_castle(mid)
	return kind == "village" and bool(GameState.guildwar_wins.get(mid, false))


func _add_marker_icon(root: Control, node_name: String, path: String, hit: Vector2, inset: float) -> void:
	var icon := TextureRect.new()
	icon.name = node_name
	icon.texture = load(path)
	icon.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	icon.position = Vector2(inset, inset)
	icon.size = hit - Vector2(inset, inset) * 2.0
	root.add_child(icon)


## The occupying lord, see-through, cut to the rounded inside of the castle button.
func _add_lord_face(root: Control, castle_id: String) -> void:
	var path := str(GameState.get_occupying_lord(castle_id).get("portrait", "")) if GameState else ""
	if path == "" or not ResourceLoader.exists(path):
		return
	var frame := Panel.new()
	frame.name = "LordFrame"
	frame.set_anchors_and_offsets_preset(PRESET_FULL_RECT, Control.PRESET_MODE_MINSIZE, 2)
	frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	frame.clip_children = CanvasItem.CLIP_CHILDREN_ONLY
	var mask := StyleBoxFlat.new()
	mask.bg_color = Color.WHITE
	mask.set_corner_radius_all(6)
	frame.add_theme_stylebox_override("panel", mask)
	root.add_child(frame)
	var face := AtlasTexture.new()
	face.atlas = load(path)
	face.region = LORD_FACE
	var pic := TextureRect.new()
	pic.name = "LordFace"
	pic.texture = face
	pic.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	pic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	pic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	pic.modulate = LORD_TINT
	pic.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pic.set_anchors_preset(PRESET_FULL_RECT)
	frame.add_child(pic)


## Holding guild's name and total CP. Shown above the castle name while the castle is selected.
func _add_castle_banner(root: Control, castle_id: String, hit: Vector2, name_y: float) -> void:
	if GameState == null:
		return
	var banner := PanelContainer.new()
	banner.name = "GuildBanner"
	banner.visible = false
	banner.z_index = 10
	banner.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.05, 0.05, 0.08, 0.92)
	style.border_color = UIStyle.GOLD
	style.set_border_width_all(1)
	style.set_corner_radius_all(6)
	style.content_margin_left = 8
	style.content_margin_right = 8
	style.content_margin_top = 2
	style.content_margin_bottom = 2
	banner.add_theme_stylebox_override("panel", style)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", -2)
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	banner.add_child(box)
	var cp := GameState.format_combat_power(GameState.castle_guild_total_cp(castle_id))
	for row in [
		["GuildName", GameState.castle_owner_display_name(castle_id), UIStyle.GOLD_BRIGHT],
		["GuildCp", "%s %s" % [tr("PARTY_TOTAL_CP"), cp], UIStyle.TEXT],
	]:
		var line := UIStyle.label(row[1], 12, row[2])
		line.name = row[0]
		line.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		line.mouse_filter = Control.MOUSE_FILTER_IGNORE
		box.add_child(line)
	root.add_child(banner)
	var place := func():
		banner.position = Vector2((hit.x - banner.size.x) * 0.5, name_y - 2.0 - banner.size.y)
	banner.resized.connect(place)
	banner.reset_size()
	place.call()


func _norm_pos(raw) -> Vector2:
	if typeof(raw) == TYPE_ARRAY and raw.size() >= 2:
		return Vector2(clampf(float(raw[0]), 0.0, 1.0), clampf(float(raw[1]), 0.0, 1.0))
	if typeof(raw) == TYPE_VECTOR2:
		return raw
	return Vector2(0.5, 0.5)


func _short_landscape() -> bool:
	var win := get_window()
	if win == null:
		return false
	var wsz: Vector2i = win.size
	if wsz.x < 8 or wsz.y < 8 or wsz.y > wsz.x:
		return false
	return wsz.y <= 420


func _apply_short_chrome() -> void:
	var short := _short_landscape()
	var action_h := 32.0 if short else 42.0
	var village_h := 30.0 if short else 36.0
	if _siege_btn:
		_siege_btn.custom_minimum_size = Vector2(0, action_h)
	if _guild_btn:
		_guild_btn.custom_minimum_size = Vector2(0, action_h)
	if _guildwar_btn:
		_guildwar_btn.custom_minimum_size = Vector2(0, action_h)
	if _travel_btn:
		_travel_btn.custom_minimum_size = Vector2(0, action_h)
	if _party_btn:
		_party_btn.custom_minimum_size = Vector2(0, village_h)
	if _dungeon_btn:
		_dungeon_btn.custom_minimum_size = Vector2(0, village_h)
	if _town_btn:
		_town_btn.custom_minimum_size = Vector2(0, village_h)
	if _panel:
		_panel.offset_top = 68.0 if short else 76.0
		_panel.offset_bottom = -8.0 if short else -16.0


func _layout_map() -> void:
	if _map_host == null:
		return
	_apply_short_chrome()
	var view := size
	if view.x < 32.0 or view.y < 32.0:
		view = MAP_DESIGN
	# Fit map plate; leave top bar / right panel readable.
	var usable := Vector2(maxf(200.0, view.x - 340.0), maxf(160.0, view.y - 88.0))
	var scale := minf(usable.x / MAP_DESIGN.x, usable.y / MAP_DESIGN.y)
	var plate := MAP_DESIGN * scale
	# Minimum must drop before size, or the host stays 1280×720 while markers
	# are placed on the smaller fitted plate and drift off the painted landmarks.
	_map_host.custom_minimum_size = plate
	_map_host.size = plate
	_map_host.position = Vector2(
		maxf(8.0, (usable.x - plate.x) * 0.5 + 8.0),
		76.0 + maxf(0.0, (usable.y - plate.y) * 0.5)
	)
	for mid in _marker_buttons.keys():
		var root: Control = _marker_buttons[mid]
		var np: Vector2 = root.get_meta("norm_pos", Vector2(0.5, 0.5))
		var hit: Vector2 = root.get_meta("hit", Vector2(44, 44))
		root.position = Vector2(np.x * plate.x - hit.x * 0.5, np.y * plate.y - hit.y * 0.5)
		root.size = hit


func _find_marker(mid: String) -> Dictionary:
	for m in _markers:
		if typeof(m) == TYPE_DICTIONARY and str(m.get("id", "")) == mid:
			return m
	return {}


func _select_marker(mid: String) -> void:
	_selected_id = mid
	var m := _find_marker(mid)
	if m.is_empty():
		_panel_title.text = "—"
		_panel_region.text = ""
		_panel_kind.text = ""
		_panel_body.text = tr("WORLD_MARKER_DATA_NOT_FOUND")
		_panel_bosses.text = ""
		return

	var name_ko := str(m.get("name_ko", m.get("name", mid)))
	_panel_title.text = I18n.with_english(name_ko)
	_panel_region.text = str(m.get("region_name_ko", m.get("region_name", "")))
	var kind := str(m.get("kind", "village"))
	var is_home := bool(m.get("is_home", false)) or mid == _home_id
	if kind == "castle":
		if GameState != null and GameState.player_owns_castle(mid):
			_panel_kind.text = tr("WORLD_CASTLE_HELD_BY") % I18n.a(GameState.guild_name)
		else:
			var gname := GameState.get_occupying_guild_name(mid) if GameState else ""
			var lord: Dictionary = GameState.get_occupying_lord(mid) if GameState else {}
			if gname != "":
				_panel_kind.text = tr("WORLD_CASTLE_HELD_BY_LORD") % I18n.a([gname, str(lord.get("name", "—"))])
			else:
				_panel_kind.text = tr("WORLD_CASTLE")
	elif kind == "lair":
		_panel_kind.text = tr("WORLD_LAIR_BASEMENT_F7")
	elif _is_locked(mid):
		_panel_kind.text = tr("WORLD_TOWN_WIN_THE_GUILD_WAR_TO")
	elif is_home:
		_panel_kind.text = tr("WORLD_HOME_TOWN")
	else:
		_panel_kind.text = tr("WORLD_TOWN")
	_panel_body.text = str(m.get("blurb", ""))

	var bosses = m.get("bosses", [])
	var summary: Dictionary = {}
	if GameState and kind == "village":
		summary = GameState.village_content_summary(mid)
	if typeof(bosses) == TYPE_ARRAY and bosses.size() > 0:
		var lines: PackedStringArray = PackedStringArray()
		lines.append(_castle_village_levels(str(m.get("region", ""))))
		lines.append("")
		lines.append(tr("WORLD_RELATED_BOSSES"))
		for b in bosses:
			if typeof(b) != TYPE_DICTIONARY:
				continue
			lines.append("· " + I18n.with_english(str(b.get("name_ko", "")), " "))
		_panel_bosses.text = "\n".join(lines)
	elif kind == "lair":
		var bid := str(m.get("boss_id", ""))
		var mid_id := str(m.get("mid_boss_id", ""))
		var bdef: Dictionary = GameState.get_boss_def(bid) if GameState else {}
		var mdef: Dictionary = GameState.get_boss_def(mid_id) if GameState and mid_id != "" else {}
		var ddef: Dictionary = GameState.get_dungeon_def(str(m.get("dungeon_id", ""))) if GameState else {}
		_panel_bosses.text = tr("WORLD_F4_LV_99_F7_LV_100") % I18n.a([
			str(ddef.get("name", tr("WORLD_SOUTHERN_VOLCANO_DEPTHS"))),
			str(mdef.get("name", mid_id)),
			str(bdef.get("name", bid)),
			int(ddef.get("rec_level", 97)),
			int(ddef.get("rec_level_max", 100)),
		])
	elif bool(summary.get("ok", false)):
		var bid := str(summary.get("boss_id", ""))
		var bdef: Dictionary = GameState.get_boss_def(bid) if GameState else {}
		var bname := str(bdef.get("name", bid))
		_panel_bosses.text = tr("WORLD_DESIGN_TOWN_BOSS_HUNTING_GROUND_LV") % I18n.a([
			int(summary.get("design_village", 0)),
			bname,
			str(summary.get("hunt_name", "")),
			int(summary.get("hunt_level_min", 0)),
			int(summary.get("hunt_level_max", 0)),
			str(summary.get("dungeon_name", "")),
			int(summary.get("dungeon_level", 0)),
		])
	else:
		_panel_bosses.text = ""

	_travel_btn.text = tr("WORLD_BACK_TO_HOME_TOWN")
	_travel_btn.disabled = false

	var current_vid := str(get_tree().root.get_meta("village_town_id", _home_id))
	var here := mid == current_vid
	var world_open := _world_open()
	var locked := kind == "village" and _is_locked(mid)
	var owned_castle := kind == "castle" and GameState != null and GameState.player_owns_castle(mid)
	## Debug mode adds entry next to the guild war and siege buttons instead of replacing them.
	var debug_entry := GameState != null and GameState.is_debug_mode() and (locked or (kind == "castle" and not owned_castle))
	var lair_gate: Dictionary = {}
	if kind == "lair" and GameState:
		lair_gate = GameState.can_enter_lair(mid)
	var can_lair := world_open and bool(lair_gate.get("ok", false))
	## A player already staying in a village of a closed world can still go back into it.
	_town_btn.visible = debug_entry or (kind == "village" and not locked and (world_open or here))
	_town_btn.text = tr("WORLD_ENTER_CASTLE") if kind == "castle" else tr("COMMON_ENTER_TOWN")
	_dungeon_btn.visible = kind == "lair" and world_open
	_dungeon_btn.disabled = not can_lair
	_dungeon_btn.text = tr("WORLD_ENTER_DUNGEON_DEMON_KING_LV_100") if can_lair else tr("WORLD_DUNGEON_LOCKED")
	_party_btn.visible = (_town_btn.visible and not debug_entry) or _dungeon_btn.visible
	_party_btn.text = GameState.expedition_party_caption() if GameState else tr("WORLD_EXPEDITION_PARTY")
	_guildwar_btn.visible = locked and world_open
	if _guildwar_btn.visible:
		_guildwar_btn.text = tr("WORLD_CHALLENGE_TO_GUILD_WAR_ENEMY_LV") % GuildwarSetup.opponent_level(GameState, mid)
	_siege_btn.visible = owned_castle or (kind == "castle" and world_open)
	_siege_btn.text = tr("WORLD_ENTER_CASTLE") if owned_castle else tr("WORLD_JOIN_SIEGE")
	_guild_btn.visible = kind == "castle" or _guildwar_btn.visible

	if not world_open:
		_status_label.text = _world_lock_text()
	elif locked and not debug_entry:
		_status_label.text = tr("WORLD_WIN_THE_GUILD_WAR_TO_ENTER")
	elif kind == "village":
		_status_label.text = tr("WORLD_YOU_ARE_STAYING_IN_THIS_TOWN") if here else tr("WORLD_ENTER_THE_HUNTING_GROUND_AND_DUNGEON")
	elif owned_castle:
		_status_label.text = tr("WORLD_CAPTURED_CASTLE_ENTER_CASTLE_MAP") if _short_landscape() else tr("WORLD_CAPTURED_CASTLE_USE_THE_GUILD_FACILITIES")
	elif kind == "castle":
		_status_label.text = tr("WORLD_YOU_CAN_START_A_SIEGE_OR")
	elif can_lair:
		_status_label.text = tr("WORLD_BASEMENT_F7_FIRST_KILL_REWARD") if _short_landscape() else tr("WORLD_GO_DOWN_TO_BASEMENT_F7_OF")
	else:
		_status_label.text = str(lair_gate.get("reason", tr("WORLD_YOU_CANT_ENTER_YET")))

	# Selection chrome on markers.
	for idk in _marker_buttons.keys():
		var root: Control = _marker_buttons[idk]
		var ring := root.get_node_or_null("SelectRing") as Panel
		var plate: Panel = null
		for child in root.get_children():
			if child is Panel and str(child.name) != "SelectRing":
				plate = child
				break
		if ring:
			ring.visible = idk == mid
		var banner := root.get_node_or_null("GuildBanner") as Control
		if banner:
			banner.visible = idk == mid
		if plate == null:
			continue
		if idk == mid:
			plate.modulate = Color(1.35, 1.22, 0.9, 1)
		else:
			plate.modulate = Color(1, 1, 1, 1)


func _on_marker_pressed(mid: String, _kind: String) -> void:
	if AudioManager:
		AudioManager.play_ui_click()
	## A click never leaves the map. It fills the side panel, whose buttons do the entering.
	_select_marker(mid)


func _is_locked(village_id: String) -> bool:
	return GameState != null and not GameState.is_village_won(village_id)


func _world_open() -> bool:
	return GameState == null or GameState.is_debug_mode() or GameState.is_world_unlocked(_world_id)


func _world_lock_text() -> String:
	var before := ""
	for world in GameState.list_worlds():
		if str(world.get("id", "")) == _world_id:
			break
		before = str(world.get("short_ko", ""))
	return tr("WORLD_OPENS_AFTER_YOU_CAPTURE_ALL_3") % I18n.a(before)


func _enter_siege() -> void:
	if AudioManager:
		AudioManager.play_ui_click()
	if str(_find_marker(_selected_id).get("kind", "")) != "castle":
		return
	if GameState != null and GameState.player_owns_castle(_selected_id):
		SceneRouter.go_castle_town(_selected_id)
		return
	SceneRouter.go_siege(_selected_id, str(get_tree().root.get_meta("village_town_id", _home_id)))


func _open_settings() -> void:
	get_tree().root.set_meta("world_map_view_id", _world_id)
	get_tree().root.set_meta("world_map_select_id", _selected_id)
	SceneRouter.go_settings(false, "world_map")


func _open_guild_info() -> void:
	if AudioManager:
		AudioManager.play_ui_click()
	var marker := _find_marker(_selected_id)
	var kind := str(marker.get("kind", ""))
	if kind != "castle" and not (kind == "village" and _is_locked(_selected_id)):
		return
	_guild_castle_id = _selected_id
	_ensure_guild_overlay()
	_guild_overlay.visible = true
	_guild_overlay.move_to_front()
	if kind == "village":
		var garrison: Array = []
		for party in GuildwarSetup.opponent_parties(GameState, _selected_id):
			garrison.append_array(party.get("members", []))
		## The enemy lord fights in this war too, so the list keeps him.
		_guild_info.call("setup_external", garrison, "", true, false, tr("WORLD_TOWN_GARRISON_LV") % I18n.a([
			str(marker.get("name_ko", _selected_id)), GuildwarSetup.opponent_level(GameState, _selected_id)
		]))
		call_deferred("_fit_guild_info")
		return
	var members: Array = GameState.get_occupying_members(_guild_castle_id) if GameState else []
	var gname := GameState.get_occupying_guild_name(_guild_castle_id) if GameState else tr("WORLD_GUILD")
	_guild_info.call("setup_external", members, "", true, true, tr("WORLD_MEMBERS") % I18n.a(gname))
	call_deferred("_fit_guild_info")


func _ensure_guild_overlay() -> void:
	if _guild_overlay != null and is_instance_valid(_guild_overlay):
		return
	_guild_overlay = Control.new()
	_guild_overlay.name = "GuildInfoOverlay"
	_guild_overlay.set_anchors_preset(PRESET_FULL_RECT)
	_guild_overlay.mouse_filter = Control.MOUSE_FILTER_STOP
	_guild_overlay.visible = false
	_guild_overlay.z_index = 40
	add_child(_guild_overlay)

	var dim := ColorRect.new()
	dim.color = Color(0.03, 0.04, 0.07, 0.94)
	dim.set_anchors_preset(PRESET_FULL_RECT)
	dim.mouse_filter = Control.MOUSE_FILTER_STOP
	_guild_overlay.add_child(dim)

	_guild_info = PartyMemberInfoPanelScript.new()
	_guild_info.name = "OccupyingGuildInfo"
	_guild_info.set_anchors_preset(PRESET_FULL_RECT)
	_guild_info.offset_left = 12
	_guild_info.offset_right = -12
	_guild_info.offset_top = 10
	_guild_info.offset_bottom = -10
	_guild_overlay.add_child(_guild_info)
	_guild_info.closed.connect(_close_guild_info)


func _fit_guild_info() -> void:
	if _guild_info == null or not is_instance_valid(_guild_info):
		return
	if _guild_info.has_method("_apply_size_targets"):
		_guild_info.call("_apply_size_targets")


func _close_guild_info() -> void:
	if AudioManager:
		AudioManager.play_ui_click()
	if _guild_overlay != null and is_instance_valid(_guild_overlay):
		_guild_overlay.visible = false
	_guild_castle_id = ""
	if _selected_id != "":
		_select_marker(_selected_id)


func _return_home() -> void:
	if AudioManager:
		AudioManager.play_ui_click()
	SceneRouter.go_home_town()


func _open_village_town() -> void:
	if AudioManager:
		AudioManager.play_ui_click()
	if _selected_id == "":
		return
	var marker := _find_marker(_selected_id)
	var kind := str(marker.get("kind", ""))
	if kind == "castle" and GameState != null and GameState.can_enter_castle(_selected_id):
		SceneRouter.go_castle_town(_selected_id)
		return
	if kind != "village":
		return
	SceneRouter.go_village_town(_selected_id)


func _castle_village_levels(region: String) -> String:
	var lines: PackedStringArray = PackedStringArray()
	lines.append(tr("WORLD_TOWNS"))
	for marker in _markers:
		if typeof(marker) != TYPE_DICTIONARY:
			continue
		if str(marker.get("kind", "")) != "village":
			continue
		if str(marker.get("region", "")) != region:
			continue
		var vid := str(marker.get("id", ""))
		var summary: Dictionary = GameState.village_content_summary(vid) if GameState else {}
		if summary.is_empty() or not bool(summary.get("ok", false)):
			lines.append("· %s" % I18n.a(str(marker.get("name_ko", vid))))
			continue
		if _short_landscape():
			lines.append("· %s" % I18n.a(str(marker.get("name_ko", vid))))
		else:
			lines.append(tr("WORLD_HUNT_LV_DUNGEON_LV") % I18n.a([
				str(marker.get("name_ko", vid)),
				int(summary.get("hunt_level_min", 0)),
				int(summary.get("hunt_level_max", 0)),
				int(summary.get("dungeon_level", 0)),
			]))
	return "\n".join(lines)


## Every party in a list under the button. Ones that cannot head out are gray and say why.
func _open_party_menu() -> void:
	if GameState == null:
		return
	_close_party_menu()
	_party_menu = Control.new()
	_party_menu.name = "PartyMenu"
	_party_menu.set_anchors_preset(PRESET_FULL_RECT)
	_party_menu.z_index = 45
	_party_menu.gui_input.connect(func(event: InputEvent):
		if event is InputEventMouseButton and event.pressed:
			_close_party_menu()
	)
	add_child(_party_menu)
	var panel := _make_panel()
	_party_menu.add_child(panel)
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	panel.add_child(scroll)
	var list := VBoxContainer.new()
	list.name = "PartyMenuList"
	list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	list.add_theme_constant_override("separation", 4)
	scroll.add_child(list)
	for raw in GameState.list_guild_party_ids():
		var pid := str(raw)
		var reason := GameState.expedition_block_reason(pid)
		var chosen := pid == GameState.expedition_party_id
		var btn := Button.new()
		btn.name = "PartyPick_%s" % pid
		btn.text = tr("WORLD_MEMBERS_2") % I18n.a([
			"✓ " if chosen else "", GameState.party_number_label(pid),
			GameState.get_guild_party(pid).size(), " · %s" % I18n.a(reason) if reason != "" else "",
		])
		btn.disabled = reason != ""
		_style_button(btn)
		if chosen:
			btn.add_theme_stylebox_override("normal", _button_box(CHOSEN))
		btn.pressed.connect(_pick_party.bind(pid))
		list.add_child(btn)
	var anchor := _party_btn.get_global_rect()
	var frame := panel.get_theme_stylebox("panel").get_minimum_size()
	var want := Vector2(anchor.size.x, minf(list.get_combined_minimum_size().y + frame.y, size.y - 24.0))
	panel.size = want
	panel.position = Vector2(anchor.position.x, clampf(anchor.end.y + 4.0, 12.0, size.y - want.y - 12.0)) - global_position


func _close_party_menu() -> void:
	if _party_menu != null and is_instance_valid(_party_menu):
		_party_menu.queue_free()
	_party_menu = null


func _pick_party(party_id: String) -> void:
	_close_party_menu()
	if GameState.set_expedition_party(party_id):
		GameState.emit_message(tr("WORLD_IS_READY_TO_SET_OUT") % I18n.a(GameState.party_number_label(party_id)))
	_select_marker(_selected_id)


func _start_dungeon() -> void:
	if AudioManager:
		AudioManager.play_ui_click()
	if str(_find_marker(_selected_id).get("kind", "")) != "lair" or not _world_open():
		return
	var result: Dictionary = SceneRouter.go_lair_dungeon(_selected_id)
	if not bool(result.get("ok", false)):
		if GameState:
			GameState.emit_message(str(result.get("reason", tr("WORLD_YOU_CANT_ENTER"))), true)
		_status_label.text = str(result.get("reason", tr("COMMON_COULDNT_ENTER")))


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		if _party_menu != null:
			_close_party_menu()
		elif _guild_overlay != null and is_instance_valid(_guild_overlay) and _guild_overlay.visible:
			_close_guild_info()
		else:
			_return_home()
		get_viewport().set_input_as_handled()
