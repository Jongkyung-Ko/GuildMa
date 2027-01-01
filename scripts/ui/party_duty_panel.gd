extends Control
class_name PartyDutyPanel

## Guild menu page: one card per party with its leader, strength and duty,
## and the controls to assign, stop, repeat and read results.

const I18n = preload("res://scripts/core/i18n.gd")

signal closed
signal result_requested(party_id: String)

const NAVY := Color(0.06, 0.07, 0.12, 0.98)
const NAVY_SOFT := Color(0.10, 0.12, 0.20, 0.96)
const GOLD := Color(0.82, 0.68, 0.32)
const GOLD_BRIGHT := Color(1.0, 0.88, 0.45)
const INK := Color(0.97, 0.95, 0.90)
const INK_DIM := Color(0.74, 0.72, 0.66)
const WELL := Color(0.05, 0.06, 0.10, 1.0)
const BLUE := Color(0.12, 0.33, 0.62)
const BLUE_EDGE := Color(0.49, 0.73, 1.0)
const COLUMNS := 2
const FACE_DIR := "res://assets/sprites/characters/party_detail/"
const FACE := {
	"lord": "portrait_lord_aren.png",
	"tank": "portrait_tank_garen.png",
	"dps": "portrait_dps_risa.png",
	"healer": "portrait_healer_seira.png",
	"mage": "portrait_mage_kai.png",
}
## Badge text colour and fill by state.
const BADGE := {
	"lord": [Color(1.0, 0.88, 0.45), Color(0.29, 0.23, 0.09)],
	"running": [Color(0.62, 0.82, 1.0), Color(0.11, 0.23, 0.36)],
	"done": [Color(0.65, 0.91, 0.69), Color(0.12, 0.29, 0.17)],
	"idle": [Color(0.82, 0.80, 0.74), Color(0.20, 0.21, 0.25)],
}
const DUTIES := ["hunt", "mission", "dungeon", "train"]

var _phone: bool = false  ## Short window or phone: everything drawn larger, list scrolls.
var _shell_lock: Vector2 = Vector2.ZERO
var _list: GridContainer
var _signature: String = ""
var _picked_duty: Dictionary = {}
var _picked_target: Dictionary = {}


