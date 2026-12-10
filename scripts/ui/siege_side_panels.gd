extends RefCounted
class_name SiegeSidePanels

## Interactive left/right siege panels. Keeps package sizes; no combat AI.

const LEFT_W := 274.0
const RIGHT_W := 302.0
const MAIN_H := 776.0
const TOP_H := 64.0
const CENTER_W := 1072.0
const MINIMAP_SIZE := Vector2(270, 190)
const MAP_FULL := Vector2(4288, 3104)

const COL_ATK := Color(0.35, 0.62, 0.95)
const COL_DEF := Color(0.9, 0.35, 0.38)
const COL_GOLD := Color(1.0, 0.88, 0.45)
const COL_TEXT := Color(0.95, 0.93, 0.88)
const COL_DIM := Color(0.72, 0.7, 0.64)
const COL_OK := Color(0.45, 0.85, 0.5)
const COL_WARN := Color(0.95, 0.75, 0.25)
const COL_BAD := Color(0.9, 0.35, 0.35)
const PANEL_EDGE := Color(0.82, 0.68, 0.32, 0.55)

## Camera focus points on the 4288×3104 plate (approx gates / plaza).
const GATE_CAM := {
	"서문": Vector2(560, 1240),
	"중문": Vector2(1960, 2160),
	"동문": Vector2(3360, 1240),
}

var host: Control ## Design1648x928
var camera_goto: Callable ## func(center_on_plate: Vector2)
var toast: Callable ## func(msg: String)

var gates: Dictionary = {} ## name -> {atk, def, state, atk_hp, atk_max, def_hp, def_max}
var buffs: Dictionary = {} ## id -> {name, active, desc}
var items: Array = [] ## {id, name, count, color}
var commands: Dictionary = {} ## gate -> command string
var members: Array = [] ## {name, job, hp, max_hp, state, color}

var _gate_rows: Dictionary = {}
var _hp_rows: Dictionary = {}
var _buff_btns: Dictionary = {}
var _item_btns: Array = []
var _cmd_opts: Dictionary = {}
var _lord_btns: Dictionary = {}
var lord_goto: Callable
var _member_list: VBoxContainer
var _detail_panel: PanelContainer
var _detail_body: Label
var _minimap: Control
var _minimap_tex: TextureRect
var _minimap_view: ColorRect
var _atk_dot: ColorRect
var _def_dot: ColorRect
var _lord_dot: ColorRect
var _get_cam: Callable
var _get_zoom: Callable
var _map_plate_tex: Texture2D


func setup(p_host: Control, map_tex: Texture2D, p_camera_goto: Callable, p_toast: Callable, p_get_cam: Callable, p_get_zoom: Callable) -> void:
	host = p_host
	_map_plate_tex = map_tex
	camera_goto = p_camera_goto
	toast = p_toast
	_get_cam = p_get_cam
	_get_zoom = p_get_zoom
	_init_test_data()
	_build_left()
	_build_right()
	refresh_all()


