extends Control
class_name PartyMemberInfoPanel

## Party member info screen — layout ratios from 시안 (1794×876 base).
## Center list ~52.8% / detail ~31.2% of full screen (set by parent); internal
## vertical splits follow the design spec. Keep portrait/frame aspect (no stretch).

const I18n = preload("res://scripts/core/i18n.gd")

signal closed

const PORTRAIT_DIR := "res://assets/sprites/characters/"
const DETAIL_PORTRAIT_DIR := "res://assets/sprites/characters/party_detail/"
const LookCatalogScript = preload("res://scripts/combat/look_catalog.gd")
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

const EQUIP_ICON := {
	"weapon": "res://assets/icons/equipment/equipment_weapon.png",
	"armor": "res://assets/icons/equipment/equipment_armor.png",
	"accessory": "res://assets/items/copper_ring.png",
	"helmet": "res://assets/icons/equipment/equipment_helmet.png",
	"boots": "res://assets/icons/equipment/equipment_boots.png",
}

const EQUIP_SLOT_LABEL := {
	"weapon": "COMMON_WEAPON",
	"armor": "COMMON_ARMOR_2",
	"accessory": "COMMON_ACCESSORY",
}

const SKILL_META := {
	"지휘": {"icon": "res://assets/icons/skill/skill_command.png", "demo": "attack", "fx": "slash"},
	"수비": {"icon": "res://assets/icons/skill/skill_guard.png", "demo": "idle", "fx": ""},
	"돌격": {"icon": "res://assets/icons/skill/skill_slash.png", "demo": "attack", "fx": "slash"},
	"방패 막기": {"icon": "res://assets/icons/skill/core/SK_TNK_001_ICON.png", "act": "res://assets/sprites/skills/actions/SK_TNK_001_ACT.png", "demo": "attack", "fx": "hit"},
	"도발": {"icon": "res://assets/icons/skill/core/SK_TNK_002_ICON.png", "act": "res://assets/sprites/skills/actions/SK_TNK_002_ACT.png", "demo": "attack", "fx": "hit"},
	"견고함": {"icon": "res://assets/icons/skill/core/SK_TNK_003_ICON.png", "act": "res://assets/sprites/skills/actions/SK_TNK_003_ACT.png", "demo": "idle", "fx": ""},
	"연속 베기": {"icon": "res://assets/icons/skill/core/SK_DPS_001_ICON.png", "act": "res://assets/sprites/skills/actions/SK_DPS_001_ACT.png", "demo": "attack", "fx": "slash"},
	"급습": {"icon": "res://assets/icons/skill/core/SK_DPS_002_ICON.png", "act": "res://assets/sprites/skills/actions/SK_DPS_002_ACT.png", "demo": "attack", "fx": "slash"},
	"일섬": {"icon": "res://assets/icons/skill/core/SK_DPS_003_ICON.png", "act": "res://assets/sprites/skills/actions/SK_DPS_003_ACT.png", "demo": "attack", "fx": "slash"},
	"치유": {"icon": "res://assets/icons/skill/core/SK_HLR_001_ICON.png", "act": "res://assets/sprites/skills/actions/SK_HLR_001_ACT.png", "demo": "attack", "fx": "heal"},
	"축복": {"icon": "res://assets/icons/skill/core/SK_HLR_002_ICON.png", "act": "res://assets/sprites/skills/actions/SK_HLR_002_ACT.png", "demo": "attack", "fx": "heal"},
	"보호막": {"icon": "res://assets/icons/skill/core/SK_HLR_003_ICON.png", "act": "res://assets/sprites/skills/actions/SK_HLR_003_ACT.png", "demo": "idle", "fx": ""},
	"마력탄": {"icon": "res://assets/icons/skill/core/SK_MAG_001_ICON.png", "act": "res://assets/sprites/skills/actions/SK_MAG_001_ACT.png", "demo": "attack", "fx": "magic"},
	"화염구": {"icon": "res://assets/icons/skill/core/SK_MAG_002_ICON.png", "act": "res://assets/sprites/skills/actions/SK_MAG_002_ACT.png", "demo": "attack", "fx": "magic"},
	"냉기탄": {"icon": "res://assets/icons/skill/core/SK_MAG_003_ICON.png", "act": "res://assets/sprites/skills/actions/SK_MAG_003_ACT.png", "demo": "attack", "fx": "magic"},
}

const ACTION_HOME := "res://assets/icons/action/action_home.png"
const ACTION_CANCEL := "res://assets/icons/action/action_cancel.png"
const DEMO_BG := "res://assets/backgrounds/combat_bg.png"

const NAVY := Color(0.07, 0.09, 0.16, 0.97)
const GOLD := Color(0.82, 0.68, 0.32)
const GOLD_BRIGHT := Color(1.0, 0.88, 0.45)
const INK := Color(0.97, 0.95, 0.90)
const INK_DIM := Color(0.74, 0.72, 0.66)

## Internal width split of this panel (maps to full-screen 52.8 : 31.2).
const LIST_RATIO := 52.8 / (52.8 + 31.2)
const DETAIL_RATIO := 31.2 / (52.8 + 31.2)

const DEMO_LOOP_SEC := 2.5
const MEMBER_CARDS_PER_ROW := 5

var _focus_id: String = ""
var _selected_skill: String = ""
var _dense: bool = false
## When set, cards/detail read this roster instead of GameState.members.
var _roster_override: Array = []
var _view_only: bool = false
var _members_only: bool = false
var _list_title: String = tr("MEMBER_PARTY_MEMBERS")

var _root: HBoxContainer
var _list_host: VBoxContainer
var _cards_row: GridContainer
var _detail_host: VBoxContainer
var _detail_scroll: ScrollContainer
var _demo_host: Control
var _demo_wrap: VBoxContainer
var _demo_sprite: AnimatedSprite2D
var _demo_fx: AnimatedSprite2D
var _demo_timer: Timer
var _card_buttons: Dictionary = {}
var _detail_panel: PanelContainer
var _equip_picker: Node = null


var _external_roster := false


