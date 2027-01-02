extends Control

## Guild menu page: the lord skill tree. Rows are unlock levels, columns are branches.
## Steps stay a draft until 확정; only then does GameState keep them.

const I18n = preload("res://scripts/core/i18n.gd")
const LordSkills = preload("res://scripts/core/lord_skills.gd")
const ConfirmDialog = preload("res://scripts/ui/guild_confirm_dialog.gd")

signal closed

const NAVY := Color(0.06, 0.07, 0.12, 0.98)
const NAVY_SOFT := Color(0.10, 0.12, 0.20, 0.96)
const MAP_FILL := Color(0.102, 0.125, 0.212)
const RULE := Color(0.165, 0.193, 0.314)
const INK := Color(0.97, 0.95, 0.90)
const INK_DIM := Color(0.74, 0.72, 0.66)
const LINE_OFF := Color(0.30, 0.33, 0.44)
const LINE_ON := Color(0.85, 0.71, 0.41)
## Branch colour: the column heading and the tag in the detail text. The icons carry their own.
const TINT := {
	"aura": Color(0.44, 0.69, 1.0),
	"command": Color(1.0, 0.75, 0.35),
	"ultimate": Color(0.79, 0.61, 1.0),
	"attack": Color(1.0, 0.48, 0.42),
	"recovery": Color(0.45, 0.86, 0.58),
	"summon": Color(0.76, 0.82, 0.92),
}
const LOCKED_SHADER := preload("res://shaders/icon_locked.gdshader")
const ROWS_IN_VIEW := 5.45  ## The cut row at the bottom shows that the map goes on.
const LANE := 4.95  ## Column of the long line from the commands down to the royal summons.
const MAP_COLUMNS := 6.6  ## Columns run 0 … 5.6, with half a column of margin on both sides.
const HEAD_H := 30.0
const LEVEL_W := 52.0

var _level := 1
var _saved: Dictionary = {}
var _draft: Dictionary = {}
var _picked := "SK_LRD_001"
var _picks := {"spec": "balanced", "troop": "guard"}  ## Last looked-at row of each choice.
var _scroll: ScrollContainer
var _scroll_y := 0  ## Kept when the page is rebuilt.
var _phone := false
var _shell_lock := Vector2.ZERO
var _map: Control
var _nodes: Dictionary = {}  ## key → Button. Rows of a choice are "spec:<id>" and "troop:<id>".
var _detail: VBoxContainer
var _steps: HBoxContainer
var _locked_mat: ShaderMaterial
var _strokes: Array = []  ## Gold connectors wait here until every grey one is drawn.
var _points: Label
var _undo_b: Button
var _save_b: Button
var _reset_b: Button