func _init_test_data() -> void:
	gates = {
		"서문": {"atk": 12, "def": 15, "state": "공격 중", "atk_hp": 0, "atk_max": 0, "def_hp": 0, "def_max": 0},
		"중문": {"atk": 8, "def": 18, "state": "정상", "atk_hp": 0, "atk_max": 0, "def_hp": 0, "def_max": 0},
		"동문": {"atk": 14, "def": 11, "state": "돌파", "atk_hp": 0, "atk_max": 0, "def_hp": 0, "def_max": 0},
	}
	buffs = {
		"atk": {"name": "공격력 증가", "active": false, "desc": "아군 공격 +15%"},
		"def": {"name": "방어력 증가", "active": false, "desc": "아군 방어 +10%"},
		"rally": {"name": "전투 독려", "active": false, "desc": "사기 상승, 이동 속도 +5%"},
	}
	items = [
		{
			"id": "fire",
			"name": "화염병",
			"count": 5,
			"color": Color(0.85, 0.25, 0.25),
			"icon": "res://assets/items/fire_crystal.png",
		},
		{
			"id": "heal",
			"name": "회복약",
			"count": 3,
			"color": Color(0.25, 0.55, 0.95),
			"icon": "res://assets/items/health_potion.png",
		},
		{
			"id": "rally",
			"name": "독려북",
			"count": 2,
			"color": Color(0.9, 0.8, 0.2),
			"icon": "res://assets/sprites/items/elixir_str.png",
		},
	]
	commands = {"서문": "공격", "중문": "방어", "동문": "성문 돌파"}
	members = [
		{"name": "마르크", "job": "탱커", "hp": 820, "max_hp": 900, "state": "전투 중", "color": Color(0.4, 0.55, 0.9)},
		{"name": "레이나", "job": "DPS", "hp": 540, "max_hp": 620, "state": "전투 중", "color": Color(0.85, 0.4, 0.45)},
		{"name": "카이", "job": "힐러", "hp": 480, "max_hp": 560, "state": "대기", "color": Color(0.4, 0.8, 0.5)},
		{"name": "린", "job": "마법사", "hp": 210, "max_hp": 500, "state": "부상", "color": Color(0.7, 0.45, 0.9)},
		{"name": "보린", "job": "탱커", "hp": 760, "max_hp": 880, "state": "전투 중", "color": Color(0.35, 0.5, 0.85)},
		{"name": "세라", "job": "DPS", "hp": 600, "max_hp": 640, "state": "대기", "color": Color(0.9, 0.55, 0.35)},
	]


func _panel_shell(size: Vector2, pos: Vector2, node_name: String) -> VBoxContainer:
	var shell := Control.new()
	shell.name = node_name
	shell.position = pos
	shell.size = size
	shell.custom_minimum_size = size
	shell.clip_contents = true
	host.add_child(shell)

	var bg := Panel.new()
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.07, 0.09, 0.14, 0.96)
	sb.border_color = PANEL_EDGE
	sb.set_border_width_all(2)
	sb.set_corner_radius_all(4)
	bg.add_theme_stylebox_override("panel", sb)
	shell.add_child(bg)

	var margin := MarginContainer.new()
	margin.set_anchors_preset(Control.PRESET_FULL_RECT)
	margin.add_theme_constant_override("margin_left", 10)
	margin.add_theme_constant_override("margin_right", 10)
	margin.add_theme_constant_override("margin_top", 8)
	margin.add_theme_constant_override("margin_bottom", 8)
	shell.add_child(margin)

	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 8)
	margin.add_child(vb)
	return vb


func _section(parent: VBoxContainer, title: String) -> VBoxContainer:
	var wrap := VBoxContainer.new()
	wrap.add_theme_constant_override("separation", 4)
	parent.add_child(wrap)
	var t := UIStyle.label(title, 13, COL_GOLD)
	wrap.add_child(t)
	var line := ColorRect.new()
	line.color = Color(0.82, 0.68, 0.32, 0.35)
	line.custom_minimum_size = Vector2(0, 1)
	wrap.add_child(line)
	var body := VBoxContainer.new()
	body.add_theme_constant_override("separation", 6)
	wrap.add_child(body)
	return body


func _build_left() -> void:
	var vb := _panel_shell(Vector2(LEFT_W, MAIN_H), Vector2(0, TOP_H), "LeftSituation")

	var field := _section(vb, "전장 현황")
	for gate_name in ["서문", "중문", "동문"]:
		field.add_child(_make_gate_row(gate_name))

	var buff_sec := _section(vb, "군주 버프")
	for buff_id in ["atk", "def", "rally"]:
		buff_sec.add_child(_make_buff_btn(buff_id))

	var item_sec := _section(vb, "전투 아이템")
	for i in range(items.size()):
		item_sec.add_child(_make_item_btn(i))

	var spacer := Control.new()
	spacer.size_flags_vertical = Control.SIZE_EXPAND_FILL
	vb.add_child(spacer)


