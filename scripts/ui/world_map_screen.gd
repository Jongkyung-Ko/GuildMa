extends Control

## World map: painted continent + data-driven village/castle/lair markers.
## Each village enters one hunt and one dungeon (data/world/village_boss_links.json).
## Geographic difficulty: Central → North → South (design villages 1–3 / 4–6 / 7–9).
## Levels follow GuildMaster_Member_Monster_Stats_v1.2.md §4 (hunt) and §5.2 (dungeon boss).

const MARKERS_PATH := "res://data/world/world_map_markers.json"
const BG_PATH := "res://assets/backgrounds/world_map_background.jpg"
const PartyMemberInfoPanelScript = preload("res://scripts/ui/party_member_info_panel.gd")
## Design plate matches map art aspect (1024×576) scaled into 1280×720 shell.
const MAP_DESIGN := Vector2(1280, 720)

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
var _expedition_btn: Button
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
var _world_id: String = "human"
var _world_title: Label
var _bg_path: String = BG_PATH


func _ready() -> void:
	_load_markers()
	_build_ui()
	resized.connect(_layout_map)
	call_deferred("_layout_map")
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


func _build_ui() -> void:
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
	var map_tex: Texture2D = null
	if ResourceLoader.exists(_bg_path) or FileAccess.file_exists(_bg_path):
		map_tex = load(_bg_path) as Texture2D
	UIStyle.apply_cover_texture(_bg, map_tex)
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
	var world_name := "인간의 세계"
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
	if _bg != null and (ResourceLoader.exists(_bg_path) or FileAccess.file_exists(_bg_path)):
		UIStyle.apply_cover_texture(_bg, load(_bg_path) as Texture2D)
	for m in _markers:
		if typeof(m) != TYPE_DICTIONARY:
			continue
		_add_marker(_map_host, m)


func _build_top_bar() -> void:
	var top := UIStyle.make_panel()
	top.set_anchors_preset(PRESET_TOP_WIDE)
	top.offset_left = 10
	top.offset_right = -10
	top.offset_top = 8
	top.offset_bottom = 64
	add_child(top)

	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 14)
	top.add_child(row)

	_world_title = UIStyle.label("세계 지도", 20, UIStyle.GOLD_BRIGHT)
	row.add_child(_world_title)
	row.add_child(UIStyle.label("마을 클릭 시 입장 · 칼 표시는 길드전", 13, UIStyle.TEXT_DIM))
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
			UIStyle.apply_button(btn)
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
	home_btn.text = "출발 마을로"
	UIStyle.apply_button(home_btn)
	home_btn.pressed.connect(_return_home)
	row.add_child(home_btn)

	var back_btn := Button.new()
	back_btn.text = "마을로 돌아가기"
	UIStyle.apply_button(back_btn)
	back_btn.pressed.connect(_return_home)
	row.add_child(back_btn)