func _ready() -> void:
	set_anchors_preset(PRESET_TOP_LEFT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	clip_contents = true


func setup() -> void:
	_phone = _is_phone()
	_load_build()
	_rebuild()


## Keeps an unconfirmed draft while the game clock redraws the guild hall.
func refresh() -> void:
	if _map == null:
		return
	if GameState.lord_level() != _level or GameState.lord_build() != _saved:
		_load_build()
	_sync()


func _apply_shell_size(fsize: Vector2) -> void:
	_shell_lock = fsize
	custom_minimum_size = fsize
	size = fsize
	if _map != null and _is_phone() != _phone:
		_phone = not _phone
		_rebuild()


func _is_phone() -> bool:
	var win := get_window()
	return win != null and (win.size.y <= 420 or UIStyle.is_mobile_like())


func _px(v: float) -> int:
	return int(v * (1.2 if _phone else 1.0))


func _load_build() -> void:
	var kept := _draft
	_level = GameState.lord_level()
	var was := _saved
	_saved = GameState.lord_build()
	## A level-up alone must not throw the draft away.
	_draft = kept if was == _saved and not kept.is_empty() and LordSkills.is_valid(kept, _level) else _saved.duplicate(true)


func _rebuild() -> void:
	for c in get_children():
		remove_child(c)
		c.queue_free()
	_nodes.clear()
	var root := PanelContainer.new()
	root.name = "LordSkillRoot"
	root.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	root.add_theme_stylebox_override("panel", _box(NAVY, UIStyle.GOLD, 10))
	add_child(root)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 6)
	root.add_child(col)
	col.add_child(_header())
	var body := HBoxContainer.new()
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body.add_theme_constant_override("separation", 10)
	col.add_child(body)

	_map = Control.new()
	_map.name = "LordSkillMap"
	_map.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_map.draw.connect(_draw_map)
	_map.resized.connect(_place_nodes)
	_scroll = ScrollContainer.new()
	_scroll.name = "LordSkillScroll"
	_scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_scroll.follow_focus = true
	var frame := _plate(MAP_FILL, Color(UIStyle.GOLD, 0.8), 8)
	frame.set_content_margin_all(2)
	_scroll.add_theme_stylebox_override("panel", frame)
	for look in [["scroll", Color(0.05, 0.06, 0.11)], ["grabber", Color(UIStyle.GOLD, 0.65)], ["grabber_highlight", UIStyle.GOLD], ["grabber_pressed", UIStyle.GOLD_BRIGHT]]:
		_scroll.get_v_scroll_bar().add_theme_stylebox_override(look[0], _plate(look[1], Color.TRANSPARENT, 4))
	_scroll.resized.connect(_size_map)
	_scroll.get_v_scroll_bar().value_changed.connect(func(v: float):
		_scroll_y = int(v)
		_map.queue_redraw()) ## The lines sit on whole screen pixels again.
	_scroll.add_child(_map)
	body.add_child(_scroll)
	_build_map()
	_scroll.set_deferred("scroll_vertical", _scroll_y)

	var side := PanelContainer.new()
	side.name = "LordSkillDetail"
	side.custom_minimum_size = Vector2(_px(292), 0)
	side.add_theme_stylebox_override("panel", _box(NAVY_SOFT, Color(UIStyle.GOLD, 0.45), 14))
	body.add_child(side)
	var side_col := VBoxContainer.new()
	side_col.add_theme_constant_override("separation", 8)
	side.add_child(side_col)
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	side_col.add_child(scroll)
	_detail = VBoxContainer.new()
	_detail.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_detail.add_theme_constant_override("separation", 7)
	scroll.add_child(_detail)
	_steps = HBoxContainer.new()
	_steps.add_theme_constant_override("separation", 6)
	side_col.add_child(_steps)
	if _shell_lock != Vector2.ZERO:
		custom_minimum_size = _shell_lock
		size = _shell_lock
	_sync()


func _header() -> Control:
	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 8)
	head.add_child(_lbl(tr("LORD_TREE_TITLE"), 18, UIStyle.GOLD_BRIGHT))
	_points = _lbl("", 14, INK)
	_points.name = "LordSkillPoints"
	_points.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_points.clip_text = true
	head.add_child(_points)
	_reset_b = _btn(tr("LORD_TREE_RESET"), "LordSkillReset", _on_reset)
	_undo_b = _btn(tr("LORD_TREE_UNDO"), "LordSkillUndo", _on_undo)
	_save_b = _btn(tr("LORD_TREE_CONFIRM"), "LordSkillConfirm", _on_confirm)
	for b in [_reset_b, _undo_b, _save_b, _btn(tr("COMMON_CLOSE"), "LordSkillClose", func(): closed.emit())]:
		head.add_child(b)
	return head


# ---- map ----

func _build_map() -> void:
	for branch in LordSkills.data().get("branches", []):
		var title := _lbl(tr(str(branch.name)), 15, TINT.get(str(branch.id), UIStyle.GOLD_BRIGHT))
		title.name = "Branch_%s" % branch.id
		title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		title.set_meta("branch", branch)
		_map.add_child(title)
	var levels: Array = LordSkills.data().get("row_levels", [])
	for i in levels.size():
		var mark := _lbl("Lv.%d" % int(levels[i]), 13, INK_DIM)
		mark.name = "RowLevel_%d" % i
		mark.set_meta("row", i)
		mark.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		mark.add_theme_stylebox_override("normal", _plate(Color(0.14, 0.17, 0.27), Color.TRANSPARENT, 5))
		_map.add_child(mark)
	for s in LordSkills.skills():
		if LordSkills.choice_of(str(s.id)).is_empty():
			_add_node(str(s.id), str(s.name), str(s.icon), float(s.x), float(s.y), str(s.branch))
	for c in LordSkills.choices():
		var s := LordSkills.skill(str(c.skill))
		for row in c.rows:
			_add_node("%s:%s" % [c.key, row.id], str(row.name), str(row.icon), float(row.x), float(s.y), str(s.branch))