func _make_gate_row(gate_name: String) -> Control:
	var host_row := Control.new()
	host_row.custom_minimum_size = Vector2(0, 92)

	var panel := PanelContainer.new()
	panel.set_anchors_preset(Control.PRESET_FULL_RECT)
	var psb := StyleBoxFlat.new()
	psb.bg_color = Color(0.1, 0.12, 0.18, 0.95)
	psb.border_color = PANEL_EDGE
	psb.set_border_width_all(1)
	psb.set_corner_radius_all(4)
	psb.content_margin_left = 8
	psb.content_margin_right = 8
	psb.content_margin_top = 6
	psb.content_margin_bottom = 6
	panel.add_theme_stylebox_override("panel", psb)
	host_row.add_child(panel)

	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 2)
	panel.add_child(col)

	var head := HBoxContainer.new()
	col.add_child(head)
	head.add_child(UIStyle.label(gate_name, 13, COL_TEXT))
	var sp := Control.new()
	sp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(sp)
	var state_lbl := UIStyle.label("", 11, COL_WARN)
	state_lbl.name = "State"
	head.add_child(state_lbl)

	var atk_lbl := UIStyle.label("", 11, COL_ATK)
	atk_lbl.name = "Atk"
	col.add_child(atk_lbl)
	var def_lbl := UIStyle.label("", 11, COL_DEF)
	def_lbl.name = "Def"
	col.add_child(def_lbl)
	var atk_hp_lbl := UIStyle.label("", 10, COL_ATK)
	atk_hp_lbl.name = "AtkHp"
	col.add_child(atk_hp_lbl)
	var def_hp_lbl := UIStyle.label("", 10, COL_DEF)
	def_hp_lbl.name = "DefHp"
	col.add_child(def_hp_lbl)

	var hit := Button.new()
	hit.set_anchors_preset(Control.PRESET_FULL_RECT)
	hit.flat = true
	hit.focus_mode = Control.FOCUS_NONE
	hit.modulate = Color(1, 1, 1, 0.01)
	hit.pressed.connect(func(): _on_gate_clicked(gate_name))
	host_row.add_child(hit)

	_gate_rows[gate_name] = host_row
	return host_row


func _make_hp_row(gate_name: String) -> Control:
	var host_row := Control.new()
	host_row.custom_minimum_size = Vector2(0, 86)

	var panel := PanelContainer.new()
	panel.set_anchors_preset(Control.PRESET_FULL_RECT)
	var psb := StyleBoxFlat.new()
	psb.bg_color = Color(0.1, 0.12, 0.18, 0.95)
	psb.border_color = PANEL_EDGE
	psb.set_border_width_all(1)
	psb.set_corner_radius_all(4)
	psb.content_margin_left = 8
	psb.content_margin_right = 8
	psb.content_margin_top = 5
	psb.content_margin_bottom = 5
	panel.add_theme_stylebox_override("panel", psb)
	host_row.add_child(panel)

	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 4)
	panel.add_child(col)

	var head := HBoxContainer.new()
	col.add_child(head)
	head.add_child(UIStyle.label(gate_name, 12, COL_TEXT))
	var sp := Control.new()
	sp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(sp)
	var state_lbl := UIStyle.label("", 10, COL_WARN)
	state_lbl.name = "State"
	head.add_child(state_lbl)

	col.add_child(_make_hp_gauge("OursHp", "우리", COL_ATK))
	col.add_child(_make_hp_gauge("TheirsHp", "상대", COL_DEF))

	_hp_rows[gate_name] = host_row
	return host_row


func _make_hp_gauge(node_name: String, caption: String, fill_color: Color) -> Control:
	var wrap := VBoxContainer.new()
	wrap.name = node_name
	wrap.add_theme_constant_override("separation", 1)
	var top := HBoxContainer.new()
	wrap.add_child(top)
	var cap := UIStyle.label(caption, 10, fill_color)
	cap.name = "Cap"
	top.add_child(cap)
	var sp := Control.new()
	sp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(sp)
	var val := UIStyle.label("0%", 10, COL_DIM)
	val.name = "Pct"
	top.add_child(val)
	var bar := ProgressBar.new()
	bar.name = "Bar"
	bar.min_value = 0
	bar.max_value = 100
	bar.value = 0
	bar.show_percentage = false
	bar.custom_minimum_size = Vector2(0, 12)
	bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var bg := StyleBoxFlat.new()
	bg.bg_color = Color(0.08, 0.09, 0.12, 0.95)
	bg.set_corner_radius_all(3)
	bg.content_margin_left = 1
	bg.content_margin_right = 1
	bg.content_margin_top = 1
	bg.content_margin_bottom = 1
	var fill := StyleBoxFlat.new()
	fill.bg_color = fill_color
	fill.set_corner_radius_all(3)
	bar.add_theme_stylebox_override("background", bg)
	bar.add_theme_stylebox_override("fill", fill)
	wrap.add_child(bar)
	return wrap


