extends PartyMemberInfoPanel

## Guild menu member browser: sortable, filterable roster and compact member details.

const LordSkillsScript = preload("res://scripts/core/lord_skills.gd")
const CARD_BG := Color("1c2236")
const CARD_BORDER := Color("655735")
const GREEN := Color("b9d5b0")

var _sort_by := "default"
var _sort_desc := true
var _job_filter := ""
var _show_animation := false
var _reset_list_scroll := false
var _resize_pending := false
var _demo_view: VBoxContainer
var _skill_cards: Dictionary = {}
var _dismiss_notice := ""


func setup(member_id: String = "") -> void:
	_dismiss_notice = ""
	_job_filter = ""
	_show_animation = false
	_reset_list_scroll = true
	super.setup(member_id)


func _refresh_dense() -> void:
	if is_inside_tree():
		var win := get_window()
		if win != null:
			var wsz: Vector2i = win.size
			if wsz.x >= 8 and wsz.y >= 8:
				_dense = wsz.y <= 480 or float(wsz.x) / float(wsz.y) >= 2.0
				return
	super._refresh_dense()


func _notification(what: int) -> void:
	if what == NOTIFICATION_RESIZED:
		var was_dense := _dense
		_refresh_dense()
		if was_dense != _dense and is_instance_valid(_root):
			if not _resize_pending:
				_resize_pending = true
				call_deferred("_rebuild_after_resize")
		else:
			call_deferred("_apply_size_targets")


func _rebuild_after_resize() -> void:
	_resize_pending = false
	if is_inside_tree():
		_rebuild()


func _v(pc: float, mobile: float) -> float:
	return mobile if _dense else pc


func _style(bg: Color = CARD_BG, border: Color = CARD_BORDER, width: int = 1, px: float = 6.0, py: float = 3.0) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.set_border_width_all(width)
	sb.set_corner_radius_all(5)
	sb.content_margin_left = px
	sb.content_margin_right = px
	sb.content_margin_top = py
	sb.content_margin_bottom = py
	return sb


## The list and detail frames, with the outline every menu shares.
func _frame_style(px: float, py: float) -> StyleBoxFlat:
	var sb := _style(Color("121729"), GOLD, 1, px, py)
	UIStyle.outline(sb)
	return sb


func _panel(bg: Color = CARD_BG, border: Color = CARD_BORDER, width: int = 1, px: float = 6.0, py: float = 3.0) -> PanelContainer:
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", _style(bg, border, width, px, py))
	return p


func _box(vertical: bool = true, gap: int = 4) -> BoxContainer:
	var b: BoxContainer
	if vertical:
		b = VBoxContainer.new()
	else:
		b = HBoxContainer.new()
	b.add_theme_constant_override("separation", gap)
	b.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return b


func _text(value: String, pc: int = 13, mobile: int = 17, color: Color = INK, bold: bool = false) -> Label:
	var l := Label.new()
	l.text = value
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	l.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var fs := _fs(pc, mobile)
	l.add_theme_font_size_override("font_size", fs)
	l.add_theme_color_override("font_color", color)
	l.add_theme_constant_override("line_spacing", 0)
	if UIStyle.ui_font != null:
		var font: Font = UIStyle.ui_font
		if bold and UIStyle.ui_font_bold != null:
			font = UIStyle.ui_font_bold
		l.add_theme_font_override("font", font)
	return l


func _single(l: Label, expand: bool = true) -> Label:
	l.clip_text = true
	l.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	if expand:
		l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	l.tooltip_text = l.text
	return l


func _spacer() -> Control:
	var c := Control.new()
	c.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return c


func _button(value: String, action: Callable, active: bool = false, pc: int = 13, mobile: int = 17) -> Button:
	var b := Button.new()
	b.text = value
	b.focus_mode = Control.FOCUS_NONE
	b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	b.custom_minimum_size = Vector2(0, _v(29, 32))
	var px := _v(10, 10)
	var normal := _style(Color("70572b") if active else Color("1c2133"), GOLD_BRIGHT if active else Color("786638"), 1, px, 1)
	var hover := _style(Color("70572b") if active else Color("30344a"), GOLD_BRIGHT, 1, px, 1)
	var pressed := _style(Color("70572b"), GOLD_BRIGHT, 1, px, 1)
	b.add_theme_stylebox_override("normal", normal)
	b.add_theme_stylebox_override("hover", hover)
	b.add_theme_stylebox_override("pressed", pressed)
	b.add_theme_stylebox_override("disabled", normal)
	b.add_theme_font_size_override("font_size", _fs(pc, mobile))
	b.add_theme_color_override("font_color", Color("fff4ce") if active else INK)
	b.add_theme_color_override("font_hover_color", GOLD_BRIGHT)
	b.add_theme_color_override("font_pressed_color", Color.WHITE)
	if UIStyle.ui_font != null:
		b.add_theme_font_override("font", UIStyle.ui_font_bold if active and UIStyle.ui_font_bold != null else UIStyle.ui_font)
	b.pressed.connect(_click_sound)
	b.pressed.connect(action)
	return b


