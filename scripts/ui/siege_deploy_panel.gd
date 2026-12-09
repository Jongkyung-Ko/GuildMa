extends Control

## Full-screen deploy picker. Does not change the siege chrome layout underneath.

signal start_battle

const GATES := ["서문", "중문", "동문"]
const DESIGN := Vector2(1648, 928)
const PANEL_SIZE := Vector2(1040, 700)

var battle = null
var _gate := "서문"
var _filter := ""
var _sort := "cp"
var _list: VBoxContainer
var _gate_btns: Dictionary = {}
var _status: Label
var _dim: ColorRect
var _panel: PanelContainer


func open(p_battle) -> void:
	battle = p_battle
	visible = true
	_layout()
	_rebuild()


func set_gate(gate: String) -> void:
	if gate in GATES:
		_select_gate(gate)
		if visible:
			_rebuild()


func _ready() -> void:
	mouse_filter = MOUSE_FILTER_STOP
	_dim = ColorRect.new()
	_dim.color = Color(0.02, 0.03, 0.06, 0.82)
	_dim.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(_dim)

	_panel = PanelContainer.new()
	var panel := _panel
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.08, 0.1, 0.16, 0.98)
	sb.border_color = Color(0.82, 0.68, 0.32)
	sb.set_border_width_all(2)
	sb.set_corner_radius_all(6)
	sb.content_margin_left = 16
	sb.content_margin_right = 16
	sb.content_margin_top = 12
	sb.content_margin_bottom = 12
	panel.add_theme_stylebox_override("panel", sb)
	add_child(panel)

	var root := VBoxContainer.new()
	root.add_theme_constant_override("separation", 8)
	panel.add_child(root)
	root.add_child(UIStyle.label("병력 투입 — 성문별 최대 10명", 18, UIStyle.GOLD_BRIGHT))
	root.add_child(UIStyle.label("이름 · 직업 · CP. 이미 배치된 길드원은 배치 성문이 표시됩니다.", 12, UIStyle.TEXT_DIM))

	var gates := HBoxContainer.new()
	gates.add_theme_constant_override("separation", 8)
	root.add_child(gates)
	for g in GATES:
		var b := Button.new()
		b.text = g
		b.toggle_mode = true
		b.custom_minimum_size = Vector2(120, 36)
		UIStyle.apply_button(b)
		b.pressed.connect(_on_gate_pressed.bind(g))
		gates.add_child(b)
		_gate_btns[g] = b

	var tools := HBoxContainer.new()
	tools.add_theme_constant_override("separation", 8)
	root.add_child(tools)
	tools.add_child(UIStyle.label("직군", 12))
	var job_opt := OptionButton.new()
	job_opt.add_item("전체")
	job_opt.set_item_metadata(0, "")
	var jobs := [["탱커", "tank"], ["딜러", "dps"], ["힐러", "healer"], ["마법사", "mage"]]
	for i in range(jobs.size()):
		job_opt.add_item(jobs[i][0])
		job_opt.set_item_metadata(i + 1, jobs[i][1])
	job_opt.item_selected.connect(func(idx: int):
		_filter = str(job_opt.get_item_metadata(idx))
		_rebuild()
	)
	tools.add_child(job_opt)
	tools.add_child(UIStyle.label("정렬", 12))
	var sort_opt := OptionButton.new()
	sort_opt.add_item("CP")
	sort_opt.add_item("레벨")
	sort_opt.add_item("이름")
	sort_opt.item_selected.connect(func(idx: int):
		_sort = ["cp", "level", "name"][idx]
		_rebuild()
	)
	tools.add_child(sort_opt)
	var close_b := Button.new()
	close_b.text = "닫기"
	UIStyle.apply_button(close_b)
	close_b.pressed.connect(func(): visible = false)
	tools.add_child(close_b)

	_status = UIStyle.label("", 12, UIStyle.GOLD_BRIGHT)
	root.add_child(_status)

	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size = Vector2(980, 390)
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	root.add_child(scroll)
	_list = VBoxContainer.new()
	_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_list.add_theme_constant_override("separation", 4)
	scroll.add_child(_list)
	var start_b := Button.new()
	start_b.text = "전투 시작"
	start_b.custom_minimum_size = Vector2(180, 40)
	UIStyle.apply_button(start_b)
	start_b.pressed.connect(func():
		visible = false
		start_battle.emit()
	)
	root.add_child(start_b)
	_layout()
	_select_gate("서문")


