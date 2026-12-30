extends Control

## Lane lines for the gate fight zones, inner roads, and circular keep.
## Plate space, drawn under the actors. Each outline is inset so neighboring borders stay apart.
## A development aid: only debug mode shows it. The zones themselves live in siege_zones.gd.

const I18n = preload("res://scripts/core/i18n.gd")
const Zones := preload("res://scripts/ui/siege_zones.gd")
const BORDER_INSET := 6.0
const BORDER_WIDTH := 3.0
var zoom_controls_rect := Rect2()


func set_zoom_controls_rect(rect: Rect2) -> void:
	if rect != zoom_controls_rect:
		zoom_controls_rect = rect
		queue_redraw()


func _ready() -> void:
	name = "SiegeZoneLines"
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	position = Vector2.ZERO
	size = Vector2(4288, 3104)
	custom_minimum_size = size
	var gs := get_node_or_null("/root/GameState")
	if gs != null:
		gs.state_changed.connect(_sync_debug_visible)
	_sync_debug_visible()


## Also follows a switch made in the settings opened over a running siege.
func _sync_debug_visible() -> void:
	var gs := get_node_or_null("/root/GameState")
	visible = gs != null and bool(gs.is_debug_mode())


func _draw() -> void:
	var font := ThemeDB.fallback_font
	var font_size := 22
	for gate in Zones.gates():
		var z: Dictionary = Zones.of(gate)
		_stroke(_rect_poly(z.outside), Color(0.45, 0.82, 1.0, 0.95), tr("SIEGE_ATTACK_2") % I18n.a(Zones.display_name(gate)), font, font_size)
		_stroke(_rect_poly(z.inside), Color(1.0, 0.38, 0.42, 0.95), tr("SIEGE_DEFEND") % I18n.a(Zones.display_name(gate)), font, font_size)
		_stroke(_rect_poly(Zones.displayed_mouth(gate)), Color(1.0, 0.86, 0.35, 0.98), tr("SIEGE_GATE"), font, font_size)
		var names := {"서문": tr("SIEGE_WEST_ROAD"), "동문": tr("SIEGE_EAST_ROAD"), "중문": tr("SIEGE_SOUTH_ROAD")}
		_stroke(road_polygon(str(gate)), Color(0.72, 0.86, 1.0, 0.9), str(names[gate]), font, font_size)

	var keep := PackedVector2Array()
	for i in 128:
		var a := TAU * float(i) / 128.0
		keep.append(Zones.TOWER_CENTER + Vector2(cos(a), sin(a)) * Zones.TOWER_RADIUS)
	_stroke(keep, Color(0.55, 0.82, 1.0, 0.98), "", font, font_size)


static func _rect_poly(rect: Rect2) -> PackedVector2Array:
	return PackedVector2Array([
		rect.position,
		Vector2(rect.end.x, rect.position.y),
		rect.end,
		Vector2(rect.position.x, rect.end.y),
	])


## Road polygon whose inner edge follows the circular keep boundary.
static func road_polygon(gate: String) -> PackedVector2Array:
	var r := Zones.tower_corridor(gate)
	var c := Zones.TOWER_CENTER
	var radius := Zones.TOWER_RADIUS
	var poly := PackedVector2Array()
	var steps := 24
	match gate:
		"서문":
			poly.append(r.position)
			for i in steps + 1:
				var y := lerpf(r.position.y, r.end.y, float(i) / steps)
				poly.append(Vector2(c.x - sqrt(radius * radius - pow(y - c.y, 2)), y))
			poly.append(Vector2(r.position.x, r.end.y))
		"동문":
			poly.append(Vector2(r.end.x, r.position.y))
			poly.append(r.end)
			for i in steps + 1:
				var y := lerpf(r.end.y, r.position.y, float(i) / steps)
				poly.append(Vector2(c.x + sqrt(radius * radius - pow(y - c.y, 2)), y))
		"중문":
			for i in steps + 1:
				var x := lerpf(r.position.x, r.end.x, float(i) / steps)
				poly.append(Vector2(x, c.y + sqrt(radius * radius - pow(x - c.x, 2))))
			poly.append(r.end)
			poly.append(Vector2(r.position.x, r.end.y))
	return poly


