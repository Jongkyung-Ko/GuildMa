extends Control

## Guild menu page: the lord skill tree. Rows are unlock levels, columns are branches.
## Steps stay a draft until 확정; only then does GameState keep them.

const I18n = preload("res://scripts/core/i18n.gd")
const LordSkills = preload("res://scripts/core/lord_skills.gd")
const ConfirmDialog = preload("res://scripts/ui/guild_confirm_dialog.gd")

signal closed

const NAVY := Color(0.06, 0.07, 0.12, 0.98)
const NAVY_SOFT := Color(0.10, 0.12, 0.20, 0.96)
const ORB_LOCKED := Color(0.09, 0.10, 0.15)
const INK := Color(0.97, 0.95, 0.90)
const INK_DIM := Color(0.74, 0.72, 0.66)
const LINE_OFF := Color(0.30, 0.33, 0.44)
const LINE_ON := Color(0.45, 0.85, 0.5)
## Branch tint: fill of an open node and the column heading.
const TINT := {
	"aura": Color(0.16, 0.34, 0.62),
	"command": Color(0.50, 0.33, 0.08),
	"ultimate": Color(0.42, 0.18, 0.52),
	"attack": Color(0.58, 0.17, 0.15),
}
const MAP_COLUMNS := 6.6  ## Columns run 0 … 5.6, with half a column of margin on both sides.
const HEAD_H := 30.0
const LEVEL_W := 52.0

var _level := 1
var _saved: Dictionary = {}
var _draft: Dictionary = {}
var _picked := "SK_LRD_001"
var _picked_spec := "balanced"
var _phone := false
var _shell_lock := Vector2.ZERO
var _map: Control
var _nodes: Dictionary = {}  ## key → Button. Specialization keys are "spec:<id>".
var _detail: VBoxContainer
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
	_map.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_map.draw.connect(_draw_map)
	_map.resized.connect(_place_nodes)
	body.add_child(_map)
	_build_map()

	var side := PanelContainer.new()
	side.name = "LordSkillDetail"
	side.custom_minimum_size = Vector2(_px(292), 0)
	side.add_theme_stylebox_override("panel", _box(NAVY_SOFT, Color(UIStyle.GOLD, 0.45), 14))
	body.add_child(side)
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	side.add_child(scroll)
	_detail = VBoxContainer.new()
	_detail.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_detail.add_theme_constant_override("separation", 7)
	scroll.add_child(_detail)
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
		var title := _lbl(tr(str(branch.name)), 15, UIStyle.GOLD_BRIGHT)
		title.name = "Branch_%s" % branch.id
		title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		title.set_meta("branch", branch)
		_map.add_child(title)
	var levels: Array = LordSkills.data().get("row_levels", [])
	for i in levels.size():
		var mark := _lbl("Lv.%d" % int(levels[i]), 13, INK_DIM)
		mark.name = "RowLevel_%d" % i
		mark.set_meta("row", i)
		_map.add_child(mark)
	for s in LordSkills.skills():
		if str(s.id) != LordSkills.spec_skill():
			_add_node(str(s.id), str(s.name), str(s.icon), float(s.x), float(s.y), str(s.branch))
	var spec := LordSkills.skill(LordSkills.spec_skill())
	for row in LordSkills.specs():
		_add_node("spec:%s" % row.id, str(row.name), str(row.icon), float(row.x), float(spec.y), str(spec.branch))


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
	b.add_child(art)
	_map.add_child(b)
	var caption := _lbl("", 13, INK)
	caption.name = "Caption_%s" % key.replace(":", "_")
	caption.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	caption.mouse_filter = Control.MOUSE_FILTER_IGNORE
	caption.set_meta("title", title)
	_map.add_child(caption)
	b.set_meta("caption", caption)
	_nodes[key] = b


func _row_h() -> float:
	var rows: int = LordSkills.data().get("row_levels", []).size()
	return (_map.size.y - HEAD_H) / float(maxi(rows, 1))


