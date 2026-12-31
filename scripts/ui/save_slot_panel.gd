extends ColorRect

## Save slot screen in the style of the title menu. PC: a table with one row per slot.
## Phones: the same rows in two columns of five (1–5 left, 6–10 right), large enough to tap.
## "load" picks a used slot, "save" saves into the picked slot, "new" picks a slot for a new game.

const I18n = preload("res://scripts/core/i18n.gd")

signal slot_chosen(slot: int)

const ConfirmDialog = preload("res://scripts/ui/guild_confirm_dialog.gd")
const ROWS := 5
const MARGIN_LEFT := 72
## Column widths of the PC table: slot, game date, guild level, members, saved at.
const WIDTHS := [56, 210, 120, 110, 170]
const HEADS := ["SAVE_COL_SLOT", "SAVE_COL_GAME_DATE", "SAVE_COL_GUILD_LEVEL", "GUILD_NAV_MEMBERS", "SAVE_COL_SAVED_AT"]
const TITLES := {"load": "COMMON_CONTINUE", "save": "COMMON_SAVE", "new": "SAVE_NEW_GAME_NO_EMPTY_SLOT"}

var mode := "load"
var _dense := false


static func open(parent: Control, open_mode: String) -> Control:
	var panel = load("res://scripts/ui/save_slot_panel.gd").new()
	panel.name = "SaveSlotPanel"
	panel.mode = open_mode
	parent.add_child(panel)
	return panel


func _ready() -> void:
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	z_index = 90
	_dense = get_window().size.y <= 420 or UIStyle.is_mobile_like()
	# The town behind "save" has its own bars and labels, so it is dimmed as a whole.
	if mode == "save":
		color = Color(UIStyle.SHADE, 0.96)
	elif _dense:
		color = Color(UIStyle.SHADE, 0.88)
	else:
		color = Color(UIStyle.SHADE, 0.1)
		add_child(UIStyle.shade(Vector2(1, 0), [0.0, 0.54, 0.68, 0.86], [0.9, 0.84, 0.42, 0.0]))

	var box := VBoxContainer.new()
	box.name = "Frame"
	box.anchor_top = 0.5
	box.anchor_bottom = 0.5
	box.grow_vertical = GROW_DIRECTION_BOTH
	box.offset_left = MARGIN_LEFT
	if _dense:
		box.anchor_right = 1.0
		box.offset_right = -MARGIN_LEFT
	else:
		box.offset_right = MARGIN_LEFT + WIDTHS.reduce(func(sum, w): return sum + w)
	box.add_theme_constant_override("separation", 0)
	add_child(box)

	var title := UIStyle.label(TITLES[mode], 36 if _dense else 30, UIStyle.GOLD_BRIGHT)
	title.add_theme_font_override("font", UIStyle.ui_font_bold)
	box.add_child(title)
	box.add_child(_gap(8 if _dense else 20))

	var list := GridContainer.new()
	list.columns = 2 if _dense else 1
	list.add_theme_constant_override("h_separation", 48)
	list.add_theme_constant_override("v_separation", 0)
	if not _dense:
		box.add_child(_head_row())
	box.add_child(list)
	var slots := range(1, ROWS * 2 + 1)
	if _dense:
		slots = []
		for row in ROWS:
			slots.append_array([row + 1, row + 1 + ROWS])
	for slot in slots:
		list.add_child(_slot_button(slot))
	box.add_child(_gap(8 if _dense else 18))

	var foot := HBoxContainer.new()
	foot.add_theme_constant_override("separation", 40)
	box.add_child(foot)
	var close_btn := UIStyle.text_button(tr("COMMON_CLOSE"), 28 if _dense else 17, 58 if _dense else 34)
	close_btn.name = "Close"
	close_btn.custom_minimum_size.x = 180 if _dense else 130
	UIStyle.add_focus_mark(close_btn)
	close_btn.pressed.connect(queue_free)
	foot.add_child(close_btn)
	if not _dense:
		var keys := _text(tr("SAVE_KEYS"), 13, UIStyle.TEXT_DIM)
		keys.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		keys.size_flags_vertical = Control.SIZE_FILL
		keys.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		foot.add_child(keys)

	_first_focus(close_btn).grab_focus()
	UIStyle.keep_focus_in(self)


## The slot being played, else the slot saved last, else the first one that can be picked.
func _first_focus(fallback: Button) -> Button:
	for slot in [GameState.current_slot if mode == "save" else 0, GameState.latest_slot()] + range(1, ROWS * 2 + 1):
		var b := find_child("Slot%d" % slot, true, false) as Button
		if b != null and not b.disabled:
			return b
	return fallback


func _gap(height: int) -> Control:
	var gap := Control.new()
	gap.custom_minimum_size.y = height
	return gap


func _line(parent: Control, alpha: float) -> void:
	var line := ColorRect.new()
	line.color = Color(UIStyle.GOLD, alpha)
	line.set_anchors_preset(PRESET_BOTTOM_WIDE)
	line.offset_top = -2 if _dense else -1 ## One unit can vanish on a phone.
	line.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(line)


func _head_row() -> Control:
	var head := Control.new()
	head.custom_minimum_size.y = 30
	var row := _cells(head)
	for i in HEADS.size():
		row.add_child(_cell(tr(HEADS[i]), i, 13, UIStyle.TEXT_DIM))
	_line(head, 0.55)
	return head


func _cells(parent: Control) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	row.add_theme_constant_override("separation", 0)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(row)
	return row


func _cell(text: String, column: int, font_size: int, tint: Color) -> Label:
	var lab := _text(text, font_size, tint)
	lab.custom_minimum_size.x = WIDTHS[column]
	lab.size_flags_vertical = Control.SIZE_FILL
	return lab


