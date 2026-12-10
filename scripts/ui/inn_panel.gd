extends RefCounted
class_name InnPanel

## Inn recruit grid. Cell order matches the reference board:
## [inn art] [member] [member] [member]
## [title]   [member] [member] [member]
## [member]  [member] [member] [member]
## [member]  [member] [member] [member]

const JOB_ICON := {
	"tank": "res://assets/icons/job/job_tank.png",
	"mage": "res://assets/icons/job/job_mage.png",
	"dps": "res://assets/icons/job/job_dealer.png",
	"healer": "res://assets/icons/job/job_healer.png",
	"lord": "res://assets/icons/job/job_leader.png",
}

## Fixed reading order from the approved inn board. Faces are existing portraits.
const BOARD := [
	{"id": "adv_arthur", "name": "아서", "title": "일반", "job": "tank", "level": 3, "grade": "C", "skills": ["방패 막기", "강타"], "contract": 400, "upkeep": 40, "str": 8, "vit": 6, "agi": 4, "int": 2, "wis": 3, "portrait": "res://assets/sprites/characters/portrait_drafts/portrait_tank_bram.png"},
	{"id": "adv_mielle", "name": "미엘", "title": "화염", "job": "mage", "level": 4, "grade": "B", "pool_id": "adv_mielle", "skills": ["화염구", "집중"], "contract": 650, "upkeep": 55, "str": 2, "vit": 4, "agi": 5, "int": 12, "wis": 8, "portrait": "res://assets/sprites/characters/portrait_drafts/portrait_mage_ysolde.png"},
	{"id": "adv_rohan", "name": "로한", "title": "일반", "job": "dps", "level": 3, "grade": "C", "pool_id": "adv_rohan", "skills": ["연속 베기", "은신"], "contract": 450, "upkeep": 42, "str": 9, "vit": 5, "agi": 11, "int": 3, "wis": 2, "portrait": "res://assets/sprites/characters/portrait_drafts/portrait_dps_nera.png"},
	{"id": "adv_sera", "name": "세라", "title": "신성", "job": "healer", "level": 2, "grade": "C", "skills": ["회복", "축복"], "contract": 350, "upkeep": 35, "str": 2, "vit": 4, "agi": 3, "int": 12, "wis": 12, "portrait": "res://assets/sprites/characters/portrait_drafts/portrait_healer_mira.png"},
	{"id": "adv_rain", "name": "레인", "title": "숲", "job": "dps", "level": 4, "grade": "C", "skills": ["정조준", "독화살"], "contract": 500, "upkeep": 48, "str": 3, "vit": 4, "agi": 12, "int": 3, "wis": 5, "portrait": "res://assets/sprites/characters/portrait_drafts/portrait_dps_voss.png"},
	{"id": "adv_zero", "name": "제로", "title": "얼음", "job": "mage", "level": 5, "grade": "B", "skills": ["얼음창", "빙결"], "contract": 800, "upkeep": 70, "str": 2, "vit": 3, "agi": 4, "int": 15, "wis": 10, "portrait": "res://assets/sprites/characters/portrait_drafts/portrait_mage_nia.png"},
	{"id": "adv_guard", "name": "", "title": "", "job": "tank", "level": 1, "grade": "C", "item": true, "skills": ["회복", "강타"], "contract": 400, "upkeep": 40, "str": 2, "vit": 5, "agi": 4, "int": 2, "wis": 3, "portrait": "res://assets/items/plate_armor.png"},
	{"id": "adv_yuna", "name": "유나", "title": "일반", "job": "dps", "level": 3, "grade": "C", "skills": ["연타", "경공"], "contract": 400, "upkeep": 40, "str": 12, "vit": 8, "agi": 10, "int": 2, "wis": 4, "portrait": "res://assets/sprites/characters/portrait_drafts/portrait_dps_soren.png"},
	{"id": "adv_kael", "name": "카엘", "title": "성기사", "job": "tank", "level": 4, "grade": "B", "skills": ["성스러운 빛", "보호막"], "contract": 700, "upkeep": 60, "str": 10, "vit": 12, "agi": 5, "int": 3, "wis": 9, "portrait": "res://assets/sprites/characters/portrait_drafts/portrait_tank_hilda.png"},
	{"id": "adv_lira", "name": "리라", "title": "일반", "job": "healer", "level": 2, "grade": "C", "skills": ["격려", "수면"], "contract": 300, "upkeep": 30, "str": 2, "vit": 5, "agi": 8, "int": 10, "wis": 9, "portrait": "res://assets/sprites/characters/portrait_drafts/portrait_healer_lune.png"},
	{"id": "adv_rai", "name": "라이", "title": "어둠", "job": "mage", "level": 5, "grade": "B", "skills": ["격려", "수면"], "contract": 700, "upkeep": 60, "str": 2, "vit": 5, "agi": 6, "int": 10, "wis": 9, "portrait": "res://assets/sprites/characters/portrait_drafts/portrait_mage_quill.png"},
	{"id": "adv_kai", "name": "카이", "title": "어둠", "job": "dps", "level": 5, "grade": "B", "skills": ["기습", "독"], "contract": 750, "upkeep": 65, "str": 2, "vit": 5, "agi": 15, "int": 4, "wis": 3, "portrait": "res://assets/sprites/characters/party_detail/portrait_mage_kai.png"},
	{"id": "adv_luna", "name": "루나", "title": "소환", "job": "mage", "level": 3, "grade": "C", "skills": ["소환", "정령"], "contract": 550, "upkeep": 50, "str": 2, "vit": 4, "agi": 6, "int": 11, "wis": 10, "portrait": "res://assets/sprites/characters/party_detail/portrait_healer_seira.png"},
	{"id": "adv_gork", "name": "고르크", "title": "전사", "job": "dps", "level": 4, "grade": "C", "skills": ["광전사", "도끼 던지기"], "contract": 600, "upkeep": 55, "str": 15, "vit": 10, "agi": 8, "int": 1, "wis": 2, "portrait": "res://assets/sprites/characters/party_detail/portrait_tank_garen.png"},
]


