extends Control

## Confirmation overlay for disbanding a party, dismissing a guild member or overwriting a save.

const I18n = preload("res://scripts/core/i18n.gd")

var _title := ""
var _message := ""
var _confirm_text := ""
var _cancel_text := ""
var _allowed := true
var _on_confirm: Callable
var _closed := false


static func open(parent: Control, title: String, message: String, confirm_text: String, allowed: bool, on_confirm: Callable, cancel_text: String = I18n.t("COMMON_CANCEL")) -> Control:
	var old := parent.get_node_or_null("GuildConfirmDialog")
	if old != null:
		parent.remove_child(old)
		old.queue_free()
	var dialog = load("res://scripts/ui/guild_confirm_dialog.gd").new()
	dialog.name = "GuildConfirmDialog"
	dialog._title = title
	dialog._message = message
	dialog._confirm_text = confirm_text
	dialog._cancel_text = cancel_text
	dialog._allowed = allowed
	dialog._on_confirm = on_confirm
	parent.add_child(dialog)
	return dialog


func _ready() -> void:
	top_level = true
	z_index = 100
	mouse_filter = Control.MOUSE_FILTER_STOP
	_fit()
	get_viewport().size_changed.connect(_fit)
	var parent := get_parent() as Control
	if parent:
		parent.visibility_changed.connect(_on_parent_visibility)

	var dim := ColorRect.new()
	dim.color = Color(0.01, 0.02, 0.05, 0.72)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	dim.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(dim)

	var win := get_window()
	var wsz := win.size
	var dense := wsz.y <= 420 or (wsz.x > 0 and float(wsz.x) / float(wsz.y) >= 2.0)

	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(center)

	var panel := PanelContainer.new()
	panel.name = "ConfirmPanel"
	panel.custom_minimum_size.x = minf(620.0 if dense else 520.0, size.x - 32.0)
	var style := StyleBoxFlat.new()
	style.bg_color = Color("121729")
	style.border_color = Color(0.82, 0.68, 0.32)
	style.set_border_width_all(2)
	style.set_corner_radius_all(8)
	style.content_margin_left = 24
	style.content_margin_right = 24
	style.content_margin_top = 20
	style.content_margin_bottom = 20
	panel.add_theme_stylebox_override("panel", style)
	center.add_child(panel)

	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 16)
	panel.add_child(vb)
	var title := UIStyle.label(_title, 26 if dense else 22, Color(1.0, 0.88, 0.45))
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vb.add_child(title)
	var message := UIStyle.label(_message, 21 if dense else 17, Color(0.97, 0.95, 0.90))
	message.name = "ConfirmMessage"
	message.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	message.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vb.add_child(message)

	var actions := HBoxContainer.new()
	actions.alignment = BoxContainer.ALIGNMENT_CENTER
	actions.add_theme_constant_override("separation", 12)
	vb.add_child(actions)
	var cancel := _make_button(_cancel_text if _allowed else tr("COMMON_CLOSE"), false, dense)
	cancel.name = "ConfirmCancel"
	cancel.pressed.connect(close)
	actions.add_child(cancel)
	if _allowed:
		var confirm := _make_button(_confirm_text, true, dense)
		confirm.name = "ConfirmAction"
		confirm.pressed.connect(_confirm)
		actions.add_child(confirm)
	cancel.grab_focus()


func _make_button(text: String, danger: bool, dense: bool) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = Vector2(150, 44)
	UIStyle.apply_button(b)
	b.add_theme_font_size_override("font_size", 21 if dense else 17)
	if danger:
		for state in ["normal", "hover", "pressed"]:
			var s := StyleBoxFlat.new()
			s.bg_color = Color("7a2e32") if state == "normal" else Color("963b3e")
			s.border_color = Color("d98b83")
			s.set_border_width_all(1)
			s.set_corner_radius_all(5)
			s.content_margin_left = 12
			s.content_margin_right = 12
			b.add_theme_stylebox_override(state, s)
	return b


func _fit() -> void:
	var rect := get_viewport().get_visible_rect()
	global_position = rect.position
	size = rect.size


func _on_parent_visibility() -> void:
	var parent := get_parent() as Control
	if parent and not parent.is_visible_in_tree():
		close()


func _input(event: InputEvent) -> void:
	if not _closed and is_visible_in_tree() and event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		close()


func _confirm() -> void:
	if _closed:
		return
	var cb := _on_confirm
	close()
	if cb.is_valid():
		cb.call()


func close() -> void:
	if _closed:
		return
	_closed = true
	visible = false
	if get_parent():
		get_parent().remove_child(self)
	queue_free()
