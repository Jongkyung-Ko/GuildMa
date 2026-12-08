extends Control

## Siege (공성전) GUI layout only — sizes/placement from GuildMaster menu package.
## Design plate: 1648×928 (16:9). No combat logic in this pass.

const DESIGN := Vector2(1648, 928)
const MAP_FULL := Vector2(2144, 1552)
const MAP_VIEW := Vector2(1072, 776)
const MAP_TEX_PATH := "res://assets/backgrounds/siege/siege_battlefield_map.png"
const MARKERS_PATH := "res://data/world/world_map_markers.json"

const TOP_H := 64.0
const BOTTOM_H := 88.0
const LEFT_W := 274.0
const CENTER_W := 1072.0
const RIGHT_W := 302.0
const MAIN_H := 776.0
const MINIMAP_SIZE := Vector2(270, 190)

const COL_ATTACK := Color(0.35, 0.62, 0.95)
const COL_DEFEND := Color(0.9, 0.35, 0.38)
const COL_ACCENT := Color(0.95, 0.82, 0.28)
const PANEL_EDGE := Color(0.82, 0.68, 0.32, 0.55)

var _castle_id: String = ""
var _castle_name: String = "공성전"
var _village_id: String = "elderwood"
var _region_name: String = ""

var _design: Control
var _map_clip: Control
var _map_tex: TextureRect
var _minimap_view: ColorRect
var _deploy_area: OptionButton
var _status_toast: Label

var _map_offset := Vector2(200, 380)
var _dragging := false
var _drag_last := Vector2.ZERO


func _ready() -> void:
	_read_context()
	_build_ui()
	resized.connect(_fit_design)
	call_deferred("_fit_design")


func _read_context() -> void:
	_castle_id = str(get_tree().root.get_meta("siege_castle_id", ""))
	_village_id = str(get_tree().root.get_meta("siege_village_id", ""))
	if _village_id == "":
		_village_id = str(get_tree().root.get_meta("village_town_id", "elderwood"))
	var marker := _load_marker(_castle_id)
	if marker.is_empty() and _village_id != "":
		marker = _castle_for_village(_village_id)
		_castle_id = str(marker.get("id", _castle_id))
	_castle_name = str(marker.get("name_ko", marker.get("name", "공성전")))
	_region_name = str(marker.get("region_name_ko", marker.get("region_name", "")))


func _load_marker(mid: String) -> Dictionary:
	if mid == "" or not FileAccess.file_exists(MARKERS_PATH):
		return {}
	var f := FileAccess.open(MARKERS_PATH, FileAccess.READ)
	if f == null:
		return {}
	var data = JSON.parse_string(f.get_as_text())
	if typeof(data) != TYPE_DICTIONARY:
		return {}
	for m in data.get("markers", []):
		if typeof(m) == TYPE_DICTIONARY and str(m.get("id", "")) == mid:
			return m
	return {}


func _castle_for_village(village_id: String) -> Dictionary:
	if not FileAccess.file_exists(MARKERS_PATH):
		return {}
	var f := FileAccess.open(MARKERS_PATH, FileAccess.READ)
	if f == null:
		return {}
	var data = JSON.parse_string(f.get_as_text())
	if typeof(data) != TYPE_DICTIONARY:
		return {}
	var region := ""
	for m in data.get("markers", []):
		if typeof(m) != TYPE_DICTIONARY:
			continue
		if str(m.get("id", "")) == village_id:
			region = str(m.get("region", ""))
			break
	if region == "":
		return {}
	for m in data.get("markers", []):
		if typeof(m) != TYPE_DICTIONARY:
			continue
		if str(m.get("kind", "")) == "castle" and str(m.get("region", "")) == region:
			return m
	return {}


func _fit_design() -> void:
	if _design == null:
		return
	var vp := get_viewport_rect().size
	if vp.x <= 1.0 or vp.y <= 1.0:
		return
	var scale := minf(vp.x / DESIGN.x, vp.y / DESIGN.y)
	_design.scale = Vector2(scale, scale)
	_design.position = Vector2((vp.x - DESIGN.x * scale) * 0.5, (vp.y - DESIGN.y * scale) * 0.5)
	_design.size = DESIGN