func _click_sound() -> void:
	var audio := get_node_or_null("/root/AudioManager")
	if audio and audio.has_method("play_ui_click"):
		audio.play_ui_click()


func _ignore_mouse(n: Node) -> void:
	for c in n.get_children():
		if c is Control:
			(c as Control).mouse_filter = Control.MOUSE_FILTER_IGNORE
		_ignore_mouse(c)


func _clickable(p: PanelContainer, content: Control, action: Callable, tip: String = "") -> Button:
	p.add_child(content)
	_ignore_mouse(content)
	content.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var b := Button.new()
	b.flat = true
	b.focus_mode = Control.FOCUS_NONE
	b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	b.mouse_filter = Control.MOUSE_FILTER_PASS
	b.tooltip_text = tip
	for state in ["normal", "hover", "pressed", "focus", "disabled"]:
		b.add_theme_stylebox_override(state, StyleBoxEmpty.new())
	var hover := _style(Color(1, 0.9, 0.5, 0.08), Color(1, 0.88, 0.45, 0.65), 1, 0, 0)
	b.add_theme_stylebox_override("hover", hover)
	b.pressed.connect(_click_sound)
	b.pressed.connect(action)
	p.add_child(b)
	return b


func _num(value: float) -> String:
	if is_equal_approx(value, roundf(value)):
		return _integer(int(roundf(value)))
	return str(snappedf(value, 0.01))


func _integer(value: int) -> String:
	var s := str(absi(value))
	var out := ""
	while s.length() > 3:
		out = "," + s.substr(s.length() - 3) + out
		s = s.substr(0, s.length() - 3)
	return ("-" if value < 0 else "") + s + out


func _all_members() -> Array:
	var out: Array = []
	for m in _roster():
		if typeof(m) == TYPE_DICTIONARY and str(m.get("id", "")) != "":
			out.append(m)
	return out


func _visible_members() -> Array:
	var entries: Array = []
	var index := 0
	for m in _all_members():
		index += 1
		if _job_filter != "" and str(m.get("job", "")) != _job_filter:
			continue
		var value := 0
		if _sort_by == "level":
			value = int(m.get("level", 1))
		elif _sort_by == "cp":
			value = int(GameState.get_member_combat_power_value(m))
		entries.append({"member": m, "value": value, "index": index})
	if _sort_by != "default":
		entries.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
			if int(a["value"]) == int(b["value"]):
				return int(a["index"]) < int(b["index"])
			if _sort_desc:
				return int(a["value"]) > int(b["value"])
			return int(a["value"]) < int(b["value"])
		)
	var out: Array = []
	for e in entries:
		out.append(e["member"])
	return out


func _set_sort(key: String) -> void:
	if key == _sort_by and key != "default":
		_sort_desc = not _sort_desc
	else:
		_sort_by = key
		_sort_desc = true
	_reset_list_scroll = true
	call_deferred("_rebuild")


func _set_job_filter(job: String) -> void:
	_job_filter = job
	var visible_members := _visible_members()
	var found := false
	for m in visible_members:
		if str(m.get("id", "")) == _focus_id:
			found = true
			break
	if not found:
		_show_animation = false
		_selected_skill = ""
		if visible_members.is_empty():
			_focus_id = ""
		else:
			_focus_id = str(visible_members[0].get("id", ""))
			GameState.select_guild_member(_focus_id)
	_reset_list_scroll = true
	call_deferred("_rebuild")


func _select_member(member_id: String) -> void:
	if member_id == "" or _lookup_member(member_id).is_empty():
		return
	var m := _lookup_member(member_id)
	if _job_filter != "" and str(m.get("job", "")) != _job_filter:
		_job_filter = ""
	if member_id == _focus_id:
		return
	_focus_id = member_id
	_dismiss_notice = ""
	GameState.select_guild_member(member_id)
	_selected_skill = ""
	_rebuild()


