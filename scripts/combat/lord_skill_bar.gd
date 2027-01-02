extends Control

## Buttons that fire the lord's skills, the same in every battle. Keys 1-9 and 0.
## On the hunting ground only the first four stay outside; a group button opens the others above the bar.
## The charge and the lightning wait for a click on the field; pressing them again aims by itself.

const LordSkills = preload("res://scripts/core/lord_skills.gd")
const LordCommand = preload("res://scripts/combat/lord_command.gd")

const NAMES := ["LORD_BAR_NAME_1", "LORD_BAR_NAME_2", "LORD_BAR_NAME_3", "LORD_BAR_NAME_4",
	"LORD_BAR_NAME_5", "LORD_BAR_NAME_6", "LORD_BAR_NAME_7", "LORD_BAR_NAME_8", "LORD_BAR_NAME_9", "LORD_BAR_NAME_10"] ## Short names under the buttons.
const SLOT := Vector2(58, 72)
const GAP := 4.0
const QUICK := 4 ## Buttons outside the group.
const AIMED := [LordCommand.CHARGE, LordCommand.BOLT]
const GROUP_GAP := 8.0 ## Between commands, attacks, bursts, revivals and summons.

var command = null
## Returns the battlefield point under the mouse, or null when the mouse is not on the field.
var aim := Callable()
## Called with a short text when a skill cannot be fired.
var tell := Callable()
var armed := ""

var _slots: Dictionary = {}
var _icons: Dictionary = {} ## Kept here: a picture only drawn would be dropped from memory.
var _seen: Array = []
var _hint: Label
var _more: Button = null ## The group button; null when every skill has its own place.
var _pop: Control = null


static func bar_size() -> Vector2:
	return _row_size(LordCommand.BAR.size())


static func _row_size(n: int) -> Vector2:
	return Vector2(SLOT.x * n + GAP * (n - 1) + GROUP_GAP * ((n + 1) / 2 - 1), SLOT.y)


func setup(p_command, p_aim: Callable, p_tell: Callable, grouped: bool = false) -> void:
	command = p_command
	aim = p_aim
	tell = p_tell
	name = "LordSkillBar"
	var room := _row_size(QUICK + 1) if grouped else bar_size()
	custom_minimum_size = room
	size = room
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_backing(room))
	if grouped:
		_add_group(room)
	var x := 0.0
	for i in LordCommand.BAR.size():
		if grouped and i == QUICK:
			x = 0.0
		var id: String = LordCommand.BAR[i]
		var look := LordSkills.choice_row(id, str(command.build.get("troop", ""))) if id == LordCommand.CALL else {}
		_icons[id] = load(str(look.get("icon", LordSkills.skill(id).icon))) as Texture2D
		var b := Button.new()
		b.name = "LordSkill_%d" % (i + 1)
		b.focus_mode = Control.FOCUS_NONE
		b.size = SLOT
		b.position = Vector2(x, 0)
		for state in ["normal", "hover", "pressed", "disabled", "focus"]:
			b.add_theme_stylebox_override(state, StyleBoxEmpty.new())
		b.pressed.connect(press.bind(id))
		b.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		b.draw.connect(_paint.bind(b, id, i))
		b.tooltip_text = _tooltip(id)
		(_pop if grouped and i >= QUICK else self).add_child(b)
		_slots[id] = b
		x += SLOT.x + GAP + (GROUP_GAP if i % 2 == 1 else 0.0)
	_hint = UIStyle.label("", 14, UIStyle.GOLD_BRIGHT)
	_hint.name = "LordSkillHint"
	_hint.add_theme_constant_override("outline_size", 5)
	_hint.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.9))
	_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_hint.position = Vector2(0, -30)
	_hint.size = Vector2(room.x, 22)
	_hint.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_hint)


func _backing(room: Vector2) -> Panel:
	var back := Panel.new()
	back.name = "Backing"
	back.mouse_filter = Control.MOUSE_FILTER_IGNORE
	back.position = Vector2(-7, -5)
	back.size = room + Vector2(14, 10)
	var plate := StyleBoxFlat.new()
	plate.bg_color = Color(0.04, 0.05, 0.09, 0.9)
	plate.border_color = Color(UIStyle.GOLD, 0.45)
	plate.set_border_width_all(1)
	plate.set_corner_radius_all(10)
	back.add_theme_stylebox_override("panel", plate)
	return back


