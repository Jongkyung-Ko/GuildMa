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
const POP_BODY := Vector2(0.0, -24.0) ## Middle of an actor, from its feet.
const POP_BODY_BOX := Vector2(36.0, 44.0)
## [side, lane] around the spot above the name, then around the middle of the actor's own body.
const POP_SPOTS := [[0, 0], [0, 1], [0, -1], [0, -2], [1, 0], [-1, 0], [1, -1], [-1, -1], [0, 2], [1, 1], [-1, 1]]
const POP_BODY_SPOTS := [[0, 0], [1, 0], [-1, 0], [0, -1], [0, 1], [1, 1], [-1, 1], [1, -1], [-1, -1]]
var _pop: bool = false
var _pop_owner = null
var _pop_owner_at: Vector2 = Vector2.ZERO
var _pop_rest: Vector2 = Vector2.ZERO
var _pop_scale: float = 1.3
var _pop_rect: Rect2 = Rect2()
var _pop_top: float = -INF ## Highest line a number may sit on, below the top bars.


func setup(text: String, color: Color, font_size: int = 16) -> void:
	_text = I18n.t(text)
	_color = color
	_font_size = font_size
	z_index = 90
	set_process(true)
	queue_redraw()


func pop_to(owner_actor: Node2D, anchor: Vector2, kind: String, others: Array) -> void:
	_pop = true
	_pop_scale = 1.7 if kind == "crit" else 1.3
	var font := _ui_font()
	var box := Vector2(font.get_string_size(_text, HORIZONTAL_ALIGNMENT_LEFT, -1, _font_size).x + 4.0, _font_size + 2.0)
	_pop_rest = _best_spot(owner_actor, anchor, box, kind == "heal", others)
	_pop_rect = _box_at(_pop_rest, box)
	_pop_owner = owner_actor
	_pop_owner_at = owner_actor.body_position()
	add_to_group(POP_GROUP)
	_tick_pop()


static func _box_at(rest: Vector2, box: Vector2) -> Rect2:
	return Rect2(rest - Vector2(box.x * 0.5, box.y - 2.0), box)


func _hits_number(rect: Rect2) -> bool:
	for other in get_tree().get_nodes_in_group(POP_GROUP):
		if other != self and not other.is_queued_for_deletion() and other._pop_rect.intersects(rect):
			return true
	return false


func _best_spot(owner_actor: Node2D, anchor: Vector2, box: Vector2, heal: bool, others: Array) -> Vector2:
	## Never on another number. Then, in order: nearer to its own actor than to a neighbour,
	## off the names and bars of others, off its own name and bar, close to the usual spot.
	var top_px := POP_TOP_PX
	for hud in get_tree().get_nodes_in_group(&"boss_hud"):
		top_px = maxf(top_px, hud.bottom_px() + 2.0)
	var top := (get_viewport().get_canvas_transform().affine_inverse() * Vector2(0.0, top_px)).y + box.y
	_pop_top = top
	var best := Vector2(anchor.x, maxf(anchor.y, top))
	var best_cost := INF
	var spots: Array[Vector2] = []
	for at in POP_SPOTS:
		spots.append(anchor + Vector2(at[0] * (box.x + 2.0), -at[1] * (box.y + 1.0)))
	var body := owner_actor.global_position + POP_BODY + Vector2(0.0, box.y * 0.5)
	for at in POP_BODY_SPOTS:
		spots.append(body + Vector2(at[0] * (box.x + 2.0), -at[1] * (box.y + 1.0)))
	for spot in spots:
		spot.y = maxf(spot.y, top)
		var rect := _box_at(spot, box)
		if _hits_number(rect):
			continue
		var cost := spot.distance_to(anchor) * 0.1
		var middle := rect.get_center()
		var own := middle.distance_to(owner_actor.global_position + POP_BODY)
		for r in owner_actor._label_rects():
			if r.intersects(rect):
				cost += 5.0
		for other in others:
			if other == owner_actor:
				continue
			if middle.distance_to(other.global_position + POP_BODY) < own:
				cost += 100.0
			if Rect2(other.global_position + POP_BODY - POP_BODY_BOX * 0.5, POP_BODY_BOX).intersects(rect):
				cost += 30.0
			for r in other._label_rects():
				if r.intersects(rect):
					cost += 200.0 if heal and other.team != owner_actor.team else 20.0
		if cost < best_cost:
			best_cost = cost
			best = spot
	return best


func _tick_pop() -> void:
	## Travel with the actor, unless that would push this number onto another one.
	if is_instance_valid(_pop_owner):
		var step: Vector2 = _pop_owner.body_position() - _pop_owner_at
		step.y = maxf(step.y, _pop_top - _pop_rest.y)
		if step != Vector2.ZERO and not _hits_number(Rect2(_pop_rect.position + step, _pop_rect.size)):
			_pop_rest += step
			_pop_rect.position += step
			_pop_owner_at = _pop_owner.body_position()
	var rise := clampf(_life / POP_RISE_SEC, 0.0, 1.0)
	global_position = _pop_rest + Vector2(0.0, 10.0 * pow(1.0 - rise, 2.0))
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
