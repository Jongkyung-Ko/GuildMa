extends Control
class_name PartyMemberInfoPanel

## Guild Hall — party member info / detail screen (mockup layout, live GameState data).
## Does not replace PartyFormationPanel. Skill preview is SpriteFactory loop only.

signal closed

const PORTRAIT_DIR := "res://assets/sprites/characters/"
const DETAIL_PORTRAIT_DIR := "res://assets/sprites/characters/party_detail/"
const CP_ICON := "res://assets/ui/party/summary_icons/icon_combat.png"

const JOB_ICON := {
	"lord": "res://assets/icons/job/job_leader.png",
	"tank": "res://assets/icons/job/job_tank.png",
	"dps": "res://assets/icons/job/job_dealer.png",
	"healer": "res://assets/icons/job/job_healer.png",
	"mage": "res://assets/icons/job/job_mage.png",
}

const DETAIL_PORTRAIT_FILE := {
	"lord": "portrait_lord_aren.png",
	"tank": "portrait_tank_garen.png",
	"dps": "portrait_dps_risa.png",
	"healer": "portrait_healer_seira.png",
	"mage": "portrait_mage_kai.png",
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

const NAVY := Color(0.07, 0.09, 0.16, 0.97)
const NAVY_SOFT := Color(0.10, 0.12, 0.20, 0.96)
const GOLD := Color(0.82, 0.68, 0.32)
const GOLD_BRIGHT := Color(1.0, 0.88, 0.45)
const INK := Color(0.97, 0.95, 0.90)
const INK_DIM := Color(0.74, 0.72, 0.66)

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
var _demo_caption: Label
var _card_buttons: Dictionary = {}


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
	_root.add_theme_constant_override("separation", 12 if _dense else 16)
	add_child(_root)

	_list_host = VBoxContainer.new()
	_list_host.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	## Give the detail column more width so the skill demo stage is not a ~256px strip.
	_list_host.size_flags_stretch_ratio = 1.05
	_list_host.add_theme_constant_override("separation", 8)
	_root.add_child(_list_host)

	var list_panel := _framed_panel(false)
	list_panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_list_host.add_child(list_panel)
	var list_vb := VBoxContainer.new()
	list_vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	list_vb.size_flags_vertical = Control.SIZE_EXPAND_FILL
	list_vb.add_theme_constant_override("separation", 10)
	list_panel.add_child(list_vb)

	var title_row := HBoxContainer.new()
	title_row.add_theme_constant_override("separation", 6)
	list_vb.add_child(title_row)
	title_row.add_child(_lbl("파티원 목록", 17 if not _dense else 14, GOLD_BRIGHT))

	## Cards start from the top (not vertically centered).
	_cards_row = HBoxContainer.new()
	_cards_row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_cards_row.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	_cards_row.add_theme_constant_override("separation", 10 if _dense else 14)
	_cards_row.alignment = BoxContainer.ALIGNMENT_CENTER
	list_vb.add_child(_cards_row)
	_populate_cards()

	var cards_spacer := Control.new()
	cards_spacer.size_flags_vertical = Control.SIZE_EXPAND_FILL
	cards_spacer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	list_vb.add_child(cards_spacer)

	var hint := _lbl("ⓘ 파티원을 선택하면 상세 정보를 확인할 수 있습니다.", 11, INK_DIM)
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	list_vb.add_child(hint)

	_detail_host = VBoxContainer.new()
	_detail_host.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_detail_host.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_detail_host.size_flags_stretch_ratio = 1.35
	_detail_host.add_theme_constant_override("separation", 6)
	_root.add_child(_detail_host)

	var detail_panel := _framed_panel(true)
	detail_panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_detail_host.add_child(detail_panel)

	## Upper content scrolls inside a Control host (so ScrollContainer min-size
	## does not eat the pinned demo/footer height). Demo + buttons stay visible.
	var detail_outer := VBoxContainer.new()
	detail_outer.name = "DetailOuter"
	detail_outer.size_flags_vertical = Control.SIZE_EXPAND_FILL
	detail_outer.add_theme_constant_override("separation", 6 if _dense else 8)
	detail_panel.add_child(detail_outer)

	var scroll_host := Control.new()
	scroll_host.name = "DetailScrollHost"
	scroll_host.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll_host.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll_host.clip_contents = true
	detail_outer.add_child(scroll_host)

	_detail_scroll = ScrollContainer.new()
	_detail_scroll.name = "DetailScroll"
	_detail_scroll.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	_detail_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_detail_scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
	scroll_host.add_child(_detail_scroll)

	var scroll_body := VBoxContainer.new()
	scroll_body.name = "DetailScrollBody"
	scroll_body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll_body.add_theme_constant_override("separation", 6 if _dense else 8)
	_detail_scroll.add_child(scroll_body)

	_populate_detail(scroll_body)
	## Skill preview stays pinned under the scroll (visually under 보유 스킬)
	## so the animation box is never cropped by the ScrollContainer viewport.
	var compact_demo := _dense
	_build_demo_section(detail_outer, compact_demo)
	## Action buttons stay pinned at the bottom of the framed panel.
	_build_footer_into(detail_outer)


func _framed_panel(use_kit: bool) -> PanelContainer:
	## Mockup uses dark navy + thin gold chrome. Avoid stretching kit detail_panel.png
	## as StyleBoxTexture (its center ornament becomes a giant overlapping crest).
	var p := PanelContainer.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = NAVY if not use_kit else Color(0.06, 0.07, 0.12, 0.98)
	sb.border_color = GOLD
	sb.set_border_width_all(2)
	sb.set_corner_radius_all(8)
	## Extra inset so portrait/name sit clearly inside the panel chrome.
	if use_kit:
		sb.content_margin_left = 16
		sb.content_margin_right = 16
		sb.content_margin_top = 12
		sb.content_margin_bottom = 10
	else:
		sb.content_margin_left = 14
		sb.content_margin_right = 14
		sb.content_margin_top = 12
		sb.content_margin_bottom = 12
	p.add_theme_stylebox_override("panel", sb)
	return p


func _lbl(text: String, font_size: int, color: Color = INK) -> Label:
	var l := UIStyle.label(text, font_size, color)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l


func _tex(path: String, size: Vector2) -> TextureRect:
	var tr := TextureRect.new()
	tr.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tr.custom_minimum_size = size
	tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	if path != "" and ResourceLoader.exists(path):
		tr.texture = load(path) as Texture2D
	return tr


func _party_portrait(job: String) -> Texture2D:
	## Same illustrated portrait for cards and detail (package party_detail).
	var fname := str(DETAIL_PORTRAIT_FILE.get(job, ""))
	var alt := DETAIL_PORTRAIT_DIR + fname
	if fname != "" and ResourceLoader.exists(alt):
		return load(alt) as Texture2D
	var existing := PORTRAIT_DIR + "portrait_%s.png" % job
	if ResourceLoader.exists(existing):
		return load(existing) as Texture2D
	return null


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
	## Compact mockup card: square portrait + tight meta block (no vertical stretch).
	var mid := str(m.get("id", ""))
	var job := str(m.get("job", ""))
	## Mockup card: portrait dominates (~square), then name / job / Lv / CP — fixed height.
	var card_w := 124.0 if _dense else 152.0
	var portrait_side := card_w - 10.0
	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(card_w, 0)
	panel.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	panel.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.08, 0.09, 0.14, 0.98)
	sb.border_color = GOLD_BRIGHT if selected else Color(0.58, 0.50, 0.30)
	sb.set_border_width_all(3 if selected else 2)
	sb.set_corner_radius_all(8)
	sb.content_margin_left = 5
	sb.content_margin_right = 5
	sb.content_margin_top = 5
	sb.content_margin_bottom = 8
	if selected:
		sb.shadow_color = Color(1.0, 0.75, 0.25, 0.65)
		sb.shadow_size = 12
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
	portrait.custom_minimum_size = Vector2(portrait_side, portrait_side)
	portrait.texture = _party_portrait(job)
	vb.add_child(portrait)

	var name_l := _lbl(str(m.get("name", "")), 16 if not _dense else 13, INK)
	name_l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vb.add_child(name_l)

	var job_row := HBoxContainer.new()
	job_row.alignment = BoxContainer.ALIGNMENT_CENTER
	job_row.add_theme_constant_override("separation", 5)
	job_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vb.add_child(job_row)
	job_row.add_child(_tex(str(JOB_ICON.get(job, "")), Vector2(20, 20)))
	job_row.add_child(_lbl(UIStyle.job_name(job), 12, INK))

	var lv := _lbl("Lv.%d" % int(m.get("level", 1)), 12, INK)
	lv.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vb.add_child(lv)

	var cp_row := HBoxContainer.new()
	cp_row.alignment = BoxContainer.ALIGNMENT_CENTER
	cp_row.add_theme_constant_override("separation", 4)
	cp_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vb.add_child(cp_row)
	cp_row.add_child(_tex(CP_ICON, Vector2(16, 16)))
	var cp := GameState.get_member_combat_power_value(m)
	cp_row.add_child(_lbl("CP %s" % GameState.format_combat_power(cp), 13, GOLD_BRIGHT))
	return panel