func _ready() -> void:
	set_anchors_preset(PRESET_TOP_LEFT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	clip_contents = true


func setup() -> void:
	_phone = _is_phone()
	_rebuild()


## A wide PC window (1920x945) is not a phone.
func _is_phone() -> bool:
	var win := get_window()
	return win != null and (win.size.y <= 420 or UIStyle.is_mobile_like())


func _px(v: float) -> float:
	return v * (1.4 if _phone else 1.0)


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
	var phone_now := _is_phone()
	if phone_now != _phone and get_child_count() > 0:
		_phone = phone_now
		_rebuild()


func _party_signature() -> String:
	var parts: PackedStringArray = []
	for pid in GameState.list_guild_party_ids():
		var party := _party(str(pid))
		var ids: Array = party.get("member_ids", []) if typeof(party.get("member_ids", [])) == TYPE_ARRAY else []
		var cp := int(GameState.compute_party_combat_power(ids).get("party_cp", 0))
		parts.append("%s:%s:%s:%s:%s:%s:%s:%s" % [
			pid,
			str(party.get("duty", "")),
			str(party.get("duty_status", "")),
			str(party.get("duty_target", "")),
			str(party.get("duty_repeat", false)),
			str(ids),
			str(cp),
			_state(str(pid), party),
		])
	return "|".join(parts)


func _party(pid: String) -> Dictionary:
	for entry in GameState.guild_party_list:
		if typeof(entry) == TYPE_DICTIONARY and str(entry.get("id", "")) == pid:
			return entry
	return {}


func _rebuild() -> void:
	var keep_scroll := 0
	var old := find_child("DutyScroll", true, false) as ScrollContainer
	if old:
		keep_scroll = old.scroll_vertical
	# Keep the button that emitted the current signal alive until it finishes.
	for c in get_children():
		remove_child(c)
		c.queue_free()
	_signature = _party_signature()
	var root := PanelContainer.new()
	root.name = "DutyRoot"
	root.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	root.add_theme_stylebox_override("panel", _frame_style(NAVY, 10))
	add_child(root)

	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 8)
	root.add_child(col)

	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 8)
	head.add_child(_lbl(tr("COMMON_PARTY_DUTIES"), 17, GOLD_BRIGHT))
	var hint := _lbl(tr("DUTY_SEE_EACH_PARTYS_DUTY_AND_ASSIGN"), 12, INK_DIM)
	hint.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hint.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_trim(hint)
	head.add_child(hint)
	var even_b := _btn(tr("DUTY_SHARE_EVENLY"), 96)
	even_b.name = "DutyEvenButton"
	_paint(even_b, BLUE, BLUE_EDGE)
	even_b.pressed.connect(_on_even)
	head.add_child(even_b)
	var close_b := _btn(tr("COMMON_CLOSE"), 64)
	close_b.pressed.connect(func(): closed.emit())
	head.add_child(close_b)
	col.add_child(head)

	var scroll := ScrollContainer.new()
	scroll.name = "DutyScroll"
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	col.add_child(scroll)
	_list = GridContainer.new()
	_list.name = "DutyPartyList"
	_list.columns = COLUMNS
	_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_list.add_theme_constant_override("h_separation", 10)
	_list.add_theme_constant_override("v_separation", 10)
	var pad := MarginContainer.new()
	pad.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	## Keep the scroll bar off the right-hand cards, but only while it shows.
	var bar := scroll.get_v_scroll_bar()
	bar.visibility_changed.connect(func():
		pad.add_theme_constant_override("margin_right", 6 if bar.visible else 0)
	)
	scroll.add_child(pad)
	pad.add_child(_list)

	for pid in GameState.list_guild_party_ids():
		_list.add_child(_party_card(str(pid)))
	_sync_live_labels()
	if _shell_lock != Vector2.ZERO:
		custom_minimum_size = _shell_lock
		size = _shell_lock
	if keep_scroll > 0:
		_restore_scroll.call_deferred(scroll, keep_scroll)


func _restore_scroll(scroll: ScrollContainer, value: int) -> void:
	await get_tree().process_frame
	if is_instance_valid(scroll):
		scroll.scroll_vertical = value


## "lord", "running", "done" or "idle"; training and mining count as running.
func _state(pid: String, party: Dictionary) -> String:
	if GameState.is_party_training(pid) or GameState.is_mine_party(pid):
		return "running"
	if pid == GameState.expedition_party_id:
		return "lord"
	var status := str(party.get("duty_status", "idle"))
	return status if status in ["running", "done"] else "idle"


func _party_card(pid: String) -> Control:
	var party := _party(pid)
	var ids: Array = party.get("member_ids", []) if typeof(party.get("member_ids", [])) == TYPE_ARRAY else []
	var state := _state(pid, party)
	var card := PanelContainer.new()
	card.name = "DutyCard_%s" % pid
	card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var frame := _frame_style(NAVY_SOFT, 9)
	if state == "done":
		frame.border_color = GOLD_BRIGHT
	card.add_theme_stylebox_override("panel", frame)
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 7)
	card.add_child(vb)
	vb.add_child(_party_header(pid, ids, state))
	vb.add_child(_duty_well(pid, state))
	if pid != GameState.expedition_party_id:
		vb.add_child(_controls(pid, party))
	return card


