class_name CombatProjectile
extends Node2D

## Homing bolt: magic orb or physical arrow. Travels to target, deals damage on arrival.

const I18n = preload("res://scripts/core/i18n.gd")

var target: CombatCharacter = null
var damage: float = 0.0
var crit: bool = false ## Shown on the damage number; the damage already includes it.
var travel_time: float = 0.35
var kind: String = "magic"
var _elapsed: float = 0.0
var _start: Vector2 = Vector2.ZERO
var _sprite: Node2D
var _alive: bool = true
var _attacker: CombatCharacter = null
var _manager: Node = null
var _aim_point: Vector2 = Vector2.ZERO
var _use_aim_point: bool = false
var _on_hit: Callable = Callable()
var _visual_scale: float = 1.0


func setup(
	from: Vector2,
	tgt: CombatCharacter,
	dmg: float,
	attacker: CombatCharacter,
	manager: Node,
	duration: float = 0.35,
	p_kind: String = "magic"
) -> void:
	_use_aim_point = false
	_on_hit = Callable()
	_visual_scale = 1.0
	_start = from
	global_position = from
	target = tgt
	damage = dmg
	_attacker = attacker
	_manager = manager
	kind = p_kind if p_kind != "" else "magic"
	travel_time = clampf(duration, 0.22, 0.45)
	if _hunt_feel():
		z_index = CombatFx.HUNT_FX_Z
	_build_visual()


func setup_point(
	from: Vector2,
	to: Vector2,
	dmg: float,
	attacker: CombatCharacter,
	manager: Node,
	duration: float = 0.4,
	p_kind: String = "magic",
	on_hit: Callable = Callable(),
	p_scale: float = 1.0
) -> void:
	## Fly to a world point (gate / keep / siege engine) instead of a living CombatCharacter.
	_use_aim_point = true
	_aim_point = to
	_on_hit = on_hit
	_visual_scale = maxf(1.0, p_scale)
	_start = from
	target = null
	damage = dmg
	_attacker = attacker
	_manager = manager
	kind = p_kind if p_kind != "" else "magic"
	travel_time = clampf(duration, 0.22, 0.9)
	z_as_relative = false
	z_index = 55
	## Structure shots live under the siege plate; keep them in parent-local space
	## so zoom/pan cannot flip the flight path.
	position = from
	_build_visual()
	if _sprite:
		_sprite.z_as_relative = false
		_sprite.z_index = 56
		_sprite.scale *= _visual_scale


func _hunt_feel() -> bool:
	return _manager != null and is_instance_valid(_manager) and _manager.has_method("uses_hunt_hit_feel")


func _siege_fx():
	if _manager != null and is_instance_valid(_manager) and _attacker != null and is_instance_valid(_attacker):
		return _attacker._siege_fx()
	return null


func _build_visual() -> void:
	var siege_fx = _siege_fx()
	var hidden := false
	if siege_fx != null and is_instance_valid(siege_fx):
		hidden = not siege_fx.in_view(_start, 220.0)
		if target != null and is_instance_valid(target) and siege_fx.in_view(target.global_position, 220.0):
			hidden = false
		if _use_aim_point and siege_fx.in_view(_aim_point, 220.0):
			hidden = false
	if hidden:
		## Preserve the random sequence used by arrow variants.
		if kind == "arrow":
			randi()
	elif kind == "arrow":
		_build_arrow_visual()
	else:
		_build_magic_visual()
	var life := Timer.new()
	life.wait_time = travel_time + 0.8
	life.one_shot = true
	add_child(life)
	life.timeout.connect(_expire)
	life.start()


func _build_magic_visual() -> void:
	var anim := AnimatedSprite2D.new()
	anim.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	anim.centered = true
	anim.z_index = 50
	anim.scale = Vector2(1.8, 1.8)
	anim.sprite_frames = SpriteFactory.vfx_frames("magic")
	add_child(anim)
	_sprite = anim
	if anim.sprite_frames and anim.sprite_frames.has_animation("play"):
		anim.play("play")
	modulate = Color(1.3, 1.15, 1.0, 1.0)


func _build_arrow_visual() -> void:
	## Painted arrow sprites (red / classic / blue-fletch variants).
	var spr := Sprite2D.new()
	spr.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	spr.centered = true
	spr.z_index = 50
	var idx := randi() % 3
	var path := "res://assets/sprites/vfx/arrow/frame_%02d.png" % idx
	if ResourceLoader.exists(path):
		spr.texture = load(path) as Texture2D
	else:
		# Fallback: first frame only.
		spr.texture = load("res://assets/sprites/vfx/arrow/frame_00.png") as Texture2D
	add_child(spr)
	_sprite = spr
	# Texture is 112×32; half the previous combat scale so arrows don't dwarf actors.
	spr.scale = Vector2(0.475, 0.475)