func _select_member(member_id: String) -> void:
	if member_id == "" or member_id == _focus_id:
		return
	_focus_id = member_id
	GameState.select_guild_member(member_id)
	_selected_skill = ""
	_rebuild()


func _portrait_frame(tex: Texture2D, port_w: float, port_h: float) -> Control:
	## Portrait drawn first; thin gold chrome drawn on top so art sits under the frame.
	var host := Control.new()
	host.custom_minimum_size = Vector2(port_w, port_h)
	host.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	host.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	host.clip_contents = true
	var bg := ColorRect.new()
	bg.color = Color(0.04, 0.05, 0.08, 1.0)
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bg.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	host.add_child(bg)
	var big := TextureRect.new()
	big.mouse_filter = Control.MOUSE_FILTER_IGNORE
	big.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	big.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	big.texture = tex
	big.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	host.add_child(big)
	var border := Panel.new()
	border.mouse_filter = Control.MOUSE_FILTER_IGNORE
	border.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0, 0, 0, 0)
	sb.border_color = Color(0.78, 0.64, 0.30)
	sb.set_border_width_all(2)
	sb.set_corner_radius_all(3)
	border.add_theme_stylebox_override("panel", sb)
	host.add_child(border)
	return host


func _populate_detail(scroll_body: VBoxContainer) -> void:
	var m := GameState.get_member_by_id(_focus_id)
	if m.is_empty():
		scroll_body.add_child(_lbl("선택된 파티원이 없습니다.", 13, INK_DIM))
		return
	var job := str(m.get("job", ""))
	var preview := GameState.compute_combat_preview(m)
	## Compact only on dense (narrow) layouts — short body height alone must not
	## shrink the skill demo until feet clip.
	var compact := _dense

	scroll_body.add_child(_lbl("파티원 상세 정보", 14 if not compact else 12, GOLD_BRIGHT))

	## Mockup head: landscape portrait under its own gold frame; name block top-aligned beside it.
	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 14 if not compact else 10)
	head.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	head.alignment = BoxContainer.ALIGNMENT_BEGIN
	scroll_body.add_child(head)

	## Landscape crop like the mockup (wider than tall), clearly inset from panel chrome.
	var port_w := 160.0 if compact else 200.0
	var port_h := 100.0 if compact else 126.0
	head.add_child(_portrait_frame(_party_portrait(job), port_w, port_h))

	var head_vb := VBoxContainer.new()
	head_vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head_vb.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	head_vb.add_theme_constant_override("separation", 8 if not compact else 5)
	head.add_child(head_vb)

	var name_row := HBoxContainer.new()
	name_row.add_theme_constant_override("separation", 8)
	name_row.alignment = BoxContainer.ALIGNMENT_BEGIN
	head_vb.add_child(name_row)
	name_row.add_child(_tex(str(JOB_ICON.get(job, "")), Vector2(28 if compact else 34, 28 if compact else 34)))
	name_row.add_child(_lbl(str(m.get("name", "")), 22 if not compact else 18, INK))

	var job_lv := HBoxContainer.new()
	job_lv.add_theme_constant_override("separation", 8)
	head_vb.add_child(job_lv)
	job_lv.add_child(_tex(str(JOB_ICON.get(job, "")), Vector2(18, 18)))
	job_lv.add_child(_lbl(UIStyle.job_name(job), 13 if not compact else 12, INK))
	job_lv.add_child(_lbl("Lv.%d" % int(m.get("level", 1)), 13 if not compact else 12, INK))

	var cp_row := HBoxContainer.new()
	cp_row.add_theme_constant_override("separation", 6)
	head_vb.add_child(cp_row)
	cp_row.add_child(_tex(CP_ICON, Vector2(20 if compact else 22, 20 if compact else 22)))
	cp_row.add_child(_lbl("CP %s" % GameState.format_combat_power(int(preview.get("cp", 0))), 17 if not compact else 14, GOLD_BRIGHT))

	var mid := HBoxContainer.new()
	mid.add_theme_constant_override("separation", 12)
	mid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll_body.add_child(mid)

	var stats_col := VBoxContainer.new()
	stats_col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	stats_col.add_theme_constant_override("separation", 3)
	mid.add_child(stats_col)
	stats_col.add_child(_stat_row(STAT_ICON_HP, "HP", str(int(preview.get("hp", 0))), compact))
	stats_col.add_child(_stat_row(STAT_ICON_ATK, "공격력", str(int(preview.get("atk", 0))), compact))
	stats_col.add_child(_stat_row(STAT_ICON_DEF, "방어력", str(int(preview.get("def", 0))), compact))
	stats_col.add_child(_stat_row(STAT_ICON_MAG, "마법력", str(int(preview.get("matk", 0))), compact))
	stats_col.add_child(_stat_row(STAT_ICON_SPD, "속도", str(int(preview.get("spd", 0))), compact))

	var eq_col := VBoxContainer.new()
	eq_col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	eq_col.add_theme_constant_override("separation", 4)
	mid.add_child(eq_col)
	eq_col.add_child(_lbl("주요 장비", 12, GOLD))
	eq_col.add_child(_equip_grid(m, compact))

	var skills: Array = m.get("skills", [])
	if _selected_skill == "" or (not skills.is_empty() and not skills.has(_selected_skill)):
		_selected_skill = str(skills[0]) if not skills.is_empty() else ""
	scroll_body.add_child(_lbl("보유 스킬", 12, GOLD))
	if skills.is_empty():
		scroll_body.add_child(_lbl("—", 12, INK_DIM))
	else:
		scroll_body.add_child(_skill_row(skills, compact))


