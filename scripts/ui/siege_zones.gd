class_name SiegeZones
extends RefCounted

## Per-gate movement lanes on the 4288×3104 plate.
## Outside and inside meet only through the gate mouth. Lanes do not connect to each other.

static func gates() -> PackedStringArray:
	return PackedStringArray(["서문", "중문", "동문"])


static func of(gate: String) -> Dictionary:
	# Mouth is centered on the gate anchor and overlaps both lanes so a step
	# cannot fall into the wall gap.
	match gate:
		"서문":
			return {
				"outside": Rect2(80, 1000, 480, 480),
				"mouth": Rect2(480, 1170, 180, 140),
				"inside": Rect2(620, 1000, 460, 480),
			}
		"동문":
			return {
				"inside": Rect2(2860, 1000, 460, 480),
				"mouth": Rect2(3280, 1170, 180, 140),
				"outside": Rect2(3400, 1000, 480, 480),
			}
		_:
			# 중문 sits on the south wall: outside is below, inside is above.
			return {
				"inside": Rect2(1720, 1640, 480, 460),
				"mouth": Rect2(1880, 2060, 160, 180),
				"outside": Rect2(1720, 2180, 480, 480),
			}


static func outer_mouth(gate: String) -> Rect2:
	var mouth: Rect2 = of(gate).mouth
	if gate == "동문":
		return Rect2(mouth.position + Vector2(mouth.size.x * 0.5, 0), Vector2(mouth.size.x * 0.5, mouth.size.y))
	if gate == "중문":
		return Rect2(mouth.position + Vector2(0, mouth.size.y * 0.5), Vector2(mouth.size.x, mouth.size.y * 0.5))
	return Rect2(mouth.position, Vector2(mouth.size.x * 0.5, mouth.size.y))


static func inner_mouth(gate: String) -> Rect2:
	var mouth: Rect2 = of(gate).mouth
	if gate == "동문":
		return Rect2(mouth.position, Vector2(mouth.size.x * 0.5, mouth.size.y))
	if gate == "중문":
		return Rect2(mouth.position, Vector2(mouth.size.x, mouth.size.y * 0.5))
	return Rect2(mouth.position + Vector2(mouth.size.x * 0.5, 0), Vector2(mouth.size.x * 0.5, mouth.size.y))


static func allowed(gate: String, side: String, breached: bool) -> Array:
	var z := of(gate)
	if side == "def":
		return [z.inside, inner_mouth(gate)]
	if side == "lord" or breached:
		return [z.outside, z.mouth, z.inside]
	return [z.outside, outer_mouth(gate)]


static func contains(rects: Array, point: Vector2) -> bool:
	for r in rects:
		if (r as Rect2).has_point(point):
			return true
	return false


static func clamp_point(point: Vector2, rects: Array) -> Vector2:
	if contains(rects, point):
		return point
	var best := point
	var best_d := INF
	for r in rects:
		var q := closest_on_rect(r as Rect2, point)
		var d := point.distance_squared_to(q)
		if d < best_d:
			best_d = d
			best = q
	return best


static func closest_on_rect(r: Rect2, point: Vector2) -> Vector2:
	return Vector2(
		clampf(point.x, r.position.x + 8.0, r.end.x - 8.0),
		clampf(point.y, r.position.y + 8.0, r.end.y - 8.0)
	)


static func chamber(gate: String, point: Vector2) -> String:
	var z := of(gate)
	if (z.mouth as Rect2).has_point(point):
		return "mouth"
	if (z.outside as Rect2).has_point(point):
		return "out"
	if (z.inside as Rect2).has_point(point):
		return "in"
	return ""


static func needs_mouth(gate: String, a: Vector2, b: Vector2) -> bool:
	var ca := chamber(gate, a)
	var cb := chamber(gate, b)
	if ca == "" or cb == "":
		return true
	if ca == "mouth" or cb == "mouth":
		return false
	return ca != cb


static func mouth_center(gate: String) -> Vector2:
	return (of(gate).mouth as Rect2).get_center()


static func door_point(gate: String) -> Vector2:
	var mouth: Rect2 = of(gate).mouth
	if gate == "동문":
		return Vector2(mouth.end.x - 28.0, mouth.get_center().y)
	if gate == "중문":
		return Vector2(mouth.get_center().x, mouth.end.y - 28.0)
	return Vector2(mouth.position.x + 28.0, mouth.get_center().y)


static func slot(rect: Rect2, index: int) -> Vector2:
	var col := index % 5
	var row := int(index / 5.0)
	var origin := rect.position + Vector2(56, 48)
	var span := rect.size - Vector2(96, 80)
	var x := origin.x + span.x * (float(row) + 0.5) / 2.0
	var y := origin.y + span.y * (float(col) + 0.5) / 5.0
	return Vector2(x, y)