func setup(member_id: String = "") -> void:
	_external_roster = false
	_roster_override = []
	_view_only = false
	_members_only = false
	_list_title = tr("MEMBER_PARTY_MEMBERS")
	_refresh_dense()
	if member_id != "" and not _lookup_member(member_id).is_empty():
		_focus_id = member_id
	elif not GameState.get_member_by_id(GameState.selected_guild_member_id).is_empty():
		_focus_id = GameState.selected_guild_member_id
	else:
		_focus_id = _first_member_id()
	_selected_skill = ""
	_rebuild()


func setup_external(members: Array, member_id: String = "", view_only: bool = true, members_only: bool = true, list_title: String = tr("COMMON_MEMBER_LIST")) -> void:
	## Browse another guild's roster. Does not change the player's selected member.
	_external_roster = true
	_roster_override = members.duplicate(true)
	_view_only = view_only
	_members_only = members_only
	_list_title = list_title if list_title != "" else tr("COMMON_MEMBER_LIST")
	_refresh_dense()
	if member_id != "" and not _lookup_member(member_id).is_empty():
		_focus_id = member_id
	else:
		_focus_id = _first_member_id()
	_selected_skill = ""
	_rebuild()


func _roster() -> Array:
	if _external_roster:
		return _roster_override
	return GameState.members


func _lookup_member(member_id: String) -> Dictionary:
	if member_id == "":
		return {}
	if _external_roster:
		for m in _roster_override:
			if typeof(m) == TYPE_DICTIONARY and str(m.get("id", "")) == member_id:
				return m
		return {}
	return GameState.get_member_by_id(member_id)


func _first_member_id() -> String:
	for m in _roster():
		if typeof(m) != TYPE_DICTIONARY:
			continue
		if _members_only and str(m.get("job", "")) == "lord":
			continue
		if str(m.get("id", "")) != "":
			return str(m.get("id", ""))
	return ""


func _notification(what: int) -> void:
	if what == NOTIFICATION_RESIZED:
		var was_dense := _dense
		_refresh_dense()
		if _view_only and was_dense != _dense:
			call_deferred("_rebuild")
		else:
			call_deferred("_apply_size_targets")


func _refresh_dense() -> void:
	## canvas_items + expand keeps a tall logical viewport, so short windows
	## (844×390) must be judged from the physical window, not control size.
	if _view_only:
		var win := get_window()
		if win != null:
			var wsz: Vector2i = win.size
			if wsz.x >= 8 and wsz.y >= 8 and wsz.y <= wsz.x:
				_dense = wsz.y <= 420 or float(wsz.x) / float(wsz.y) >= 2.0
				return
	var w := size.x
	var h := size.y
	if w <= 1.0 or h <= 1.0:
		var vp := get_viewport_rect().size
		w = vp.x
		h = vp.y
	_dense = w < 1100.0 or h < 520.0


func _fs(pc: float, mobile: float) -> int:
	return int(mobile if _dense else pc)


func _rebuild() -> void:
	_equip_picker = null
	for c in get_children():
		c.queue_free()
	_card_buttons.clear()
	_demo_sprite = null
	_demo_fx = null
	_demo_timer = null
	_demo_wrap = null
	_detail_panel = null

	_root = HBoxContainer.new()
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.add_theme_constant_override("separation", int(maxf(size.x * 0.008, 8.0)))
	add_child(_root)

	_list_host = VBoxContainer.new()
	_list_host.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_list_host.size_flags_stretch_ratio = LIST_RATIO
	_list_host.add_theme_constant_override("separation", 0)
	_root.add_child(_list_host)

	var list_panel := _framed_panel(false)
	list_panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_list_host.add_child(list_panel)
	var list_vb := VBoxContainer.new()
	list_vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	list_vb.size_flags_vertical = Control.SIZE_EXPAND_FILL
	list_vb.add_theme_constant_override("separation", 10)
	list_panel.add_child(list_vb)

	## 파티원 목록 interior — restore prior top-aligned card row + bottom hint.
	var title_row := HBoxContainer.new()
	title_row.add_theme_constant_override("separation", 6)
	list_vb.add_child(title_row)
	title_row.add_child(_lbl(_list_title, 17 if not _dense else 14, GOLD_BRIGHT))

	## Five cards per row, starting at the top. Further members use the next row.
	var cards_scroll := ScrollContainer.new()
	cards_scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	cards_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	cards_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	cards_scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
	cards_scroll.clip_contents = true
	list_vb.add_child(cards_scroll)
	_cards_row = GridContainer.new()
	_cards_row.name = "MemberCards"
	_cards_row.columns = MEMBER_CARDS_PER_ROW
	_cards_row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_cards_row.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	var card_sep := 10 if _dense else 14
	_cards_row.add_theme_constant_override("h_separation", card_sep)
	_cards_row.add_theme_constant_override("v_separation", card_sep)
	cards_scroll.add_child(_cards_row)
	_populate_cards()

	var hint_txt := tr("MEMBER_CHOOSE_A_MEMBER_TO_SEE_DETAILS") if _view_only else tr("MEMBER_CHOOSE_A_PARTY_MEMBER_TO_SEE")
	var hint := _lbl(hint_txt, 11, INK_DIM)
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	list_vb.add_child(hint)

	_detail_host = VBoxContainer.new()
	_detail_host.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_detail_host.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_detail_host.size_flags_stretch_ratio = DETAIL_RATIO
	_detail_host.add_theme_constant_override("separation", 0)
	_root.add_child(_detail_host)

	_detail_panel = _framed_panel(true)
	_detail_panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_detail_host.add_child(_detail_panel)

	var detail_outer := VBoxContainer.new()
	detail_outer.name = "DetailOuter"
	detail_outer.size_flags_vertical = Control.SIZE_EXPAND_FILL
	detail_outer.add_theme_constant_override("separation", 6 if _dense else 8)
	_detail_panel.add_child(detail_outer)

	## Upper block ~ title+head+stats (~65%); demo ~35%.
	var scroll_host := Control.new()
	scroll_host.name = "DetailScrollHost"
	scroll_host.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll_host.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll_host.size_flags_stretch_ratio = 0.65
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
	## Short landscape overlays cannot fit the skill demo and the close button together.
	if not (_view_only and _dense):
		_build_demo_section(detail_outer)
	_build_footer_into(detail_outer)
	call_deferred("_apply_size_targets")


