extends Control
class_name PartyDutyPanel

## Guild menu page: per-party duty status, assign, and stop.

const I18n = preload("res://scripts/core/i18n.gd")

signal closed
signal result_requested(party_id: String)

const NAVY := Color(0.06, 0.07, 0.12, 0.98)
const NAVY_SOFT := Color(0.10, 0.12, 0.20, 0.96)
const GOLD := Color(0.82, 0.68, 0.32)
const GOLD_BRIGHT := Color(1.0, 0.88, 0.45)
const INK := Color(0.97, 0.95, 0.90)
const INK_DIM := Color(0.74, 0.72, 0.66)
const DUTIES := ["hunt", "mission", "dungeon", "train"]

var _dense: bool = false
var _shell_lock: Vector2 = Vector2.ZERO
var _list: VBoxContainer
var _signature: String = ""
var _picked_duty: Dictionary = {}
var _picked_target: Dictionary = {}


func _ready() -> void:
	set_anchors_preset(PRESET_TOP_LEFT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	clip_contents = true


func setup() -> void:
	var win := get_window()
	var wsz: Vector2i = win.size if win else Vector2i(1280, 720)
	_dense = wsz.y <= 420 or (wsz.x > 0 and float(wsz.x) / float(wsz.y) >= 2.0)
	_rebuild()


func refresh() -> void:
	var next := _party_signature()
	if next != _signature or _list == null or not is_instance_valid(_list):
		_rebuild()
		return
	_sync_live_labels()


func _apply_shell_size(fsize: Vector2) -> void:
	_shell_lock = fsize
	custom_minimum_size = fsize
	size = fsize
	var win := get_window()
	var wsz: Vector2i = win.size if win else Vector2i(1280, 720)
	var dense_now := wsz.y <= 420 or (wsz.x > 0 and float(wsz.x) / float(wsz.y) >= 2.0)
	if dense_now != _dense and get_child_count() > 0:
		_dense = dense_now
		_rebuild()


func _party_signature() -> String:
	var parts: PackedStringArray = []
	for pid in GameState.list_guild_party_ids():
		var party := _party(str(pid))
		var ids: Array = party.get("member_ids", []) if typeof(party.get("member_ids", [])) == TYPE_ARRAY else []
		var cp := int(GameState.compute_party_combat_power(ids).get("party_cp", 0))
		parts.append("%s:%s:%s:%s:%s:%s:%s" % [
			pid,
			str(party.get("duty", "")),
			str(party.get("duty_status", "")),
			str(party.get("duty_target", "")),
			str(party.get("duty_repeat", false)),
			str(ids.size()),
			str(cp),
		])
	return "|".join(parts)


func _party(pid: String) -> Dictionary:
	for entry in GameState.guild_party_list:
		if typeof(entry) == TYPE_DICTIONARY and str(entry.get("id", "")) == pid:
			return entry
	return {}


func _rebuild() -> void:
	# Keep the button that emitted the current signal alive until it finishes.
	for c in get_children():
		remove_child(c)
		c.queue_free()
	_signature = _party_signature()
	var root := PanelContainer.new()
	root.name = "DutyRoot"
	root.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	root.add_theme_stylebox_override("panel", _frame_style(NAVY, 6 if _dense else 12))
	add_child(root)

	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 4 if _dense else 8)
	root.add_child(col)

	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 8)
	var title := _lbl(tr("COMMON_PARTY_DUTIES"), 16 if not _dense else 13, GOLD_BRIGHT)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(title)
	var even_b := _btn(tr("DUTY_SHARE_EVENLY"), 84 if _dense else 96)
	even_b.name = "DutyEvenButton"
	even_b.pressed.connect(_on_even)
	head.add_child(even_b)
	var close_b := _btn(tr("COMMON_CLOSE"), 64)
	close_b.pressed.connect(func(): closed.emit())
	head.add_child(close_b)
	col.add_child(head)
	if not _dense:
		col.add_child(_lbl(tr("DUTY_SEE_EACH_PARTYS_DUTY_AND_ASSIGN"), 11, INK_DIM))

	var scroll := ScrollContainer.new()
	scroll.name = "DutyScroll"
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	col.add_child(scroll)
	_list = VBoxContainer.new()
	_list.name = "DutyPartyList"
	_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_list.add_theme_constant_override("separation", 4 if _dense else 6)
	scroll.add_child(_list)

	for pid in GameState.list_guild_party_ids():
		_list.add_child(_party_card(str(pid)))
	if _shell_lock != Vector2.ZERO:
		custom_minimum_size = _shell_lock
		size = _shell_lock