func _rebuild() -> void:
	_refresh_dense()
	var previous_scroll := 0
	if is_instance_valid(_cards_row) and _cards_row.get_parent() is ScrollContainer:
		previous_scroll = (_cards_row.get_parent() as ScrollContainer).scroll_vertical
	if _reset_list_scroll:
		previous_scroll = 0
		_reset_list_scroll = false
	for c in get_children():
		remove_child(c)
		c.queue_free()
	_equip_picker = null
	_card_buttons.clear()
	_skill_cards.clear()
	_demo_sprite = null
	_demo_fx = null
	_demo_timer = null
	_demo_wrap = null
	_demo_host = null
	_demo_view = null

	var gap := int(_v(8, 9))
	_root = HBoxContainer.new()
	_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_root.add_theme_constant_override("separation", gap)
	add_child(_root)

	_list_host = VBoxContainer.new()
	_list_host.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_list_host.size_flags_stretch_ratio = 0.53 if _dense else 0.585
	_root.add_child(_list_host)
	var list_panel := _framed_panel(false)
	list_panel.add_theme_stylebox_override("panel", _frame_style(_v(11, 11), _v(10, 9)))
	list_panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_list_host.add_child(list_panel)
	var list_vb := _box(true, int(_v(8, 8)))
	list_panel.add_child(list_vb)

	var members := _visible_members()
	var head := _box(false, 7)
	list_vb.add_child(head)
	head.add_child(_text(tr("COMMON_MEMBER_LIST"), 17, 20, GOLD_BRIGHT, true))
	var count := _text(tr("MEMBER_TEXT") % [members.size(), _all_members().size()], 12, 16, INK_DIM)
	count.name = "MemberCount"
	head.add_child(count)
	if _dismiss_notice != "":
		var notice := _single(_text(_dismiss_notice, 13, 17, Color(0.55, 0.95, 0.62)))
		notice.name = "DismissNotice"
		notice.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
		head.add_child(notice)
	else:
		head.add_child(_spacer())
	head.add_child(_text(tr("COMMON_SORT"), 12, 16, INK_DIM))
	var sorts := _box(false, 4)
	head.add_child(sorts)
	for pair in [["default", tr("MEMBER_DEFAULT")], ["level", tr("COMMON_LEVEL")], ["cp", "CP"]]:
		var key := str(pair[0])
		var caption := str(pair[1])
		var active := _sort_by == key
		if active and key != "default":
			caption += " ▼" if _sort_desc else " ▲"
		var b := _button(caption, func(): _set_sort(key), active)
		b.name = "Sort_" + key
		if key == "level" or key == "cp":
			b.tooltip_text = tr("MEMBER_SORT_BY_TAP_AGAIN_TO_FLIP") % I18n.a(str(pair[1]))
		sorts.add_child(b)

	var filters := _box(false, int(_v(6, 6)))
	list_vb.add_child(filters)
	var jobs: Array = ["", "lord", "tank", "dps", "healer", "mage"]
	for m in _all_members():
		var job := str(m.get("job", ""))
		if job != "" and not jobs.has(job):
			jobs.append(job)
	for raw_job in jobs:
		var job := str(raw_job)
		var b := _button(tr("COMMON_ALL_2") if job == "" else UIStyle.job_name(job), func(): _set_job_filter(job), _job_filter == job)
		b.name = "Filter_" + ("all" if job == "" else job)
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		filters.add_child(b)

	var cards_scroll := ScrollContainer.new()
	cards_scroll.name = "MemberScroll"
	cards_scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	cards_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	cards_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	cards_scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
	cards_scroll.clip_contents = true
	list_vb.add_child(cards_scroll)

	_cards_row = GridContainer.new()
	_cards_row.name = "MemberCards"
	_cards_row.columns = 3 if _dense else 5
	_cards_row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_cards_row.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	var sep := int(_v(7, 6))
	_cards_row.add_theme_constant_override("h_separation", sep)
	_cards_row.add_theme_constant_override("v_separation", sep)
	cards_scroll.add_child(_cards_row)
	_populate_cards()
	cards_scroll.resized.connect(_fit_member_card_grid)

	_detail_host = VBoxContainer.new()
	_detail_host.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_detail_host.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_detail_host.size_flags_stretch_ratio = 0.47 if _dense else 0.415
	_root.add_child(_detail_host)
	_detail_panel = _framed_panel(true)
	_detail_panel.add_theme_stylebox_override("panel", _frame_style(_v(11, 11), _v(10, 6)))
	_detail_panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_detail_host.add_child(_detail_panel)

	_detail_scroll = ScrollContainer.new()
	_detail_scroll.name = "DetailScroll"
	_detail_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_detail_scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
	_detail_panel.add_child(_detail_scroll)
	var body := _box(true, int(_v(7, 5)))
	body.name = "DetailScrollBody"
	body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_detail_scroll.add_child(body)
	_populate_detail(body as VBoxContainer)

	if not _lookup_member(_focus_id).is_empty():
		_build_animation_view()
	_update_animation_visibility()
	call_deferred("_apply_size_targets")
	if previous_scroll > 0:
		_restore_scroll(cards_scroll, previous_scroll)


func _restore_scroll(scroll: ScrollContainer, value: int) -> void:
	await get_tree().process_frame
	await get_tree().process_frame
	if is_instance_valid(scroll):
		scroll.scroll_vertical = value


func _populate_cards() -> void:
	for c in _cards_row.get_children():
		_cards_row.remove_child(c)
		c.queue_free()
	_card_buttons.clear()
	var members := _visible_members()
	if members.is_empty():
		_cards_row.add_child(_text(tr("MEMBER_NO_MEMBERS_MATCH"), 14, 18, INK_DIM))
		return
	for m in members:
		var mid := str(m.get("id", ""))
		var card := _make_member_card(m, mid == _focus_id)
		_cards_row.add_child(card)
		_card_buttons[mid] = card