func _build_demo_section(host: VBoxContainer, compact: bool = false) -> void:
	## Plain Control host: opaque-aware center-fit keeps the full body inside the gold box
	## (web-safe — avoids SubViewport stretch quirks on GitHub Pages).
	var wrap := VBoxContainer.new()
	wrap.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	wrap.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	wrap.add_theme_constant_override("separation", 4)
	host.add_child(wrap)
	wrap.add_child(_lbl("스킬 애니메이션 미리보기", 11, GOLD))

	_demo_host = Control.new()
	## Room for opaque combat body (~87–100px) at ~1.4–1.7× with padding.
	_demo_host.custom_minimum_size = Vector2(0, 210 if compact else 280)
	_demo_host.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_demo_host.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	## false: wide combat canvases may extend past the box; opaque body is center-fitted inside.
	_demo_host.clip_contents = false

	var demo_bg := ColorRect.new()
	demo_bg.color = Color(0.04, 0.06, 0.10, 1.0)
	demo_bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	demo_bg.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	_demo_host.add_child(demo_bg)
	var demo_border := Panel.new()
	demo_border.mouse_filter = Control.MOUSE_FILTER_IGNORE
	demo_border.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	var border_sb := StyleBoxFlat.new()
	border_sb.bg_color = Color(0, 0, 0, 0)
	border_sb.border_color = GOLD
	border_sb.set_border_width_all(1)
	demo_border.add_theme_stylebox_override("panel", border_sb)
	_demo_host.add_child(demo_border)
	wrap.add_child(_demo_host)

	_demo_caption = _lbl("", 11, GOLD_BRIGHT)
	_demo_caption.name = "DemoCaption"
	_demo_caption.position = Vector2(8, 6)
	_demo_caption.z_index = 4
	_demo_caption.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_demo_host.add_child(_demo_caption)

	var demo_tail := Control.new()
	demo_tail.custom_minimum_size = Vector2(0, 10 if compact else 14)
	demo_tail.mouse_filter = Control.MOUSE_FILTER_IGNORE
	wrap.add_child(demo_tail)

	_demo_timer = Timer.new()
	_demo_timer.wait_time = DEMO_LOOP_SEC
	_demo_timer.one_shot = false
	add_child(_demo_timer)
	_demo_timer.timeout.connect(_play_skill_demo)
	_demo_host.resized.connect(_refit_demo_sprites)
	call_deferred("_play_skill_demo")
	_demo_timer.start()


