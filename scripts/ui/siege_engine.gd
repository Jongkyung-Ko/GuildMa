extends Node2D

## Placed siege weapon. Ticks gate and/or defender damage for its duration.
## Visuals: half-size body, attack pose swap, flying projectile / impact FX.

signal finished(engine)

## Previous body scale was 0.55; keep engines at half that footprint.
const BODY_SCALE := 0.275
const PROJ_SCALE := 0.28
const ATTACK_HOLD := 0.45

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
var projectile_kind: String = "stone"

var _sprite: Sprite2D = null
var _label: Label = null
var _tex_idle: Texture2D = null
var _tex_attack: Texture2D = null
var _tex_projectile: Texture2D = null
var _attack_left: float = 0.0
var _rest_offset: Vector2 = Vector2.ZERO
var _shots: Array = [] ## pending visual+damage packets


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
	projectile_kind = str(item.get("projectile_kind", "stone"))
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
	_load_textures(item)
	_build_visual()
	z_index = 8


func _load_textures(item: Dictionary) -> void:
	_tex_idle = _try_tex(str(item.get("sprite_move", "")))
	if _tex_idle == null:
		_tex_idle = _try_tex(str(item.get("icon", "")))
	_tex_attack = _try_tex(str(item.get("sprite_attack", "")))
	if _tex_attack == null:
		_tex_attack = _tex_idle
	_tex_projectile = _try_tex(str(item.get("sprite_projectile", "")))


func _try_tex(path: String) -> Texture2D:
	if path == "" or not ResourceLoader.exists(path):
		return null
	return load(path) as Texture2D


func _build_visual() -> void:
	_sprite = Sprite2D.new()
	_sprite.centered = true
	_sprite.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	_sprite.scale = Vector2(BODY_SCALE, BODY_SCALE)
	if _tex_idle:
		_sprite.texture = _tex_idle
	else:
		var stub := ColorRect.new()
		stub.size = Vector2(36, 36)
		stub.position = Vector2(-18, -18)
		stub.color = Color(0.85, 0.55, 0.2, 0.95)
		add_child(stub)
	add_child(_sprite)
	_face_target()
	_label = Label.new()
	_label.position = Vector2(-48, -52)
	_label.size = Vector2(96, 20)
	_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_label.add_theme_font_size_override("font_size", 11)
	_label.add_theme_color_override("font_color", Color(1, 0.92, 0.55))
	_label.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.95))
	_label.add_theme_constant_override("outline_size", 3)
	_label.text = display_name
	add_child(_label)


func _face_target() -> void:
	if _sprite == null:
		return
	var aim := _aim_point()
	var dx := aim.x - global_position.x
	## Flip so the "front" of the art faces the door / foes.
	_sprite.flip_h = dx < 0.0


func _aim_point() -> Vector2:
	if field != null and field.has_method("engine_aim_point"):
		return field.engine_aim_point(gate_id)
	return SiegeZones.door_point(gate_id)


func _process(delta: float) -> void:
	if field == null:
		return
	ttl -= delta
	tick_left -= delta
	if _label:
		_label.text = "%s %.0fs" % [display_name, maxf(0.0, ttl)]
	_tick_attack_pose(delta)
	_tick_shots(delta)
	var alive := ttl > 0.0 and shots_left != 0
	if alive and tick_left <= 0.0:
		tick_left = tick_every
		_fire()
		if shots_left > 0:
			shots_left -= 1
	if not alive and _shots.is_empty():
		## Wait for in-flight shots so delayed impact damage still lands.
		finished.emit(self)
		queue_free()


func _tick_attack_pose(delta: float) -> void:
	if _attack_left <= 0.0:
		return
	_attack_left -= delta
	if _sprite:
		## Recoil kick then ease back.
		var t := 1.0 - clampf(_attack_left / ATTACK_HOLD, 0.0, 1.0)
		var kick := _rest_offset.lerp(Vector2.ZERO, t * t)
		_sprite.position = kick
		if _attack_left <= 0.0:
			_sprite.texture = _tex_idle if _tex_idle else _sprite.texture
			_sprite.position = Vector2.ZERO
			_sprite.modulate = Color.WHITE


