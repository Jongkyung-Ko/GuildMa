class_name SiegeZones
extends RefCounted

## Per-gate lanes on the 4288×3104 plate.
## 서문: attackers left (outside), defenders right (inside).
## 동문: attackers right (outside), defenders left (inside) — castle is west of the gate.
## 중문: attackers below (outside), defenders above (inside).
## Staging chambers sit farther apart; a wider mouth is the only crossing.

## Previous exclusive edge gap was ~40px; chambers are kept ~3× farther apart.
const I18n = preload("res://scripts/core/i18n.gd")
const STAGE_GAP := 120.0
## How far the corridor runs between the two camps (attack ↔ defend axis).
const MOUTH_DEPTH := 400.0
## How wide the walkable mouth is (perpendicular to travel). Was 96; now 2×.
const MOUTH_SPAN := 192.0
## Distance from gate_center to the attacker-side door face (closed-gate melee).
## Matches the 148px E/W door plank (half ≈ 74) so tanks swing on the painted door.
const DOOR_FACE := 72.0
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
const TOWER_RADIUS := 400.0
## Bounding box of the circular keep. The walkable keep itself is the circle.
const TOWER_RECT := Rect2(1754, 1046, 800, 800)
## Statue plinth. Garrison slots stand on one ring around it.
const TOWER_STATUE_RADIUS := 90.0
const TOWER_SLOT_RADIUS := 250.0
const TOWER_INNER_RADIUS := 155.0
## Inner roads join each gate chamber to the keep.
## These bounding boxes reach the curved keep edge; the circle itself is excluded,
## so roads and keep meet without overlapping.
const TOWER_CORRIDOR := {
	"서문": Rect2(1637, 1296, 147, 192),
	"동문": Rect2(2524, 1296, 89, 192),
	"중문": Rect2(2058, 1834, 192, 26),
}
## 중문 defenders used to stand on the plaza. Their chamber now starts below the keep.
const CENTER_INSIDE_TOP := 1860.0

static func gate_center(gate: String) -> Vector2:
	return GATE_CENTER.get(gate, Vector2(2144, 1552))


static func gates() -> PackedStringArray:
	return PackedStringArray(["서문", "중문", "동문"])


static func display_name(gate: String) -> String:
	return I18n.t(name_key(gate))


## For texts that stay on screen: the control translates the key in any language.
static func name_key(gate: String) -> String:
	return "SIEGE_SOUTH_GATE" if gate == "중문" else gate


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
			## Leave the central plaza clear for the tower garrison.
			## Widen the shorter chamber so its defenders and their names have room.
			var inside := Rect2(center.x - 700.0, CENTER_INSIDE_TOP, 1400.0, inside_end - CENTER_INSIDE_TOP)
			## Wide enough for two long rows of units and two of engines side by side.
			var outside := Rect2(center.x - 560.0, inside_end + STAGE_GAP, 1120, 650)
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
	return point.distance_squared_to(TOWER_CENTER) <= TOWER_RADIUS * TOWER_RADIUS


static func corridor_gate(rect: Rect2) -> String:
	for gate in TOWER_CORRIDOR:
		if TOWER_CORRIDOR[gate] == rect:
			return str(gate)
	return ""


static func in_road(gate: String, point: Vector2) -> bool:
	var road := tower_corridor(gate)
	return road.size.x > 1.0 and road.has_point(point) and not in_tower(point)


static func in_corridor(point: Vector2) -> bool:
	for gate in TOWER_CORRIDOR:
		if (TOWER_CORRIDOR[gate] as Rect2).has_point(point) and in_road(str(gate), point):
			return true
	return false


static func in_interior_link(point: Vector2) -> bool:
	return in_tower(point) or in_corridor(point)


static func tower_slot(index: int) -> Vector2:
	## Ten garrison members stand on a single ring around the statue.
	## Support members use the outer and inner rings.
	var rank := int(index / 10)
	var local := posmod(index, 10)
	var rings := [TOWER_SLOT_RADIUS, 345.0, TOWER_INNER_RADIUS, 385.0, 300.0]
	var ring: float = rings[mini(rank, rings.size() - 1)]
	var ang := deg_to_rad(-72.0) + TAU * float(local) / 10.0
	if rank % 2 == 1:
		ang += TAU / 20.0
	var spot := TOWER_CENTER + Vector2(cos(ang), sin(ang)) * ring
	return clamp_point(spot, [TOWER_RECT])


