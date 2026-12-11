extends Node2D

## Placed siege weapon. Ticks gate and/or defender damage for its duration.
## Visuals: idle on sprite_move; on each shot swap to sprite_attack and fly/impact sprite_projectile.

signal finished(engine)

const Zones := preload("res://scripts/ui/siege_zones.gd")
const ATTACK_POSE_SEC := 0.42
const PROJECTILE_FLIGHT_SEC := 0.48
const IMPACT_HOLD_SEC := 0.28
const BODY_SCALE := Vector2(0.55, 0.55)
const PROJ_SCALE := Vector2(0.42, 0.42)

var field = null
var gate_id: String = ""
var item_id: String = ""
var display_name: String = ""
var ttl: float = 1.0
var tick_every: float = 1.0
var tick_left: float = 0.0
var shots_left: int = -1
var atk: float = 0.0
var gate_mult: float = 1.0
var hit_gate: bool = false
var hit_foes: bool = false
var aoe: bool = false
var pellet_count: int = 1
var ally_mit: float = 1.0
var _sprite: Sprite2D = null
var _label: Label = null
var _tex_move: Texture2D = null
var _tex_attack: Texture2D = null
var _tex_projectile: Texture2D = null
var _projectile_kind: String = ""
var _attack_pose_left: float = 0.0


func setup(p_field, p_gate: String, item: Dictionary) -> void:
	field = p_field
	gate_id = p_gate
	item_id = str(item.get("id", ""))
	display_name = str(item.get("name", item_id))
	atk = float(item.get("atk", 0))
	gate_mult = float(item.get("gate_atk_mult", 1.0))
	ttl = maxf(0.5, float(item.get("duration_sec", 8)))
	tick_every = maxf(0.4, float(item.get("tick_sec", item.get("reload_sec", 2.5))))
	tick_left = 0.15
	aoe = bool(item.get("aoe", false))
	pellet_count = maxi(1, int(item.get("pellet_count", item.get("burst_count", 1))))
	ally_mit = float(item.get("ally_damage_taken_mult", 1.0))
	_projectile_kind = str(item.get("projectile_kind", ""))
	var role := str(item.get("siege_role", "GATE"))
	var contexts: Array = item.get("siege_contexts", [])
	var can_gate := contexts.has("siege_gate") or role == "GATE" or role == "DUAL"
	var can_foe := contexts.has("boss_zone") or role == "ASSAULT" or role == "DUAL"
	hit_gate = can_gate and atk > 0.0
	hit_foes = can_foe and atk > 0.0
	## Gate-only engines still chip the door; assault-only engines hit defenders.
	if not hit_gate and not hit_foes:
		hit_gate = atk > 0.0
	if item.has("shots"):
		shots_left = maxi(1, int(item.get("shots", 1)))
	_build_visual(item)
	z_index = 8


func _build_visual(item: Dictionary) -> void:
	_tex_move = _load_tex(str(item.get("sprite_move", "")))
	_tex_attack = _load_tex(str(item.get("sprite_attack", "")))
	_tex_projectile = _load_tex(str(item.get("sprite_projectile", "")))
	if _tex_move == null:
		_tex_move = _load_tex(str(item.get("icon", "")))
	_sprite = Sprite2D.new()
	_sprite.centered = true
	_sprite.scale = BODY_SCALE
	if _tex_move:
		_sprite.texture = _tex_move
	else:
		var stub := ColorRect.new()
		stub.size = Vector2(64, 64)
		stub.position = Vector2(-32, -32)
		stub.color = Color(0.85, 0.55, 0.2, 0.95)
		add_child(stub)
	add_child(_sprite)
	_label = Label.new()
	_label.position = Vector2(-70, -78)
	_label.size = Vector2(140, 24)
	_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_label.add_theme_font_size_override("font_size", 14)
	_label.add_theme_color_override("font_color", Color(1, 0.92, 0.55))
	_label.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.95))
	_label.add_theme_constant_override("outline_size", 4)
	_label.text = display_name
	add_child(_label)


func _load_tex(path: String) -> Texture2D:
	if path == "" or not ResourceLoader.exists(path):
		return null
	return load(path) as Texture2D


func _process(delta: float) -> void:
	if field == null:
		return
	ttl -= delta
	tick_left -= delta
	if _attack_pose_left > 0.0:
		_attack_pose_left -= delta
		if _attack_pose_left <= 0.0 and _sprite != null and _tex_move != null:
			_sprite.texture = _tex_move
			_sprite.scale = BODY_SCALE
	if _label:
		_label.text = "%s %.0fs" % [display_name, maxf(0.0, ttl)]
	if tick_left <= 0.0 and (shots_left != 0):
		tick_left = tick_every
		_fire()
		if shots_left > 0:
			shots_left -= 1
	if ttl <= 0.0 or shots_left == 0:
		finished.emit(self)
		queue_free()


func _fire() -> void:
	if field == null:
		return
	_play_attack_vfx()
	if hit_gate and not bool(field.is_breached(gate_id)):
		var dmg := atk * gate_mult
		field.apply_engine_gate_damage(gate_id, dmg)
	if hit_foes:
		field.apply_engine_foe_damage(gate_id, atk, aoe, pellet_count)


