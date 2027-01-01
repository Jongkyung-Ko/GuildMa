extends Control

## Large centered boss HP bar + phase / skill labels.

var _boss: Node = null
var _bar: ProgressBar
var _name_l: Label
var _phase_l: Label
var _skill_l: Label
var _hp_l: Label
var _panel: PanelContainer


func bind_boss(boss: Node) -> void:
	_boss = boss
	if _boss != null and _boss.has_signal("phase_changed") and not _boss.phase_changed.is_connected(_on_phase):
		_boss.phase_changed.connect(_on_phase)
	if _boss != null and _boss.has_signal("skill_used") and not _boss.skill_used.is_connected(_on_skill):
		_boss.skill_used.connect(_on_skill)
	visible = _boss != null
	_refresh()


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_preset(Control.PRESET_TOP_WIDE)
	offset_top = 72
	offset_bottom = 122
	offset_left = 180
	offset_right = -280

	add_to_group(&"boss_hud")
	var panel := PanelContainer.new()
	_panel = panel
	panel.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var sb := UIStyle.hud_style()
	sb.content_margin_top = 6
	sb.content_margin_bottom = 6
	panel.add_theme_stylebox_override("panel", sb)
	add_child(panel)

	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 3)
	panel.add_child(col)

	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	col.add_child(row)
	_name_l = Label.new()
	_name_l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_name_l.add_theme_font_size_override("font_size", 16)
	_name_l.add_theme_color_override("font_color", UIStyle.GOLD_BRIGHT)
	row.add_child(_name_l)
	_phase_l = Label.new()
	_phase_l.add_theme_font_size_override("font_size", 13)
	_phase_l.add_theme_color_override("font_color", Color(0.85, 0.75, 1.0))
	row.add_child(_phase_l)

	_bar = ProgressBar.new()
	_bar.min_value = 0
	_bar.max_value = 100
	_bar.value = 100
	_bar.show_percentage = false
	_bar.custom_minimum_size = Vector2(0, 8)
	_bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	UIStyle.style_bar(_bar, Color(0.85, 0.22, 0.28))
	col.add_child(_bar)

	var bottom := HBoxContainer.new()
	bottom.add_theme_constant_override("separation", 12)
	col.add_child(bottom)
	_hp_l = UIStyle.number_label("", 18 if UIStyle.is_big_text() else 14)
	bottom.add_child(_hp_l)
	_skill_l = Label.new()
	_skill_l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_skill_l.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_skill_l.add_theme_font_size_override("font_size", 12)
	_skill_l.add_theme_color_override("font_color", Color(0.75, 0.85, 1.0))
	bottom.add_child(_skill_l)

	var ui: Node = null
	var ml := Engine.get_main_loop()
	if ml:
		ui = ml.root.get_node_or_null("/root/UIStyle")
	if ui != null and ui.has_method("apply_font"):
		ui.apply_font(_name_l, 16)
		_name_l.add_theme_font_override("font", ui.ui_font_bold)
		ui.apply_font(_phase_l, 13)
		ui.apply_font(_skill_l, 12)


func bottom_px() -> float:
	## Lower edge in screen pixels; damage numbers stay below it.
	return _panel.get_global_rect().end.y if is_visible_in_tree() else 0.0


func _process(_delta: float) -> void:
	_refresh()


func _refresh() -> void:
	if _boss == null or not is_instance_valid(_boss):
		visible = false
		return
	visible = true
	_name_l.text = str(_boss.display_name)
	_bar.max_value = float(_boss.hp_max)
	_bar.value = float(_boss.hp)
	_hp_l.text = "%d / %d" % [int(_boss.hp), int(_boss.hp_max)]
	if _boss.get("phase_label") != null:
		_phase_l.text = str(_boss.phase_label)
	if bool(_boss.is_dead):
		_skill_l.text = tr("COMBAT_DEFEATED")
		_bar.value = 0


func _on_phase(_pid: String, label: String) -> void:
	_phase_l.text = label


func _on_skill(_sid: String, sname: String) -> void:
	_skill_l.text = sname
