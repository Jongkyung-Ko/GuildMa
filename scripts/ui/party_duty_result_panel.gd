extends ColorRect
class_name PartyDutyResultPanel

## Centered duty-result popup. Portraits, EXP gauges, and item icons carry the result.

const I18n = preload("res://scripts/core/i18n.gd")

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
var _short: bool = false


func _font(short_size: int, dense_size: int, normal_size: int) -> int:
	if _short:
		return short_size
	return dense_size if _dense else normal_size


func _px(short_size: float, dense_size: float, normal_size: float) -> float:
	if _short:
		return short_size
	return dense_size if _dense else normal_size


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
	_short = win.y <= 420.0
	_dense = _short or (win.x > 0.0 and win.x / maxf(win.y, 1.0) >= 2.0)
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
	var margin := 16.0 if _short else (20.0 if _dense else 36.0)
	var panel_w := minf(view.x * (0.72 if _short else (0.56 if _dense else 0.38)), view.x - margin * 2.0)
	var panel_h := minf(view.y * (0.86 if _short else (0.74 if _dense else 0.64)), view.y - margin * 2.0)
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
	var panel_style := panel.get_theme_stylebox("panel")
	if panel_style is StyleBoxFlat:
		var opaque := (panel_style as StyleBoxFlat).duplicate() as StyleBoxFlat
		opaque.bg_color.a = 1.0
		panel.add_theme_stylebox_override("panel", opaque)
	add_child(panel)

	var root := VBoxContainer.new()
	root.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	root.offset_left = 8
	root.offset_top = 6
	root.offset_right = -8
	root.offset_bottom = -6
	root.add_theme_constant_override("separation", 6 if _short else (4 if _dense else 6))
	panel.add_child(root)

	var title := UIStyle.label(tr("DUTY_DUTY_RESULT") % I18n.a(str(_report.get("party_label", tr("COMMON_PARTY")))), _font(26, 14, 18), UIStyle.GOLD_BRIGHT)
	title.add_theme_font_size_override("font_size", _font(26, 14, 18))
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	root.add_child(title)

	var outcome := tr("COMMON_SUCCESS") if bool(_report.get("success", false)) else tr("COMMON_FAILURE")
	var summary := UIStyle.label("%s · %s · %s · %s" % I18n.a([
		str(_report.get("duty_label", "")),
		str(_report.get("target", "")),
		outcome,
		str(_report.get("time", "")),
	]), _font(20, 11, 13), UIStyle.OK if bool(_report.get("success", false)) else UIStyle.DANGER)
	summary.add_theme_font_size_override("font_size", _font(20, 11, 13))
	summary.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	summary.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	root.add_child(summary)

	root.add_child(_reward_row())

	var scroll := ScrollContainer.new()
	scroll.name = "DutyResultMembers"
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.custom_minimum_size = Vector2(0, _px(160.0, 72.0, 120.0))
	root.add_child(scroll)

	var list := VBoxContainer.new()
	list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	list.add_theme_constant_override("separation", 3 if _dense else 4)
	scroll.add_child(list)

	var rows: Array = _report.get("member_results", [])
	if typeof(rows) != TYPE_ARRAY or rows.is_empty():
		var empty := UIStyle.label(tr("DUTY_NO_MEMBER_RESULTS"), _font(20, 12, 14), UIStyle.TEXT)
		empty.add_theme_font_size_override("font_size", _font(20, 12, 14))
		list.add_child(empty)
	else:
		for row in rows:
			if typeof(row) != TYPE_DICTIONARY:
				continue
			list.add_child(_member_row(row))

	var close_b := Button.new()
	close_b.name = "DutyResultClose"
	close_b.text = tr("COMMON_OK")
	var close_size := Vector2(140, 48) if _short else Vector2(96, 24 if _dense else 30)
	close_b.custom_minimum_size = close_size
	close_b.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	close_b.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	UIStyle.apply_button(close_b)
	close_b.custom_minimum_size = close_size
	if _short:
		close_b.add_theme_font_size_override("font_size", 22)
	close_b.pressed.connect(_on_close)
	root.add_child(close_b)


func _reward_row() -> Control:
	var row := HBoxContainer.new()
	row.name = "DutyResultRewards"
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 12 if _short else (8 if _dense else 12))
	row.add_child(_reward_chip(ICON_GOLD, "+%d G" % int(_report.get("gold", 0))))
	row.add_child(_reward_chip(ICON_REP, tr("DUTY_FAME") % int(_report.get("reputation", 0))))
	var items: Array = _report.get("items", [])
	var shown := 0
	if typeof(items) == TYPE_ARRAY:
		for entry in items:
			if typeof(entry) != TYPE_DICTIONARY:
				continue
			row.add_child(_item_chip(entry))
			shown += 1
	if shown == 0:
		var none := UIStyle.label(tr("DUTY_NO_ITEMS"), _font(20, 12, 14), UIStyle.TEXT_DIM)
		none.add_theme_font_size_override("font_size", _font(20, 12, 14))
		row.add_child(none)
	return row


