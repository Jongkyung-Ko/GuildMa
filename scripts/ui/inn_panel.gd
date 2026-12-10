extends RefCounted
class_name InnPanel

## Inn recruit grid matching the graphic hire-card layout.

const PORTRAIT := {
	"adv_gray": "res://assets/sprites/characters/portrait_drafts/portrait_tank_bram.png",
	"adv_mielle": "res://assets/sprites/characters/portrait_drafts/portrait_mage_ysolde.png",
	"adv_rohan": "res://assets/sprites/characters/portrait_drafts/portrait_dps_nera.png",
	"adv_elina": "res://assets/sprites/characters/portrait_drafts/portrait_healer_mira.png",
	"adv_borin": "res://assets/sprites/characters/portrait_drafts/portrait_tank_hilda.png",
	"adv_sena": "res://assets/sprites/characters/portrait_drafts/portrait_dps_voss.png",
}

const JOB_ICON := {
	"tank": "res://assets/icons/job/job_tank.png",
	"mage": "res://assets/icons/job/job_mage.png",
	"dps": "res://assets/icons/job/job_dealer.png",
	"healer": "res://assets/icons/job/job_healer.png",
	"lord": "res://assets/icons/job/job_leader.png",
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
	var _grid_host: HBoxContainer

	func build() -> void:
		set_anchors_preset(PRESET_FULL_RECT)
		size_flags_horizontal = Control.SIZE_EXPAND_FILL
		size_flags_vertical = Control.SIZE_EXPAND_FILL
		if not GameState.state_changed.is_connected(_rebuild):
			GameState.state_changed.connect(_rebuild)
		_rebuild()

	func _rebuild() -> void:
		for c in get_children():
			c.free()
		var scroll := ScrollContainer.new()
		scroll.set_anchors_preset(PRESET_FULL_RECT)
		scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
		scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
		add_child(scroll)
		_grid_host = HBoxContainer.new()
		_grid_host.add_theme_constant_override("separation", 8)
		_grid_host.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		scroll.add_child(_grid_host)
		var columns: Array = []
		for _i in 4:
			var col := VBoxContainer.new()
			col.add_theme_constant_override("separation", 6)
			col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			col.size_flags_stretch_ratio = 1.0
			_grid_host.add_child(col)
			columns.append(col)
		columns[0].add_child(_intro())
		var pool: Array = GameState.adventurer_pool
		## Row-major, skipping the intro block that occupies the top of column 0.
		var slots: Array = []
		## Intro art + title occupy the first two rows of column 0.
		for row in 8:
			for col_i in 4:
				if col_i == 0 and row < 2:
					continue
				slots.append(col_i)
		var n := mini(pool.size(), slots.size())
		for i in n:
			var col_i: int = int(slots[i])
			columns[col_i].add_child(_card(pool[i]))

	func _intro() -> Control:
		var box := VBoxContainer.new()
		box.add_theme_constant_override("separation", 6)
		var frame := PanelContainer.new()
		frame.add_theme_stylebox_override("panel", ItemUI.deep_panel_style(false))
		var shot := TextureRect.new()
		shot.custom_minimum_size = Vector2(0, 150)
		shot.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		shot.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
		shot.texture = load("res://assets/backgrounds/inn_interior.png")
		frame.add_child(shot)
		box.add_child(frame)
		box.add_child(UIStyle.label("여관", 22, UIStyle.GOLD_BRIGHT))
		var blurb := UIStyle.label("방문 모험가를 확인하고 영입합니다.", 13, UIStyle.TEXT_DIM)
		blurb.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		box.add_child(blurb)
		return box

	func _card(adv: Dictionary) -> Control:
		var already: bool = GameState.recruited_ids.has(adv.get("id"))
		var panel := PanelContainer.new()
		panel.add_theme_stylebox_override("panel", ItemUI.deep_panel_style(false))
		panel.custom_minimum_size = Vector2(0, 148)
		var vb := VBoxContainer.new()
		vb.add_theme_constant_override("separation", 4)
		panel.add_child(vb)
		var top := HBoxContainer.new()
		top.add_theme_constant_override("separation", 8)
		vb.add_child(top)
		var portrait := TextureRect.new()
		portrait.custom_minimum_size = Vector2(64, 64)
		portrait.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		portrait.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
		var pp := str(PORTRAIT.get(str(adv.get("id", "")), ""))
		if pp != "" and ResourceLoader.exists(pp):
			portrait.texture = load(pp)
		top.add_child(portrait)
		var info := VBoxContainer.new()
		info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		info.add_theme_constant_override("separation", 2)
		top.add_child(info)
		var head := HBoxContainer.new()
		head.add_theme_constant_override("separation", 4)
		info.add_child(head)
		head.add_child(UIStyle.label("%s %s / Lv.%d" % [
			str(adv.get("name", "")), str(adv.get("rarity", "")), int(adv.get("level", 1))
		], 13, UIStyle.TEXT))
		var spacer := Control.new()
		spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		head.add_child(spacer)
		var job_path := str(JOB_ICON.get(str(adv.get("job", "")), ""))
		if job_path != "" and ResourceLoader.exists(job_path):
			var ji := TextureRect.new()
			ji.custom_minimum_size = Vector2(22, 22)
			ji.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			ji.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
			ji.texture = load(job_path)
			head.add_child(ji)
		info.add_child(UIStyle.label("STR%d  VIT%d  AGI%d  INT%d  WIS%d" % [
			int(adv.get("str", 0)), int(adv.get("vit", 0)), int(adv.get("agi", 0)),
			int(adv.get("int", 0)), int(adv.get("wis", 0))
		], 11, UIStyle.TEXT_DIM))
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
		btn.text = "이미 영입됨" if already else "영입 %d G" % int(adv.get("contract", 0))
		btn.disabled = already
		btn.custom_minimum_size = Vector2(0, 32)
		UIStyle.apply_button(btn)
		var copy: Dictionary = adv.duplicate(true)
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
		s.content_margin_left = 4
		s.content_margin_right = 6
		s.content_margin_top = 1
		s.content_margin_bottom = 1
		p.add_theme_stylebox_override("panel", s)
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 3)
		p.add_child(row)
		var icon_path := _skill_icon(skill_name)
		if icon_path != "" and ResourceLoader.exists(icon_path):
			var ic := TextureRect.new()
			ic.custom_minimum_size = Vector2(16, 16)
			ic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			ic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
			ic.texture = load(icon_path)
			row.add_child(ic)
		row.add_child(UIStyle.label(skill_name, 11, UIStyle.TEXT))
		return p

	func _skill_icon(skill_name: String) -> String:
		if skill_name.find("방패") >= 0 or skill_name.find("도발") >= 0 or skill_name.find("견고") >= 0:
			return "res://assets/icons/skill/skill_guard.png"
		if skill_name.find("치유") >= 0 or skill_name.find("축복") >= 0 or skill_name.find("보호") >= 0:
			return "res://assets/icons/skill/skill_heal.png"
		if skill_name.find("화염") >= 0 or skill_name.find("냉기") >= 0 or skill_name.find("마력") >= 0:
			return "res://assets/icons/skill/skill_arcane.png"
		if skill_name.find("베기") >= 0 or skill_name.find("급습") >= 0 or skill_name.find("일섬") >= 0:
			return "res://assets/icons/skill/skill_slash.png"
		return "res://assets/icons/skill/skill_burst.png"