func _add_node(key: String, title: String, icon: String, x: float, y: float, branch: String) -> void:
	var b := Button.new()
	b.name = "Node_%s" % key.replace(":", "_")
	b.focus_mode = Control.FOCUS_ALL
	b.set_meta("at", Vector2(x, y))
	b.set_meta("branch", branch)
	b.pressed.connect(_pick.bind(key))
	var art := TextureRect.new()
	art.name = "Art"
	art.texture = load(icon) as Texture2D
	art.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	art.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	art.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	art.mouse_filter = Control.MOUSE_FILTER_IGNORE
	art.set_anchors_preset(PRESET_FULL_RECT)
	b.add_child(art)
	var badge := PanelContainer.new()
	badge.name = "Rank"
	badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var digits := HBoxContainer.new()
	digits.name = "Digits"
	digits.mouse_filter = Control.MOUSE_FILTER_IGNORE
	digits.add_theme_constant_override("separation", 1)
	badge.add_child(digits)
	for part in ["Now", "Max"]:
		var l := _lbl("", 12 if part == "Now" else 9, INK)
		l.name = part
		l.size_flags_vertical = Control.SIZE_SHRINK_END if part == "Max" else Control.SIZE_FILL
		if part == "Now":
			_bold(l)
		digits.add_child(l)
	b.add_child(badge)
	_map.add_child(b)
	var caption := _lbl(tr(title), 13, INK)
	_bold(caption)
	caption.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	caption.name = "Caption_%s" % key.replace(":", "_")
	caption.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	caption.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_map.add_child(caption)
	b.set_meta("caption", caption)
	_nodes[key] = b


func _row_h() -> float:
	return (_scroll.size.y - HEAD_H) / ROWS_IN_VIEW


func _size_map() -> void:
	var rows: int = LordSkills.data().get("row_levels", []).size()
	_map.custom_minimum_size = Vector2(0, HEAD_H + _row_h() * rows)
	_place_nodes()


func _orb() -> float:
	return clampf(_row_h() - 31.0, 30.0, 76.0)


func _center(at: Vector2) -> Vector2:
	var step := (_map.size.x - LEVEL_W) / MAP_COLUMNS
	return Vector2(LEVEL_W + (at.x + 0.5) * step, HEAD_H + at.y * _row_h() + 4.0 + _orb() * 0.5)


func _place_nodes() -> void:
	var orb := _orb()
	var step := (_map.size.x - LEVEL_W) / MAP_COLUMNS
	for key in _nodes:
		var b: Button = _nodes[key]
		var c := _center(b.get_meta("at"))
		b.size = Vector2(orb, orb)
		b.position = c - b.size * 0.5
		## The rank sits on the lower right corner of the picture.
		var badge := b.get_node("Rank") as Control
		badge.size = badge.get_combined_minimum_size()
		badge.position = Vector2(orb + 9.0 - badge.size.x, orb - badge.size.y + 1.0)
		var caption: Label = b.get_meta("caption")
		## Long English names get smaller letters instead of running into the next one.
		var px := _px(13)
		caption.add_theme_font_size_override("font_size", px)
		var room := minf(step * 1.02, (_map.size.x - 8.0 - c.x) * 2.0)
		while px > 9 and caption.get_minimum_size().x > room:
			px -= 1
			caption.add_theme_font_size_override("font_size", px)
		caption.size = Vector2(step * 1.04, 20)
		caption.position = Vector2(c.x - caption.size.x * 0.5, c.y + orb * 0.5 - 0.5)
	for child in _map.get_children():
		if child.has_meta("row"):
			child.size = child.get_minimum_size()
			child.position = Vector2(10, _center(Vector2(0, float(child.get_meta("row")))).y - child.size.y * 0.5)
		elif child.has_meta("branch") and child is Label:
			var branch: Dictionary = child.get_meta("branch")
			var left := _center(Vector2(float(branch.x0), 0)).x - step * 0.5
			var right := _center(Vector2(float(branch.x1), 0)).x + step * 0.5
			child.size = Vector2(right - left, 22)
			child.position = Vector2(left, 2.0)
			## A branch that starts lower in a shared column is named in the gap above its row.
			if int(branch.y) > 0:
				child.position.y = _center(Vector2(0, float(branch.y) - 1.0)).y - 12.0
	_map.queue_redraw()


