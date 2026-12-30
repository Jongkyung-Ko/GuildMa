class_name SpeechBubble
extends Node2D

## World-space speech bubble that follows a combat actor and fades out after its lifetime.

const I18n = preload("res://scripts/core/i18n.gd")
const FADE_IN_SEC := 0.12
const FADE_OUT_SEC := 0.28
const MAX_TEXT_WIDTH := 148.0
const PAD_X := 8.0
const PAD_Y := 5.0
const TAIL_H := 7.0
const TAIL_W := 10.0
const FONT_SIZE := 13
const FILL_ALPHA := 0.58
const BORDER_ALPHA := 0.82

const JOB_BORDER := {
	"lord": Color(0.82, 0.68, 0.32, 1),
	"tank": Color(0.42, 0.62, 0.86, 1),
	"dps": Color(0.86, 0.42, 0.36, 1),
	"healer": Color(0.38, 0.74, 0.48, 1),
	"mage": Color(0.62, 0.46, 0.86, 1),
}

var speaker: Node2D = null
var line_text: String = ""
var job: String = ""
var duration_sec: float = 3.0
var _life: float = 0.0
var _panel_size: Vector2 = Vector2(80, 28)
var _panel_shift_x: float = 0.0
var _frozen: bool = false


func setup(p_speaker: Node2D, text: String, p_job: String, p_duration: float = 3.0) -> void:
	speaker = p_speaker
	line_text = I18n.t(text)
	job = p_job
	duration_sec = maxf(0.4, p_duration)
	# Actors sort by world Y (often 200–500). Stay above every combatant.
	z_index = 2000
	z_as_relative = false
	_measure()
	_follow_speaker()
	queue_redraw()


func set_frozen(frozen: bool) -> void:
	_frozen = frozen


func is_expired() -> bool:
	return _life >= duration_sec


func remaining_sec() -> float:
	return maxf(0.0, duration_sec - _life)


func advance(delta: float) -> void:
	if _frozen or delta <= 0.0:
		return
	_life += delta
	if _life >= duration_sec:
		queue_free()


func panel_rect_local() -> Rect2:
	return Rect2(
		Vector2(-_panel_size.x * 0.5 + _panel_shift_x, -_panel_size.y - TAIL_H),
		_panel_size
	)


func nudge(offset: Vector2) -> void:
	global_position += offset
	_clamp_to_view()


func world_panel_rect() -> Rect2:
	var panel := panel_rect_local()
	return Rect2(global_position + panel.position, panel.size)


func _process(delta: float) -> void:
	if speaker == null or not is_instance_valid(speaker) or bool(speaker.get("is_dead")):
		queue_free()
		return
	_follow_speaker()
	queue_redraw()
	if _life >= duration_sec:
		queue_free()


func _measure() -> void:
	var font := _font()
	var text_size := font.get_multiline_string_size(
		line_text, HORIZONTAL_ALIGNMENT_LEFT, MAX_TEXT_WIDTH, FONT_SIZE
	)
	if text_size.x < 8.0:
		text_size = font.get_string_size(line_text, HORIZONTAL_ALIGNMENT_LEFT, -1, FONT_SIZE)
	var raw := font.get_string_size(line_text, HORIZONTAL_ALIGNMENT_LEFT, -1, FONT_SIZE)
	var text_w := maxf(text_size.x, raw.x) + 6.0
	_panel_size = Vector2(
		clampf(text_w + PAD_X * 2.0, 64.0, MAX_TEXT_WIDTH + PAD_X * 2.0 + 8.0),
		maxf(24.0, maxf(text_size.y, raw.y) + PAD_Y * 2.0)
	)


func _follow_speaker() -> void:
	if speaker == null or not is_instance_valid(speaker):
		return
	var head := CombatFieldBounds.estimate_headroom_world(speaker)
	# Party stands on the left, so park the bubble toward the open field.
	_panel_shift_x = 46.0
	if speaker.global_position.x > 520.0:
		_panel_shift_x = -46.0
	global_position = speaker.global_position + Vector2(0.0, -head - 4.0)
	_clamp_to_view()