static func tower_approach(gate: String, point: Vector2) -> Vector2:
	## Step onto this gate's inner road before crossing the plaza.
	if in_tower(point) or in_road(gate, point):
		return TOWER_CENTER
	var corridor := tower_corridor(gate)
	if corridor.size.x > 1.0:
		return closest_on_rect(corridor, corridor.get_center())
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
		# Closed door: neither side may pass the painted door (mouth center).
		# Attackers may stand on the outer door face and swing there.
		# Defenders stay inside (ranged/magic fire over the wall).
		if side == "def":
			rects = [z.inside]
		else:
			rects = [z.outside, strike_mouth(gate)]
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


static func area_has(rect: Rect2, point: Vector2) -> bool:
	if rect == TOWER_RECT:
		var d := point.distance_squared_to(TOWER_CENTER)
		return d <= TOWER_RADIUS * TOWER_RADIUS and d >= TOWER_STATUE_RADIUS * TOWER_STATUE_RADIUS and statue_clear_distance(point) >= 1.0
	if not rect.has_point(point):
		return false
	var road := corridor_gate(rect)
	if road != "":
		return not in_tower(point)
	return true


static func contains(rects: Array, point: Vector2) -> bool:
	for r in rects:
		if area_has(r as Rect2, point):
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


## Feet exclusion that also keeps character sprites off the tall statue artwork.
const STATUE_CLEAR_CENTER := Vector2(2154, 1418)
const STATUE_CLEAR_RADII := Vector2(165, 192)
## The painted statue extends above the plinth; keep northern fighters behind its head.
const STATUE_HEAD_CENTER := Vector2(2142, 1226)
const STATUE_HEAD_RADII := Vector2(64, 75)


static func statue_clear_distance(point: Vector2) -> float:
	var base := ((point - STATUE_CLEAR_CENTER) / STATUE_CLEAR_RADII).length()
	var head := ((point - STATUE_HEAD_CENTER) / STATUE_HEAD_RADII).length()
	return minf(base, head)


static func _outside_statue(point: Vector2) -> Vector2:
	if statue_clear_distance(point) >= 1.0:
		return point
	var candidates: Array[Vector2] = []
	for shape in [[STATUE_CLEAR_CENTER, STATUE_CLEAR_RADII], [STATUE_HEAD_CENTER, STATUE_HEAD_RADII]]:
		var c: Vector2 = shape[0]
		var radii: Vector2 = shape[1]
		var visual := (point - c) / radii
		if visual.length() < 0.001:
			visual = Vector2.DOWN
		candidates.append(c + visual.normalized() * 1.01 * radii)
		for i in 48:
			var a := TAU * float(i) / 48.0
			candidates.append(c + Vector2(cos(a), sin(a)) * 1.01 * radii)
	var best := point
	var best_d := INF
	for candidate in candidates:
		if statue_clear_distance(candidate) < 1.0:
			continue
		var d := candidate.distance_squared_to(point)
		if d < best_d:
			best_d = d
			best = candidate
	return best


## Keep the upper part of a northern fighter inside the circular boundary.
static func closest_on_rect(r: Rect2, point: Vector2) -> Vector2:
	if r == TOWER_RECT:
		var offset := point - TOWER_CENTER
		var d := offset.length()
		if d < 0.001:
			offset = Vector2.DOWN
			d = 1.0
		var limited := clampf(offset.length(), TOWER_STATUE_RADIUS + 2.0, TOWER_RADIUS - 8.0)
		var result := TOWER_CENTER + offset / d * limited
		return _outside_statue(result)
	var road := corridor_gate(r)
	if road != "":
		var inset_y := minf(8.0, r.size.y * 0.25)
		var q := Vector2(
			clampf(point.x, r.position.x + 8.0, r.end.x - 8.0),
			clampf(point.y, r.position.y + inset_y, r.end.y - inset_y)
		)
		var clear := TOWER_RADIUS + 2.0
		if q.distance_to(TOWER_CENTER) < clear:
			match road:
				"서문":
					var dy := q.y - TOWER_CENTER.y
					q.x = TOWER_CENTER.x - sqrt(maxf(0.0, clear * clear - dy * dy))
				"동문":
					var dy := q.y - TOWER_CENTER.y
					q.x = TOWER_CENTER.x + sqrt(maxf(0.0, clear * clear - dy * dy))
				"중문":
					var dx := q.x - TOWER_CENTER.x
					q.y = TOWER_CENTER.y + sqrt(maxf(0.0, clear * clear - dx * dx))
		return q
	return Vector2(
		clampf(point.x, r.position.x + 8.0, r.end.x - 8.0),
		clampf(point.y, r.position.y + 8.0, r.end.y - 8.0)
	)