func _build_select_panel() -> void:
	_panel = UIStyle.make_panel()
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

	box.add_child(UIStyle.label("선택 정보", 14, UIStyle.TEXT_DIM))
	_panel_title = UIStyle.label("—", 22, UIStyle.GOLD_BRIGHT)
	_panel_title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	box.add_child(_panel_title)
	_panel_region = UIStyle.label("", 14, UIStyle.TEXT)
	box.add_child(_panel_region)
	_panel_kind = UIStyle.label("", 13, UIStyle.TEXT_DIM)
	_panel_kind.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	box.add_child(_panel_kind)

	var sep := ColorRect.new()
	sep.color = Color(0.82, 0.68, 0.32, 0.35)
	sep.custom_minimum_size = Vector2(0, 2)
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
		"마을 마커를 클릭하면 그 마을로 이동합니다. 사냥터·던전은 현재 머물고 있는 마을의 것만 입장할 수 있습니다.",
		12,
		UIStyle.TEXT_DIM
	)
	_status_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_status_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_status_label.clip_text = true
	_status_label.max_lines_visible = 2
	## Keep the action hint outside the scroll so short landscape windows do not clip it.
	box.add_child(_status_label)

	_party_btn = Button.new()
	_party_btn.text = "군주파티"
	_party_btn.custom_minimum_size = Vector2(0, 36)
	UIStyle.apply_button(_party_btn)
	_party_btn.pressed.connect(_cycle_expedition_party)
	box.add_child(_party_btn)

	_expedition_btn = Button.new()
	_expedition_btn.text = "사냥터 입장"
	_expedition_btn.custom_minimum_size = Vector2(0, 36)
	UIStyle.apply_button(_expedition_btn)
	_expedition_btn.pressed.connect(_start_hunt)
	box.add_child(_expedition_btn)

	_dungeon_btn = Button.new()
	_dungeon_btn.text = "던전 입장"
	_dungeon_btn.custom_minimum_size = Vector2(0, 36)
	UIStyle.apply_button(_dungeon_btn)
	_dungeon_btn.pressed.connect(_start_dungeon)
	box.add_child(_dungeon_btn)

	_town_btn = Button.new()
	_town_btn.text = "마을 풍경"
	_town_btn.custom_minimum_size = Vector2(0, 36)
	UIStyle.apply_button(_town_btn)
	_town_btn.pressed.connect(_open_village_town)
	box.add_child(_town_btn)

	_siege_btn = Button.new()
	_siege_btn.text = "공성전 입장"
	_siege_btn.custom_minimum_size = Vector2(0, 42)
	UIStyle.apply_button(_siege_btn)
	_siege_btn.pressed.connect(_enter_siege)
	box.add_child(_siege_btn)

	_guildwar_btn = Button.new()
	_guildwar_btn.name = "GuildwarBtn"
	_guildwar_btn.text = "길드전 도전"
	_guildwar_btn.custom_minimum_size = Vector2(0, 42)
	_guildwar_btn.visible = false
	UIStyle.apply_button(_guildwar_btn)
	_guildwar_btn.pressed.connect(func(): SceneRouter.go_guildwar(_selected_id))
	box.add_child(_guildwar_btn)

	_guild_btn = Button.new()
	_guild_btn.name = "GuildInfoBtn"
	_guild_btn.text = "길드 정보"
	_guild_btn.custom_minimum_size = Vector2(0, 42)
	UIStyle.apply_button(_guild_btn)
	_guild_btn.pressed.connect(_open_guild_info)
	box.add_child(_guild_btn)

	_travel_btn = Button.new()
	_travel_btn.text = "출발 마을로 돌아가기"
	_travel_btn.custom_minimum_size = Vector2(0, 42)
	UIStyle.apply_button(_travel_btn)
	_travel_btn.pressed.connect(_return_home)
	box.add_child(_travel_btn)


