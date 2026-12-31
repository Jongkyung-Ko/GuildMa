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
	dim.color = Color(0, 0, 0, 0.55)
	dim.gui_input.connect(func(ev):
		if ev is InputEventMouseButton and ev.pressed and ev.button_index == MOUSE_BUTTON_LEFT:
			_close()
	)
	_root.add_child(dim)

	var mobile := UIStyle.is_mobile_like() if UIStyle else false
	var panel := PanelContainer.new()
	panel.set_anchors_preset(Control.PRESET_CENTER)
	panel.anchor_left = 0.5
	panel.anchor_right = 0.5
	panel.anchor_top = 0.5
	panel.anchor_bottom = 0.5
	var pw := 920.0 if not mobile else 640.0
	var ph := 560.0 if not mobile else 480.0
	panel.offset_left = -pw * 0.5
	panel.offset_right = pw * 0.5
	panel.offset_top = -ph * 0.5
	panel.offset_bottom = ph * 0.5
	var style := UIStyle.window_style()
	style.content_margin_left = 28
	style.content_margin_right = 28
	style.content_margin_top = 16
	style.content_margin_bottom = 10
	panel.add_theme_stylebox_override("panel", style)
	_root.add_child(panel)

	var outer := VBoxContainer.new()
	outer.add_theme_constant_override("separation", 8)
	panel.add_child(outer)

	var big := UIStyle.is_big_text()
	var title := UIStyle.label(tr("COMMON_MINIMAP"), 28 if big else 24, UIStyle.GOLD_BRIGHT)
	title.add_theme_font_override("font", UIStyle.ui_font_bold)
	outer.add_child(title)
	outer.add_child(UIStyle.hairline(0.55))

	var map := GameState.get_active_hunt_map()
	var sub := UIStyle.label(
		tr("MAP_CHOOSE_A_ROOM_TO_MOVE_TO") % I18n.a(str(map.get("hunt_name", tr("COMMON_HUNTING_GROUND")))),
		13, UIStyle.TEXT_DIM
	)
	outer.add_child(sub)

	var body := HBoxContainer.new()
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body.add_theme_constant_override("separation", 10)
	outer.add_child(body)

	_map_view = Control.new()
	_map_view.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_map_view.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_map_view.custom_minimum_size = Vector2(420, 280)
	_map_view.mouse_filter = Control.MOUSE_FILTER_STOP
	_map_view.draw.connect(_draw_map)
	_map_view.gui_input.connect(_on_map_input)
	body.add_child(_map_view)

	var legend := VBoxContainer.new()
	legend.custom_minimum_size.x = 150
	legend.add_theme_constant_override("separation", 6)
	body.add_child(legend)
	legend.add_child(UIStyle.label(tr("MAP_LEGEND"), 14, UIStyle.TEXT_DIM))
	legend.add_child(_legend_row(UIStyle.GOLD_BRIGHT, tr("MAP_YOU_ARE_HERE")))
	legend.add_child(_legend_row(Color(0.45, 0.7, 0.45), tr("MAP_CLEARED_ROOM")))
	legend.add_child(_legend_row(Color(0.35, 0.65, 0.95), tr("MAP_CAN_MOVE")))
	legend.add_child(_legend_row(Color(0.45, 0.45, 0.5), tr("MAP_FOUND_NOT_CLEARED")))
	legend.add_child(_legend_row(Color(0.95, 0.35, 0.35), tr("COMMON_BOSS_ROOM")))

	outer.add_child(UIStyle.hairline(0.16))
	_detail = VBoxContainer.new()
	_detail.add_theme_constant_override("separation", 4)
	outer.add_child(_detail)
	outer.add_child(UIStyle.hairline(0.16))

	var actions := HBoxContainer.new()
	actions.add_theme_constant_override("separation", 10)
	outer.add_child(actions)
	var row_height := 48 if big else 34
	var close_btn := UIStyle.text_button(tr("COMMON_CLOSE"), 22 if big else 17, row_height)
	close_btn.name = "Close"
	close_btn.custom_minimum_size.x = 110
	UIStyle.add_focus_mark(close_btn)
	close_btn.pressed.connect(_close)
	actions.add_child(close_btn)
	_msg = UIStyle.label("", 16 if big else 13, UIStyle.TEXT_DIM)
	_msg.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_msg.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	actions.add_child(_msg)
	_move_btn = UIStyle.text_button(tr("MAP_MOVE"), 22 if big else 17, row_height)
	_move_btn.custom_minimum_size.x = 110
	_move_btn.alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_move_btn.add_theme_color_override("font_color", UIStyle.GOLD_BRIGHT)
	_move_btn.pressed.connect(_on_move)
	actions.add_child(_move_btn)


