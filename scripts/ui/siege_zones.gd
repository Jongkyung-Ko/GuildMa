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
## Painted gate passages on the current 4288×3104 plates (human / elf / orc share the layout).
## 서문/동문 sit on the east-west road through the lower gate pair, not the upper wall walk.
const GATE_CENTER := {
	"서문": Vector2(890, 1392),
	"중문": Vector2(2145, 2160),
	"동문": Vector2(3400, 1392),
}
## Central plaza / keep on the shared 4288×3104 plates.
const TOWER := "탑"
const TOWER_CENTER := Vector2(2154, 1446)
## Walkable keep. South edge stays above the shortened 중문 chamber.
const TOWER_RECT := Rect2(1840, 1140, 628, 600)
## Statue plinth. Garrison slots stand on the ring around it.
const TOWER_STATUE_RADIUS := 92.0
const TOWER_SLOT_RADIUS := 258.0
const TOWER_INNER_RADIUS := 168.0
## Inner roads that join each gate chamber to the keep. Each rect overlaps both ends.
const TOWER_CORRIDOR := {
	"서문": Rect2(1600, 1300, 280, 184),
	"동문": Rect2(2440, 1300, 200, 184),
	"중문": Rect2(1960, 1710, 388, 90),
}
## 중문 defenders used to stand on the plaza. Their chamber now starts below the keep.
const CENTER_INSIDE_TOP := 1768.0


static func gate_center(gate: String) -> Vector2:
	return GATE_CENTER.get(gate, Vector2(2144, 1552))


static func gates() -> PackedStringArray:
	return PackedStringArray(["서문", "중문", "동문"])


static func is_tower(gate: String) -> bool:
	return gate == TOWER


static func horizontal(gate: String) -> bool:
	return gate != "중문" and gate != TOWER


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
	var center := gate_center(gate)
	match gate:
		"서문":
			# Mouth centered on the west passage. Outside west, inside east.
			# Depth = travel length (x); span = walkable width (y).
			var mouth := Rect2(center.x - MOUTH_DEPTH * 0.5, center.y - MOUTH_SPAN * 0.5, MOUTH_DEPTH, MOUTH_SPAN)
			var outside_end := mouth.position.x + 120.0
			# Chambers stay centered on the road axis through the gate.
			var outside := Rect2(16, center.y - 420.0, outside_end - 16.0, 840)
			var inside := Rect2(outside_end + STAGE_GAP, center.y - 311.0, 707, 622)
			return {"outside": outside, "mouth": mouth, "inside": inside}
		"동문":
			# Mouth centered on the east passage. Outside east, inside west.
			var mouth := Rect2(center.x - MOUTH_DEPTH * 0.5, center.y - MOUTH_SPAN * 0.5, MOUTH_DEPTH, MOUTH_SPAN)
			var inside_end := mouth.position.x + 120.0
			var inside := Rect2(inside_end - 707.0, center.y - 311.0, 707, 622)
			var outside := Rect2(inside_end + STAGE_GAP, center.y - 311.0, 735, 622)
			return {"outside": outside, "mouth": mouth, "inside": inside}
		_:
			# Center gate: defenders north, attackers south.
			# Depth = travel length (y); span = walkable width (x).
			var mouth := Rect2(center.x - MOUTH_SPAN * 0.5, center.y - MOUTH_DEPTH * 0.5, MOUTH_SPAN, MOUTH_DEPTH)
			var inside_end := mouth.position.y + 120.0
			var chamber_x := center.x - 339.5
			## Leave the central plaza clear for the tower garrison.
			var inside := Rect2(chamber_x, CENTER_INSIDE_TOP, 679, inside_end - CENTER_INSIDE_TOP)
			var outside := Rect2(chamber_x, inside_end + STAGE_GAP, 679, 650)
			return {"inside": inside, "mouth": mouth, "outside": outside}


static func tower_zone() -> Dictionary:
	return {
		"keep": TOWER_RECT,
		"center": TOWER_CENTER,
		"corridors": TOWER_CORRIDOR,
	}


static func tower_corridor(gate: String) -> Rect2:
	return TOWER_CORRIDOR.get(gate, Rect2())


static func in_tower(point: Vector2) -> bool:
	return TOWER_RECT.has_point(point)


static func in_corridor(point: Vector2) -> bool:
	for gate in TOWER_CORRIDOR.keys():
		if (TOWER_CORRIDOR[gate] as Rect2).has_point(point):
			return true
	return false


static func in_interior_link(point: Vector2) -> bool:
	return in_tower(point) or in_corridor(point)