func _stat_row(icon_path: String, label: String, value: String, compact: bool = false) -> Control:
	var wrap := VBoxContainer.new()
	wrap.add_theme_constant_override("separation", 2)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 6)
	row.add_child(_tex(icon_path, Vector2(22 if compact else 26, 22 if compact else 26)))
	var name_l := _lbl(label, 11 if compact else 12, INK)
	name_l.custom_minimum_size = Vector2(44 if compact else 52, 0)
	row.add_child(name_l)
	var val := _lbl(value if value != "" else "—", 13 if compact else 15, INK)
	val.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	val.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	row.add_child(val)
	wrap.add_child(row)
	## Mockup uses faint horizontal rules between stats.
	var rule := ColorRect.new()
	rule.custom_minimum_size = Vector2(0, 1)
	rule.color = Color(0.45, 0.40, 0.28, 0.45)
	rule.mouse_filter = Control.MOUSE_FILTER_IGNORE
	wrap.add_child(rule)
	return wrap


func _equip_grid(m: Dictionary, compact: bool = false) -> Control:
	## Explicit 2×2: weapon/armor on row 1, helmet/boots on row 2.
	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 6)
	grid.add_theme_constant_override("v_separation", 6)
	var eq: Dictionary = m.get("equipment", {}) if typeof(m.get("equipment", {})) == TYPE_DICTIONARY else {}
	var slots := [
		{"ui": "weapon", "data": "weapon"},
		{"ui": "armor", "data": "armor"},
		{"ui": "helmet", "data": "accessory"},
		{"ui": "boots", "data": ""},
	]
	for slot in slots:
		grid.add_child(_equip_cell(str(slot["ui"]), eq, str(slot["data"]), compact))
	return grid