func _process(delta: float) -> void:
	if not _alive:
		return
	var spd := 1.0
	if _manager != null and _manager.has_method("get_combat_speed"):
		spd = float(_manager.get_combat_speed())
	delta *= spd
	_elapsed += delta
	var t := clampf(_elapsed / travel_time, 0.0, 1.0)
	var end := _start + Vector2(80, -20)
	if _use_aim_point:
		end = _aim_point
	elif target != null and is_instance_valid(target) and not target.is_dead:
		end = target.global_position + Vector2(0, -18)
	var ease_t := 1.0 - pow(1.0 - t, 2.0)
	if _use_aim_point:
		position = _start.lerp(end, ease_t)
	else:
		global_position = _start.lerp(end, ease_t)
	rotation = (_start.direction_to(end).angle()) if end != _start else 0.0
	# Magic orb spins; arrows keep a stable tip-forward orientation.
	if kind != "arrow" and _sprite is AnimatedSprite2D:
		(_sprite as AnimatedSprite2D).rotation += delta * 8.0
	if t >= 1.0:
		_impact()


func _impact() -> void:
	if not _alive:
		return
	_alive = false
	var siege_fx = null
	if _manager != null and is_instance_valid(_manager):
		siege_fx = _manager.get("effects")
	## On a hunt the struck body shows the hit itself.
	var body_shows := _hunt_feel() and target != null and is_instance_valid(target) and not target.is_dead
	if siege_fx != null and is_instance_valid(siege_fx):
		siege_fx.show_effect("hit", global_position, 1.35 if kind == "arrow" else 1.6, 55, 0.45)
	elif not body_shows:
		var boom := AnimatedSprite2D.new()
		boom.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		boom.centered = true
		boom.z_index = 55 + (CombatFx.HUNT_FX_Z if _hunt_feel() else 0)
		boom.scale = Vector2(1.35, 1.35) if kind == "arrow" else Vector2(1.6, 1.6)
		boom.sprite_frames = SpriteFactory.vfx_frames("hit")
		var parent_node := get_parent()
		if parent_node:
			parent_node.add_child(boom)
			boom.global_position = global_position
		else:
			add_child(boom)
		if _visual_scale > 1.01:
			boom.scale *= clampf(_visual_scale * 0.55, 1.0, 2.4)
			boom.z_as_relative = false
			boom.z_index = 58
		if boom.sprite_frames and boom.sprite_frames.has_animation("play"):
			boom.play("play")
		boom.animation_finished.connect(boom.queue_free)
		var boom_life := Timer.new()
		boom_life.wait_time = 0.45
		boom_life.one_shot = true
		boom.add_child(boom_life)
		boom_life.timeout.connect(boom.queue_free)
		boom_life.start()

	if _on_hit.is_valid():
		_on_hit.call()
		if _attacker != null and is_instance_valid(_attacker):
			_attacker.damage_hits += 1
		queue_free()
		return

	if target != null and is_instance_valid(target) and not target.is_dead and damage > 0.0:
		var is_magic := kind != "arrow"
		target.take_damage(damage, _attacker, {"heavy": is_magic, "magic": is_magic, "ranged": true, "crit": crit})
		if _attacker != null and is_instance_valid(_attacker) and _attacker.has_method("_after_gear_hit"):
			_attacker._after_gear_hit(target, damage)
		if _attacker != null and is_instance_valid(_attacker):
			_attacker.damage_hits += 1
			if not target.is_dead:
				SocketEffects.apply_on_hit(_attacker, target, damage)
		if _manager != null and _manager.has_method("log_combat") and _attacker != null:
			_manager.log_combat("%s → %s  %d" % I18n.a([_attacker.display_name, target.display_name, int(round(damage))]))
		## On a hunt the target shakes the camera itself, by how hard it was hit.
		if not _hunt_feel():
			if _manager != null and _manager.has_method("shake_camera"):
				_manager.shake_camera(2.4 if kind == "arrow" else 3.5, 0.1)
			CombatFx.hit_stop(_manager, 0.04 if kind == "arrow" else 0.05)
	queue_free()


func _expire() -> void:
	if _alive:
		_alive = false
		queue_free()