func _orb() -> float:
	return clampf(_row_h() - 34.0, 30.0, 72.0)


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
		var art := b.get_node("Art") as TextureRect
		art.position = Vector2(orb, orb) * 0.2
		art.size = Vector2(orb, orb) * 0.6
		var caption: Label = b.get_meta("caption")
		caption.size = Vector2(step * 1.04, 20)
		caption.position = Vector2(c.x - caption.size.x * 0.5, c.y + orb * 0.5 + 1.0)
	for child in _map.get_children():
		if child.has_meta("row"):
			child.position = Vector2(4, _center(Vector2(0, float(child.get_meta("row")))).y - 10.0)
		elif child.has_meta("branch") and child is Label:
			var branch: Dictionary = child.get_meta("branch")
			var left := _center(Vector2(float(branch.x0), 0)).x - step * 0.5
			var right := _center(Vector2(float(branch.x1), 0)).x + step * 0.5
			child.size = Vector2(right - left, 22)
			child.position = Vector2(left, 2.0)
			## A branch that starts lower in a shared column is named in the gap above its row.
			if float(branch.y) > 0.0:
				child.position.y = _center(Vector2(0, float(branch.y) - 1.0)).y - 12.0
	_map.queue_redraw()


func _draw_map() -> void:
	var rows: Array = LordSkills.data().get("row_levels", [])
	for i in rows.size():
		var top := HEAD_H + float(i) * _row_h()
		var open := _level >= int(rows[i])
		_map.draw_rect(Rect2(0, top, _map.size.x, _row_h() - 3.0), Color(0.12, 0.15, 0.25, 0.55) if open else Color(0.03, 0.03, 0.06, 0.6))
	var spec_id := LordSkills.spec_skill()
	var spec_y := float(LordSkills.skill(spec_id).y)
	var has_aura := LordSkills.lock_of(_draft, spec_id, 9999).is_empty()
	## Trunk: 깃발 and 결속 meet in the middle and lead down to the specialization.
	var spec := str(_draft.get("spec", ""))
	_line([Vector2(0, 0), Vector2(1, 0)], LordSkills.rank(_draft, "SK_LRD_004") > 0)
	_line([Vector2(2, 0), Vector2(1, 0)], LordSkills.rank(_draft, "SK_LRD_005") > 0)
	_line([Vector2(1, 0), Vector2(1, spec_y)], has_aura)
	_line([Vector2(0, spec_y), Vector2(1, spec_y)], spec == "balanced")
	_line([Vector2(2, spec_y), Vector2(1, spec_y)], spec == "defense")
	for s in LordSkills.skills():
		if str(s.id) == spec_id:
			continue
		for need in s.requires:
			## "Any aura" is told in the detail text; four more lines would only tangle the map.
			if need.any.size() > 2:
				continue
			for from_id in need.any:
				var on: bool = LordSkills.rank(_draft, str(from_id)) >= int(need.rank)
				var from := Vector2(1, spec_y) if str(from_id) == spec_id else Vector2(float(LordSkills.skill(str(from_id)).x), float(LordSkills.skill(str(from_id)).y))
				_elbow(from, Vector2(float(s.x), float(s.y)), on)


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
	b.y -= _orb() * 0.5
	var mid := b.y - 5.0
	_stroke(PackedVector2Array([a, Vector2(a.x, mid), Vector2(b.x, mid), b]), on)


func _stroke(path: PackedVector2Array, on: bool) -> void:
	if on:
		_map.draw_polyline(path, Color(LINE_ON, 0.22), 9.0, true)
	_map.draw_polyline(path, LINE_ON if on else LINE_OFF, 3.0, true)


# ---- state ----

func _pick(key: String) -> void:
	if key.begins_with("spec:"):
		_picked = LordSkills.spec_skill()
		_picked_spec = key.trim_prefix("spec:")
	else:
		_picked = key
	_sync()


func _picked_key() -> String:
	return "spec:%s" % _picked_spec if _picked == LordSkills.spec_skill() else _picked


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
	var is_spec: bool = key.begins_with("spec:")
	var id: String = LordSkills.spec_skill() if is_spec else key
	var s := LordSkills.skill(id)
	var r := LordSkills.rank(_draft, id)
	var chosen := str(_draft.get("spec", ""))
	var open := LordSkills.lock_of(_draft, id, _level).is_empty()
	if is_spec and chosen != key.trim_prefix("spec:"):
		open = open and chosen == ""
		r = 0
	var tint: Color = TINT.get(str(b.get_meta("branch")), UIStyle.PANEL_BG)
	var active: bool = r > 0
	var picked: bool = key == _picked_key()
	var edge := UIStyle.GOLD_BRIGHT if picked else (UIStyle.OK if active else (UIStyle.GOLD if open else LINE_OFF))
	for state in ["normal", "hover", "pressed", "focus"]:
		var box := StyleBoxFlat.new()
		box.bg_color = (tint if open or active else ORB_LOCKED).lightened(0.12 if state == "hover" else 0.0)
		box.border_color = edge
		box.set_border_width_all(4 if picked else 3)
		box.set_corner_radius_all(16 if is_spec else 99)
		box.anti_aliasing = true
		if picked or active:
			box.shadow_color = Color(edge, 0.35)
			box.shadow_size = 7
		b.add_theme_stylebox_override(state, box)
	(b.get_node("Art") as CanvasItem).modulate = Color.WHITE if open or active else Color(0.52, 0.54, 0.62)
	var caption: Label = b.get_meta("caption")
	caption.text = "%s %d/%d" % [tr(str(caption.get_meta("title"))), r, int(s.max)]
	caption.add_theme_color_override("font_color", UIStyle.GOLD_BRIGHT if picked else (INK if open or active else INK_DIM))