func _equip_cell(ui_slot: String, eq: Dictionary, data_slot: String, compact: bool = false) -> Control:
	var cell := PanelContainer.new()
	var side := 42.0 if compact else 48.0
	cell.custom_minimum_size = Vector2(side, side + 14.0)
	cell.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	cell.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.20, 0.12, 0.30, 0.92)
	sb.border_color = Color(0.72, 0.42, 0.85)
	sb.set_border_width_all(1)
	sb.set_corner_radius_all(4)
	sb.content_margin_left = 2
	sb.content_margin_right = 2
	sb.content_margin_top = 2
	sb.content_margin_bottom = 2
	cell.add_theme_stylebox_override("panel", sb)
	var vb := VBoxContainer.new()
	vb.alignment = BoxContainer.ALIGNMENT_CENTER
	vb.add_theme_constant_override("separation", 1)
	cell.add_child(vb)
	vb.add_child(_tex(str(EQUIP_ICON.get(ui_slot, "")), Vector2(24 if compact else 28, 24 if compact else 28)))
	var text := "—"
	if data_slot != "":
		var raw = eq.get(data_slot, "")
		var entry := {"id": "", "enhance": 0}
		if typeof(raw) == TYPE_DICTIONARY:
			entry = {"id": str(raw.get("id", "")), "enhance": int(raw.get("enhance", 0))}
		elif str(raw) != "":
			entry = {"id": str(raw), "enhance": 0}
		if str(entry.get("id", "")) != "":
			var enh := int(entry.get("enhance", 0))
			text = "+%d" % enh if enh > 0 else "장착"
	var tl := _lbl(text, 9, INK)
	tl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vb.add_child(tl)
	return cell


func _skill_row(skills: Array, compact: bool = false) -> Control:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	for raw in skills:
		var sname := str(raw)
		var cell := VBoxContainer.new()
		cell.add_theme_constant_override("separation", 2)
		var btn := Button.new()
		btn.toggle_mode = true
		btn.button_pressed = (sname == _selected_skill)
		var sz := 46.0 if compact else 54.0
		btn.custom_minimum_size = Vector2(sz, sz)
		btn.tooltip_text = sname
		btn.focus_mode = Control.FOCUS_NONE
		var style_n := StyleBoxFlat.new()
		style_n.bg_color = Color(0.08, 0.09, 0.14, 1.0)
		style_n.border_color = GOLD_BRIGHT if sname == _selected_skill else Color(0.35, 0.32, 0.22)
		style_n.set_border_width_all(2 if sname == _selected_skill else 1)
		style_n.set_corner_radius_all(6)
		btn.add_theme_stylebox_override("normal", style_n)
		btn.add_theme_stylebox_override("hover", style_n)
		btn.add_theme_stylebox_override("pressed", style_n)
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
		cell.add_child(btn)
		var caption := _lbl(sname, 9 if compact else 10, INK_DIM)
		caption.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		cell.add_child(caption)
		row.add_child(cell)
	return row


