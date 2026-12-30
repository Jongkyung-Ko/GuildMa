extends Node2D

## Placed siege weapon. Ticks gate and/or defender damage for its duration.
## Visuals: idle on sprite_move; on each shot play sprite_attack_frames when present,
## otherwise swap to sprite_attack. Flying shots use sprite_projectile_frames when present.

const I18n = preload("res://scripts/core/i18n.gd")

signal finished(engine)
signal destroyed(engine)

const Zones := preload("res://scripts/ui/siege_zones.gd")
const BreachFxScript := preload("res://scripts/ui/siege_gate_breach_fx.gd")
const ATTACK_POSE_SEC := 0.55
const ATTACK_FRAME_SEC := 0.10
const RELEASE_FRAME := 3
const PROJECTILE_FLIGHT_SEC := 0.62
const IMPACT_HOLD_SEC := 0.36
## Display only. Shared engines draw at 0.55 * 0.475 so the median engine stands about
## 120% of a typical fighter's on-screen height. Combat values do not use these.
const BODY_SCALE := Vector2(0.26125, 0.26125)
## Trebuchet art is drawn smaller already; 0.385 * 0.645 brings it to about the same 120%.
const TREBUCHET_SCALE := Vector2(0.2483, 0.2483)
const PROJ_SCALE := Vector2(0.62, 0.62)
## Painted arrowhead direction in degrees (0 = right).
## First value is the fallback image; the rest are the flight frames.
const ARROW_ART_DEG := {
	"siege_ballista": [-45.4, -37.5, -45.4, -55.4],
	"siege_general_arrow": [142.7, 150.6, 142.7, 132.6],
	"siege_hwacha": [-39.0, -31.1, -39.0, -49.0],
	"siege_tower": [136.3, 144.3, 136.3, 126.3],
}
## Chrome and shot origins were placed for the old body size; follow the new display scale.
const CHROME_SCALE := 0.475
const TREBUCHET_CHROME_SCALE := 0.645
## Art throws toward local left. Offset is the sling side of the 384px body at BODY_SCALE.
const SLING_SIDE := 36.0
const SLING_LIFT := -48.0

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
var _attack_frames: Array = []
var _proj_frames: Array = []
var _projectile_kind: String = ""
var _attack_pose_left: float = 0.0
var _frame_index: int = -1
var _frame_left: float = 0.0
var _release_pending: bool = false
var _release_aim: Vector2 = Vector2.ZERO
var _facing_right: bool = false
var hp: float = 0.0
var hp_max: float = 0.0
var is_dead: bool = false
var _hp_bg: ColorRect = null
var _hp_fill: ColorRect = null
var _flash_t: float = 0.0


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
	hp_max = maxf(0.0, float(item.get("structure_hp", 0)))
	hp = hp_max
	is_dead = false
	_build_visual(item)
	z_index = 8


func _build_visual(item: Dictionary) -> void:
	_tex_move = _load_tex(str(item.get("sprite_move", "")))
	_tex_attack = _load_tex(str(item.get("sprite_attack", "")))
	_tex_projectile = _load_tex(str(item.get("sprite_projectile", "")))
	_attack_frames = _load_frames(item.get("sprite_attack_frames", []))
	_proj_frames = _load_frames(item.get("sprite_projectile_frames", []))
	if not _proj_frames.is_empty():
		_tex_projectile = _proj_frames[0]
	if _tex_move == null:
		_tex_move = _load_tex(str(item.get("icon", "")))
	_sprite = Sprite2D.new()
	_sprite.centered = true
	_sprite.scale = _body_scale()
	if _tex_move:
		_sprite.texture = _tex_move
	else:
		var stub := ColorRect.new()
		stub.size = Vector2(64, 64) * _chrome_scale()
		stub.position = Vector2(-32, -32) * _chrome_scale()
		stub.color = Color(0.85, 0.55, 0.2, 0.95)
		add_child(stub)
	add_child(_sprite)
	_label = Label.new()
	var chrome := _chrome_scale()
	_label.position = Vector2(-70, -78.0 * chrome - 24.0 * (1.0 - chrome))
	_label.size = Vector2(140, 24)
	_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_label.add_theme_font_size_override("font_size", 14)
	_label.add_theme_color_override("font_color", Color(1, 0.92, 0.55))
	_label.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.95))
	_label.add_theme_constant_override("outline_size", 4)
	_label.text = display_name
	add_child(_label)
	if hp_max > 0.0:
		_hp_bg = ColorRect.new()
		_hp_bg.position = Vector2(-56.0 * chrome, -52.0 * chrome - 8.0 * (1.0 - chrome) - 24.0 * (1.0 - chrome))
		_hp_bg.size = Vector2(112.0 * chrome, 8)
		_hp_bg.color = Color(0.08, 0.07, 0.06, 0.88)
		_hp_bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(_hp_bg)
		_hp_fill = ColorRect.new()
		_hp_fill.position = Vector2(-54.0 * chrome, -50.0 * chrome - 8.0 * (1.0 - chrome) - 24.0 * (1.0 - chrome))
		_hp_fill.size = Vector2(108.0 * chrome, 4)
		_hp_fill.color = Color(0.92, 0.72, 0.28, 0.98)
		_hp_fill.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(_hp_fill)
	_refresh_hp_chrome()
	_face_gate()