func _build_ui() -> void:
	var under := ColorRect.new()
	under.color = Color(0.03, 0.04, 0.07)
	under.set_anchors_preset(PRESET_FULL_RECT)
	under.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(under)

	_design = Control.new()
	_design.name = "Design1648x928"
	_design.custom_minimum_size = DESIGN
	_design.size = DESIGN
	_design.clip_contents = true
	add_child(_design)

	_build_top_bar()
	_build_left_panel()
	_build_center_field()
	_build_right_panel()
	_build_bottom_bar()
	_apply_map_offset()


func _panel_box(size: Vector2, pos: Vector2, title: String = "") -> VBoxContainer:
	## Fixed-size shell so children cannot grow the design plate rects.
	var host := Control.new()
	host.position = pos
	host.size = size
	host.custom_minimum_size = size
	host.clip_contents = true
	_design.add_child(host)

	var panel := Panel.new()
	panel.set_anchors_preset(PRESET_FULL_RECT)
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.08, 0.1, 0.16, 0.94)
	sb.border_color = PANEL_EDGE
	sb.set_border_width_all(2)
	sb.set_corner_radius_all(4)
	panel.add_theme_stylebox_override("panel", sb)
	host.add_child(panel)

	var margin := MarginContainer.new()
	margin.set_anchors_preset(PRESET_FULL_RECT)
	margin.add_theme_constant_override("margin_left", 10)
	margin.add_theme_constant_override("margin_right", 10)
	margin.add_theme_constant_override("margin_top", 8)
	margin.add_theme_constant_override("margin_bottom", 8)
	host.add_child(margin)

	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 8)
	margin.add_child(vb)
	if title != "":
		vb.add_child(UIStyle.label(title, 14, UIStyle.GOLD_BRIGHT))
	return vb


func _section(parent: VBoxContainer, title: String) -> VBoxContainer:
	var wrap := VBoxContainer.new()
	wrap.add_theme_constant_override("separation", 4)
	parent.add_child(wrap)
	wrap.add_child(UIStyle.label(title, 13, UIStyle.GOLD_BRIGHT))
	var line := ColorRect.new()
	line.color = Color(0.82, 0.68, 0.32, 0.35)
	line.custom_minimum_size = Vector2(0, 1)
	wrap.add_child(line)
	var body := VBoxContainer.new()
	body.add_theme_constant_override("separation", 6)
	wrap.add_child(body)
	return body