static func mount(parent: Control, host: Node) -> void:
	for c in parent.get_children():
		c.free()
	var root := InnPanelRoot.new()
	root.host = host
	parent.add_child(root)
	root.build()


class InnPanelRoot extends Control:
	var host: Node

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
		var grid := GridContainer.new()
		grid.columns = 4
		grid.add_theme_constant_override("h_separation", 8)
		grid.add_theme_constant_override("v_separation", 6)
		grid.set_anchors_preset(PRESET_FULL_RECT)
		grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		grid.size_flags_vertical = Control.SIZE_EXPAND_FILL
		add_child(grid)
		var row_h := 148.0
		grid.add_child(_intro_image(row_h))
		var index := 0
		for _i in 3:
			grid.add_child(_card(_entry(BOARD[index]), row_h))
			index += 1
		grid.add_child(_intro_text(row_h))
		for _i in 3:
			grid.add_child(_card(_entry(BOARD[index]), row_h))
			index += 1
		while index < BOARD.size():
			grid.add_child(_card(_entry(BOARD[index]), row_h))
			index += 1

	func _entry(spec: Dictionary) -> Dictionary:
		var pool_id := str(spec.get("pool_id", ""))
		if pool_id != "":
			for adv in GameState.adventurer_pool:
				if str(adv.get("id", "")) == pool_id:
					var merged: Dictionary = adv.duplicate(true)
					merged["title"] = str(spec.get("title", adv.get("rarity", "")))
					merged["portrait"] = str(spec.get("portrait", ""))
					merged["job"] = str(spec.get("job", adv.get("job", "")))
					var shown: Array = spec.get("skills", [])
					if shown.size() >= 2:
						merged["skills"] = shown.duplicate()
					return merged
		var made: Dictionary = spec.duplicate(true)
		made["rarity"] = str(spec.get("title", ""))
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

	func _intro_text(row_h: float) -> Control:
		var box := VBoxContainer.new()
		_fill(box, row_h)
		box.alignment = BoxContainer.ALIGNMENT_CENTER
		box.add_theme_constant_override("separation", 4)
		box.add_child(UIStyle.label("여관", 22, UIStyle.GOLD_BRIGHT))
		var blurb := UIStyle.label("방문 모험가를 확인하고 영입합니다.", 13, UIStyle.TEXT_DIM)
		blurb.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		box.add_child(blurb)
		return box

	func _card(adv: Dictionary, row_h: float) -> Control:
		var already: bool = GameState.recruited_ids.has(adv.get("id"))
		var panel := PanelContainer.new()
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
			var caption := name if title == "" else "%s %s / Lv.%d" % [name, title, int(adv.get("level", 1))]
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
		var stat_l := UIStyle.label("STR%d  VIT%d  AGI%d  INT%d  WIS%d" % [
			int(adv.get("str", 0)), int(adv.get("vit", 0)), int(adv.get("agi", 0)),
			int(adv.get("int", 0)), int(adv.get("wis", 0))
		], 10, UIStyle.TEXT_DIM)
		stat_l.clip_text = true
		info.add_child(stat_l)
		var grade := MemberStatCalculator.normalize_grade(adv.get("grade", adv.get("rarity", "C")))
		var cp := GameState.get_member_combat_power_value(adv)
		var power_l := UIStyle.label("CP %s   등급 %s" % [GameState.format_combat_power(cp), grade], 11, UIStyle.GOLD_BRIGHT)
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
		var price := int(adv.get("contract", 0))
		btn.text = "이미 영입됨" if already else "영입 %d G" % price
		btn.disabled = already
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
