extends Control
class_name PartyMemberInfoPanel

## Guild Hall — party member info / detail screen (mockup layout, live GameState data).
## Does not replace PartyFormationPanel. Skill preview is SpriteFactory loop only.

signal closed

const PORTRAIT_DIR := "res://assets/sprites/characters/"
const DETAIL_PORTRAIT_DIR := "res://assets/sprites/characters/party_detail/"
const CARD_FRAME := "res://assets/ui/party/frames/card_frame_default.png"
const DETAIL_PANEL := "res://assets/ui/party/frames/detail_panel.png"

const JOB_ICON := {
	"lord": "res://assets/icons/job/job_leader.png",
	"tank": "res://assets/icons/job/job_tank.png",
	"dps": "res://assets/icons/job/job_dealer.png",
	"healer": "res://assets/icons/job/job_healer.png",
	"mage": "res://assets/icons/job/job_mage.png",
}

const STAT_ICON_HP := "res://assets/icons/stat/stat_hp.png"
const STAT_ICON_ATK := "res://assets/icons/stat/stat_atk.png"
const STAT_ICON_DEF := "res://assets/icons/stat/stat_def.png"
const STAT_ICON_MAG := "res://assets/icons/stats/stat_magic.png"
const STAT_ICON_SPD := "res://assets/icons/stats/stat_speed.png"

const EQUIP_ICON := {
	"weapon": "res://assets/icons/equipment/equipment_weapon.png",
	"armor": "res://assets/icons/equipment/equipment_armor.png",
	"helmet": "res://assets/icons/equipment/equipment_helmet.png",
	"boots": "res://assets/icons/equipment/equipment_boots.png",
}

## Real skill names → package sample icons + SpriteFactory demo bindings.
const SKILL_META := {
	"지휘": {"icon": "res://assets/icons/skill/skill_command.png", "demo": "attack", "fx": "slash"},
	"방패 막기": {"icon": "res://assets/icons/skill/skill_guard.png", "demo": "attack", "fx": "hit"},
	"연속 베기": {"icon": "res://assets/icons/skill/skill_slash.png", "demo": "attack", "fx": "slash"},
	"치유": {"icon": "res://assets/icons/skill/skill_heal.png", "demo": "attack", "fx": "heal"},
	"마력탄": {"icon": "res://assets/icons/skill/skill_arcane.png", "demo": "attack", "fx": "magic"},
	"화염구": {"icon": "res://assets/icons/skill/skill_burst.png", "demo": "attack", "fx": "magic"},
	"도발": {"icon": "res://assets/icons/skill/skill_guard.png", "demo": "attack", "fx": "hit"},
	"견고함": {"icon": "res://assets/icons/skill/skill_guard.png", "demo": "idle", "fx": ""},
	"급습": {"icon": "res://assets/icons/skill/skill_slash.png", "demo": "attack", "fx": "slash"},
}

const ACTION_HOME := "res://assets/icons/action/action_home.png"
const ACTION_CANCEL := "res://assets/icons/action/action_cancel.png"

const NAVY := Color(0.07, 0.09, 0.16, 0.96)
const NAVY_SOFT := Color(0.10, 0.12, 0.20, 0.94)
const GOLD := Color(0.82, 0.68, 0.32)
const GOLD_BRIGHT := Color(1.0, 0.88, 0.45)
const INK := Color(0.95, 0.93, 0.88)
const INK_DIM := Color(0.72, 0.70, 0.64)

const DEMO_LOOP_SEC := 2.5

var _focus_id: String = ""
var _selected_skill: String = ""
var _dense: bool = false

var _root: HBoxContainer
var _list_host: VBoxContainer
var _cards_row: HBoxContainer
var _detail_host: VBoxContainer
var _detail_scroll: ScrollContainer
var _demo_host: Control
var _demo_sprite: AnimatedSprite2D
var _demo_fx: AnimatedSprite2D
var _demo_timer: Timer
var _card_buttons: Dictionary = {} # id -> PanelContainer


func setup(member_id: String = "") -> void:
	_dense = size.x > 0.0 and size.x < 1100.0
	if member_id != "" and not GameState.get_member_by_id(member_id).is_empty():
		_focus_id = member_id
	elif not GameState.get_member_by_id(GameState.selected_guild_member_id).is_empty():
		_focus_id = GameState.selected_guild_member_id
	else:
		_focus_id = _first_member_id()
	_selected_skill = ""
	_rebuild()