func _legend_row(c: Color, text: String) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 6)
	var sw := ColorRect.new()
	sw.custom_minimum_size = Vector2(14, 14)
	sw.color = c
	row.add_child(sw)
	row.add_child(UIStyle.label(text, 12, UIStyle.TEXT))
	return row


func _draw_map() -> void:
	_node_rects.clear()
	var map := GameState.get_active_hunt_map()
	var rooms: Dictionary = map.get("rooms", {})
	var cur := str(map.get("current_room_id", ""))
	var sz := _map_view.size
	_map_view.draw_rect(Rect2(Vector2.ZERO, sz), Color(UIStyle.TEXT_DIM, 0.05), true)
	_map_view.draw_rect(Rect2(Vector2.ZERO, sz), Color(UIStyle.GOLD, 0.25), false, 1.2)

	var min_x := 999
	var min_y := 999
	var max_x := -999
	var max_y := -999
	var visible: Array = []
	for rid in rooms.keys():
		var r: Dictionary = rooms[rid]
		if not bool(r.get("discovered", false)):
			continue
		var p: Array = r.get("position", [0, 0])
		min_x = mini(min_x, int(p[0]))
		min_y = mini(min_y, int(p[1]))
		max_x = maxi(max_x, int(p[0]))
		max_y = maxi(max_y, int(p[1]))
		visible.append(r)
	if visible.is_empty():
		return

	var cols := maxi(1, max_x - min_x + 1)
	var rows := maxi(1, max_y - min_y + 1)
	var pad := 28.0
	var cell := minf((sz.x - pad * 2.0) / float(cols), (sz.y - pad * 2.0) / float(rows))
	cell = clampf(cell, 36.0, 64.0)
	var ox := pad + (sz.x - pad * 2.0 - cell * cols) * 0.5
	var oy := pad + (sz.y - pad * 2.0 - cell * rows) * 0.5

	for r in visible:
		var p: Array = r.get("position", [0, 0])
		var ax := ox + (float(int(p[0]) - min_x) + 0.5) * cell
		var ay := oy + (float(int(p[1]) - min_y) + 0.5) * cell
		var cons: Dictionary = r.get("connected_rooms", {})
		for d in MazeGenerator.DIRS:
			var o = cons.get(d, null)
			if o == null:
				continue
			var oid := str(o)
			if not rooms.has(oid) or not bool(rooms[oid].get("discovered", false)):
				continue
			if oid < str(r.get("room_id")):
				continue
			var op: Array = rooms[oid].get("position", [0, 0])
			var bx := ox + (float(int(op[0]) - min_x) + 0.5) * cell
			var by := oy + (float(int(op[1]) - min_y) + 0.5) * cell
			_map_view.draw_line(Vector2(ax, ay), Vector2(bx, by), Color(0.62, 0.55, 0.35, 0.9), 3.0)

	for r in visible:
		var p: Array = r.get("position", [0, 0])
		var cx := ox + (float(int(p[0]) - min_x) + 0.5) * cell
		var cy := oy + (float(int(p[1]) - min_y) + 0.5) * cell
		var rid := str(r.get("room_id"))
		var cleared := bool(r.get("cleared", false))
		var boss := bool(r.get("boss_flag", false))
		var is_cur := rid == cur
		var can_move := (not _combat_active) and GameState.hunt_can_move_to(rid)
		var col := Color(0.22, 0.24, 0.3, 0.95)
		var border := Color(0.5, 0.5, 0.55)
		if boss:
			col = Color(0.42, 0.12, 0.12, 0.95)
			border = Color(0.95, 0.35, 0.35)
		elif cleared:
			col = Color(0.16, 0.22, 0.16, 0.95)
			border = Color(0.45, 0.75, 0.45)
		elif not cleared:
			border = Color(0.55, 0.55, 0.6)
		if can_move:
			border = Color(0.35, 0.7, 0.95)
			col = Color(0.15, 0.22, 0.32, 0.95)
		if is_cur:
			border = UIStyle.GOLD_BRIGHT
			col = Color(0.35, 0.28, 0.1, 0.98)
		if rid == _selected:
			border = Color(0.4, 0.85, 1.0)
		var ns := 22.0
		var rect := Rect2(cx - ns * 0.5, cy - ns * 0.5, ns, ns)
		_map_view.draw_rect(rect, col, true)
		_map_view.draw_rect(rect, border, false, 2.0 if rid == _selected or is_cur else 1.2)
		_node_rects[rid] = rect
		if cleared:
			_map_view.draw_line(Vector2(cx - 5, cy), Vector2(cx - 1, cy + 4), Color(0.7, 1.0, 0.7), 2.0)
			_map_view.draw_line(Vector2(cx - 1, cy + 4), Vector2(cx + 5, cy - 4), Color(0.7, 1.0, 0.7), 2.0)
		elif boss:
			_map_view.draw_circle(Vector2(cx, cy), 4.0, Color(0.95, 0.35, 0.35))
			_map_view.draw_circle(Vector2(cx, cy), 1.6, Color(0.15, 0.05, 0.05))