func _select_skill(skill_name: String) -> void:
	if skill_name == "":
		return
	_selected_skill = skill_name
	_rebuild()


func _load_texture_image(tex: Texture2D) -> Image:
	if tex == null:
		return null
	var img: Image = tex.get_image()
	if img != null and not img.is_empty():
		return img
	var path := tex.resource_path
	if path == "" and tex is AtlasTexture:
		var atlas := (tex as AtlasTexture).atlas
		if atlas != null:
			path = atlas.resource_path
	if path.begins_with("res://") and ResourceLoader.exists(path):
		var abs_path := ProjectSettings.globalize_path(path)
		if FileAccess.file_exists(abs_path):
			var loaded := Image.load_from_file(abs_path)
			if loaded != null and not loaded.is_empty():
				return loaded
	return null


func _texture_opaque_rect(tex: Texture2D) -> Rect2:
	## Tight alpha bbox so wide foot-aligned combat canvases don't leave the body half-off.
	if tex == null:
		return Rect2()
	var img := _load_texture_image(tex)
	if img == null or img.is_empty():
		return Rect2(0, 0, tex.get_width(), tex.get_height())
	if img.get_format() != Image.FORMAT_RGBA8:
		img = img.duplicate()
		img.convert(Image.FORMAT_RGBA8)
	var w := img.get_width()
	var h := img.get_height()
	var min_x := w
	var min_y := h
	var max_x := -1
	var max_y := -1
	for y in h:
		for x in w:
			if img.get_pixel(x, y).a > 0.12:
				min_x = mini(min_x, x)
				min_y = mini(min_y, y)
				max_x = maxi(max_x, x)
				max_y = maxi(max_y, y)
	if max_x < min_x:
		return Rect2(0, 0, w, h)
	return Rect2(min_x, min_y, max_x - min_x + 1, max_y - min_y + 1)


func _anim_union_opaque_rect(frames: SpriteFrames, anim: StringName) -> Rect2:
	var union := Rect2()
	var count := frames.get_frame_count(anim)
	for i in count:
		var tex := frames.get_frame_texture(anim, i)
		var r := _texture_opaque_rect(tex)
		if r.size == Vector2.ZERO:
			continue
		union = r if union.size == Vector2.ZERO else union.merge(r)
	if union.size == Vector2.ZERO:
		var fallback := frames.get_frame_texture(anim, 0)
		if fallback != null:
			return Rect2(0, 0, fallback.get_width(), fallback.get_height())
	return union


func _demo_stage_size() -> Vector2:
	if _demo_host == null or not is_instance_valid(_demo_host):
		return Vector2(240, 280)
	## Prefer the real laid-out size; fall back to minimum when first building.
	var w := _demo_host.size.x
	var h := _demo_host.size.y
	if w < 8.0:
		w = maxf(_demo_host.custom_minimum_size.x, 200.0)
	if h < 8.0:
		h = maxf(_demo_host.custom_minimum_size.y, 200.0)
	return Vector2(w, h)