func _build_top_bar() -> void:
	var bar := Control.new()
	bar.name = "TopInfoBar"
	bar.position = Vector2(0, 0)
	bar.size = Vector2(DESIGN.x, TOP_H)
	bar.custom_minimum_size = Vector2(DESIGN.x, TOP_H)
	bar.clip_contents = true
	_design.add_child(bar)

	var panel := Panel.new()
	panel.set_anchors_preset(PRESET_FULL_RECT)
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.07, 0.09, 0.14, 0.98)
	sb.border_color = PANEL_EDGE
	sb.border_width_bottom = 2
	panel.add_theme_stylebox_override("panel", sb)
	bar.add_child(panel)

	var margin := MarginContainer.new()
	margin.set_anchors_preset(PRESET_FULL_RECT)
	margin.add_theme_constant_override("margin_left", 14)
	margin.add_theme_constant_override("margin_right", 14)
	margin.add_theme_constant_override("margin_top", 8)
	margin.add_theme_constant_override("margin_bottom", 8)
	bar.add_child(margin)

	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 16)
	margin.add_child(row)

	var logo_box := HBoxContainer.new()
	logo_box.add_theme_constant_override("separation", 8)
	row.add_child(logo_box)
	var crest := ColorRect.new()
	crest.custom_minimum_size = Vector2(28, 28)
	crest.color = COL_ACCENT
	logo_box.add_child(crest)
	var titles := VBoxContainer.new()
	titles.add_theme_constant_override("separation", 0)
	logo_box.add_child(titles)
	titles.add_child(UIStyle.label("GuildMaster", 11, UIStyle.TEXT_DIM))
	var siege_title := UIStyle.label("%s 공성전" % _castle_name, 16, UIStyle.GOLD_BRIGHT)
	titles.add_child(siege_title)

	row.add_child(_force_chip("공격군", "37 / 50", COL_ATTACK))
	row.add_child(_force_chip("수비군", "42 / 50", COL_DEFEND))

	var time_box := HBoxContainer.new()
	time_box.add_theme_constant_override("separation", 6)
	row.add_child(time_box)
	time_box.add_child(UIStyle.label("남은 시간", 12, UIStyle.TEXT_DIM))
	time_box.add_child(UIStyle.label("18:42", 18, COL_ACCENT))

	var occupy := VBoxContainer.new()
	occupy.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	occupy.add_theme_constant_override("separation", 2)
	row.add_child(occupy)
	occupy.add_child(UIStyle.label("중앙 광장 점령도  42%", 12, UIStyle.TEXT))
	var bar_bg := ColorRect.new()
	bar_bg.custom_minimum_size = Vector2(220, 12)
	bar_bg.color = Color(0.15, 0.16, 0.2)
	occupy.add_child(bar_bg)
	var bar_fill := ColorRect.new()
	bar_fill.color = COL_ACCENT
	bar_fill.position = Vector2.ZERO
	bar_fill.size = Vector2(92, 12)
	bar_bg.add_child(bar_fill)

	var help := Button.new()
	help.text = "?"
	help.custom_minimum_size = Vector2(36, 36)
	UIStyle.apply_button(help)
	help.pressed.connect(func(): _toast("도움말(배치용) — 전투 로직은 이후 구현"))
	row.add_child(help)

	var settings := Button.new()
	settings.text = "설정"
	settings.custom_minimum_size = Vector2(64, 36)
	UIStyle.apply_button(settings)
	settings.pressed.connect(func(): SceneRouter.go_settings(false))
	row.add_child(settings)

	var back := Button.new()
	back.text = "지도"
	back.custom_minimum_size = Vector2(64, 36)
	UIStyle.apply_button(back)
	back.pressed.connect(_leave_to_map)
	row.add_child(back)


func _force_chip(title: String, value: String, accent: Color) -> PanelContainer:
	var p := PanelContainer.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(accent.r, accent.g, accent.b, 0.16)
	sb.border_color = accent
	sb.set_border_width_all(1)
	sb.set_corner_radius_all(4)
	sb.content_margin_left = 10
	sb.content_margin_right = 10
	sb.content_margin_top = 4
	sb.content_margin_bottom = 4
	p.add_theme_stylebox_override("panel", sb)
	var hb := HBoxContainer.new()
	hb.add_theme_constant_override("separation", 8)
	p.add_child(hb)
	hb.add_child(UIStyle.label(title, 12, accent))
	hb.add_child(UIStyle.label(value, 14, UIStyle.TEXT))
	return p


