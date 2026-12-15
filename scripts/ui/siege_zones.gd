class_name SiegeZones
extends RefCounted

## Per-gate lanes on the 4288×3104 plate.
## 서문: attackers left (outside), defenders right (inside).
## 동문: attackers right (outside), defenders left (inside) — castle is west of the gate.
## 중문: attackers below (outside), defenders above (inside).
## Staging chambers sit farther apart; a wider mouth is the only crossing.

## Previous exclusive edge gap was ~40px; chambers are kept ~3× farther apart.
const STAGE_GAP := 120.0
## How far the corridor runs between the two camps (attack ↔ defend axis).
const MOUTH_DEPTH := 400.0
## How wide the walkable mouth is (perpendicular to travel). Was 96; now 2×.
const MOUTH_SPAN := 192.0


static func gates() -> PackedStringArray:
	return PackedStringArray(["서문", "중문", "동문"])


static func horizontal(gate: String) -> bool:
	return gate != "중문"


static func outside_is_low(gate: String) -> bool:
	## True when the attacker staging zone sits on the smaller-axis side of the mouth.
	## 서문: outside left (low x). 동문: outside right (high x). 중문: outside below (high y).
	return gate == "서문"


static var _zone_cache: Dictionary = {}


static func of(gate: String) -> Dictionary:
	if _zone_cache.has(gate):
		return _zone_cache[gate]
	var built := _build_zone(gate)
	_zone_cache[gate] = built
	return built


static func _build_zone(gate: String) -> Dictionary:
	match gate:
		"서문":
			# Mouth centered on west anchor (560, 1240). Outside west, inside east.
			# Depth = travel length (x); span = walkable width (y).
			var mouth := Rect2(360, 1240.0 - MOUTH_SPAN * 0.5, MOUTH_DEPTH, MOUTH_SPAN)
			var outside := Rect2(16, 820, 480.0 - 16.0, 840) # ends at 480, into mouth
			var inside := Rect2(480.0 + STAGE_GAP, 929, 707, 622) # starts at 600
			return {"outside": outside, "mouth": mouth, "inside": inside}
		"동문":
			# Mouth centered on east anchor (3360, 1240). Outside east, inside west.
			var mouth := Rect2(3160, 1240.0 - MOUTH_SPAN * 0.5, MOUTH_DEPTH, MOUTH_SPAN)
			var inside := Rect2(3280.0 - 707.0, 929, 707, 622) # ends at 3280
			var outside := Rect2(3280.0 + STAGE_GAP, 929, 735, 622) # starts at 3400
			return {"outside": outside, "mouth": mouth, "inside": inside}
		_:
			# Center gate: defenders north, attackers south.
			# Depth = travel length (y); span = walkable width (x).
			var mouth := Rect2(1960.0 - MOUTH_SPAN * 0.5, 1960, MOUTH_SPAN, MOUTH_DEPTH)
			var inside := Rect2(1621, 2080.0 - 650.0, 679, 650) # ends at 2080
			var outside := Rect2(1621, 2080.0 + STAGE_GAP, 679, 650) # starts at 2200
			return {"inside": inside, "mouth": mouth, "outside": outside}


static func outer_mouth(gate: String) -> Rect2:
	var mouth: Rect2 = of(gate).mouth
	if horizontal(gate):
		if outside_is_low(gate):
			return Rect2(mouth.position, Vector2(mouth.size.x * 0.55, mouth.size.y))
		return Rect2(mouth.position + Vector2(mouth.size.x * 0.45, 0), Vector2(mouth.size.x * 0.55, mouth.size.y))
	return Rect2(mouth.position + Vector2(0, mouth.size.y * 0.45), Vector2(mouth.size.x, mouth.size.y * 0.55))


static func inner_mouth(gate: String) -> Rect2:
	var mouth: Rect2 = of(gate).mouth
	if horizontal(gate):
		if outside_is_low(gate):
			return Rect2(mouth.position + Vector2(mouth.size.x * 0.45, 0), Vector2(mouth.size.x * 0.55, mouth.size.y))
		return Rect2(mouth.position, Vector2(mouth.size.x * 0.55, mouth.size.y))
	return Rect2(mouth.position, Vector2(mouth.size.x, mouth.size.y * 0.55))


static func allowed(gate: String, side: String, engaged: bool, breached: bool = false) -> Array:
	var z := of(gate)
	if not engaged:
		if side == "def":
			return [z.inside]
		if side == "lord":
			return [z.outside]
		return [z.outside]
	# Closed door: neither side may pass through the mouth.
	# Attackers stay outside (can still reach the outer door edge).
	# Defenders stay inside (ranged/magic fire over the wall).
	if not breached:
		if side == "def":
			return [z.inside]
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
		if outside_is_low(gate):
			return Vector2(mouth.position.x - 36.0, mouth.get_center().y)
		return Vector2(mouth.end.x + 36.0, mouth.get_center().y)
	return Vector2(mouth.get_center().x, mouth.end.y + 36.0)


static func def_lord_appear(gate: String) -> Vector2:
	## Defender side of the mouth — fortress lord stands just inside the gate.
	var mouth: Rect2 = of(gate).mouth
	if horizontal(gate):
		if outside_is_low(gate):
			return Vector2(mouth.end.x + 36.0, mouth.get_center().y)
		return Vector2(mouth.position.x - 36.0, mouth.get_center().y)
	return Vector2(mouth.get_center().x, mouth.position.y - 36.0)


static func door_point(gate: String) -> Vector2:
	var mouth: Rect2 = of(gate).mouth
	if horizontal(gate):
		if outside_is_low(gate):
			return Vector2(mouth.position.x + 16.0, mouth.get_center().y)
		return Vector2(mouth.end.x - 16.0, mouth.get_center().y)
	return Vector2(mouth.get_center().x, mouth.end.y - 16.0)


static func slot(rect: Rect2, index: int) -> Vector2:
	## Two rows of five stay inside the camp. Extra defenders, such as gate archers,
	## reuse those rows so a later lane clamp does not yank them across the wall.
	var col := index % 5
	var row := int(index / 5.0) % 2
	var origin := rect.position + Vector2(48, 40)
	var span := rect.size - Vector2(80, 64)
	var x := origin.x + span.x * (float(row) + 0.5) / 2.0
	var y := origin.y + span.y * (float(col) + 0.5) / 5.0
	return Vector2(x, y)


static func staging_gap(gate: String) -> float:
	## Clear distance between exclusive outside and exclusive inside edges.
	var z := of(gate)
	var outside: Rect2 = z.outside
	var inside: Rect2 = z.inside
	if horizontal(gate):
		if outside_is_low(gate):
			return maxf(0.0, inside.position.x - outside.end.x)
		return maxf(0.0, outside.position.x - inside.end.x)
	return maxf(0.0, outside.position.y - inside.end.y)
