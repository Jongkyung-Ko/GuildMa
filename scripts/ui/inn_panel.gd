extends RefCounted
class_name InnPanel

## Inn recruit grid filtered by the current village's scout pool.
## Layout:
## [inn art] [member] [member] [member]
## [title]   [member] … (remaining visitors wrap)

const I18n = preload("res://scripts/core/i18n.gd")
const JOB_ICON := {
	"tank": "res://assets/icons/job/job_tank.png",
	"mage": "res://assets/icons/job/job_mage.png",
	"dps": "res://assets/icons/job/job_dealer.png",
	"healer": "res://assets/icons/job/job_healer.png",
	"lord": "res://assets/icons/job/job_leader.png",
}

const JOB_PORTRAIT := {
	"tank": "res://assets/sprites/characters/portrait_drafts/portrait_tank_bram.png",
	"dps": "res://assets/sprites/characters/portrait_drafts/portrait_dps_nera.png",
	"healer": "res://assets/sprites/characters/portrait_drafts/portrait_healer_mira.png",
	"mage": "res://assets/sprites/characters/portrait_drafts/portrait_mage_ysolde.png",
}


static func mount(parent: Control, host: Node) -> void:
	for c in parent.get_children():
		c.free()
	var root := InnPanelRoot.new()
	root.host = host
	parent.add_child(root)
	root.build()