func _set_hp_gauge(row: Control, node_name: String, cur: float, mx: float) -> void:
	var wrap: Control = row.find_child(node_name, true, false) as Control
	if wrap == null:
		return
	var bar: ProgressBar = wrap.find_child("Bar", true, false) as ProgressBar
	var pct_lbl: Label = wrap.find_child("Pct", true, false) as Label
	var ceiling := maxf(mx, cur)
	var ratio := 0.0 if ceiling <= 0.01 else clampf(cur / ceiling, 0.0, 1.0)
	if bar:
		bar.max_value = 100.0
		bar.value = ratio * 100.0
	if pct_lbl:
		pct_lbl.text = "%d%%" % int(round(ratio * 100.0))


func _make_buff_btn(buff_id: String) -> Button:
	var b := Button.new()
	b.custom_minimum_size = Vector2(0, 34)
	b.focus_mode = Control.FOCUS_NONE
	b.text = str(buffs[buff_id]["name"])
	UIStyle.apply_button(b)
	UIStyle.apply_font(b, 12)
	b.pressed.connect(func(): _on_buff_clicked(buff_id))
	_buff_btns[buff_id] = b
	return b


func _make_item_btn(idx: int) -> Control:
	var it: Dictionary = items[idx]
	var host_row := Control.new()
	host_row.custom_minimum_size = Vector2(0, 44)

	var panel := PanelContainer.new()
	panel.set_anchors_preset(Control.PRESET_FULL_RECT)
	var psb := StyleBoxFlat.new()
	psb.bg_color = Color(0.1, 0.12, 0.18, 0.95)
	psb.border_color = PANEL_EDGE
	psb.set_border_width_all(1)
	psb.set_corner_radius_all(4)
	psb.content_margin_left = 6
	psb.content_margin_right = 6
	psb.content_margin_top = 4
	psb.content_margin_bottom = 4
	panel.add_theme_stylebox_override("panel", psb)
	host_row.add_child(panel)

	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	panel.add_child(row)

	var icon_host := PanelContainer.new()
	icon_host.name = "Icon"
	icon_host.custom_minimum_size = Vector2(32, 32)
	var icon_sb := StyleBoxFlat.new()
	icon_sb.bg_color = Color(0.06, 0.07, 0.1, 0.95)
	icon_sb.border_color = Color(it.get("color", Color(0.5, 0.5, 0.5)))
	icon_sb.set_border_width_all(1)
	icon_sb.set_corner_radius_all(4)
	icon_sb.content_margin_left = 2
	icon_sb.content_margin_right = 2
	icon_sb.content_margin_top = 2
	icon_sb.content_margin_bottom = 2
	icon_host.add_theme_stylebox_override("panel", icon_sb)
	var icon := TextureRect.new()
	icon.custom_minimum_size = Vector2(28, 28)
	icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	icon.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	icon.texture = ItemUI.load_icon(it)
	if icon.texture == null:
		## Fallback colored block when no PNG maps to this test item.
		var fallback := ColorRect.new()
		fallback.custom_minimum_size = Vector2(28, 28)
		fallback.color = it.get("color", Color(0.5, 0.5, 0.5))
		icon_host.add_child(fallback)
	else:
		icon_host.add_child(icon)
	row.add_child(icon_host)

	var name_lbl := UIStyle.label(str(it.get("name", "")), 12, COL_TEXT)
	name_lbl.name = "Name"
	name_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(name_lbl)

	var count_lbl := UIStyle.label("", 12, COL_GOLD)
	count_lbl.name = "Count"
	row.add_child(count_lbl)

	var hit := Button.new()
	hit.set_anchors_preset(Control.PRESET_FULL_RECT)
	hit.flat = true
	hit.focus_mode = Control.FOCUS_NONE
	hit.modulate = Color(1, 1, 1, 0.01)
	hit.pressed.connect(func(): _on_item_clicked(idx))
	host_row.add_child(hit)

	_item_btns.append(host_row)
	_refresh_item_btn(idx)
	return host_row