func _party_header(pid: String, ids: Array, state: String) -> Control:
	var power: Dictionary = GameState.compute_party_combat_power(ids)
	var leader: Dictionary = GameState.get_member_by_id(str(ids[0])) if not ids.is_empty() else {}
	var levels := 0
	for mid in ids:
		levels += int(GameState.get_member_by_id(str(mid)).get("level", 1))

	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	var face := _face(leader, 108)
	face.name = "LeaderFace"
	row.add_child(face)
	if not leader.is_empty():
		var tag := _lbl(tr("DUTY_LEADER"), 11, GOLD_BRIGHT)
		tag.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		var tag_bg := StyleBoxFlat.new()
		tag_bg.bg_color = Color(0.04, 0.05, 0.08, 0.82)
		tag.add_theme_stylebox_override("normal", tag_bg)
		tag.size_flags_vertical = Control.SIZE_SHRINK_END
		face.add_child(tag)

	var info := VBoxContainer.new()
	info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	info.add_theme_constant_override("separation", 1)
	row.add_child(info)

	var top := HBoxContainer.new()
	var name_l := _lbl(GameState.guild_party_label(pid), 16, GOLD_BRIGHT)
	name_l.name = "PartyName"
	name_l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_trim(name_l)
	top.add_child(name_l)
	top.add_child(_badge(state))
	info.add_child(top)

	var mid_row := HBoxContainer.new()
	var who := tr("GUILD_NO_MEMBERS_IN_THIS_PARTY")
	if not leader.is_empty():
		who = "%s · %s · Lv.%d" % [I18n.t(str(leader.get("name", ""))), UIStyle.job_name(str(leader.get("job", ""))), int(leader.get("level", 1))]
	var who_l := _lbl(who, 13, INK)
	who_l.name = "LeaderName"
	who_l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	who_l.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_trim(who_l)
	mid_row.add_child(who_l)
	var cp_l := _lbl("CP %s" % GameState.format_combat_power(int(power.get("party_cp", 0))), 20, GOLD_BRIGHT)
	cp_l.name = "PartyCpLabel"
	mid_row.add_child(cp_l)
	info.add_child(mid_row)

	var gap := Control.new()
	gap.size_flags_vertical = Control.SIZE_EXPAND_FILL
	gap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	info.add_child(gap)

	var low := HBoxContainer.new()
	low.add_theme_constant_override("separation", 4)
	for i in range(1, GameState.PARTY_SIZE_MAX):
		low.add_child(_face(GameState.get_member_by_id(str(ids[i])) if i < ids.size() else {}, 36))
	var facts := VBoxContainer.new()
	facts.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	facts.size_flags_vertical = Control.SIZE_SHRINK_END
	facts.add_theme_constant_override("separation", 0)
	var count := tr("GUILD_MEMBERS") % [ids.size(), GameState.PARTY_SIZE_MAX]
	if not ids.is_empty():
		count += " · " + tr("GUILD_AVG_LV") % ("%.1f" % (float(levels) / float(ids.size())))
	for text in [count, tr("DUTY_COMBO_BONUS") % int(power.get("bonus_percent", 0))]:
		var l := _lbl(text, 11, INK_DIM)
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		_trim(l)
		facts.add_child(l)
	low.add_child(facts)
	info.add_child(low)
	return row


