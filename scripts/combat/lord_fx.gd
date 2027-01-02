extends Node2D

## Lightning of ruin: one large bolt on the chosen spot, a thin one on every foe it reaches.

const LIFE := 0.6
var _radius := 120.0
var _bolts: Array = [] ## [{points, width}]
var _age := 0.0


static func strike(parent: Node, spot: Vector2, radius: float, hits: Array, z: int) -> void:
	if parent == null:
		return
	var fx := new()
	fx._radius = radius
	fx.position = spot
	fx.z_as_relative = false
	fx.z_index = z
	fx._bolts.append({"points": _path(Vector2.ZERO, 430.0), "width": 9.0})
	for at in hits:
		fx._bolts.append({"points": _path(at - spot, 260.0), "width": 4.0})
	parent.add_child(fx)


static func _path(to: Vector2, height: float) -> PackedVector2Array:
	var out := PackedVector2Array()
	var steps := 9
	for i in steps + 1:
		var t := float(i) / float(steps)
		var sway := 0.0 if i == steps else randf_range(-26.0, 26.0)
		out.append(to + Vector2(sway, -height * (1.0 - t)))
	return out


func _process(delta: float) -> void:
	_age += delta / maxf(Engine.time_scale, 0.01)
	if _age >= LIFE:
		queue_free()
		return
	queue_redraw()


func _draw() -> void:
	var fade := clampf((LIFE - _age) / (LIFE * 0.55), 0.0, 1.0) ## Full strength first, then out.
	var flash := clampf(1.0 - _age / 0.14, 0.0, 1.0)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2(1.0, 0.45))
	draw_circle(Vector2.ZERO, _radius, Color(0.55, 0.7, 1.0, 0.16 * fade + 0.25 * flash))
	draw_arc(Vector2.ZERO, _radius, 0.0, TAU, 48, Color(0.75, 0.88, 1.0, 0.8 * fade), 4.0, true)
	draw_set_transform(Vector2.ZERO)
	for bolt in _bolts:
		draw_polyline(bolt.points, Color(0.3, 0.45, 1.0, 0.5 * fade), bolt.width * 3.2, true)
		draw_polyline(bolt.points, Color(0.72, 0.86, 1.0, 0.9 * fade), bolt.width, true)
		draw_polyline(bolt.points, Color(1, 1, 1, fade), bolt.width * 0.4, true)