func _draw_map() -> void:
	_strokes.clear()
	for i in LordSkills.data().get("row_levels", []).size() - 1:
		var y := HEAD_H + float(i + 1) * _row_h()
		_pixel_line(Vector2(12, y), Vector2(_map.size.x - 12.0, y), RULE, 1)
	## A short rule on both sides of each branch name.
	for child in _map.get_children():
		if child.has_meta("branch") and child is Label:
			var tint: Color = TINT.get(str(child.get_meta("branch").id), UIStyle.GOLD)
			var half: float = child.get_minimum_size().x * 0.5 + 7.0
			var mid: Vector2 = child.position + child.size * 0.5
			## A name between two connectors keeps its rules off them.
			var room: float = child.size.x * 0.5 - 6.0
			if int(child.get_meta("branch").y) > 0:
				room -= (_map.size.x - LEVEL_W) / MAP_COLUMNS * 0.5
			var end := minf(half + 20.0, room)
			if end < half + 4.0:
				continue
			for way in [-1.0, 1.0]:
				_map.draw_line(mid + Vector2(half * way, 0), mid + Vector2(end * way, 0), Color(tint, 0.5), 1.0)
	## Trunk: 깃발 and 결속 meet in the middle and lead down to the specialization.
	var spec_y := float(LordSkills.skill(LordSkills.spec_skill()).y)
	_line([Vector2(0, 0), Vector2(1, 0)], LordSkills.rank(_draft, "SK_LRD_004") > 0)
	_line([Vector2(2, 0), Vector2(1, 0)], LordSkills.rank(_draft, "SK_LRD_005") > 0)
	_line([Vector2(1, 0), Vector2(1, spec_y)], LordSkills.lock_of(_draft, LordSkills.spec_skill(), 9999).is_empty())
	## The three rows of a choice hang on the middle one.
	for c in LordSkills.choices():
		var at := _spot_of(str(c.skill))
		if str(c.key) == "troop":
			for row in c.rows:
				_hang(Vector2(float(row.x), at.y), at.x, str(_draft.get(c.key, "")) == str(row.id))
		else:
			for row in [c.rows[0], c.rows[2]]:
				_line([Vector2(float(row.x), at.y), at], str(_draft.get(c.key, "")) == str(row.id))
	for s in LordSkills.skills():
		if str(s.id) == LordSkills.spec_skill():
			continue
		for need in s.requires:
			## "Any aura" is told in the detail text; four more lines would only tangle the map.
			if need.any.size() > 2:
				continue
			for from_id in need.any:
				var on := LordSkills.rank(_draft, str(from_id)) >= int(need.rank)
				if str(s.id) == LordSkills.troop_skill():
					## Into each soldier; once one is chosen, only that way is lit.
					var chosen := str(_draft.get("troop", ""))
					for row in LordSkills.choice_of(str(s.id)).rows:
						_long_way(_spot_of(str(from_id)), Vector2(float(row.x), float(s.y)), on and (chosen == "" or chosen == str(row.id)))
				else:
					_elbow(_spot_of(str(from_id)), _spot_of(str(s.id)), on)
	for path in _strokes:
		_trace(path, LINE_ON)


## Map place of a skill. A choice stands at its middle row.
func _spot_of(id: String) -> Vector2:
	var s := LordSkills.skill(id)
	var c := LordSkills.choice_of(id)
	return Vector2(float(s.x) if c.is_empty() else float(c.rows[1].x), float(s.y))


func _line(points: Array, on: bool) -> void:
	var path := PackedVector2Array()
	for p in points:
		path.append(_center(p))
	_stroke(path, on)


