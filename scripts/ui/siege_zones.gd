class_name SiegeZones
extends RefCounted

## Per-gate lanes on the 4288×3104 plate.
## 서문/동문: attackers on the left (outside), defenders on the right (inside).
## 중문: attackers below (outside), defenders above (inside).
## The two lanes meet only through a narrow gate mouth.

static func gates() -> PackedStringArray:
	return PackedStringArray(["서문", "중문", "동문"])


static func horizontal(gate: String) -> bool:
	return gate != "중문"


static func of(gate: String) -> Dictionary:
	# Chambers are about twice the previous area. The mouth stays narrow and
	# still overlaps both lanes so a step cannot fall into the wall.
	match gate:
		"서문":
			return {
				"outside": Rect2(16, 820, 524, 840),
				"mouth": Rect2(520, 1192, 80, 96),
				"inside": Rect2(580, 929, 707, 622),
			}
		"동문":
			return {
				"outside": Rect2(2605, 929, 735, 622),
				"mouth": Rect2(3320, 1192, 80, 96),
				"inside": Rect2(3380, 929, 707, 622),
			}
		_:
			return {
				"inside": Rect2(1621, 1490, 679, 650),
				"mouth": Rect2(1912, 2120, 96, 80),
				"outside": Rect2(1621, 2180, 679, 650),
			}


static func outer_mouth(gate: String) -> Rect2:
	var mouth: Rect2 = of(gate).mouth
	if horizontal(gate):
		return Rect2(mouth.position, Vector2(mouth.size.x * 0.55, mouth.size.y))
	return Rect2(mouth.position + Vector2(0, mouth.size.y * 0.45), Vector2(mouth.size.x, mouth.size.y * 0.55))


static func inner_mouth(gate: String) -> Rect2:
	var mouth: Rect2 = of(gate).mouth
	if horizontal(gate):
		return Rect2(mouth.position + Vector2(mouth.size.x * 0.45, 0), Vector2(mouth.size.x * 0.55, mouth.size.y))
	return Rect2(mouth.position, Vector2(mouth.size.x, mouth.size.y * 0.55))


static func allowed(gate: String, side: String, engaged: bool) -> Array:
	var z := of(gate)
	if not engaged:
		if side == "def":
			return [z.inside]
		if side == "lord":
			return [z.mouth, z.outside]
		return [z.outside]
	if side == "def":
		return [z.inside, z.mouth]
	return [z.outside, z.mouth, z.inside]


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


static func lord_appear(gate: String) -> Vector2:
	## Attacker side of the mouth, so the lord pops in beside that gate.
	var mouth: Rect2 = of(gate).mouth
	if horizontal(gate):
		return Vector2(mouth.position.x - 36.0, mouth.get_center().y)
	return Vector2(mouth.get_center().x, mouth.end.y + 36.0)


static func door_point(gate: String) -> Vector2:
	var mouth: Rect2 = of(gate).mouth
	if horizontal(gate):
		return Vector2(mouth.position.x + 16.0, mouth.get_center().y)
	return Vector2(mouth.get_center().x, mouth.end.y - 16.0)


static func slot(rect: Rect2, index: int) -> Vector2:
	var col := index % 5
	var row := int(index / 5.0)
	var origin := rect.position + Vector2(48, 40)
	var span := rect.size - Vector2(80, 64)
	var x := origin.x + span.x * (float(row) + 0.5) / 2.0
	var y := origin.y + span.y * (float(col) + 0.5) / 5.0
	return Vector2(x, y)