func _build_right() -> void:
	var vb := _panel_shell(Vector2(RIGHT_W, MAIN_H), Vector2(LEFT_W + CENTER_W, TOP_H), "RightCommand")

	var mini_sec := _section(vb, "전체 미니맵")
	_minimap = Control.new()
	_minimap.name = "MinimapSlot"
	_minimap.custom_minimum_size = MINIMAP_SIZE
	_minimap.size = MINIMAP_SIZE
	_minimap.clip_contents = true
	_minimap.mouse_filter = Control.MOUSE_FILTER_STOP
	mini_sec.add_child(_minimap)

	var mbg := ColorRect.new()
	mbg.color = Color(0.08, 0.12, 0.1, 1)
	mbg.set_anchors_preset(Control.PRESET_FULL_RECT)
	mbg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_minimap.add_child(mbg)

	_minimap_tex = TextureRect.new()
	_minimap_tex.set_anchors_preset(Control.PRESET_FULL_RECT)
	_minimap_tex.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_minimap_tex.stretch_mode = TextureRect.STRETCH_SCALE
	_minimap_tex.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if _map_plate_tex != null:
		_minimap_tex.texture = _map_plate_tex
	_minimap.add_child(_minimap_tex)

	_minimap_view = ColorRect.new()
	_minimap_view.color = Color(1.0, 0.88, 0.2, 0.28)
	_minimap_view.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_minimap.add_child(_minimap_view)

	_atk_dot = _dot(COL_ATK)
	_def_dot = _dot(COL_DEF)
	_lord_dot = _dot(COL_GOLD)
	_minimap.add_child(_atk_dot)
	_minimap.add_child(_def_dot)
	_minimap.add_child(_lord_dot)
	# Default marker positions (plate → minimap).
	_place_dot(_atk_dot, Vector2(800, 1400))
	_place_dot(_def_dot, Vector2(2400, 1560))
	_place_dot(_lord_dot, Vector2(2144, 1552))

	_minimap.gui_input.connect(_on_minimap_gui_input)

	var hp_sec := _section(vb, "성문 HP 총합")
	for gate_name in ["서문", "중문", "동문"]:
		hp_sec.add_child(_make_hp_row(gate_name))

	var cmd_sec := _section(vb, "지역별 지휘")
	for gate_name in ["서문", "중문", "동문"]:
		cmd_sec.add_child(_make_command_row(gate_name))

	var mem_sec := _section(vb, "길드 멤버")
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.custom_minimum_size = Vector2(0, 140)
	mem_sec.add_child(scroll)
	_member_list = VBoxContainer.new()
	_member_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_member_list.add_theme_constant_override("separation", 4)
	scroll.add_child(_member_list)
	_rebuild_members()

	_detail_panel = PanelContainer.new()
	_detail_panel.visible = false
	var dsb := StyleBoxFlat.new()
	dsb.bg_color = Color(0.08, 0.1, 0.16, 0.98)
	dsb.border_color = COL_GOLD
	dsb.set_border_width_all(2)
	dsb.set_corner_radius_all(4)
	dsb.content_margin_left = 10
	dsb.content_margin_right = 10
	dsb.content_margin_top = 8
	dsb.content_margin_bottom = 8
	_detail_panel.add_theme_stylebox_override("panel", dsb)
	mem_sec.add_child(_detail_panel)
	var dvb := VBoxContainer.new()
	_detail_panel.add_child(dvb)
	dvb.add_child(UIStyle.label("캐릭터 상세", 12, COL_GOLD))
	_detail_body = UIStyle.label("", 12, COL_TEXT)
	_detail_body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	dvb.add_child(_detail_body)
	var close_b := Button.new()
	close_b.text = "닫기"
	close_b.custom_minimum_size = Vector2(0, 28)
	UIStyle.apply_button(close_b)
	close_b.pressed.connect(func(): _detail_panel.visible = false)
	dvb.add_child(close_b)


func _dot(col: Color) -> ColorRect:
	var d := ColorRect.new()
	d.custom_minimum_size = Vector2(8, 8)
	d.size = Vector2(8, 8)
	d.color = col
	d.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return d