func _make_member_card(m: Dictionary, selected: bool) -> PanelContainer:
	var mid := str(m.get("id", ""))
	var job := str(m.get("job", ""))
	var card := _panel(Color("302e2c") if selected else Color("171c2e"), GOLD_BRIGHT if selected else Color("94804d"), 2 if selected else 1, _v(4, 4), _v(4, 3))
	card.name = "Member_" + mid
	card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	card.size_flags_vertical = Control.SIZE_FILL

	var portrait := TextureRect.new()
	portrait.name = "CardPortrait"
	portrait.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	portrait.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	portrait.texture = _party_portrait(job, m)
	portrait.mouse_filter = Control.MOUSE_FILTER_IGNORE

	var level := "Lv.%d" % int(m.get("level", 1))
	var cp := "CP %s" % GameState.format_combat_power(GameState.get_member_combat_power_value(m))
	var portrait_host := Control.new()
	portrait_host.clip_contents = true
	portrait_host.mouse_filter = Control.MOUSE_FILTER_IGNORE
	portrait.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	portrait_host.add_child(portrait)
	portrait.set_meta("original_texture", portrait.texture)
	portrait.resized.connect(func(): _crop_card_portrait(portrait))

	var content: BoxContainer
	if _dense:
		content = _box(false, 9)
		portrait_host.custom_minimum_size = Vector2(70, 0)
		portrait_host.size_flags_vertical = Control.SIZE_EXPAND_FILL
		content.add_child(portrait_host)
		var info := _box(true, -4)
		info.alignment = BoxContainer.ALIGNMENT_CENTER
		info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		content.add_child(info)
		info.add_child(_single(_text(str(m.get("name", "")), 13, 18, INK, true)))
		info.add_child(_single(_text("%s %s" % I18n.a([UIStyle.job_name(job), level]), 12, 16, INK_DIM)))
		info.add_child(_single(_text(cp, 12, 16, GOLD_BRIGHT)))
	else:
		content = _box(true, 2)
		portrait_host.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		portrait_host.size_flags_vertical = Control.SIZE_EXPAND_FILL
		content.add_child(portrait_host)
		var name_row := _box(false, 3)
		name_row.add_child(_single(_text(str(m.get("name", "")), 12, 17, INK, true)))
		name_row.add_child(_text(level, 11, 16, INK_DIM))
		content.add_child(name_row)
		var meta := _box(false, 3)
		meta.add_child(_single(_text(UIStyle.job_name(job), 11, 16, INK_DIM)))
		meta.add_child(_text(cp, 11, 16, GOLD_BRIGHT))
		content.add_child(meta)
	_clickable(card, content, func(): call_deferred("_select_member", mid), "%s · %s · %s · %s" % I18n.a([str(m.get("name", "")), UIStyle.job_name(job), level, cp]))
	return card


func _crop_card_portrait(portrait: TextureRect) -> void:
	## Crop the source region itself so covered portraits stay above the name rows.
	var original := portrait.get_meta("original_texture") as Texture2D
	if original == null or portrait.size.x <= 1.0 or portrait.size.y <= 1.0:
		return
	var ts := original.get_size()
	if ts.x <= 0.0 or ts.y <= 0.0:
		return
	var target_ratio := portrait.size.x / portrait.size.y
	var region := Rect2(Vector2.ZERO, ts)
	if ts.x / ts.y > target_ratio:
		region.size.x = ts.y * target_ratio
		region.position.x = (ts.x - region.size.x) * 0.5
	else:
		region.size.y = ts.x / target_ratio
		region.position.y = (ts.y - region.size.y) * (0.5 if _dense else 0.18)
	var atlas := AtlasTexture.new()
	atlas.atlas = original
	atlas.region = region
	portrait.stretch_mode = TextureRect.STRETCH_SCALE
	portrait.texture = atlas


func _fit_member_card_grid() -> void:
	if not is_instance_valid(_cards_row):
		return
	var scroll := _cards_row.get_parent() as ScrollContainer
	if scroll == null or scroll.size.x < 40 or scroll.size.y < 40:
		return
	var cols := _cards_row.columns
	var rows := 6 if _dense else 4
	var sep := int(_v(7, 6))
	# Derive width from the outer panel, independent of the grid's minimum size.
	var ratio := _list_host.size_flags_stretch_ratio
	var total_ratio := ratio + _detail_host.size_flags_stretch_ratio
	var outer_gap := float(_root.get_theme_constant("separation"))
	var list_w := (size.x - outer_gap) * ratio / total_ratio
	var avail_w := list_w - 2.0 * _v(11, 11)
	var needs_scroll := _card_buttons.size() > cols * rows
	if needs_scroll:
		avail_w -= scroll.get_v_scroll_bar().get_combined_minimum_size().x
	var col_w := floorf((avail_w - float(sep * (cols - 1))) / float(cols))
	var row_h := floorf((scroll.size.y - float(sep * (rows - 1))) / float(rows))
	row_h = maxf(row_h, _v(90, 60))
	for card in _card_buttons.values():
		var target := Vector2(maxf(col_w, 1.0), row_h)
		if (card as Control).custom_minimum_size != target:
			(card as Control).custom_minimum_size = target