class InnPanelRoot extends Control:
	var host: Node
	var _shown := ""

	func build() -> void:
		set_anchors_preset(PRESET_FULL_RECT)
		size_flags_horizontal = Control.SIZE_EXPAND_FILL
		size_flags_vertical = Control.SIZE_EXPAND_FILL
		if not GameState.state_changed.is_connected(_rebuild):
			GameState.state_changed.connect(_rebuild)
		_rebuild()

	func _rebuild() -> void:
		## The clock reports a change twice a second. Keep the cards unless something on them changed,
		## so a click is not lost.
		var now := str([I18n.current(), GameState.fame_now(), GameState.recruited_ids, GameState.inn_adventurers_for_current_village()])
		if now == _shown and get_child_count() > 0:
			return
		_shown = now
		var keep_scroll := 0
		var previous := get_node_or_null("InnScroll") as ScrollContainer
		if previous:
			keep_scroll = previous.scroll_vertical
		for c in get_children():
			c.free()
		clip_contents = true
		var scroll := ScrollContainer.new()
		scroll.name = "InnScroll"
		scroll.set_anchors_preset(PRESET_FULL_RECT)
		scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
		scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
		scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
		scroll.follow_focus = true
		add_child(scroll)
		var grid := GridContainer.new()
		grid.name = "InnGrid"
		grid.columns = 4
		grid.add_theme_constant_override("h_separation", 8)
		grid.add_theme_constant_override("v_separation", 6)
		grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		grid.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
		scroll.add_child(grid)
		var row_h := 148.0
		grid.add_child(_intro_image(row_h))
		var visitors: Array = GameState.inn_adventurers_for_current_village()
		var index := 0
		# First row: art + up to 3 visitors.
		for _i in 3:
			if index < visitors.size():
				grid.add_child(_card(_decorate(visitors[index]), row_h))
				index += 1
			else:
				grid.add_child(_empty_slot(row_h))
		grid.add_child(_intro_text(row_h, visitors.size()))
		# Remaining visitors fill the rest of the board.
		while index < visitors.size():
			grid.add_child(_card(_decorate(visitors[index]), row_h))
			index += 1
		# Pad to a full 4-column board (16 cells total including intros).
		var filled := 2 + visitors.size() # art + title + cards
		while filled % 4 != 0 or filled < 8:
			grid.add_child(_empty_slot(row_h))
			filled += 1
		if keep_scroll > 0:
			_restore_scroll(scroll, keep_scroll)

	func _restore_scroll(scroll: ScrollContainer, value: int) -> void:
		await get_tree().process_frame
		if is_instance_valid(scroll):
			scroll.scroll_vertical = value

	func _decorate(adv: Dictionary) -> Dictionary:
		var made: Dictionary = adv.duplicate(true)
		made["title"] = str(adv.get("rarity", adv.get("grade", "")))
		if str(made.get("portrait", "")) == "":
			made["portrait"] = str(JOB_PORTRAIT.get(str(adv.get("job", "")), ""))
		return made

	func _fill(node: Control, row_h: float) -> void:
		node.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		node.size_flags_vertical = Control.SIZE_EXPAND_FILL
		node.custom_minimum_size = Vector2(0, row_h)

	func _intro_image(row_h: float) -> Control:
		var frame := PanelContainer.new()
		_fill(frame, row_h)
		frame.add_theme_stylebox_override("panel", ItemUI.deep_panel_style(false))
		var shot := TextureRect.new()
		shot.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		shot.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
		shot.size_flags_vertical = Control.SIZE_EXPAND_FILL
		shot.custom_minimum_size = Vector2(0, row_h - 16)
		shot.texture = load("res://assets/backgrounds/inn_interior.png")
		frame.add_child(shot)
		return frame

	func _intro_text(row_h: float, count: int) -> Control:
		var box := VBoxContainer.new()
		_fill(box, row_h)
		box.alignment = BoxContainer.ALIGNMENT_CENTER
		box.add_theme_constant_override("separation", 4)
		box.add_child(UIStyle.label(tr("COMMON_INN"), 22, UIStyle.GOLD_BRIGHT))
		var vid := GameState.current_village_town_id()
		var blurb := UIStyle.label(tr("INN_ADVENTURERS_VISITING_THIS_TOWN") % count if count > 0 else tr("INN_NO_ADVENTURERS_ARE_VISITING_THIS_TOWN"), 13, UIStyle.TEXT_DIM)
		blurb.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		box.add_child(blurb)
		var sub := UIStyle.label(vid, 11, UIStyle.TEXT_DIM)
		box.add_child(sub)
		return box

	func _empty_slot(row_h: float) -> Control:
		var panel := PanelContainer.new()
		_fill(panel, row_h)
		panel.add_theme_stylebox_override("panel", ItemUI.deep_panel_style(false))
		var vb := VBoxContainer.new()
		vb.alignment = BoxContainer.ALIGNMENT_CENTER
		panel.add_child(vb)
		vb.add_child(UIStyle.label("—", 14, UIStyle.TEXT_DIM))
		return panel

	func _card(adv: Dictionary, row_h: float) -> Control:
		var already: bool = GameState.recruited_ids.has(adv.get("id"))
		var panel := PanelContainer.new()
		panel.name = "InnCard_%s" % str(adv.get("id", ""))
		_fill(panel, row_h)
		panel.clip_contents = true
		var tight := ItemUI.deep_panel_style(false)
		tight.content_margin_left = 6
		tight.content_margin_right = 6
		tight.content_margin_top = 4
		tight.content_margin_bottom = 4
		panel.add_theme_stylebox_override("panel", tight)
		var vb := VBoxContainer.new()
		vb.add_theme_constant_override("separation", 2)
		vb.size_flags_vertical = Control.SIZE_EXPAND_FILL
		panel.add_child(vb)
		var top := HBoxContainer.new()
		top.add_theme_constant_override("separation", 6)
		vb.add_child(top)
		var portrait := TextureRect.new()
		portrait.custom_minimum_size = Vector2(86, 86)
		portrait.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		portrait.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		portrait.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
		var pp := str(adv.get("portrait", ""))
		if pp != "" and ResourceLoader.exists(pp):
			portrait.texture = load(pp)
		top.add_child(portrait)
		var info := VBoxContainer.new()
		info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		info.add_theme_constant_override("separation", 2)
		top.add_child(info)
		var title := str(adv.get("title", adv.get("rarity", "")))
		var name := str(adv.get("name", ""))
		if name != "":
			var head := HBoxContainer.new()
			head.add_theme_constant_override("separation", 4)
			info.add_child(head)
			var grade := MemberStatCalculator.normalize_grade(adv.get("grade", adv.get("rarity", "C")))
			var caption := "%s %s / Lv.%d / %s" % I18n.a([name, title, int(adv.get("level", 1)), grade])
			var name_l := UIStyle.label(caption, 12, UIStyle.TEXT)
			name_l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			name_l.clip_text = true
			head.add_child(name_l)
			var job_path := str(JOB_ICON.get(str(adv.get("job", "")), ""))
			if job_path != "" and ResourceLoader.exists(job_path):
				var ji := TextureRect.new()
				ji.custom_minimum_size = Vector2(18, 18)
				ji.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
				ji.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
				ji.texture = load(job_path)
				head.add_child(ji)
		var job_l := UIStyle.label(UIStyle.job_name(str(adv.get("job", ""))), 11, UIStyle.GOLD_BRIGHT)
		info.add_child(job_l)
		var grade2 := MemberStatCalculator.normalize_grade(adv.get("grade", adv.get("rarity", "C")))
		var cp := GameState.get_member_combat_power_value(adv)
		var need_rep := GameState.adventurer_req_reputation(adv)
		var power_l := UIStyle.label(tr("INN_CP_RANK_FAME") % I18n.a([GameState.format_combat_power(cp), grade2, need_rep]), 11, UIStyle.GOLD_BRIGHT)
		power_l.clip_text = true
		info.add_child(power_l)
		var skills: Array = adv.get("skills", [])
		var chip_row := HBoxContainer.new()
		chip_row.add_theme_constant_override("separation", 4)
		info.add_child(chip_row)
		var shown := 0
		for sk in skills:
			if shown >= 2:
				break
			chip_row.add_child(_skill_chip(str(sk)))
			shown += 1
		var btn := Button.new()
		btn.name = "RecruitButton"
		var price := int(adv.get("contract", 0))
		var low_rep := GameState.fame_now() < need_rep
		if already:
			btn.text = tr("COMMON_RECRUITED")
			btn.disabled = true
		elif low_rep:
			btn.text = tr("INN_NEED_FAME") % need_rep
			btn.disabled = true
		else:
			btn.text = (tr("INN_REHIRE_G") if bool(adv.get("dismissed", false)) else tr("INN_RECRUIT_G")) % price
			btn.disabled = false
		btn.custom_minimum_size = Vector2(0, 26)
		UIStyle.apply_button(btn)
		var copy: Dictionary = adv.duplicate(true)
		if str(copy.get("name", "")) == "":
			copy["name"] = "수호"
		btn.pressed.connect(func():
			if host != null and host.has_method("prompt_recruit"):
				host.prompt_recruit(copy)
		)
		vb.add_child(btn)
		return panel

	func _skill_chip(skill_name: String) -> PanelContainer:
		var p := PanelContainer.new()
		var s := StyleBoxFlat.new()
		s.bg_color = Color(0.12, 0.11, 0.09, 1)
		s.border_color = UIStyle.GOLD
		s.set_border_width_all(1)
		s.set_corner_radius_all(4)
		s.content_margin_left = 3
		s.content_margin_right = 5
		s.content_margin_top = 1
		s.content_margin_bottom = 1
		p.add_theme_stylebox_override("panel", s)
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 2)
		p.add_child(row)
		var icon_path := _skill_icon(skill_name)
		if icon_path != "" and ResourceLoader.exists(icon_path):
			var ic := TextureRect.new()
			ic.custom_minimum_size = Vector2(14, 14)
			ic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			ic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
			ic.texture = load(icon_path)
			row.add_child(ic)
		row.add_child(UIStyle.label(skill_name, 10, UIStyle.TEXT))
		return p

	func _skill_icon(skill_name: String) -> String:
		if skill_name.find("방패") >= 0 or skill_name.find("도발") >= 0 or skill_name.find("견고") >= 0 or skill_name.find("보호") >= 0 or skill_name.find("강타") >= 0:
			return "res://assets/icons/skill/skill_guard.png"
		if skill_name.find("치유") >= 0 or skill_name.find("회복") >= 0 or skill_name.find("축복") >= 0 or skill_name.find("격려") >= 0 or skill_name.find("성스러운") >= 0:
			return "res://assets/icons/skill/skill_heal.png"
		if skill_name.find("화염") >= 0 or skill_name.find("냉기") >= 0 or skill_name.find("얼음") >= 0 or skill_name.find("빙결") >= 0 or skill_name.find("마력") >= 0 or skill_name.find("소환") >= 0 or skill_name.find("정령") >= 0 or skill_name.find("집중") >= 0:
			return "res://assets/icons/skill/skill_arcane.png"
		if skill_name.find("베기") >= 0 or skill_name.find("급습") >= 0 or skill_name.find("기습") >= 0 or skill_name.find("일섬") >= 0 or skill_name.find("연타") >= 0 or skill_name.find("독") >= 0 or skill_name.find("은신") >= 0 or skill_name.find("도끼") >= 0 or skill_name.find("광전") >= 0 or skill_name.find("경공") >= 0 or skill_name.find("정조준") >= 0:
			return "res://assets/icons/skill/skill_slash.png"
		if skill_name.find("수면") >= 0:
			return "res://assets/icons/skill/skill_burst.png"
		return "res://assets/icons/skill/skill_burst.png"