func _add_group(room: Vector2) -> void:
	_more = Button.new()
	_more.name = "LordSkillGroup"
	_more.focus_mode = Control.FOCUS_NONE
	_more.size = SLOT
	_more.position = Vector2(room.x - SLOT.x, 0)
	_more.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	_more.tooltip_text = tr("LORD_BAR_MORE_TIP")
	for state in ["normal", "hover", "pressed", "disabled", "focus"]:
		_more.add_theme_stylebox_override(state, StyleBoxEmpty.new())
	_more.pressed.connect(func(): _open_group(not _pop.visible))
	_more.draw.connect(_paint_group)
	add_child(_more)
	var wide := _row_size(LordCommand.BAR.size() - QUICK)
	_pop = Control.new()
	_pop.name = "LordSkillPopup"
	_pop.size = wide
	_pop.position = Vector2(room.x - wide.x, -wide.y - 18.0) ## Right edges line up.
	_pop.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_pop.z_index = 20
	_pop.visible = false
	_pop.add_child(_backing(wide))
	add_child(_pop)


func _open_group(open: bool) -> void:
	if _pop == null or _pop.visible == open:
		return
	_pop.visible = open
	_hint.position.y = _pop.position.y - 30.0 if open else -30.0
	_more.queue_redraw()


## Small pictures of four skills inside, and a light when one of them has to be used right now.
func _paint_group() -> void:
	var face := Rect2(3, 2, SLOT.x - 6, SLOT.x - 6)
	var urgent: bool = command.last_left > 0.0
	var box := StyleBoxFlat.new()
	box.bg_color = Color(0.13, 0.16, 0.26) if not _pop.visible else Color(0.33, 0.25, 0.09)
	box.border_color = UIStyle.GOLD_BRIGHT if _pop.visible or urgent else Color(UIStyle.GOLD, 0.8)
	box.set_border_width_all(2)
	box.set_corner_radius_all(6)
	_more.draw_style_box(box, face)
	var shown := [LordCommand.SHOUT, LordCommand.SONG, LordCommand.RETURN, LordCommand.CALL]
	for i in shown.size():
		_more.draw_texture_rect(_icons[shown[i]], Rect2(face.position + Vector2(5.0 + float(i % 2) * 21.5, 5.0 + float(i / 2) * 21.5), Vector2(20.5, 20.5)), false)
	if not _pop.visible and command.blocked(LordCommand.RETURN) == "": ## Someone is down and can be brought back.
		_more.draw_circle(Vector2(face.end.x - 4, face.position.y + 4), 6.5, Color(0, 0, 0, 0.8))
		_more.draw_circle(Vector2(face.end.x - 4, face.position.y + 4), 5.0, UIStyle.OK)
	_word(_more, UIStyle.ui_font_bold, tr("LORD_BAR_MORE"), Vector2(SLOT.x * 0.5, SLOT.y - 5), 12, UIStyle.TEXT, true)


func _tooltip(id: String) -> String:
	var s := LordSkills.skill(id)
	if command != null and id == LordCommand.CALL:
		var row := LordSkills.choice_row(id, str(command.build.get("troop", "")))
		if not row.is_empty():
			return "%s: %s\n%s" % [tr(str(s.name)), tr(str(row.name)), tr(str(row.desc))]
	return "%s\n%s" % [tr(str(s.name)), tr(str(s.desc))]


func press(id: String) -> void:
	if command == null:
		return
	if armed == id:
		_fire(id, null)
		return
	disarm()
	var why: String = command.blocked(id)
	if why != "":
		_say(why, id)
	elif AIMED.has(id):
		armed = id
		_hint.text = tr("LORD_BAR_PICK_FOE" if id == LordCommand.CHARGE else "LORD_BAR_PICK_SPOT")
	else:
		_fire(id, null)


func disarm() -> void:
	armed = ""
	if _hint != null:
		_hint.text = ""


func _fire(id: String, at) -> void:
	disarm()
	var why: String = command.fire(id, at)
	if why != "":
		_say(why, id)
	else:
		_open_group(false)


func _say(why: String, id: String) -> void:
	if tell.is_valid():
		tell.call("%s: %s" % [tr(str(LordSkills.skill(id).name)), tr(why)])


func _input(event: InputEvent) -> void:
	if command == null or not is_visible_in_tree():
		return
	if event is InputEventKey and event.pressed and not event.echo:
		var n: int = event.keycode - KEY_1
		if n < 0 or n > 8:
			n = event.keycode - KEY_KP_1
		if event.keycode == KEY_0 or event.keycode == KEY_KP_0:
			n = 9
		if n >= 0 and n < LordCommand.BAR.size():
			press(LordCommand.BAR[n])
			get_viewport().set_input_as_handled()
		elif _pop != null and _pop.visible and event.keycode == KEY_ESCAPE:
			_open_group(false)
			get_viewport().set_input_as_handled()
		elif armed != "" and event.keycode == KEY_ESCAPE:
			disarm()
			get_viewport().set_input_as_handled()
		return
	if not event is InputEventMouseButton or not event.pressed:
		return
	if _pop != null and _pop.visible and not _over_bar():
		_open_group(false) ## The click itself still goes to the field.
	if armed == "":
		return
	if event.button_index == MOUSE_BUTTON_RIGHT:
		disarm()
		get_viewport().set_input_as_handled()
	elif event.button_index == MOUSE_BUTTON_LEFT:
		if _over_bar():
			return
		var at = aim.call() if aim.is_valid() else null
		if at != null:
			_fire(armed, at)
			get_viewport().set_input_as_handled()