func _place_dot(dot: ColorRect, plate_pos: Vector2) -> void:
	var sx := MINIMAP_SIZE.x / MAP_FULL.x
	var sy := MINIMAP_SIZE.y / MAP_FULL.y
	dot.position = Vector2(plate_pos.x * sx - 4.0, plate_pos.y * sy - 4.0)


func _make_command_row(gate_name: String) -> Control:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 6)
	row.add_child(UIStyle.label(gate_name, 12, COL_TEXT))
	var sp := Control.new()
	sp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(sp)
	var opt := OptionButton.new()
	opt.add_item("공격")
	opt.add_item("방어")
	opt.add_item("성문 돌파")
	opt.custom_minimum_size = Vector2(88, 28)
	UIStyle.apply_font(opt, 12)
	var cur := str(commands.get(gate_name, "공격"))
	for i in range(opt.item_count):
		if opt.get_item_text(i) == cur:
			opt.select(i)
			break
	opt.item_selected.connect(func(idx: int): _on_command_selected(gate_name, opt.get_item_text(idx)))
	row.add_child(opt)
	var lord_btn := Button.new()
	lord_btn.text = "군주"
	lord_btn.custom_minimum_size = Vector2(44, 28)
	lord_btn.focus_mode = Control.FOCUS_NONE
	UIStyle.apply_button(lord_btn)
	UIStyle.apply_font(lord_btn, 11)
	lord_btn.pressed.connect(func():
		if lord_goto.is_valid():
			lord_goto.call(gate_name)
	)
	row.add_child(lord_btn)
	_cmd_opts[gate_name] = opt
	_lord_btns[gate_name] = lord_btn
	return row


func _rebuild_members() -> void:
	for c in _member_list.get_children():
		c.queue_free()
	for i in range(members.size()):
		_member_list.add_child(_make_member_row(i))


func _make_member_row(idx: int) -> Control:
	var m: Dictionary = members[idx]
	var host_row := Control.new()
	host_row.custom_minimum_size = Vector2(0, 44)

	var panel := PanelContainer.new()
	panel.set_anchors_preset(Control.PRESET_FULL_RECT)
	var psb := StyleBoxFlat.new()
	psb.bg_color = Color(0.1, 0.12, 0.18, 0.9)
	psb.border_color = Color(0.82, 0.68, 0.32, 0.35)
	psb.set_border_width_all(1)
	psb.set_corner_radius_all(4)
	psb.content_margin_left = 6
	psb.content_margin_right = 6
	psb.content_margin_top = 4
	psb.content_margin_bottom = 4
	panel.add_theme_stylebox_override("panel", psb)
	host_row.add_child(panel)

	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 6)
	panel.add_child(row)

	var avatar := ColorRect.new()
	avatar.custom_minimum_size = Vector2(28, 28)
	avatar.color = m.get("color", Color(0.3, 0.32, 0.4))
	row.add_child(avatar)

	var txt := VBoxContainer.new()
	txt.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	txt.add_theme_constant_override("separation", 0)
	row.add_child(txt)
	txt.add_child(UIStyle.label("%s · %s" % [str(m.get("name", "")), str(m.get("job", ""))], 11, COL_TEXT))
	var st := str(m.get("state", ""))
	var st_col := COL_OK
	if st == "대기":
		st_col = COL_WARN
	elif st == "부상":
		st_col = COL_BAD
	txt.add_child(UIStyle.label("%s  HP %d/%d" % [st, int(m.get("hp", 0)), int(m.get("max_hp", 1))], 10, st_col))

	var hit := Button.new()
	hit.set_anchors_preset(Control.PRESET_FULL_RECT)
	hit.flat = true
	hit.focus_mode = Control.FOCUS_NONE
	hit.modulate = Color(1, 1, 1, 0.01)
	hit.pressed.connect(func(): _on_member_clicked(idx))
	host_row.add_child(hit)
	return host_row


func apply_live_gates(live: Dictionary) -> void:
	for gate_name in live.keys():
		gates[gate_name] = live[gate_name]
		_refresh_gate_row(gate_name)


func set_lord_gate(gate: String) -> void:
	for g in _lord_btns.keys():
		var b: Button = _lord_btns[g]
		if b == null:
			continue
		b.text = "군주●" if str(g) == gate else "군주"