func _load_tex(path: String) -> Texture2D:
	if path == "" or not ResourceLoader.exists(path):
		return null
	return load(path) as Texture2D


func _load_frames(paths) -> Array:
	var out: Array = []
	if typeof(paths) != TYPE_ARRAY:
		return out
	for p in paths:
		var tex := _load_tex(str(p))
		if tex != null:
			out.append(tex)
	return out


func _chrome_scale() -> float:
	if item_id == "siege_trebuchet":
		return TREBUCHET_CHROME_SCALE
	return CHROME_SCALE


func _body_scale() -> Vector2:
	if item_id == "siege_trebuchet":
		return TREBUCHET_SCALE
	return BODY_SCALE


func _sling_scale() -> float:
	if item_id == "siege_trebuchet":
		return 0.7
	if _projectile_kind in ["bolt", "arrow", "rocket_arrow", "cannonball", "singijeon", "pellets", "stone"]:
		return 0.85
	return 1.0


func _uses_frame_attack() -> bool:
	return not _attack_frames.is_empty()


func _face_gate() -> void:
	## Side-view art throws left. Flip when the aimed gate sits to the right.
	if _sprite == null:
		return
	var aim := _visual_aim()
	## Actors live in plate space. Use local position so camera zoom does not flip the wrong way.
	_facing_right = aim.x - position.x > 16.0
	_sprite.flip_h = _facing_right


func is_attackable() -> bool:
	return not is_dead and hp_max > 0.0 and hp > 0.0


func _process(delta: float) -> void:
	if field == null or is_dead:
		return
	if _flash_t > 0.0:
		_flash_t = maxf(0.0, _flash_t - delta)
		if _flash_t <= 0.0 and _sprite != null:
			_sprite.modulate = Color.WHITE
	ttl -= delta
	tick_left -= delta
	if _frame_index >= 0:
		_frame_left -= delta
		while _frame_left <= 0.0 and _frame_index >= 0:
			_frame_index += 1
			if _frame_index >= _attack_frames.size():
				_finish_attack_frames()
				break
			_frame_left += ATTACK_FRAME_SEC
			_show_attack_frame(_frame_index)
			_try_release()
	elif _attack_pose_left > 0.0:
		_attack_pose_left -= delta
		if _attack_pose_left <= 0.0 and _sprite != null and _tex_move != null:
			_sprite.texture = _tex_move
			_sprite.scale = _body_scale()
	if _label:
		if hp_max > 0.0:
			_label.text = "%s  %d  %.0fs" % I18n.a([display_name, int(round(hp)), maxf(0.0, ttl)])
		else:
			_label.text = "%s %.0fs" % I18n.a([display_name, maxf(0.0, ttl)])
	if tick_left <= 0.0 and shots_left != 0:
		tick_left = tick_every
		_fire()
		if shots_left > 0:
			shots_left -= 1
	## Shot-limited engines keep their mount until duration ends (e.g. 대장군전).
	if ttl <= 0.0:
		_despawn_timer()


func _despawn_timer() -> void:
	if is_dead:
		return
	finished.emit(self)
	queue_free()


func take_damage(amount: float, _attacker = null, _opts: Dictionary = {}) -> void:
	if is_dead or hp_max <= 0.0 or amount <= 0.0:
		return
	hp = maxf(0.0, hp - amount)
	_refresh_hp_chrome()
	_flash_t = 0.14
	if _sprite:
		_sprite.modulate = Color(1.9, 1.7, 1.45, 1.0)
	var host: Node = get_parent()
	CombatFx.spawn_number(host if host else self, global_position + Vector2(0, -36.0 * _chrome_scale()), int(round(amount)), "damage")
	if field != null and field.has_method("spawn_structure_dust"):
		field.spawn_structure_dust(position + Vector2(0, -24.0 * _chrome_scale()), str(get_instance_id()))
	if hp <= 0.0:
		_collapse()


