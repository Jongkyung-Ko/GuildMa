extends ColorRect
class_name PartyDutyResultPanel

## Centered duty-result popup. Shows each member's status and EXP, plus gold, reputation, and items.

signal closed

var _report: Dictionary = {}
var _dense: bool = false


func _ready() -> void:
	color = Color(0.02, 0.03, 0.06, 0.38)
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	z_index = 90
	visible = false
	resized.connect(_fit_panel)


func show_report(report: Dictionary) -> void:
	_report = report.duplicate(true)
	var win := Vector2(DisplayServer.window_get_size())
	if win.x < 8.0 or win.y < 8.0:
		win = get_viewport_rect().size
	_dense = win.y <= 420.0 or (win.x > 0.0 and win.x / maxf(win.y, 1.0) >= 2.0)
	_rebuild()
	visible = true
	move_to_front()
	_fit_panel()
	call_deferred("_fit_panel")


func _fit_panel() -> void:
	var panel := get_node_or_null("DutyResultPanel") as Control
	if panel == null:
		return
	# Overlay is laid out in viewport pixels. Window pixels diverge under stretch,
	# which pushed the popup off-center on short landscape.
	var view := size
	if view.x < 8.0 or view.y < 8.0:
		view = get_viewport_rect().size
	var margin := 28.0 if _dense else 48.0
	var panel_w := minf(view.x * (0.58 if _dense else 0.46), view.x - margin * 2.0)
	var panel_h := minf(view.y * (0.78 if _dense else 0.62), view.y - margin * 2.0)
	panel_w = maxf(panel_w, minf(420.0, view.x - margin * 2.0))
	panel_h = maxf(panel_h, minf(240.0, view.y - margin * 2.0))
	panel.set_anchors_preset(PRESET_TOP_LEFT)
	panel.position = Vector2((view.x - panel_w) * 0.5, (view.y - panel_h) * 0.5)
	panel.size = Vector2(panel_w, panel_h)
	panel.custom_minimum_size = Vector2.ZERO
	panel.clip_contents = true


func _rebuild() -> void:
	for child in get_children():
		child.free()
	var panel := UIStyle.make_panel(true)
	panel.name = "DutyResultPanel"
	panel.mouse_filter = Control.MOUSE_FILTER_STOP
	panel.clip_contents = true
	add_child(panel)

	var root := VBoxContainer.new()
	root.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	root.offset_left = 10
	root.offset_top = 8
	root.offset_right = -10
	root.offset_bottom = -8
	root.add_theme_constant_override("separation", 4 if _dense else 8)
	panel.add_child(root)

	var title := UIStyle.label("%s 업무 결과" % str(_report.get("party_label", "파티")), 16 if _dense else 22, UIStyle.GOLD_BRIGHT)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	root.add_child(title)

	var outcome := "성공" if bool(_report.get("success", false)) else "실패"
	var summary := UIStyle.label("%s · %s · %s · %s" % [
		str(_report.get("duty_label", "")),
		str(_report.get("target", "")),
		outcome,
		str(_report.get("time", "")),
	], 12 if _dense else 15, UIStyle.OK if bool(_report.get("success", false)) else UIStyle.DANGER)
	summary.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	summary.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	root.add_child(summary)

	var rewards := UIStyle.label(_reward_line(), 12 if _dense else 15, UIStyle.TEXT)
	rewards.name = "DutyResultRewards"
	rewards.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	rewards.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	root.add_child(rewards)

	var scroll := ScrollContainer.new()
	scroll.name = "DutyResultMembers"
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.custom_minimum_size = Vector2(0, 64 if _dense else 120)
	root.add_child(scroll)

	var list := VBoxContainer.new()
	list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	list.add_theme_constant_override("separation", 4 if _dense else 6)
	scroll.add_child(list)

	var rows: Array = _report.get("member_results", [])
	if typeof(rows) != TYPE_ARRAY or rows.is_empty():
		list.add_child(UIStyle.label("파티원 결과가 없습니다.", 12 if _dense else 14, UIStyle.TEXT))
	else:
		for row in rows:
			if typeof(row) != TYPE_DICTIONARY:
				continue
			list.add_child(_member_row(row))

	var close_b := Button.new()
	close_b.name = "DutyResultClose"
	close_b.text = "확인"
	close_b.custom_minimum_size = Vector2(120, 28 if _dense else 36)
	close_b.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	close_b.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	UIStyle.apply_button(close_b)
	close_b.pressed.connect(_on_close)
	root.add_child(close_b)


func _reward_line() -> String:
	var gold := int(_report.get("gold", 0))
	var rep := int(_report.get("reputation", 0))
	var items: Array = _report.get("items", [])
	var item_bits: PackedStringArray = []
	if typeof(items) == TYPE_ARRAY:
		for entry in items:
			if typeof(entry) != TYPE_DICTIONARY:
				continue
			item_bits.append("%s ×%d" % [str(entry.get("name", entry.get("id", ""))), int(entry.get("qty", 0))])
	var item_text := "없음" if item_bits.is_empty() else ", ".join(item_bits)
	return "골드 %d G    명성 %d    아이템 %s" % [gold, rep, item_text]


func _member_row(row: Dictionary) -> Control:
	var box := PanelContainer.new()
	box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var line := UIStyle.label(_member_line(row), 11 if _dense else 14, UIStyle.DANGER if bool(row.get("injured", false)) else UIStyle.TEXT)
	line.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	box.add_child(line)
	return box


func _member_line(row: Dictionary) -> String:
	var job := UIStyle.job_name(str(row.get("job", "")))
	var level_before := int(row.get("level_before", 1))
	var level_after := int(row.get("level_after", level_before))
	var level_text := "Lv.%d" % level_after
	if level_after > level_before:
		level_text = "Lv.%d → Lv.%d" % [level_before, level_after]
	var exp_after := int(row.get("exp_after", 0))
	var need := int(row.get("exp_to_next", 0))
	var exp_text := "경험치 +%d" % int(row.get("exp_gained", 0))
	if need > 0:
		exp_text += "  (%d/%d)" % [exp_after, need]
	return "%s  %s  %s  %s  상태 %s" % [
		str(row.get("name", "")),
		job,
		level_text,
		exp_text,
		str(row.get("status", "정상")),
	]


func _on_close() -> void:
	var report_id := str(_report.get("id", ""))
	visible = false
	if report_id != "":
		GameState.mark_duty_report_seen(report_id)
	closed.emit()