## What the party is doing now, filled in by _sync_live_labels.
func _duty_well(pid: String, state: String) -> Control:
	var well := PanelContainer.new()
	well.name = "DutyWell"
	var sb := StyleBoxFlat.new()
	sb.bg_color = WELL
	sb.set_corner_radius_all(5)
	sb.content_margin_left = 10
	sb.content_margin_right = 10
	sb.content_margin_top = 4
	sb.content_margin_bottom = 5
	well.add_theme_stylebox_override("panel", sb)
	well.custom_minimum_size.y = _px(54)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	well.add_child(row)
	var col := VBoxContainer.new()
	col.alignment = BoxContainer.ALIGNMENT_CENTER
	col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	col.add_theme_constant_override("separation", 3)
	row.add_child(col)
	var title := _lbl("", 14, INK)
	title.name = "DutyTitle"
	_trim(title)
	col.add_child(title)
	var live := _lbl("", 12, INK_DIM)
	live.name = "LiveStatus"
	_trim(live)
	if state == "running":
		live.add_theme_color_override("font_color", BADGE["running"][0])
		var bar := ProgressBar.new()
		bar.name = "DutyProgress"
		bar.show_percentage = false
		bar.max_value = 1.0
		bar.step = 0.001
		bar.custom_minimum_size.y = _px(7)
		bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var bg := StyleBoxFlat.new()
		bg.bg_color = Color(0.16, 0.19, 0.27)
		bg.set_corner_radius_all(4)
		var fill := bg.duplicate() as StyleBoxFlat
		fill.bg_color = Color(0.35, 0.63, 0.90)
		bar.add_theme_stylebox_override("background", bg)
		bar.add_theme_stylebox_override("fill", fill)
		## Title and time share a line above the bar.
		col.remove_child(title)
		var line := HBoxContainer.new()
		line.add_theme_constant_override("separation", 8)
		title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		title.size_flags_stretch_ratio = 1.4
		live.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		live.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		line.add_child(title)
		line.add_child(live)
		col.add_child(line)
		col.add_child(bar)
	else:
		if state == "done":
			live.add_theme_color_override("font_color", BADGE["done"][0])
		elif state == "lord":
			live.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			live.clip_text = false
			live.text_overrun_behavior = TextServer.OVERRUN_NO_TRIMMING
			well.size_flags_vertical = Control.SIZE_EXPAND_FILL
		col.add_child(live)
	if state == "done":
		var result_b := _btn(tr("DUTY_SEE_RESULT"), 84)
		result_b.name = "ResultButton"
		result_b.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		_paint(result_b, Color(0.54, 0.42, 0.12), GOLD_BRIGHT)
		result_b.pressed.connect(func(): result_requested.emit(pid))
		row.add_child(result_b)
	return well


func _controls(pid: String, party: Dictionary) -> Control:
	var status := str(party.get("duty_status", "idle"))
	var row := HBoxContainer.new()
	row.name = "DutyControls"
	row.add_theme_constant_override("separation", 6)
	var duty_opt := OptionButton.new()
	duty_opt.name = "DutyOption"
	_style_option(duty_opt, 80)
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
	_style_option(target_opt, 90)
	target_opt.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	target_opt.clip_text = true
	target_opt.disabled = status == "running"
	_fill_targets(target_opt, current, str(_picked_target.get(pid, party.get("duty_target", ""))))
	row.add_child(target_opt)

	duty_opt.item_selected.connect(func(_i: int):
		var duty := str(duty_opt.get_item_metadata(duty_opt.selected))
		_picked_duty[pid] = duty
		_picked_target.erase(pid)
		_fill_targets(target_opt, duty, "")
		_sync_live_labels()
	)
	target_opt.item_selected.connect(func(_i: int):
		if target_opt.item_count > 0:
			_picked_target[pid] = str(target_opt.get_item_metadata(target_opt.selected))
	)

	var assign_b := _btn(tr("DUTY_ASSIGN"), 80)
	assign_b.name = "AssignButton"
	assign_b.disabled = status == "running"
	assign_b.pressed.connect(func(): _on_assign(pid, duty_opt, target_opt))
	row.add_child(assign_b)

	var stop_b := _btn(tr("DUTY_STOP"), 50)
	stop_b.name = "StopButton"
	stop_b.disabled = status != "running"
	stop_b.pressed.connect(func(): _on_stop(pid))
	row.add_child(stop_b)

	var repeat_b := _btn(tr("DUTY_REPEAT"), 80)
	repeat_b.name = "RepeatButton"
	repeat_b.toggle_mode = true
	repeat_b.set_pressed_no_signal(bool(party.get("duty_repeat", false)))
	repeat_b.disabled = str(party.get("duty", "")) == "" and not bool(party.get("duty_repeat", false))
	repeat_b.toggled.connect(func(on: bool): _on_repeat(pid, on))
	row.add_child(repeat_b)
	return row