func _add_marker(host: Node, m: Dictionary) -> void:
	var mid := str(m.get("id", ""))
	if mid == "":
		return
	var kind := str(m.get("kind", "village"))
	var is_castle := kind == "castle"
	var is_lair := kind == "lair"
	var is_home := bool(m.get("is_home", false)) or mid == _home_id
	var locked := kind == "village" and _is_locked(mid)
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
		if GameState != null and GameState.player_owns_castle(mid):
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
	plate.add_theme_stylebox_override("panel", style)
	root.add_child(plate)

	var glyph := Label.new()
	glyph.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	glyph.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	glyph.set_anchors_preset(PRESET_FULL_RECT)
	glyph.text = "성" if is_castle else ("화" if is_lair else ("홈" if is_home else "촌"))
	glyph.add_theme_color_override("font_color", Color(1, 0.96, 0.88))
	glyph.mouse_filter = Control.MOUSE_FILTER_IGNORE
	UIStyle.apply_font(glyph, 13 if (is_castle or is_lair) else 12)
	root.add_child(glyph)
	if locked:
		glyph.text = ""
		var swords := TextureRect.new()
		swords.name = "GuildwarMark"
		swords.texture = load("res://assets/icons/stat/stat_atk.png")
		swords.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		swords.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		swords.mouse_filter = Control.MOUSE_FILTER_IGNORE
		swords.position = Vector2(8, 8)
		swords.size = hit - Vector2(16, 16)
		root.add_child(swords)

	var name_ko := str(m.get("name_ko", m.get("name", mid)))
	var tag := UIStyle.label(name_ko, 14 if is_lair else 12, UIStyle.GOLD_BRIGHT)
	var label_off := Vector2(-10, -18)
	var raw_off = m.get("label_offset", [])
	if typeof(raw_off) == TYPE_ARRAY and raw_off.size() >= 2:
		label_off = Vector2(float(raw_off[0]), float(raw_off[1]))
	tag.position = label_off
	tag.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if is_lair:
		var backing := ColorRect.new()
		backing.name = "NameBacking"
		backing.color = Color(0.05, 0.04, 0.03, 0.78)
		backing.mouse_filter = Control.MOUSE_FILTER_IGNORE
		backing.position = label_off + Vector2(-4, -2)
		backing.size = Vector2(76, 22)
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

	var btn := Button.new()
	btn.flat = true
	btn.set_anchors_preset(PRESET_FULL_RECT)
	btn.modulate = Color(1, 1, 1, 0)
	btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	if is_castle or is_lair:
		btn.tooltip_text = name_ko
	elif locked:
		btn.tooltip_text = "%s — 길드전 승리 후 입장" % name_ko
	else:
		btn.tooltip_text = "%s — 클릭하면 들어갑니다" % name_ko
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
	if _expedition_btn:
		_expedition_btn.custom_minimum_size = Vector2(0, village_h)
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
		_panel_body.text = "마커 데이터를 찾을 수 없습니다."
		_panel_bosses.text = ""
		return

	var name_ko := str(m.get("name_ko", m.get("name", mid)))
	var name_en := str(m.get("name", mid))
	_panel_title.text = "%s  (%s)" % [name_ko, name_en]
	_panel_region.text = str(m.get("region_name_ko", m.get("region_name", "")))
	var kind := str(m.get("kind", "village"))
	var is_home := bool(m.get("is_home", false)) or mid == _home_id
	if kind == "castle":
		if GameState != null and GameState.player_owns_castle(mid):
			_panel_kind.text = "성채 · %s 길드 점령" % GameState.guild_name
		else:
			var gname := GameState.get_occupying_guild_name(mid) if GameState else ""
			var lord: Dictionary = GameState.get_occupying_lord(mid) if GameState else {}
			if gname != "":
				_panel_kind.text = "성채 · 점령 길드 %s · 군주 %s" % [gname, str(lord.get("name", "—"))]
			else:
				_panel_kind.text = "성채 · Castle"
	elif kind == "lair":
		_panel_kind.text = "둥지 · 지하 7층"
	elif _is_locked(mid):
		_panel_kind.text = "마을 · 길드전 승리 후 입장"
	elif is_home:
		_panel_kind.text = "출발 마을 · Home Town"
	else:
		_panel_kind.text = "마을 · Village"
	_panel_body.text = str(m.get("blurb", ""))

	var bosses = m.get("bosses", [])
	var summary: Dictionary = {}
	if GameState and kind == "village":
		summary = GameState.village_content_summary(mid)
	if typeof(bosses) == TYPE_ARRAY and bosses.size() > 0:
		var lines: PackedStringArray = PackedStringArray()
		lines.append(_castle_village_levels(str(m.get("region", ""))))
		lines.append("")
		lines.append("관련 보스")
		for b in bosses:
			if typeof(b) != TYPE_DICTIONARY:
				continue
			lines.append("· %s (%s)" % [str(b.get("name_ko", "")), str(b.get("name", ""))])
		_panel_bosses.text = "\n".join(lines)
	elif kind == "lair":
		var bid := str(m.get("boss_id", ""))
		var mid_id := str(m.get("mid_boss_id", ""))
		var bdef: Dictionary = GameState.get_boss_def(bid) if GameState else {}
		var mdef: Dictionary = GameState.get_boss_def(mid_id) if GameState and mid_id != "" else {}
		var ddef: Dictionary = GameState.get_dungeon_def(str(m.get("dungeon_id", ""))) if GameState else {}
		_panel_bosses.text = "%s\n4층 %s  Lv.99\n7층 %s  Lv.100\n권장 레벨 %d–%d" % [
			str(ddef.get("name", "남부화산 지하")),
			str(mdef.get("name", mid_id)),
			str(bdef.get("name", bid)),
			int(ddef.get("rec_level", 97)),
			int(ddef.get("rec_level_max", 100)),
		]
	elif bool(summary.get("ok", false)):
		var bid := str(summary.get("boss_id", ""))
		var bdef: Dictionary = GameState.get_boss_def(bid) if GameState else {}
		var bname := str(bdef.get("name", bid))
		_panel_bosses.text = "설계 마을 %d · 보스 %s\n사냥터 %s  Lv.%d–%d\n던전 %s  보스 Lv.%d" % [
			int(summary.get("design_village", 0)),
			bname,
			str(summary.get("hunt_name", "")),
			int(summary.get("hunt_level_min", 0)),
			int(summary.get("hunt_level_max", 0)),
			str(summary.get("dungeon_name", "")),
			int(summary.get("dungeon_level", 0)),
		]
	else:
		_panel_bosses.text = ""

	_travel_btn.text = "출발 마을로 돌아가기"
	_travel_btn.disabled = false

	var current_vid := str(get_tree().root.get_meta("village_town_id", _home_id))
	var debug_on := GameState != null and GameState.is_debug_mode()
	var is_local := mid == current_vid or debug_on
	var has_content := kind == "village" and bool(summary.get("ok", false)) and (bool(summary.get("open", false)) or debug_on)
	var locked := kind == "village" and _is_locked(mid)
	var can_enter := has_content and is_local and not locked
	var lair_gate: Dictionary = {}
	var can_lair := false
	if kind == "lair" and GameState:
		lair_gate = GameState.can_enter_lair(mid)
		can_lair = bool(lair_gate.get("ok", false))
	_party_btn.visible = (kind == "village" and not locked) or kind == "lair"
	_party_btn.text = GameState.expedition_party_caption() if GameState else "군주파티"
	_expedition_btn.visible = kind == "village" and not locked
	_dungeon_btn.visible = (kind == "village" and not locked) or kind == "lair"
	_town_btn.visible = kind == "village" and not locked
	_town_btn.disabled = kind != "village"
	_guildwar_btn.visible = locked
	if locked:
		_guildwar_btn.text = "길드전 도전  상대 Lv.%d" % GuildwarSetup.opponent_level(GameState, mid)
	_expedition_btn.disabled = not can_enter
	_dungeon_btn.disabled = not (can_enter or can_lair)
	var home_castle_id := _affiliated_castle_id(current_vid)
	var owned_castle := kind == "castle" and GameState != null and GameState.player_owns_castle(mid)
	var can_siege := kind == "castle" and not owned_castle and (mid == home_castle_id or debug_on)
	_siege_btn.visible = kind == "castle"
	_siege_btn.disabled = not can_siege and not owned_castle
	_guild_btn.visible = kind == "castle"
	_guild_btn.disabled = kind != "castle"
	if owned_castle:
		_siege_btn.text = "성 입장"
		_siege_btn.disabled = false
	elif can_siege:
		_siege_btn.text = "공성전 입장"
	elif kind == "castle":
		_siege_btn.text = "공성전 (소속 성만)"
	if locked:
		_status_label.text = "길드전에서 이기면 이 마을에 들어갈 수 있습니다."
	elif can_enter:
		_expedition_btn.text = "사냥터 입장  Lv.%d–%d" % [
			int(summary.get("hunt_level_min", 0)),
			int(summary.get("hunt_level_max", 0)),
		]
		_dungeon_btn.text = "던전 입장  보스 Lv.%d" % int(summary.get("dungeon_level", 0))
		if mid == current_vid:
			_status_label.text = "지금 이 마을에 있으므로 사냥터·던전에 입장할 수 있습니다."
		else:
			_status_label.text = "디버그 모드 — 이동 없이 이 마을 사냥터·던전에 입장할 수 있습니다."
	elif kind == "village" and has_content and not is_local:
		_expedition_btn.text = "사냥터 (마을 이동 필요)"
		_dungeon_btn.text = "던전 (마을 이동 필요)"
		_status_label.text = "이 마을의 사냥터·던전은 마을 마커로 그 마을에 들어간 뒤 성문에서 입장하세요."
	elif kind == "village":
		_expedition_btn.text = "사냥터 없음"
		_dungeon_btn.text = "던전 없음"
		_status_label.text = "이 마을의 사냥터·던전 데이터가 없습니다."
	elif owned_castle:
		_status_label.text = "점령한 성 · 성맵 입장" if _short_landscape() else "점령한 성입니다. 성맵에서 길드·시설·회계소를 이용할 수 있습니다."
	elif kind == "castle" and can_siege:
		if mid == home_castle_id:
			_status_label.text = "공성전을 하거나 점령 길드 정보를 볼 수 있습니다."
		else:
			_status_label.text = "디버그 모드 — 이 성에서도 공성전을 진행할 수 있습니다."
	elif kind == "castle":
		_status_label.text = "길드 정보는 볼 수 있습니다. 공성전은 소속 성만 가능합니다."
		if _short_landscape():
			_status_label.text = "길드 정보 가능 · 공성전은 소속 성만"
	elif kind == "lair" and can_lair:
		_dungeon_btn.text = "던전 입장  마왕 Lv.100"
		_status_label.text = "남부화산 지하 7층으로 들어갑니다. 최초 격파 보상이 큽니다."
		if _short_landscape():
			_status_label.text = "지하 7층 · 최초 격파 보상"
	elif kind == "lair":
		_dungeon_btn.text = "던전 입장 불가"
		_status_label.text = str(lair_gate.get("reason", "아직 입장할 수 없습니다."))
	else:
		_status_label.text = "마을을 선택하세요."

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
		if plate == null:
			continue
		if idk == mid:
			plate.modulate = Color(1.35, 1.22, 0.9, 1)
		else:
			plate.modulate = Color(1, 1, 1, 1)


