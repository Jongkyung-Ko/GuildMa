extends CanvasLayer

## Expanded hunting maze map. Move only along real connections; blocked while fighting.

const I18n = preload("res://scripts/core/i18n.gd")

signal closed
signal travel_requested(room_id: String)

var _root: Control
var _map_view: Control
var _detail: VBoxContainer
var _move_btn: Button
var _msg: Label
var _selected: String = ""
var _hover: String = ""
var _progress: Label
var _shown := []
var _combat_active: bool = true
var _node_rects: Dictionary = {}  # room_id -> Rect2 in map_view local


func setup(combat_active: bool) -> void:
	_combat_active = combat_active
	_build()
	_selected = str(GameState.get_active_hunt_map().get("current_room_id", ""))
	_refresh_detail()
	if _map_view:
		_map_view.queue_redraw()


func set_combat_active(active: bool) -> void:
	## Called every frame. Build the text again only when something changed.
	var map := GameState.get_active_hunt_map()
	var found := HuntMapPainter.found_rooms(map)
	var cleared := found.values().filter(func(room): return bool(room.get("cleared", false))).size()
	var now := [active, map.get("current_room_id", ""), found.size(), cleared]
	if now == _shown:
		return
	_shown = now
	_combat_active = active
	_refresh_detail()
	# Victory/clear while modal is open must redraw node colors (movable / cleared).
	if _map_view and is_instance_valid(_map_view):
		_map_view.queue_redraw()