func move_faction_dots(atk_plate: Vector2, def_plate: Vector2, lord_plate: Vector2) -> void:
	_place_dot(_atk_dot, atk_plate)
	_place_dot(_def_dot, def_plate)
	_place_dot(_lord_dot, lord_plate)


func refresh_all() -> void:
	for gate_name in gates.keys():
		_refresh_gate_row(gate_name)
	for buff_id in buffs.keys():
		_refresh_buff_btn(buff_id)
	for i in range(items.size()):
		_refresh_item_btn(i)
	sync_minimap_view()


func _refresh_gate_row(gate_name: String) -> void:
	var g: Dictionary = gates.get(gate_name, {})
	var state := str(g.get("state", "정상"))
	var atk_hp := int(round(float(g.get("atk_hp", 0))))
	var atk_max := int(round(float(g.get("atk_max", 0))))
	var def_hp := int(round(float(g.get("def_hp", 0))))
	var def_max := int(round(float(g.get("def_max", 0))))

	var row: Control = _gate_rows.get(gate_name)
	if row != null:
		var state_lbl: Label = row.find_child("State", true, false) as Label
		var atk_lbl: Label = row.find_child("Atk", true, false) as Label
		var def_lbl: Label = row.find_child("Def", true, false) as Label
		var atk_hp_lbl: Label = row.find_child("AtkHp", true, false) as Label
		var def_hp_lbl: Label = row.find_child("DefHp", true, false) as Label
		if state_lbl:
			state_lbl.text = state
			if state == "정상":
				state_lbl.add_theme_color_override("font_color", COL_OK)
			elif state == "공격 중":
				state_lbl.add_theme_color_override("font_color", COL_WARN)
			else:
				state_lbl.add_theme_color_override("font_color", COL_BAD)
		if atk_lbl:
			atk_lbl.text = "우리 %d명" % int(g.get("atk", 0))
		if def_lbl:
			def_lbl.text = "상대 %d명" % int(g.get("def", 0))
		if atk_hp_lbl:
			atk_hp_lbl.text = "우리 HP %d / %d" % [atk_hp, maxi(atk_max, atk_hp)]
		if def_hp_lbl:
			def_hp_lbl.text = "상대 HP %d / %d" % [def_hp, maxi(def_max, def_hp)]

	var hp_row: Control = _hp_rows.get(gate_name)
	if hp_row != null:
		var hp_state: Label = hp_row.find_child("State", true, false) as Label
		if hp_state:
			hp_state.text = state
			if state == "정상":
				hp_state.add_theme_color_override("font_color", COL_OK)
			elif state == "공격 중":
				hp_state.add_theme_color_override("font_color", COL_WARN)
			else:
				hp_state.add_theme_color_override("font_color", COL_BAD)
		_set_hp_gauge(hp_row, "OursHp", float(atk_hp), float(maxi(atk_max, atk_hp)))
		_set_hp_gauge(hp_row, "TheirsHp", float(def_hp), float(maxi(def_max, def_hp)))


func _refresh_buff_btn(buff_id: String) -> void:
	var b: Button = _buff_btns.get(buff_id)
	if b == null:
		return
	var info: Dictionary = buffs[buff_id]
	var on := bool(info.get("active", false))
	b.text = "%s%s" % [str(info.get("name", "")), " ●" if on else ""]
	if on:
		b.add_theme_color_override("font_color", COL_GOLD)
	else:
		b.remove_theme_color_override("font_color")


func _refresh_item_btn(idx: int) -> void:
	if idx < 0 or idx >= _item_btns.size():
		return
	var row: Control = _item_btns[idx]
	var it: Dictionary = items[idx]
	var count_lbl: Label = row.find_child("Count", true, false) as Label
	if count_lbl:
		count_lbl.text = "×%d" % int(it.get("count", 0))
	var hit: Button = null
	for c in row.get_children():
		if c is Button:
			hit = c
			break
	if hit:
		hit.disabled = int(it.get("count", 0)) <= 0