func _on_marker_pressed(mid: String, kind: String) -> void:
	if AudioManager:
		AudioManager.play_ui_click()
	if kind == "village" and not _is_locked(mid):
		SceneRouter.go_village_town(mid)
		return
	if kind == "castle" and GameState != null and GameState.player_owns_castle(mid):
		SceneRouter.go_castle_town(mid)
		return
	if kind == "castle" or kind == "lair":
		## Stay on the map. Unowned castle opens siege actions; lair opens the dungeon button.
		_select_marker(mid)
		return
	_select_marker(mid)


func _is_locked(village_id: String) -> bool:
	return GameState != null and not GameState.is_village_open(village_id)


func _affiliated_castle_id(village_id: String) -> String:
	var village := _find_marker(village_id)
	var region := str(village.get("region", ""))
	if region == "":
		return ""
	for marker in _markers:
		if typeof(marker) != TYPE_DICTIONARY:
			continue
		if str(marker.get("kind", "")) != "castle":
			continue
		if str(marker.get("region", "")) == region:
			return str(marker.get("id", ""))
	return ""


func _enter_siege() -> void:
	if AudioManager:
		AudioManager.play_ui_click()
	var current_vid := str(get_tree().root.get_meta("village_town_id", _home_id))
	var castle_id := _selected_id if str(_find_marker(_selected_id).get("kind", "")) == "castle" else _affiliated_castle_id(current_vid)
	var debug_on := GameState != null and GameState.is_debug_mode()
	if castle_id == "" or (not debug_on and castle_id != _affiliated_castle_id(current_vid)):
		_status_label.text = "공성전은 현재 소속 마을의 성에서만 진행합니다."
		if GameState:
			GameState.emit_message("공성전은 현재 소속 마을의 성에서만 진행합니다.", true)
		return
	if GameState != null and GameState.player_owns_castle(castle_id):
		SceneRouter.go_castle_town(castle_id)
		return
	SceneRouter.go_siege(castle_id, current_vid)