func _build() -> void:
	layer = 40
	_root = Control.new()
	_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_root.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(_root)

	var dim := ColorRect.new()
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	dim.color = Color(0, 0, 0, 0.6)
	dim.gui_input.connect(func(ev):
		if ev is InputEventMouseButton and ev.pressed and ev.button_index == MOUSE_BUTTON_LEFT:
			_close()
	)
	_root.add_child(dim)

	var big := UIStyle.is_big_text()
	var panel := PanelContainer.new()
	panel.name = "Window"
	panel.set_anchors_preset(Control.PRESET_VCENTER_WIDE)
	panel.anchor_left = 0.5
	panel.anchor_right = 0.5
	panel.anchor_top = 0.0
	panel.anchor_bottom = 1.0
	var width := minf(1020.0, _root.get_viewport_rect().size.x - 32.0)
	panel.offset_left = -width * 0.5
	panel.offset_right = width * 0.5
	panel.offset_top = 74 ## Below the top bar.
	panel.offset_bottom = -14
	var style := UIStyle.window_style()
	style.content_margin_left = 24
	style.content_margin_right = 24
	style.content_margin_top = 14
	style.content_margin_bottom = 16
	panel.add_theme_stylebox_override("panel", style)
	_root.add_child(panel)

	var outer := VBoxContainer.new()
	outer.add_theme_constant_override("separation", 10)
	panel.add_child(outer)

	var map := GameState.get_active_hunt_map()
	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 14)
	outer.add_child(head)
	var title := UIStyle.label(I18n.t(str(map.get("hunt_name", tr("COMMON_HUNTING_GROUND")))), 28 if big else 24, UIStyle.GOLD_BRIGHT)
	title.add_theme_font_override("font", UIStyle.ui_font_bold)
	head.add_child(title)
	_progress = UIStyle.label("", 16 if big else 14, UIStyle.TEXT_DIM)
	_progress.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_progress.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_progress.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	head.add_child(_progress)
	outer.add_child(UIStyle.hairline(0.55))

	var body := HBoxContainer.new()
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body.add_theme_constant_override("separation", 14)
	outer.add_child(body)

	## The field picture lies behind the map, dark and soft.
	var stage := PanelContainer.new()
	stage.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	stage.size_flags_vertical = Control.SIZE_EXPAND_FILL
	stage.clip_contents = true
	stage.add_theme_stylebox_override("panel", _card(Color(0.03, 0.04, 0.06), 1))
	body.add_child(stage)
	var ground := TextureRect.new()
	UIStyle.apply_cover_texture(ground, UIStyle.blurred(CombatFieldBounds.BG_PATH))
	ground.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	ground.modulate = Color(0.40, 0.44, 0.52)
	ground.mouse_filter = Control.MOUSE_FILTER_IGNORE
	stage.add_child(ground)
	_map_view = Control.new()
	_map_view.name = "MapView"
	_map_view.mouse_filter = Control.MOUSE_FILTER_STOP
	_map_view.draw.connect(_draw_map)
	_map_view.gui_input.connect(_on_map_input)
	_map_view.mouse_exited.connect(func(): _set_hover(""))
	stage.add_child(_map_view)

	var side := VBoxContainer.new()
	side.custom_minimum_size.x = 268
	side.add_theme_constant_override("separation", 10)
	body.add_child(side)
	var info := PanelContainer.new()
	info.size_flags_vertical = Control.SIZE_EXPAND_FILL
	info.add_theme_stylebox_override("panel", _card(Color(UIStyle.GOLD, 0.07), 14))
	side.add_child(info)
	_detail = VBoxContainer.new()
	_detail.add_theme_constant_override("separation", 6)
	info.add_child(_detail)

	var legend_card := PanelContainer.new()
	legend_card.add_theme_stylebox_override("panel", _card(Color(UIStyle.TEXT_DIM, 0.05), 12))
	side.add_child(legend_card)
	var legend := GridContainer.new()
	legend.columns = 2
	legend.add_theme_constant_override("h_separation", 8)
	legend.add_theme_constant_override("v_separation", 6)
	legend_card.add_child(legend)
	legend.add_child(_legend_item(HuntMapPainter.CURRENT, tr("MAP_YOU_ARE_HERE")))
	legend.add_child(_legend_item(HuntMapPainter.CLEARED, tr("MAP_CLEARED_ROOM")))
	legend.add_child(_legend_item(HuntMapPainter.OPEN, tr("MAP_FOUND_NOT_CLEARED")))
	legend.add_child(_legend_item(HuntMapPainter.BOSS, tr("COMMON_BOSS_ROOM")))
	legend.add_child(_legend_item(HuntMapPainter.OPEN, tr("MAP_CAN_MOVE"), true))

	var actions := HBoxContainer.new()
	actions.add_theme_constant_override("separation", 10)
	outer.add_child(actions)
	_msg = UIStyle.label("", 16 if big else 14, UIStyle.TEXT_DIM)
	_msg.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_msg.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_msg.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	actions.add_child(_msg)
	var close_btn := Button.new()
	close_btn.name = "Close"
	close_btn.text = tr("COMMON_CLOSE")
	close_btn.custom_minimum_size.x = 112
	UIStyle.apply_outlined_button(close_btn, 20 if big else 16, 48 if big else 40, 14)
	close_btn.pressed.connect(_close)
	actions.add_child(close_btn)
	_move_btn = Button.new()
	_move_btn.name = "Move"
	_move_btn.text = tr("MAP_MOVE")
	_move_btn.custom_minimum_size.x = 146 ## Both buttons are as wide as the column above.
	UIStyle.apply_outlined_button(_move_btn, 20 if big else 16, 48 if big else 40, 14)
	UIStyle.fill_outlined_button(_move_btn, true)
	_move_btn.pressed.connect(_on_move)
	actions.add_child(_move_btn)


func _card(fill: Color, margin: float) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = fill
	s.border_color = Color(UIStyle.GOLD, 0.30)
	s.set_border_width_all(UIStyle.outline_width())
	s.set_corner_radius_all(4)
	s.set_content_margin_all(margin)
	return s


func _legend_item(state: String, text: String, movable := false) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 6)
	var icon := Control.new()
	icon.custom_minimum_size = Vector2(22, 22)
	icon.draw.connect(func(): HuntMapPainter.draw_room(icon, icon.size * 0.5, 16.0, state, movable))
	row.add_child(icon)
	row.add_child(UIStyle.label(text, 12, UIStyle.TEXT))
	return row