func _party_card(pid: String) -> Control:
	var party := _party(pid)
	var ids: Array = party.get("member_ids", []) if typeof(party.get("member_ids", [])) == TYPE_ARRAY else []
	var expedition := pid == GameState.expedition_party_id
	var status := str(party.get("duty_status", "idle"))
	var card := PanelContainer.new()
	card.name = "DutyCard_%s" % pid
	card.add_theme_stylebox_override("panel", _frame_style(NAVY_SOFT, 4 if _dense else 8))
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 2 if _dense else 4)
	card.add_child(vb)

	var top := HBoxContainer.new()
	top.add_theme_constant_override("separation", 8)
	var party_cp := int(GameState.compute_party_combat_power(ids).get("party_cp", 0))
	var name_l := _lbl(tr("DUTY_MEMBERS") % I18n.a([GameState.guild_party_label(pid), ids.size()]), 13 if not _dense else 11, GOLD_BRIGHT)
	name_l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	name_l.custom_minimum_size = Vector2(48, 0)
	name_l.clip_text = true
	name_l.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	top.add_child(name_l)
	var cp_l := _lbl("CP %s" % GameState.format_combat_power(party_cp), 13 if not _dense else 11, GOLD_BRIGHT)
	cp_l.name = "PartyCpLabel"
	cp_l.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	top.add_child(cp_l)
	vb.add_child(top)
	var live := _lbl(_status_text(pid, party), 11 if not _dense else 9, INK)
	live.name = "LiveStatus"
	live.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	live.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	live.clip_text = true
	live.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	vb.add_child(live)

	if expedition:
		vb.add_child(_lbl(tr("DUTY_THE_LORD_LEADS_THIS_PARTY_GIVE"), 10 if not _dense else 9, INK_DIM))
		return card

	var row := HBoxContainer.new()
	row.name = "DutyControls"
	row.add_theme_constant_override("separation", 6)
	var duty_opt := OptionButton.new()
	duty_opt.name = "DutyOption"
	duty_opt.custom_minimum_size = Vector2(78 if _dense else 92, 24 if _dense else 26)
	duty_opt.add_item(tr("COMMON_STANDBY"))
	duty_opt.set_item_metadata(0, "")
	var current := str(_picked_duty.get(pid, party.get("duty", "")))
	var selected := 0
	for i in DUTIES.size():
		duty_opt.add_item(GameState.duty_label(DUTIES[i]))
		duty_opt.set_item_metadata(i + 1, DUTIES[i])
		if DUTIES[i] == current:
			selected = i + 1
	duty_opt.select(selected)
	duty_opt.disabled = status == "running"
	row.add_child(duty_opt)

	var target_opt := OptionButton.new()
	target_opt.name = "DutyTargetOption"
	target_opt.custom_minimum_size = Vector2(110 if _dense else 150, 24 if _dense else 26)
	target_opt.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	target_opt.disabled = status == "running"
	_fill_targets(target_opt, current, str(_picked_target.get(pid, party.get("duty_target", ""))))
	row.add_child(target_opt)

	duty_opt.item_selected.connect(func(_i: int):
		var duty := str(duty_opt.get_item_metadata(duty_opt.selected))
		_picked_duty[pid] = duty
		_picked_target.erase(pid)
		_fill_targets(target_opt, duty, "")
	)
	target_opt.item_selected.connect(func(_i: int):
		if target_opt.item_count > 0:
			_picked_target[pid] = str(target_opt.get_item_metadata(target_opt.selected))
	)

	var assign_b := _btn(tr("DUTY_ASSIGN"), 72 if _dense else 84)
	assign_b.name = "AssignButton"
	assign_b.disabled = status == "running"
	assign_b.pressed.connect(func(): _on_assign(pid, duty_opt, target_opt))
	row.add_child(assign_b)

	var stop_b := _btn(tr("DUTY_STOP"), 56 if _dense else 64)
	stop_b.name = "StopButton"
	stop_b.disabled = status != "running"
	stop_b.pressed.connect(func(): _on_stop(pid))
	row.add_child(stop_b)

	var repeat_b := _btn(tr("DUTY_REPEAT"), 72 if _dense else 84)
	repeat_b.name = "RepeatButton"
	repeat_b.toggle_mode = true
	repeat_b.set_pressed_no_signal(bool(party.get("duty_repeat", false)))
	repeat_b.disabled = str(party.get("duty", "")) == "" and not bool(party.get("duty_repeat", false))
	repeat_b.toggled.connect(func(on: bool): _on_repeat(pid, on))
	row.add_child(repeat_b)

	if status == "done":
		var result_b := _btn(tr("DUTY_SEE_RESULT"), 72 if _dense else 84)
		result_b.name = "ResultButton"
		result_b.pressed.connect(func(): result_requested.emit(pid))
		row.add_child(result_b)
	vb.add_child(row)
	return card


