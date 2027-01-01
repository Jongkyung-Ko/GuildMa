class_name FloatingText
extends Node2D

## World-space floating combat number (drawn, not a Control).

const I18n = preload("res://scripts/core/i18n.gd")

var _text: String = ""
var _color: Color = Color.WHITE
var _life: float = 0.0
var _duration: float = 0.75
var _font_size: int = 16
var _vy: float = -48.0
var siege_field = null
var siege_pool = null
var siege_amount: int = 0
var siege_owner: int = 0
var siege_kind: String = "damage"
var siege_important: bool = false
var _placement_step: int = 0
var _cached_font: Font = null
## Hunt numbers (pop_to): jump to a free spot, hold, fade.
const POP_GROUP := &"hunt_numbers"
const POP_RISE_SEC := 0.12
const POP_SETTLE_SEC := 0.18
const POP_TOP_PX := 68.0 ## Lower edge of the hunt top bar, in screen pixels.
## [side, lane] in the order they are tried: near the actor first.
const POP_SPOTS := [[0, 0], [0, 1], [1, 0], [-1, 0], [1, 1], [-1, 1], [0, 2], [2, 0], [-2, 0], [1, 2], [-1, 2]]
var _pop: bool = false
var _pop_from: Vector2 = Vector2.ZERO
var _pop_rest: Vector2 = Vector2.ZERO
var _pop_scale: float = 1.3
var _pop_rect: Rect2 = Rect2()


func setup(text: String, color: Color, font_size: int = 16) -> void:
	_text = I18n.t(text)
	_color = color
	_font_size = font_size
	z_index = 90
	set_process(true)
	queue_redraw()


func pop_to(anchor: Vector2, big: bool, labels: Array[Rect2] = []) -> void:
	_pop = true
	_pop_scale = 1.7 if big else 1.3
	var font := _ui_font()
	var box := Vector2(font.get_string_size(_text, HORIZONTAL_ALIGNMENT_LEFT, -1, _font_size).x + 4.0, _font_size + 2.0)
	_pop_rest = _free_spot(anchor, box, labels)
	_pop_rect = _box_at(_pop_rest, box)
	_pop_from = _pop_rest + Vector2(0.0, 10.0)
	add_to_group(POP_GROUP)
	_tick_pop()


static func _box_at(rest: Vector2, box: Vector2) -> Rect2:
	return Rect2(rest - Vector2(box.x * 0.5, box.y - 2.0), box)


func _free_spot(anchor: Vector2, box: Vector2, labels: Array[Rect2]) -> Vector2:
	## Numbers of neighbouring actors count too. In a crowd a label may be covered, a number may not.
	var taken: Array[Rect2] = []
	for other in get_tree().get_nodes_in_group(POP_GROUP):
		if other != self and not other.is_queued_for_deletion():
			taken.append(other._pop_rect)
	var top := (get_viewport().get_canvas_transform().affine_inverse() * Vector2(0.0, POP_TOP_PX)).y + box.y
	var fallback := Vector2(anchor.x, maxf(anchor.y, top))
	var crowded := false
	for at in POP_SPOTS:
		var spot := anchor + Vector2(at[0] * (box.x + 2.0), -at[1] * (box.y + 1.0))
		spot.y = maxf(spot.y, top)
		var rect := _box_at(spot, box)
		if taken.any(func(r: Rect2): return r.intersects(rect)):
			continue
		if not labels.any(func(r: Rect2): return r.intersects(rect)):
			return spot
		if not crowded:
			crowded = true
			fallback = spot
	return fallback


func _tick_pop() -> void:
	var rise := clampf(_life / POP_RISE_SEC, 0.0, 1.0)
	global_position = _pop_from.lerp(_pop_rest, 1.0 - pow(1.0 - rise, 2.0))
	scale = Vector2.ONE * lerpf(_pop_scale, 1.0, clampf(_life / POP_SETTLE_SEC, 0.0, 1.0))


func _ui_font() -> Font:
	var ui := get_node_or_null("/root/UIStyle")
	if ui != null and ui.has_method("draw_font"):
		return ui.draw_font()
	return ThemeDB.fallback_font


func _process(delta: float) -> void:
	_life += delta
	if _pop:
		_tick_pop()
		_fade()
		if _life >= _duration:
			queue_free()
		return
	position.y += _vy * delta
	position.x += sin(_life * 10.0) * 8.0 * delta
	_vy = lerpf(_vy, -12.0, 2.0 * delta)
	if siege_pool != null and is_instance_valid(siege_pool):
		if _life >= _duration:
			siege_pool.release_number(self)
			return
		## The first placement happens on spawn; correct twice more as the number rises.
		if (_placement_step == 0 and _life >= 0.25) or (_placement_step == 1 and _life >= 0.5):
			_placement_step += 1
			if siege_field != null and is_instance_valid(siege_field):
				siege_field.place_damage_number(self, _text, _font_size)
		_fade()
		return
	if siege_field != null and is_instance_valid(siege_field):
		siege_field.place_damage_number(self, _text, _font_size)
	_fade()
	if _life >= _duration:
		queue_free()


func _fade() -> void:
	## Fade the drawn text as a whole, so the outline is not drawn again every frame.
	if _life > _duration * 0.55:
		self_modulate.a = clampf(1.0 - ((_life - _duration * 0.55) / (_duration * 0.45)), 0.0, 1.0)


func _draw() -> void:
	var pooled := siege_pool != null and is_instance_valid(siege_pool)
	var col := Color(_color.r, _color.g, _color.b, 1.0)
	var outline := Color(0.05, 0.05, 0.08, 0.95)
	var font: Font = ThemeDB.fallback_font
	if pooled and _cached_font != null:
		font = _cached_font
	else:
		font = _ui_font()
		if pooled:
			_cached_font = font
	var left := -10.0
	if _pop: ## Centred, so the jump grows from the middle.
		left = -font.get_string_size(_text, HORIZONTAL_ALIGNMENT_LEFT, -1, _font_size).x * 0.5
	# Outline
	for ox in [-1, 0, 1]:
		for oy in [-1, 0, 1]:
			if ox == 0 and oy == 0:
				continue
			draw_string(font, Vector2(left + ox, oy), _text, HORIZONTAL_ALIGNMENT_LEFT, -1, _font_size, outline)
	draw_string(font, Vector2(left, 0), _text, HORIZONTAL_ALIGNMENT_LEFT, -1, _font_size, col)
