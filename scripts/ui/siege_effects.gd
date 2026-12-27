extends Node

## Bounded, reusable combat numbers and decorative effects for the siege.

class Effect:
	extends RefCounted
	var sprite: AnimatedSprite2D
	var life: float = 0.0
	var duration: float = 0.4
	var active: bool = false
	var important: bool = false
	var moving: bool = false
	var origin: Vector2 = Vector2.ZERO
	var destination: Vector2 = Vector2.ZERO


var field = null
var active_numbers: Array = []
var active_effects: Array = []
var _free_numbers: Array = []
var _free_effects: Array = []
var _damage_by_owner: Dictionary = {}
var _heal_by_owner: Dictionary = {}
var _durations: Dictionary = {}
var created_numbers: int = 0
var created_effects: int = 0

const MERGE_WINDOW := 0.3


func reduced() -> bool:
	return field != null and is_instance_valid(field) and bool(field.reduced_effects)


func number_limit() -> int:
	return 12 if reduced() else 32


func effect_limit() -> int:
	return 12 if reduced() else 36


func _ready() -> void:
	set_process(false)


func in_view(world_pos: Vector2, margin: float = 120.0) -> bool:
	if field == null or not is_instance_valid(field):
		return true
	var view: Rect2 = field.view_rect
	if view.size.x <= 1.0:
		return true
	var actors = field.actors
	if actors == null or not is_instance_valid(actors):
		return false
	var local: Vector2 = (actors as CanvasItem).get_global_transform().affine_inverse() * world_pos
	if view.grow(margin).has_point(local):
		return true
	## Structure shots store plate-local coords; those already match view_rect.
	return view.grow(margin).has_point(world_pos)


func _wake() -> void:
	if not is_processing():
		set_process(true)


func show_number(owner: Node, world_pos: Vector2, amount: int, kind: String = "damage", priority: bool = false) -> FloatingText:
	if field == null or not is_instance_valid(field) or field.actors == null or not is_instance_valid(field.actors):
		return null
	if not in_view(world_pos):
		return null
	var healing := kind == "heal"
	var important := priority or kind == "crit"
	var mapping: Dictionary = _heal_by_owner if healing else _damage_by_owner
	var key := owner.get_instance_id() if owner != null and is_instance_valid(owner) else 0
	var existing = mapping.get(key)
	if existing != null and is_instance_valid(existing):
		var window := 0.45 if reduced() else MERGE_WINDOW
		if existing._life <= window:
			existing.siege_amount += amount
			if kind == "crit" or (kind == "heavy" and existing.siege_kind == "damage"):
				_style_number(existing, kind)
			existing._text = ("+%d" if healing else "%d") % existing.siege_amount
			existing.siege_important = existing.siege_important or important
			existing.queue_redraw()
			return existing
	var limit := number_limit()
	if active_numbers.size() >= limit:
		var reserve := 4 if reduced() else 8
		if not important:
			return null
		if active_numbers.size() >= limit + reserve:
			var replaced := false
			for n in active_numbers:
				if is_instance_valid(n) and not n.siege_important:
					release_number(n)
					replaced = true
					break
			if not replaced:
				return null
	var number: FloatingText = null
	while not _free_numbers.is_empty() and number == null:
		var candidate = _free_numbers.pop_back()
		if candidate != null and is_instance_valid(candidate):
			number = candidate
	if number == null:
		number = FloatingText.new()
		field.actors.add_child(number)
		created_numbers += 1
	number.siege_pool = self
	number.siege_field = field
	number.siege_amount = amount
	number.siege_owner = key
	number.siege_important = important
	number._life = 0.0
	number._vy = -48.0
	number._placement_step = 0
	number.visible = true
	number.modulate = Color.WHITE
	number.self_modulate = Color.WHITE
	number.global_position = world_pos + Vector2(randf_range(-6, 6), -52)
	_style_number(number, kind)
	number.setup(("+%d" if healing else "%d") % amount, number._color, number._font_size)
	active_numbers.append(number)
	mapping[key] = number
	field.place_damage_number(number, number._text, number._font_size)
	_wake()
	return number


func _style_number(number: FloatingText, kind: String) -> void:
	number.siege_kind = kind
	match kind:
		"heal":
			number._color = Color(0.35, 0.95, 0.45, 1)
			number._font_size = 17
		"crit":
			number._color = Color(1.0, 0.88, 0.25, 1)
			number._font_size = 22
		"heavy":
			number._color = Color(1.0, 0.55, 0.2, 1)
			number._font_size = 19
		_:
			number._color = Color(1.0, 0.96, 0.92, 1)
			number._font_size = 16


func release_number(number: FloatingText) -> void:
	var index := active_numbers.find(number)
	if index < 0:
		return
	active_numbers.remove_at(index)
	var mapping: Dictionary = _heal_by_owner if number.siege_kind == "heal" else _damage_by_owner
	if mapping.get(number.siege_owner) == number:
		mapping.erase(number.siege_owner)
	number.visible = false
	number.set_process(false)
	_free_numbers.append(number)