static func chamber(gate: String, point: Vector2) -> String:
	if is_tower(gate):
		return "keep" if in_tower(point) else ""
	if in_tower(point):
		return "keep"
	if in_road(gate, point):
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
		return TOWER_CENTER + Vector2(0, -200)
	if horizontal(gate):
		return _side_defender_grid(gate)[_side_lord_index(gate)]
	## The defending lord takes the left end of the upper row at the center gate.
	var inside: Rect2 = of(gate).inside
	return Vector2(inside.position.x + inside.size.x * 0.5 / 8.0, inside.position.y + 108.0)


static func door_point(gate: String) -> Vector2:
	if is_tower(gate):
		return TOWER_CENTER
	var mouth: Rect2 = of(gate).mouth
	if horizontal(gate):
		if outside_is_low(gate):
			return Vector2(mouth.position.x + 16.0, mouth.get_center().y)
		return Vector2(mouth.end.x - 16.0, mouth.get_center().y)
	return Vector2(mouth.get_center().x, mouth.end.y - 16.0)


## Room an engine needs so no character's body, and no other engine, covers it.
## Characters are placed by their feet and engines by their middle, hence the taller
## share below. The share above also keeps the engine's name and HP bar clear.
const ENGINE_CLEAR := Rect2(-124, -82, 248, 238)


static func engine_block(at: Vector2) -> Rect2:
	return Rect2(ENGINE_CLEAR.position + at, ENGINE_CLEAR.size)


static func engine_front(gate: String) -> Vector2:
	## Road spot between the attacking lord and the door. Defending archers and mages
	## measure their reach to it, wherever the engine itself is parked.
	return door_point(gate).lerp(lord_appear(gate), 0.45) + Vector2(0, 18)


static func engine_berths(gate: String) -> Array[Vector2]:
	## Parking places in the attackers' camp, best first. They stay off the road, the unit
	## rows and the lord's places, and there is one for each of the ten engine kinds.
	var spots: Array[Vector2] = []
	var outside: Rect2 = of(gate).outside if not is_tower(gate) else Rect2()
	if is_tower(gate):
		return [engine_front(gate)]
	if horizontal(gate):
		var row_a := slot(outside, 0).x
		var row_b := slot(outside, 5).x
		var road_y := gate_center(gate).y
		var between := (row_a + row_b) * 0.5
		var behind := row_a - 142.0 if outside_is_low(gate) else row_b + 146.0
		for x in [between, behind]:
			for dy in [-195.0, 142.0, -320.0, 267.0, -445.0, 392.0]:
				spots.append(Vector2(x, road_y + dy))
		return spots
	## 중문 engines form two rows behind the units, filled outward from the road.
	## The painted map ends near y 2960, so the second row stays above that.
	for dy in [350.0, 475.0]:
		for dx in [-175.0, 175.0, -300.0, 300.0, -425.0, 425.0]:
			spots.append(Vector2(outside.get_center().x + dx, outside.position.y + dy))
	return spots


static func door_front(gate: String) -> Vector2:
	## Attacker-side face of the painted door. Melee stands here while the gate holds.
	var c := gate_center(gate)
	if is_tower(gate):
		return c
	match gate:
		"서문":
			return c + Vector2(-DOOR_FACE, 0.0)
		"동문":
			return c + Vector2(DOOR_FACE, 0.0)
		_:
			return c + Vector2(0.0, DOOR_FACE)


static func strike_mouth(gate: String) -> Rect2:
	## Outer mouth up to the door face. Does not include mouth center (the door itself).
	var mouth: Rect2 = of(gate).mouth
	var c := gate_center(gate)
	var face := DOOR_FACE - 8.0
	if horizontal(gate):
		if outside_is_low(gate):
			var w := (c.x - face) - mouth.position.x
			return Rect2(mouth.position, Vector2(maxf(w, 8.0), mouth.size.y))
		var x0 := c.x + face
		return Rect2(x0, mouth.position.y, maxf(mouth.end.x - x0, 8.0), mouth.size.y)
	var y0 := c.y + face
	return Rect2(mouth.position.x, y0, mouth.size.x, maxf(mouth.end.y - y0, 8.0))


