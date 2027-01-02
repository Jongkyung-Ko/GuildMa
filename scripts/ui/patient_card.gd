extends Button

## Infirmary patient: the portrait is the button. Pressing it treats that member.

const I18n = preload("res://scripts/core/i18n.gd")
const ResultPanel := preload("res://scripts/ui/party_duty_result_panel.gd")
const WIDTH := 130.0
const HURT := Color(0.72, 0.66, 0.70)

var _face: TextureRect


func setup(member: Dictionary, cost: int) -> void:
	name = "Patient_%s" % str(member.get("id", ""))
	focus_mode = Control.FOCUS_NONE
	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	clip_contents = true
	for state in ["normal", "hover", "pressed"]:
		var box := StyleBoxFlat.new()
		box.bg_color = Color(0.07, 0.09, 0.15)
		box.set_corner_radius_all(6)
		add_theme_stylebox_override(state, box)

	var column := VBoxContainer.new()
	column.mouse_filter = Control.MOUSE_FILTER_IGNORE
	column.add_theme_constant_override("separation", 0)
	column.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, Control.PRESET_MODE_MINSIZE, 2)
	add_child(column)

	_face = TextureRect.new()
	_face.texture = ResultPanel.portrait_of(str(member.get("portrait", "")), str(member.get("job", "")))
	_face.custom_minimum_size = Vector2(WIDTH - 4.0, WIDTH - 4.0)
	_face.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_face.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	_face.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	_face.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_face.self_modulate = HURT
	column.add_child(_face)

	var who := _line(I18n.t(str(member.get("name", ""))), 16, UIStyle.TEXT)
	who.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	column.add_child(who)
	column.add_child(_line("Lv.%d · %s" % I18n.a([int(member.get("level", 1)), UIStyle.job_name(str(member.get("job", "")))]), 13, UIStyle.TEXT_DIM))
	column.add_child(_line("%d G" % cost, 15, UIStyle.GOLD_BRIGHT))

	## Drawn last, so the portrait never covers the border.
	var line := StyleBoxFlat.new()
	line.draw_center = false
	line.set_corner_radius_all(6)
	line.set_border_width_all(2)
	line.border_color = UIStyle.DANGER
	var border := Panel.new()
	border.mouse_filter = Control.MOUSE_FILTER_IGNORE
	border.set_anchors_preset(Control.PRESET_FULL_RECT)
	border.add_theme_stylebox_override("panel", line)
	add_child(border)
	mouse_entered.connect(func():
		_face.self_modulate = Color.WHITE
		line.border_color = UIStyle.GOLD_BRIGHT)
	mouse_exited.connect(func():
		_face.self_modulate = HURT
		line.border_color = UIStyle.DANGER)
	var fit := func(): custom_minimum_size = Vector2(WIDTH, column.get_combined_minimum_size().y + 8.0)
	fit.call()
	ready.connect(fit) ## The real fonts are known only inside the scene.


func _line(text: String, size: int, tint: Color) -> Label:
	var label := UIStyle.label(text, size, tint)
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.clip_text = true
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return label