func _stroke(poly: PackedVector2Array, color: Color, caption: String, font: Font, font_size: int) -> void:
	if poly.size() < 3:
		return
	var bounds := Rect2(poly[0], Vector2.ZERO)
	for p in poly:
		bounds = bounds.expand(p)
	var inset := BORDER_INSET
	var width := BORDER_WIDTH
	## The south road is only 14–26 px deep; use a thinner, smaller inset there.
	if bounds.size.y < 60.0:
		inset = 2.0
		width = 2.0
	var drawn := PackedVector2Array()
	if bounds.size.y < 60.0:
		## Build the short south road explicitly so its curved edge stays outside the keep.
		var road: Rect2 = Zones.tower_corridor("중문")
		var radius := Zones.TOWER_RADIUS + 3.0
		var left := road.position.x + 4.0
		var right := road.end.x - 4.0
		var bottom := road.end.y - 3.0
		for i in 25:
			var x := lerpf(left, right, float(i) / 24.0)
			var dx := x - Zones.TOWER_CENTER.x
			drawn.append(Vector2(x, Zones.TOWER_CENTER.y + sqrt(radius * radius - dx * dx)))
		drawn.append(Vector2(right, bottom))
		drawn.append(Vector2(left, bottom))
	else:
		var offsets := Geometry2D.offset_polygon(poly, -inset, Geometry2D.JOIN_MITER)
		if offsets.is_empty():
			return
		drawn = offsets[0]
	draw_colored_polygon(drawn, Color(color.r, color.g, color.b, 0.14))
	var closed := drawn.duplicate()
	closed.append(drawn[0])
	draw_polyline(closed, color, width, true)
	if caption == "" or font == null:
		return
	var db := Rect2(drawn[0], Vector2.ZERO)
	for p in drawn:
		db = db.expand(p)
	var text_size := font.get_string_size(caption, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size)
	if text_size.x + 16.0 > db.size.x or text_size.y + 8.0 > db.size.y:
		## Short roads are identified by their connection; omit a label that would spill out.
		return
	var label_pos := db.position + Vector2(10, 26)
	if caption == tr("SIEGE_DEFEND_SOUTH_GATE"):
		## The center defenders occupy the short chamber; place its caption above it.
		label_pos = Vector2(bounds.position.x + 10.0, bounds.position.y - 12.0)
	if caption == tr("SIEGE_EAST_ROAD"):
		## Align the east road caption with its outer edge, away from the curved keep.
		label_pos.x = db.end.x - text_size.x - 10.0
	if caption in [tr("SIEGE_WEST_ROAD"), tr("SIEGE_EAST_ROAD")]:
		label_pos.y = db.get_center().y + 8.0
	_label(label_pos, caption, color, font, font_size)


func _label(pos: Vector2, caption: String, color: Color, font: Font, font_size: int) -> void:
	if font != null:
		var ts := font.get_string_size(caption, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size)
		var rect := Rect2(pos - Vector2(4, font.get_ascent(font_size) + 4), ts + Vector2(8, 8))
		if zoom_controls_rect.size.x > 0.0 and rect.intersects(zoom_controls_rect):
			return
		draw_string_outline(font, pos, caption, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, 4, Color(0.05, 0.04, 0.03, 0.9))
		draw_string(font, pos, caption, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, color)


static var _caption_cache: Dictionary = {}
static var _caption_font: Font = null
static var _caption_lang := ""


static func camp_caption_rect(gate: String, key: String) -> Rect2:
	var current_font := ThemeDB.fallback_font
	if current_font != _caption_font or _caption_lang != I18n.current():
		_caption_lang = I18n.current()
		_caption_cache.clear()
		_caption_font = current_font
	var cached_gate: Dictionary = _caption_cache.get(gate, {})
	if cached_gate.has(key):
		return cached_gate[key]
	var result := _build_camp_caption_rect(gate, key)
	if not _caption_cache.has(gate):
		_caption_cache[gate] = {}
	_caption_cache[gate][key] = result
	return result


static func _build_camp_caption_rect(gate: String, key: String) -> Rect2:
	var camp: Rect2 = Zones.of(gate)[key]
	var caption := (I18n.t("SIEGE_ATTACK_2") if key == "outside" else I18n.t("SIEGE_DEFEND")) % Zones.display_name(gate)
	var font := ThemeDB.fallback_font
	var ts := font.get_string_size(caption, HORIZONTAL_ALIGNMENT_LEFT, -1, 22)
	if caption == I18n.t("SIEGE_DEFEND_SOUTH_GATE"):
		return Rect2(camp.position + Vector2(6.0, -40.0), Vector2(ts.x + 8.0, 36.0))
	return Rect2(camp.position + Vector2(12, 4), Vector2(ts.x + 8, 32))