func _first_member_id() -> String:
	for m in GameState.members:
		if typeof(m) == TYPE_DICTIONARY and str(m.get("id", "")) != "":
			return str(m.get("id", ""))
	return ""


func _notification(what: int) -> void:
	if what == NOTIFICATION_RESIZED:
		_dense = size.x > 0.0 and size.x < 1100.0


func _rebuild() -> void:
	for c in get_children():
		c.queue_free()
	_card_buttons.clear()
	_demo_sprite = null
	_demo_fx = null
	_demo_timer = null

	_root = HBoxContainer.new()
	_root.set_anchors_preset(Control.PRESET_TOP_LEFT)
	_root.anchor_right = 1.0
	_root.anchor_bottom = 1.0
	_root.offset_left = 0
	_root.offset_top = 0
	_root.offset_right = 0
	_root.offset_bottom = 0
	_root.add_theme_constant_override("separation", 10 if _dense else 14)
	add_child(_root)

	_list_host = VBoxContainer.new()
	_list_host.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_list_host.size_flags_stretch_ratio = 1.35
	_list_host.add_theme_constant_override("separation", 8)
	_root.add_child(_list_host)

	var list_panel := _framed_panel(false)
	list_panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_list_host.add_child(list_panel)
	var list_vb := VBoxContainer.new()
	list_vb.add_theme_constant_override("separation", 10)
	list_panel.add_child(list_vb)
	list_vb.add_child(_lbl("파티원 목록", 18 if not _dense else 15, GOLD_BRIGHT))

	_cards_row = HBoxContainer.new()
	_cards_row.add_theme_constant_override("separation", 8 if _dense else 12)
	_cards_row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_cards_row.size_flags_vertical = Control.SIZE_EXPAND_FILL
	list_vb.add_child(_cards_row)
	_populate_cards()

	var hint := _lbl("ⓘ 파티원을 선택하면 상세 정보를 확인할 수 있습니다.", 11, INK_DIM)
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	list_vb.add_child(hint)

	_detail_host = VBoxContainer.new()
	_detail_host.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_detail_host.size_flags_stretch_ratio = 1.0
	_detail_host.add_theme_constant_override("separation", 8)
	_root.add_child(_detail_host)

	var detail_panel := _framed_panel(true)
	detail_panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_detail_host.add_child(detail_panel)

	var detail_outer := VBoxContainer.new()
	detail_outer.name = "DetailOuter"
	detail_outer.size_flags_vertical = Control.SIZE_EXPAND_FILL
	detail_outer.add_theme_constant_override("separation", 6)
	detail_panel.add_child(detail_outer)

	_detail_scroll = ScrollContainer.new()
	_detail_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_detail_scroll.size_flags_stretch_ratio = 1.0
	_detail_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	detail_outer.add_child(_detail_scroll)
	var detail_vb := VBoxContainer.new()
	detail_vb.name = "DetailBody"
	detail_vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	detail_vb.add_theme_constant_override("separation", 6)
	_detail_scroll.add_child(detail_vb)

	_populate_detail(detail_vb, detail_outer)
	_build_footer()


func _framed_panel(use_kit: bool) -> PanelContainer:
	var p := PanelContainer.new()
	if use_kit and ResourceLoader.exists(DETAIL_PANEL):
		var sb := StyleBoxTexture.new()
		sb.texture = load(DETAIL_PANEL) as Texture2D
		sb.content_margin_left = 14
		sb.content_margin_right = 14
		sb.content_margin_top = 14
		sb.content_margin_bottom = 14
		p.add_theme_stylebox_override("panel", sb)
	else:
		var sb2 := StyleBoxFlat.new()
		sb2.bg_color = NAVY
		sb2.border_color = GOLD
		sb2.set_border_width_all(2)
		sb2.set_corner_radius_all(6)
		sb2.content_margin_left = 12
		sb2.content_margin_right = 12
		sb2.content_margin_top = 10
		sb2.content_margin_bottom = 10
		p.add_theme_stylebox_override("panel", sb2)
	return p


func _lbl(text: String, font_size: int, color: Color = INK) -> Label:
	return UIStyle.label(text, font_size, color)