## Down from under the parent's caption, across, then down into the child.
func _elbow(from: Vector2, to: Vector2, on: bool) -> void:
	var a := _center(from)
	var b := _center(to)
	a.y += _orb() * 0.5 + 21.0
	if from == _spot_of(LordSkills.troop_skill()): ## Starts at the line that joins the three soldiers.
		a.y = _join_y(from)
	b.y -= _orb() * 0.5
	var mid := b.y - 7.0 ## Clear of the rule between two rows.
	_stroke(PackedVector2Array([a, Vector2(a.x, mid), Vector2(b.x, mid), b]), on)


## The summons need a command from the top row. The line runs down a free lane beside the skills between.
func _long_way(from: Vector2, to: Vector2, on: bool) -> void:
	var a := _center(from)
	var b := _center(to)
	var lane := _center(Vector2(LANE, 0)).x
	var top := _join_y(from)
	var low := b.y - _orb() * 0.5 - 7.0
	_stroke(PackedVector2Array([Vector2(a.x, a.y + _orb() * 0.5 + 21.0), Vector2(a.x, top), Vector2(lane, top), Vector2(lane, low), Vector2(b.x, low), Vector2(b.x, b.y - _orb() * 0.5)]), on)


## Height of the line under a row, where its captions end and the next row has not begun.
func _join_y(at: Vector2) -> float:
	return _center(at + Vector2(0, 1)).y - _orb() * 0.5 - 7.0


## From one of three soldiers down to the line they share.
func _hang(from: Vector2, to_x: float, on: bool) -> void:
	var a := _center(from)
	var y := _join_y(from)
	_stroke(PackedVector2Array([Vector2(a.x, a.y + _orb() * 0.5 + 21.0), Vector2(a.x, y), Vector2(_center(Vector2(to_x, from.y)).x, y)]), on)


func _stroke(path: PackedVector2Array, on: bool) -> void:
	if on:
		_strokes.append(path)
	else:
		_trace(path, LINE_OFF)


func _trace(path: PackedVector2Array, color: Color) -> void:
	for i in path.size() - 1:
		_pixel_line(path[i], path[i + 1], color, maxi(1, roundi(1.34 * _to_screen().get_scale().x)))


## Map units to real screen pixels, the window's stretch included.
func _to_screen() -> Transform2D:
	return _map.get_viewport().get_final_transform() * _map.get_global_transform_with_canvas()


## A level or upright line of whole screen pixels, so every line looks equally thin.
func _pixel_line(a: Vector2, b: Vector2, color: Color, thick: int) -> void:
	var to_screen := _to_screen()
	var p := (to_screen * a).round()
	var q := (to_screen * b).round()
	var from := Vector2(minf(p.x, q.x), minf(p.y, q.y))
	var span := (q - p).abs() + Vector2(thick, thick)
	var back := to_screen.affine_inverse()
	_map.draw_rect(Rect2(back * from, span / to_screen.get_scale()), color)


# ---- state ----

func _pick(key: String) -> void:
	_picked = _skill_of(key)
	if key.contains(":"):
		_picks[key.get_slice(":", 0)] = key.get_slice(":", 1)
	_sync()


## Node key → skill id. "spec:attack" belongs to the specialization.
func _skill_of(key: String) -> String:
	for c in LordSkills.choices():
		if key.begins_with(str(c.key) + ":"):
			return str(c.skill)
	return key


func _picked_key() -> String:
	var c := LordSkills.choice_of(_picked)
	return _picked if c.is_empty() else "%s:%s" % [c.key, _picks[c.key]]


func _is_dirty() -> bool:
	return _draft != _saved


func _sync() -> void:
	if _map == null:
		return
	var left := LordSkills.points_total(_level) - LordSkills.spent(_draft)
	_points.text = tr("LORD_TREE_POINTS") % [_level, left, LordSkills.spent(_draft), LordSkills.tree_cost()]
	_points.add_theme_color_override("font_color", UIStyle.GOLD_BRIGHT if left > 0 else INK)
	_undo_b.disabled = not _is_dirty()
	_save_b.disabled = not _is_dirty()
	_reset_b.disabled = LordSkills.spent(_saved) == 0
	for key in _nodes:
		_sync_node(key)
	_place_nodes()
	_fill_detail()