func _refresh_hp_chrome() -> void:
	if _hp_fill == null:
		return
	var ratio := 0.0 if hp_max <= 0.0 else clampf(hp / hp_max, 0.0, 1.0)
	_hp_fill.size.x = 108.0 * _chrome_scale() * ratio
	_hp_fill.color = Color(0.92, 0.72, 0.28, 0.98) if ratio > 0.35 else Color(0.92, 0.32, 0.28, 0.98)


func _collapse() -> void:
	if is_dead:
		return
	is_dead = true
	hp = 0.0
	_refresh_hp_chrome()
	if field != null and field.has_method("spawn_structure_breach"):
		field.spawn_structure_breach(position)
	else:
		_spawn_local_breach()
	destroyed.emit(self)
	finished.emit(self)
	queue_free()


func _spawn_local_breach() -> void:
	var host: Node = get_parent()
	if host == null:
		host = self
	var fx: Node2D = BreachFxScript.new()
	fx.mode = "breach"
	host.add_child(fx)
	fx.position = position if host != self else Vector2.ZERO
	var audio := get_node_or_null("/root/AudioManager")
	if audio and audio.has_method("play_sfx"):
		audio.play_sfx("gate_breach", 1.0)


func _fire() -> void:
	if field == null or is_dead:
		return
	_play_attack_vfx()
	if hit_gate and not bool(field.is_breached(gate_id)):
		var dmg := atk * gate_mult
		field.apply_engine_gate_damage(gate_id, dmg)
	if hit_foes:
		field.apply_engine_foe_damage(gate_id, atk, aoe, pellet_count)


func _play_attack_vfx() -> void:
	_face_gate()
	var aim := _visual_aim()
	if not _attack_frames.is_empty():
		## Wind up through the throw, then release the stone from the sling.
		_attack_pose_left = ATTACK_FRAME_SEC * float(_attack_frames.size())
		_frame_index = 0
		_frame_left = ATTACK_FRAME_SEC
		_release_pending = _tex_projectile != null
		_release_aim = aim
		_show_attack_frame(0)
		_punch_scale()
		return
	## Body pose: attack cut, then return to move after ATTACK_POSE_SEC.
	if _sprite != null and _tex_attack != null:
		_sprite.texture = _tex_attack
		_attack_pose_left = ATTACK_POSE_SEC
		_punch_scale()
	_launch_visual(aim)


func _punch_scale() -> void:
	if _sprite == null:
		return
	_sprite.scale = _body_scale() * 1.08
	var punch := create_tween()
	punch.tween_property(_sprite, "scale", _body_scale(), 0.18).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func _show_attack_frame(index: int) -> void:
	if _sprite == null or index < 0 or index >= _attack_frames.size():
		return
	_sprite.texture = _attack_frames[index]
	_attack_pose_left = maxf(_attack_pose_left, ATTACK_FRAME_SEC)


func _try_release() -> void:
	if not _release_pending or _frame_index < RELEASE_FRAME:
		return
	_release_pending = false
	_launch_visual(_release_aim)


func _finish_attack_frames() -> void:
	if _release_pending:
		_release_pending = false
		_launch_visual(_release_aim)
	_frame_index = -1
	_frame_left = 0.0
	_attack_pose_left = 0.0
	if _sprite != null and _tex_move != null:
		_sprite.texture = _tex_move
		_sprite.scale = _body_scale()


func _launch_visual(aim: Vector2) -> void:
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


func _visual_aim() -> Vector2:
	## Flying and impact shots aim at the painted gate passage, not just the lane door point.
	if hit_gate and _projectile_kind != "":
		return Zones.gate_center(gate_id)
	return _aim_point()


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
	var shot_scale := PROJ_SCALE
	if _projectile_kind in ["bolt", "arrow"]:
		shot_scale = Vector2(0.95, 0.95)
	proj.scale = shot_scale * _chrome_scale()
	proj.z_as_relative = false
	proj.z_index = 28
	proj.modulate = Color(1, 1, 1, 1)
	host.add_child(proj)
	var start: Vector2 = _sling_point()
	var end: Vector2 = aim + Vector2(lateral_spread, -8.0 + absf(lateral_spread) * 0.15)
	proj.position = start
	var dir := end - start
	if dir.length_squared() > 1.0:
		proj.rotation = _projectile_rotation(proj, dir.angle())
	var lofted := _projectile_kind in ["stone", "cannonball", "rocket_arrow", "singijeon"]
	var mid := start.lerp(end, 0.5) + Vector2(0, -48.0 if lofted else (-18.0 if _projectile_kind in ["bolt", "arrow", "pellets"] else 0.0))
	var flight := PROJECTILE_FLIGHT_SEC
	if item_id == "siege_trebuchet" or lofted:
		flight = 0.95
	elif _projectile_kind in ["bolt", "arrow"]:
		flight = 0.72
	var state := {
		"proj": proj,
		"start": start,
		"mid": mid,
		"end": end,
	}
	var tw := proj.create_tween()
	if delay > 0.0:
		tw.tween_interval(delay)
	tw.tween_method(_update_projectile_flight.bind(state), 0.0, 1.0, flight).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tw.tween_callback(_finish_projectile_flight.bind(proj))