# ---- detail ----

func _fill_detail() -> void:
	for c in _detail.get_children():
		_detail.remove_child(c)
		c.queue_free()
	var s := LordSkills.skill(_picked)
	var is_spec := _picked == LordSkills.spec_skill()
	var chosen := str(_draft.get("spec", ""))
	var r := LordSkills.rank(_draft, _picked)
	if is_spec and chosen != _picked_spec:
		r = 0
	var top := int(s.max)
	var title := str(LordSkills.spec_row(_picked_spec).name) if is_spec else str(s.name)
	_detail.add_child(_lbl(tr(title), 19, UIStyle.GOLD_BRIGHT))
	_detail.add_child(_lbl(tr("LORD_TREE_RANK") % [r, top], 14, INK))
	_detail.add_child(_wrapped(tr(str(s.desc)), 14, INK))
	var effects: Array = LordSkills.spec_effects(_picked_spec) if is_spec else s.effects
	var has_now: bool = r > 0 or bool(s.basic)
	if has_now:
		_detail.add_child(_values(tr("LORD_TREE_NOW") if r > 0 else tr("LORD_TREE_BASIC"), effects, r, top, INK))
	if r < top:
		_detail.add_child(_values(tr("LORD_TREE_NEXT"), effects, r + 1, top, UIStyle.OK))
	if float(s.cooldown) > 0.0:
		_detail.add_child(_wrapped(tr("LORD_TREE_COST") % [int(s.mp_pct), int(s.cooldown)], 13, INK_DIM))
	for at in s.marks:
		var reached := r >= int(at)
		_detail.add_child(_wrapped(tr("LORD_TREE_MARK") % [int(at), tr(str(s.marks[at]))], 13, UIStyle.OK if reached else INK_DIM))
	if str(s.note) != "":
		_detail.add_child(_wrapped(tr(str(s.note)), 13, UIStyle.GOLD))
	var why := _blocked_text(is_spec, chosen)
	if why != "":
		var lock := _wrapped(why, 14, UIStyle.DANGER)
		lock.name = "LordSkillLock"
		_detail.add_child(lock)

	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 6)
	var minus := _btn("−1", "LordSkillMinus", _step.bind(-1))
	minus.disabled = r <= LordSkills.rank(_saved, _picked)
	var plus := _btn("+1", "LordSkillPlus", _step.bind(1))
	var plus5 := _btn("+5", "LordSkillPlus5", _step.bind(5))
	plus.disabled = why != "" or not LordSkills.can_add(_draft, _picked, _level)
	plus5.disabled = plus.disabled
	for b in [minus, plus, plus5]:
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(b)
	_detail.add_child(row)


func _blocked_text(is_spec: bool, chosen: String) -> String:
	if is_spec and chosen != "" and chosen != _picked_spec:
		return tr("LORD_TREE_ONE_SPEC")
	var lock := LordSkills.lock_of(_draft, _picked, _level)
	if lock.has("level"):
		return tr("LORD_TREE_NEED_LEVEL") % int(lock.level)
	if lock.has("any"):
		var names: Array = []
		for id in lock.any:
			names.append(str(LordSkills.skill(str(id)).name))
		return tr("LORD_TREE_NEED_RANK") % [I18n.join(" / ", names), int(lock.rank)]
	return ""


func _values(title: String, effects: Array, r: int, top: int, color: Color) -> Control:
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 1)
	box.add_child(_lbl(title, 13, INK_DIM))
	for e in effects:
		var row := HBoxContainer.new()
		var name_l := _lbl(tr(str(e.label)), 15, color)
		name_l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		name_l.clip_text = true
		row.add_child(name_l)
		row.add_child(_lbl(_value_text(e, r, top), 15, color))
		box.add_child(row)
	return box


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
			_draft = LordSkills.with_rank(_draft, _picked, 1, _level, _picked_spec)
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