func _sync_node(key: String) -> void:
	var b: Button = _nodes[key]
	var id := _skill_of(key)
	var c := LordSkills.choice_of(id)
	var s := LordSkills.skill(id)
	var r := LordSkills.rank(_draft, id)
	var open := LordSkills.lock_of(_draft, id, _level).is_empty()
	if not c.is_empty() and str(_draft.get(c.key, "")) != key.get_slice(":", 1):
		open = open and str(_draft.get(c.key, "")) == ""
		r = 0
	var active: bool = r > 0
	var picked: bool = key == _picked_key()
	var full: bool = r >= int(s.max)
	for state in ["normal", "hover", "pressed", "focus"]:
		var box := _plate(Color.TRANSPARENT, Color.TRANSPARENT, 9)
		if picked or state == "hover":
			box.border_color = Color(1.0, 0.95, 0.76, 1.0 if picked else 0.55)
			box.set_border_width_all(2)
			box.set_expand_margin_all(3)
		b.add_theme_stylebox_override(state, box)
	var art := b.get_node("Art") as CanvasItem
	art.material = null if open or active else _locked_material()
	art.modulate = Color.WHITE if active else Color(0.76, 0.77, 0.82)
	var badge := b.get_node("Rank") as Control
	(badge.get_node("Digits/Now") as Label).text = str(r)
	(badge.get_node("Digits/Max") as Label).text = "/%d" % int(s.max)
	var plate := _plate(Color(0.08, 0.094, 0.16), Color(0.30, 0.32, 0.40), 4)
	var ink := INK if open else INK_DIM
	if full:
		plate = _plate(Color(0.91, 0.74, 0.38), Color(0.91, 0.74, 0.38), 4)
		ink = Color(0.17, 0.09, 0.02)
	elif active:
		plate = _plate(Color(0.29, 0.21, 0.09), LINE_ON, 4)
	elif open:
		plate.border_color = Color(0.50, 0.53, 0.66)
	plate.content_margin_left = 5
	plate.content_margin_right = 5
	badge.add_theme_stylebox_override("panel", plate)
	(badge.get_node("Digits/Now") as Label).add_theme_color_override("font_color", ink)
	(badge.get_node("Digits/Max") as Label).add_theme_color_override("font_color", Color(ink, 0.8))
	var caption: Label = b.get_meta("caption")
	caption.add_theme_color_override("font_color", UIStyle.GOLD_BRIGHT if picked else (INK if open or active else INK_DIM))


func _locked_material() -> ShaderMaterial:
	if _locked_mat == null:
		_locked_mat = ShaderMaterial.new()
		_locked_mat.shader = LOCKED_SHADER
	return _locked_mat


# ---- detail ----

func _fill_detail() -> void:
	for box in [_detail, _steps]:
		for c in box.get_children():
			box.remove_child(c)
			c.queue_free()
	var s := LordSkills.skill(_picked)
	var c := LordSkills.choice_of(_picked)
	var is_spec := _picked == LordSkills.spec_skill()
	var pick := str(_picks.get(c.get("key", ""), ""))
	var row := LordSkills.choice_row(_picked, pick)
	var chosen := str(_draft.get(c.get("key", ""), ""))
	var r := LordSkills.rank(_draft, _picked)
	if not c.is_empty() and chosen != pick:
		r = 0
	var top := int(s.max)
	var title := str(row.get("name", s.name))
	var icon := str(row.get("icon", s.icon))
	_detail.add_child(_title_row(tr(title), icon, str(s.branch)))
	_detail.add_child(_rank_bar(r, top))
	_detail.add_child(_lbl(tr("LORD_TREE_RANK") % [r, top], 14, INK_DIM))
	_detail.add_child(_wrapped(tr(str(row.get("desc", s.desc))), 14, INK))
	var effects: Array = LordSkills.spec_effects(pick) if is_spec else (s.effects if c.is_empty() else LordSkills.troop_effects(pick))
	var has_now: bool = r > 0 or bool(s.basic)
	_detail.add_child(_values(effects, r, top, has_now))
	if float(s.cooldown) > 0.0:
		_detail.add_child(_wrapped(tr("LORD_TREE_COST") % [int(s.mp_pct), int(s.cooldown)], 13, INK_DIM))
	if _picked == LordSkills.troop_skill():
		_detail.add_child(_wrapped(tr("LORD_TREE_STAYS") % int(LordSkills.battle_rule("call_sec")), 13, INK_DIM))
	for at in s.marks:
		var reached := r >= int(at)
		_detail.add_child(_wrapped(tr("LORD_TREE_MARK") % [int(at), tr(str(s.marks[at]))], 13, UIStyle.OK if reached else INK_DIM))
	if str(s.note) != "":
		_detail.add_child(_wrapped(tr(str(s.note)), 13, UIStyle.GOLD))
	var why := _blocked_text(c, chosen)
	if why != "":
		var lock := _wrapped(why, 14, UIStyle.DANGER)
		lock.name = "LordSkillLock"
		_detail.add_child(lock)

	var minus := _btn("−1", "LordSkillMinus", _step.bind(-1))
	minus.disabled = r <= LordSkills.rank(_saved, _picked)
	var plus := _btn("+1", "LordSkillPlus", _step.bind(1))
	var plus5 := _btn("+5", "LordSkillPlus5", _step.bind(5))
	plus.disabled = why != "" or not LordSkills.can_add(_draft, _picked, _level)
	plus5.disabled = plus.disabled
	for b in [minus, plus, plus5]:
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		_steps.add_child(b)