func _fire() -> void:
	if field == null:
		return
	_play_attack_fx()
	var targets := _collect_shot_targets()
	if targets.is_empty():
		## Still show a shot toward the door so the fire pose is readable.
		targets.append({"kind": "gate", "pos": _aim_point(), "gate_dmg": 0.0, "foe": null, "foe_dmg": 0.0})
	var n := targets.size()
	for i in range(n):
		var tgt: Dictionary = targets[i]
		_spawn_shot(tgt, i, n)


func _play_attack_fx() -> void:
	_face_target()
	_attack_left = ATTACK_HOLD
	if _sprite:
		if _tex_attack:
			_sprite.texture = _tex_attack
		var aim := _aim_point()
		var away := global_position.direction_to(aim)
		if away.length_squared() < 0.001:
			away = Vector2(0, -1)
		## Kick opposite the shot direction (recoil).
		_rest_offset = -away * 10.0
		_sprite.position = _rest_offset
		_sprite.modulate = Color(1.35, 1.2, 0.85, 1.0)
	_spawn_muzzle_flash()


func _spawn_muzzle_flash() -> void:
	var flash := Node2D.new()
	flash.z_index = 12
	add_child(flash)
	var aim := _aim_point()
	var dir := global_position.direction_to(aim)
	if dir.length_squared() < 0.001:
		dir = Vector2(0, -1)
	flash.position = dir * 22.0
	var core := Polygon2D.new()
	core.color = Color(1.0, 0.85, 0.35, 0.95)
	core.polygon = PackedVector2Array([
		Vector2(0, -6), Vector2(14, 0), Vector2(0, 6), Vector2(-4, 0)
	])
	core.rotation = dir.angle()
	flash.add_child(core)
	var ring := Polygon2D.new()
	ring.color = Color(1.0, 0.55, 0.15, 0.55)
	ring.polygon = PackedVector2Array([
		Vector2(-8, -8), Vector2(8, -8), Vector2(8, 8), Vector2(-8, 8)
	])
	flash.add_child(ring)
	## Manual fade so validate's synthetic _process still advances it.
	flash.set_meta("life", 0.18)
	flash.set_meta("kind", "muzzle")
	_shots.append({"node": flash, "kind": "muzzle", "t": 0.0, "dur": 0.18})


func _collect_shot_targets() -> Array:
	var out: Array = []
	var gate_dmg := 0.0
	if hit_gate and field != null and not bool(field.is_breached(gate_id)):
		gate_dmg = atk * gate_mult
	var foes: Array = []
	if hit_foes and field != null:
		for f in field.fighters_on(gate_id):
			if f == null or not is_instance_valid(f) or f.is_dead:
				continue
			if str(f.siege_side) != "def":
				continue
			foes.append(f)
	## Impact / explosion: one packet that applies all damage on arrival.
	if projectile_kind in ["impact", "explosion"]:
		var pos := _aim_point()
		var foe0 = foes[0] if not foes.is_empty() else null
		if foe0 != null:
			pos = foe0.global_position
		out.append({
			"kind": "blast",
			"pos": pos,
			"gate_dmg": gate_dmg,
			"foe": null,
			"foe_dmg": 0.0,
			"aoe_dmg": atk if (hit_foes and aoe) else 0.0,
			"foes": foes if hit_foes else [],
			"single_foe_dmg": atk if (hit_foes and not aoe and not foes.is_empty()) else 0.0,
		})
		return out
	## Pellets / salvo: fan multiple projectiles.
	var count := 1
	if projectile_kind in ["pellets", "singijeon"] or pellet_count > 1:
		count = maxi(pellet_count, 1)
		if projectile_kind == "singijeon":
			count = mini(count, 6) ## Visual salvo, not all 12 at once.
		count = mini(count, 8)
	if gate_dmg > 0.0:
		## One (or fan) toward the gate, damage applied by the lead shot.
		for i in range(maxi(1, mini(count, 3) if projectile_kind == "pellets" else 1)):
			var spread := Vector2(randf_range(-18, 18), randf_range(-12, 12)) if count > 1 else Vector2.ZERO
			out.append({
				"kind": "gate",
				"pos": _aim_point() + spread,
				"gate_dmg": gate_dmg if i == 0 else 0.0,
				"foe": null,
				"foe_dmg": 0.0,
			})
	if hit_foes and not foes.is_empty():
		if aoe:
			for f2 in foes:
				out.append({
					"kind": "foe",
					"pos": f2.global_position + Vector2(0, -12),
					"gate_dmg": 0.0,
					"foe": f2,
					"foe_dmg": atk,
				})
		else:
			var n := mini(count, foes.size())
			for i in range(n):
				var f3 = foes[i]
				var spread2 := Vector2(randf_range(-10, 10), randf_range(-8, 8)) if count > 1 else Vector2.ZERO
				out.append({
					"kind": "foe",
					"pos": f3.global_position + Vector2(0, -12) + spread2,
					"gate_dmg": 0.0,
					"foe": f3,
					"foe_dmg": atk,
				})
	return out