func _build_left_panel() -> void:
	var vb := _panel_box(Vector2(LEFT_W, MAIN_H), Vector2(0, TOP_H), "")
	vb.get_parent().get_parent().name = "LeftSituation"
	# Keep an inner alias for find_child tests that look for content root.
	vb.name = "LeftSituationBody"

	var field := _section(vb, "전장 현황")
	field.add_child(_gate_row("서문", "격돌 중", 0.55, COL_DEFEND))
	field.add_child(_gate_row("중문", "방어 중", 0.35, COL_ATTACK))
	field.add_child(_gate_row("동문", "교전 중", 0.48, COL_ACCENT))

	var buff := _section(vb, "군주 버프")
	var buff_row := HBoxContainer.new()
	buff_row.add_theme_constant_override("separation", 8)
	buff.add_child(buff_row)
	var portrait := ColorRect.new()
	portrait.custom_minimum_size = Vector2(56, 56)
	portrait.color = Color(0.25, 0.28, 0.36)
	buff_row.add_child(portrait)
	var buff_txt := VBoxContainer.new()
	buff_row.add_child(buff_txt)
	buff_txt.add_child(UIStyle.label("공격 +15%", 13, COL_ACCENT))
	buff_txt.add_child(UIStyle.label("방어 +10%", 13, COL_ATTACK))
	buff_txt.add_child(UIStyle.label("효과 범위 300", 11, UIStyle.TEXT_DIM))

	var items := _section(vb, "전투 아이템")
	var item_row := HBoxContainer.new()
	item_row.add_theme_constant_override("separation", 8)
	items.add_child(item_row)
	for pair in [["x5", Color(0.85, 0.25, 0.25)], ["x3", Color(0.25, 0.45, 0.9)], ["x2", Color(0.9, 0.8, 0.2)]]:
		var slot := PanelContainer.new()
		var ssb := StyleBoxFlat.new()
		ssb.bg_color = Color(0.12, 0.13, 0.18)
		ssb.border_color = pair[1]
		ssb.set_border_width_all(2)
		ssb.set_corner_radius_all(20)
		ssb.content_margin_left = 8
		ssb.content_margin_right = 8
		ssb.content_margin_top = 8
		ssb.content_margin_bottom = 8
		slot.add_theme_stylebox_override("panel", ssb)
		slot.custom_minimum_size = Vector2(44, 44)
		var lab := UIStyle.label(str(pair[0]), 12, UIStyle.TEXT)
		lab.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		slot.add_child(lab)
		item_row.add_child(slot)

	var spacer := Control.new()
	spacer.size_flags_vertical = Control.SIZE_EXPAND_FILL
	vb.add_child(spacer)
	if _region_name != "":
		vb.add_child(UIStyle.label(_region_name, 11, UIStyle.TEXT_DIM))


func _gate_row(gate: String, state: String, ratio: float, badge_col: Color) -> Control:
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 3)
	var head := HBoxContainer.new()
	box.add_child(head)
	head.add_child(UIStyle.label(gate, 13, UIStyle.TEXT))
	var sp := Control.new()
	sp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(sp)
	var badge := UIStyle.label(state, 11, badge_col)
	head.add_child(badge)

	var track := ColorRect.new()
	track.custom_minimum_size = Vector2(0, 10)
	track.color = Color(0.18, 0.12, 0.12)
	box.add_child(track)
	var fill := ColorRect.new()
	fill.color = COL_ATTACK
	fill.size = Vector2(220.0 * clampf(ratio, 0.05, 1.0), 10)
	track.add_child(fill)
	# Layout fill after parent sizes — approximate with minimum for design plate.
	fill.custom_minimum_size = Vector2(180.0 * clampf(ratio, 0.05, 1.0), 10)
	return box