## The mouse is on one of the buttons, or on the open group.
func _over_bar() -> bool:
	var areas: Array = _slots.values() + ([_more, _pop] if _more != null else [])
	return areas.any(func(c): return c.is_visible_in_tree() and c.get_global_rect().has_point(c.get_global_mouse_position()))


func _process(_delta: float) -> void:
	if command == null or not is_visible_in_tree():
		return
	if armed != "" and command.blocked(armed) != "":
		disarm()
	var now: Array = [armed, command.in_command()]
	for id in LordCommand.BAR:
		now.append(command.blocked(id))
		now.append(snappedf(command.cooldown_left(id), 0.1))
	now.append(ceilf(command.last_left * 10.0))
	if now == _seen:
		return
	_seen = now
	if command.last_left > 0.0:
		_open_group(true) ## 최후의 명령 has only five seconds.
	for b in _slots.values():
		b.queue_redraw()
	if _more != null:
		_more.queue_redraw()


func _paint(b: Button, id: String, index: int) -> void:
	var why: String = command.blocked(id)
	var ready := why == ""
	var known: bool = why != "LORD_BAR_NOT_LEARNED"
	var face := Rect2(3, 2, SLOT.x - 6, SLOT.x - 6)
	var glow: bool = armed == id or (ready and (id == LordCommand.LAST or (id == LordCommand.BOLT and command.in_command())))
	## The picture has its own colour and thin frame. A lit one gets a bright edge around it.
	b.draw_texture_rect(_icons[id], face, false, Color.WHITE if ready else (Color(0.5, 0.5, 0.56) if known and command.cooldown_left(id) > 0.0 else (Color(0.36, 0.36, 0.42) if known else Color(0.33, 0.34, 0.41))))
	if glow:
		var box := StyleBoxFlat.new()
		box.draw_center = false
		box.border_color = UIStyle.GOLD_BRIGHT
		box.set_border_width_all(2)
		box.set_corner_radius_all(7)
		box.set_expand_margin_all(1)
		b.draw_style_box(box, face)
	var font: Font = UIStyle.ui_font_bold
	## The key number keeps its own dark corner, clear of the picture.
	var tab := StyleBoxFlat.new()
	tab.bg_color = Color(0.04, 0.05, 0.09, 0.82)
	tab.corner_radius_top_left = 4
	tab.corner_radius_bottom_right = 5
	b.draw_style_box(tab, Rect2(face.position + Vector2(2, 2), Vector2(14, 16)))
	_word(b, font, str((index + 1) % 10), Vector2(face.position.x + 5.5, face.position.y + 14.5), 12, Color.WHITE, false)
	var left: float = command.last_left if id == LordCommand.LAST and command.last_left > 0.0 else command.cooldown_left(id)
	if left > 0.0:
		if id != LordCommand.LAST:
			var part: float = clampf(left / maxf(command.cooldown_of(id), 0.1), 0.0, 1.0)
			var shade := StyleBoxFlat.new()
			shade.bg_color = Color(0, 0, 0, 0.34)
			shade.set_corner_radius_all(int(minf(7.0, face.size.y * part * 0.5)))
			var tall := (face.size.y - 4) * part
			b.draw_style_box(shade, Rect2(face.position.x + 2, face.end.y - 2 - tall, face.size.x - 4, tall))
		_word(b, font, str(int(ceilf(left))), face.get_center() + Vector2(0, 8), 22, Color.WHITE, true)
	elif why == "LORD_BAR_NO_MP":
		_word(b, font, "MP", face.get_center() + Vector2(0, 7), 17, Color(0.5, 0.75, 1.0), true)
	elif why == "LORD_BAR_REVIVAL_SPENT" or why == "LORD_BAR_LEGION_SPENT":
		_word(b, font, tr("LORD_BAR_SPENT"), face.get_center() + Vector2(0, 6), 14, UIStyle.TEXT_DIM, true)
	_word(b, font, tr(NAMES[index]), Vector2(SLOT.x * 0.5, SLOT.y - 5), 12, UIStyle.TEXT if ready or left > 0.0 else UIStyle.TEXT_DIM, true)


func _word(b: Button, font: Font, text: String, at: Vector2, px: int, color: Color, centered: bool) -> void:
	if centered:
		at.x -= font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x * 0.5
	b.draw_string_outline(font, at, text, HORIZONTAL_ALIGNMENT_LEFT, -1, px, 5, Color(0, 0, 0, 0.85))
	b.draw_string(font, at, text, HORIZONTAL_ALIGNMENT_LEFT, -1, px, color)