func _badge(state: String) -> Control:
	var text := tr("COMMON_STANDBY")
	match state:
		"lord":
			text = tr("COMMON_LED_BY_LORD")
		"running":
			text = tr("COMMON_IN_PROGRESS")
		"done":
			text = tr("DUTY_BADGE_DONE")
	var l := _lbl(text, 11, BADGE[state][0])
	l.name = "StateBadge"
	l.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var sb := StyleBoxFlat.new()
	sb.bg_color = BADGE[state][1]
	sb.set_corner_radius_all(9)
	sb.content_margin_left = 9
	sb.content_margin_right = 9
	l.add_theme_stylebox_override("normal", sb)
	return l


## Square portrait in a thin frame; an empty dictionary draws an open slot.
func _face(member: Dictionary, px: float) -> PanelContainer:
	var box := PanelContainer.new()
	box.custom_minimum_size = Vector2(_px(px), _px(px))
	box.size_flags_vertical = Control.SIZE_SHRINK_END
	box.mouse_filter = Control.MOUSE_FILTER_PASS
	var sb := StyleBoxFlat.new()
	sb.bg_color = WELL
	sb.border_color = GOLD if not member.is_empty() else Color(0.42, 0.39, 0.31, 0.7)
	var edge := 2 if px > 60.0 else 1
	sb.set_border_width_all(edge)
	sb.set_corner_radius_all(4)
	sb.set_content_margin_all(edge)
	box.add_theme_stylebox_override("panel", sb)
	if member.is_empty():
		return box
	box.tooltip_text = "%s · Lv.%d" % [I18n.t(str(member.get("name", ""))), int(member.get("level", 1))]
	var pic := TextureRect.new()
	pic.texture = _portrait(member)
	pic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	pic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	pic.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	pic.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_child(pic)
	return box


func _portrait(member: Dictionary) -> Texture2D:
	var custom := str(member.get("portrait", ""))
	if custom != "" and ResourceLoader.exists(custom):
		return load(custom)
	var path := FACE_DIR + str(FACE.get(str(member.get("job", "")), FACE["lord"]))
	if not ResourceLoader.exists(path):
		return null
	## The lead portraits carry white strips inside their left and top edges.
	var art := load(path) as Texture2D
	var cut := AtlasTexture.new()
	cut.atlas = art
	cut.region = Rect2(Vector2(0.135, 0.045) * art.get_size(), Vector2(0.86, 0.86) * art.get_size())
	return cut


func _duty_title(pid: String, party: Dictionary, state: String) -> String:
	if GameState.is_mine_party(pid):
		return tr("GAME_MINING")
	if str(party.get("train_status", "")) == "running":
		return "%s · %s" % [GameState.duty_label("train"), tr("COMMON_TRAINING_GROUND")]
	if state == "lord":
		return tr("GAME_EXPEDITION_LED_BY_THE_LORD")
	var duty := str(party.get("duty", ""))
	if duty == "":
		return tr("DUTY_NONE")
	var text := "%s · %s" % I18n.a([GameState.duty_label(duty), GameState.duty_target_label(party)])
	return text + (tr("COMMON_REPEAT") if bool(party.get("duty_repeat", false)) else "")


func _status_text(pid: String, party: Dictionary, state: String) -> String:
	if GameState.is_mine_party(pid):
		return tr("COMMON_IN_PROGRESS")
	if str(party.get("train_status", "")) == "running":
		return tr("GAME_LEFT") % GameState._format_game_minutes(GameState.party_training_left_min(pid))
	match state:
		"lord":
			return tr("DUTY_THE_LORD_LEADS_THIS_PARTY_GIVE")
		"running":
			return GameState.duty_remaining_text(party)
		"done":
			return tr("DUTY_FINISHED")
	return _estimate_text(pid, str(_picked_duty.get(pid, party.get("duty", ""))))