func _clamp_to_view() -> void:
	var vp := get_viewport()
	if vp == null:
		return
	var canvas := vp.get_canvas_transform()
	var inv := canvas.affine_inverse()
	var view := vp.get_visible_rect().size
	var panel := panel_rect_local()
	var top_left_world := global_position + panel.position
	var screen := canvas * top_left_world
	var margin_top := 72.0
	var margin_right := 276.0
	var margin_bottom := 64.0
	var margin_left := 12.0
	var max_x := view.x - margin_right - panel.size.x
	var max_y := view.y - margin_bottom - panel.size.y - TAIL_H
	var clamped := Vector2(
		clampf(screen.x, margin_left, maxf(margin_left, max_x)),
		clampf(screen.y, margin_top, maxf(margin_top, max_y))
	)
	if clamped != screen:
		# Prefer sliding sideways over dropping the bubble onto the speaker.
		if clamped.y > screen.y + 1.0:
			var side_x := screen.x + (36.0 if screen.x < view.x * 0.45 else -36.0)
			clamped.x = clampf(side_x, margin_left, maxf(margin_left, max_x))
			clamped.y = screen.y
			clamped.y = clampf(clamped.y, margin_top, maxf(margin_top, max_y))
		global_position += (inv * clamped) - top_left_world


func _draw() -> void:
	var alpha := _alpha()
	if alpha <= 0.01:
		return
	var panel := panel_rect_local()
	var fill := Color(0.97, 0.94, 0.86, FILL_ALPHA * alpha)
	var border: Color = JOB_BORDER.get(job, Color(0.82, 0.68, 0.32, 1))
	border.a = BORDER_ALPHA * alpha
	var shadow := Color(0.05, 0.05, 0.08, 0.16 * alpha)
	draw_rect(Rect2(panel.position + Vector2(1.5, 2.0), panel.size), shadow, true)
	draw_rect(panel, fill, true)
	draw_rect(panel, border, false, 1.6)
	var tail_base_y := panel.position.y + panel.size.y
	var tail_x := clampf(0.0, panel.position.x + 10.0, panel.position.x + panel.size.x - 10.0)
	var tail := PackedVector2Array([
		Vector2(tail_x - TAIL_W * 0.5, tail_base_y - 0.5),
		Vector2(tail_x + TAIL_W * 0.5, tail_base_y - 0.5),
		Vector2(0.0, 0.0),
	])
	draw_colored_polygon(tail, fill)
	draw_line(Vector2(tail_x - TAIL_W * 0.5, tail_base_y), Vector2(0.0, 0.0), border, 1.4)
	draw_line(Vector2(tail_x + TAIL_W * 0.5, tail_base_y), Vector2(0.0, 0.0), border, 1.4)
	var font := _font()
	var text_col := Color(0.16, 0.13, 0.10, alpha)
	var text_pos := panel.position + Vector2(PAD_X, PAD_Y + FONT_SIZE - 1.0)
	draw_multiline_string(
		font,
		text_pos,
		line_text,
		HORIZONTAL_ALIGNMENT_LEFT,
		MAX_TEXT_WIDTH,
		FONT_SIZE,
		-1,
		text_col
	)


func _alpha() -> float:
	if _life < FADE_IN_SEC:
		return clampf(_life / FADE_IN_SEC, 0.0, 1.0)
	var fade_start := duration_sec - FADE_OUT_SEC
	if _life > fade_start:
		return clampf(1.0 - ((_life - fade_start) / FADE_OUT_SEC), 0.0, 1.0)
	return 1.0


func _font() -> Font:
	var ui := get_node_or_null("/root/UIStyle")
	if ui != null and ui.has_method("draw_font"):
		return ui.draw_font()
	return ThemeDB.fallback_font