func _build_center_field() -> void:
	var host := Control.new()
	host.name = "CenterBattlefield"
	host.position = Vector2(LEFT_W, TOP_H)
	host.size = MAP_VIEW
	host.custom_minimum_size = MAP_VIEW
	host.clip_contents = true
	_design.add_child(host)

	var frame := PanelContainer.new()
	frame.set_anchors_preset(PRESET_FULL_RECT)
	var fsb := StyleBoxFlat.new()
	fsb.bg_color = Color(0.05, 0.07, 0.1, 1)
	fsb.border_color = PANEL_EDGE
	fsb.set_border_width_all(2)
	fsb.content_margin_left = 0
	fsb.content_margin_right = 0
	fsb.content_margin_top = 0
	fsb.content_margin_bottom = 0
	frame.add_theme_stylebox_override("panel", fsb)
	host.add_child(frame)

	_map_clip = Control.new()
	_map_clip.name = "MapClip"
	_map_clip.set_anchors_preset(PRESET_FULL_RECT)
	_map_clip.offset_left = 2
	_map_clip.offset_top = 2
	_map_clip.offset_right = -2
	_map_clip.offset_bottom = -2
	_map_clip.clip_contents = true
	_map_clip.mouse_filter = Control.MOUSE_FILTER_STOP
	frame.add_child(_map_clip)

	_map_tex = TextureRect.new()
	_map_tex.name = "SiegeMap"
	_map_tex.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_map_tex.stretch_mode = TextureRect.STRETCH_SCALE
	_map_tex.custom_minimum_size = MAP_FULL
	_map_tex.size = MAP_FULL
	_map_tex.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var map_texture := _load_map_texture()
	if map_texture != null:
		_map_tex.texture = map_texture
	else:
		var fallback := ColorRect.new()
		fallback.color = Color(0.18, 0.32, 0.2)
		fallback.size = MAP_FULL
		_map_clip.add_child(fallback)
	_map_clip.add_child(_map_tex)

	_map_clip.gui_input.connect(_on_map_gui_input)

	var hint := PanelContainer.new()
	hint.anchor_left = 0.5
	hint.anchor_right = 0.5
	hint.anchor_top = 1.0
	hint.anchor_bottom = 1.0
	hint.offset_left = -180
	hint.offset_right = 180
	hint.offset_top = -36
	hint.offset_bottom = -8
	var hsb := StyleBoxFlat.new()
	hsb.bg_color = Color(0, 0, 0, 0.65)
	hsb.set_corner_radius_all(4)
	hsb.content_margin_left = 8
	hsb.content_margin_right = 8
	hsb.content_margin_top = 4
	hsb.content_margin_bottom = 4
	hint.add_theme_stylebox_override("panel", hsb)
	host.add_child(hint)
	var hint_lbl := UIStyle.label("드래그로 전장 이동 · 휠로 위치 미세 조정", 11, UIStyle.TEXT)
	hint_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hint.add_child(hint_lbl)

	_status_toast = UIStyle.label("", 12, COL_ACCENT)
	_status_toast.position = Vector2(LEFT_W + 12, TOP_H + 12)
	_status_toast.size = Vector2(400, 24)
	_design.add_child(_status_toast)


func _on_map_gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_LEFT:
			_dragging = mb.pressed
			_drag_last = mb.position
			_map_clip.accept_event()
		elif mb.pressed and mb.button_index == MOUSE_BUTTON_WHEEL_UP:
			_map_offset.y += 40.0
			_apply_map_offset()
			_map_clip.accept_event()
		elif mb.pressed and mb.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			_map_offset.y -= 40.0
			_apply_map_offset()
			_map_clip.accept_event()
	elif event is InputEventMouseMotion and _dragging:
		var mm := event as InputEventMouseMotion
		_map_offset += mm.position - _drag_last
		_drag_last = mm.position
		_apply_map_offset()
		_map_clip.accept_event()


func _apply_map_offset() -> void:
	if _map_tex == null:
		return
	var min_x := MAP_VIEW.x - MAP_FULL.x
	var min_y := MAP_VIEW.y - MAP_FULL.y
	_map_offset.x = clampf(_map_offset.x, min_x, 0.0)
	_map_offset.y = clampf(_map_offset.y, min_y, 0.0)
	_map_tex.position = _map_offset
	_update_minimap_view()