func _layout() -> void:
	## Design plate is 1648×928. Center the dialog with explicit pixels
	## so a zero-size parent cannot shove it into the top-left corner.
	position = Vector2.ZERO
	size = DESIGN
	custom_minimum_size = DESIGN
	if _dim:
		_dim.position = Vector2.ZERO
		_dim.size = DESIGN
	if _panel:
		_panel.position = (DESIGN - PANEL_SIZE) * 0.5
		_panel.size = PANEL_SIZE
		_panel.custom_minimum_size = PANEL_SIZE


func _on_gate_pressed(gate: String) -> void:
	_select_gate(gate)
	_rebuild()


func _select_gate(gate: String) -> void:
	_gate = gate
	for g in _gate_btns.keys():
		(_gate_btns[g] as Button).button_pressed = g == gate


func _rebuild() -> void:
	if _list == null or battle == null:
		return
	for c in _list.get_children():
		c.queue_free()
	var rows: Array = battle.roster.duplicate()
	if _filter != "":
		var filtered: Array = []
		for m in rows:
			if str(m.get("job", "")) == _filter:
				filtered.append(m)
		rows = filtered
	rows.sort_custom(_cmp)
	var placed: int = int(battle.attackers[_gate].size()) if battle.attackers.has(_gate) else 0
	_status.text = "%s 배치 %d / %d" % [_gate, placed, 10]
	for m in rows:
		_list.add_child(_row(m))


func _cmp(a: Dictionary, b: Dictionary) -> bool:
	if _sort == "level":
		if int(a.get("level", 1)) == int(b.get("level", 1)):
			return battle._cp_of(a) > battle._cp_of(b)
		return int(a.get("level", 1)) > int(b.get("level", 1))
	if _sort == "name":
		return str(a.get("name", "")) < str(b.get("name", ""))
	if battle._cp_of(a) == battle._cp_of(b):
		return int(a.get("level", 1)) > int(b.get("level", 1))
	return battle._cp_of(a) > battle._cp_of(b)


func _row(m: Dictionary) -> Control:
	var sid := str(m.get("id", ""))
	var assigned: String = str(battle.gate_of(sid))
	var host := PanelContainer.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.12, 0.14, 0.2, 0.95)
	sb.content_margin_left = 8
	sb.content_margin_right = 8
	sb.content_margin_top = 6
	sb.content_margin_bottom = 6
	host.add_theme_stylebox_override("panel", sb)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	host.add_child(row)
	row.add_child(UIStyle.label(str(m.get("name", "")), 14))
	row.add_child(UIStyle.label(UIStyle.job_name(str(m.get("job", ""))), 13, UIStyle.TEXT_DIM))
	row.add_child(UIStyle.label("Lv.%d" % int(m.get("level", 1)), 13))
	row.add_child(UIStyle.label("CP %d" % battle._cp_of(m), 13, UIStyle.GOLD_BRIGHT))
	var mark := "미배치"
	var col := UIStyle.TEXT_DIM
	if assigned != "":
		mark = "%s 배치됨" % assigned
		col = Color(0.95, 0.55, 0.35)
	row.add_child(UIStyle.label(mark, 13, col))
	var sp := Control.new()
	sp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(sp)
	var b := Button.new()
	if assigned == _gate:
		b.text = "해제"
	elif assigned != "":
		b.text = "%s으로" % _gate
	else:
		b.text = "배치"
	b.custom_minimum_size = Vector2(110, 32)
	UIStyle.apply_button(b)
	b.pressed.connect(_on_assign.bind(sid))
	row.add_child(b)
	return host


func _on_assign(source_id: String) -> void:
	var err := str(battle.deploy(_gate, source_id))
	if err != "":
		_status.text = err
	_rebuild()