func _apply_size_targets() -> void:
	_fit_member_card_grid()
	call_deferred("_snap_view_only_card_rows")
	if not is_instance_valid(_demo_host) or not is_instance_valid(_detail_panel):
		return
	## Skill animation ≈ 35% of detail panel height; width 92–94%.
	var dh := maxf(_detail_panel.size.y, 200.0)
	var demo_floor := 96.0 if _dense else 140.0
	var demo_h := clampf(dh * 0.35, demo_floor, 320.0)
	_demo_host.custom_minimum_size = Vector2(0, demo_h)
	_demo_host.size.y = demo_h
	_refit_demo_sprites()


func _fit_member_card_grid() -> void:
	## Five columns, sized so the whole row stays inside the list.
	if not is_instance_valid(_cards_row):
		return
	var sep := 10 if _dense else 14
	_cards_row.add_theme_constant_override("h_separation", sep)
	_cards_row.add_theme_constant_override("v_separation", sep)
	var scroll := _cards_row.get_parent() as Control
	var avail := scroll.size.x if scroll else 0.0
	if avail < 40.0:
		return
	var cap := 124.0 if _dense else 152.0
	var col := (avail - float(sep * (MEMBER_CARDS_PER_ROW - 1)) - 6.0) / float(MEMBER_CARDS_PER_ROW)
	col = clampf(col, 68.0, cap)
	var portrait_side := maxf(col - 10.0, 48.0)
	for card in _cards_row.get_children():
		if not (card is PanelContainer):
			continue
		(card as Control).custom_minimum_size = Vector2(col, 0)
		var portrait := card.find_child("CardPortrait", true, false) as TextureRect
		if portrait:
			portrait.custom_minimum_size = Vector2(portrait_side, portrait_side)


func _snap_view_only_card_rows() -> void:
	## Keep whole member cards visible; leftover height stays above the hint.
	if not _view_only or not is_instance_valid(_cards_row):
		return
	var scroll := _cards_row.get_parent() as ScrollContainer
	if scroll == null:
		return
	var avail := scroll.size.y
	if scroll.has_meta("row_budget"):
		avail = float(scroll.get_meta("row_budget"))
	elif avail >= 40.0:
		scroll.set_meta("row_budget", avail)
	if avail < 40.0:
		return
	var card_h := 0.0
	for card in _cards_row.get_children():
		if card is Control:
			card_h = maxf(card_h, (card as Control).size.y)
	if card_h < 24.0:
		var tries := int(scroll.get_meta("row_snap_tries", 0))
		if tries < 4:
			scroll.set_meta("row_snap_tries", tries + 1)
			call_deferred("_snap_view_only_card_rows")
		return
	var sep := float(10 if _dense else 14)
	var row_h := card_h + sep
	var rows := int(floor((avail + sep) / row_h))
	if rows < 1:
		return
	var fitted := float(rows) * row_h - sep
	if fitted + 1.0 < avail:
		scroll.custom_minimum_size.y = fitted
		scroll.size_flags_vertical = Control.SIZE_SHRINK_BEGIN


func _framed_panel(use_kit: bool) -> PanelContainer:
	var p := PanelContainer.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = NAVY if not use_kit else Color(0.06, 0.07, 0.12, 0.98)
	sb.border_color = GOLD
	sb.set_border_width_all(2)
	sb.set_corner_radius_all(8)
	if use_kit:
		sb.content_margin_left = 14
		sb.content_margin_right = 14
		sb.content_margin_top = 10
		sb.content_margin_bottom = 8
	else:
		sb.content_margin_left = 12
		sb.content_margin_right = 12
		sb.content_margin_top = 10
		sb.content_margin_bottom = 10
	p.add_theme_stylebox_override("panel", sb)
	return p


func _lbl(text: String, font_size: int, color: Color = INK) -> Label:
	var l := UIStyle.label(text, font_size, color)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	## Prefer shrink-to-content so HBox rows keep readable text (clip only when needed).
	l.clip_text = false
	l.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	return l


func _tex(path: String, sz: Vector2) -> TextureRect:
	var tr := TextureRect.new()
	tr.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tr.custom_minimum_size = sz
	tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	if path != "" and ResourceLoader.exists(path):
		tr.texture = load(path) as Texture2D
	return tr


func _load_portrait_tex(path: String) -> Texture2D:
	if path == "":
		return null
	if ResourceLoader.exists(path):
		var loaded := load(path) as Texture2D
		if loaded != null:
			return loaded
	## Import cache can miss newly added PNGs; read the file directly.
	var abs_path := ProjectSettings.globalize_path(path) if path.begins_with("res://") else path
	if FileAccess.file_exists(abs_path):
		var img := Image.load_from_file(abs_path)
		if img != null and not img.is_empty():
			return ImageTexture.create_from_image(img)
	return null


func _party_portrait(job: String, member: Dictionary = {}) -> Texture2D:
	## Same illustrated portrait for cards and detail (package party_detail).
	var custom := _load_portrait_tex(str(member.get("portrait", "")))
	if custom != null:
		return custom
	var fname := str(DETAIL_PORTRAIT_FILE.get(job, ""))
	var alt := _load_portrait_tex(DETAIL_PORTRAIT_DIR + fname) if fname != "" else null
	if alt != null:
		return alt
	return _load_portrait_tex(PORTRAIT_DIR + "portrait_%s.png" % job)


func _populate_cards() -> void:
	for c in _cards_row.get_children():
		c.queue_free()
	_card_buttons.clear()
	var members: Array = _roster()
	if members.is_empty():
		_cards_row.add_child(_lbl(tr("COMMON_NO_MEMBERS") if _view_only else tr("MEMBER_NO_PARTY_MEMBERS"), 13, INK_DIM))
		return
	for m in members:
		if typeof(m) != TYPE_DICTIONARY:
			continue
		if _members_only and str(m.get("job", "")) == "lord":
			continue
		var mid := str(m.get("id", ""))
		if mid == "":
			continue
		var card := _make_member_card(m, mid == _focus_id)
		_cards_row.add_child(card)
		_card_buttons[mid] = card