func _draw_map() -> void:
	_node_rects.clear()
	var map := GameState.get_active_hunt_map()
	var found := HuntMapPainter.found_rooms(map)
	var here := str(map.get("current_room_id", ""))
	## Room for the name tag under the lowest rooms.
	var area := Rect2(Vector2.ZERO, _map_view.size).grow(-10.0)
	area.size.y -= 12.0
	var plan := HuntMapPainter.layout(found, area, 34.0, 92.0)
	var room_size := float(plan.cell) * 0.52
	HuntMapPainter.draw_paths(_map_view, found, plan.centers, maxf(3.0, room_size / 10.0))
	for id in found:
		var at: Vector2 = plan.centers[id]
		var movable := (not _combat_active) and GameState.hunt_can_move_to(id)
		HuntMapPainter.draw_room(_map_view, at, room_size, HuntMapPainter.state_of(found[id], here), movable)
		_node_rects[id] = Rect2(at - Vector2(room_size, room_size) * 0.5, Vector2(room_size, room_size))
	if found.has(_selected):
		HuntMapPainter.draw_pick(_map_view, plan.centers[_selected], room_size * 1.46)
	for id in [here, _selected, _hover]: ## Later tags lie on top.
		if found.has(id):
			_draw_tag(plan.centers[id] + Vector2(0, room_size * 0.80), I18n.t(str(found[id].get("name", ""))), id == here)


func _draw_tag(at: Vector2, text: String, is_here: bool) -> void:
	var font := UIStyle.ui_font_bold
	var width := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, 13).x
	var box := Rect2(at.x - width * 0.5 - 8, at.y, width + 16, 21)
	box.position = box.position.clamp(Vector2(2, 2), (_map_view.size - box.size - Vector2(2, 2)).max(Vector2(2, 2)))
	var s := UIStyle.window_style()
	s.shadow_size = 0
	if is_here:
		s.border_color = UIStyle.GOLD_BRIGHT
	_map_view.draw_style_box(s, box)
	_map_view.draw_string(font, box.position + Vector2(8, 15), text, HORIZONTAL_ALIGNMENT_LEFT, -1, 13, UIStyle.GOLD_BRIGHT if is_here else UIStyle.TEXT)


func _set_hover(id: String) -> void:
	if id == _hover:
		return
	_hover = id
	_map_view.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND if id != "" else Control.CURSOR_ARROW
	_map_view.queue_redraw()


func _room_at(point: Vector2) -> String:
	for id in _node_rects:
		if (_node_rects[id] as Rect2).grow(6.0).has_point(point):
			return str(id)
	return ""


func _on_map_input(ev: InputEvent) -> void:
	if ev is InputEventMouseMotion:
		_set_hover(_room_at(ev.position))
	elif ev is InputEventMouseButton and ev.pressed and ev.button_index == MOUSE_BUTTON_LEFT:
		var id := _room_at(ev.position)
		if id != "":
			_selected = id
			_refresh_detail()
			_map_view.queue_redraw()