func sync_minimap_view() -> void:
	if _minimap_view == null or not _get_cam.is_valid() or not _get_zoom.is_valid():
		return
	var cam: Vector2 = _get_cam.call()
	var zoom: float = float(_get_zoom.call())
	var vis := Vector2(1072, 776) / maxf(zoom, 0.01)
	var sx := MINIMAP_SIZE.x / MAP_FULL.x
	var sy := MINIMAP_SIZE.y / MAP_FULL.y
	_minimap_view.position = Vector2(cam.x * sx, cam.y * sy)
	_minimap_view.size = Vector2(vis.x * sx, vis.y * sy)


func _on_gate_clicked(gate_name: String) -> void:
	if AudioManager:
		AudioManager.play_ui_click()
	if lord_goto.is_valid():
		lord_goto.call(gate_name)
	else:
		var focus: Vector2 = GATE_CAM.get(gate_name, Vector2(2144, 1552))
		if camera_goto.is_valid():
			camera_goto.call(focus)
	var g: Dictionary = gates.get(gate_name, {})
	toast.call("군주가 %s에 나타났습니다 — 공격 %d / 수비 %d" % [
		gate_name, int(g.get("atk", 0)), int(g.get("def", 0)),
	])


func _on_buff_clicked(buff_id: String) -> void:
	if AudioManager:
		AudioManager.play_ui_click()
	if not buffs.has(buff_id):
		return
	buffs[buff_id]["active"] = not bool(buffs[buff_id].get("active", false))
	_refresh_buff_btn(buff_id)
	var info: Dictionary = buffs[buff_id]
	var on := bool(info.get("active", false))
	toast.call("%s %s" % [str(info.get("name", "")), "활성화" if on else "해제"])


func _on_item_clicked(idx: int) -> void:
	if AudioManager:
		AudioManager.play_ui_click()
	if idx < 0 or idx >= items.size():
		return
	var it: Dictionary = items[idx]
	var count := int(it.get("count", 0))
	if count <= 0:
		toast.call("%s 보유 수량이 없습니다." % str(it.get("name", "")))
		return
	it["count"] = count - 1
	items[idx] = it
	_refresh_item_btn(idx)
	toast.call("%s 사용 (−1, 남은 수량 %d)" % [str(it.get("name", "")), int(it.get("count", 0))])


func engage_all_gates() -> void:
	for gate_name in ["서문", "중문", "동문"]:
		if str(commands.get(gate_name, "")) == "성문 돌파":
			continue
		commands[gate_name] = "공격"
		var opt: OptionButton = _cmd_opts.get(gate_name) as OptionButton
		if opt == null:
			continue
		opt.set_block_signals(true)
		for i in range(opt.item_count):
			if opt.get_item_text(i) == "공격":
				opt.select(i)
				break
		opt.set_block_signals(false)


func _on_command_selected(gate_name: String, cmd: String) -> void:
	if AudioManager:
		AudioManager.play_ui_click()
	commands[gate_name] = cmd
	toast.call("%s 지휘 → %s" % [gate_name, cmd])


func _on_member_clicked(idx: int) -> void:
	if AudioManager:
		AudioManager.play_ui_click()
	if idx < 0 or idx >= members.size():
		return
	var m: Dictionary = members[idx]
	_detail_body.text = "%s\n직업: %s\nHP: %d / %d\n상태: %s" % [
		str(m.get("name", "")),
		str(m.get("job", "")),
		int(m.get("hp", 0)),
		int(m.get("max_hp", 0)),
		str(m.get("state", "")),
	]
	_detail_panel.visible = true
	toast.call("%s 상세 정보" % str(m.get("name", "")))


func _on_minimap_gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.pressed and mb.button_index == MOUSE_BUTTON_LEFT:
			_goto_minimap(mb.position)
			_minimap.accept_event()
	elif event is InputEventMouseMotion:
		var mm := event as InputEventMouseMotion
		if mm.button_mask & MOUSE_BUTTON_MASK_LEFT:
			_goto_minimap(mm.position)
			_minimap.accept_event()


func _goto_minimap(local_pos: Vector2) -> void:
	var mx := clampf(local_pos.x, 0.0, MINIMAP_SIZE.x) / MINIMAP_SIZE.x * MAP_FULL.x
	var my := clampf(local_pos.y, 0.0, MINIMAP_SIZE.y) / MINIMAP_SIZE.y * MAP_FULL.y
	if camera_goto.is_valid():
		camera_goto.call(Vector2(mx, my))