func _make_member_card(m: Dictionary, selected: bool) -> PanelContainer:
	## Prior mockup card: square portrait + name / job / Lv / CP (top-aligned row).
	var mid := str(m.get("id", ""))
	var job := str(m.get("job", ""))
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

	## PanelContainer fits every child to the same content rect (overlay hit + content).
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
	portrait.name = "CardPortrait"
	portrait.mouse_filter = Control.MOUSE_FILTER_IGNORE
	portrait.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	portrait.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	portrait.custom_minimum_size = Vector2(portrait_side, portrait_side)
	portrait.texture = _party_portrait(job, m)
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
	if not _view_only:
		GameState.select_guild_member(member_id)
	_selected_skill = ""
	_rebuild()


func _portrait_frame(tex: Texture2D, port_w: float, port_h: float) -> Control:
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
	var m := _lookup_member(_focus_id)
	if m.is_empty():
		scroll_body.add_child(_lbl(tr("COMMON_NO_MEMBER_SELECTED") if _view_only else tr("MEMBER_NO_PARTY_MEMBER_SELECTED"), 13, INK_DIM))
		return
	var job := str(m.get("job", ""))
	var preview := GameState.compute_combat_preview(m)
	var compact := _dense

	var detail_title := tr("MEMBER_MEMBER_DETAILS") if _view_only else tr("MEMBER_PARTY_MEMBER_DETAILS")
	scroll_body.add_child(_lbl(detail_title, _fs(18, 14), GOLD_BRIGHT))

	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 14 if not compact else 10)
	head.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	scroll_body.add_child(head)

	## 시안: wide landscape bust next to name / job / CP text.
	var port_w := 160.0 if compact else 210.0
	var port_h := 100.0 if compact else 128.0
	head.add_child(_portrait_frame(_party_portrait(job, m), port_w, port_h))

	var head_vb := VBoxContainer.new()
	head_vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head_vb.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	head_vb.add_theme_constant_override("separation", 8 if not compact else 5)
	head.add_child(head_vb)

	var name_l := _lbl(str(m.get("name", "")), _fs(24, 18), INK)
	name_l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head_vb.add_child(name_l)

	var job_lv := HBoxContainer.new()
	job_lv.add_theme_constant_override("separation", 8)
	job_lv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head_vb.add_child(job_lv)
	job_lv.add_child(_tex(str(JOB_ICON.get(job, "")), Vector2(18, 18)))
	var need := 0
	if GameState.has_method("exp_to_next_level"):
		need = int(GameState.exp_to_next_level(int(m.get("level", 1))))
	var exp_txt := tr("COMMON_MAX") if need <= 0 else "%d/%d" % [int(m.get("exp", 0)), need]
	var job_l := _lbl("%s Lv.%d  EXP %s" % I18n.a([UIStyle.job_name(job), int(m.get("level", 1)), exp_txt]), _fs(16, 13), INK)
	job_l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	job_lv.add_child(job_l)

	var cp_row := HBoxContainer.new()
	cp_row.add_theme_constant_override("separation", 6)
	cp_row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head_vb.add_child(cp_row)
	cp_row.add_child(_tex(CP_ICON, Vector2(20 if compact else 22, 20 if compact else 22)))
	var cp_l := _lbl("CP %s" % GameState.format_combat_power(int(preview.get("cp", 0))), _fs(20, 15), GOLD_BRIGHT)
	cp_l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	cp_row.add_child(cp_l)

	var mid := HBoxContainer.new()
	mid.add_theme_constant_override("separation", 12)
	mid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll_body.add_child(mid)

	var stats_col := VBoxContainer.new()
	stats_col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	stats_col.add_theme_constant_override("separation", 3)
	mid.add_child(stats_col)
	## 시안 shows HP / ATK / DEF prominently.
	stats_col.add_child(_stat_row(STAT_ICON_HP, "HP", str(int(preview.get("hp", 0))), compact))
	stats_col.add_child(_stat_row(STAT_ICON_ATK, tr("COMMON_ATTACK_2"), str(int(preview.get("atk", 0))), compact))
	stats_col.add_child(_stat_row(STAT_ICON_DEF, tr("COMMON_DEFENSE"), str(int(preview.get("def", 0))), compact))

	var eq_col := VBoxContainer.new()
	eq_col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	eq_col.add_theme_constant_override("separation", 4)
	mid.add_child(eq_col)
	eq_col.add_child(_lbl(tr("MEMBER_MAIN_GEAR"), _fs(15, 12), GOLD))
	eq_col.add_child(_equip_grid(m, compact))

	var skills: Array = m.get("skills", [])
	if _selected_skill == "" or (not skills.is_empty() and not skills.has(_selected_skill)):
		_selected_skill = str(skills[0]) if not skills.is_empty() else ""
	## Skills stay available for demo selection but sit above the pinned animation.
	scroll_body.add_child(_lbl(tr("MEMBER_SKILLS_2"), _fs(15, 12), GOLD))
	if skills.is_empty():
		scroll_body.add_child(_lbl("—", 12, INK_DIM))
	else:
		scroll_body.add_child(_skill_row(skills, compact))