func _apply_size_targets() -> void:
	if not is_inside_tree():
		return
	var was_dense := _dense
	_refresh_dense()
	if was_dense != _dense and is_instance_valid(_root):
		if not _resize_pending:
			_resize_pending = true
			call_deferred("_rebuild_after_resize")
		return
	_fit_member_card_grid()
	if is_instance_valid(_demo_host) and _show_animation:
		_refit_demo_sprites()


func _actions() -> HBoxContainer:
	var actions := HBoxContainer.new()
	actions.add_theme_constant_override("separation", 5)
	actions.alignment = BoxContainer.ALIGNMENT_END
	var dismiss := _button(tr("MEMBER_DISMISS"), _on_dismiss_member, false, 12, 16)
	dismiss.name = "DismissMemberButton"
	dismiss.custom_minimum_size.y = _v(26, 29)
	dismiss.add_theme_color_override("font_color", Color(1.0, 0.76, 0.70))
	var reason := GameState.member_dismiss_block_reason(_focus_id)
	dismiss.tooltip_text = reason if reason != "" else tr("MEMBER_DISMISS_THE_SELECTED_MEMBER")
	actions.add_child(dismiss)
	var close := _button(tr("COMMON_CLOSE"), func(): closed.emit(), false, 12, 16)
	close.name = "CloseMemberInfo"
	close.custom_minimum_size.y = _v(26, 29)
	actions.add_child(close)
	return actions


func _on_dismiss_member() -> void:
	var mid := _focus_id
	var m := _lookup_member(mid)
	var dialog = preload("res://scripts/ui/guild_confirm_dialog.gd")
	var reason := GameState.member_dismiss_block_reason(mid)
	if reason != "":
		dialog.open(self, tr("MEMBER_DISMISS_MEMBER"), reason, "", false, Callable())
		return
	var message := tr("MEMBER_DISMISS_THEIR_GEAR_STAYS_WITH_THE") % I18n.a(str(m.get("name", mid)))
	dialog.open(self, tr("MEMBER_DISMISS_MEMBER"), message, tr("MEMBER_DISMISS"), true, func(): _confirm_dismiss(mid))


func _confirm_dismiss(mid: String) -> void:
	var visible_members := _visible_members()
	var idx := 0
	for i in visible_members.size():
		if str(visible_members[i].get("id", "")) == mid:
			idx = i
			break
	var dismissed_name := str(GameState.get_member_by_id(mid).get("name", mid))
	if not GameState.dismiss_guild_member(mid):
		_rebuild()
		return
	_dismiss_notice = tr("MEMBER_DISMISSED_CAN_BE_REHIRED_AT_THE") % I18n.a(dismissed_name)
	var remaining := _visible_members()
	_focus_id = ""
	if not remaining.is_empty():
		_focus_id = str(remaining[clampi(idx, 0, remaining.size() - 1)].get("id", ""))
	elif not GameState.members.is_empty():
		_job_filter = ""
		_focus_id = str(GameState.members[0].get("id", ""))
	if _focus_id != "":
		GameState.select_guild_member(_focus_id)
	_selected_skill = ""
	_show_animation = false
	_rebuild()