func _spawn_shot(tgt: Dictionary, index: int, total: int) -> void:
	var end: Vector2 = tgt.get("pos", _aim_point())
	var start := global_position + Vector2(0, -8)
	var kind := projectile_kind
	var travel := _travel_time_for(kind)
	## Stagger multi-shot salvos slightly.
	var delay := float(index) * 0.04
	var node := Node2D.new()
	node.z_index = 20
	node.visible = delay <= 0.0
	var parent_node: Node = get_parent() if get_parent() else self
	parent_node.add_child(node)
	node.global_position = start
	_build_proj_visual(node, kind)
	var arc := _arc_height_for(kind)
	## Fan angle offset for pellets.
	if total > 1 and kind in ["pellets", "singijeon"]:
		var fan := (float(index) - float(total - 1) * 0.5) * 10.0
		end += Vector2(fan, 0)
	_shots.append({
		"node": node,
		"kind": "proj",
		"t": -delay,
		"dur": travel,
		"start": start,
		"end": end,
		"arc": arc,
		"gate_dmg": float(tgt.get("gate_dmg", 0.0)),
		"foe": tgt.get("foe", null),
		"foe_dmg": float(tgt.get("foe_dmg", 0.0)),
		"aoe_dmg": float(tgt.get("aoe_dmg", 0.0)),
		"foes": tgt.get("foes", []),
		"single_foe_dmg": float(tgt.get("single_foe_dmg", 0.0)),
		"spin": kind in ["stone", "cannonball", "explosion"],
	})


func _travel_time_for(kind: String) -> float:
	match kind:
		"impact":
			return 0.16
		"explosion":
			return 0.12
		"bolt", "arrow":
			return 0.28
		"rocket_arrow", "singijeon":
			return 0.34
		"pellets":
			return 0.22
		"cannonball", "stone":
			return 0.42
		_:
			return 0.32


func _arc_height_for(kind: String) -> float:
	match kind:
		"stone", "cannonball":
			return 70.0
		"rocket_arrow", "singijeon":
			return 36.0
		"impact", "explosion":
			return 8.0
		_:
			return 18.0


func _build_proj_visual(node: Node2D, kind: String) -> void:
	if _tex_projectile:
		var spr := Sprite2D.new()
		spr.centered = true
		spr.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
		spr.texture = _tex_projectile
		var sc := PROJ_SCALE
		if kind in ["bolt", "arrow", "rocket_arrow", "singijeon"]:
			sc = 0.22
		elif kind in ["pellets"]:
			sc = 0.16
		elif kind in ["impact", "explosion"]:
			sc = 0.32
		spr.scale = Vector2(sc, sc)
		spr.name = "Spr"
		node.add_child(spr)
	else:
		var stub := Polygon2D.new()
		stub.color = Color(0.2, 0.2, 0.22, 1.0) if kind in ["cannonball", "stone"] else Color(0.85, 0.75, 0.45, 1.0)
		stub.polygon = PackedVector2Array([
			Vector2(-5, -5), Vector2(5, -5), Vector2(5, 5), Vector2(-5, 5)
		])
		stub.name = "Spr"
		node.add_child(stub)
	## Trail streak for flying ammo.
	if kind not in ["impact", "explosion"]:
		var trail := Line2D.new()
		trail.width = 3.0
		trail.default_color = Color(1.0, 0.75, 0.3, 0.55)
		trail.points = PackedVector2Array([Vector2(-10, 0), Vector2(0, 0)])
		trail.z_index = -1
		trail.name = "Trail"
		node.add_child(trail)


