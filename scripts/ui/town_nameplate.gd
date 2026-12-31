extends Button

## Town facility nameplate. Color, lift and border breathing follow one hover amount.

const FADE_IN := 0.18
const FADE_OUT := 0.30
const PRESS_TIME := 0.06
const BREATH_PERIOD := 1.6
const LIFT := 3.0
const PRESS_DEPTH := 2.0

const BG_IDLE := Color(0.06, 0.07, 0.12, 0.92)
const BG_LIT := Color(0.98, 0.82, 0.38, 0.98)
const BORDER_LIT_LOW := Color(0.90, 0.66, 0.24)
const BORDER_LIT_HIGH := Color(1.0, 0.98, 0.82)
const FONT_LIT := Color(0.12, 0.10, 0.07)

signal glow_changed(amount: float)

## 0 = resting navy plate, 1 = fully lit gold plate.
var glow := 0.0
var _press := 0.0
var _breath_time := 0.0
var _hovered := false
var _base := Vector2.ZERO
var _style := StyleBoxFlat.new()
var _glow_tween: Tween
var _press_tween: Tween


func _init() -> void:
	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	focus_mode = Control.FOCUS_NONE
	custom_minimum_size = Vector2(88, 38)
	_style.set_border_width_all(2)
	_style.set_corner_radius_all(4)
	_style.content_margin_left = 12
	_style.content_margin_right = 12
	_style.content_margin_top = 2
	_style.content_margin_bottom = 2
	for state in ["normal", "hover", "pressed", "hover_pressed", "focus"]:
		add_theme_stylebox_override(state, _style)
	add_theme_font_size_override("font_size", 19)
	if UIStyle.ui_font_bold:
		add_theme_font_override("font", UIStyle.ui_font_bold)
	button_down.connect(_press_to.bind(1.0))
	button_up.connect(_press_to.bind(0.0))
	set_process(false)
	_refresh()


## The pointer area stays at the resting spot. Otherwise the lifted plate would
## leave the pointer at its bottom edge and flicker.
func _has_point(point: Vector2) -> bool:
	return Rect2(_base - position, size).has_point(point)


func place(center: Vector2) -> void:
	reset_size()
	_base = center - size * 0.5
	_refresh()


func set_hovered(hovered: bool) -> void:
	if hovered == _hovered:
		return
	_hovered = hovered
	if _glow_tween:
		_glow_tween.kill()
	_glow_tween = create_tween().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	_glow_tween.tween_method(_set_glow, glow, 1.0 if hovered else 0.0, FADE_IN if hovered else FADE_OUT)
	if hovered:
		_breath_time = 0.0
		set_process(true)


## A tap has no hover before it. Light up at once so the touch is seen.
func light_now() -> void:
	set_hovered(true)
	if _glow_tween:
		_glow_tween.kill()
	_set_glow(1.0)


func _process(delta: float) -> void:
	_breath_time += delta
	_refresh_border()


func _set_glow(value: float) -> void:
	glow = value
	if glow <= 0.0 and not _hovered:
		set_process(false)
	_refresh()
	glow_changed.emit(glow)


func _press_to(value: float) -> void:
	if _press_tween:
		_press_tween.kill()
	_press_tween = create_tween()
	_press_tween.tween_method(_set_press, _press, value, PRESS_TIME)


func _set_press(value: float) -> void:
	_press = value
	_refresh()


func _refresh() -> void:
	position = _base + Vector2(0, PRESS_DEPTH * _press - LIFT * glow)
	_style.bg_color = BG_IDLE.lerp(BG_LIT, glow)
	_style.shadow_color = Color(0, 0, 0, lerpf(0.45, 0.60, glow))
	_style.shadow_size = roundi(lerpf(3.0, 7.0, glow))
	_style.shadow_offset = Vector2(0, lerpf(2.0, 5.0, glow))
	_refresh_border()
	# Text flips quickly near the middle. At the same pace it would vanish into the plate.
	var font := UIStyle.GOLD_BRIGHT.lerp(FONT_LIT, smoothstep(0.38, 0.52, glow))
	for key in ["font_color", "font_hover_color", "font_pressed_color", "font_hover_pressed_color"]:
		add_theme_color_override(key, font)


func _refresh_border() -> void:
	# Starts at the bright end, so the fade-in arrives lit and then breathes.
	var wave := 0.5 + 0.5 * cos(TAU * _breath_time / BREATH_PERIOD)
	_style.border_color = UIStyle.GOLD.lerp(BORDER_LIT_LOW.lerp(BORDER_LIT_HIGH, wave), glow)