func _build_demo_section(host: VBoxContainer) -> void:
	_demo_wrap = VBoxContainer.new()
	_demo_wrap.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_demo_wrap.size_flags_stretch_ratio = 0.35
	_demo_wrap.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_demo_wrap.add_theme_constant_override("separation", 4)
	host.add_child(_demo_wrap)
	_demo_wrap.add_child(_lbl(tr("MEMBER_SKILL_ANIMATION_PREVIEW"), _fs(18, 14), GOLD))

	_demo_host = Control.new()
	_demo_host.custom_minimum_size = Vector2(0, 180 if _dense else 240)
	_demo_host.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_demo_host.size_flags_vertical = Control.SIZE_EXPAND_FILL
	## Contain: never crop character outside the frame.
	_demo_host.clip_contents = true

	## Background and character are separate layers (Contain, no stretch).
	var demo_bg := TextureRect.new()
	demo_bg.name = "DemoBg"
	demo_bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	demo_bg.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	demo_bg.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	demo_bg.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	if ResourceLoader.exists(DEMO_BG):
		demo_bg.texture = load(DEMO_BG) as Texture2D
	else:
		var fallback := ColorRect.new()
		fallback.color = Color(0.04, 0.06, 0.10, 1.0)
		fallback.mouse_filter = Control.MOUSE_FILTER_IGNORE
		fallback.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
		_demo_host.add_child(fallback)
	_demo_host.add_child(demo_bg)
	var demo_dim := ColorRect.new()
	demo_dim.color = Color(0.02, 0.03, 0.06, 0.28)
	demo_dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	demo_dim.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	_demo_host.add_child(demo_dim)
	var demo_border := Panel.new()
	demo_border.mouse_filter = Control.MOUSE_FILTER_IGNORE
	demo_border.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	var border_sb := StyleBoxFlat.new()
	border_sb.bg_color = Color(0, 0, 0, 0)
	border_sb.border_color = GOLD
	border_sb.set_border_width_all(1)
	demo_border.add_theme_stylebox_override("panel", border_sb)
	_demo_host.add_child(demo_border)
	_demo_wrap.add_child(_demo_host)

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
	var name_l := _lbl(label, _fs(16, 13), INK)
	name_l.custom_minimum_size = Vector2(52 if compact else 64, 0)
	row.add_child(name_l)
	var val := _lbl(value if value != "" else "—", _fs(18, 14), INK)
	val.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	val.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	row.add_child(val)
	wrap.add_child(row)
	var rule := ColorRect.new()
	rule.custom_minimum_size = Vector2(0, 1)
	rule.color = Color(0.45, 0.40, 0.28, 0.45)
	rule.mouse_filter = Control.MOUSE_FILTER_IGNORE
	wrap.add_child(rule)
	return wrap


func _equip_grid(m: Dictionary, compact: bool = false) -> Control:
	var wrap := VBoxContainer.new()
	wrap.add_theme_constant_override("separation", 6)
	var grid := GridContainer.new()
	grid.columns = 3 if not compact else 3
	grid.add_theme_constant_override("h_separation", 6)
	grid.add_theme_constant_override("v_separation", 6)
	var eq: Dictionary = m.get("equipment", {}) if typeof(m.get("equipment", {})) == TYPE_DICTIONARY else {}
	var slots := ["weapon", "armor", "accessory"]
	for slot in slots:
		grid.add_child(_equip_cell(slot, eq, compact))
	wrap.add_child(grid)
	var equip_hint := tr("MEMBER_VIEW_ONLY_GEAR_CANT_BE_CHANGED") if _view_only else tr("MEMBER_TAP_A_SLOT_TO_CHOOSE_GEAR")
	wrap.add_child(_lbl(equip_hint, 10 if compact else 11, INK_DIM))
	return wrap


func _equip_entry(eq: Dictionary, slot: String) -> Dictionary:
	var raw = eq.get(slot, "")
	if typeof(raw) == TYPE_DICTIONARY:
		return {"id": str(raw.get("id", "")), "enhance": int(raw.get("enhance", 0))}
	return {"id": str(raw) if raw != null else "", "enhance": 0}


func _equip_cell(slot: String, eq: Dictionary, compact: bool = false) -> Control:
	var entry := _equip_entry(eq, slot)
	var item_id := str(entry.get("id", ""))
	var item: Dictionary = GameState.get_item(item_id) if item_id != "" else {}
	## Panel + TextureButton: icon fills the square and stays centered (no name label).
	var side := 60.0 if compact else 78.0
	var cell := PanelContainer.new()
	cell.custom_minimum_size = Vector2(side, side)
	cell.mouse_filter = Control.MOUSE_FILTER_STOP
	var tip := str(EQUIP_SLOT_LABEL.get(slot, slot))
	if not item.is_empty():
		var enh := int(entry.get("enhance", 0))
		tip = str(item.get("name", tip))
		if enh > 0:
			tip = "%s +%d" % I18n.a([tip, enh])
	cell.tooltip_text = tip if _view_only else (tr("MEMBER_CHANGE") % I18n.a(tip))
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.20, 0.12, 0.30, 0.92)
	sb.border_color = Color(0.72, 0.42, 0.85)
	sb.set_border_width_all(1)
	sb.set_corner_radius_all(4)
	sb.content_margin_left = 3
	sb.content_margin_right = 3
	sb.content_margin_top = 3
	sb.content_margin_bottom = 3
	cell.add_theme_stylebox_override("panel", sb)
	var icon_path := str(item.get("icon", "")) if not item.is_empty() else str(EQUIP_ICON.get(slot, ""))
	if icon_path == "" or not ResourceLoader.exists(icon_path):
		icon_path = str(EQUIP_ICON.get(slot, ""))
	var btn := TextureButton.new()
	btn.focus_mode = Control.FOCUS_NONE
	btn.custom_minimum_size = Vector2(side - 6.0, side - 6.0)
	btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	btn.size_flags_vertical = Control.SIZE_EXPAND_FILL
	btn.ignore_texture_size = true
	btn.stretch_mode = TextureButton.STRETCH_KEEP_ASPECT_CENTERED
	btn.tooltip_text = cell.tooltip_text
	if icon_path != "" and ResourceLoader.exists(icon_path):
		var tex := load(icon_path) as Texture2D
		btn.texture_normal = tex
		btn.texture_pressed = tex
		btn.texture_hover = tex
	var slot_copy := slot
	if _view_only:
		btn.disabled = true
		btn.mouse_filter = Control.MOUSE_FILTER_IGNORE
	else:
		btn.pressed.connect(func(): _open_equip_picker(slot_copy))
	cell.add_child(btn)
	return cell