func _blocked_text(c: Dictionary, chosen: String) -> String:
	if not c.is_empty() and chosen != "" and chosen != str(_picks[c.key]):
		return tr("LORD_TREE_ONE_SPEC" if str(c.key) == "spec" else "LORD_TREE_ONE_TROOP")
	var lock := LordSkills.lock_of(_draft, _picked, _level)
	if lock.has("level"):
		return tr("LORD_TREE_NEED_LEVEL") % int(lock.level)
	if lock.has("any"):
		var names: Array = []
		for id in lock.any:
			names.append(str(LordSkills.skill(str(id)).name))
		return tr("LORD_TREE_NEED_RANK") % [I18n.join(" / ", names), int(lock.rank)]
	return ""


func _title_row(title: String, icon: String, branch: String) -> Control:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	var art := TextureRect.new()
	art.name = "DetailArt"
	art.texture = load(icon) as Texture2D
	art.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	art.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	art.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	art.custom_minimum_size = Vector2(_px(84), _px(84))
	row.add_child(art)
	var col := VBoxContainer.new()
	col.alignment = BoxContainer.ALIGNMENT_CENTER
	col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	col.add_theme_constant_override("separation", 4)
	var head := _wrapped(title, 19, UIStyle.GOLD_BRIGHT)
	_bold(head)
	col.add_child(head)
	var tint: Color = TINT.get(branch, UIStyle.GOLD)
	for b in LordSkills.data().get("branches", []):
		if str(b.id) == branch:
			var tag := _lbl(tr(str(b.name)), 12, tint)
			var plate := _plate(Color(tint, 0.14), Color(tint, 0.6), 9)
			plate.content_margin_left = 8
			plate.content_margin_right = 8
			tag.add_theme_stylebox_override("normal", plate)
			tag.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
			col.add_child(tag)
	row.add_child(col)
	return row


func _rank_bar(r: int, top: int) -> Control:
	var bar := ProgressBar.new()
	bar.name = "LordSkillRankBar"
	bar.max_value = top
	bar.step = 1
	bar.value = r
	bar.show_percentage = false
	bar.custom_minimum_size = Vector2(0, 7)
	bar.add_theme_stylebox_override("background", _plate(Color(0.04, 0.05, 0.09), Color(UIStyle.GOLD, 0.5), 3))
	bar.add_theme_stylebox_override("fill", _plate(Color(0.91, 0.74, 0.38), Color(0.91, 0.74, 0.38), 3))
	return bar