static func tower_slot(index: int) -> Vector2:
	## Two rings of five around the statue. The north road stays open for the keep HP plate.
	## Support ranks (index >= 10) step farther out on the outer ring.
	var start := deg_to_rad(-18.0)
	var span := deg_to_rad(216.0)
	var rank := int(index / 10)
	var local := posmod(index, 10)
	var on_outer := (local % 2) == 0
	var k := int(local / 2)
	var ang := start + span * float(k) / 4.0
	if not on_outer:
		ang += span / 8.0
	var ring := TOWER_INNER_RADIUS
	if on_outer:
		ring = TOWER_SLOT_RADIUS + float(rank) * 28.0
	elif rank > 0:
		ring = TOWER_INNER_RADIUS + float(rank) * 28.0
	var spot := TOWER_CENTER + Vector2(cos(ang), sin(ang)) * ring
	return clamp_point(spot, [TOWER_RECT])


static func tower_approach(gate: String, point: Vector2) -> Vector2:
	## Step onto this gate's inner road before crossing the plaza.
	if in_tower(point):
		return TOWER_CENTER
	var corridor := tower_corridor(gate)
	if corridor.size.x > 1.0 and corridor.has_point(point):
		return TOWER_CENTER
	if corridor.size.x > 1.0:
		return corridor.get_center()
	return TOWER_CENTER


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


static func allowed(gate: String, side: String, engaged: bool, breached: bool = false, can_tower: bool = false) -> Array:
	if is_tower(gate):
		return [TOWER_RECT]
	var z := of(gate)
	var rects: Array = []
	if not engaged:
		if side == "def":
			rects = [z.inside]
		else:
			rects = [z.outside]
	elif not breached:
		# Closed door: neither side may pass through the mouth.
		# Attackers stay outside (can still reach the outer door edge).
		# Defenders stay inside (ranged/magic fire over the wall).
		if side == "def":
			rects = [z.inside]
		else:
			rects = [z.outside]
	elif side == "def":
		rects = [z.inside, z.mouth]
	else:
		rects = [z.outside, z.mouth, z.inside]
	if can_tower:
		var corridor := tower_corridor(gate)
		if corridor.size.x > 1.0:
			rects.append(corridor)
		rects.append(TOWER_RECT)
	return rects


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
	if is_tower(gate):
		return "keep" if in_tower(point) else ""
	if in_tower(point):
		return "keep"
	if tower_corridor(gate).has_point(point):
		return "road"
	var z := of(gate)
	if (z.mouth as Rect2).has_point(point):
		return "mouth"
	if (z.outside as Rect2).has_point(point):
		return "out"
	if (z.inside as Rect2).has_point(point):
		return "in"
	return ""


static func needs_mouth(gate: String, a: Vector2, b: Vector2) -> bool:
	if is_tower(gate):
		return false
	var ca := chamber(gate, a)
	var cb := chamber(gate, b)
	if ca == "keep" or cb == "keep" or ca == "road" or cb == "road":
		return false
	if ca == "" or cb == "":
		return true
	if ca == "mouth" or cb == "mouth":
		return false
	return ca != cb


static func mouth_center(gate: String) -> Vector2:
	if is_tower(gate):
		return TOWER_CENTER
	return (of(gate).mouth as Rect2).get_center()


static func lord_appear(gate: String) -> Vector2:
	## Attacker side of the mouth, so the lord pops in beside that gate.
	if is_tower(gate):
		return TOWER_CENTER + Vector2(0, 150)
	var mouth: Rect2 = of(gate).mouth
	if horizontal(gate):
		if outside_is_low(gate):
			return Vector2(mouth.position.x - 36.0, mouth.get_center().y)
		return Vector2(mouth.end.x + 36.0, mouth.get_center().y)
	return Vector2(mouth.get_center().x, mouth.end.y + 36.0)


static func def_lord_appear(gate: String) -> Vector2:
	## Defender side of the mouth — fortress lord stands just inside the gate.
	if is_tower(gate):
		return TOWER_CENTER + Vector2(0, -150)
	var mouth: Rect2 = of(gate).mouth
	if horizontal(gate):
		if outside_is_low(gate):
			return Vector2(mouth.end.x + 36.0, mouth.get_center().y)
		return Vector2(mouth.position.x - 36.0, mouth.get_center().y)
	return Vector2(mouth.get_center().x, mouth.position.y - 36.0)


static func door_point(gate: String) -> Vector2:
	if is_tower(gate):
		return TOWER_CENTER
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