func _populate_cards() -> void:
	for c in _cards_row.get_children():
		c.queue_free()
	_card_buttons.clear()
	var members: Array = GameState.members
	if members.is_empty():
		_cards_row.add_child(_lbl("파티원이 없습니다.", 13, INK_DIM))
		return
	for m in members:
		if typeof(m) != TYPE_DICTIONARY:
			continue
		var mid := str(m.get("id", ""))
		if mid == "":
			continue
		var card := _make_member_card(m, mid == _focus_id)
		_cards_row.add_child(card)
		_card_buttons[mid] = card


func _make_member_card(m: Dictionary, selected: bool) -> PanelContainer:
	var mid := str(m.get("id", ""))
	var job := str(m.get("job", ""))
	var panel := PanelContainer.new()
	panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	panel.custom_minimum_size = Vector2(110 if _dense else 140, 220 if _dense else 280)
	var sb := StyleBoxFlat.new()
	sb.bg_color = NAVY_SOFT
	sb.border_color = GOLD_BRIGHT if selected else GOLD
	sb.set_border_width_all(3 if selected else 2)
	sb.set_corner_radius_all(6)
	sb.content_margin_left = 8
	sb.content_margin_right = 8
	sb.content_margin_top = 8
	sb.content_margin_bottom = 8
	if selected:
		sb.shadow_color = Color(GOLD_BRIGHT.r, GOLD_BRIGHT.g, GOLD_BRIGHT.b, 0.45)
		sb.shadow_size = 8
	panel.add_theme_stylebox_override("panel", sb)

	var btn := Button.new()
	btn.flat = true
	btn.focus_mode = Control.FOCUS_NONE
	btn.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	btn.mouse_filter = Control.MOUSE_FILTER_STOP
	btn.pressed.connect(func(): _select_member(mid))
	panel.add_child(btn)

	var vb := VBoxContainer.new()
	vb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vb.add_theme_constant_override("separation", 4)
	vb.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	panel.add_child(vb)

	var portrait := TextureRect.new()
	portrait.mouse_filter = Control.MOUSE_FILTER_IGNORE
	portrait.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	portrait.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	portrait.custom_minimum_size = Vector2(0, 100 if _dense else 130)
	portrait.texture = _card_portrait(job)
	vb.add_child(portrait)

	var name_l := _lbl(str(m.get("name", "")), 15 if not _dense else 13, GOLD_BRIGHT if selected else INK)
	name_l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vb.add_child(name_l)

	var job_row := HBoxContainer.new()
	job_row.alignment = BoxContainer.ALIGNMENT_CENTER
	job_row.add_theme_constant_override("separation", 4)
	job_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vb.add_child(job_row)
	var job_icon := TextureRect.new()
	job_icon.custom_minimum_size = Vector2(22, 22)
	job_icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	job_icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	job_icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var jpath := str(JOB_ICON.get(job, ""))
	if jpath != "" and ResourceLoader.exists(jpath):
		job_icon.texture = load(jpath) as Texture2D
	job_row.add_child(job_icon)
	job_row.add_child(_lbl(UIStyle.job_name(job), 11, INK_DIM))

	vb.add_child(_lbl("Lv.%d" % int(m.get("level", 1)), 12, INK))
	var cp := GameState.get_member_combat_power_value(m)
	vb.add_child(_lbl("CP %s" % GameState.format_combat_power(cp), 12, GOLD))
	return panel


func _card_portrait(job: String) -> Texture2D:
	var path := PORTRAIT_DIR + "portrait_%s.png" % job
	if ResourceLoader.exists(path):
		return load(path) as Texture2D
	return null


func _detail_portrait(job: String) -> Texture2D:
	## Detail panel uses package party_detail art (non-destructive add). Cards keep existing portraits.
	var names := {
		"lord": "portrait_lord_aren.png",
		"tank": "portrait_tank_garen.png",
		"dps": "portrait_dps_risa.png",
		"healer": "portrait_healer_seira.png",
		"mage": "portrait_mage_kai.png",
	}
	var alt := DETAIL_PORTRAIT_DIR + str(names.get(job, ""))
	if alt != DETAIL_PORTRAIT_DIR and ResourceLoader.exists(alt):
		return load(alt) as Texture2D
	var existing := PORTRAIT_DIR + "portrait_%s.png" % job
	if ResourceLoader.exists(existing):
		return load(existing) as Texture2D
	return null