func _populate_detail(body: VBoxContainer) -> void:
	var m := _lookup_member(_focus_id)
	if m.is_empty():
		var empty := _box(false, 6)
		empty.add_child(_single(_text(tr("COMMON_NO_MEMBER_SELECTED"), 14, 18, INK_DIM)))
		empty.add_child(_button(tr("COMMON_CLOSE"), func(): closed.emit()))
		body.add_child(empty)
		return
	var job := str(m.get("job", ""))
	var preview := GameState.compute_combat_preview(m)
	var level := int(m.get("level", 1))

	var head := _box(false, int(_v(10, 10)))
	head.name = "MemberHeader"
	body.add_child(head)
	var portrait := _portrait_frame(_party_portrait(job, m), _v(92, 80), _v(62, 52))
	portrait.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	head.add_child(portrait)
	var who := _box(true, 1)
	who.alignment = BoxContainer.ALIGNMENT_CENTER
	who.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	who.add_child(_single(_text(str(m.get("name", "")), 22, 25, INK, true)))
	var grade := str(m.get("grade", preview.get("grade", "C")))
	who.add_child(_single(_text(tr("MEMBER_LV_RANK") % I18n.a([UIStyle.job_name(job), level, grade]), 12, 17, INK_DIM)))
	head.add_child(who)
	var right := _box(true, 3)
	right.alignment = BoxContainer.ALIGNMENT_CENTER
	var cp := _text("CP %s" % GameState.format_combat_power(int(preview.get("cp", 0))), 21, 24, GOLD_BRIGHT, true)
	cp.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	right.add_child(cp)
	right.add_child(_actions())
	head.add_child(right)

	var hp_max := int(preview.get("hp", 0))
	var mp_max := int(preview.get("mp", 0))
	var mp := int(GameState.shown_mp(m, preview))
	var vitals := _box(false, 12)
	body.add_child(vitals)
	vitals.add_child(_resource("HP", hp_max, hp_max, Color("c94b50")))
	vitals.add_child(_resource("MP", mp, mp_max, Color("4386d5")))

	var exp := int(m.get("exp", 0))
	var need := int(GameState.exp_to_next_level(level))
	var remaining := tr("MEMBER_MAX_LEVEL")
	if need > 0:
		remaining = tr("MEMBER_TO_NEXT_LEVEL_LV_EXP") % I18n.a([level + 1, _integer(maxi(0, need - exp))])
	body.add_child(_resource("EXP", exp, need, GOLD, remaining))

	var stats := GridContainer.new()
	stats.name = "MemberStats"
	stats.columns = 4
	stats.add_theme_constant_override("h_separation", 4)
	stats.add_theme_constant_override("v_separation", 4)
	body.add_child(stats)
	var stat_rows := [
		[tr("COMMON_ATTACK_2"), _integer(int(preview.get("atk", 0)))],
		[tr("COMMON_DEFENSE"), _integer(int(preview.get("def", 0)))],
		[tr("COMMON_MAGIC_ATTACK"), _integer(int(preview.get("matk", 0)))],
		[tr("COMMON_MAGIC_DEFENSE"), _integer(int(preview.get("mdef", 0)))],
		[tr("MEMBER_MOVE_SPEED"), _integer(int(preview.get("spd", 0)))],
		[tr("MEMBER_ATTACK_SPEED"), _num(float(preview.get("aspd", 1.0)))],
		[tr("COMMON_CRITICAL"), _num(float(preview.get("crit_chance", 0.0)) * 100.0) + "%"],
		[tr("MEMBER_DODGE"), _num(float(preview.get("dodge_chance", 0.0)) * 100.0) + "%"],
	]
	for row in stat_rows:
		var cell := _panel(CARD_BG, Color("3e3b32"), 1, 3, _v(3, 1))
		cell.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var vb := _box(true, -4 if _dense else 0)
		var title := _text(str(row[0]), 11, 15, INK_DIM)
		title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		var value := _text(str(row[1]), 14, 18, INK, true)
		value.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		vb.add_child(title)
		vb.add_child(value)
		cell.add_child(vb)
		stats.add_child(cell)

	var equips := _box(false, 5)
	equips.name = "MemberEquipment"
	body.add_child(equips)
	var eq: Dictionary = m.get("equipment", {}) if typeof(m.get("equipment", {})) == TYPE_DICTIONARY else {}
	for slot in ["weapon", "armor", "accessory"]:
		equips.add_child(_compact_equip(str(slot), eq))

	var skills: Array = m.get("skills", [])
	if _selected_skill == "" or (not skills.is_empty() and not skills.has(_selected_skill)):
		_selected_skill = str(skills[0]) if not skills.is_empty() else ""
	var skill_head := _box(false, 6)
	body.add_child(skill_head)
	skill_head.add_child(_text(tr("MEMBER_SKILLS") % skills.size(), 15, 19, GOLD_BRIGHT, true))
	skill_head.add_child(_spacer())
	var anim := _button(tr("MEMBER_VIEW_ANIMATION"), func(): _set_animation(true), false, 12, 16)
	anim.name = "ShowSkillAnimation"
	anim.custom_minimum_size.y = _v(24, 25)
	anim.disabled = skills.is_empty()
	skill_head.add_child(anim)

	var skill_list := _box(true, int(_v(5, 5)))
	skill_list.name = "MemberSkills"
	skill_list.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body.add_child(skill_list)
	if skills.is_empty():
		skill_list.add_child(_text(tr("MEMBER_NO_SKILLS"), 13, 17, INK_DIM))
	for raw in skills:
		var key := str(raw)
		var skill := SkillCatalog.get_skill(key)
		var selected := key == _selected_skill
		var card := _panel(Color("22283e") if selected else CARD_BG, GOLD if selected else CARD_BORDER, 1, _v(8, 8), _v(5, 1))
		card.name = "Skill_" + key
		card.size_flags_vertical = Control.SIZE_EXPAND_FILL
		var row := _box(false, int(_v(9, 9)))
		var icon_size := _v(38, 44)
		var icon := _tex(str(_meta_for(key).get("icon", "")), Vector2(icon_size, icon_size))
		icon.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		row.add_child(icon)
		var content := _box(true, int(_v(2, 1)))
		content.alignment = BoxContainer.ALIGNMENT_CENTER
		content.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(content)
		var title_row := _box(false, 6)
		title_row.add_child(_text(_skill_label(key), 15, 19, GOLD_BRIGHT, true))
		if not skill.is_empty():
			title_row.add_child(_text("[%s]" % I18n.a(SkillCatalog.kind_name(key)), 11, 15, Color("d9cfb0")))
			title_row.add_child(_spacer())
			title_row.add_child(_text(_skill_cost(skill), 11, 15, Color("a9c4e8")))
		content.add_child(title_row)
		var desc := _text(_keep_korean_words(SkillCatalog.description(key, GameState.lord_build())), 12, 17, INK)
		desc.name = "SkillDescription"
		desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		desc.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		content.add_child(desc)
		_clickable(card, row, func(): _select_skill(key), SkillCatalog.description(key, GameState.lord_build()))
		skill_list.add_child(card)
		_skill_cards[key] = card