func _build_right_panel() -> void:
	var vb := _panel_box(Vector2(RIGHT_W, MAIN_H), Vector2(LEFT_W + CENTER_W, TOP_H), "")
	vb.get_parent().get_parent().name = "RightCommand"
	vb.name = "RightCommandBody"

	var mini_sec := _section(vb, "미니맵")
	var mini_host := Control.new()
	mini_host.custom_minimum_size = MINIMAP_SIZE
	mini_host.size = MINIMAP_SIZE
	mini_host.clip_contents = true
	mini_sec.add_child(mini_host)
	var mini_bg := ColorRect.new()
	mini_bg.set_anchors_preset(PRESET_FULL_RECT)
	mini_bg.color = Color(0.12, 0.2, 0.14)
	mini_host.add_child(mini_bg)
	var mini_texture := _load_map_texture()
	if mini_texture != null:
		var mini_tex := TextureRect.new()
		mini_tex.texture = mini_texture
		mini_tex.set_anchors_preset(PRESET_FULL_RECT)
		mini_tex.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		mini_tex.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
		mini_tex.mouse_filter = Control.MOUSE_FILTER_IGNORE
		mini_host.add_child(mini_tex)
	_minimap_view = ColorRect.new()
	_minimap_view.color = Color(1, 0.85, 0.2, 0.35)
	_minimap_view.mouse_filter = Control.MOUSE_FILTER_IGNORE
	mini_host.add_child(_minimap_view)
	var view_all := Button.new()
	view_all.text = "전체 보기"
	view_all.custom_minimum_size = Vector2(0, 28)
	UIStyle.apply_button(view_all)
	view_all.pressed.connect(func():
		_map_offset = Vector2((MAP_VIEW.x - MAP_FULL.x) * 0.5, (MAP_VIEW.y - MAP_FULL.y) * 0.5)
		_apply_map_offset()
	)
	mini_sec.add_child(view_all)

	var cmd := _section(vb, "지역별 지휘 설정")
	for gate in ["서문", "중문", "동문"]:
		cmd.add_child(_command_row(gate))

	var members := _section(vb, "길드 멤버 상태  37 / 50")
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.custom_minimum_size = Vector2(0, 220)
	members.add_child(scroll)
	var list := VBoxContainer.new()
	list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	list.add_theme_constant_override("separation", 4)
	scroll.add_child(list)
	var sample := [
		["마르크", 35, "전투중"],
		["엘라", 34, "대기중"],
		["카이", 33, "전투중"],
		["린", 32, "대기중"],
		["보린", 31, "전투중"],
		["세라", 30, "대기중"],
	]
	for row in sample:
		list.add_child(_member_row(str(row[0]), int(row[1]), str(row[2])))


func _command_row(gate: String) -> Control:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 6)
	row.add_child(UIStyle.label(gate, 13, UIStyle.TEXT))
	var sp := Control.new()
	sp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(sp)
	var opt := OptionButton.new()
	opt.add_item("명령")
	opt.add_item("돌격")
	opt.add_item("방어")
	opt.add_item("지원")
	opt.custom_minimum_size = Vector2(96, 28)
	UIStyle.apply_font(opt, 12)
	row.add_child(opt)
	return row


func _member_row(name_ko: String, level: int, state: String) -> Control:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	var avatar := ColorRect.new()
	avatar.custom_minimum_size = Vector2(28, 28)
	avatar.color = Color(0.3, 0.32, 0.4)
	row.add_child(avatar)
	var txt := VBoxContainer.new()
	txt.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	txt.add_theme_constant_override("separation", 0)
	row.add_child(txt)
	txt.add_child(UIStyle.label("%s  Lv.%d" % [name_ko, level], 12, UIStyle.TEXT))
	var st_col := Color(0.45, 0.85, 0.5) if state == "전투중" else COL_ACCENT
	txt.add_child(UIStyle.label(state, 11, st_col))
	return row


func _update_minimap_view() -> void:
	if _minimap_view == null:
		return
	var sx := MINIMAP_SIZE.x / MAP_FULL.x
	var sy := MINIMAP_SIZE.y / MAP_FULL.y
	_minimap_view.position = Vector2(-_map_offset.x * sx, -_map_offset.y * sy)
	_minimap_view.size = Vector2(MAP_VIEW.x * sx, MAP_VIEW.y * sy)