func _select_member(member_id: String) -> void:
	if member_id == "" or member_id == _focus_id:
		return
	_focus_id = member_id
	GameState.select_guild_member(member_id)
	_selected_skill = ""
	_rebuild()


func _populate_detail(vb: VBoxContainer, outer: VBoxContainer) -> void:
	var m := GameState.get_member_by_id(_focus_id)
	if m.is_empty():
		vb.add_child(_lbl("선택된 파티원이 없습니다.", 13, INK_DIM))
		return
	var job := str(m.get("job", ""))
	var preview := GameState.compute_combat_preview(m)

	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 10)
	vb.add_child(head)
	var big := TextureRect.new()
	big.custom_minimum_size = Vector2(96 if _dense else 120, 96 if _dense else 120)
	big.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	big.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	big.texture = _detail_portrait(job)
	head.add_child(big)
	var head_vb := VBoxContainer.new()
	head_vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head_vb.add_theme_constant_override("separation", 4)
	head.add_child(head_vb)
	head_vb.add_child(_lbl(str(m.get("name", "")), 20 if not _dense else 16, GOLD_BRIGHT))
	var job_row := HBoxContainer.new()
	job_row.add_theme_constant_override("separation", 6)
	head_vb.add_child(job_row)
	var ji := TextureRect.new()
	ji.custom_minimum_size = Vector2(28, 28)
	ji.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	ji.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	var jpath := str(JOB_ICON.get(job, ""))
	if jpath != "" and ResourceLoader.exists(jpath):
		ji.texture = load(jpath) as Texture2D
	job_row.add_child(ji)
	job_row.add_child(_lbl(UIStyle.job_name(job), 13, INK))
	head_vb.add_child(_lbl("Lv.%d" % int(m.get("level", 1)), 13, INK))
	head_vb.add_child(_lbl("CP %s" % GameState.format_combat_power(int(preview.get("cp", 0))), 14, GOLD))

	vb.add_child(_lbl("능력치", 14, GOLD))
	vb.add_child(_stat_row(STAT_ICON_HP, "HP", str(int(preview.get("hp", 0)))))
	vb.add_child(_stat_row(STAT_ICON_ATK, "공격력", str(int(preview.get("atk", 0)))))
	vb.add_child(_stat_row(STAT_ICON_DEF, "방어력", str(int(preview.get("def", 0)))))
	vb.add_child(_stat_row(STAT_ICON_MAG, "마법력", str(int(preview.get("matk", 0)))))
	vb.add_child(_stat_row(STAT_ICON_SPD, "속도", str(int(preview.get("spd", 0)))))

	vb.add_child(_lbl("주요 장비", 14, GOLD))
	vb.add_child(_equip_row(m))

	vb.add_child(_lbl("보유 스킬", 14, GOLD))
	var skills: Array = m.get("skills", [])
	if skills.is_empty():
		vb.add_child(_lbl("—", 12, INK_DIM))
		_selected_skill = ""
	else:
		if _selected_skill == "" or not skills.has(_selected_skill):
			_selected_skill = str(skills[0])
		vb.add_child(_skill_row(skills))

	## Keep animation preview pinned under skills (outside scroll) so it stays visible.
	outer.add_child(_lbl("스킬 애니메이션 미리보기", 12, GOLD))
	_demo_host = Control.new()
	_demo_host.custom_minimum_size = Vector2(0, 100 if _dense else 132)
	_demo_host.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_demo_host.clip_contents = true
	var demo_bg := ColorRect.new()
	demo_bg.name = "DemoBg"
	demo_bg.color = Color(0.04, 0.06, 0.10, 1.0)
	demo_bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	demo_bg.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	_demo_host.add_child(demo_bg)
	var demo_border := Panel.new()
	demo_border.name = "DemoBorder"
	demo_border.mouse_filter = Control.MOUSE_FILTER_IGNORE
	demo_border.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	var border_sb := StyleBoxFlat.new()
	border_sb.bg_color = Color(0, 0, 0, 0)
	border_sb.border_color = GOLD
	border_sb.set_border_width_all(1)
	border_sb.set_corner_radius_all(4)
	demo_border.add_theme_stylebox_override("panel", border_sb)
	_demo_host.add_child(demo_border)
	outer.add_child(_demo_host)

	_demo_timer = Timer.new()
	_demo_timer.wait_time = DEMO_LOOP_SEC
	_demo_timer.autostart = false
	_demo_timer.one_shot = false
	add_child(_demo_timer)
	_demo_timer.timeout.connect(_play_skill_demo)
	_demo_host.resized.connect(func():
		if _demo_sprite == null or not is_instance_valid(_demo_sprite):
			_play_skill_demo()
	)
	call_deferred("_play_skill_demo")
	_demo_timer.start()


