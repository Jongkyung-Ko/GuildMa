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


func setup(text: String, color: Color, font_size: int = 16) -> void:
	_text = I18n.t(text)
	_color = color
	_font_size = font_size
	z_index = 90
	set_process(true)
	queue_redraw()


func _process(delta: float) -> void:
	_life += delta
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
		if _life > _duration * 0.55:
			self_modulate.a = clampf(1.0 - ((_life - _duration * 0.55) / (_duration * 0.45)), 0.0, 1.0)
		return
	if siege_field != null and is_instance_valid(siege_field):
		siege_field.place_damage_number(self, _text, _font_size)
	queue_redraw()
	if _life >= _duration:
		queue_free()


func _draw() -> void:
	var alpha := 1.0
	var pooled := siege_pool != null and is_instance_valid(siege_pool)
	if not pooled and _life > _duration * 0.55:
		alpha = 1.0 - ((_life - _duration * 0.55) / (_duration * 0.45))
	var col := Color(_color.r, _color.g, _color.b, alpha)
	var outline := Color(0.05, 0.05, 0.08, alpha * 0.95)
	var font: Font = ThemeDB.fallback_font
	if pooled and _cached_font != null:
		font = _cached_font
	else:
		var ui := get_node_or_null("/root/UIStyle")
		if ui != null and ui.has_method("draw_font"):
			font = ui.draw_font()
		if pooled:
			_cached_font = font
	# Outline
	for ox in [-1, 0, 1]:
		for oy in [-1, 0, 1]:
			if ox == 0 and oy == 0:
				continue
			draw_string(font, Vector2(-10 + ox, oy), _text, HORIZONTAL_ALIGNMENT_LEFT, -1, _font_size, outline)
	draw_string(font, Vector2(-10, 0), _text, HORIZONTAL_ALIGNMENT_LEFT, -1, _font_size, col)
