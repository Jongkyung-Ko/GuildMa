extends Control

## Forward-only advance after a mission tile clear (linear 7-tile quests).

signal advance_requested

var _btn: Button
var _busy: bool = false


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_build()
	visible = false


func _build() -> void:
	var mobile := UIStyle.is_mobile_like() if UIStyle else false
	var sz := Vector2(120, 56) if mobile else Vector2(110, 48)
	_btn = Button.new()
	_btn.text = tr("COMMON_ADVANCE")
	_btn.custom_minimum_size = sz
	_btn.focus_mode = Control.FOCUS_NONE
	UIStyle.apply_button(_btn)
	UIStyle.apply_font(_btn, 13 if mobile else 12)
	_btn.set_anchors_preset(Control.PRESET_TOP_LEFT)
	_btn.anchor_left = 0.5
	_btn.anchor_right = 0.5
	_btn.anchor_top = 0.78
	_btn.anchor_bottom = 0.78
	_btn.offset_left = -sz.x * 0.5
	_btn.offset_right = sz.x * 0.5
	_btn.offset_top = -sz.y * 0.5
	_btn.offset_bottom = sz.y * 0.5
	_btn.pressed.connect(_on_pressed)
	add_child(_btn)


func refresh(show_pad: bool, label: String = tr("COMMON_ADVANCE")) -> void:
	_busy = false
	if not show_pad:
		visible = false
		_btn.visible = false
		return
	_btn.text = label
	_btn.disabled = false
	_btn.visible = true
	visible = true


func _on_pressed() -> void:
	if _busy:
		return
	_busy = true
	_btn.disabled = true
	advance_requested.emit()