func _stat_row(icon_path: String, label: String, value: String) -> Control:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	var icon := TextureRect.new()
	icon.custom_minimum_size = Vector2(22, 22)
	icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	if ResourceLoader.exists(icon_path):
		icon.texture = load(icon_path) as Texture2D
	row.add_child(icon)
	var name_l := _lbl(label, 12, INK_DIM)
	name_l.custom_minimum_size = Vector2(56, 0)
	row.add_child(name_l)
	row.add_child(_lbl(value if value != "" else "—", 13, INK))
	return row


func _equip_row(m: Dictionary) -> Control:
	## Game data slots are weapon/armor/accessory. Helmet/boots UI slots stay empty when absent.
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	var eq: Dictionary = m.get("equipment", {}) if typeof(m.get("equipment", {})) == TYPE_DICTIONARY else {}
	## UI shows 4 chrome slots; data only has weapon/armor/accessory (no helmet/boots).
	var slots := [
		{"ui": "weapon", "data": "weapon"},
		{"ui": "armor", "data": "armor"},
		{"ui": "helmet", "data": "accessory"},
		{"ui": "boots", "data": ""},
	]
	for slot in slots:
		var cell := _equip_cell(str(slot["ui"]), eq, str(slot["data"]))
		row.add_child(cell)
	return row


func _equip_cell(ui_slot: String, eq: Dictionary, data_slot: String) -> Control:
	var cell := PanelContainer.new()
	cell.custom_minimum_size = Vector2(56 if _dense else 68, 56 if _dense else 68)
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.22, 0.14, 0.32, 0.85)
	sb.border_color = GOLD
	sb.set_border_width_all(1)
	sb.set_corner_radius_all(4)
	sb.content_margin_left = 4
	sb.content_margin_right = 4
	sb.content_margin_top = 4
	sb.content_margin_bottom = 4
	cell.add_theme_stylebox_override("panel", sb)
	var vb := VBoxContainer.new()
	vb.alignment = BoxContainer.ALIGNMENT_CENTER
	cell.add_child(vb)
	var icon := TextureRect.new()
	icon.custom_minimum_size = Vector2(28, 28)
	icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	var ipath := str(EQUIP_ICON.get(ui_slot, ""))
	if ipath != "" and ResourceLoader.exists(ipath):
		icon.texture = load(ipath) as Texture2D
	vb.add_child(icon)
	var text := "—"
	if data_slot != "":
		var raw = eq.get(data_slot, "")
		var entry: Dictionary = {"id": "", "enhance": 0}
		if typeof(raw) == TYPE_DICTIONARY:
			entry = {"id": str(raw.get("id", "")), "enhance": int(raw.get("enhance", 0))}
		elif str(raw) != "":
			entry = {"id": str(raw), "enhance": 0}
		if str(entry.get("id", "")) != "":
			var item := GameState.get_item(str(entry.get("id", "")))
			var enh := int(entry.get("enhance", 0))
			if not item.is_empty():
				text = "+%d" % enh if enh > 0 else str(item.get("name", entry.get("id", "")))
			else:
				text = "+%d" % enh if enh > 0 else str(entry.get("id", ""))
	vb.add_child(_lbl(text, 10, INK))
	return cell


func _skill_row(skills: Array) -> Control:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	for raw in skills:
		var sname := str(raw)
		var btn := Button.new()
		btn.toggle_mode = true
		btn.button_pressed = (sname == _selected_skill)
		btn.custom_minimum_size = Vector2(56 if _dense else 64, 56 if _dense else 64)
		btn.tooltip_text = sname
		UIStyle.apply_button(btn)
		var meta: Dictionary = SKILL_META.get(sname, {})
		var ipath := str(meta.get("icon", ""))
		if ipath != "" and ResourceLoader.exists(ipath):
			btn.icon = load(ipath) as Texture2D
			btn.expand_icon = true
			btn.text = ""
		else:
			btn.text = sname.substr(0, 2)
		var name_copy := sname
		btn.pressed.connect(func(): _select_skill(name_copy))
		row.add_child(btn)
	return row