## Lord skills cost a share of max MP; their numbers live in the lord skill tree.
func _skill_cost(skill: Dictionary) -> String:
	var lord := LordSkillsScript.skill(str(skill.get("id", "")))
	if lord.is_empty():
		return tr("MEMBER_MP_COOLDOWN_S") % I18n.a([_num(float(skill.get("mp", 0))), _num(float(skill.get("cooldown", 0)))])
	return tr("MEMBER_MP_COOLDOWN_S") % I18n.a(["%d%%" % int(lord.mp_pct), _num(LordSkillsScript.cooldown(GameState.lord_build(), str(lord.id)))])


func _keep_korean_words(value: String) -> String:
	value = I18n.t(value)
	if I18n.current() != "ko":
		return value
	## Keep Korean words together when a description wraps onto another line.
	var words := value.split(" ")
	var out: PackedStringArray = []
	for word in words:
		var joined := ""
		for i in word.length():
			if i > 0:
				joined += "\u2060"
			joined += word[i]
		out.append(joined)
	return " ".join(out)


func _resource(label: String, current: int, maximum: int, color: Color, extra: String = "") -> Control:
	var wrap := _box(true, 1)
	wrap.name = "Resource_" + label
	wrap.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var line := _box(false, 6)
	line.add_child(_text(label, 12, 17, INK, true))
	var amount := "%s / %s" % [_integer(current), _integer(maximum)]
	if label == "EXP" and maximum <= 0:
		amount = _integer(current)
	line.add_child(_text(amount, 12, 17, INK))
	if extra != "":
		line.add_child(_spacer())
		line.add_child(_text(extra, 12, 16, GOLD_BRIGHT))
	wrap.add_child(line)
	var bar := ProgressBar.new()
	bar.show_percentage = false
	bar.min_value = 0
	bar.max_value = maxf(1.0, float(maximum))
	bar.value = float(maximum if maximum > 0 else 1) if label == "EXP" and maximum <= 0 else clampf(float(current), 0.0, bar.max_value)
	bar.custom_minimum_size = Vector2(0, _v(4, 4))
	bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var bg := StyleBoxFlat.new()
	bg.bg_color = Color("080b15")
	bg.set_corner_radius_all(2)
	var fill := StyleBoxFlat.new()
	fill.bg_color = color
	fill.set_corner_radius_all(2)
	bar.add_theme_stylebox_override("background", bg)
	bar.add_theme_stylebox_override("fill", fill)
	wrap.add_child(bar)
	return wrap


func _compact_equip(slot: String, eq: Dictionary) -> Control:
	var entry := _equip_entry(eq, slot)
	var iid := str(entry.get("id", ""))
	var item: Dictionary = GameState.get_item(iid) if iid != "" else {}
	var equipped := not item.is_empty()
	var slot_name := tr("COMMON_ARMOR") if slot == "armor" else str(EQUIP_SLOT_LABEL.get(slot, slot))
	var cell := _panel(CARD_BG, CARD_BORDER, 1, _v(5, 5), _v(4, 3))
	cell.name = "Equip_" + slot
	cell.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var row := _box(false, int(_v(5, 5)))
	var icon_path := str(item.get("icon", "")) if equipped else str(EQUIP_ICON.get(slot, ""))
	if icon_path == "" or not ResourceLoader.exists(icon_path):
		icon_path = str(EQUIP_ICON.get(slot, ""))
	var icon_panel := _panel(Color("321f4d") if equipped else Color("121729"), Color("b86bd9") if equipped else Color("3e3b32"), 1, 2, 2)
	icon_panel.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var icon := _tex(icon_path, Vector2(_v(28, 34), _v(36, 42)))
	if not equipped:
		icon.modulate = Color(1, 1, 1, 0.35)
	icon_panel.add_child(icon)
	row.add_child(icon_panel)

	var texts := _box(true, -4 if _dense else 0)
	texts.alignment = BoxContainer.ALIGNMENT_CENTER
	texts.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(texts)
	texts.add_child(_single(_text("%s · %s" % I18n.a([slot_name, tr("COMMON_EQUIPPED") if equipped else tr("COMMON_EMPTY")]), 10, 14, INK_DIM)))
	var item_name := tr("MEMBER_EQUIP")
	var effects: Array = []
	if equipped:
		var enh := int(entry.get("enhance", 0))
		item_name = str(item.get("name", iid))
		if enh > 0:
			item_name += " +%d" % enh
		var bonus: Dictionary = GameState.get_equipment_bonuses({"equipment": {slot: eq.get(slot, "")}})
		var labels := {"atk": tr("COMMON_ATTACK_2"), "matk": tr("COMMON_MAGIC_ATTACK"), "def": tr("COMMON_DEFENSE"), "mdef": tr("COMMON_MAGIC_DEFENSE"), "hp": "HP", "mp": "MP", "acc": tr("COMMON_ACCURACY"), "crit": tr("COMMON_CRITICAL"), "heal": tr("COMMON_HEAL")}
		for key in labels.keys():
			var value := float(bonus.get(key, 0))
			if not is_zero_approx(value):
				effects.append("%s %s%s" % I18n.a([labels[key], "+" if value > 0 else "", _num(value)]))
		var mult := float(bonus.get("hp_mp_mult", 1.0))
		if mult != 1.0:
			effects.append("HP·MP ×%s" % _num(mult))
	texts.add_child(_single(_text(item_name, 12, 17, INK if equipped else INK_DIM, true)))
	var effect := ""
	if not effects.is_empty():
		effect = str(effects[0])
		if effects.size() > 1:
			effect += tr("MEMBER_MORE") % (effects.size() - 1)
	elif equipped:
		effect = str(item.get("desc", item.get("description", "")))
	else:
		effect = tr("MEMBER_TAP_TO_CHOOSE_GEAR")
	texts.add_child(_single(_text(effect, 11, 15, GREEN if equipped else INK_DIM)))
	var tip := "%s · %s" % I18n.a([slot_name, item_name])
	if not effects.is_empty():
		tip += "\n" + " · ".join(PackedStringArray(effects))
	if equipped:
		var description := str(item.get("desc", item.get("description", "")))
		if description != "":
			tip += "\n" + I18n.t(description)
	tip += tr("MEMBER_TAP_TO_CHANGE_GEAR")
	_clickable(cell, row, func(): _open_equip_picker(slot), tip)
	return cell