func _build_bottom_bar() -> void:
	var bar := Control.new()
	bar.name = "BottomReserveBar"
	bar.position = Vector2(0, TOP_H + MAIN_H)
	bar.size = Vector2(DESIGN.x, BOTTOM_H)
	bar.custom_minimum_size = Vector2(DESIGN.x, BOTTOM_H)
	bar.clip_contents = true
	_design.add_child(bar)

	var panel := Panel.new()
	panel.set_anchors_preset(PRESET_FULL_RECT)
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.07, 0.09, 0.14, 0.98)
	sb.border_color = PANEL_EDGE
	sb.border_width_top = 2
	panel.add_theme_stylebox_override("panel", sb)
	bar.add_child(panel)

	var margin := MarginContainer.new()
	margin.set_anchors_preset(PRESET_FULL_RECT)
	margin.add_theme_constant_override("margin_left", 16)
	margin.add_theme_constant_override("margin_right", 16)
	margin.add_theme_constant_override("margin_top", 12)
	margin.add_theme_constant_override("margin_bottom", 12)
	bar.add_child(margin)

	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 18)
	margin.add_child(row)

	var total := VBoxContainer.new()
	total.add_theme_constant_override("separation", 0)
	row.add_child(total)
	total.add_child(UIStyle.label("예비 병력 총원", 11, UIStyle.TEXT_DIM))
	total.add_child(UIStyle.label("12 / 50", 18, UIStyle.GOLD_BRIGHT))

	var area := VBoxContainer.new()
	area.add_theme_constant_override("separation", 2)
	row.add_child(area)
	area.add_child(UIStyle.label("투입 지역 선택", 11, UIStyle.TEXT_DIM))
	_deploy_area = OptionButton.new()
	_deploy_area.add_item("서문")
	_deploy_area.add_item("중문")
	_deploy_area.add_item("동문")
	_deploy_area.custom_minimum_size = Vector2(120, 32)
	UIStyle.apply_font(_deploy_area, 13)
	area.add_child(_deploy_area)

	for role in [["탱커", "4"], ["DPS", "3"], ["힐러", "3"], ["마법사", "2"]]:
		row.add_child(_role_chip(str(role[0]), str(role[1])))

	var sp := Control.new()
	sp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(sp)

	var deploy := Button.new()
	deploy.text = "병력 투입 >>"
	deploy.custom_minimum_size = Vector2(180, 48)
	UIStyle.apply_button(deploy)
	deploy.add_theme_color_override("font_color", Color(0.12, 0.1, 0.05))
	var dsb := StyleBoxFlat.new()
	dsb.bg_color = COL_ACCENT
	dsb.border_color = Color(0.75, 0.6, 0.15)
	dsb.set_border_width_all(2)
	dsb.set_corner_radius_all(6)
	deploy.add_theme_stylebox_override("normal", dsb)
	deploy.add_theme_stylebox_override("hover", dsb)
	deploy.add_theme_stylebox_override("pressed", dsb)
	deploy.pressed.connect(func():
		var gate := _deploy_area.get_item_text(_deploy_area.selected)
		_toast("배치용: %s에 병력 투입 (전투 로직 없음)" % gate)
	)
	row.add_child(deploy)


func _role_chip(role: String, count: String) -> Control:
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 0)
	box.add_child(UIStyle.label(role, 11, UIStyle.TEXT_DIM))
	box.add_child(UIStyle.label(count, 18, UIStyle.TEXT))
	return box


func _toast(msg: String) -> void:
	if _status_toast:
		_status_toast.text = msg
	if GameState:
		GameState.emit_message(msg)


func _load_map_texture() -> Texture2D:
	if ResourceLoader.exists(MAP_TEX_PATH):
		return load(MAP_TEX_PATH) as Texture2D
	if FileAccess.file_exists(MAP_TEX_PATH):
		var img := Image.new()
		if img.load(MAP_TEX_PATH) == OK:
			return ImageTexture.create_from_image(img)
	return null


func _leave_to_map() -> void:
	if AudioManager:
		AudioManager.play_ui_click()
	SceneRouter.go_world_map()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		_leave_to_map()
		get_viewport().set_input_as_handled()