func _slot_button(slot: int) -> Button:
	var info: Dictionary = GameState.slot_summary(slot)
	var used: bool = GameState.slot_exists(slot)
	var damaged := bool(info.get("damaged", false))
	var b := UIStyle.text_button("", 16, 100 if _dense else 38)
	b.name = "Slot%d" % slot
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b.disabled = mode == "load" and (not used or damaged)
	if b.disabled:
		b.focus_mode = FOCUS_NONE
		b.mouse_default_cursor_shape = CURSOR_ARROW
	UIStyle.add_focus_mark(b)
	_line(b, 0.16)
	b.pressed.connect(_on_slot.bind(slot))

	var row := _cells(b)
	var big := 26 if _dense else 16
	var small := 21 if _dense else 15
	var dim := Color(UIStyle.TEXT_DIM, 0.7)
	var number := _cell(str(slot), 0, 30 if _dense else 16, UIStyle.GOLD if used else dim)
	row.add_child(number)
	var saved := _local_time(int(info.get("saved_at", 0)))
	var main: Label
	if not used:
		main = _cell(tr("COMMON_EMPTY"), 1, big, dim)
	elif damaged:
		main = _cell(tr("SAVE_UNREADABLE_SAVE"), 1, big, UIStyle.DANGER)
	else:
		main = _cell(str(info.get("time_text", "")), 1, big, UIStyle.TEXT)
	var playing := mode == "save" and used and slot == GameState.current_slot
	var level := int(info.get("guild_level", 1))
	var members := int(info.get("member_count", 0))

	if _dense:
		var lines := VBoxContainer.new()
		lines.alignment = BoxContainer.ALIGNMENT_CENTER
		lines.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		lines.add_theme_constant_override("separation", 0)
		lines.mouse_filter = Control.MOUSE_FILTER_IGNORE
		row.add_child(lines)
		var top := HBoxContainer.new()
		top.mouse_filter = Control.MOUSE_FILTER_IGNORE
		lines.add_child(top)
		main.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		top.add_child(main)
		if playing:
			top.add_child(_text(tr("SAVE_PLAYING"), small, UIStyle.OK))
		var saved_label := _text(tr("SAVE_SAVED") % I18n.a(saved), small, UIStyle.TEXT_DIM)
		if damaged:
			top.add_child(saved_label)
		elif not used:
			saved_label.free()
		else:
			var bottom := HBoxContainer.new()
			bottom.mouse_filter = Control.MOUSE_FILTER_IGNORE
			lines.add_child(bottom)
			var guild := _text(tr("SAVE_GUILD_LV_MEMBERS") % [level, members], small, UIStyle.TEXT)
			guild.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			bottom.add_child(guild)
			bottom.add_child(saved_label)
	else:
		row.add_child(main)
		if used:
			row.add_child(_cell("" if damaged else "Lv.%d" % level, 2, small, UIStyle.TEXT))
			row.add_child(_cell("" if damaged else str(members), 3, small, UIStyle.TEXT))
			row.add_child(_cell(saved, 4, small, UIStyle.TEXT_DIM))
		if playing:
			main.custom_minimum_size.x = 0
			var tag := _text(tr("SAVE_PLAYING"), 13, UIStyle.OK)
			tag.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			tag.size_flags_vertical = Control.SIZE_FILL
			var pair := HBoxContainer.new()
			pair.custom_minimum_size.x = WIDTHS[1]
			pair.add_theme_constant_override("separation", 12)
			pair.mouse_filter = Control.MOUSE_FILTER_IGNORE
			row.add_child(pair)
			row.move_child(pair, 1)
			main.reparent(pair)
			pair.add_child(tag)

	var tint := main.get_theme_color("font_color")
	var number_tint := number.get_theme_color("font_color")
	b.focus_entered.connect(func():
		main.add_theme_color_override("font_color", UIStyle.GOLD_BRIGHT)
		number.add_theme_color_override("font_color", UIStyle.GOLD_BRIGHT))
	b.focus_exited.connect(func():
		main.add_theme_color_override("font_color", tint)
		number.add_theme_color_override("font_color", number_tint))
	return b


func _text(text: String, font_size: int, tint: Color) -> Label:
	var lab := UIStyle.label(text, font_size, tint)
	lab.mouse_filter = Control.MOUSE_FILTER_IGNORE
	lab.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	return lab


static func _local_time(unix: int) -> String:
	var bias := int(Time.get_time_zone_from_system().get("bias", 0))
	var d := Time.get_datetime_dict_from_unix_time(unix + bias * 60)
	return "%04d-%02d-%02d  %02d:%02d" % [d.year, d.month, d.day, d.hour, d.minute]


func _on_slot(slot: int) -> void:
	if mode == "load" or not GameState.slot_exists(slot):
		_choose(slot)
		return
	var ask := tr("SAVE_THIS_WILL_OVERWRITE_THE_SAVE_SAVE") if mode == "save" else tr("SAVE_THIS_WILL_OVERWRITE_THE_SAVE_START")
	var from := find_child("Slot%d" % slot, true, false) as Button
	var dialog := ConfirmDialog.open(self, tr("SAVE_SLOT") % slot, ask, tr("SAVE_YES"), true, _choose.bind(slot), tr("SAVE_NO"))
	dialog.tree_exited.connect(func():
		if is_inside_tree() and not is_queued_for_deletion() and is_instance_valid(from) and from.is_inside_tree():
			from.grab_focus())


func _choose(slot: int) -> void:
	if mode == "save":
		if GameState.save_to_slot(slot):
			GameState.emit_message(tr("SAVE_SAVED_TO_SLOT") % slot)
		else:
			GameState.emit_message(tr("SAVE_COULDNT_SAVE"), true)
	slot_chosen.emit(slot)
	queue_free()


func _input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		queue_free()