func _open_guild_info() -> void:
	if AudioManager:
		AudioManager.play_ui_click()
	var marker := _find_marker(_selected_id)
	if str(marker.get("kind", "")) != "castle":
		return
	_guild_castle_id = _selected_id
	_ensure_guild_overlay()
	_guild_overlay.visible = true
	_guild_overlay.move_to_front()
	var members: Array = GameState.get_occupying_members(_guild_castle_id) if GameState else []
	var gname := GameState.get_occupying_guild_name(_guild_castle_id) if GameState else "길드"
	_guild_info.call("setup_external", members, "", true, true, "%s 길드원" % gname)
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
	if str(marker.get("kind", "")) != "village":
		return
	SceneRouter.go_village_town(_selected_id)


func _castle_village_levels(region: String) -> String:
	var lines: PackedStringArray = PackedStringArray()
	lines.append("소속 마을")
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
			lines.append("· %s" % str(marker.get("name_ko", vid)))
			continue
		if _short_landscape():
			lines.append("· %s" % str(marker.get("name_ko", vid)))
		else:
			lines.append("· %s  사냥 Lv.%d–%d / 던전 Lv.%d" % [
				str(marker.get("name_ko", vid)),
				int(summary.get("hunt_level_min", 0)),
				int(summary.get("hunt_level_max", 0)),
				int(summary.get("dungeon_level", 0)),
			])
	return "\n".join(lines)


func _cycle_expedition_party() -> void:
	if GameState == null:
		return
	GameState.cycle_expedition_party()
	if _selected_id != "":
		_select_marker(_selected_id)


func _start_hunt() -> void:
	_enter_selected("hunt")


func _start_dungeon() -> void:
	_enter_selected("dungeon")


func _enter_selected(kind: String) -> void:
	if AudioManager:
		AudioManager.play_ui_click()
	if _selected_id == "":
		return
	var result: Dictionary = {}
	if kind == "dungeon":
		var marker := _find_marker(_selected_id)
		if str(marker.get("kind", "")) == "lair":
			result = SceneRouter.go_lair_dungeon(_selected_id)
		else:
			result = SceneRouter.go_village_dungeon(_selected_id)
	else:
		result = SceneRouter.go_village_hunt(_selected_id, true)
	if not bool(result.get("ok", false)):
		if GameState:
			GameState.emit_message(str(result.get("reason", "입장할 수 없습니다.")), true)
		_status_label.text = str(result.get("reason", "입장 실패"))


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		if _guild_overlay != null and is_instance_valid(_guild_overlay) and _guild_overlay.visible:
			_close_guild_info()
		else:
			_return_home()
		get_viewport().set_input_as_handled()