func _demo_layout_metrics(frames: SpriteFrames, anim: StringName) -> Dictionary:
	## Center-fit opaque combat pixels inside the demo host (not the full wide canvas).
	var stage := _demo_stage_size()
	var pad_x := 20.0
	var pad_y := 26.0  ## leave room for caption at top + foot clearance
	var usable := Vector2(maxi(stage.x - pad_x * 2.0, 32.0), maxi(stage.y - pad_y * 2.0, 32.0))
	var opaque := _anim_union_opaque_rect(frames, anim)
	var frame_tex := frames.get_frame_texture(anim, 0)
	var tex_size := Vector2(frame_tex.get_width(), frame_tex.get_height()) if frame_tex else opaque.size
	var content := opaque.size if opaque.size.x > 1.0 and opaque.size.y > 1.0 else tex_size
	var scale_x := usable.x / maxf(content.x, 1.0)
	var scale_y := usable.y / maxf(content.y, 1.0)
	## 92% of max fit keeps a clear margin so attack arcs stay inside the gold box.
	var use_scale := minf(scale_x, scale_y) * 0.92
	use_scale = clampf(use_scale, 0.7, 1.75 if not _dense else 1.45)
	var tex_center := tex_size * 0.5
	var opaque_center := opaque.position + opaque.size * 0.5 if opaque.size.x > 1.0 else tex_center
	## Slightly below geometric center so caption doesn't collide with ears/hair.
	var stage_center := Vector2(stage.x * 0.5, stage.y * 0.52)
	var sprite_pos := stage_center - (opaque_center - tex_center) * use_scale
	var fx_pos := sprite_pos + Vector2(content.x * use_scale * 0.35, -content.y * use_scale * 0.05)
	return {
		"scale": use_scale,
		"sprite_pos": sprite_pos,
		"fx_pos": fx_pos,
		"opaque": opaque,
		"stage": stage,
	}


func _clear_demo_sprites() -> void:
	if _demo_host == null or not is_instance_valid(_demo_host):
		return
	for c in _demo_host.get_children():
		if c is AnimatedSprite2D:
			c.queue_free()
	_demo_sprite = null
	_demo_fx = null


func _refit_demo_sprites() -> void:
	if _demo_host == null or not is_instance_valid(_demo_host):
		return
	if _demo_sprite == null or not is_instance_valid(_demo_sprite) or _demo_sprite.sprite_frames == null:
		_play_skill_demo()
		return
	var layout := _demo_layout_metrics(_demo_sprite.sprite_frames, _demo_sprite.animation)
	var sc: float = layout["scale"]
	_demo_sprite.scale = Vector2(sc, sc)
	_demo_sprite.position = layout["sprite_pos"]
	if _demo_fx != null and is_instance_valid(_demo_fx):
		_demo_fx.scale = Vector2(sc * 0.9, sc * 0.9)
		_demo_fx.position = layout["fx_pos"]


func _play_skill_demo() -> void:
	if _demo_host == null or not is_instance_valid(_demo_host):
		return
	_clear_demo_sprites()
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
	var layout := _demo_layout_metrics(frames, anim)
	var use_scale: float = layout["scale"]
	_demo_sprite = AnimatedSprite2D.new()
	_demo_sprite.z_index = 2
	_demo_sprite.sprite_frames = frames
	_demo_sprite.animation = anim
	_demo_sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_demo_sprite.scale = Vector2(use_scale, use_scale)
	_demo_sprite.centered = true
	_demo_sprite.position = layout["sprite_pos"]
	_demo_host.add_child(_demo_sprite)
	_demo_sprite.play()
	if _demo_caption != null and is_instance_valid(_demo_caption):
		_demo_caption.text = _selected_skill if _selected_skill != "" else "—"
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
			_demo_fx.scale = Vector2(use_scale * 0.9, use_scale * 0.9)
			_demo_fx.position = layout["fx_pos"]
			_demo_fx.centered = true
			_demo_host.add_child(_demo_fx)
			_demo_fx.play()


func _build_footer_into(host: VBoxContainer) -> void:
	var foot := HBoxContainer.new()
	foot.alignment = BoxContainer.ALIGNMENT_END
	foot.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	foot.add_theme_constant_override("separation", 10)
	host.add_child(foot)

	var equip_btn := Button.new()
	equip_btn.text = "장비 관리"
	equip_btn.custom_minimum_size = Vector2(110 if _dense else 120, 34 if _dense else 38)
	UIStyle.apply_button(equip_btn)
	if ResourceLoader.exists(ACTION_HOME):
		equip_btn.icon = load(ACTION_HOME) as Texture2D
		equip_btn.expand_icon = true
	equip_btn.pressed.connect(func(): SceneRouter.go_facility("blacksmith"))
	foot.add_child(equip_btn)

	var close_btn := Button.new()
	close_btn.text = "닫기"
	close_btn.custom_minimum_size = Vector2(90 if _dense else 100, 34 if _dense else 38)
	UIStyle.apply_button(close_btn)
	if ResourceLoader.exists(ACTION_CANCEL):
		close_btn.icon = load(ACTION_CANCEL) as Texture2D
		close_btn.expand_icon = true
	close_btn.pressed.connect(func(): closed.emit())
	foot.add_child(close_btn)