func _status_text(pid: String, party: Dictionary) -> String:
	if pid == GameState.expedition_party_id:
		if GameState.is_party_training(pid):
			return GameState.party_training_time_text(pid)
		return tr("COMMON_LED_BY_LORD")
	if GameState.is_party_training(pid) and str(party.get("train_status", "")) == "running":
		return GameState.party_training_time_text(pid)
	var status := str(party.get("duty_status", "idle"))
	var duty := str(party.get("duty", ""))
	var repeat := tr("COMMON_REPEAT") if bool(party.get("duty_repeat", false)) else ""
	if status == "running":
		return "%s · %s · %s%s" % I18n.a([
			GameState.duty_label(duty),
			GameState.duty_target_label(party),
			GameState.duty_remaining_text(party).replace(tr("DUTY_LEFT"), ""),
			repeat,
		])
	if status == "done":
		return tr("DUTY_DONE_SEE_RESULT") % I18n.a(repeat)
	if duty == "":
		return tr("COMMON_STANDBY")
	return tr("DUTY_STANDBY") % I18n.a([GameState.duty_label(duty), GameState.duty_target_label(party), repeat])


func _sync_live_labels() -> void:
	if _list == null:
		return
	for card in _list.get_children():
		var pid := str(card.name).trim_prefix("DutyCard_")
		var live := card.find_child("LiveStatus", true, false) as Label
		if live:
			live.text = _status_text(pid, _party(pid))


func _fill_targets(target_opt: OptionButton, duty: String, current: String) -> void:
	target_opt.clear()
	var vid := GameState.current_village_town_id()
	var link := GameState.get_village_boss_link(vid)
	var pick := 0
	match duty:
		"hunt":
			var hid := str(link.get("hunt_id", ""))
			var hunt := GameState.get_hunt_def(hid)
			target_opt.add_item(str(hunt.get("name", tr("COMMON_HUNTING_GROUND"))))
			target_opt.set_item_metadata(0, hid)
		"dungeon":
			var did := str(link.get("dungeon_id", ""))
			var dungeon := GameState.get_dungeon_def(did)
			target_opt.add_item(str(dungeon.get("name", tr("COMMON_DUNGEON"))))
			target_opt.set_item_metadata(0, did)
		"mission":
			var choices: Array = GameState.mission_duty_choices(vid)
			if choices.is_empty():
				target_opt.add_item(tr("DUTY_NO_ACCEPTED_QUEST"))
				target_opt.set_item_metadata(0, "")
			else:
				for i in choices.size():
					var row: Dictionary = choices[i]
					target_opt.add_item(str(row.get("name", "")))
					target_opt.set_item_metadata(i, str(row.get("id", "")))
					if str(row.get("id", "")) == current:
						pick = i
		"train":
			target_opt.add_item(tr("COMMON_TRAINING_GROUND"))
			target_opt.set_item_metadata(0, "training")
		_:
			target_opt.add_item(tr("DUTY_NO_TARGET"))
			target_opt.set_item_metadata(0, "")
	if target_opt.item_count > 0:
		target_opt.select(pick)


func _on_assign(pid: String, duty_opt: OptionButton, target_opt: OptionButton) -> void:
	var duty := str(duty_opt.get_item_metadata(duty_opt.selected))
	var target := ""
	if target_opt.item_count > 0:
		target = str(target_opt.get_item_metadata(target_opt.selected))
	if duty == "mission" and target == "":
		GameState.emit_message(tr("COMMON_YOU_HAVE_NO_ACCEPTED_QUEST_IN"), true)
		return
	var party := _party(pid)
	if str(party.get("duty_status", "")) == "done":
		GameState.ack_party_duty(pid)
	if not GameState.set_party_duty(pid, duty, target):
		refresh()
		return
	_picked_duty.erase(pid)
	_picked_target.erase(pid)
	if duty != "":
		GameState.start_party_duty(pid)
	refresh()


func _on_stop(pid: String) -> void:
	GameState.stop_party_duty(pid)
	refresh()


func _on_repeat(pid: String, on: bool) -> void:
	var party := _party(pid)
	if bool(party.get("duty_repeat", false)) == on:
		return
	GameState.set_party_duty_repeat(pid, on)
	refresh()


func _on_even() -> void:
	GameState.distribute_party_duties_evenly()
	refresh()


func _panel_style(fill: Color, border: Color, pad: float) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = fill
	s.border_color = border
	s.set_border_width_all(2)
	s.set_corner_radius_all(8)
	s.content_margin_left = pad
	s.content_margin_right = pad
	s.content_margin_top = pad
	s.content_margin_bottom = pad
	return s


## Outer frame of a panel, with the outline every menu shares.
func _frame_style(fill: Color, pad: float) -> StyleBoxFlat:
	var s := _panel_style(fill, GOLD, pad)
	UIStyle.outline(s)
	return s


func _lbl(text: String, size_px: int, color: Color) -> Label:
	var l := UIStyle.label(text, size_px, color)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l


func _btn(text: String, width: float) -> Button:
	var b := Button.new()
	b.text = text
	b.focus_mode = Control.FOCUS_NONE
	b.custom_minimum_size = Vector2(width, 24 if _dense else 30)
	UIStyle.apply_button(b)
	return b