## Time and cost of the duty now chosen in the card, before it is assigned.
func _estimate_text(pid: String, duty: String) -> String:
	if duty == "":
		return ""  ## The badge already says standby.
	if GameState.get_guild_party(pid).size() < GameState.PARTY_DUTY_MIN:
		return tr("GAME_A_DELEGATED_DUTY_NEEDS_AT_LEAST") % GameState.PARTY_DUTY_MIN
	var blocked: String = GameState.training_block_reason(pid) if duty == "train" else ""
	if blocked != "":
		return blocked
	var parts: PackedStringArray = [GameState.duty_label(duty), GameState._format_game_minutes(GameState.party_duty_minutes(duty))]
	var gold: int = GameState.party_duty_gold(pid, duty)
	if gold > 0:
		parts.append(tr("DUTY_GOLD") % str(gold))
	return " · ".join(parts)


func _progress(pid: String, party: Dictionary) -> float:
	if str(party.get("train_status", "")) == "running":
		return float(GameState.party_training_elapsed_min(pid)) / maxf(1.0, float(GameState.party_training_total_min(pid)))
	if str(party.get("duty_status", "")) != "running":
		return 0.0
	return 1.0 - float(party.get("duty_left_min", 0)) / maxf(1.0, float(party.get("duty_total_min", 1)))


func _sync_live_labels() -> void:
	if _list == null:
		return
	for card in _list.get_children():
		var pid := str(card.name).trim_prefix("DutyCard_")
		var party := _party(pid)
		var state := _state(pid, party)
		(card.find_child("DutyTitle", true, false) as Label).text = _duty_title(pid, party, state)
		var live := card.find_child("LiveStatus", true, false) as Label
		live.text = _status_text(pid, party, state)
		live.visible = live.text != ""
		var bar := card.find_child("DutyProgress", true, false) as ProgressBar
		if bar:
			bar.value = clampf(_progress(pid, party), 0.0, 1.0)
			bar.visible = not GameState.is_mine_party(pid)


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
	var l := UIStyle.label(text, int(_px(size_px)), color)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l


func _trim(l: Label) -> void:
	l.clip_text = true
	l.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS


func _btn(text: String, width: float) -> Button:
	var b := Button.new()
	b.text = text
	b.focus_mode = Control.FOCUS_NONE
	b.custom_minimum_size = Vector2(_px(width), _px(32))
	UIStyle.apply_button(b)
	b.add_theme_font_size_override("font_size", int(_px(13)))
	for state in ["normal", "hover", "pressed", "disabled"]:
		var sb := b.get_theme_stylebox(state).duplicate() as StyleBoxFlat
		sb.content_margin_left = 8
		sb.content_margin_right = 8
		sb.content_margin_top = 2
		sb.content_margin_bottom = 2
		b.add_theme_stylebox_override(state, sb)
	return b


func _paint(b: Button, fill: Color, edge: Color) -> void:
	for state in ["normal", "hover", "pressed"]:
		var sb := b.get_theme_stylebox(state).duplicate() as StyleBoxFlat
		sb.bg_color = fill.lightened(0.15) if state == "hover" else (fill.darkened(0.2) if state == "pressed" else fill)
		sb.border_color = edge
		b.add_theme_stylebox_override(state, sb)
	for key in ["font_color", "font_hover_color", "font_pressed_color"]:
		b.add_theme_color_override(key, Color.WHITE)


func _style_option(o: OptionButton, width: float) -> void:
	o.focus_mode = Control.FOCUS_NONE
	o.custom_minimum_size = Vector2(_px(width), _px(32))
	o.add_theme_font_size_override("font_size", int(_px(13)))
	o.get_popup().add_theme_font_size_override("font_size", int(_px(14)))
	var boxes := {
		"normal": UIStyle.button_normal(), "hover": UIStyle.button_hover(),
		"pressed": UIStyle.button_pressed(), "disabled": UIStyle.button_disabled(),
	}
	for state in boxes:
		var sb: StyleBoxFlat = boxes[state]
		sb.content_margin_left = 8
		sb.content_margin_right = 6
		sb.content_margin_top = 2
		sb.content_margin_bottom = 2
		o.add_theme_stylebox_override(state, sb)