## One line per effect: the value now, an arrow, and the value of the next rank.
func _values(effects: Array, r: int, top: int, has_now: bool) -> Control:
	var frame := PanelContainer.new()
	var plate := _plate(Color(0.06, 0.07, 0.12), Color(UIStyle.GOLD, 0.25), 6)
	plate.set_content_margin_all(8)
	frame.add_theme_stylebox_override("panel", plate)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 2)
	frame.add_child(box)
	var heads: Array = []
	if has_now:
		heads.append(tr("LORD_TREE_NOW") if r > 0 else tr("LORD_TREE_BASIC"))
	if r < top:
		heads.append(tr("LORD_TREE_NEXT"))
	var head := _lbl(" → ".join(heads), 12, INK_DIM)
	head.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	box.add_child(head)
	for e in effects:
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 5)
		var name_l := _lbl(tr(str(e.label)), 14, INK)
		name_l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		name_l.clip_text = true
		name_l.tooltip_text = name_l.text
		name_l.mouse_filter = Control.MOUSE_FILTER_PASS
		row.add_child(name_l)
		if has_now:
			row.add_child(_lbl(_value_text(e, r, top), 14, INK if r >= top else INK_DIM))
		if r < top:
			if has_now:
				row.add_child(_lbl("→", 14, INK_DIM))
			row.add_child(_lbl(_value_text(e, r + 1, top), 14, UIStyle.OK))
		box.add_child(row)
	return frame


static func _value_text(e: Dictionary, r: int, top: int) -> String:
	var v := LordSkills.value_at(e, r, top)
	var num := ("%.2f" % v).rstrip("0").rstrip(".")
	return "%s%s%s" % [str(e.sign).replace("-", "−"), num, I18n.t(str(e.unit))]


func _step(delta: int) -> void:
	if delta < 0:
		if LordSkills.rank(_draft, _picked) > LordSkills.rank(_saved, _picked):
			var less := LordSkills.with_rank(_draft, _picked, -1, _level)
			if less == _draft:
				GameState.emit_message(tr("LORD_TREE_OTHERS_NEED_IT"), true)
			_draft = less
	else:
		for _i in delta:
			_draft = LordSkills.with_rank(_draft, _picked, 1, _level, str(_picks.get(LordSkills.choice_of(_picked).get("key", ""), "")))
	_sync()


func _on_undo() -> void:
	_draft = _saved.duplicate(true)
	_sync()


func _on_confirm() -> void:
	if GameState.set_lord_build(_draft):
		_saved = GameState.lord_build()
		_draft = _saved.duplicate(true)
	_sync()


func _on_reset() -> void:
	var cost: int = GameState.lord_reset_cost()
	var text := tr("LORD_TREE_RESET_FREE") if cost == 0 else tr("LORD_TREE_RESET_COST") % [cost, GameState.mana_stones]
	ConfirmDialog.open(self, tr("LORD_TREE_RESET"), text, tr("LORD_TREE_RESET"), GameState.mana_stones >= cost, func():
		if GameState.reset_lord_build():
			_saved = GameState.lord_build()
			_draft = _saved.duplicate(true)
			_sync()
	)


# ---- small parts ----

func _lbl(text: String, px: int, color: Color) -> Label:
	return UIStyle.label(text, _px(px), color)


func _bold(l: Label) -> void:
	l.add_theme_font_override("font", UIStyle.ui_font_bold)


func _wrapped(text: String, px: int, color: Color) -> Label:
	var l := _lbl(_keep_words(text), px, color)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	return l


## Korean may break inside a word; a word joiner between letters moves the whole word down.
static func _keep_words(text: String) -> String:
	var out := ""
	for i in text.length():
		out += text[i]
		if i + 1 < text.length() and text.unicode_at(i) >= 0xAC00 and text.unicode_at(i) <= 0xD7A3 and text[i + 1] != " ":
			out += char(0x2060)
	return out


func _btn(text: String, node_name: String, action: Callable) -> Button:
	var b := Button.new()
	b.name = node_name
	b.text = text
	b.custom_minimum_size = Vector2(_px(64), _px(34))
	UIStyle.apply_button(b)
	b.add_theme_font_size_override("font_size", _px(14))
	b.pressed.connect(action)
	return b


func _box(fill: Color, edge: Color, pad: int) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = fill
	s.border_color = edge
	s.set_border_width_all(2)
	s.set_corner_radius_all(8)
	s.set_content_margin_all(pad)
	return s


func _plate(fill: Color, edge: Color, radius: int) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = fill
	s.border_color = edge
	s.set_border_width_all(1)
	s.set_corner_radius_all(radius)
	s.set_content_margin_all(0)
	s.content_margin_left = 4
	s.content_margin_right = 4
	return s