func _refresh_detail() -> void:
	for c in _detail.get_children():
		_detail.remove_child(c)
		c.queue_free()
	var map := GameState.get_active_hunt_map()
	var found := HuntMapPainter.found_rooms(map)
	var cleared := found.values().filter(func(room): return bool(room.get("cleared", false))).size()
	_progress.text = tr("MAP_PROGRESS") % [cleared, found.size()]
	if not found.has(_selected):
		_detail.add_child(UIStyle.label(tr("MAP_CHOOSE_A_ROOM"), 14, UIStyle.TEXT_DIM))
		_move_btn.disabled = true
		return
	var r: Dictionary = found[_selected]
	var cur := str(map.get("current_room_id", ""))
	var state := HuntMapPainter.state_of(r, cur)
	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 10)
	_detail.add_child(head)
	var icon := Control.new()
	icon.custom_minimum_size = Vector2(38, 38)
	icon.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	icon.draw.connect(func(): HuntMapPainter.draw_room(icon, icon.size * 0.5, 30.0, state))
	head.add_child(icon)
	var names := VBoxContainer.new()
	names.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	names.add_theme_constant_override("separation", 0)
	head.add_child(names)
	var title := _wrapped(I18n.t(str(r.get("name", _selected))), 18, UIStyle.GOLD_BRIGHT)
	title.add_theme_font_override("font", UIStyle.ui_font_bold)
	names.add_child(title)
	var badge: String = {
		HuntMapPainter.CURRENT: "MAP_YOU_ARE_HERE", HuntMapPainter.CLEARED: "MAP_CLEARED_ROOM",
		HuntMapPainter.BOSS: "COMMON_BOSS_ROOM", HuntMapPainter.OPEN: "MAP_FOUND_NOT_CLEARED",
	}[state]
	names.add_child(UIStyle.label(tr(badge), 13, HuntMapPainter.LOOKS[state][1]))
	_detail.add_child(UIStyle.hairline(0.25))

	_detail.add_child(_wrapped(tr("MAP_TYPE") % I18n.t(str(r.get("area_type", r.get("room_type", "")))), 14, UIStyle.TEXT))
	_detail.add_child(_wrapped(tr("MAP_RECOMMENDED_LV") % int(r.get("rec_level", 1)), 14, UIStyle.TEXT))
	var counts := {}
	for m in r.get("monsters", []):
		var monster := I18n.t(_monster_label(str(m)))
		counts[monster] = int(counts.get(monster, 0)) + 1
	var parts := PackedStringArray()
	for monster in counts:
		var part: String = "%s ×%d" % [monster, counts[monster]] if counts[monster] > 1 else monster
		parts.append(part)
	_detail.add_child(_wrapped(tr("MAP_MONSTERS") % (("\n   " if parts.size() > 1 else "") + "\n   ".join(parts) if not parts.is_empty() else "—"), 14, UIStyle.TEXT))
	var cons: Dictionary = r.get("connected_rooms", {})
	var exits := PackedStringArray()
	for d in MazeGenerator.DIRS:
		if cons.get(d, null) != null:
			exits.append(_dir_label(str(d)))
	_detail.add_child(_wrapped(tr("MAP_EXITS") % [", ".join(exits) if not exits.is_empty() else tr("MAP_NONE")], 14, UIStyle.TEXT))
	if bool(r.get("boss_flag", false)) or str(r.get("boss_kind", "")) == MazeGenerator.BOSS_KIND_HUNT_GOAL:
		_detail.add_child(_wrapped(tr("MAP_MAZE_TARGET_BOSS_HUNT"), 14, UIStyle.DANGER))

	var can := GameState.hunt_can_move_to(_selected)
	_move_btn.disabled = _combat_active or _selected == cur or not can
	if _combat_active:
		_say(tr("MAP_YOU_CANT_MOVE_DURING_BATTLE_MOVE"), UIStyle.DANGER)
	elif _selected == cur:
		_say("%s  %s" % [tr("MAP_YOU_ARE_HERE_2"), tr("MAP_CHOOSE_A_ROOM")], UIStyle.TEXT_DIM)
	elif can:
		_say(tr("MAP_YOU_CAN_MOVE_TO_THIS_ROOM"), UIStyle.OK)
	else:
		_say(tr("MAP_THIS_ROOM_ISNT_DIRECTLY_CONNECTED"), UIStyle.TEXT_DIM)


func _wrapped(text: String, font_size: int, color: Color) -> Label:
	var l := UIStyle.label(text, font_size, color)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	return l


func _say(text: String, color: Color) -> void:
	_msg.text = text
	_msg.add_theme_color_override("font_color", color)


func _on_move() -> void:
	if _combat_active:
		_say(tr("COMMON_YOU_CAN_MOVE_AFTER_THE_BATTLE"), UIStyle.DANGER)
		return
	if not GameState.hunt_can_move_to(_selected):
		_refresh_detail()
		return
	travel_requested.emit(_selected)


func _dir_label(d: String) -> String:
	match d:
		"N":
			return tr("COMMON_NORTH")
		"E":
			return tr("COMMON_EAST")
		"S":
			return tr("COMMON_SOUTH")
		"W":
			return tr("COMMON_WEST")
		_:
			return d


func _monster_label(id: String) -> String:
	match id:
		"wolf":
			return tr("MAP_WOLF")
		"slime":
			return tr("MAP_SLIME")
		"goblin":
			return tr("MAP_GOBLIN")
		_:
			var f := FileAccess.open("res://data/combat/enemies.json", FileAccess.READ)
			if f:
				var data = JSON.parse_string(f.get_as_text())
				if typeof(data) == TYPE_DICTIONARY:
					for e in data.get("enemies", []):
						if str(e.get("id", "")) == id:
							return str(e.get("name", id))
			return id


func _close() -> void:
	closed.emit()
	queue_free()