func _open_equip_picker(slot: String) -> void:
	if _view_only:
		return
	_close_equip_picker()
	if _focus_id == "":
		return
	var member: Dictionary = _lookup_member(_focus_id)
	if member.is_empty():
		return
	## CanvasLayer + explicit viewport rect so hall clipping / bad anchors can't shove it off-screen.
	var layer := CanvasLayer.new()
	layer.name = "EquipPickerOverlay"
	layer.layer = 80
	add_child(layer)
	_equip_picker = layer

	var vp := get_viewport().get_visible_rect().size
	var overlay := Control.new()
	overlay.position = Vector2.ZERO
	overlay.size = vp
	overlay.mouse_filter = Control.MOUSE_FILTER_STOP
	layer.add_child(overlay)

	var dim := ColorRect.new()
	dim.color = Color(0.02, 0.02, 0.05, 0.72)
	dim.position = Vector2.ZERO
	dim.size = vp
	dim.mouse_filter = Control.MOUSE_FILTER_STOP
	dim.gui_input.connect(func(ev):
		if ev is InputEventMouseButton and ev.pressed:
			_close_equip_picker()
	)
	overlay.add_child(dim)

	var panel_w := clampf(vp.x * 0.42, 360.0, 560.0)
	var panel_h := clampf(vp.y * 0.62, 320.0, 520.0)
	## Keep a margin so the gold frame never clips the window edge.
	panel_w = minf(panel_w, vp.x - 48.0)
	panel_h = minf(panel_h, vp.y - 48.0)
	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(panel_w, panel_h)
	panel.size = Vector2(panel_w, panel_h)
	panel.position = Vector2((vp.x - panel_w) * 0.5, (vp.y - panel_h) * 0.5)
	var psb := StyleBoxFlat.new()
	psb.bg_color = Color(0.08, 0.09, 0.14, 0.98)
	psb.border_color = GOLD
	psb.set_border_width_all(2)
	psb.set_corner_radius_all(8)
	psb.content_margin_left = 14
	psb.content_margin_right = 14
	psb.content_margin_top = 12
	psb.content_margin_bottom = 12
	panel.add_theme_stylebox_override("panel", psb)
	overlay.add_child(panel)

	var root := VBoxContainer.new()
	root.add_theme_constant_override("separation", 8)
	panel.add_child(root)

	var title_row := HBoxContainer.new()
	title_row.add_theme_constant_override("separation", 8)
	root.add_child(title_row)
	var slot_name := str(EQUIP_SLOT_LABEL.get(slot, slot))
	title_row.add_child(_lbl(tr("MEMBER_EQUIP_2") % I18n.a([slot_name, str(member.get("name", ""))]), 16 if not _dense else 14, GOLD_BRIGHT))
	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title_row.add_child(spacer)
	var close_x := Button.new()
	close_x.text = tr("COMMON_CLOSE")
	UIStyle.apply_button(close_x)
	close_x.pressed.connect(_close_equip_picker)
	title_row.add_child(close_x)

	var eq: Dictionary = member.get("equipment", {}) if typeof(member.get("equipment", {})) == TYPE_DICTIONARY else {}
	var cur := _equip_entry(eq, slot)
	var cur_item: Dictionary = GameState.get_item(str(cur.get("id", ""))) if str(cur.get("id", "")) != "" else {}
	var cur_txt := tr("MEMBER_NOW_EMPTY")
	if not cur_item.is_empty():
		var enh := int(cur.get("enhance", 0))
		cur_txt = tr("MEMBER_NOW") % I18n.a([str(cur_item.get("name", "")), (" +%d" % enh) if enh > 0 else ""])
	root.add_child(_lbl(cur_txt, 12, INK))

	if str(cur.get("id", "")) != "":
		var unequip := Button.new()
		unequip.text = tr("COMMON_UNEQUIP")
		UIStyle.apply_button(unequip)
		unequip.pressed.connect(func():
			GameState.unequip_item(_focus_id, slot)
			_close_equip_picker()
			_rebuild()
		)
		root.add_child(unequip)

	root.add_child(_lbl(tr("MEMBER_OWNED_GEAR_SAME_SLOT"), 13, GOLD))
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	root.add_child(scroll)
	var list := VBoxContainer.new()
	list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	list.add_theme_constant_override("separation", 6)
	scroll.add_child(list)

	var entries: Array = GameState.inventory_entries_for_slot(slot) if GameState.has_method("inventory_entries_for_slot") else []
	if entries.is_empty():
		list.add_child(_lbl(tr("MEMBER_NO_USABLE_IN_YOUR_BAG_BUY") % I18n.a(slot_name), 12, INK_DIM))
	else:
		for row_data in entries:
			list.add_child(_equip_picker_row(slot, row_data, cur))


func _equip_picker_row(slot: String, row_data: Dictionary, current: Dictionary) -> Control:
	var item: Dictionary = row_data.get("item", {})
	var iid := str(row_data.get("id", ""))
	var enh := int(row_data.get("enhance", 0))
	var qty := int(row_data.get("qty", 0))
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	var icon_path := str(item.get("icon", ""))
	if icon_path == "" or not ResourceLoader.exists(icon_path):
		icon_path = str(EQUIP_ICON.get(slot, ""))
	row.add_child(_tex(icon_path, Vector2(36, 36)))
	var vb := VBoxContainer.new()
	vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	vb.add_theme_constant_override("separation", 2)
	row.add_child(vb)
	var name := str(item.get("name", iid))
	if enh > 0:
		name = "%s +%d" % I18n.a([name, enh])
	var free := GameState.available_equip_qty(iid, enh) if GameState.has_method("available_equip_qty") else qty
	vb.add_child(_lbl(tr("MEMBER_FREE") % I18n.a([name, qty, free]), 13, INK))
	var bits: Array = []
	for key in ["atk", "matk", "def", "mdef", "acc", "crit"]:
		if item.has(key) and int(item.get(key, 0)) != 0:
			bits.append("%s %+d" % [key.to_upper(), int(item.get(key, 0))])
	var prev: Dictionary = GameState.preview_equip_combat_power(_focus_id, iid, enh)
	var delta := int(prev.get("delta", 0))
	var delta_txt := ("CP %+d" % delta) if delta != 0 else "CP 0"
	var delta_col := Color(0.45, 0.9, 0.55) if delta > 0 else (Color(0.95, 0.45, 0.45) if delta < 0 else INK_DIM)
	var sub := "%s · %s" % I18n.a([" · ".join(bits) if not bits.is_empty() else str(item.get("desc", "")), delta_txt])
	vb.add_child(_lbl(sub, 11, delta_col))
	var already := str(current.get("id", "")) == iid and int(current.get("enhance", 0)) == enh
	var btn := Button.new()
	btn.text = tr("COMMON_EQUIPPED") if already else (tr("MEMBER_NONE_FREE") if free <= 0 else tr("COMMON_EQUIP"))
	btn.disabled = already or free <= 0
	if not btn.disabled and GameState.equip_level_block_reason(_focus_id, iid) != "":
		btn.text = tr("MEMBER_NEEDS_LV") % int(item.get("req_level", 0))
		btn.disabled = true
	btn.custom_minimum_size = Vector2(72, 34)
	UIStyle.apply_button(btn)
	var slot_copy := slot
	var iid_copy := iid
	var enh_copy := enh
	btn.pressed.connect(func():
		if GameState.equip_item(_focus_id, iid_copy, enh_copy):
			_close_equip_picker()
			_rebuild()
	)
	row.add_child(btn)
	return row