func _select_skill(skill_name: String) -> void:
	if skill_name == "":
		return
	_selected_skill = skill_name
	var body := _detail_scroll.get_node_or_null("DetailBody") as VBoxContainer
	if body:
		_rebuild()
	else:
		_play_skill_demo()


func _play_skill_demo() -> void:
	if _demo_host == null or not is_instance_valid(_demo_host):
		return
	for c in _demo_host.get_children():
		if c is AnimatedSprite2D:
			c.queue_free()
	_demo_sprite = null
	_demo_fx = null
	var m := GameState.get_member_by_id(_focus_id)
	if m.is_empty():
		return
	var job := str(m.get("job", "dps"))
	var meta: Dictionary = SKILL_META.get(_selected_skill, {})
	var demo := str(meta.get("demo", "idle"))
	var fx_kind := str(meta.get("fx", ""))
	var frames := SpriteFactory.ally_frames(job)
	if frames == null:
		return
	var anim := StringName(demo)
	if not frames.has_animation(anim):
		anim = &"idle" if frames.has_animation("idle") else &""
	if anim == &"":
		return
	var host_w := maxf(maxf(_demo_host.size.x, _demo_host.get_combined_minimum_size().x), 200.0)
	var host_h := maxf(maxf(_demo_host.size.y, _demo_host.custom_minimum_size.y), 120.0)
	_demo_sprite = AnimatedSprite2D.new()
	_demo_sprite.z_index = 2
	_demo_sprite.sprite_frames = frames
	_demo_sprite.animation = anim
	_demo_sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_demo_sprite.scale = Vector2(1.6, 1.6) if _dense else Vector2(2.0, 2.0)
	_demo_sprite.position = Vector2(host_w * 0.36, host_h * 0.78)
	_demo_sprite.centered = true
	_demo_host.add_child(_demo_sprite)
	_demo_sprite.play()
	var caption := _demo_host.get_node_or_null("DemoCaption") as Label
	if caption == null:
		caption = _lbl("", 11, GOLD_BRIGHT)
		caption.name = "DemoCaption"
		caption.z_index = 4
		caption.position = Vector2(8, 6)
		_demo_host.add_child(caption)
	caption.text = _selected_skill if _selected_skill != "" else "—"
	if anim == &"attack":
		_demo_sprite.animation_finished.connect(func():
			if is_instance_valid(_demo_sprite):
				_demo_sprite.animation = &"idle"
				_demo_sprite.play()
		, CONNECT_ONE_SHOT)
	if fx_kind != "":
		var fx_frames := SpriteFactory.vfx_frames(fx_kind)
		if fx_frames != null and fx_frames.has_animation("play"):
			_demo_fx = AnimatedSprite2D.new()
			_demo_fx.z_index = 3
			_demo_fx.sprite_frames = fx_frames
			_demo_fx.animation = &"play"
			_demo_fx.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
			_demo_fx.scale = Vector2(1.2, 1.2) if _dense else Vector2(1.5, 1.5)
			_demo_fx.position = Vector2(host_w * 0.66, host_h * 0.45)
			_demo_fx.centered = true
			_demo_host.add_child(_demo_fx)
			_demo_fx.play()


func _build_footer() -> void:
	var foot := HBoxContainer.new()
	foot.alignment = BoxContainer.ALIGNMENT_END
	foot.add_theme_constant_override("separation", 10)
	_detail_host.add_child(foot)

	var equip_btn := Button.new()
	equip_btn.text = "장비 관리"
	equip_btn.custom_minimum_size = Vector2(120, 40)
	UIStyle.apply_button(equip_btn)
	if ResourceLoader.exists(ACTION_HOME):
		equip_btn.icon = load(ACTION_HOME) as Texture2D
		equip_btn.expand_icon = true
	equip_btn.pressed.connect(func(): SceneRouter.go_facility("blacksmith"))
	foot.add_child(equip_btn)

	var close_btn := Button.new()
	close_btn.text = "닫기"
	close_btn.custom_minimum_size = Vector2(100, 40)
	UIStyle.apply_button(close_btn)
	if ResourceLoader.exists(ACTION_CANCEL):
		close_btn.icon = load(ACTION_CANCEL) as Texture2D
		close_btn.expand_icon = true
	close_btn.pressed.connect(func(): closed.emit())
	foot.add_child(close_btn)