static func attacker_slot(gate: String, index: int) -> Vector2:
	var outside: Rect2 = of(gate).outside
	if gate != "중문":
		return slot(outside, index)
	## Two rows of five across the road, both facing the gate.
	var col := posmod(index, 5) - 2
	var row := int(index / 5.0) % 2
	return Vector2(outside.get_center().x + 180.0 * float(col), outside.position.y + 120.0 + 125.0 * float(row))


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


## Thirteen defenders and the defending lord each have a distinct place.
static func _side_defender_grid(gate: String) -> Array:
	var rect: Rect2 = of(gate).inside
	var result: Array = []
	var counts := [4, 3, 4, 3]
	for row in counts.size():
		var count: int = counts[row]
		for col in count:
			result.append(Vector2(
				rect.position.x + rect.size.x * (float(col) + 0.5) / float(count),
				rect.position.y + 112.0 + float(row) * 160.0
			))
	return result


static func _side_lord_index(gate: String) -> int:
	## Second row, on the side facing the gate.
	return 4 if gate == "서문" else 6


static func defender_slot(gate: String, index: int) -> Vector2:
	var rect: Rect2 = of(gate).inside
	if gate != "중문":
		var grid := _side_defender_grid(gate)
		grid.remove_at(_side_lord_index(gate))
		return grid[posmod(index, grid.size())]
	## The shortened center chamber spreads its defenders across two horizontal rows.
	## The upper row reserves its left end for the defending lord.
	var i := posmod(index, 13)
	var row := 0 if i < 7 else 1
	var col := i if row == 0 else i - 7
	if row == 0:
		return Vector2(
			rect.position.x + rect.size.x * (float(col) + 1.5) / 8.0,
			rect.position.y + 108.0
		)
	return Vector2(
		rect.position.x + rect.size.x * (float(col) + 0.5) / 6.0,
		rect.position.y + 204.0
	)


## Gate mouths overlap the camps for movement. Draw only the passage between camps.
static func displayed_mouth(gate: String) -> Rect2:
	var z := of(gate)
	var mouth: Rect2 = z.mouth
	var inside: Rect2 = z.inside
	var outside: Rect2 = z.outside
	match gate:
		"서문":
			return Rect2(outside.end.x, mouth.position.y, inside.position.x - outside.end.x, mouth.size.y)
		"동문":
			return Rect2(inside.end.x, mouth.position.y, outside.position.x - inside.end.x, mouth.size.y)
		_:
			return Rect2(mouth.position.x, inside.end.y, mouth.size.x, outside.position.y - inside.end.y)


## Displayed area containing a fighter. Mouth extensions inside camps belong to the camp.
static func display_area(gate: String, point: Vector2) -> Array:
	if in_tower(point):
		return ["tower", TOWER_RECT]
	for g in gates():
		if in_road(str(g), point):
			return ["road_" + str(g), tower_corridor(str(g))]
	var order: Array = []
	if gate in gates():
		order.append(gate)
	for g in gates():
		if not order.has(str(g)):
			order.append(str(g))
	for g in order:
		var z := of(str(g))
		for key in ["inside", "outside"]:
			if (z[key] as Rect2).has_point(point):
				return ["rect", z[key]]
		var mouth := displayed_mouth(str(g))
		if mouth.has_point(point):
			return ["rect", mouth]
	return []


static func rect_in_display_area(area: Array, rect: Rect2) -> bool:
	if area.is_empty():
		return true
	var kind := str(area[0])
	var bounds: Rect2 = area[1]
	var corners := [
		rect.position,
		Vector2(rect.end.x, rect.position.y),
		rect.end,
		Vector2(rect.position.x, rect.end.y),
	]
	if kind == "tower":
		for c in corners:
			if (c as Vector2).distance_to(TOWER_CENTER) > TOWER_RADIUS - 10.0:
				return false
		return true
	if not bounds.grow(-9.0).encloses(rect):
		return false
	if kind.begins_with("road_"):
		var nearest := Vector2(
			clampf(TOWER_CENTER.x, rect.position.x, rect.end.x),
			clampf(TOWER_CENTER.y, rect.position.y, rect.end.y)
		)
		if nearest.distance_to(TOWER_CENTER) < TOWER_RADIUS + 10.0:
			return false
	return true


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
