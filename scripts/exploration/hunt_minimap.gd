extends Control

## Compact hunting-ground minimap (top-left). Click opens expanded maze modal.
## Does NOT apply to dungeon vertical floors.

signal open_requested

const I18n = preload("res://scripts/core/i18n.gd")
const HEAD := 24.0
const FOOT := 22.0

var _btn: Button
var _shown := []


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	_btn = Button.new()
	_btn.focus_mode = Control.FOCUS_NONE
	_btn.tooltip_text = tr("MAP_OPEN")
	_btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	for state in ["normal", "hover", "pressed", "focus"]:
		_btn.add_theme_stylebox_override(state, StyleBoxEmpty.new())
	_btn.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_btn.pressed.connect(func(): open_requested.emit())
	_btn.mouse_entered.connect(queue_redraw)
	_btn.mouse_exited.connect(queue_redraw)
	add_child(_btn)


## Runs every frame; draws again only when the map has changed.
func refresh() -> void:
	var map := GameState.get_active_hunt_map()
	var cleared := 0
	var found := HuntMapPainter.found_rooms(map)
	for room in found.values():
		cleared += int(bool(room.get("cleared", false)))
	var now := [map.get("current_room_id", ""), found.size(), cleared]
	if now != _shown:
		_shown = now
		queue_redraw()


func _draw() -> void:
	var hot := _btn.is_hovered()
	var line := UIStyle.outline_width()
	var frame := UIStyle.hud_style()
	if hot:
		frame.border_color = UIStyle.GOLD_BRIGHT
	draw_style_box(frame, Rect2(Vector2.ZERO, size))
	draw_rect(Rect2(line, line, size.x - line * 2, HEAD - line), Color(UIStyle.GOLD, 0.24 if hot else 0.14))
	draw_line(Vector2(line, HEAD), Vector2(size.x - line, HEAD), Color(UIStyle.GOLD, 0.45))
	var gold := UIStyle.GOLD_BRIGHT if hot else UIStyle.GOLD
	draw_string(UIStyle.ui_font_bold, Vector2(9, 17), tr("COMMON_MINIMAP"), HORIZONTAL_ALIGNMENT_LEFT, size.x - 34, 13, UIStyle.GOLD_BRIGHT)
	## Two arrows pointing apart: opens larger.
	var icon := Vector2(size.x - 15, HEAD * 0.5)
	for s in [1.0, -1.0]:
		var tip: Vector2 = icon + Vector2(5, -5) * s
		draw_line(icon + Vector2(1, -1) * s, tip, gold, 1.5, true)
		draw_polyline(PackedVector2Array([tip - Vector2(4 * s, 0), tip, tip + Vector2(0, 4 * s)]), gold, 1.5, true)

	var map := GameState.get_active_hunt_map()
	var found := HuntMapPainter.found_rooms(map)
	if found.is_empty():
		draw_string(UIStyle.draw_font(), Vector2(0, size.y * 0.6), "—", HORIZONTAL_ALIGNMENT_CENTER, size.x, 14, UIStyle.TEXT_DIM)
		return
	var area := Rect2(8, HEAD + 6, size.x - 16, size.y - HEAD - FOOT - 10)
	var plan := HuntMapPainter.layout(found, area, 8.0, 27.0)
	var room_size := maxf(6.0, float(plan.cell) * 0.60)
	HuntMapPainter.draw_paths(self, found, plan.centers, maxf(1.5, room_size / 8.0))
	var here := str(map.get("current_room_id", ""))
	for id in found:
		HuntMapPainter.draw_room(self, plan.centers[id], room_size, HuntMapPainter.state_of(found[id], here))
	var here_name := str(found.get(here, {}).get("name", ""))
	draw_line(Vector2(8, size.y - FOOT), Vector2(size.x - 8, size.y - FOOT), Color(UIStyle.GOLD, 0.22))
	draw_string(UIStyle.draw_font(), Vector2(6, size.y - 7), I18n.t(here_name), HORIZONTAL_ALIGNMENT_CENTER, size.x - 12, 12, UIStyle.TEXT)
