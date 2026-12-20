extends ColorRect
class_name PartyDutyResultPanel

## Centered duty-result popup. Portraits, EXP gauges, and item icons carry the result.

signal closed

const PORTRAIT_DIR := "res://assets/sprites/characters/"
const DETAIL_PORTRAIT_DIR := "res://assets/sprites/characters/party_detail/"
const DETAIL_PORTRAIT := {
	"lord": "portrait_lord_aren.png",
	"tank": "portrait_tank_garen.png",
	"dps": "portrait_dps_risa.png",
	"healer": "portrait_healer_seira.png",
	"mage": "portrait_mage_kai.png",
}
const ICON_GOLD := "res://assets/sprites/icons/gold.png"
const ICON_REP := "res://assets/sprites/icons/rep.png"
const ItemUIScript = preload("res://scripts/ui/item_ui.gd")

var _report: Dictionary = {}
var _dense: bool = false


func _ready() -> void:
	color = Color(0.02, 0.03, 0.06, 0.42)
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
	var margin := 24.0 if _dense else 40.0
	var panel_w := minf(view.x * (0.72 if _dense else 0.52), view.x - margin * 2.0)
	var panel_h := minf(view.y * (0.86 if _dense else 0.72), view.y - margin * 2.0)
	panel_w = maxf(panel_w, minf(480.0, view.x - margin * 2.0))
	panel_h = maxf(panel_h, minf(280.0, view.y - margin * 2.0))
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
	var panel_style := panel.get_theme_stylebox("panel")
	if panel_style is StyleBoxFlat:
		var opaque := (panel_style as StyleBoxFlat).duplicate() as StyleBoxFlat
		opaque.bg_color.a = 1.0
		panel.add_theme_stylebox_override("panel", opaque)
	add_child(panel)

	var root := VBoxContainer.new()
	root.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	root.offset_left = 12
	root.offset_top = 8
	root.offset_right = -12
	root.offset_bottom = -8
	root.add_theme_constant_override("separation", 6 if _dense else 8)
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

	root.add_child(_reward_row())

	var scroll := ScrollContainer.new()
	scroll.name = "DutyResultMembers"
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.custom_minimum_size = Vector2(0, 88 if _dense else 160)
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
	close_b.custom_minimum_size = Vector2(120, 28 if _dense else 36)
	close_b.pressed.connect(_on_close)
	root.add_child(close_b)


func _reward_row() -> Control:
	var row := HBoxContainer.new()
	row.name = "DutyResultRewards"
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 8 if _dense else 12)
	row.add_child(_reward_chip(ICON_GOLD, "+%d G" % int(_report.get("gold", 0))))
	row.add_child(_reward_chip(ICON_REP, "명성 +%d" % int(_report.get("reputation", 0))))
	var items: Array = _report.get("items", [])
	var shown := 0
	if typeof(items) == TYPE_ARRAY:
		for entry in items:
			if typeof(entry) != TYPE_DICTIONARY:
				continue
			row.add_child(_item_chip(entry))
			shown += 1
	if shown == 0:
		row.add_child(UIStyle.label("아이템 없음", 12 if _dense else 14, UIStyle.TEXT_DIM))
	return row


func _reward_chip(icon_path: String, text: String) -> Control:
	var chip := HBoxContainer.new()
	chip.add_theme_constant_override("separation", 4)
	chip.add_child(_icon(icon_path, 22 if _dense else 28))
	chip.add_child(UIStyle.label(text, 12 if _dense else 15, UIStyle.GOLD_BRIGHT))
	return chip


func _item_chip(entry: Dictionary) -> Control:
	var chip := HBoxContainer.new()
	chip.add_theme_constant_override("separation", 4)
	var item_id := str(entry.get("id", ""))
	var item: Dictionary = GameState.get_item(item_id)
	if item.is_empty():
		item = {"id": item_id, "name": str(entry.get("name", item_id))}
	var tex: Texture2D = ItemUIScript.load_icon(item)
	var icon := TextureRect.new()
	icon.texture = tex
	icon.custom_minimum_size = Vector2(26 if _dense else 32, 26 if _dense else 32)
	icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	icon.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	chip.add_child(icon)
	var label := "%s ×%d" % [str(entry.get("name", item.get("name", item_id))), int(entry.get("qty", 0))]
	chip.add_child(UIStyle.label(label, 12 if _dense else 14, UIStyle.TEXT))
	return chip


