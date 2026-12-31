class_name HuntMapPainter
extends RefCounted

## Draws the rooms and paths of a hunting ground. The minimap, the map window and its legend share
## it, so a room looks the same everywhere. Icons are shapes: web fonts lack symbols such as a skull.

const CURRENT := "current"
const CLEARED := "cleared"
const OPEN := "open"
const BOSS := "boss"
const MOVE_COLOR := Color(0.42, 0.76, 1.0)
const LOOKS := { ## [fill, border, icon]
	CURRENT: [Color(0.40, 0.29, 0.07), Color(1.0, 0.88, 0.45), Color(1.0, 0.93, 0.62)],
	CLEARED: [Color(0.09, 0.19, 0.14), Color(0.36, 0.64, 0.44), Color(0.62, 0.92, 0.66)],
	OPEN: [Color(0.12, 0.13, 0.21), Color(0.50, 0.52, 0.64), Color(0.76, 0.77, 0.86)],
	BOSS: [Color(0.30, 0.06, 0.09), Color(0.94, 0.38, 0.36), Color(1.0, 0.78, 0.74)],
}

static var _boxes := {}


static func found_rooms(map: Dictionary) -> Dictionary:
	var found := {}
	var rooms: Dictionary = map.get("rooms", {})
	for id in rooms:
		if bool(rooms[id].get("discovered", false)):
			found[str(id)] = rooms[id]
	return found


static func state_of(room: Dictionary, current_id: String) -> String:
	if str(room.get("room_id", "")) == current_id:
		return CURRENT
	if bool(room.get("cleared", false)):
		return CLEARED
	return BOSS if bool(room.get("boss_flag", false)) else OPEN


## {cell, centers: room id -> point}: the found rooms, as large as they fit, centred in the area.
static func layout(found: Dictionary, area: Rect2, min_cell: float, max_cell: float) -> Dictionary:
	if found.is_empty():
		return {"cell": min_cell, "centers": {}}
	var box := Rect2i(_grid(found.values()[0]), Vector2i.ZERO)
	for room in found.values():
		box = box.expand(_grid(room))
	var cell := clampf(minf(area.size.x / (box.size.x + 1), area.size.y / (box.size.y + 1)), min_cell, max_cell)
	var from := area.get_center() - Vector2(box.size) * cell * 0.5
	var centers := {}
	for id in found:
		centers[id] = from + Vector2(_grid(found[id]) - box.position) * cell
	return {"cell": cell, "centers": centers}


static func _grid(room: Dictionary) -> Vector2i:
	var p: Array = room.get("position", [0, 0])
	return Vector2i(int(p[0]), int(p[1]))


static func draw_paths(ci: CanvasItem, found: Dictionary, centers: Dictionary, width: float) -> void:
	for pass_index in 2: ## All dark edges first, so crossings stay clean.
		for id in found:
			for other in found[id].get("connected_rooms", {}).values():
				if other == null or not found.has(str(other)) or str(other) < id:
					continue
				var a: Vector2 = centers[id]
				var b: Vector2 = centers[str(other)]
				if pass_index == 0:
					ci.draw_line(a, b, Color(0.02, 0.02, 0.05, 0.85), width + 3.0)
				elif bool(found[id].get("cleared", false)) and bool(found[str(other)].get("cleared", false)):
					ci.draw_line(a, b, Color(0.80, 0.67, 0.34), width)
				else: ## A path not walked yet.
					ci.draw_dashed_line(a, b, Color(0.62, 0.58, 0.50, 0.8), width, width * 2.2)


static func draw_room(ci: CanvasItem, center: Vector2, size: float, state: String, movable := false) -> void:
	var look: Array = LOOKS[state]
	var rect := Rect2(center - Vector2(size, size) * 0.5, Vector2(size, size))
	var line := maxf(1.0, size / 22.0)
	if movable:
		ci.draw_style_box(_box(Color(MOVE_COLOR, 0.22), MOVE_COLOR, line * 1.2, size * 0.30), rect.grow(size * 0.13))
	elif state == CURRENT:
		ci.draw_style_box(_box(Color(look[1], 0.20), Color(look[1], 0.0), 0.0, size * 0.34), rect.grow(size * 0.20))
	ci.draw_style_box(_box(look[0], look[1], line * (1.5 if state == CURRENT else 1.0), size * 0.20), rect)
	var c: Color = look[2]
	var u := size / 20.0
	match state:
		CURRENT: ## Map pin
			ci.draw_colored_polygon(PackedVector2Array([center + Vector2(-3.9, -0.6) * u, center + Vector2(3.9, -0.6) * u, center + Vector2(0, 6.2) * u]), c)
			ci.draw_circle(center + Vector2(0, -2.0) * u, 4.2 * u, c, true, -1.0, true)
			ci.draw_circle(center + Vector2(0, -2.0) * u, 1.6 * u, look[0], true, -1.0, true)
		CLEARED:
			ci.draw_polyline(PackedVector2Array([center + Vector2(-4.4, 0.2) * u, center + Vector2(-1.2, 3.4) * u, center + Vector2(4.6, -3.4) * u]), c, maxf(1.4, 2.0 * u), true)
		OPEN:
			ci.draw_arc(center + Vector2(0, -1.9) * u, 2.7 * u, -PI, PI * 0.42, 12, c, maxf(1.2, 1.6 * u), true)
			ci.draw_line(center + Vector2(0.2, 0.6) * u, center + Vector2(0.2, 2.3) * u, c, maxf(1.2, 1.6 * u), true)
			ci.draw_circle(center + Vector2(0.2, 4.6) * u, maxf(0.8, 1.05 * u), c, true, -1.0, true)
		BOSS: ## Skull
			ci.draw_circle(center + Vector2(0, -1.2) * u, 4.9 * u, c, true, -1.0, true)
			ci.draw_rect(Rect2(center + Vector2(-2.8, 1.6) * u, Vector2(5.6, 4.0) * u), c)
			for x in [-1.9, 1.9]:
				ci.draw_circle(center + Vector2(x, -0.8) * u, 1.35 * u, look[0], true, -1.0, true)
			if size >= 24.0:
				for x in [-0.9, 0.9]:
					ci.draw_line(center + Vector2(x, 3.4) * u, center + Vector2(x, 5.7) * u, look[0], u * 0.7)


## Four bright corners around the room picked in the map window.
static func draw_pick(ci: CanvasItem, center: Vector2, size: float) -> void:
	var r := size * 0.5
	var arm := size * 0.24
	for s in [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]:
		var corner: Vector2 = center + s * r
		ci.draw_polyline(PackedVector2Array([corner - Vector2(s.x * arm, 0), corner, corner - Vector2(0, s.y * arm)]), Color.WHITE, 2.0, true)


static func _box(fill: Color, border: Color, width: float, radius: float) -> StyleBoxFlat:
	var key := [fill, border, width, radius]
	if not _boxes.has(key):
		var s := StyleBoxFlat.new()
		s.bg_color = fill
		s.border_color = border
		s.set_border_width_all(roundi(width))
		s.set_corner_radius_all(roundi(radius))
		_boxes[key] = s
	return _boxes[key]