func _sling_point() -> Vector2:
	## Leave from the throwing side, then the flight tween carries the shot to the gate.
	var aim := _visual_aim()
	var to_gate := aim - position
	if item_id == "siege_tower":
		## Archers stand on the ladder deck, not at the wheel sling.
		var side := 1.0 if _facing_right else -1.0
		return position + Vector2(side * 14.0, -118.0) * _chrome_scale()
	if absf(to_gate.x) <= 16.0:
		## 중문: gate is above the engine, so the stone leaves upward.
		return position + Vector2(0.0, (SLING_LIFT - 10.0) * _sling_scale() * _chrome_scale())
	var side := 1.0 if _facing_right else -1.0
	return position + Vector2(side * SLING_SIDE * _sling_scale(), SLING_LIFT * _sling_scale()) * _chrome_scale()


func _update_projectile_flight(t: float, state: Dictionary) -> void:
	var proj = state.get("proj")
	if proj == null or not is_instance_valid(proj):
		return
	var start: Vector2 = state["start"]
	var mid: Vector2 = state["mid"]
	var end: Vector2 = state["end"]
	var p := _quad_bezier(start, mid, end, t)
	proj.position = p
	if not _proj_frames.is_empty():
		var fi := clampi(int(t * float(_proj_frames.size())), 0, _proj_frames.size() - 1)
		proj.texture = _proj_frames[fi]
	var look := _quad_bezier(start, mid, end, minf(t + 0.04, 1.0)) - p
	if look.length_squared() > 1.0:
		state["flight_angle"] = look.angle()
	if state.has("flight_angle"):
		proj.rotation = _projectile_rotation(proj, float(state["flight_angle"]))


func _projectile_rotation(proj: Sprite2D, travel_angle: float) -> float:
	if not ARROW_ART_DEG.has(item_id):
		return travel_angle
	var angles: Array = ARROW_ART_DEG[item_id]
	var frame := _proj_frames.find(proj.texture)
	var index := 0 if frame < 0 else mini(frame + 1, angles.size() - 1)
	return travel_angle - deg_to_rad(float(angles[index]))


func _finish_projectile_flight(proj: Sprite2D) -> void:
	if proj == null or not is_instance_valid(proj):
		return
	_flash_impact(proj.position)
	if field != null and field.has_method("spawn_structure_dust"):
		field.spawn_structure_dust(proj.position, "gate:%s" % gate_id)
	proj.queue_free()


func _spawn_impact_vfx(aim: Vector2) -> void:
	var host: Node = get_parent()
	if host == null:
		host = self
	var fx := Sprite2D.new()
	fx.centered = true
	fx.texture = _tex_projectile
	fx.scale = PROJ_SCALE * 0.2 * _chrome_scale()
	fx.z_index = z_index + 2
	fx.modulate = Color(1, 1, 1, 0.95)
	host.add_child(fx)
	fx.position = aim
	var tw := fx.create_tween()
	tw.tween_property(fx, "scale", PROJ_SCALE * 1.15 * _chrome_scale(), IMPACT_HOLD_SEC * 0.55).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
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
	flash.scale = PROJ_SCALE * 0.55 * _chrome_scale()
	flash.modulate = Color(1.0, 0.92, 0.55, 0.9)
	flash.z_as_relative = false
	flash.z_index = 30
	host.add_child(flash)
	flash.position = world_pos
	var tw := flash.create_tween()
	tw.tween_property(flash, "scale", PROJ_SCALE * 0.9 * _chrome_scale(), 0.12)
	tw.parallel().tween_property(flash, "modulate:a", 0.0, 0.18)
	tw.tween_callback(flash.queue_free)


func _quad_bezier(a: Vector2, b: Vector2, c: Vector2, t: float) -> Vector2:
	var u := 1.0 - t
	return u * u * a + 2.0 * u * t * b + t * t * c