func _member_row(row: Dictionary) -> Control:
	var box := PanelContainer.new()
	box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var line := HBoxContainer.new()
	line.add_theme_constant_override("separation", 8 if _dense else 10)
	box.add_child(line)

	var face := TextureRect.new()
	face.name = "DutyResultPortrait"
	face.texture = _portrait_for(row)
	var face_size := 40.0 if _dense else 56.0
	face.custom_minimum_size = Vector2(face_size, face_size)
	face.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	face.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	face.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	line.add_child(face)

	var meta := VBoxContainer.new()
	meta.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	meta.add_theme_constant_override("separation", 2)
	line.add_child(meta)

	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 8)
	meta.add_child(head)
	var injured := bool(row.get("injured", false))
	head.add_child(UIStyle.label(str(row.get("name", "")), 13 if _dense else 16, UIStyle.DANGER if injured else UIStyle.GOLD_BRIGHT))
	head.add_child(UIStyle.label(UIStyle.job_name(str(row.get("job", ""))), 11 if _dense else 13, UIStyle.TEXT_DIM))
	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(spacer)
	head.add_child(UIStyle.label(str(row.get("status", "정상")), 11 if _dense else 13, UIStyle.DANGER if injured else UIStyle.OK))

	var level_before := int(row.get("level_before", 1))
	var level_after := int(row.get("level_after", level_before))
	var level_text := "Lv.%d" % level_after
	if level_after > level_before:
		level_text = "Lv.%d → Lv.%d" % [level_before, level_after]
	var level_row := HBoxContainer.new()
	level_row.add_theme_constant_override("separation", 8)
	meta.add_child(level_row)
	level_row.add_child(UIStyle.label(level_text, 11 if _dense else 13, UIStyle.TEXT))
	if level_after > level_before:
		level_row.add_child(UIStyle.label("레벨 업", 11 if _dense else 13, UIStyle.GOLD_BRIGHT))
	var gained := int(row.get("exp_gained", 0))
	var exp_after := int(row.get("exp_after", 0))
	var need := int(row.get("exp_to_next", 0))
	var exp_caption := "EXP +%d" % gained
	if need > 0:
		exp_caption += "   %d/%d" % [exp_after, need]
	else:
		exp_caption += "   최대"
	level_row.add_child(UIStyle.label(exp_caption, 11 if _dense else 13, UIStyle.TEXT_DIM))

	meta.add_child(_exp_gauge(row))
	return box


func _exp_gauge(row: Dictionary) -> Control:
	var gauge := ExpGauge.new()
	gauge.name = "DutyResultExpGauge"
	gauge.custom_minimum_size = Vector2(0, 10 if _dense else 14)
	gauge.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var level_before := int(row.get("level_before", 1))
	var level_after := int(row.get("level_after", level_before))
	var need_after := int(row.get("exp_to_next", 0))
	var need_before := int(row.get("exp_need_before", 0))
	if need_before <= 0:
		need_before = GameState.exp_to_next_level(level_before)
	var exp_before := int(row.get("exp_before", 0))
	var exp_after := int(row.get("exp_after", 0))
	if level_after > level_before or need_before <= 0:
		gauge.before_ratio = 0.0
		gauge.after_ratio = 1.0 if need_after <= 0 else clampf(float(exp_after) / float(need_after), 0.0, 1.0)
		gauge.leveled = level_after > level_before
	else:
		gauge.before_ratio = clampf(float(exp_before) / float(need_before), 0.0, 1.0)
		gauge.after_ratio = clampf(float(exp_after) / float(need_before), 0.0, 1.0)
		gauge.leveled = false
	return gauge


func _portrait_for(row: Dictionary) -> Texture2D:
	var custom := str(row.get("portrait", ""))
	if custom == "":
		var member: Dictionary = GameState.get_member_by_id(str(row.get("id", "")))
		custom = str(member.get("portrait", ""))
	if custom != "" and ResourceLoader.exists(custom):
		return load(custom) as Texture2D
	var job := str(row.get("job", "lord"))
	var face_name := str(DETAIL_PORTRAIT.get(job, ""))
	if face_name != "":
		var face_path := DETAIL_PORTRAIT_DIR + face_name
		if ResourceLoader.exists(face_path):
			return load(face_path) as Texture2D
	var job_path := PORTRAIT_DIR + "portrait_%s.png" % job
	if ResourceLoader.exists(job_path):
		return load(job_path) as Texture2D
	return load(PORTRAIT_DIR + "portrait_lord.png") as Texture2D


func _icon(path: String, px: float) -> TextureRect:
	var icon := TextureRect.new()
	if path != "" and ResourceLoader.exists(path):
		icon.texture = load(path) as Texture2D
	icon.custom_minimum_size = Vector2(px, px)
	icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	icon.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	return icon


func _on_close() -> void:
	var report_id := str(_report.get("id", ""))
	visible = false
	if report_id != "":
		GameState.mark_duty_report_seen(report_id)
	closed.emit()


class ExpGauge extends Control:
	var before_ratio: float = 0.0
	var after_ratio: float = 0.0
	var leveled: bool = false

	func _ready() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		resized.connect(queue_redraw)

	func _draw() -> void:
		var track := Rect2(Vector2.ZERO, size)
		draw_rect(track, Color(0.08, 0.09, 0.12, 0.95), true)
		var fill_before := clampf(before_ratio, 0.0, 1.0)
		var fill_after := clampf(after_ratio, 0.0, 1.0)
		if fill_before > 0.0:
			draw_rect(Rect2(Vector2.ZERO, Vector2(size.x * fill_before, size.y)), Color(0.28, 0.42, 0.62, 1.0), true)
		if fill_after > fill_before:
			var x := size.x * fill_before
			draw_rect(Rect2(Vector2(x, 0.0), Vector2(size.x * (fill_after - fill_before), size.y)), Color(0.95, 0.78, 0.28, 1.0), true)
		elif leveled and fill_after > 0.0:
			draw_rect(Rect2(Vector2.ZERO, Vector2(size.x * fill_after, size.y)), Color(0.95, 0.78, 0.28, 1.0), true)
		draw_rect(track, Color(0.82, 0.68, 0.32, 0.9), false, 1.0)