func _close_equip_picker() -> void:
	if _equip_picker != null and is_instance_valid(_equip_picker):
		_equip_picker.queue_free()
	_equip_picker = null


func _equip_picker_visible() -> bool:
	return _equip_picker != null and is_instance_valid(_equip_picker)


func _skill_label(key: String) -> String:
	var name := SkillCatalog.display_name(key)
	return name if name != "" else key


func _meta_for(key: String) -> Dictionary:
	if SKILL_META.has(key):
		return SKILL_META[key]
	return SKILL_META.get(_skill_label(key), {})


func _skill_row(skills: Array, compact: bool = false) -> Control:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	for raw in skills:
		var sname := str(raw)
		var label := _skill_label(sname)
		var cell := VBoxContainer.new()
		cell.add_theme_constant_override("separation", 2)
		var btn := Button.new()
		btn.toggle_mode = true
		btn.button_pressed = (sname == _selected_skill)
		var sz := 42.0 if compact else 50.0
		btn.custom_minimum_size = Vector2(sz, sz)
		btn.tooltip_text = label
		btn.focus_mode = Control.FOCUS_NONE
		var style_n := StyleBoxFlat.new()
		style_n.bg_color = Color(0.08, 0.09, 0.14, 1.0)
		style_n.border_color = GOLD_BRIGHT if sname == _selected_skill else Color(0.35, 0.32, 0.22)
		style_n.set_border_width_all(2 if sname == _selected_skill else 1)
		style_n.set_corner_radius_all(6)
		btn.add_theme_stylebox_override("normal", style_n)
		btn.add_theme_stylebox_override("hover", style_n)
		btn.add_theme_stylebox_override("pressed", style_n)
		var meta: Dictionary = _meta_for(sname)
		var ipath := str(meta.get("icon", ""))
		if ipath != "" and ResourceLoader.exists(ipath):
			btn.icon = load(ipath) as Texture2D
			btn.expand_icon = true
			btn.text = ""
		else:
			btn.text = label.substr(0, 2)
		var name_copy := sname
		btn.pressed.connect(func(): _select_skill(name_copy))
		cell.add_child(btn)
		var caption := _lbl(label, 9 if compact else 10, INK_DIM)
		caption.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		cell.add_child(caption)
		row.add_child(cell)
	return row


func _select_skill(skill_name: String) -> void:
	if skill_name == "":
		return
	_selected_skill = skill_name
	_rebuild()


func _demo_layout_metrics(frame_h: float, frame_w: float = 80.0) -> Dictionary:
	var host_w := maxf(maxf(_demo_host.size.x, _demo_host.get_combined_minimum_size().x), 200.0)
	var host_h := maxf(maxf(_demo_host.size.y, _demo_host.custom_minimum_size.y), 160.0)
	## Contain: fit whole sprite inside frame (no crop outside border).
	var pad_x := host_w * 0.06
	var foot_pad := 28.0 if _dense else 36.0
	var top_pad := 20.0
	var avail_w := maxf(host_w - pad_x * 2.0, 80.0)
	var avail_h := maxf(host_h - top_pad - foot_pad, 80.0)
	var sx := avail_w / maxf(frame_w, 1.0)
	var sy := avail_h / maxf(frame_h, 1.0)
	## 80% of contain-fit so the preview character is not oversized in the frame.
	var use_scale := minf(minf(sx, sy), 1.12 if not _dense else 1.0) * 0.8
	return {
		"w": host_w,
		"h": host_h,
		"scale": use_scale,
		"sprite_pos": Vector2(host_w * 0.38, host_h - foot_pad - frame_h * use_scale * 0.5),
		"fx_pos": Vector2(host_w * 0.68, host_h * 0.40),
	}


func _refit_demo_sprites() -> void:
	if _demo_host == null or not is_instance_valid(_demo_host):
		return
	var cast := _demo_host.get_node_or_null("SkillCast") as AnimatedSprite2D
	if cast != null:
		_layout_skill_cast(cast)
		return
	var act := _demo_host.get_node_or_null("SkillAct") as TextureRect
	if act != null:
		_layout_skill_act(act)
		return
	if _demo_sprite == null or not is_instance_valid(_demo_sprite):
		_play_skill_demo()
		return
	var tex: Texture2D = _demo_sprite.sprite_frames.get_frame_texture(_demo_sprite.animation, 0) if _demo_sprite.sprite_frames else null
	var frame_h := float(tex.get_height()) if tex != null else 116.0
	var frame_w := float(tex.get_width()) if tex != null else 80.0
	var m := _demo_layout_metrics(frame_h, frame_w)
	var sc: float = m["scale"]
	_demo_sprite.scale = Vector2(sc, sc)
	_demo_sprite.position = m["sprite_pos"]
	if _demo_fx != null and is_instance_valid(_demo_fx):
		_demo_fx.scale = Vector2(sc * 0.9, sc * 0.9)
		_demo_fx.position = m["fx_pos"]