func _on_map_input(ev: InputEvent) -> void:
	if ev is InputEventMouseButton and ev.pressed and ev.button_index == MOUSE_BUTTON_LEFT:
		var local: Vector2 = ev.position
		for rid in _node_rects.keys():
			var r: Rect2 = _node_rects[rid]
			if r.grow(6.0).has_point(local):
				_selected = str(rid)
				_refresh_detail()
				_map_view.queue_redraw()
				return


func _refresh_detail() -> void:
	while _detail.get_child_count() > 0:
		var c := _detail.get_child(0)
		_detail.remove_child(c)
		c.queue_free()
	var map := GameState.get_active_hunt_map()
	var rooms: Dictionary = map.get("rooms", {})
	if _selected == "" or not rooms.has(_selected):
		_detail.add_child(UIStyle.label(tr("MAP_CHOOSE_A_ROOM"), 14, UIStyle.TEXT_DIM))
		_move_btn.disabled = true
		return
	var r: Dictionary = rooms[_selected]
	_detail.add_child(UIStyle.label(str(r.get("name", _selected)), 16, UIStyle.GOLD_BRIGHT))
	_detail.add_child(UIStyle.label(tr("MAP_TYPE") % I18n.a(str(r.get("area_type", r.get("room_type", "")))), 13, UIStyle.TEXT))
	_detail.add_child(UIStyle.label(tr("MAP_RECOMMENDED_LV") % int(r.get("rec_level", 1)), 13, UIStyle.TEXT))
	var mons: Array = r.get("monsters", [])
	var mparts: PackedStringArray = PackedStringArray()
	for m in mons:
		mparts.append(_monster_label(str(m)))
	var mtxt := ", ".join(mparts) if mparts.size() > 0 else "—"
	_detail.add_child(UIStyle.label(tr("MAP_MONSTERS") % I18n.a(mtxt), 13, UIStyle.TEXT_DIM))
	if bool(r.get("boss_flag", false)) or str(r.get("boss_kind", "")) == MazeGenerator.BOSS_KIND_HUNT_GOAL:
		_detail.add_child(UIStyle.label(tr("MAP_MAZE_TARGET_BOSS_HUNT"), 13, UIStyle.DANGER))
	var cons: Dictionary = r.get("connected_rooms", {})
	var exits: PackedStringArray = PackedStringArray()
	for d in MazeGenerator.DIRS:
		if cons.get(d, null) != null:
			exits.append(_dir_label(str(d)))
	_detail.add_child(UIStyle.label(tr("MAP_EXITS") % [", ".join(exits) if exits.size() > 0 else tr("MAP_NONE")], 12, UIStyle.TEXT_DIM))

	var cur := str(map.get("current_room_id", ""))
	var can := GameState.hunt_can_move_to(_selected)
	if _combat_active:
		_move_btn.disabled = true
		_msg.text = tr("MAP_YOU_CANT_MOVE_DURING_BATTLE_MOVE")
		_msg.add_theme_color_override("font_color", UIStyle.DANGER)
	elif _selected == cur:
		_move_btn.disabled = true
		_msg.text = tr("MAP_YOU_ARE_HERE_2")
		_msg.add_theme_color_override("font_color", UIStyle.TEXT_DIM)
	elif can:
		_move_btn.disabled = false
		_msg.text = tr("MAP_YOU_CAN_MOVE_TO_THIS_ROOM")
		_msg.add_theme_color_override("font_color", UIStyle.OK)
	else:
		_move_btn.disabled = true
		_msg.text = tr("MAP_THIS_ROOM_ISNT_DIRECTLY_CONNECTED")
		_msg.add_theme_color_override("font_color", UIStyle.TEXT_DIM)


func _on_move() -> void:
	if _combat_active:
		_msg.text = tr("COMMON_YOU_CAN_MOVE_AFTER_THE_BATTLE")
		_msg.add_theme_color_override("font_color", UIStyle.DANGER)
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