func _select_skill(skill_name: String) -> void:
	if skill_name == "":
		return
	_selected_skill = skill_name
	for key in _skill_cards.keys():
		var card := _skill_cards[key] as PanelContainer
		if is_instance_valid(card):
			var selected: bool = str(key) == skill_name
			card.add_theme_stylebox_override("panel", _style(Color("22283e") if selected else CARD_BG, GOLD if selected else CARD_BORDER, 1, _v(8, 8), _v(5, 1)))
	if is_instance_valid(_demo_view):
		for b in _demo_view.find_children("DemoSkill_*", "Button", true, false):
			var active: bool = str(b.get_meta("skill", "")) == skill_name
			var sb := _style(Color("70572b") if active else Color("1c2133"), GOLD_BRIGHT if active else Color("786638"), 1, 10, 1)
			b.add_theme_stylebox_override("normal", sb)
	_play_skill_demo()
	_update_demo_description()


func _build_animation_view() -> void:
	_demo_view = VBoxContainer.new()
	_demo_view.name = "SkillAnimationView"
	_demo_view.add_theme_constant_override("separation", 8)
	_detail_panel.add_child(_demo_view)
	var head := _box(false, 6)
	_demo_view.add_child(head)
	head.add_child(_button(tr("COMMON_DETAILS"), func(): _set_animation(false)))
	head.add_child(_spacer())
	head.add_child(_button(tr("COMMON_CLOSE"), func(): closed.emit()))
	var choices := _box(false, 5)
	_demo_view.add_child(choices)
	var m := _lookup_member(_focus_id)
	for raw in m.get("skills", []):
		var key := str(raw)
		var b := _button(_skill_label(key), func(): _select_skill(key), key == _selected_skill)
		b.name = "DemoSkill_" + key.validate_node_name()
		b.set_meta("skill", key)
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		choices.add_child(b)
	_build_demo_section(_demo_view)
	_demo_host.custom_minimum_size = Vector2(0, 120)
	for child in _demo_host.get_children():
		if child is Panel:
			var frame := (child as Panel).get_theme_stylebox("panel") as StyleBoxFlat
			if frame != null:
				frame.set_border_width_all(2)
	var demo_bg := _demo_host.get_node_or_null("DemoBg") as TextureRect
	if demo_bg != null and demo_bg.texture != null:
		demo_bg.set_meta("original_texture", demo_bg.texture)
		demo_bg.resized.connect(func(): _crop_card_portrait(demo_bg))
	var desc := _text("", 13, 18, INK)
	desc.name = "DemoDescription"
	desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_demo_view.add_child(desc)
	_update_demo_description()


func _update_demo_description() -> void:
	if is_instance_valid(_demo_view):
		var desc := _demo_view.get_node_or_null("DemoDescription") as Label
		if desc:
			desc.text = _keep_korean_words(SkillCatalog.description(_selected_skill, GameState.lord_build()))


func _set_animation(show_animation: bool) -> void:
	_show_animation = show_animation
	_update_animation_visibility()
	if show_animation:
		_play_skill_demo()
		call_deferred("_refit_demo_sprites")


func _update_animation_visibility() -> void:
	if is_instance_valid(_demo_view):
		_demo_view.visible = _show_animation
		_detail_scroll.visible = not _show_animation
	else:
		_detail_scroll.visible = true
