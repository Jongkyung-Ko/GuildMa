extends Control

## Debug lane lines for the three gate fight zones. Plate space, drawn under the actors.

const Zones := preload("res://scripts/ui/siege_zones.gd")


func _ready() -> void:
	name = "SiegeZoneLines"
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	position = Vector2.ZERO
	size = Vector2(4288, 3104)
	custom_minimum_size = size
	queue_redraw()


func _draw() -> void:
	var font := ThemeDB.fallback_font
	var font_size := 22
	for gate in Zones.gates():
		var z: Dictionary = Zones.of(gate)
		_stroke(z.outside, Color(0.45, 0.82, 1.0, 0.95), "공격 %s" % gate, font, font_size)
		_stroke(z.inside, Color(1.0, 0.38, 0.42, 0.95), "수비 %s" % gate, font, font_size)
		_stroke(z.mouth, Color(1.0, 0.86, 0.35, 0.98), "문", font, font_size)
		var road: Rect2 = Zones.tower_corridor(gate)
		if road.size.x > 1.0:
			_stroke(road, Color(0.72, 0.86, 1.0, 0.9), "탑 길 %s" % gate, font, font_size)
	_stroke(Zones.TOWER_RECT, Color(0.55, 0.82, 1.0, 0.98), "중앙 탑", font, font_size)


func _stroke(rect: Rect2, color: Color, caption: String, font: Font, font_size: int) -> void:
	draw_rect(rect, Color(color.r, color.g, color.b, 0.14), true)
	draw_rect(rect, color, false, 4.0)
	if font == null:
		return
	var pos := rect.position + Vector2(10, 26)
	draw_string(font, pos, caption, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, color)