func _reward_chip(icon_path: String, text: String) -> Control:
	var chip := HBoxContainer.new()
	chip.add_theme_constant_override("separation", 4)
	chip.add_child(_icon(icon_path, _px(28.0, 18.0, 22.0)))
	var reward_label := UIStyle.label(text, _font(20, 11, 13), UIStyle.GOLD_BRIGHT)
	reward_label.add_theme_font_size_override("font_size", _font(20, 11, 13))
	chip.add_child(reward_label)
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
	var item_px := _px(32.0, 22.0, 26.0)
	icon.custom_minimum_size = Vector2(item_px, item_px)
	icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	icon.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	chip.add_child(icon)
	var label := "%s ×%d" % I18n.a([str(entry.get("name", item.get("name", item_id))), int(entry.get("qty", 0))])
	var item_label := UIStyle.label(label, _font(20, 11, 13), UIStyle.TEXT)
	item_label.add_theme_font_size_override("font_size", _font(20, 11, 13))
	chip.add_child(item_label)
	return chip


func _member_row(row: Dictionary) -> Control:
	var box := PanelContainer.new()
	box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var line := HBoxContainer.new()
	line.add_theme_constant_override("separation", 12 if _short else (8 if _dense else 10))
	box.add_child(line)

	var face := TextureRect.new()
	face.name = "DutyResultPortrait"
	face.texture = _portrait_for(row)
	var face_size := _px(52.0, 32.0, 42.0)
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
	var name_label := UIStyle.label(str(row.get("name", "")), _font(22, 12, 14), UIStyle.DANGER if injured else UIStyle.GOLD_BRIGHT)
	name_label.add_theme_font_size_override("font_size", _font(22, 12, 14))
	head.add_child(name_label)
	var job_label := UIStyle.label(UIStyle.job_name(str(row.get("job", ""))), _font(18, 11, 13), UIStyle.TEXT_DIM)
	job_label.add_theme_font_size_override("font_size", _font(18, 11, 13))
	head.add_child(job_label)
	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(spacer)
	var status_label := UIStyle.label(str(row.get("status", tr("DUTY_OK"))), _font(18, 11, 13), UIStyle.DANGER if injured else UIStyle.OK)
	status_label.add_theme_font_size_override("font_size", _font(18, 11, 13))
	head.add_child(status_label)

	var level_before := int(row.get("level_before", 1))
	var level_after := int(row.get("level_after", level_before))
	var level_text := "Lv.%d" % level_after
	if level_after > level_before:
		level_text = "Lv.%d → Lv.%d" % [level_before, level_after]
	var level_row := HBoxContainer.new()
	level_row.add_theme_constant_override("separation", 8)
	meta.add_child(level_row)
	var level_label := UIStyle.label(level_text, _font(18, 11, 13), UIStyle.TEXT)
	level_label.add_theme_font_size_override("font_size", _font(18, 11, 13))
	level_row.add_child(level_label)
	if level_after > level_before:
		var up_label := UIStyle.label(tr("DUTY_LEVEL_UP"), _font(18, 11, 13), UIStyle.GOLD_BRIGHT)
		up_label.add_theme_font_size_override("font_size", _font(18, 11, 13))
		level_row.add_child(up_label)
	var gained := int(row.get("exp_gained", 0))
	var exp_after := int(row.get("exp_after", 0))
	var need := int(row.get("exp_to_next", 0))
	var exp_caption := "EXP +%d" % gained
	if need > 0:
		exp_caption += "   %d/%d" % [exp_after, need]
	else:
		exp_caption += tr("DUTY_MAX")
	var exp_label := UIStyle.label(exp_caption, _font(18, 11, 13), UIStyle.TEXT_DIM)
	exp_label.add_theme_font_size_override("font_size", _font(18, 11, 13))
	level_row.add_child(exp_label)

	meta.add_child(_exp_gauge(row))
	return box


func _exp_gauge(row: Dictionary) -> Control:
	var gauge := ExpGauge.new()
	gauge.name = "DutyResultExpGauge"
	gauge.custom_minimum_size = Vector2(0, _px(12.0, 8.0, 10.0))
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
