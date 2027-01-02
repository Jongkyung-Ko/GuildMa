extends Control

## Buffs and debuffs on the party, as text under the minimap. Starts folded: one line with the counts.
## A click on that line opens and folds it. Not used in sieges and guild wars.

const I18n = preload("res://scripts/core/i18n.gd")
const WIDE := 156.0
const HEAD := 22.0
const GOOD := Color(0.5, 0.9, 0.56)
const BAD := Color(1.0, 0.52, 0.48)

var open := false
## The panel may grow down to here, in its parent's space.
var floor_y := 500.0
var _groups: Array = []
var _lines: Array = []
var _shown := ""
var _btn: Button
var _big := false


func _ready() -> void:
	_big = UIStyle.is_big_text()
	mouse_filter = Control.MOUSE_FILTER_STOP
	_btn = Button.new()
	_btn.name = "Toggle"
	_btn.focus_mode = Control.FOCUS_NONE
	_btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	for state in ["normal", "hover", "pressed", "focus"]:
		_btn.add_theme_stylebox_override(state, StyleBoxEmpty.new())
	_btn.pressed.connect(toggle)
	_btn.mouse_entered.connect(queue_redraw)
	_btn.mouse_exited.connect(queue_redraw)
	add_child(_btn)
	_lay_out()


func toggle() -> void:
	open = not open
	_shown = ""
	_lay_out()


func _px() -> int:
	return 12 if _big else 10


func _row_h() -> float:
	return 17.0 if _big else 14.0


## Runs every frame; draws again only when a text changes.
func refresh(units: Array, lord_command) -> void:
	_groups = StatusList.groups(units, lord_command)
	_lay_out()


func counts() -> Vector2i:
	var n := Vector2i.ZERO
	for g in _groups:
		for r in g.rows:
			n += Vector2i(1, 0) if r.good else Vector2i(0, 1)
	return n


func lines() -> Array:
	return _lines


func _lay_out() -> void:
	_lines = []
	if open:
		for g in _groups:
			_lines.append({"head": tr("STATUS_PARTY") if g.who == "" else I18n.t(g.who)})
			for r in g.rows:
				_lines.append({"text": ("▲ " if r.good else "▼ ") + StatusList.text(r), "time": StatusList.time_text(r), "good": r.good, "always": r.sec < 0.0})
		if _lines.is_empty():
			_lines.append({"none": tr("STATUS_NONE")})
		var room := maxi(2, int((floor_y - position.y - HEAD - 10.0) / _row_h()))
		if _lines.size() > room:
			_trim(room)
	var n := counts()
	var now := "%s|%s|%s" % [open, n, _lines]
	if now == _shown:
		return
	_shown = now
	size = Vector2(WIDE, HEAD if not open else HEAD + 9.0 + _lines.size() * _row_h())
	_btn.position = Vector2.ZERO
	_btn.size = Vector2(WIDE, HEAD)
	_btn.tooltip_text = tr("STATUS_FOLD" if open else "STATUS_OPEN")
	queue_redraw()


func _trim(room: int) -> void:
	## Lasting effects go first, then buffs from the bottom. Debuffs stay longest.
	var cut := 0
	for pass_i in 3:
		var i := _lines.size() - 1
		while i >= 0 and _lines.size() > room - 1:
			var l: Dictionary = _lines[i]
			if l.has("text") and (l.always if pass_i == 0 else (l.good if pass_i == 1 else true)):
				_lines.remove_at(i)
				cut += 1
				## A name with nothing left under it goes as well.
				if _lines[i - 1].has("head") and (i >= _lines.size() or _lines[i].has("head")):
					_lines.remove_at(i - 1)
					i -= 1
			i -= 1
	_lines.append({"none": tr("STATUS_MORE") % cut})


func _draw() -> void:
	var hot := _btn.is_hovered()
	var line := UIStyle.outline_width()
	var frame := UIStyle.hud_style()
	if hot:
		frame.border_color = UIStyle.GOLD_BRIGHT
	draw_style_box(frame, Rect2(Vector2.ZERO, size))
	draw_rect(Rect2(line, line, size.x - line * 2, HEAD - line * (1.0 if open else 2.0)), Color(UIStyle.GOLD, 0.24 if hot else 0.14))
	var bold: Font = UIStyle.ui_font_bold
	draw_string(bold, Vector2(9, 15), tr("STATUS_TITLE"), HORIZONTAL_ALIGNMENT_LEFT, size.x - 74, 12 if _big else 11, UIStyle.GOLD_BRIGHT)
	var n := counts()
	var x := size.x - 22.0
	for part in [["▼%d" % n.y, n.y, BAD], ["▲%d" % n.x, n.x, GOOD]]:
		if part[1] > 0:
			x -= bold.get_string_size(part[0], HORIZONTAL_ALIGNMENT_LEFT, -1, 11).x
			draw_string(bold, Vector2(x, 15), part[0], HORIZONTAL_ALIGNMENT_LEFT, -1, 11, part[2])
			x -= 5.0
	var c := Vector2(size.x - 13, HEAD * 0.5)
	var s := -1.0 if open else 1.0
	draw_polyline(PackedVector2Array([c + Vector2(-4, -2 * s), c + Vector2(0, 2 * s), c + Vector2(4, -2 * s)]), UIStyle.GOLD_BRIGHT if hot else UIStyle.GOLD, 1.5, true)
	if not open:
		return
	draw_line(Vector2(line, HEAD), Vector2(size.x - line, HEAD), Color(UIStyle.GOLD, 0.45))
	var font: Font = UIStyle.draw_font()
	var px := _px()
	var y := HEAD + 3.0
	for l in _lines:
		y += _row_h()
		var base := y - 3.0
		if l.has("head"):
			draw_string(bold, Vector2(9, base), l.head, HORIZONTAL_ALIGNMENT_LEFT, size.x - 18, px, UIStyle.TEXT)
		elif l.has("none"):
			draw_string(font, Vector2(9, base), l.none, HORIZONTAL_ALIGNMENT_LEFT, size.x - 18, px, UIStyle.TEXT_DIM)
		else:
			var w := font.get_string_size(l.time, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x
			draw_string(font, Vector2(15, base), l.text, HORIZONTAL_ALIGNMENT_LEFT, size.x - w - 28, px, GOOD if l.good else BAD)
			draw_string(font, Vector2(size.x - 9 - w, base), l.time, HORIZONTAL_ALIGNMENT_LEFT, -1, px, UIStyle.TEXT_DIM if l.always else UIStyle.TEXT)