func _layout_skill_cast(sprite: AnimatedSprite2D) -> void:
	if sprite.sprite_frames == null or not sprite.sprite_frames.has_animation(sprite.animation):
		return
	var tex := sprite.sprite_frames.get_frame_texture(sprite.animation, 0)
	if tex == null:
		return
	var host_w := maxf(maxf(_demo_host.size.x, _demo_host.get_combined_minimum_size().x), 200.0)
	var host_h := maxf(maxf(_demo_host.size.y, _demo_host.get_combined_minimum_size().y), 160.0)
	var pad_x := 12.0
	var pad_y := 28.0
	var avail_w := maxf(host_w - pad_x * 2.0, 80.0)
	var avail_h := maxf(host_h - pad_y, 80.0)
	var sc := minf(avail_w / maxf(float(tex.get_width()), 1.0), avail_h / maxf(float(tex.get_height()), 1.0)) * 0.8
	sprite.scale = Vector2(sc, sc)
	sprite.position = Vector2(host_w * 0.5, host_h * 0.52)
	var member := _lookup_member(_focus_id)
	var meta := SkillCatalog.cast_meta(_selected_skill, LookCatalogScript.draw_dir(member))
	var bounds: Variant = meta.get("preview_bounds", [])
	if bounds is Array and (bounds as Array).size() == 4:
		var region := Rect2(float(bounds[0]), float(bounds[1]), float(bounds[2]), float(bounds[3]))
		sc = minf(avail_w / maxf(region.size.x, 1.0), avail_h / maxf(region.size.y, 1.0)) * 0.88
		sprite.scale = Vector2(sc, sc)
		sprite.position = Vector2(host_w * 0.5, host_h * 0.52) + (tex.get_size() * 0.5 - region.get_center()) * sc


func _layout_skill_act(act: TextureRect) -> void:
	var host_w := maxf(maxf(_demo_host.size.x, _demo_host.get_combined_minimum_size().x), 200.0)
	var host_h := maxf(maxf(_demo_host.size.y, _demo_host.custom_minimum_size.y), 160.0)
	act.position = Vector2(8, 24)
	act.size = Vector2(maxf(host_w - 16.0, 80.0), maxf(host_h - 32.0, 80.0))


func _set_demo_caption() -> void:
	var caption := _demo_host.get_node_or_null("DemoCaption") as Label
	if caption == null:
		caption = _lbl("", 11, GOLD_BRIGHT)
		caption.name = "DemoCaption"
		caption.z_index = 4
		caption.position = Vector2(8, 6)
		caption.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var caption_bg := StyleBoxFlat.new()
		caption_bg.bg_color = Color(0.04, 0.05, 0.10, 0.88)
		caption_bg.set_corner_radius_all(4)
		caption_bg.content_margin_left = 6
		caption_bg.content_margin_right = 6
		caption_bg.content_margin_top = 2
		caption_bg.content_margin_bottom = 2
		caption.add_theme_stylebox_override("normal", caption_bg)
		caption.add_theme_font_size_override("font_size", 16 if _dense else 13)
		_demo_host.add_child(caption)
	caption.text = _skill_label(_selected_skill) if _selected_skill != "" else "—"


func _play_skill_demo() -> void:
	if _demo_host == null or not is_instance_valid(_demo_host):
		return
	for c in _demo_host.get_children():
		if c is AnimatedSprite2D or str(c.name) == "SkillAct":
			# Free the name now so the replacement keeps the name used for layout.
			_demo_host.remove_child(c)
			c.queue_free()
	_demo_sprite = null
	_demo_fx = null
	var m := _lookup_member(_focus_id)
	if m.is_empty():
		return
	var job := str(m.get("job", "dps"))
	var cast := SkillCatalog.cast_frames(_selected_skill, LookCatalogScript.draw_dir(m))
	if cast != null:
		_demo_sprite = AnimatedSprite2D.new()
		_demo_sprite.name = "SkillCast"
		_demo_sprite.z_index = 2
		_demo_sprite.sprite_frames = cast
		_demo_sprite.animation = &"play"
		_demo_sprite.centered = true
		_demo_sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		_demo_host.add_child(_demo_sprite)
		_layout_skill_cast(_demo_sprite)
		_demo_sprite.play()
		_set_demo_caption()
		return
	var meta: Dictionary = _meta_for(_selected_skill)
	var act_path := str(meta.get("act", ""))
	if act_path != "" and ResourceLoader.exists(act_path):
		var act := TextureRect.new()
		act.name = "SkillAct"
		act.mouse_filter = Control.MOUSE_FILTER_IGNORE
		act.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		act.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		act.texture = load(act_path) as Texture2D
		act.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		act.z_index = 2
		_demo_host.add_child(act)
		_layout_skill_act(act)
		_set_demo_caption()
		return
	var demo := str(meta.get("demo", "idle"))
	var fx_kind := str(meta.get("fx", ""))
	var frames := SpriteFactory.ally_frames(job, LookCatalogScript.draw_dir(m))
	if frames == null:
		return
	var anim := StringName(demo)
	if not frames.has_animation(anim):
		anim = &"idle" if frames.has_animation("idle") else &""
	if anim == &"":
		return
	var frame_tex := frames.get_frame_texture(anim, 0)
	var frame_h := float(frame_tex.get_height()) if frame_tex != null else 116.0
	var frame_w := float(frame_tex.get_width()) if frame_tex != null else 80.0
	var layout := _demo_layout_metrics(frame_h, frame_w)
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
	_set_demo_caption()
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

	if not _view_only:
		var equip_btn := Button.new()
		equip_btn.text = tr("MEMBER_MANAGE_GEAR")
		equip_btn.custom_minimum_size = Vector2(110 if _dense else 120, 34 if _dense else 38)
		UIStyle.apply_button(equip_btn)
		if ResourceLoader.exists(ACTION_HOME):
			equip_btn.icon = load(ACTION_HOME) as Texture2D
			equip_btn.expand_icon = true
		equip_btn.pressed.connect(func(): SceneRouter.go_facility("blacksmith"))
		foot.add_child(equip_btn)

	var close_btn := Button.new()
	close_btn.text = tr("COMMON_CLOSE")
	close_btn.custom_minimum_size = Vector2(90 if _dense else 100, 34 if _dense else 38)
	UIStyle.apply_button(close_btn)
	if ResourceLoader.exists(ACTION_CANCEL):
		close_btn.icon = load(ACTION_CANCEL) as Texture2D
		close_btn.expand_icon = true
	close_btn.pressed.connect(func(): closed.emit())
	foot.add_child(close_btn)