func _tick_shots(delta: float) -> void:
	if _shots.is_empty():
		return
	var remain: Array = []
	for shot in _shots:
		var node: Node2D = shot.get("node")
		if node == null or not is_instance_valid(node):
			continue
		var kind := str(shot.get("kind", ""))
		shot["t"] = float(shot.get("t", 0.0)) + delta
		var t: float = float(shot["t"])
		var dur: float = maxf(0.05, float(shot.get("dur", 0.3)))
		if kind == "muzzle":
			var life := dur
			var a := clampf(1.0 - t / life, 0.0, 1.0)
			node.modulate.a = a
			node.scale = Vector2.ONE * (1.0 + (1.0 - a) * 0.8)
			if t >= life:
				node.queue_free()
			else:
				remain.append(shot)
			continue
		## Delayed start for salvo stagger.
		if t < 0.0:
			node.visible = false
			remain.append(shot)
			continue
		node.visible = true
		var u := clampf(t / dur, 0.0, 1.0)
		var start: Vector2 = shot.get("start", node.global_position)
		var end: Vector2 = shot.get("end", start)
		var ease_u := 1.0 - pow(1.0 - u, 2.0)
		var pos := start.lerp(end, ease_u)
		var arc: float = float(shot.get("arc", 0.0))
		pos.y -= sin(PI * ease_u) * arc
		node.global_position = pos
		var dir := end - start
		if dir.length_squared() > 0.01:
			node.rotation = dir.angle()
		var spr = node.get_node_or_null("Spr")
		if spr and bool(shot.get("spin", false)):
			spr.rotation += delta * 10.0
		if u >= 1.0:
			_impact_shot(shot)
			node.queue_free()
		else:
			remain.append(shot)
	_shots = remain


func _impact_shot(shot: Dictionary) -> void:
	if field == null:
		return
	var gate_dmg := float(shot.get("gate_dmg", 0.0))
	if gate_dmg > 0.0:
		field.apply_engine_gate_damage(gate_id, gate_dmg)
	var foe = shot.get("foe", null)
	var foe_dmg := float(shot.get("foe_dmg", 0.0))
	if foe != null and foe_dmg > 0.0:
		field._hit_foe_with_engine(foe, foe_dmg)
	var aoe_dmg := float(shot.get("aoe_dmg", 0.0))
	if aoe_dmg > 0.0:
		for f in shot.get("foes", []):
			field._hit_foe_with_engine(f, aoe_dmg)
	var single := float(shot.get("single_foe_dmg", 0.0))
	if single > 0.0:
		var foes: Array = shot.get("foes", [])
		if not foes.is_empty():
			field._hit_foe_with_engine(foes[0], single)
	_spawn_impact_burst(shot.get("end", global_position))


func _spawn_impact_burst(at: Vector2) -> void:
	var parent_node: Node = get_parent() if get_parent() else self
	var burst := Node2D.new()
	burst.z_index = 22
	parent_node.add_child(burst)
	burst.global_position = at
	if _tex_projectile and projectile_kind in ["impact", "explosion"]:
		var spr := Sprite2D.new()
		spr.centered = true
		spr.texture = _tex_projectile
		spr.scale = Vector2(0.28, 0.28)
		burst.add_child(spr)
	else:
		var poly := Polygon2D.new()
		poly.color = Color(1.0, 0.7, 0.25, 0.9)
		poly.polygon = PackedVector2Array([
			Vector2(0, -14), Vector2(10, -4), Vector2(14, 8), Vector2(0, 4),
			Vector2(-14, 8), Vector2(-10, -4)
		])
		burst.add_child(poly)
	burst.set_meta("life", 0.22)
	_shots.append({"node": burst, "kind": "muzzle", "t": 0.0, "dur": 0.22})