func show_effect(kind: String, world_pos: Vector2, effect_scale: float = 1.0, z: int = 40, max_life: float = 10.0, important: bool = false) -> Effect:
	if field == null or not is_instance_valid(field) or field.actors == null or not is_instance_valid(field.actors):
		return null
	if not in_view(world_pos, 180.0):
		return null
	var frames := SpriteFactory.vfx_frames(kind)
	if frames == null or not frames.has_animation("play"):
		return null
	var limit := effect_limit()
	if active_effects.size() >= limit:
		var reserve := 4 if reduced() else 8
		if not important:
			return null
		if active_effects.size() >= limit + reserve:
			var replaced := false
			for e in active_effects:
				if not e.important:
					release_effect(e)
					replaced = true
					break
			if not replaced:
				return null
	var effect: Effect = null
	while not _free_effects.is_empty() and effect == null:
		var candidate: Effect = _free_effects.pop_back()
		if candidate.sprite != null and is_instance_valid(candidate.sprite):
			effect = candidate
	if effect == null:
		effect = Effect.new()
		effect.sprite = AnimatedSprite2D.new()
		effect.sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		effect.sprite.centered = true
		field.actors.add_child(effect.sprite)
		effect.sprite.animation_finished.connect(_on_effect_finished.bind(effect))
		created_effects += 1
	var sprite := effect.sprite
	sprite.sprite_frames = frames
	sprite.animation = &"play"
	sprite.scale = Vector2(effect_scale, effect_scale)
	sprite.z_index = z
	sprite.global_position = world_pos
	sprite.visible = true
	effect.life = 0.0
	effect.active = true
	effect.important = important
	effect.moving = false
	if not _durations.has(kind):
		var total := 0.0
		for i in frames.get_frame_count("play"):
			total += frames.get_frame_duration("play", i)
		_durations[kind] = total / maxf(0.01, frames.get_animation_speed("play"))
	effect.duration = minf(max_life, maxf(0.05, float(_durations[kind])))
	sprite.play(&"play")
	sprite.set_frame_and_progress(0, 0.0)
	active_effects.append(effect)
	_wake()
	return effect


func show_heal(origin: Vector2, destination: Vector2) -> void:
	if reduced():
		show_effect("heal", destination, 1.25, 42, 0.5, true)
		return
	show_effect("heal", origin, 0.85, 42)
	var mote: Effect = null
	if in_view(origin, 180.0) or in_view(destination, 180.0):
		var start := origin if in_view(origin, 180.0) else destination
		mote = show_effect("heal", start, 0.7, 43, 10.0, true)
	if mote != null:
		mote.moving = true
		mote.origin = origin
		mote.destination = destination
		mote.duration = 0.28
		mote.sprite.global_position = origin


func _on_effect_finished(effect: Effect) -> void:
	if effect.active and not effect.moving:
		release_effect(effect)


func release_effect(effect: Effect) -> void:
	if not effect.active:
		return
	effect.active = false
	effect.moving = false
	active_effects.erase(effect)
	if effect.sprite != null and is_instance_valid(effect.sprite):
		effect.sprite.stop()
		effect.sprite.visible = false
		_free_effects.append(effect)


func trim() -> void:
	## Apply a newly enabled performance mode to effects already on screen.
	for pass_index in 2:
		var i := active_numbers.size() - 1
		var limit := number_limit() + (4 if reduced() else 8)
		while i >= 0 and active_numbers.size() > limit:
			var n = active_numbers[i]
			if not is_instance_valid(n):
				active_numbers.remove_at(i)
			elif pass_index == 1 or not n.siege_important:
				release_number(n)
			i -= 1
		i = active_effects.size() - 1
		limit = effect_limit() + (4 if reduced() else 8)
		while i >= 0 and active_effects.size() > limit:
			var e: Effect = active_effects[i]
			if pass_index == 1 or not e.important:
				release_effect(e)
			i -= 1


func _process(delta: float) -> void:
	var i := active_effects.size() - 1
	while i >= 0:
		var e: Effect = active_effects[i]
		i -= 1
		if e.sprite == null or not is_instance_valid(e.sprite):
			e.active = false
			active_effects.erase(e)
			continue
		e.life += delta
		if e.moving:
			var t := clampf(e.life / 0.28, 0.0, 1.0)
			var eased := 1.0 - (1.0 - t) * (1.0 - t)
			e.sprite.global_position = e.origin.lerp(e.destination, eased)
			if t >= 1.0:
				e.moving = false
				if in_view(e.destination, 180.0):
					e.life = 0.0
					e.duration = minf(0.5, maxf(0.05, float(_durations.get("heal", 0.5))))
					e.sprite.scale = Vector2(1.25, 1.25)
					e.sprite.z_index = 42
					e.sprite.play(&"play")
					e.sprite.set_frame_and_progress(0, 0.0)
				else:
					release_effect(e)
		elif e.life >= e.duration:
			release_effect(e)
	if active_effects.is_empty() and active_numbers.is_empty():
		set_process(false)


func clear() -> void:
	for n in active_numbers + _free_numbers:
		if n != null and is_instance_valid(n):
			n.siege_pool = null
			n.siege_field = null
			n.queue_free()
	for e in active_effects + _free_effects:
		if e.sprite != null and is_instance_valid(e.sprite):
			e.sprite.queue_free()
	active_numbers.clear()
	_free_numbers.clear()
	active_effects.clear()
	_free_effects.clear()
	_damage_by_owner.clear()
	_heal_by_owner.clear()


func _exit_tree() -> void:
	clear()