func _play_attack_vfx() -> void:
	## Body pose: attack cut, then return to move after ATTACK_POSE_SEC.
	if _sprite != null and _tex_attack != null:
		_sprite.texture = _tex_attack
		_attack_pose_left = ATTACK_POSE_SEC
		_sprite.scale = BODY_SCALE * 1.08
		var punch := create_tween()
		punch.tween_property(_sprite, "scale", BODY_SCALE, 0.18).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	var aim := _aim_point()
	if _tex_projectile == null:
		return
	var kind := _projectile_kind
	if kind == "impact" or kind == "explosion":
		_spawn_impact_vfx(aim)
		return
	var shots := _visual_shot_count(kind)
	for i in range(shots):
		var spread := 0.0
		if shots > 1:
			spread = lerpf(-22.0, 22.0, float(i) / float(shots - 1))
		_spawn_flying_projectile(aim, spread, float(i) * 0.04)


func _visual_shot_count(kind: String) -> int:
	match kind:
		"pellets":
			return clampi(pellet_count, 1, 5)
		"singijeon":
			return clampi(maxi(pellet_count, 4), 3, 6)
		_:
			return 1


func _aim_point() -> Vector2:
	## Prefer the gate door; if assault-only, aim at a living defender when available.
	if hit_foes and not hit_gate and field != null and field.has_method("fighters_on"):
		for f in field.fighters_on(gate_id):
			if f == null or not is_instance_valid(f) or bool(f.is_dead):
				continue
			if str(f.siege_side) == "def":
				return f.global_position
	return Zones.door_point(gate_id)


func _spawn_flying_projectile(aim: Vector2, lateral_spread: float, delay: float) -> void:
	var host: Node = get_parent()
	if host == null:
		host = self
	var proj := Sprite2D.new()
	proj.centered = true
	proj.texture = _tex_projectile
	proj.scale = PROJ_SCALE
	proj.z_index = z_index + 2
	proj.modulate = Color(1, 1, 1, 0)
	host.add_child(proj)
	var start: Vector2 = global_position + Vector2(8, -12)
	var end: Vector2 = aim + Vector2(lateral_spread, -8.0 + absf(lateral_spread) * 0.15)
	proj.global_position = start
	var dir := end - start
	if dir.length_squared() > 1.0:
		proj.rotation = dir.angle()
	var lofted := _projectile_kind in ["stone", "cannonball", "rocket_arrow", "singijeon"]
	var mid := start.lerp(end, 0.5) + Vector2(0, -48.0 if lofted else 0.0)
	var state := {
		"proj": proj,
		"start": start,
		"mid": mid,
		"end": end,
	}
	var tw := proj.create_tween()
	if delay > 0.0:
		tw.tween_interval(delay)
	tw.tween_property(proj, "modulate:a", 1.0, 0.05)
	tw.parallel().tween_method(_update_projectile_flight.bind(state), 0.0, 1.0, PROJECTILE_FLIGHT_SEC).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tw.tween_callback(_finish_projectile_flight.bind(proj))


func _update_projectile_flight(t: float, state: Dictionary) -> void:
	var proj = state.get("proj")
	if proj == null or not is_instance_valid(proj):
		return
	var start: Vector2 = state["start"]
	var mid: Vector2 = state["mid"]
	var end: Vector2 = state["end"]
	var p := _quad_bezier(start, mid, end, t)
	proj.global_position = p
	var look := _quad_bezier(start, mid, end, mini(t + 0.04, 1.0)) - p
	if look.length_squared() > 1.0:
		proj.rotation = look.angle()


func _finish_projectile_flight(proj: Sprite2D) -> void:
	if proj == null or not is_instance_valid(proj):
		return
	_flash_impact(proj.global_position)
	proj.queue_free()


func _spawn_impact_vfx(aim: Vector2) -> void:
	var host: Node = get_parent()
	if host == null:
		host = self
	var fx := Sprite2D.new()
	fx.centered = true
	fx.texture = _tex_projectile
	fx.scale = PROJ_SCALE * 0.2
	fx.z_index = z_index + 2
	fx.modulate = Color(1, 1, 1, 0.95)
	host.add_child(fx)
	fx.global_position = aim
	var tw := fx.create_tween()
	tw.tween_property(fx, "scale", PROJ_SCALE * 1.15, IMPACT_HOLD_SEC * 0.55).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.parallel().tween_property(fx, "modulate:a", 0.0, IMPACT_HOLD_SEC).set_delay(IMPACT_HOLD_SEC * 0.25)
	tw.tween_callback(fx.queue_free)


func _flash_impact(world_pos: Vector2) -> void:
	## Brief flash at hit for flying projectiles without a separate impact sheet.
	var host: Node = get_parent()
	if host == null or _tex_projectile == null:
		return
	var flash := Sprite2D.new()
	flash.centered = true
	flash.texture = _tex_projectile
	flash.scale = PROJ_SCALE * 0.55
	flash.modulate = Color(1.0, 0.92, 0.55, 0.9)
	flash.z_index = z_index + 3
	host.add_child(flash)
	flash.global_position = world_pos
	var tw := flash.create_tween()
	tw.tween_property(flash, "scale", PROJ_SCALE * 0.9, 0.12)
	tw.parallel().tween_property(flash, "modulate:a", 0.0, 0.18)
	tw.tween_callback(flash.queue_free)


func _quad_bezier(a: Vector2, b: Vector2, c: Vector2, t: float) -> Vector2:
	var u := 1.0 - t
	return u * u * a + 2.0 * u * t * b + t * t * c
