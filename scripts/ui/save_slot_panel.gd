extends ColorRect

## Save slot window: two columns of five. Slots 1–5 are on the left, 6–10 on the right.
## "load" picks a used slot, "save" saves into the picked slot, "new" picks a slot for a new game.

signal slot_chosen(slot: int)

const ConfirmDialog = preload("res://scripts/ui/guild_confirm_dialog.gd")
const ROWS := 5
const TITLES := {"load": "이어하기", "save": "저장", "new": "새 게임 · 빈 슬롯이 없습니다"}

var mode := "load"
var _dense := false


static func open(parent: Control, open_mode: String) -> Control:
	var panel = load("res://scripts/ui/save_slot_panel.gd").new()
	panel.name = "SaveSlotPanel"
	panel.mode = open_mode
	parent.add_child(panel)
	return panel


func _ready() -> void:
	color = Color(0.01, 0.02, 0.05, 0.72)
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	z_index = 90
	var win := get_window().size
	_dense = win.y <= 420 or UIStyle.is_mobile_like()

	var frame := UIStyle.make_panel()
	frame.name = "Frame"
	var style := UIStyle.panel_style()
	style.bg_color.a = 1.0
	frame.add_theme_stylebox_override("panel", style)
	frame.set_anchors_preset(PRESET_CENTER)
	var half := Vector2(620, 350) if _dense else Vector2(500, 300)
	frame.offset_left = -half.x
	frame.offset_right = half.x
	frame.offset_top = -half.y
	frame.offset_bottom = half.y
	add_child(frame)

	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 10)
	frame.add_child(box)

	var head := HBoxContainer.new()
	box.add_child(head)
	var title := UIStyle.label(TITLES[mode], 28 if _dense else 22, UIStyle.GOLD_BRIGHT)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(title)
	var close_btn := Button.new()
	close_btn.name = "Close"
	close_btn.text = "닫기"
	close_btn.custom_minimum_size = Vector2(110, 40)
	UIStyle.apply_button(close_btn)
	if _dense:
		close_btn.add_theme_font_size_override("font_size", 22)
	close_btn.pressed.connect(queue_free)
	head.add_child(close_btn)

	var columns := HBoxContainer.new()
	columns.add_theme_constant_override("separation", 12)
	columns.size_flags_vertical = Control.SIZE_EXPAND_FILL
	box.add_child(columns)
	for col in 2:
		var list := VBoxContainer.new()
		list.add_theme_constant_override("separation", 8)
		list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		columns.add_child(list)
		for row in ROWS:
			list.add_child(_slot_button(col * ROWS + row + 1))


func _slot_button(slot: int) -> Button:
	var info: Dictionary = GameState.slot_summary(slot)
	var used: bool = GameState.slot_exists(slot)
	var damaged := bool(info.get("damaged", false))
	var b := Button.new()
	b.name = "Slot%d" % slot
	b.size_flags_vertical = Control.SIZE_EXPAND_FILL
	b.disabled = mode == "load" and (not used or damaged)
	UIStyle.apply_button(b)
	b.pressed.connect(_on_slot.bind(slot))

	var row := HBoxContainer.new()
	row.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	row.offset_left = 14
	row.offset_right = -14
	row.add_theme_constant_override("separation", 14)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.add_child(row)

	var number := _text(str(slot), 34 if _dense else 28, UIStyle.GOLD if used else UIStyle.TEXT_DIM)
	number.custom_minimum_size.x = 50
	number.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	number.size_flags_vertical = Control.SIZE_EXPAND_FILL
	row.add_child(number)

	var lines := VBoxContainer.new()
	lines.alignment = BoxContainer.ALIGNMENT_CENTER
	lines.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	lines.add_theme_constant_override("separation", 0)
	lines.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(lines)
	var big := 25 if _dense else 18
	var small := 21 if _dense else 15
	if not used:
		lines.add_child(_text("비어 있음", big, UIStyle.TEXT_DIM))
		return b
	var saved := "저장 %s" % _local_time(int(info.get("saved_at", 0)))
	if damaged:
		lines.add_child(_text("읽을 수 없는 저장", big, UIStyle.DANGER))
		lines.add_child(_text(saved, small, UIStyle.TEXT_DIM))
		return b
	var top := HBoxContainer.new()
	top.mouse_filter = Control.MOUSE_FILTER_IGNORE
	lines.add_child(top)
	var when := _text(str(info.get("time_text", "")), big, UIStyle.TEXT)
	when.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(when)
	if mode == "save" and slot == GameState.current_slot:
		top.add_child(_text("플레이 중", small, UIStyle.OK))
	lines.add_child(_text("길드 Lv.%d · 길드원 %d명" % [int(info.get("guild_level", 1)), int(info.get("member_count", 0))], small, UIStyle.TEXT))
	lines.add_child(_text(saved, small, UIStyle.TEXT_DIM))
	return b


func _text(text: String, font_size: int, tint: Color) -> Label:
	var lab := UIStyle.label(text, font_size, tint)
	lab.mouse_filter = Control.MOUSE_FILTER_IGNORE
	lab.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	return lab


static func _local_time(unix: int) -> String:
	var bias := int(Time.get_time_zone_from_system().get("bias", 0))
	var d := Time.get_datetime_dict_from_unix_time(unix + bias * 60)
	return "%04d-%02d-%02d %02d:%02d" % [d.year, d.month, d.day, d.hour, d.minute]


func _on_slot(slot: int) -> void:
	if mode == "load" or not GameState.slot_exists(slot):
		_choose(slot)
		return
	var ask := "덮어쓰게 됩니다. 저장할까요?" if mode == "save" else "덮어쓰게 됩니다. 새 게임을 시작할까요?"
	ConfirmDialog.open(self, "%d번 슬롯" % slot, ask, "예", true, _choose.bind(slot), "아니요")


func _choose(slot: int) -> void:
	if mode == "save":
		if GameState.save_to_slot(slot):
			GameState.emit_message("%d번 슬롯에 저장했습니다." % slot)
		else:
			GameState.emit_message("저장하지 못했습니다.", true)
	slot_chosen.emit(slot)
	queue_free()


func _input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		queue_free()
