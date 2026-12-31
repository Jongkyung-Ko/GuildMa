extends Control

## Guild Hall HQ — landscape-only split layout + stage composition.
## Portrait stacked-scroll layout is disabled (game is landscape-only).

const I18n = preload("res://scripts/core/i18n.gd")
const PartyFormationPanelScript = preload("res://scripts/ui/party_formation_panel.gd")
const PartyDutyPanelScript = preload("res://scripts/ui/party_duty_panel.gd")
const PartyDutyResultPanelScript = preload("res://scripts/ui/party_duty_result_panel.gd")
const PartyMemberInfoPanelScript = preload("res://scripts/ui/party_member_info_panel.gd")
const LookCatalogScript = preload("res://scripts/combat/look_catalog.gd")

const HALL_BG := "res://assets/backgrounds/guild_hall_members.png"
const HALL_BG_FALLBACK := "res://assets/backgrounds/guild_interior.png"
const PORTRAIT_DIR := "res://assets/sprites/characters/"
## Face-focused busts for party strip slots (시안: 얼굴 + 이름 오버레이).
const DETAIL_PORTRAIT_DIR := "res://assets/sprites/characters/party_detail/"
const DETAIL_PORTRAIT := {
	"lord": "portrait_lord_aren.png",
	"tank": "portrait_tank_garen.png",
	"dps": "portrait_dps_risa.png",
	"healer": "portrait_healer_seira.png",
	"mage": "portrait_mage_kai.png",
}
## Idle sheets are ~64px tall; scale up so actors read clearly in the hall.
const SPRITE_SCALE := 1.38
const LORD_SCALE := 1.58
const HALL_MEMBER_CAP := 10
## Floor line on banquet rug front edge (시안: closer to table, less empty floor).
const INTERIOR_FLOOR_T := 0.70
## guild_hall_members.png cropped to drop excess bottom floor (1024×506).
const INTERIOR_ASPECT := 1024.0 / 506.0
const ACTOR_FOOT_MARGIN := 28.0
const NAMEPLATE_H := 16.0
const SPRITE_FOOT_OFFSET_Y := -30.0
## Zoom + floor-pin match 시안 banquet framing.
const INTERIOR_ZOOM := 1.18
## Feet sit above party strip with full sprite clearance.
const INTERIOR_FLOOR_PIN := 0.84
## Design viewport used by project stretch (expand) — restore sprite aspect.
const DESIGN_ASPECT := 1280.0 / 720.0
## Target clear air between opaque sprite edges (combat_00 content, recentered).
const VISUAL_GAP := 32.0
## Padding from opaque sprite edge to hall gold frame.
const EDGE_SPRITE_PAD := 20.0
## Left inset so selected nav glow is not clipped by the rail / window edge.
const NAV_GLOW_INSET := 12.0
const MENU_MEMBERS := "members"
const MENU_PARTY := "party"
const MENU_DUTY := "duty"
const MENU_STATS := "stats"
const MENU_FACILITY := "facility"
const MENU_IDS := [MENU_MEMBERS, MENU_PARTY, MENU_DUTY, MENU_STATS, MENU_FACILITY]
## Left guild menu — Side Menu Icons v1.0 (assets/ui/guild/menu).
const NAV_TEX := {
	MENU_MEMBERS: "res://assets/ui/guild/menu/menu_member_off.png",
	MENU_PARTY: "res://assets/ui/guild/menu/menu_party_off.png",
	MENU_DUTY: "res://assets/ui/guild/menu/menu_ability_off.png",
	MENU_STATS: "res://assets/ui/guild/menu/menu_ability_off.png",
	MENU_FACILITY: "res://assets/ui/guild/menu/menu_facility_off.png",
}
const NAV_TEX_SELECTED := {
	MENU_MEMBERS: "res://assets/ui/guild/menu/menu_member_on.png",
	MENU_PARTY: "res://assets/ui/guild/menu/menu_party_on.png",
	MENU_DUTY: "res://assets/ui/guild/menu/menu_ability_on.png",
	MENU_STATS: "res://assets/ui/guild/menu/menu_ability_on.png",
	MENU_FACILITY: "res://assets/ui/guild/menu/menu_facility_on.png",
}
const ICON_RES_GOLD := "res://assets/ui/party/guild_members/icons/res_gold.png"
const ICON_RES_GEM := "res://assets/ui/party/guild_members/icons/res_gem.png"
const ICON_SLOT_ADD := "res://assets/ui/party/guild_members/icons/slot_add.png"
const ICON_TITLE_BAR := "res://assets/ui/party/guild_members/icons/title_bar.png"
const HEADER_PARTY := {
	"hunt": "res://assets/ui/party/guild_members/headers/header_hunt.png",
	"train": "res://assets/ui/party/guild_members/headers/header_train.png",
	"defend": "res://assets/ui/party/guild_members/headers/header_defend.png",
}
## Content-area layout ratios (1280×720 target).
const RATIO_NAV := 0.08
const RATIO_LIST := 0.62
const RATIO_DETAIL := 0.30
## Party-member info 시안 (1794×876): left 12.5% / list 52.8% / detail 31.2%.
const MI_RATIO_NAV := 0.125
const MI_RATIO_LIST := 0.528
const MI_RATIO_DETAIL := 0.312
const MI_NAV_LABEL := {
	MENU_MEMBERS: "GUILD_NAV_HOME",
	MENU_PARTY: "GUILD_NAV_PARTY",
	MENU_DUTY: "GUILD_NAV_DUTY",
	MENU_STATS: "GUILD_NAV_MEMBERS",
	MENU_FACILITY: "GUILD_NAV_TOWN",
}
const MI_NAV_GLYPH := {
	MENU_MEMBERS: "res://assets/ui/guild/menu/glyphs/glyph_member_%s.png",
	MENU_PARTY: "res://assets/ui/guild/menu/glyphs/glyph_party_%s.png",
	MENU_DUTY: "res://assets/ui/guild/menu/glyphs/glyph_ability_%s.png",
	## 시안 uses the people glyph for the selected third item as well.
	MENU_STATS: "res://assets/ui/guild/menu/glyphs/glyph_member_%s.png",
	MENU_FACILITY: "res://assets/ui/guild/menu/glyphs/glyph_facility_%s.png",
}
## Full bar art from the member-info menu sheet (off / glowing on). Native ~3.6:1.
const MI_NAV_BAR := {
	MENU_MEMBERS: "res://assets/ui/guild/menu/bars/bar_members_%s.png",
	MENU_PARTY: "res://assets/ui/guild/menu/bars/bar_party_%s.png",
	MENU_DUTY: "res://assets/ui/guild/menu/bars/bar_party_%s.png",
	MENU_STATS: "res://assets/ui/guild/menu/bars/bar_roster_%s.png",
	MENU_FACILITY: "res://assets/ui/guild/menu/bars/bar_town_%s.png",
}
const MI_NAV_BAR_ASPECT := 3.55
## Clean icon crops for the formation menu. Source glyphs bake the label into the art.
const FORMATION_MENU_ICON := {
	MENU_MEMBERS: "res://assets/ui/guild/menu/icons/icon_member_%s.png",
	MENU_PARTY: "res://assets/ui/guild/menu/icons/icon_party_%s.png",
	MENU_DUTY: "res://assets/ui/guild/menu/icons/icon_duty_%s.png",
	MENU_STATS: "res://assets/ui/guild/menu/icons/icon_member_%s.png",
	MENU_FACILITY: "res://assets/ui/guild/menu/icons/icon_town_%s.png",
}

## PC menu only: the shared set repeats one picture for two entries.
const PC_MENU_ICON := {
	MENU_MEMBERS: "res://assets/ui/guild/menu/icons/icon_home.png",
	MENU_DUTY: "res://assets/ui/guild/menu/icons/icon_duty_board.png",
}
const HALL_BARKS_PATH := "res://data/ui/guild_hall_barks.json"
const HALL_BUBBLE_SEC := 2.0

var _mode: String = MENU_MEMBERS
## Member whose speech bubble is showing in the hall. Survives hall rebuilds.
var _hall_bubble_id: String = ""
var _hall_bubble_text: String = ""
var _hall_barks: Array = []
var _hall_bubble_serial: int = 0
var _assign_kind: String = ""
var _draft_ids: Array = []
var _toast: Label
## Dense packing for short landscape windows (e.g. 844×390). Never portrait-stack.
var _dense: bool = false

var _top_bar: PanelContainer
var _top_info: Label
var _top_gold: Label
var _top_gem: Label
var _town_btn: Button
var _body_scroll: ScrollContainer
var _body_host: Control
var _nav_box: Container
var _hall_wrap: PanelContainer
var _hall_root: Control
var _hall_layer: Control
var _detail_wrap: PanelContainer
var _detail_box: VBoxContainer
var _party_wrap: PanelContainer
var _party_host: Container
var _party_scroll: ScrollContainer
var _hall_party_id: String = ""
var _sprite_bottom_cache: Dictionary = {}
var _party_press_id: String = ""
var _party_drag_active: bool = false
var _party_drag_moved: bool = false
var _party_drag_start := Vector2.ZERO
var _party_drag_scroll: int = 0
var _footer: HBoxContainer
var _overlay: ColorRect
var _overlay_panel: PanelContainer
var _nav_buttons: Dictionary = {}
var _formation_menu: PanelContainer
var _formation_menu_buttons: Dictionary = {}
var _layout_built: bool = false
var _formation: Control = null
var _duty_panel: Control = null
var _duty_result: ColorRect = null
var _formation_state: Dictionary = {}
var _member_info: Control = null
## When true, left rail uses horizontal icon+label bars (member-info 시안).
var _member_info_nav_mode: bool = false
var _info_nav_labels: Dictionary = {}
## Guild-member list sort: true = combat power descending.
var _member_sort_cp_desc: bool = true
var _lang := ""


func _ready() -> void:
	set_anchors_preset(PRESET_FULL_RECT)
	_load_hall_barks()
	_build_shell()
	GameState.state_changed.connect(_on_state)
	GameState.guild_roster_removed.connect(_on_guild_roster_removed)
	GameState.message_emitted.connect(_on_message)
	var win := get_window()
	if win and not win.size_changed.is_connected(_on_window_resized):
		win.size_changed.connect(_on_window_resized)
	if GameState.selected_guild_member_id == "" and not GameState.members.is_empty():
		GameState.selected_guild_member_id = str(GameState.members[0].get("id", ""))
	call_deferred("_first_layout")


func _first_layout() -> void:
	_apply_responsive_layout()
	await get_tree().process_frame
	_fit_interior()
	_refresh_all()


func _on_window_resized() -> void:
	_apply_responsive_layout()
	call_deferred("_deferred_hall_refresh")


func _deferred_hall_refresh() -> void:
	_fit_interior()
	_refresh_hall()


func _use_pc_menu() -> bool:
	## A PC browser window is often 2:1 or wider (1920x945) and counts as dense.
	## Only a phone or a really short window keeps the compact menu.
	if not _dense:
		return true
	var win := get_window()
	return win != null and win.size.y > 420 and not UIStyle.is_mobile_like()


func _is_dense_landscape() -> bool:
	## Short physical landscape window — tighten chrome so hall/parties/detail fit.
	var win := get_window()
	if win == null:
		return false
	var wsz: Vector2i = win.size
	if wsz.x < 8 or wsz.y < 8:
		return false
	# Landscape only; portrait is out of scope (never enable vertical stack).
	if wsz.y > wsz.x:
		return false
	return wsz.y <= 420 or float(wsz.x) / float(wsz.y) >= 2.0


func _notification(what: int) -> void:
	if what == NOTIFICATION_TRANSLATION_CHANGED and _layout_built:
		_rebuild.call_deferred()


## Build the open page again in the new language. An unsaved party draft is kept.
func _rebuild() -> void:
	if not is_inside_tree() or _lang == I18n.current():
		return
	var kind := ""
	if _formation != null and is_instance_valid(_formation) and _formation.visible:
		_formation_state = _formation.call("view_state")
		kind = str(_formation_state.get("party_kind", ""))
	_layout_built = false
	for c in get_children():
		remove_child(c)
		c.queue_free()
	_formation = null
	_duty_panel = null
	_duty_result = null
	_member_info = null
	_formation_menu = null
	_member_info_nav_mode = false
	_nav_buttons.clear()
	_formation_menu_buttons.clear()
	_info_nav_labels.clear()
	_build_shell()
	_first_layout()
	if kind != "":
		_open_formation(kind)
	elif _mode == MENU_DUTY or _mode == MENU_STATS:
		_set_mode(_mode)


func _build_shell() -> void:
	_lang = I18n.current()
	var bg := ColorRect.new()
	bg.color = Color(0.06, 0.07, 0.1)
	bg.set_anchors_preset(PRESET_FULL_RECT)
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(bg)

	_top_bar = UIStyle.make_panel()
	add_child(_top_bar)
	var top_row := HBoxContainer.new()
	top_row.add_theme_constant_override("separation", 8)
	top_row.alignment = BoxContainer.ALIGNMENT_CENTER
	_top_bar.add_child(top_row)
	_top_info = UIStyle.label("", 12)
	_top_info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_top_info.autowrap_mode = TextServer.AUTOWRAP_OFF
	_top_info.clip_text = true
	top_row.add_child(_top_info)
	_top_gold = _make_resource_chip(ICON_RES_GOLD, "0")
	_top_gem = _make_resource_chip(ICON_RES_GEM, "0")
	top_row.add_child(_top_gold.get_meta("chip_wrap") as Control)
	top_row.add_child(_top_gem.get_meta("chip_wrap") as Control)
	var settings_b := Button.new()
	settings_b.name = "SettingsButton"
	settings_b.text = tr("COMMON_SETTINGS")
	settings_b.custom_minimum_size = Vector2(72, 34)
	settings_b.focus_mode = Control.FOCUS_NONE
	UIStyle.apply_button(settings_b)
	## false: "back" must return to the running game, not to the title screen.
	settings_b.pressed.connect(func(): SceneRouter.go_settings(false, "guild"))
	top_row.add_child(settings_b)
	_town_btn = Button.new()
	_town_btn.text = SceneRouter.hub_back_label()
	_town_btn.custom_minimum_size = Vector2(72, 28)
	UIStyle.apply_button(_town_btn)
	_town_btn.pressed.connect(func(): SceneRouter.go_hub())
	_town_btn.visible = false
	top_row.add_child(_town_btn)

	_body_scroll = ScrollContainer.new()
	_body_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	add_child(_body_scroll)
	_body_host = Control.new()
	_body_host.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_body_host.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_body_scroll.add_child(_body_host)

	# Image guild menu lives in a named scroll so formation can clip it.
	# Vertical scroll OFF: we size four tiles to the rail height ourselves
	# (ScrollContainer children do not expand-fill the viewport).
	var nav_scroll := ScrollContainer.new()
	nav_scroll.name = "NavScroll"
	nav_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	nav_scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	## Allow selected gold glow to paint past the rail — do not clip borders.
	nav_scroll.clip_contents = false
	_body_host.add_child(nav_scroll)
	_nav_box = VBoxContainer.new()
	_nav_box.add_theme_constant_override("separation", 4)
	_nav_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_nav_box.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_nav_box.alignment = BoxContainer.ALIGNMENT_BEGIN
	nav_scroll.add_child(_nav_box)
	for mid in MENU_IDS:
		var wrap := PanelContainer.new()
		wrap.name = "NavWrap_%s" % mid
		wrap.mouse_filter = Control.MOUSE_FILTER_IGNORE
		wrap.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		wrap.size_flags_vertical = Control.SIZE_EXPAND_FILL
		var empty := StyleBoxEmpty.new()
		wrap.add_theme_stylebox_override("panel", empty)
		var b := TextureButton.new()
		b.name = "NavBtn_%s" % mid
		b.ignore_texture_size = true
		b.stretch_mode = TextureButton.STRETCH_KEEP_ASPECT_CENTERED
		## Tile height is set in layout to fill the rail evenly.
		b.custom_minimum_size = Vector2(72, 54)
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.size_flags_vertical = Control.SIZE_EXPAND_FILL
		var tex_path := str(NAV_TEX.get(mid, ""))
		var nav_tex := _load_tex(tex_path)
		if nav_tex:
			b.texture_normal = nav_tex
		b.pressed.connect(_make_mode_cb(mid))
		wrap.add_child(b)
		_nav_box.add_child(wrap)
		_nav_buttons[mid] = b

	_hall_wrap = UIStyle.make_panel()
	_hall_wrap.clip_contents = true
	_hall_wrap.z_index = 0
	_body_host.add_child(_hall_wrap)
	# Single PanelContainer child so we can freely position interior art.
	_hall_root = Control.new()
	_hall_root.name = "HallRoot"
	_hall_root.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_hall_root.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_hall_root.clip_contents = true
	_hall_wrap.add_child(_hall_root)
	var interior := TextureRect.new()
	interior.name = "Interior"
	interior.mouse_filter = Control.MOUSE_FILTER_IGNORE
	interior.texture = _load_tex(HALL_BG, HALL_BG_FALLBACK)
	# Manual cover + bottom-pin in _fit_interior so throne/floor stay in frame.
	interior.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	interior.stretch_mode = TextureRect.STRETCH_SCALE
	interior.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	interior.modulate = Color(1.0, 0.98, 0.96, 1)
	_hall_root.add_child(interior)
	var dim := ColorRect.new()
	dim.name = "Dim"
	dim.set_anchors_preset(PRESET_FULL_RECT)
	dim.color = Color(0.05, 0.04, 0.08, 0.10)
	dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hall_root.add_child(dim)
	_hall_layer = Control.new()
	_hall_layer.name = "HallLayer"
	_hall_layer.set_anchors_preset(PRESET_FULL_RECT)
	_hall_layer.mouse_filter = Control.MOUSE_FILTER_PASS
	## Allow taller aspect-corrected sprites to clear the gold frame.
	_hall_layer.clip_contents = false
	_hall_root.add_child(_hall_layer)
	var title_wrap := Control.new()
	title_wrap.name = "HallTitleWrap"
	title_wrap.position = Vector2(8, 6)
	title_wrap.z_index = 2
	title_wrap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hall_root.add_child(title_wrap)
	var title_tex := _load_tex(ICON_TITLE_BAR)
	if title_tex:
		var tb := TextureRect.new()
		tb.name = "HallTitleBadge"
		tb.texture = title_tex
		tb.position = Vector2.ZERO
		tb.custom_minimum_size = Vector2(168 if not _dense else 132, 36 if not _dense else 28)
		tb.size = tb.custom_minimum_size
		tb.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		tb.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		tb.mouse_filter = Control.MOUSE_FILTER_IGNORE
		title_wrap.add_child(tb)
		title_wrap.custom_minimum_size = tb.custom_minimum_size
		title_wrap.size = tb.size
	else:
		var hall_title := UIStyle.label(tr("GUILD_GUILD_HALL"), 15, UIStyle.GOLD_BRIGHT)
		hall_title.name = "HallTitle"
		title_wrap.add_child(hall_title)

	_detail_wrap = UIStyle.make_panel()
	_body_host.add_child(_detail_wrap)
	var detail_scroll := ScrollContainer.new()
	detail_scroll.set_anchors_preset(PRESET_FULL_RECT)
	detail_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_detail_wrap.add_child(detail_scroll)
	_detail_box = VBoxContainer.new()
	_detail_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_detail_box.add_theme_constant_override("separation", 6)
	detail_scroll.add_child(_detail_box)

	_party_wrap = UIStyle.make_panel()
	_party_wrap.z_index = 4
	_party_wrap.clip_contents = true
	_body_host.add_child(_party_wrap)
	var party_root := Control.new()
	party_root.name = "PartyRoot"
	party_root.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	party_root.size_flags_vertical = Control.SIZE_EXPAND_FILL
	party_root.clip_contents = true
	_party_wrap.add_child(party_root)
	var party_vb := VBoxContainer.new()
	party_vb.name = "PartyVB"
	party_vb.set_anchors_preset(PRESET_TOP_WIDE)
	party_vb.anchor_bottom = 0.0
	party_vb.offset_left = 0
	party_vb.offset_right = 0
	party_vb.offset_top = 0
	party_vb.grow_horizontal = Control.GROW_DIRECTION_END
	party_vb.add_theme_constant_override("separation", 2)
	party_vb.alignment = BoxContainer.ALIGNMENT_BEGIN
	party_root.add_child(party_vb)
	# Mockup guild-members page has no "임무 파티" section title — three party columns only.
	party_vb.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	_party_scroll = ScrollContainer.new()
	_party_scroll.name = "PartyScroll"
	_party_scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_party_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_party_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
	_party_scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_party_scroll.follow_focus = false
	party_vb.add_child(_party_scroll)
	var hbar := _party_scroll.get_h_scroll_bar()
	hbar.custom_minimum_size = Vector2(0, 10)
	var track := StyleBoxFlat.new()
	track.bg_color = Color(0.04, 0.05, 0.08, 0.95)
	track.set_corner_radius_all(5)
	hbar.add_theme_stylebox_override("scroll", track)
	hbar.add_theme_stylebox_override("scroll_focus", track)
	for state_name in ["grabber", "grabber_highlight", "grabber_pressed"]:
		var grab := StyleBoxFlat.new()
		grab.bg_color = UIStyle.GOLD if state_name == "grabber" else UIStyle.GOLD_BRIGHT
		grab.set_corner_radius_all(5)
		grab.content_margin_top = 5
		grab.content_margin_bottom = 5
		hbar.add_theme_stylebox_override(state_name, grab)
	_party_scroll.resized.connect(_fit_party_card_slots)

	_party_host = HBoxContainer.new()
	_party_host.name = "PartyCards"
	_party_host.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_party_host.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	_party_host.add_theme_constant_override("separation", 8)
	_party_scroll.add_child(_party_host)

	_footer = HBoxContainer.new()
	_footer.add_theme_constant_override("separation", 10)
	add_child(_footer)
	var save_btn := Button.new()
	save_btn.text = tr("GUILD_SAVE_PARTIES")
	save_btn.custom_minimum_size = Vector2(0, 44)
	UIStyle.apply_button(save_btn)
	save_btn.pressed.connect(_on_save_parties)
	_footer.add_child(save_btn)
	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_footer.add_child(spacer)
	var close_btn := Button.new()
	close_btn.text = tr("COMMON_CLOSE")
	close_btn.custom_minimum_size = Vector2(0, 44)
	UIStyle.apply_button(close_btn)
	close_btn.pressed.connect(func(): SceneRouter.go_hub())
	_footer.add_child(close_btn)

	_toast = UIStyle.label("", 13, UIStyle.OK)
	_toast.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_toast.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	add_child(_toast)

	_build_overlay()
	_layout_built = true


func _apply_responsive_layout() -> void:
	if not _layout_built:
		return
	_dense = _is_dense_landscape()
	var pad := 6.0 if _dense else 8.0
	var w := size.x
	var h := size.y
	if w < 8.0 or h < 8.0:
		return
	# Top HUD compact — guild info + town only (formation toolbar is separate).
	# Member-info 시안: top bar ≈ 8.3% of screen height.
	var top_h: float
	if _member_info != null and is_instance_valid(_member_info) and _member_info.visible:
		top_h = clampf(h * 0.083, 48.0, 72.0)
	else:
		top_h = clampf(h * 0.07, 42.0, 52.0)
		if _dense:
			top_h = mini(top_h, 42.0)
	# Match the real button minimum. A dense 36px slot let 파티 저장 / 닫기 hang past the window.
	var foot_h := _footer_bar_height()
	var toast_h := 14.0 if _dense else 18.0

	_top_bar.set_anchors_and_offsets_preset(PRESET_TOP_WIDE)
	_top_bar.offset_left = pad
	_top_bar.offset_right = -pad
	_top_bar.offset_top = pad
	_top_bar.offset_bottom = pad + top_h
	_top_bar.clip_contents = true
	_top_bar.custom_minimum_size = Vector2(0, top_h)
	_top_bar.size = Vector2(maxf(w - pad * 2.0, 8.0), top_h)
	_town_btn.text = SceneRouter.hub_back_label()
	_town_btn.custom_minimum_size = Vector2(64, maxf(24.0, top_h - 12.0))
	if _top_info:
		_top_info.add_theme_font_size_override("font_size", 11 if _dense else 12)

	_toast.set_anchors_and_offsets_preset(PRESET_BOTTOM_WIDE)
	_toast.offset_left = pad
	_toast.offset_right = -pad

	# Landscape-only: always wide split. Portrait stacked scroll is disabled.
	var compact_actions := _body_host.get_node_or_null("CompactActions")
	if compact_actions:
		compact_actions.visible = false
	var panel_open := _is_side_panel_open()
	# Mockup guild-members page has no bottom 파티 저장 / 닫기 chrome.
	var members_full := (_mode == MENU_MEMBERS and not panel_open)
	var show_footer := (not panel_open) and (not members_full)
	_footer.visible = show_footer
	_footer.set_anchors_and_offsets_preset(PRESET_BOTTOM_WIDE)
	_footer.offset_left = pad
	_footer.offset_right = -pad
	_footer.offset_top = -(pad + foot_h)
	_footer.offset_bottom = -pad
	_footer.custom_minimum_size = Vector2(0, foot_h)
	for foot_child in _footer.get_children():
		if foot_child is Button:
			(foot_child as Button).custom_minimum_size.y = minf(44.0, foot_h)
	var bottom_reserve := (toast_h + 4.0) if (panel_open or members_full) else (foot_h + toast_h + 4.0)
	_toast.offset_top = -(pad + bottom_reserve)
	_toast.offset_bottom = -(pad + (4.0 if (panel_open or members_full) else foot_h))
	_body_scroll.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	## Members page: pad + unclip so nav gold glow can paint fully.
	## PC keeps one left edge so the menu does not shift between guild pages.
	var body_left := (NAV_GLOW_INSET if members_full and not _use_pc_menu() else pad)
	_body_scroll.offset_left = body_left
	_body_scroll.offset_right = -pad
	_body_scroll.clip_contents = not members_full
	# Clear the top bar fully (content can grow past top_h without clip alone).
	var top_clear := maxf(top_h, _top_bar.size.y if _top_bar.size.y > 0.0 else top_h)
	_body_scroll.offset_top = pad + top_clear + 4.0
	_body_scroll.offset_bottom = -(pad + bottom_reserve)
	var body_h := _body_scroll.size.y if _body_scroll.size.y > 8.0 else h - top_h - foot_h - toast_h - 24.0
	_layout_wide(w - body_left - pad, body_h)

	_fit_overlay()


func _footer_bar_height() -> float:
	## The anchor box must be at least the button minimum. Window padding then
	## keeps 파티 저장 / 닫기 inside the screen. Do not add extra bar height —
	## that shortens the detail column.
	var btn_h := 44.0
	if _footer:
		for c in _footer.get_children():
			if c is Button:
				btn_h = maxf(btn_h, (c as Button).custom_minimum_size.y)
	return btn_h


func _party_button_clearance() -> float:
	## Pixels to add so each 편성 control clears its clipping parent by 6px.
	## Zero when the button is already inside, so 1280/1366 keep their strip.
	if _party_host == null:
		return 0.0
	var need := 0.0
	for card in _party_host.get_children():
		if not (card is Control):
			continue
		var btn: Button = null
		for node in (card as Node).find_children("*", "Button", true, false):
			if node is Button and (node as Button).text == tr("GUILD_EDIT"):
				btn = node
				break
		if btn == null:
			continue
		var clip := _clipping_parent(btn)
		if clip == null:
			continue
		var gap := clip.get_global_rect().end.y - btn.get_global_rect().end.y
		if gap < 6.0:
			need = maxf(need, 6.0 - gap)
	return need


func _clipping_parent(c: Control) -> Control:
	var p := c.get_parent()
	while p is Control:
		if (p as Control).clip_contents:
			return p as Control
		p = p.get_parent()
	return null


func _party_strip_height(content_h: float, gap: float) -> float:
	var members_full := (_mode == MENU_MEMBERS and not _is_side_panel_open())
	# Mockup: party columns take a larger share; no 편성 row in members-full.
	var base: float
	if members_full:
		base = 118.0 if _dense else 168.0
	else:
		base = 132.0 if _dense else 156.0
	var want := base + (0.0 if members_full else _party_button_clearance())
	if _party_host != null and _party_wrap != null:
		var cards_h := 0.0
		for card in _party_host.get_children():
			if card is Control:
				cards_h = maxf(cards_h, (card as Control).get_combined_minimum_size().y)
		if cards_h > 0.0:
			var padding := 0.0
			var style := _party_wrap.get_theme_stylebox("panel")
			if style:
				padding = style.get_minimum_size().y
			var scroll_h := 12.0 if _party_host.get_child_count() > GameState.HALL_PARTY_STRIP_MAX else 0.0
			want = maxf(want, cards_h + padding + scroll_h + 2.0)
	var hall_floor := (170.0 if _dense else 220.0) if members_full else (200.0 if _dense else 240.0)
	var max_party := maxf(base, content_h - hall_floor - gap)
	return minf(want, max_party)


func _is_side_panel_open() -> bool:
	var formation_open := _formation != null and is_instance_valid(_formation) and _formation.visible
	var info_open := _member_info != null and is_instance_valid(_member_info) and _member_info.visible
	var duty_open := _duty_panel != null and is_instance_valid(_duty_panel) and _duty_panel.visible
	return formation_open or info_open or duty_open


func _fit_party_strip() -> void:
	## Grow only by the amount 편성 is still clipped. Hall and detail keep the rest.
	if _party_wrap == null or _hall_wrap == null or _body_host == null:
		return
	if _is_side_panel_open():
		return
	_fit_party_card_slots()
	var gap := 6.0 if _dense else 8.0
	var body_h := _body_host.size.y
	if body_h < 32.0:
		return
	var want := _party_strip_height(body_h, gap)
	var members_full := (_mode == MENU_MEMBERS and not _is_side_panel_open())
	var hall_floor := (170.0 if _dense else 220.0) if members_full else (200.0 if _dense else 240.0)
	var hall_h := maxf(hall_floor, body_h - want - gap)
	want = maxf(96.0, body_h - hall_h - gap)
	if absf(want - _party_wrap.size.y) < 1.0 and absf(hall_h - _hall_wrap.size.y) < 1.0:
		return
	_hall_wrap.size.y = hall_h
	_hall_wrap.custom_minimum_size.y = hall_h
	if _detail_wrap:
		_detail_wrap.size.y = hall_h
		_detail_wrap.custom_minimum_size.y = hall_h
	_party_wrap.position.y = hall_h + gap
	_party_wrap.size.y = want
	_party_wrap.custom_minimum_size.y = want
	_fit_interior()


func _layout_wide(content_w: float, content_h: float) -> void:
	_body_scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	var compact_actions := _body_host.get_node_or_null("CompactActions")
	if compact_actions:
		compact_actions.visible = false
	_ensure_nav_orientation(false)
	_ensure_party_orientation(false)
	# Minimize left chrome; keep detail wide enough to read ATK/DEF rows.
	# When formation/member-info is open, use the same narrow nav as `_fit_formation`.
	# Mockup guild-members page: no right detail column — hall + party strips fill width.
	var panel_open := _is_side_panel_open()
	var members_full := (_mode == MENU_MEMBERS and not panel_open)
	## Leave room for full nav tile + selected rim so left edge is not clipped.
	## Wide enough for full menu icon border + glow without hall-panel clip.
	## Same menu rail on every guild page.
	var nav_w := _nav_rail_width(content_w)
	var detail_w := 0.0 if members_full else (clampf(content_w * RATIO_DETAIL, 220.0, 380.0) if panel_open else (248.0 if _dense else 268.0))
	var gap := 6.0 if _dense else 8.0
	var mid_w := content_w - nav_w - detail_w - gap * (1.0 if members_full else 2.0)
	# Party info + the 편성 row share one strip. Height follows the cards so the
	# button is not clipped, and the hall gives up that space instead of scaling away.
	var party_h := _party_strip_height(content_h, gap)
	var hall_floor := (170.0 if _dense else 220.0) if members_full else (200.0 if _dense else 240.0)
	var hall_h := maxf(hall_floor, content_h - party_h - gap)
	party_h = maxf(96.0, content_h - hall_h - gap)

	## Every guild page uses the same facility-style menu rail.
	var nav_host := _ensure_nav_host()
	nav_host.position = Vector2(0, 0)
	nav_host.size = Vector2(nav_w, content_h)
	nav_host.custom_minimum_size = Vector2(nav_w, content_h)
	nav_host.clip_contents = true
	var nav_scroll := nav_host.get_node_or_null("NavScroll") as ScrollContainer
	if nav_scroll:
		nav_scroll.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	## Explicit sizes — ScrollContainer will not expand children by size_flags alone.
	_fit_nav_rail(nav_w, content_h)

	_hall_wrap.position = Vector2(nav_w + gap, 0)
	_hall_wrap.size = Vector2(mid_w, hall_h)
	_hall_wrap.custom_minimum_size = Vector2(mid_w, hall_h)
	_fit_interior()

	_party_wrap.position = Vector2(nav_w + gap, hall_h + gap)
	_party_wrap.size = Vector2(mid_w + (0.0 if members_full else detail_w + gap), party_h)
	_party_wrap.custom_minimum_size = Vector2(0, party_h)

	# Formation and member info cover the hall. Leaving this panel visible lets
	# the selected lord name show through the formation header and get clipped.
	if members_full or panel_open:
		_detail_wrap.visible = false
	else:
		_detail_wrap.visible = true
		_detail_wrap.position = Vector2(nav_w + gap + mid_w + gap, 0)
		_detail_wrap.size = Vector2(detail_w, hall_h)
		_detail_wrap.custom_minimum_size = Vector2(detail_w, hall_h)

	_body_host.custom_minimum_size = Vector2(content_w, content_h)
	_body_host.size = Vector2(content_w, content_h)
	# PanelContainer sizes HallRoot on the next layout pass.
	call_deferred("_fit_interior")
	if _formation and _formation.visible:
		call_deferred("_fit_formation")
	elif _member_info and _member_info.visible:
		call_deferred("_fit_member_info")
	else:
		call_deferred("_fit_party_strip")


func _hall_area() -> Vector2:
	if _hall_root and _hall_root.size.x > 8.0 and _hall_root.size.y > 8.0:
		return _hall_root.size
	if _hall_wrap and _hall_wrap.size.x > 8.0:
		return _hall_wrap.size
	return Vector2(640, 280)


func _fit_interior() -> void:
	## Cover the hall panel and floor-pin so the banquet rug / actors sit like 시안
	## (crop excess stone floor under the table instead of bottom-pinning it in).
	if _hall_root == null:
		return
	var interior := _hall_root.get_node_or_null("Interior") as TextureRect
	if interior == null:
		return
	var area := _hall_area()
	if area.x < 8.0 or area.y < 8.0:
		return
	var w := area.x * INTERIOR_ZOOM
	var h := w / INTERIOR_ASPECT
	if h < area.y:
		h = area.y
		w = h * INTERIOR_ASPECT
	interior.anchor_left = 0.0
	interior.anchor_top = 0.0
	interior.anchor_right = 0.0
	interior.anchor_bottom = 0.0
	# Floor-pin: INTERIOR_FLOOR_T of the texture lands near INTERIOR_FLOOR_PIN of the panel.
	var pin_y := area.y * INTERIOR_FLOOR_PIN - h * INTERIOR_FLOOR_T
	# Keep some top furniture visible; never leave a gap under the panel.
	pin_y = clampf(pin_y, area.y - h, 0.0)
	interior.position = Vector2((area.x - w) * 0.5, pin_y)
	interior.size = Vector2(w, h)


func _ensure_nav_orientation(horizontal: bool) -> void:
	var want_h := horizontal
	var is_h := _nav_box is HBoxContainer
	if want_h == is_h and _nav_box.get_child_count() > 0:
		return
	var kids: Array = []
	for c in _nav_box.get_children():
		kids.append(c)
		_nav_box.remove_child(c)
	var old := _nav_box
	var parent := old.get_parent()
	var idx := old.get_index()
	parent.remove_child(old)
	old.queue_free()
	_nav_box = HBoxContainer.new() if want_h else VBoxContainer.new()
	_nav_box.add_theme_constant_override("separation", 6)
	parent.add_child(_nav_box)
	parent.move_child(_nav_box, idx)
	if want_h:
		# Skip old "길드 메뉴" label crowding the row — buttons only.
		for c2 in kids:
			if c2 is Label:
				c2.queue_free()
			else:
				_nav_box.add_child(c2)
				if c2 is Button:
					c2.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	else:
		_nav_box.add_child(UIStyle.label(tr("GUILD_GUILD_MENU"), 13, UIStyle.TEXT_DIM))
		for c3 in kids:
			if c3 is Label:
				c3.queue_free()
			else:
				_nav_box.add_child(c3)
				if c3 is Button:
					c3.size_flags_horizontal = Control.SIZE_EXPAND_FILL
					c3.custom_minimum_size = Vector2(0, 44)


func _ensure_party_orientation(vertical: bool) -> void:
	var want_v := vertical
	var is_v := _party_host is VBoxContainer
	if want_v == is_v:
		return
	var kids: Array = []
	for c in _party_host.get_children():
		kids.append(c)
		_party_host.remove_child(c)
	var parent := _party_host.get_parent()
	var idx := _party_host.get_index()
	parent.remove_child(_party_host)
	_party_host.queue_free()
	_party_host = VBoxContainer.new() if want_v else HBoxContainer.new()
	_party_host.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_party_host.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_party_host.add_theme_constant_override("separation", 8)
	parent.add_child(_party_host)
	parent.move_child(_party_host, idx)
	for c2 in kids:
		_party_host.add_child(c2)
		if c2 is Control:
			c2.size_flags_horizontal = Control.SIZE_EXPAND_FILL


func _format_num(n: int) -> String:
	var s := str(absi(n))
	var out := ""
	while s.length() > 3:
		out = "," + s.substr(s.length() - 3, 3) + out
		s = s.substr(0, s.length() - 3)
	out = s + out
	return ("-" if n < 0 else "") + out


func _load_tex(path: String, fallback: String = "") -> Texture2D:
	if path != "" and ResourceLoader.exists(path):
		var t := load(path) as Texture2D
		if t:
			return t
	if path != "":
		var abs_path := ProjectSettings.globalize_path(path) if path.begins_with("res://") else path
		if FileAccess.file_exists(abs_path):
			var img := Image.load_from_file(abs_path)
			if img and not img.is_empty():
				return ImageTexture.create_from_image(img)
	if fallback != "":
		return _load_tex(fallback, "")
	return null


func _make_resource_chip(icon_path: String, value: String) -> Label:
	var wrap := PanelContainer.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.06, 0.07, 0.12, 0.92)
	sb.border_color = Color(0.82, 0.68, 0.32)
	sb.set_border_width_all(1)
	sb.set_corner_radius_all(10)
	sb.content_margin_left = 6
	sb.content_margin_right = 8
	sb.content_margin_top = 3
	sb.content_margin_bottom = 3
	wrap.add_theme_stylebox_override("panel", sb)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 4)
	wrap.add_child(row)
	var ic := TextureRect.new()
	ic.texture = _load_tex(icon_path)
	ic.custom_minimum_size = Vector2(20, 20)
	ic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	ic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	ic.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(ic)
	var lab := UIStyle.label(value, 11, UIStyle.TEXT)
	lab.name = "Value"
	row.add_child(lab)
	var plus := UIStyle.label("+", 12, UIStyle.GOLD_BRIGHT)
	row.add_child(plus)
	lab.set_meta("chip_wrap", wrap)
	return lab


func _nav_caption(mid: String) -> String:
	if mid == MENU_FACILITY:
		return SceneRouter.hub_back_label()
	return tr(str(MI_NAV_LABEL.get(mid, "")))


func _make_mode_cb(mode: String) -> Callable:
	return func(): _set_mode(mode)


func _set_mode(mode: String) -> void:
	## The guild menu labels the 4th item 마을로 on every guild page.
	if mode == MENU_FACILITY:
		SceneRouter.go_hub()
		return
	_mode = mode
	_close_overlay()
	if mode == MENU_FACILITY:
		_hide_duty_panel()
		_hide_formation()
		_hide_member_info()
		_open_facility_panel()
	elif mode == MENU_PARTY:
		_hide_duty_panel()
		_hide_member_info()
		_open_formation(GameState.expedition_party_id)
	elif mode == MENU_DUTY:
		_hide_formation()
		_hide_member_info()
		_open_duty_panel()
	elif mode == MENU_STATS:
		_hide_duty_panel()
		_hide_formation()
		_open_member_info()
	else:
		_hide_duty_panel()
		_hide_formation()
		_hide_member_info()
	_refresh_all()


func _build_overlay() -> void:
	_overlay = ColorRect.new()
	_overlay.color = Color(0, 0, 0, 0.55)
	_overlay.set_anchors_preset(PRESET_FULL_RECT)
	_overlay.visible = false
	_overlay.mouse_filter = Control.MOUSE_FILTER_STOP
	# Must sit above hall sprites (they use local z_index for depth sorting).
	_overlay.z_index = 80
	add_child(_overlay)
	_overlay_panel = UIStyle.make_panel(true)
	_overlay.add_child(_overlay_panel)
	_fit_overlay()


func _fit_overlay() -> void:
	if _overlay_panel == null:
		return
	var vw := maxf(size.x, 320.0)
	var vh := maxf(size.y, 360.0)
	var pw := minf(720.0, vw - 24.0)
	var ph := minf(520.0, vh - 48.0)
	if _dense:
		pw = minf(vw - 20.0, 900.0)
		ph = minf(vh - 24.0, vh * 0.92)
	_overlay_panel.set_anchors_preset(PRESET_CENTER)
	_overlay_panel.custom_minimum_size = Vector2(pw, ph)
	_overlay_panel.offset_left = -pw * 0.5
	_overlay_panel.offset_right = pw * 0.5
	_overlay_panel.offset_top = -ph * 0.5
	_overlay_panel.offset_bottom = ph * 0.5


func _on_state() -> void:
	_refresh_all()


func _on_guild_roster_removed() -> void:
	## Discard cached drafts so removed members or reused party ids cannot return.
	_formation_state = {}
	if _formation and is_instance_valid(_formation) and not _formation.visible:
		var pid := str(_formation.get("party_kind"))
		if not GameState.list_guild_party_ids().has(pid):
			pid = GameState.expedition_party_id
		_formation.call("setup", pid)


func _on_message(text: String, is_error: bool) -> void:
	_toast.add_theme_color_override("font_color", UIStyle.DANGER if is_error else UIStyle.OK)
	_toast.text = text
	if _member_info and is_instance_valid(_member_info) and _member_info.visible:
		_sync_member_message(true)


func _sync_member_message(showing: bool) -> void:
	## The member browser uses the empty lower part of the navigation rail
	## so notifications do not overlap its panels.
	var nav_host := _body_host.get_node_or_null("NavHost") as Control
	if nav_host == null or _toast == null:
		return
	var msg := nav_host.get_node_or_null("MemberMessage") as Label
	if msg == null and showing:
		msg = UIStyle.label("", 13, UIStyle.OK)
		msg.name = "MemberMessage"
		msg.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		msg.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		msg.vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM
		msg.mouse_filter = Control.MOUSE_FILTER_IGNORE
		msg.z_index = 8
		nav_host.add_child(msg)
	if msg != null:
		msg.visible = showing
		msg.text = str(_member_info.call("_keep_korean_words", _toast.text)) if _member_info != null else _toast.text
		msg.add_theme_color_override("font_color", _toast.get_theme_color("font_color"))
		var mobile := _member_info != null and bool(_member_info.get("_dense"))
		msg.add_theme_font_size_override("font_size", 17 if mobile else 13)
		msg.set_anchors_and_offsets_preset(PRESET_BOTTOM_WIDE)
		msg.offset_left = 10
		msg.offset_right = -10
		msg.offset_top = -150
		msg.offset_bottom = -12
	_toast.visible = not showing


func _on_save_parties() -> void:
	GameState.save_game()
	GameState.emit_message(tr("GUILD_PARTY_SETUP_SAVED"))


func _refresh_all() -> void:
	_refresh_top()
	_refresh_nav()
	if _formation and _formation.visible:
		_fit_formation()
		return
	if _duty_panel and _duty_panel.visible:
		_fit_duty_panel()
		if _duty_panel.has_method("refresh"):
			_duty_panel.call("refresh")
		return
	if _member_info and _member_info.visible:
		_fit_member_info()
		return
	_refresh_hall()
	_refresh_detail()
	_refresh_party_cards()


func _refresh_top() -> void:
	if _top_gold:
		_top_gold.text = _format_num(int(GameState.gold))
	if _top_gem:
		_top_gem.text = str(int(GameState.mana_stones))
	_top_info.text = tr("GUILD_LV_MEMBERS_GOLD") % I18n.a([
		GameState.guild_name, GameState.guild_level,
		GameState.member_count_text(), _format_num(int(GameState.gold)),
	])


func _nav_rail_width(content_w: float) -> float:
	## 12.5% of the page on every guild screen. Never the full body width.
	## PC pages differ slightly in content width, so measure the screen instead.
	var base_w := size.x if _use_pc_menu() else content_w
	return clampf(base_w * MI_RATIO_NAV, 108.0, 260.0)


func _fit_nav_rail(nav_w: float, rail_h: float) -> void:
	if _nav_box == null:
		return
	## Every guild page uses the facility-style icon+label menu.
	_fit_formation_menu_nav(nav_w, rail_h)


func _ensure_formation_menu() -> void:
	if _formation_menu != null and is_instance_valid(_formation_menu):
		return
	var host := _ensure_nav_host()
	_formation_menu = PanelContainer.new()
	_formation_menu.name = "FormationMenu"
	_formation_menu.mouse_filter = Control.MOUSE_FILTER_STOP
	_formation_menu.z_index = 7
	_formation_menu.add_theme_stylebox_override("panel", UIStyle.panel_style())
	host.add_child(_formation_menu)
	var box := VBoxContainer.new()
	box.name = "FormationMenuBox"
	box.add_theme_constant_override("separation", 6)
	_formation_menu.add_child(box)
	var title := UIStyle.label(tr("GUILD_GUILD_MENU"), 14, UIStyle.TEXT_DIM)
	title.name = "FormationMenuTitle"
	box.add_child(title)
	for mid in MENU_IDS:
		if mid == MENU_FACILITY:
			## PC only: pushes 마을로 to the bottom, away from the page tabs.
			var spacer := Control.new()
			spacer.name = "MenuSpacer"
			spacer.mouse_filter = Control.MOUSE_FILTER_IGNORE
			spacer.size_flags_vertical = Control.SIZE_EXPAND_FILL
			box.add_child(spacer)
			var line := ColorRect.new()
			line.name = "MenuDivider"
			line.color = Color(UIStyle.GOLD, 0.4)
			line.custom_minimum_size = Vector2(0, 1)
			line.mouse_filter = Control.MOUSE_FILTER_IGNORE
			box.add_child(line)
		var b := Button.new()
		b.name = "FormationMenuBtn_%s" % mid
		b.focus_mode = Control.FOCUS_NONE
		b.text = ""
		b.clip_contents = true
		UIStyle.apply_button(b)
		b.pressed.connect(_make_mode_cb(mid))
		var row := HBoxContainer.new()
		row.name = "Row"
		row.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
		row.alignment = BoxContainer.ALIGNMENT_CENTER
		row.mouse_filter = Control.MOUSE_FILTER_IGNORE
		b.add_child(row)
		var icon := TextureRect.new()
		icon.name = "Icon"
		icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
		icon.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		icon.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		row.add_child(icon)
		var lab := UIStyle.label(_nav_caption(mid), 14, UIStyle.TEXT)
		lab.name = "Caption"
		lab.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		lab.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
		lab.mouse_filter = Control.MOUSE_FILTER_IGNORE
		lab.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
		lab.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		var texts := VBoxContainer.new()
		texts.name = "Texts"
		texts.add_theme_constant_override("separation", 0)
		texts.mouse_filter = Control.MOUSE_FILTER_IGNORE
		texts.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		row.add_child(texts)
		texts.add_child(lab)
		var stat := UIStyle.label("", 12, UIStyle.TEXT_DIM)
		stat.name = "Status"
		stat.mouse_filter = Control.MOUSE_FILTER_IGNORE
		texts.add_child(stat)
		box.add_child(b)
		_formation_menu_buttons[mid] = b


func _formation_menu_button_style(selected: bool, dense: bool) -> StyleBoxFlat:
	var s := UIStyle.button_pressed() if selected else UIStyle.button_normal()
	s.content_margin_left = 6 if dense else 10
	s.content_margin_right = 6 if dense else 10
	s.content_margin_top = 2
	s.content_margin_bottom = 2
	## 844 scales the viewport down, so a 2px border reads thinner than the approved frame.
	s.set_border_width_all(4 if dense else 2)
	return s


func _fit_formation_menu_nav(nav_w: float, rail_h: float) -> void:
	_ensure_formation_menu()
	_nav_box.visible = false
	var nav_scroll := _nav_box.get_parent() as Control
	if nav_scroll:
		nav_scroll.visible = false
		nav_scroll.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_formation_menu.visible = true
	var panel_sb := UIStyle.panel_style()
	var pad := 8 if _dense else 12
	panel_sb.content_margin_left = pad
	panel_sb.content_margin_right = pad
	panel_sb.content_margin_top = 8 if _dense else 10
	panel_sb.content_margin_bottom = 8 if _dense else 10
	panel_sb.set_border_width_all(3 if _dense else 2)
	_formation_menu.add_theme_stylebox_override("panel", panel_sb)
	var inset := 2.0
	var menu_size := Vector2(maxf(nav_w - inset * 2.0, 72.0), rail_h)
	_formation_menu.position = Vector2(inset, 0)
	_formation_menu.size = menu_size
	_formation_menu.custom_minimum_size = menu_size
	for extra in ["MenuSpacer", "MenuDivider"]:
		var node := _formation_menu.find_child(extra, true, false) as Control
		if node:
			node.visible = _use_pc_menu()
	if _use_pc_menu():
		_fit_pc_menu(panel_sb, rail_h)
		return
	var box := _formation_menu.get_node_or_null("FormationMenuBox") as VBoxContainer
	if box:
		box.add_theme_constant_override("separation", 8 if _dense else 6)
	var title := _formation_menu.find_child("FormationMenuTitle", true, false) as Label
	if title:
		## 844 window is scaled down from a 720-tall viewport, so dense sizes stay large in viewport pixels.
		var title_px := 22 if _dense else 16
		title.add_theme_font_size_override("font_size", title_px)
		var ui := get_node_or_null("/root/UIStyle")
		if ui and ui.has_method("apply_font"):
			ui.call("apply_font", title, title_px)
	var btn_h := 64.0 if _dense else 54.0
	var icon_px := 38 if _dense else 32
	var font_px := 22 if _dense else 16
	var menu_count := MENU_IDS.size()
	var title_h := 30.0 if _dense else 24.0
	var sep := 8.0 if _dense else 6.0
	var chrome := (16.0 if _dense else 20.0) + title_h + sep * float(menu_count)
	var fit_h := (rail_h - chrome) / float(maxi(menu_count, 1))
	if fit_h > 28.0:
		btn_h = minf(btn_h, fit_h)
	if btn_h < 48.0:
		icon_px = 28 if _dense else 26
		font_px = 18 if _dense else 15
	var gap := 10 if _dense else 12
	var label_col := _formation_menu_label_column(font_px)
	for mid in MENU_IDS:
		var b: Button = _formation_menu_buttons.get(mid)
		if b == null or not is_instance_valid(b):
			continue
		var selected := str(mid) == _active_menu_id()
		var icon_path := str(FORMATION_MENU_ICON.get(mid, "")) % ("on" if selected else "off")
		b.text = ""
		b.icon = null
		b.custom_minimum_size = Vector2(0, btn_h)
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var normal := _formation_menu_button_style(selected, _dense)
		var hover := normal.duplicate() as StyleBoxFlat
		hover.bg_color = Color(0.32, 0.26, 0.14, 1)
		hover.border_color = UIStyle.GOLD_BRIGHT
		b.add_theme_stylebox_override("normal", normal)
		b.add_theme_stylebox_override("hover", hover)
		b.add_theme_stylebox_override("pressed", normal)
		b.add_theme_stylebox_override("focus", normal)
		var row := b.get_node_or_null("Row") as HBoxContainer
		if row:
			row.alignment = BoxContainer.ALIGNMENT_CENTER
			row.offset_left = 0.0
			row.add_theme_constant_override("separation", gap)
			var stat := row.get_node_or_null("Texts/Status") as Label
			if stat:
				stat.visible = false
			var icon := row.get_node_or_null("Icon") as TextureRect
			if icon:
				icon.texture = _load_tex(icon_path)
				icon.custom_minimum_size = Vector2(icon_px, icon_px)
			var lab := row.get_node_or_null("Texts/Caption") as Label
			if lab:
				lab.text = _nav_caption(mid)
				lab.custom_minimum_size = Vector2(label_col, 0)
				lab.add_theme_font_size_override("font_size", font_px)
				lab.add_theme_color_override("font_color", UIStyle.GOLD_BRIGHT if selected else UIStyle.TEXT)
				var ui2 := get_node_or_null("/root/UIStyle")
				if ui2 and ui2.has_method("apply_font"):
					ui2.call("apply_font", lab, font_px)


func _active_menu_id() -> String:
	if _formation != null and is_instance_valid(_formation) and _formation.visible:
		return MENU_PARTY
	if _duty_panel != null and is_instance_valid(_duty_panel) and _duty_panel.visible:
		return MENU_DUTY
	if _member_info != null and is_instance_valid(_member_info) and _member_info.visible:
		return MENU_STATS
	return _mode


## PC guild menu: borderless rows, one gold selection, live status under each name.
func _fit_pc_menu(panel_sb: StyleBoxFlat, rail_h: float) -> void:
	panel_sb.content_margin_left = 8
	panel_sb.content_margin_right = 8
	panel_sb.content_margin_top = 10
	panel_sb.content_margin_bottom = 8
	var box := _formation_menu.get_node_or_null("FormationMenuBox") as VBoxContainer
	if box:
		box.add_theme_constant_override("separation", 4)
	var ui := get_node_or_null("/root/UIStyle")
	var title := _formation_menu.find_child("FormationMenuTitle", true, false) as Label
	if title and ui:
		ui.call("apply_font", title, 14)
	var tabs := MENU_IDS.size() - 1
	var row_h := clampf((rail_h - 130.0) / float(maxi(tabs, 1)), 44.0, 64.0)
	var active := _active_menu_id()
	for mid in MENU_IDS:
		var b: Button = _formation_menu_buttons.get(mid)
		if b == null or not is_instance_valid(b):
			continue
		var selected := str(mid) == active
		b.custom_minimum_size = Vector2(0, minf(row_h, 52.0) if mid == MENU_FACILITY else row_h)
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var normal := _formation_menu_button_style(selected, false)
		var hover := normal
		if not selected:
			hover = normal.duplicate() as StyleBoxFlat
			hover.border_color = Color.TRANSPARENT
			normal.bg_color = Color.TRANSPARENT
			normal.border_color = Color.TRANSPARENT
		b.add_theme_stylebox_override("normal", normal)
		b.add_theme_stylebox_override("hover", hover)
		b.add_theme_stylebox_override("pressed", hover)
		b.add_theme_stylebox_override("focus", normal)
		var row := b.get_node_or_null("Row") as HBoxContainer
		if row == null:
			continue
		row.alignment = BoxContainer.ALIGNMENT_BEGIN
		row.offset_left = 10.0
		row.add_theme_constant_override("separation", 10)
		var icon := row.get_node_or_null("Icon") as TextureRect
		if icon:
			var shared := str(FORMATION_MENU_ICON.get(mid, "")) % ("on" if selected else "off")
			icon.texture = _load_tex(str(PC_MENU_ICON.get(mid, shared)), shared)
			icon.custom_minimum_size = Vector2(30, 30)
		var lab := row.get_node_or_null("Texts/Caption") as Label
		if lab:
			lab.text = _nav_caption(mid)
			lab.custom_minimum_size = Vector2.ZERO
			if ui:
				ui.call("apply_font", lab, 16)
				if selected and ui.get("ui_font_bold") != null:
					lab.add_theme_font_override("font", ui.get("ui_font_bold"))
			lab.add_theme_color_override("font_color", UIStyle.GOLD_BRIGHT if selected else UIStyle.TEXT)
		var stat := row.get_node_or_null("Texts/Status") as Label
		if stat:
			stat.text = _menu_status_text(mid)
			stat.visible = stat.text != ""
			if ui:
				ui.call("apply_font", stat, 12)
			stat.add_theme_color_override("font_color", UIStyle.TEXT if selected else UIStyle.TEXT_DIM)


func _menu_status_text(mid: String) -> String:
	match mid:
		MENU_MEMBERS:
			return tr("GUILD_NAV_STAT_HOME") % int(GameState.guild_level)
		MENU_STATS:
			return tr("GUILD_NAV_STAT_MEMBERS") % GameState.member_count_text()
		MENU_PARTY, MENU_DUTY:
			var ids: Array = GameState.list_guild_party_ids()
			var formed := 0
			var others := 0
			var busy := 0
			for pid in ids:
				if not GameState.get_guild_party(pid).is_empty():
					formed += 1
				## The lord's party goes out in person and takes no delegated duty.
				if pid == GameState.expedition_party_id:
					continue
				others += 1
				if _is_party_busy(pid):
					busy += 1
			if mid == MENU_PARTY:
				return tr("GUILD_NAV_STAT_PARTY") % [formed, ids.size()]
			return tr("GUILD_NAV_STAT_DUTY") % [busy, others]
	return ""


func _is_party_busy(pid: String) -> bool:
	if GameState.is_party_training(pid) or GameState.is_mine_party(pid):
		return true
	for party in GameState.guild_party_list:
		if typeof(party) == TYPE_DICTIONARY and str(party.get("id", "")) == pid:
			return str(party.get("duty_status", "")) == "running"
	return false


func _formation_menu_label_column(font_px: int) -> float:
	## Longest caption keeps every label on one shared start x.
	var widest := 0.0
	var probe: Label = null
	for b in _formation_menu_buttons.values():
		if b is Button:
			probe = (b as Button).get_node_or_null("Row/Texts/Caption") as Label
			if probe:
				break
	var font: Font = null
	if probe:
		font = probe.get_theme_font("font")
	if font == null:
		return float(font_px) * 4.2
	for mid in MENU_IDS:
		var text := _nav_caption(mid)
		widest = maxf(widest, font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_px).x)
	return ceilf(widest)


func _show_painted_nav() -> void:
	if _formation_menu and is_instance_valid(_formation_menu):
		_formation_menu.visible = false
	if _nav_box:
		_nav_box.visible = true
		var nav_scroll := _nav_box.get_parent() as Control
		if nav_scroll:
			nav_scroll.visible = true
			nav_scroll.mouse_filter = Control.MOUSE_FILTER_STOP


func _fit_member_info_nav(nav_w: float, rail_h: float) -> void:
	## Painted bars from the menu sheet. Keep native aspect (no stretch).
	var menu_w := minf(nav_w * 0.96, nav_w - 4.0)
	var menu_h := menu_w / MI_NAV_BAR_ASPECT
	var nav_sep := maxf(menu_h * 0.28, 8.0)
	var need := menu_h * 4.0 + nav_sep * 3.0
	if need > rail_h - 6.0 and need > 1.0:
		var scale := (rail_h - 6.0) / need
		menu_h *= scale
		menu_w = menu_h * MI_NAV_BAR_ASPECT
		nav_sep *= scale
	_nav_box.add_theme_constant_override("separation", int(nav_sep))
	_nav_box.custom_minimum_size = Vector2(menu_w, rail_h)
	_nav_box.size = Vector2(menu_w, rail_h)
	_nav_box.position = Vector2(maxf((nav_w - menu_w) * 0.5, 2.0), 0)
	_nav_box.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	_nav_box.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_nav_box.alignment = BoxContainer.ALIGNMENT_BEGIN
	_nav_box.clip_contents = false
	var nav_scroll := _nav_box.get_parent() as ScrollContainer
	if nav_scroll:
		nav_scroll.clip_contents = false
		nav_scroll.z_index = 6
		var nav_host := nav_scroll.get_parent() as Control
		if nav_host and str(nav_host.name) == "NavHost":
			nav_host.clip_contents = false
			nav_host.z_index = 6
	for mid in MENU_IDS:
		var b: TextureButton = _nav_buttons.get(mid)
		if b == null or not is_instance_valid(b):
			continue
		var wrap := _nav_wrap_for(b)
		if wrap == null:
			continue
		## One child only — the painted bar. Hide the old icon+label row.
		var row := wrap.get_node_or_null("InfoNavRow") as Control
		if row:
			row.visible = false
		if b.get_parent() != wrap:
			var old_p := b.get_parent()
			if old_p:
				old_p.remove_child(b)
			wrap.add_child(b)
		wrap.add_theme_stylebox_override("panel", StyleBoxEmpty.new())
		wrap.custom_minimum_size = Vector2(menu_w, menu_h)
		wrap.size = Vector2(menu_w, menu_h)
		wrap.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		wrap.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		wrap.clip_contents = false
		var selected: bool = str(mid) == _mode
		var fmt := str(MI_NAV_BAR.get(mid, ""))
		var bar_path := fmt % ("on" if selected else "off")
		var bar_tex := _load_tex(bar_path)
		if bar_tex:
			b.texture_normal = bar_tex
			b.texture_pressed = bar_tex
			b.texture_hover = bar_tex
		b.visible = true
		b.mouse_filter = Control.MOUSE_FILTER_STOP
		b.ignore_texture_size = true
		b.stretch_mode = TextureButton.STRETCH_KEEP_ASPECT_CENTERED
		b.modulate = Color.WHITE
		b.custom_minimum_size = Vector2(menu_w, menu_h)
		b.size = Vector2(menu_w, menu_h)
		b.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		b.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		b.clip_contents = false


func _nav_wrap_for(b: TextureButton) -> PanelContainer:
	if b == null:
		return null
	var p := b.get_parent()
	if p is PanelContainer and str(p.name).begins_with("NavWrap_"):
		return p as PanelContainer
	## TextureButton may be parked on body host while in info-nav mode.
	var wrap_name := "NavWrap_%s" % _nav_id_for_button(b)
	if _nav_box:
		var w := _nav_box.get_node_or_null(wrap_name) as PanelContainer
		if w:
			return w
	return null


func _nav_id_for_button(b: TextureButton) -> String:
	for mid in _nav_buttons.keys():
		if _nav_buttons[mid] == b:
			return str(mid)
	var n := str(b.name)
	if n.begins_with("NavBtn_"):
		return n.substr(7)
	return ""


func _ensure_info_nav_row(wrap: PanelContainer, mid: String, menu_w: float, menu_h: float, icon_px: float, font_px: int, selected: bool) -> Control:
	var row_name := "InfoNavRow"
	var row := wrap.get_node_or_null(row_name) as Button
	if row == null:
		row = Button.new()
		row.name = row_name
		row.focus_mode = Control.FOCUS_NONE
		row.mouse_filter = Control.MOUSE_FILTER_STOP
		row.alignment = HORIZONTAL_ALIGNMENT_LEFT
		row.pressed.connect(_make_mode_cb(mid))
		## Clear button chrome — wrap StyleBox provides the frame.
		var empty := StyleBoxEmpty.new()
		row.add_theme_stylebox_override("normal", empty)
		row.add_theme_stylebox_override("hover", empty)
		row.add_theme_stylebox_override("pressed", empty)
		row.add_theme_stylebox_override("focus", empty)
		wrap.add_child(row)
		var hb := HBoxContainer.new()
		hb.name = "InfoNavHB"
		hb.mouse_filter = Control.MOUSE_FILTER_IGNORE
		hb.alignment = BoxContainer.ALIGNMENT_BEGIN
		hb.add_theme_constant_override("separation", 10)
		hb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		hb.size_flags_vertical = Control.SIZE_EXPAND_FILL
		row.add_child(hb)
		var icon := TextureRect.new()
		icon.name = "InfoNavIcon"
		icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
		icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		icon.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		hb.add_child(icon)
		var lab := Label.new()
		lab.name = "InfoNavLabel"
		lab.mouse_filter = Control.MOUSE_FILTER_IGNORE
		lab.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		lab.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		lab.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		hb.add_child(lab)
		_info_nav_labels[mid] = lab
	row.custom_minimum_size = Vector2(menu_w - 8.0, menu_h - 8.0)
	row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var hb2 := row.get_node_or_null("InfoNavHB") as HBoxContainer
	if hb2:
		var icon2 := hb2.get_node_or_null("InfoNavIcon") as TextureRect
		if icon2:
			icon2.custom_minimum_size = Vector2(icon_px, icon_px)
			var glyph_fmt := str(MI_NAV_GLYPH.get(mid, ""))
			var state := "on" if selected else "off"
			var gpath := glyph_fmt % state if glyph_fmt != "" else ""
			var gtex := _load_tex(gpath)
			if gtex == null:
				gtex = _load_tex(str(NAV_TEX_SELECTED.get(mid, "")) if selected else str(NAV_TEX.get(mid, "")))
			icon2.texture = gtex
		var lab2 := hb2.get_node_or_null("InfoNavLabel") as Label
		if lab2:
			lab2.text = _nav_caption(mid)
			lab2.add_theme_font_size_override("font_size", font_px)
			lab2.add_theme_color_override("font_color", Color(1.0, 0.92, 0.55) if selected else Color(0.97, 0.95, 0.90))
	return row


func _hide_info_nav_row(mid: String) -> void:
	var b: TextureButton = _nav_buttons.get(mid)
	if b == null or not is_instance_valid(b):
		return
	var wrap := _nav_box.get_node_or_null("NavWrap_%s" % mid) as PanelContainer
	if wrap == null:
		return
	var row := wrap.get_node_or_null("InfoNavRow") as Control
	if row:
		row.visible = false
	## Restore TextureButton as the sole PanelContainer child.
	if b.get_parent() != wrap:
		var old_p := b.get_parent()
		if old_p:
			old_p.remove_child(b)
		wrap.add_child(b)
	b.visible = true
	b.mouse_filter = Control.MOUSE_FILTER_STOP
	wrap.add_theme_stylebox_override("panel", StyleBoxEmpty.new())


func _set_member_info_nav_mode(enabled: bool) -> void:
	_member_info_nav_mode = enabled
	if not enabled:
		for mid in _nav_buttons.keys():
			_hide_info_nav_row(str(mid))


func _refresh_nav() -> void:
	## Refit inside the left rail only. The scroll's parent is the whole page
	## on the hall, and sizing from that width parks the bars under the hall.
	if _nav_box == null or not is_instance_valid(_nav_box):
		return
	var scroll := _nav_box.get_parent() as Control
	var host := scroll.get_parent() as Control if scroll else null
	var content_w := _body_host.size.x if _body_host and _body_host.size.x > 8.0 else maxf(size.x - 16.0, 640.0)
	var content_h := _body_host.size.y if _body_host and _body_host.size.y > 8.0 else 400.0
	var rail_w := _nav_rail_width(content_w)
	var rail_h := maxf(content_h, 200.0)
	if host and str(host.name) == "NavHost" and host.size.x > 8.0:
		rail_w = host.size.x
		rail_h = maxf(host.size.y, 200.0)
	if scroll:
		scroll.custom_minimum_size = Vector2(rail_w, 0)
		scroll.size = Vector2(rail_w, rail_h)
	_fit_nav_rail(rail_w, rail_h)


func _refresh_hall() -> void:
	if _hall_layer == null or _hall_wrap == null:
		return
	while _hall_layer.get_child_count() > 0:
		var c := _hall_layer.get_child(0)
		_hall_layer.remove_child(c)
		c.free()

	var pid := _selected_hall_party()
	var party_ids: Array = GameState.get_guild_party(pid)
	var lord: Dictionary = {}
	var others: Array = []
	for mid in party_ids:
		var m: Dictionary = GameState.get_member_by_id(str(mid))
		if m.is_empty():
			continue
		if str(m.get("job", "")) == "lord" and lord.is_empty():
			lord = m
		else:
			others.append(m)
	if lord.is_empty() and not others.is_empty():
		lord = others.pop_front()

	_fit_interior()
	var area := _hall_area()
	_hall_layer.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	_hall_layer.size = area
	_hall_layer.position = Vector2.ZERO
	_compose_stage(lord, others, area)
	_align_hall_nameplates(area)
	_add_hall_party_info(pid, area)
	_draw_hall_bubble()


func _align_hall_nameplates(area: Vector2) -> void:
	var actors: Array = []
	var common_y := 0.0
	var plate_h := 0.0
	for actor in _hall_layer.get_children():
		if actor is Control and actor.has_meta("member_id"):
			var plate := actor.get_node_or_null("HallNameplate") as Control
			if plate:
				actors.append(actor)
				common_y = maxf(common_y, (actor as Control).position.y + plate.position.y)
				plate_h = maxf(plate_h, plate.size.y)
	var shift := maxf(0.0, common_y + plate_h - (area.y - 12.0))
	for actor in actors:
		var c := actor as Control
		var plate := c.get_node("HallNameplate") as Control
		plate.position.y = common_y - c.position.y
		c.position.y -= shift


func _selected_hall_party() -> String:
	var ids: Array = GameState.list_guild_party_ids()
	if _hall_party_id != "" and ids.has(_hall_party_id):
		return _hall_party_id
	_hall_party_id = GameState.expedition_party_id
	return _hall_party_id


func _add_hall_party_info(pid: String, area: Vector2) -> void:
	var ids: Array = GameState.get_guild_party(pid)
	var cp := int(GameState.compute_party_combat_power(ids).get("party_cp", 0))
	var levels := 0
	for mid in ids:
		levels += int(GameState.get_member_by_id(str(mid)).get("level", 1))
	var avg := "%.1f" % (float(levels) / float(ids.size())) if not ids.is_empty() else "—"

	var info := PanelContainer.new()
	info.name = "SelectedPartyInfo"
	info.z_index = 3
	info.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.04, 0.05, 0.09, 0.90)
	sb.border_color = UIStyle.GOLD
	sb.set_border_width_all(1)
	sb.set_corner_radius_all(6)
	sb.content_margin_left = 12
	sb.content_margin_right = 12
	sb.content_margin_top = 4 if _dense else 7
	sb.content_margin_bottom = 4 if _dense else 7
	info.add_theme_stylebox_override("panel", sb)
	_hall_layer.add_child(info)

	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 12 if _dense else 22)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	info.add_child(row)
	var fs := 13 if _dense else 15
	var texts: Array = [
		GameState.guild_party_label(pid),
		"CP %s" % GameState.format_combat_power(cp),
		tr("GUILD_MEMBERS") % [ids.size(), GameState.PARTY_SIZE_MAX],
		tr("GUILD_AVG_LV") % I18n.a(avg),
		GameState.guild_party_purpose(pid),
	]
	for i in texts.size():
		var lab := UIStyle.label(str(texts[i]), fs, UIStyle.GOLD_BRIGHT if i < 2 else UIStyle.TEXT)
		lab.mouse_filter = Control.MOUSE_FILTER_IGNORE
		row.add_child(lab)

	var left := 180.0 if _dense else 200.0
	var available := maxf(100.0, area.x - left - 10.0)
	var wanted := info.get_combined_minimum_size()
	info.size = wanted
	info.position = Vector2(left + maxf(0.0, (available - wanted.x) * 0.5), 8)

	if ids.is_empty():
		var empty := UIStyle.label(tr("GUILD_NO_MEMBERS_IN_THIS_PARTY"), 14 if _dense else 17, UIStyle.TEXT)
		empty.name = "EmptyPartyMessage"
		empty.mouse_filter = Control.MOUSE_FILTER_IGNORE
		empty.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		empty.position = Vector2(0, area.y * 0.55)
		empty.size = Vector2(area.x, 30)
		empty.add_theme_color_override("font_outline_color", Color.BLACK)
		empty.add_theme_constant_override("outline_size", 4)
		_hall_layer.add_child(empty)


func _floor_y_for_hall(area: Vector2) -> float:
	## Shared foot baseline on the interior stone floor, above the party border.
	var interior: TextureRect = null
	if _hall_root:
		interior = _hall_root.get_node_or_null("Interior") as TextureRect
	var floor_y: float
	if interior and interior.size.y > 8.0:
		floor_y = interior.position.y + interior.size.y * INTERIOR_FLOOR_T
	else:
		floor_y = area.y * 0.78
	var max_y := area.y - ACTOR_FOOT_MARGIN
	var min_y := area.y * 0.55
	# Leave room below the feet for the members' nameplates.
	max_y = minf(max_y, area.y - 48.0)
	return clampf(floor_y - 12.0, min_y, max_y)


func _sprite_scale_vec(base: float) -> Vector2:
	## CONTENT_SCALE_ASPECT_EXPAND non-uniformly scales wide short windows.
	## Prefer the physical window aspect (win.size) over the design viewport.
	var win := get_window()
	var win_aspect := DESIGN_ASPECT
	if win and win.size.y > 0:
		win_aspect = float(win.size.x) / float(win.size.y)
	var y_mul := clampf(win_aspect / DESIGN_ASPECT, 1.0, 1.4)
	return Vector2(base, base * y_mul)


func _compose_stage(lord: Dictionary, others: Array, area: Vector2) -> void:
	## Guildmaster centered; L/R use per-side steps so opaque-edge gaps match.
	## Sprites are optically recentered so foot X == content center.
	var floor_y := _floor_y_for_hall(area)
	var center_x := area.x * 0.5
	var show: Array = []
	for i in mini(others.size(), HALL_MEMBER_CAP):
		show.append(others[i])
	var left_n := int(floor(float(show.size()) / 2.0))
	var left_list: Array = show.slice(0, left_n)
	var right_list: Array = show.slice(left_n, show.size())
	left_list.reverse()

	## A full bench needs a smaller scale so outer sprites stay inside the gold frame.
	var crowded := show.size() > 6
	var edge_pad := EDGE_SPRITE_PAD + (56.0 if crowded else 0.0)
	var fit := 1.0
	var scale_mem := SPRITE_SCALE
	var scale_lord := LORD_SCALE
	var gap_scale := 1.0
	var clear_l := VISUAL_GAP
	var clear_r := VISUAL_GAP
	var left_xs: Array = []
	var right_xs: Array = []
	for _fit_i in 8:
		scale_mem = SPRITE_SCALE * fit
		scale_lord = LORD_SCALE * fit
		var lord_r := _content_radius(str(lord.get("job", "lord")) if not lord.is_empty() else "lord", scale_lord)
		var left_inner_r := 0.0
		var right_inner_r := 0.0
		if not left_list.is_empty():
			left_inner_r = _content_radius(str(left_list[0].get("job", "dps")), scale_mem)
		if not right_list.is_empty():
			right_inner_r = _content_radius(str(right_list[0].get("job", "dps")), scale_mem)
		clear_l = lord_r + left_inner_r + VISUAL_GAP if not left_list.is_empty() else VISUAL_GAP
		clear_r = lord_r + right_inner_r + VISUAL_GAP if not right_list.is_empty() else VISUAL_GAP
		var left_steps: Array = _flank_visual_steps(left_list, scale_mem)
		var right_steps: Array = _flank_visual_steps(right_list, scale_mem)
		var lo := edge_pad
		var hi := area.x - edge_pad
		if not left_list.is_empty():
			lo = _content_radius(str(left_list[left_list.size() - 1].get("job", "dps")), scale_mem) + edge_pad
		if not right_list.is_empty():
			hi = area.x - (
				_content_radius(str(right_list[right_list.size() - 1].get("job", "dps")), scale_mem) + edge_pad
			)
		gap_scale = 1.0
		var placed_ok := false
		for _attempt in 8:
			left_xs = [] if left_list.is_empty() else _flank_xs_from_steps(
				center_x - clear_l * gap_scale, -1.0, left_steps, gap_scale
			)
			right_xs = [] if right_list.is_empty() else _flank_xs_from_steps(
				center_x + clear_r * gap_scale, 1.0, right_steps, gap_scale
			)
			var min_x := center_x
			var max_x := center_x
			for v in left_xs:
				min_x = minf(min_x, float(v))
			for v2 in right_xs:
				max_x = maxf(max_x, float(v2))
			if min_x >= lo - 0.5 and max_x <= hi + 0.5:
				placed_ok = true
				break
			var need_l := maxf(0.0, lo - min_x)
			var need_r := maxf(0.0, max_x - hi)
			var span := maxf(1.0, max_x - min_x)
			var floor_gap := 0.72 if crowded else 0.45
			gap_scale = clampf(gap_scale * maxf(floor_gap, (span - need_l - need_r) / span), floor_gap, 1.0)
		if placed_ok or fit <= 0.5:
			break
		fit *= 0.88

	for i in left_list.size():
		_spawn_hall_actor(left_list[i], Vector2(float(left_xs[i]), floor_y), scale_mem, false, 40 - i * 2, false)
	for j in right_list.size():
		_spawn_hall_actor(right_list[j], Vector2(float(right_xs[j]), floor_y), scale_mem, false, 40 - j * 2, true)

	if not lord.is_empty():
		var center_is_lord := str(lord.get("job", "")) == "lord"
		_spawn_hall_actor(lord, Vector2(center_x, floor_y), scale_lord if center_is_lord else scale_mem, center_is_lord, 55)

	print(
		"LOG: hall stage area=", area,
		" floor_y=", floor_y,
		" center_x=", center_x,
		" clear_l=", clear_l * gap_scale,
		" clear_r=", clear_r * gap_scale,
		" gap_scale=", gap_scale,
		" fit=", fit,
		" left=", left_list.size(),
		" right=", right_list.size()
	)

	if others.size() > HALL_MEMBER_CAP:
		var more := UIStyle.label(tr("GUILD_MORE") % (others.size() - HALL_MEMBER_CAP), 12, UIStyle.GOLD_BRIGHT)
		more.position = Vector2(10, maxf(36.0, area.y - 52.0))
		more.z_index = 60
		_hall_layer.add_child(more)


func _content_radius(job: String, scale_v: float) -> float:
	## Half-width of opaque combat_00 content (after optical recenter).
	var half := 64.0
	match job:
		"tank":
			half = 61.0
		"dps":
			half = 64.0
		"healer":
			half = 49.0
		"mage":
			half = 65.0
		"lord":
			half = 48.0
		_:
			half = 64.0
	return half * scale_v


func _sprite_recenter_x(job: String) -> float:
	## Sheet-space shift so opaque content centers on the foot (combat_00).
	match job:
		"tank":
			return 10.5
		"dps":
			return 17.5
		"healer":
			return -8.5
		"mage":
			return 36.5
		"lord":
			return 33.5
		_:
			return 0.0


func _flank_visual_steps(list: Array, scale_v: float) -> Array:
	## Center-to-center steps that keep VISUAL_GAP between opaque edges.
	var steps: Array = []
	for i in range(1, list.size()):
		var a := _content_radius(str(list[i - 1].get("job", "dps")), scale_v)
		var b := _content_radius(str(list[i].get("job", "dps")), scale_v)
		steps.append(a + b + VISUAL_GAP)
	return steps


func _flank_xs_from_steps(inner_x: float, dir: float, steps: Array, gap_scale: float) -> Array:
	var xs: Array = []
	var x := inner_x
	xs.append(x)
	for i in steps.size():
		# Keep nameplates from stacking when a crowded row compresses sprite gaps.
		var step := maxf(float(steps[i]) * gap_scale, NAMEPLATE_H + 42.0)
		x = x + dir * step
		xs.append(x)
	return xs


func _spawn_hall_actor(
	member: Dictionary,
	pos: Vector2,
	scale_v: float,
	is_lord: bool,
	z: int = 50,
	force_face_left: bool = false
) -> void:
	var mid := str(member.get("id", ""))
	var selected := mid == GameState.selected_guild_member_id
	# Selection/hit box ≈ visible idle body (sheet ~64px * scale, foot offset).
	var scl_box := _sprite_scale_vec(scale_v)
	var body_w := (34.0 if is_lord else 30.0) * scl_box.x
	var body_h := (40.0 if is_lord else 36.0) * scl_box.y
	var box_w := maxf(body_w + 8.0, 56.0)
	var box_h := NAMEPLATE_H + 3.0 + body_h
	var root := Control.new()
	root.set_meta("member_id", mid)
	# Keep z modest so modal overlay (z=80) always covers hall actors.
	root.z_index = mini(z + (6 if selected else 0) + (10 if is_lord else 0), 70)
	root.z_as_relative = true
	# pos = shared foot point on the floor line.
	root.position = Vector2(pos.x - box_w * 0.5, pos.y - box_h)
	root.custom_minimum_size = Vector2(box_w, box_h)
	root.size = Vector2(box_w, box_h)
	root.mouse_filter = Control.MOUSE_FILTER_STOP
	root.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	root.clip_contents = false
	_hall_layer.add_child(root)

	# Nameplate below the character's feet.
	var plate := PanelContainer.new()
	plate.name = "HallNameplate"
	plate.position = Vector2(0, box_h + 12.0)
	plate.custom_minimum_size = Vector2(box_w, NAMEPLATE_H)
	plate.size = Vector2(box_w, NAMEPLATE_H)
	plate.mouse_filter = Control.MOUSE_FILTER_IGNORE
	plate.z_index = 2
	var plate_sb := StyleBoxFlat.new()
	plate_sb.bg_color = Color(0.04, 0.04, 0.07, 0.88)
	plate_sb.border_color = Color(0.82, 0.68, 0.32, 0.55 if (selected or is_lord) else 0.35)
	plate_sb.set_border_width_all(1)
	plate_sb.set_corner_radius_all(3)
	plate_sb.content_margin_left = 3
	plate_sb.content_margin_right = 3
	plate_sb.content_margin_top = 1
	plate_sb.content_margin_bottom = 1
	plate.add_theme_stylebox_override("panel", plate_sb)
	var name_fs := 12
	if _dense:
		name_fs = 13
	elif is_lord or selected:
		name_fs = 12
	var name_col := UIStyle.GOLD_BRIGHT if (selected or is_lord) else Color(0.98, 0.96, 0.9)
	var name_l := UIStyle.label(str(member.get("name", "")), name_fs, name_col)
	name_l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	name_l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	name_l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	plate.add_child(name_l)
	root.add_child(plate)

	var body_x := (box_w - body_w) * 0.5
	var body_y := NAMEPLATE_H + 3.0
	if selected:
		# Thin ring only — sized to character body, not nameplate.
		var pad := 2.0
		var rx := body_x - pad
		var ry := body_y - pad
		var rw := body_w + pad * 2.0
		var rh := body_h + pad * 2.0
		var glow := ColorRect.new()
		glow.position = Vector2(rx, ry)
		glow.size = Vector2(rw, rh)
		glow.color = Color(1.0, 0.85, 0.35, 0.12)
		glow.mouse_filter = Control.MOUSE_FILTER_IGNORE
		root.add_child(glow)
		for edge in [
			[Vector2(rx, ry), Vector2(rw, 2)],
			[Vector2(rx, ry + rh - 2.0), Vector2(rw, 2)],
			[Vector2(rx, ry), Vector2(2, rh)],
			[Vector2(rx + rw - 2.0, ry), Vector2(2, rh)],
		]:
			var line := ColorRect.new()
			line.position = edge[0]
			line.size = edge[1]
			line.color = UIStyle.GOLD_BRIGHT
			line.mouse_filter = Control.MOUSE_FILTER_IGNORE
			root.add_child(line)

	var job := str(member.get("job", "dps"))
	var sprite_dir := LookCatalogScript.draw_dir(member)
	var spr := AnimatedSprite2D.new()
	spr.sprite_frames = SpriteFactory.ally_frames(job, sprite_dir)
	## The hall shows still characters: first idle frame only.
	spr.animation = &"idle"
	spr.stop()
	spr.frame = 0
	## Keep original art aspect (counteract canvas_items expand squash).
	var scl := _sprite_scale_vec(scale_v)
	spr.scale = scl
	# Feet on shared floor line; nudge X so opaque content centers on foot.
	# Member sheets are already centered in the job canvas, so skip the job offset.
	var rcx := 0.0 if sprite_dir != "" else _sprite_recenter_x(job) * scl.x
	if force_face_left:
		rcx = -rcx
	spr.position = Vector2(box_w * 0.5 + rcx, box_h)
	spr.centered = true
	spr.offset = Vector2(0, SPRITE_FOOT_OFFSET_Y)
	spr.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	if force_face_left:
		spr.flip_h = true
	root.add_child(spr)
	var visual_bottom := 0.0
	var frames := spr.sprite_frames
	if frames and frames.has_animation(&"idle"):
		for fi in frames.get_frame_count(&"idle"):
			var tex := frames.get_frame_texture(&"idle", fi)
			if tex == null:
				continue
			var key := tex.get_instance_id()
			if not _sprite_bottom_cache.has(key):
				var bottom := tex.get_height() * 0.5
				var img := tex.get_image()
				if img != null and not img.is_empty():
					if img.is_compressed():
						img.decompress()
					var used := img.get_used_rect()
					if used.size.y > 0:
						bottom = float(used.end.y) - tex.get_height() * 0.5
				_sprite_bottom_cache[key] = bottom
			visual_bottom = maxf(visual_bottom, (float(_sprite_bottom_cache[key]) + spr.offset.y) * scl.y)
	plate.position = Vector2(0, box_h + visual_bottom + 4.0)
	var plate_w := maxf(box_w, plate.get_combined_minimum_size().x)
	plate.size = Vector2(plate_w, maxf(NAMEPLATE_H, plate.get_combined_minimum_size().y))
	plate.position.x = (box_w - plate_w) * 0.5

	var btn := Button.new()
	btn.flat = true
	btn.position = Vector2(body_x, body_y)
	btn.size = Vector2(body_w, body_h)
	btn.focus_mode = Control.FOCUS_NONE
	btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	btn.button_down.connect(_make_select_cb(mid))
	root.add_child(btn)


func _load_hall_barks() -> void:
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(HALL_BARKS_PATH))
	if typeof(parsed) == TYPE_DICTIONARY:
		_hall_barks = parsed.get("lines", [])


## A random line that differs from the one before it.
func _pick_hall_bark() -> String:
	var pool := _hall_barks.duplicate()
	pool.erase(_hall_bubble_text)
	return str(pool.pick_random()) if not pool.is_empty() else _hall_bubble_text


func _say_in_hall(member_id: String) -> void:
	_hall_bubble_text = _pick_hall_bark()
	_hall_bubble_id = member_id
	_hall_bubble_serial += 1
	var serial := _hall_bubble_serial
	_draw_hall_bubble()
	await get_tree().create_timer(HALL_BUBBLE_SEC).timeout
	if is_inside_tree() and serial == _hall_bubble_serial:
		_hall_bubble_id = ""
		_draw_hall_bubble()


func _draw_hall_bubble() -> void:
	if _hall_layer == null:
		return
	var old := _hall_layer.get_node_or_null("HallBubble")
	if old != null:
		_hall_layer.remove_child(old)
		old.queue_free()
	if _hall_bubble_id == "":
		return
	for actor in _hall_layer.get_children():
		if not (actor is Control) or str(actor.get_meta("member_id", "")) != _hall_bubble_id:
			continue
		var lord := str(GameState.get_member_by_id(_hall_bubble_id).get("job", "")) == "lord"
		var bubble := UIStyle.speech_bubble(_hall_bubble_text, 17 if _dense else 15, lord)
		bubble.name = "HallBubble"
		bubble.z_index = 72
		_hall_layer.add_child(bubble)
		bubble.size = bubble.get_combined_minimum_size()
		var c := actor as Control
		bubble.position = Vector2(
			clampf(c.position.x + (c.size.x - bubble.size.x) * 0.5, 4.0, maxf(4.0, _hall_area().x - bubble.size.x - 4.0)),
			maxf(4.0, c.position.y + NAMEPLATE_H - bubble.size.y - 6.0)
		)
		return


func _make_select_cb(member_id: String) -> Callable:
	return func():
		_say_in_hall(member_id)
		if member_id != GameState.selected_guild_member_id:
			## Selecting saves and rebuilds the hall, freeing the pressed button. Let the bubble draw first.
			await get_tree().process_frame
			await get_tree().process_frame
			if not is_inside_tree():
				return
			GameState.select_guild_member(member_id)
		if _mode == MENU_STATS:
			_open_detail_stats()


func _refresh_detail() -> void:
	for c in _detail_box.get_children():
		c.queue_free()
	_detail_box.add_child(UIStyle.label(tr("GUILD_SELECTED_MEMBER"), 15, UIStyle.GOLD_BRIGHT))
	var m := GameState.get_member_by_id(GameState.selected_guild_member_id)
	if m.is_empty() and not GameState.members.is_empty():
		m = GameState.members[0]
		GameState.selected_guild_member_id = str(m.get("id", ""))
	if m.is_empty():
		_detail_box.add_child(UIStyle.label(tr("COMMON_NO_MEMBERS"), 13, UIStyle.TEXT_DIM))
		return

	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 10)
	_detail_box.add_child(head)
	var portrait := TextureRect.new()
	portrait.texture = _member_portrait(m, false)
	portrait.custom_minimum_size = Vector2(64, 64)
	portrait.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	portrait.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	portrait.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	head.add_child(portrait)
	var meta := VBoxContainer.new()
	head.add_child(meta)
	meta.add_child(UIStyle.label(str(m.get("name", "")), 17, UIStyle.GOLD_BRIGHT))
	meta.add_child(UIStyle.label("%s  ·  Lv.%d" % I18n.a([UIStyle.job_name(str(m.get("job", ""))), int(m.get("level", 1))]), 13))
	var preview := GameState.compute_combat_preview(m)
	meta.add_child(UIStyle.label("CP %s" % GameState.format_combat_power(int(preview.get("cp", 0))), 14, UIStyle.GOLD_BRIGHT))
	var need := GameState.exp_to_next_level(int(m.get("level", 1)))
	var exp_txt := tr("GUILD_EXP_MAX") if need <= 0 else "EXP %d / %d" % [int(m.get("exp", 0)), need]
	meta.add_child(UIStyle.label(exp_txt, 12, UIStyle.TEXT_DIM))
	var pk := GameState.member_party_kind(str(m.get("id", "")))
	var party_txt := GameState.guild_party_label(pk) if pk != "" else tr("COMMON_STANDBY")
	meta.add_child(UIStyle.label(tr("GUILD_ASSIGNED") % I18n.a(party_txt), 12, UIStyle.TEXT_DIM))
	if bool(m.get("injured", false)):
		meta.add_child(UIStyle.label(tr("GUILD_STATUS_INJURED"), 12, UIStyle.DANGER))

	_detail_box.add_child(HSeparator.new())
	_detail_box.add_child(UIStyle.label(tr("GUILD_COMBAT_POWER"), 14, UIStyle.GOLD))
	_detail_box.add_child(_stat_row(tr("GUILD_TOTAL_COMBAT_POWER_CP"), GameState.format_combat_power(int(preview.get("cp", 0)))))
	_detail_box.add_child(_stat_row(tr("GUILD_OFFENSE_SCORE"), str(int(preview.get("offense_score", 0)))))
	_detail_box.add_child(_stat_row(tr("GUILD_SURVIVAL_SCORE"), str(int(preview.get("survival_score", 0)))))
	_detail_box.add_child(_stat_row(tr("GUILD_SUPPORT_SCORE"), str(int(preview.get("utility_score", 0)))))
	_detail_box.add_child(HSeparator.new())
	_detail_box.add_child(UIStyle.label(tr("GUILD_BATTLE_STATS"), 14, UIStyle.GOLD))
	if str(m.get("job", "")) != "lord":
		_detail_box.add_child(_stat_row(tr("GUILD_RANK"), str(preview.get("grade", m.get("grade", "C")))))
	_detail_box.add_child(_stat_row(tr("COMMON_MAX_HP"), str(preview.get("hp", 0))))
	_detail_box.add_child(_stat_row(tr("COMMON_MAX_MP"), str(preview.get("mp", 0))))
	_detail_box.add_child(_stat_row(tr("GUILD_PHYSICAL_ATTACK"), str(preview.get("atk", 0))))
	_detail_box.add_child(_stat_row(tr("COMMON_MAGIC_ATTACK"), str(preview.get("matk", 0))))
	_detail_box.add_child(_stat_row(tr("COMMON_DEFENSE"), str(preview.get("def", 0))))
	_detail_box.add_child(_stat_row(tr("COMMON_MAGIC_DEFENSE"), str(preview.get("mdef", 0))))
	_detail_box.add_child(_stat_row(tr("GUILD_ATTACK_SPEED"), "%.2f" % float(preview.get("aspd", 1.0))))
	_detail_box.add_child(_stat_row(tr("GUILD_CRITICAL_CHANCE"), "%d%%" % int(round(float(preview.get("crit_chance", 0.0)) * 100.0))))
	_detail_box.add_child(_stat_row(tr("GUILD_DODGE_CHANCE"), "%d%%" % int(round(float(preview.get("dodge_chance", 0.0)) * 100.0))))
	_detail_box.add_child(_stat_row(tr("GUILD_MOVE_SPEED_SPD"), str(preview.get("spd", 0))))

	var stats: Dictionary = m.get("stats", {})
	if str(m.get("job", "")) == "lord":
		_detail_box.add_child(HSeparator.new())
		_detail_box.add_child(UIStyle.label(tr("GUILD_BASE_STATS"), 14, UIStyle.GOLD))
		_detail_box.add_child(_stat_row(tr("GUILD_STRENGTH_STR"), str(int(stats.get("str", 0)))))
		_detail_box.add_child(_stat_row(tr("GUILD_VITALITY_VIT"), str(int(stats.get("vit", 0)))))
		_detail_box.add_child(_stat_row(tr("GUILD_AGILITY_AGI"), str(int(stats.get("agi", 0)))))
		_detail_box.add_child(_stat_row(tr("GUILD_INTELLECT_INT"), str(int(stats.get("int", 0)))))
		_detail_box.add_child(_stat_row(tr("GUILD_WISDOM_WIS"), str(int(stats.get("wis", 0)))))

	var detail_btn := Button.new()
	detail_btn.text = tr("GUILD_DETAILED_STATS")
	detail_btn.custom_minimum_size = Vector2(0, 40)
	UIStyle.apply_button(detail_btn)
	detail_btn.pressed.connect(_open_detail_stats)
	_detail_box.add_child(detail_btn)

	_detail_box.add_child(HSeparator.new())
	_detail_box.add_child(UIStyle.label(tr("GUILD_EQUIPPED_GEAR"), 14, UIStyle.GOLD))
	_detail_box.add_child(UIStyle.label(tr("GUILD_TAP_A_SLOT_TO_CHANGE_GEAR"), 11, UIStyle.TEXT_DIM))
	var eq: Dictionary = m.get("equipment", {}) if typeof(m.get("equipment", {})) == TYPE_DICTIONARY else {}
	for slot in ["weapon", "armor", "accessory"]:
		var slot_btn := Button.new()
		var entry: Dictionary = {"id": "", "enhance": 0}
		var raw: Variant = eq.get(slot, "")
		if typeof(raw) == TYPE_DICTIONARY:
			var raw_d: Dictionary = raw
			entry = {"id": str(raw_d.get("id", "")), "enhance": int(raw_d.get("enhance", 0))}
		else:
			entry = {"id": str(raw), "enhance": 0}
		var item: Dictionary = GameState.get_item(str(entry.get("id", ""))) if str(entry.get("id", "")) != "" else {}
		var slot_ko: String = str({"weapon": tr("COMMON_WEAPON"), "armor": tr("COMMON_ARMOR_2"), "accessory": tr("COMMON_ACCESSORY")}.get(slot, slot))
		var label: String = tr("GUILD_EMPTY") % I18n.a(slot_ko)
		if not item.is_empty():
			var enh: int = int(entry.get("enhance", 0))
			label = "%s · %s%s" % I18n.a([slot_ko, str(item.get("name", "")), (" +%d" % enh) if enh > 0 else ""])
		slot_btn.text = label
		slot_btn.alignment = HORIZONTAL_ALIGNMENT_LEFT
		slot_btn.custom_minimum_size = Vector2(0, 36)
		UIStyle.apply_button(slot_btn)
		slot_btn.pressed.connect(_open_member_info)
		_detail_box.add_child(slot_btn)

	if _mode == MENU_MEMBERS:
		_detail_box.add_child(HSeparator.new())
		var list_head := HBoxContainer.new()
		list_head.add_theme_constant_override("separation", 8)
		_detail_box.add_child(list_head)
		var list_title := UIStyle.label(tr("GUILD_ALL_MEMBERS"), 13, UIStyle.TEXT_DIM)
		list_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		list_head.add_child(list_title)
		var sort_cp := Button.new()
		sort_cp.text = tr("GUILD_CP")
		sort_cp.custom_minimum_size = Vector2(72, 28)
		UIStyle.apply_button(sort_cp)
		sort_cp.pressed.connect(func():
			_member_sort_cp_desc = not _member_sort_cp_desc
			_refresh_detail()
		)
		list_head.add_child(sort_cp)
		var roster: Array = GameState.members.duplicate()
		if _member_sort_cp_desc:
			roster.sort_custom(func(a, b):
				var ca := GameState.get_member_combat_power_value(a)
				var cb := GameState.get_member_combat_power_value(b)
				if ca != cb:
					return ca > cb
				return str(a.get("name", "")) < str(b.get("name", ""))
			)
		for om in roster:
			var row := Button.new()
			var oid := str(om.get("id", ""))
			var ocp := GameState.get_member_combat_power_value(om)
			row.text = "%s  |  %s  |  Lv.%d  |  CP %s" % I18n.a([
				om.get("name"), UIStyle.job_name(str(om.get("job", ""))), int(om.get("level", 1)),
				GameState.format_combat_power(ocp)
			])
			row.alignment = HORIZONTAL_ALIGNMENT_LEFT
			row.custom_minimum_size = Vector2(0, 40)
			UIStyle.apply_button(row)
			if oid == GameState.selected_guild_member_id:
				row.add_theme_stylebox_override("normal", UIStyle.button_pressed())
			row.pressed.connect(_make_select_cb(oid))
			_detail_box.add_child(row)


func _stat_row(label: String, value: String) -> HBoxContainer:
	var row := HBoxContainer.new()
	var l := UIStyle.label(label, 12, UIStyle.TEXT_DIM)
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(l)
	row.add_child(UIStyle.label(value, 13, UIStyle.TEXT))
	return row


func _refresh_party_cards() -> void:
	var previous_scroll := _party_scroll.scroll_horizontal if _party_scroll else 0
	for c in _party_host.get_children():
		_party_host.remove_child(c)
		c.queue_free()
	var ids: Array = GameState.list_guild_party_ids()
	var ordered: Array = []
	if ids.has(GameState.expedition_party_id):
		ordered.append(GameState.expedition_party_id)
	for pid in ids:
		if str(pid) != GameState.expedition_party_id:
			ordered.append(str(pid))
	_selected_hall_party()
	for kind in ordered:
		_party_host.add_child(_make_party_card(str(kind)))
	_fit_party_card_slots()
	call_deferred("_equalize_party_card_heights")
	call_deferred("_restore_party_scroll", previous_scroll)


func _restore_party_scroll(value: int) -> void:
	if _party_scroll and is_instance_valid(_party_scroll):
		_party_scroll.scroll_horizontal = value


func _select_hall_party(pid: String) -> void:
	_hall_party_id = pid
	_refresh_hall()
	for card in _party_host.get_children():
		if card is PanelContainer:
			_style_party_card(card as PanelContainer, str(card.get_meta("party_id", "")) == pid)


func _style_party_card(card: PanelContainer, selected: bool) -> void:
	var sb := card.get_theme_stylebox("panel") as StyleBoxFlat
	if sb == null:
		return
	sb = sb.duplicate() as StyleBoxFlat
	sb.border_color = Color(0.15, 1.0, 1.0, 1.0) if selected else Color(0.82, 0.66, 0.28, 0.98)
	sb.set_border_width_all(3 if selected else 2)
	card.add_theme_stylebox_override("panel", sb)
	card.set_meta("selected", selected)


func _pass_party_card_input(node: Node) -> void:
	for child in node.get_children():
		if child is Control:
			var control := child as Control
			if control is BaseButton:
				control.gui_input.connect(_on_party_card_input.bind(str(node.get_meta("party_id", "")), false))
			else:
				control.mouse_filter = Control.MOUSE_FILTER_PASS
				control.gui_input.connect(_on_party_card_input.bind(str(node.get_meta("party_id", "")), true))
		if node.has_meta("party_id"):
			child.set_meta("party_id", node.get_meta("party_id"))
		_pass_party_card_input(child)


func _party_under_pointer() -> Array:
	var hovered := get_viewport().gui_get_hovered_control()
	var is_button := false
	var node: Node = hovered
	while node != null:
		if node is BaseButton:
			is_button = true
		if node.get_parent() == _party_host and node.has_meta("party_id"):
			return [str(node.get_meta("party_id")), is_button]
		node = node.get_parent()
	return ["", false]


func _input(event: InputEvent) -> void:
	## Track the party id so a periodic card refresh cannot cancel a click.
	if _party_scroll == null or _party_host == null:
		return
	if event is InputEventMouseButton and (event as InputEventMouseButton).button_index == MOUSE_BUTTON_LEFT:
		var mb := event as InputEventMouseButton
		if mb.pressed:
			var hit := _party_under_pointer()
			_party_press_id = str(hit[0]) if not bool(hit[1]) else ""
			_party_drag_active = _party_press_id != "" and _party_scroll.is_visible_in_tree()
			_party_drag_moved = false
			_party_drag_start = get_viewport().get_mouse_position()
			_party_drag_scroll = _party_scroll.scroll_horizontal
		elif _party_drag_active:
			var hit := _party_under_pointer()
			var pid := _party_press_id
			_party_drag_active = false
			_party_press_id = ""
			if not _party_drag_moved and str(hit[0]) == pid and not bool(hit[1]):
				_select_hall_party(pid)
	elif event is InputEventMouseMotion and _party_drag_active:
		var delta := get_viewport().get_mouse_position() - _party_drag_start
		if absf(delta.x) > 12.0:
			_party_drag_moved = true
		if _party_drag_moved:
			_party_scroll.scroll_horizontal = _party_drag_scroll - int(round(delta.x))


func _on_party_card_input(event: InputEvent, _pid: String, _allow_select: bool = true) -> void:
	if _party_scroll == null:
		return
	if event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.pressed and mb.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_LEFT]:
			_party_scroll.scroll_horizontal -= 100
			get_viewport().set_input_as_handled()
		elif mb.pressed and mb.button_index in [MOUSE_BUTTON_WHEEL_DOWN, MOUSE_BUTTON_WHEEL_RIGHT]:
			_party_scroll.scroll_horizontal += 100
			get_viewport().set_input_as_handled()


func _equalize_party_card_heights() -> void:
	if _party_host == null:
		return
	var max_h := 0.0
	for c in _party_host.get_children():
		if c is Control:
			max_h = maxf(max_h, (c as Control).get_combined_minimum_size().y)
	if max_h < 8.0:
		return
	# Equal card heights at the content minimum. Do not clamp shorter than that —
	# the clamp was cutting the bottom of 편성 when the strip was a fixed 132px.
	for c2 in _party_host.get_children():
		if c2 is Control:
			(c2 as Control).custom_minimum_size.y = max_h
	call_deferred("_fit_party_card_slots")
	call_deferred("_fit_party_strip")


func _fit_party_card_slots() -> void:
	## Four hall cards are narrower than three. Shrink faces so every portrait stays inside.
	if _party_host == null or not is_instance_valid(_party_host):
		return
	var n := _party_host.get_child_count()
	if n <= 0:
		return
	var sep := float(_party_host.get_theme_constant("separation"))
	## Host width follows card minimums, so fit against the visible strip instead.
	var avail := 0.0
	if _party_wrap:
		avail = _party_wrap.size.x - 20.0
	if avail < 32.0:
		avail = _party_host.size.x
	if avail < 32.0:
		return
	if _party_scroll and _party_scroll.size.x >= 32.0:
		avail = _party_scroll.size.x
	var visible_n := mini(n, GameState.HALL_PARTY_STRIP_MAX)
	var each := (avail - sep * float(maxi(0, visible_n - 1))) / float(visible_n)
	for card in _party_host.get_children():
		if card is Control:
			var c := card as Control
			c.custom_minimum_size.x = floorf(each) if n > visible_n else 0.0
	var inner := maxf(80.0, each - 14.0)
	var gap := 3.0 if _dense else 4.0
	var slot := clampf(floor((inner - gap * 4.0) / 5.0), 26.0, 36.0 if _dense else 46.0)
	for card in _party_host.get_children():
		if not (card is Control):
			continue
		for row in card.find_children("PartyFaces", "HBoxContainer", true, false):
			(row as HBoxContainer).add_theme_constant_override("separation", int(gap))
		for face in card.find_children("PartyFace", "PanelContainer", true, false):
			(face as Control).custom_minimum_size = Vector2(slot, slot)
		for plate in card.find_children("PartyNameplate", "PanelContainer", true, false):
			(plate as Control).custom_minimum_size = Vector2(slot, 0)


func _make_party_card(kind: String) -> PanelContainer:
	## 시안: tinted panel, title banner + count, centered CP, face squares, name pills under.
	var accent := Color(0.35, 0.55, 0.32)
	var bg := Color(0.07, 0.12, 0.09, 0.94)
	match kind:
		"hunt":
			accent = Color(0.28, 0.5, 0.3)
			bg = Color(0.08, 0.14, 0.10, 0.94)
		"train":
			accent = Color(0.55, 0.42, 0.18)
			bg = Color(0.14, 0.11, 0.07, 0.94)
		"defend":
			accent = Color(0.25, 0.38, 0.58)
			bg = Color(0.08, 0.10, 0.16, 0.94)
	var members_full := (_mode == MENU_MEMBERS and not _is_side_panel_open())
	var card := PanelContainer.new()
	card.name = "PartyCard_%s" % kind
	card.set_meta("party_id", kind)
	card.mouse_filter = Control.MOUSE_FILTER_PASS
	card.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	card.tooltip_text = tr("GUILD_SELECT") % I18n.a(GameState.guild_party_label(kind))
	card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	card.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	card.clip_contents = true
	## Share the strip evenly. Portrait/name minimums must not push edge cards out.
	card.custom_minimum_size = Vector2(0, 0)
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = Color(0.82, 0.66, 0.28, 0.98)
	sb.set_border_width_all(2)
	sb.set_corner_radius_all(6)
	sb.content_margin_left = 6
	sb.content_margin_right = 6
	sb.content_margin_top = 4 if _dense else 6
	sb.content_margin_bottom = 6 if _dense else 10
	card.add_theme_stylebox_override("panel", sb)

	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 2 if _dense else 4)
	vb.alignment = BoxContainer.ALIGNMENT_BEGIN
	vb.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	card.add_child(vb)

	var ids: Array = GameState.get_guild_party(kind)
	var formation_slots: Array = GameState.get_guild_party_slots(kind)
	var max_n: int = GameState.PARTY_SIZE_MAX
	var party_pwr: Dictionary = GameState.compute_party_combat_power(ids)

	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 6)
	head.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	vb.add_child(head)
	var header_tex: Texture2D = null
	if header_tex:
		var ht := TextureRect.new()
		ht.texture = header_tex
		# Keep banner wide enough that "사냥 파티" etc. stay readable on 844.
		ht.custom_minimum_size = Vector2(110 if _dense else 168, 22 if _dense else 30)
		ht.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		ht.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		ht.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		ht.mouse_filter = Control.MOUSE_FILTER_IGNORE
		head.add_child(ht)
	else:
		var duty_txt := GameState.guild_party_purpose(kind)
		var repeating := false
		if kind != GameState.expedition_party_id:
			var party_duty := ""
			for entry in GameState.guild_party_list:
				if typeof(entry) == TYPE_DICTIONARY and str(entry.get("id", "")) == kind:
					party_duty = str(entry.get("duty", ""))
					repeating = bool(entry.get("duty_repeat", false))
					break
			duty_txt = GameState.duty_label(party_duty) if party_duty != "" else tr("COMMON_NO_DUTY_SET")
			if repeating and party_duty != "":
				duty_txt += tr("COMMON_REPEAT")
		elif _dense or GameState.list_guild_party_ids().size() >= 4:
			duty_txt = tr("COMMON_LED_BY_LORD")
		if _dense:
			## Four cards share the strip; stack the name so it stays readable.
			var title_col := VBoxContainer.new()
			title_col.add_theme_constant_override("separation", 0)
			title_col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			var name_lab := UIStyle.label(GameState.guild_party_label(kind), 11, UIStyle.GOLD_BRIGHT)
			name_lab.clip_text = true
			name_lab.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
			title_col.add_child(name_lab)
			var duty_lab := UIStyle.label(duty_txt, 9, UIStyle.TEXT)
			duty_lab.clip_text = true
			duty_lab.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
			title_col.add_child(duty_lab)
			head.add_child(title_col)
		else:
			var title := UIStyle.label("%s · %s" % I18n.a([GameState.guild_party_label(kind), duty_txt]), 13, UIStyle.GOLD_BRIGHT)
			title.clip_text = true
			title.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
			title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			head.add_child(title)
	var count_lab := UIStyle.label("%d / %d" % [ids.size(), max_n], 10 if _dense else 12, UIStyle.TEXT)
	count_lab.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	head.add_child(count_lab)

	# 시안: party CP centered under the header banner.
	var cp_row := HBoxContainer.new()
	cp_row.add_theme_constant_override("separation", 4)
	cp_row.alignment = BoxContainer.ALIGNMENT_CENTER
	vb.add_child(cp_row)
	var cp_val := int(party_pwr.get("party_cp", 0))
	var cp_lab := UIStyle.label(tr("COMMON_PARTY_CP") % I18n.a(GameState.format_combat_power(cp_val)), 10 if _dense else 12, UIStyle.GOLD_BRIGHT)
	cp_lab.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	cp_row.add_child(cp_lab)

	## Column per slot: face square + name pill overlapping bottom (시안).
	var portraits := HBoxContainer.new()
	portraits.name = "PartyFaces"
	portraits.add_theme_constant_override("separation", 3 if _dense else 4)
	portraits.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	portraits.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	portraits.alignment = BoxContainer.ALIGNMENT_CENTER
	vb.add_child(portraits)
	var slot_sz := 36.0 if _dense else 48.0
	var name_h := 12.0 if _dense else 14.0
	var add_tex := _load_tex(ICON_SLOT_ADD)
	var empty_tex := _load_tex("res://assets/ui/party/guild_members/icons/slot_empty.png")
	var kind_copy: String = kind
	for i in max_n:
		var col := VBoxContainer.new()
		col.add_theme_constant_override("separation", 1)
		col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		col.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
		col.alignment = BoxContainer.ALIGNMENT_CENTER
		portraits.add_child(col)

		var slot := PanelContainer.new()
		slot.name = "PartyFace"
		var ssb := StyleBoxFlat.new()
		ssb.bg_color = Color(0.05, 0.06, 0.1, 0.95)
		ssb.border_color = Color(0.9, 0.74, 0.28, 0.98)
		ssb.set_border_width_all(2)
		ssb.set_corner_radius_all(5)
		ssb.content_margin_left = 1
		ssb.content_margin_right = 1
		ssb.content_margin_top = 1
		ssb.content_margin_bottom = 1
		slot.add_theme_stylebox_override("panel", ssb)
		slot.custom_minimum_size = Vector2(slot_sz, slot_sz)
		slot.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		slot.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
		slot.clip_contents = true
		col.add_child(slot)
		if i < formation_slots.size() and str(formation_slots[i]) != "":
			var mem := GameState.get_member_by_id(str(formation_slots[i]))
			var face_host := Control.new()
			face_host.custom_minimum_size = Vector2(slot_sz - 4.0, slot_sz - 4.0)
			face_host.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			face_host.size_flags_vertical = Control.SIZE_EXPAND_FILL
			face_host.clip_contents = true
			face_host.mouse_filter = Control.MOUSE_FILTER_IGNORE
			slot.add_child(face_host)
			var tr := TextureRect.new()
			tr.texture = _member_portrait(mem, true)
			tr.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
			tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			## Keep face aspect; cover square without squash.
			tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
			tr.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
			tr.tooltip_text = "%s Lv.%d" % I18n.a([mem.get("name", ""), int(mem.get("level", 1))])
			tr.mouse_filter = Control.MOUSE_FILTER_IGNORE
			face_host.add_child(tr)
			## Name pill under portrait, overlapping bottom edge like 시안.
			var name_row := HBoxContainer.new()
			name_row.alignment = BoxContainer.ALIGNMENT_CENTER
			name_row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			name_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
			col.add_child(name_row)
			var nameplate := PanelContainer.new()
			nameplate.name = "PartyNameplate"
			nameplate.mouse_filter = Control.MOUSE_FILTER_IGNORE
			nameplate.clip_contents = true
			var nsb := StyleBoxFlat.new()
			nsb.bg_color = Color(0.02, 0.02, 0.04, 0.92)
			nsb.border_color = Color(0.88, 0.72, 0.3, 0.98)
			nsb.set_border_width_all(1)
			nsb.set_corner_radius_all(8)
			nsb.content_margin_left = 4 if _dense else 6
			nsb.content_margin_right = 4 if _dense else 6
			nsb.content_margin_top = 0
			nsb.content_margin_bottom = 0
			nameplate.add_theme_stylebox_override("panel", nsb)
			var nm := UIStyle.label(str(mem.get("name", "")), 8 if _dense else 10, UIStyle.TEXT)
			nm.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			nm.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
			nm.mouse_filter = Control.MOUSE_FILTER_IGNORE
			nm.clip_text = true
			nm.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
			nm.custom_minimum_size = Vector2(0, 0)
			nameplate.add_child(nm)
			name_row.add_child(nameplate)
		else:
			var empty_btn := Button.new()
			empty_btn.flat = true
			empty_btn.focus_mode = Control.FOCUS_NONE
			empty_btn.custom_minimum_size = Vector2(slot_sz - 4.0, slot_sz - 4.0)
			empty_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			empty_btn.size_flags_vertical = Control.SIZE_EXPAND_FILL
			empty_btn.pressed.connect(func(): _open_assign(kind_copy))
			var empty := TextureRect.new()
			empty.texture = add_tex if add_tex else empty_tex
			empty.set_anchors_preset(PRESET_FULL_RECT)
			empty.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			empty.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
			empty.mouse_filter = Control.MOUSE_FILTER_IGNORE
			empty_btn.add_child(empty)
			if empty.texture == null:
				empty_btn.text = "+"
				empty_btn.add_theme_color_override("font_color", UIStyle.GOLD_BRIGHT)
			slot.add_child(empty_btn)
			## Spacer so empty slots share height with named columns.
			var spacer := Control.new()
			spacer.custom_minimum_size = Vector2(0, name_h - 4.0)
			spacer.mouse_filter = Control.MOUSE_FILTER_IGNORE
			col.add_child(spacer)

	# Soft bottom flourish (시안 gold divider).
	var flourish := ColorRect.new()
	flourish.custom_minimum_size = Vector2(0, 2)
	flourish.color = Color(accent.r, accent.g, accent.b, 0.35)
	flourish.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vb.add_child(flourish)

	# Mockup members page has no per-column 편성 button; empty + opens formation.
	if not members_full:
		var edit := Button.new()
		edit.text = tr("GUILD_EDIT")
		edit.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		edit.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		UIStyle.apply_button(edit)
		var btn_h := 26.0 if _dense else 32.0
		edit.custom_minimum_size = Vector2(0, btn_h)
		edit.clip_text = false
		if _dense:
			edit.add_theme_font_size_override("font_size", 13)
		for style_name in ["normal", "hover", "pressed"]:
			var base_sb: StyleBoxFlat
			match style_name:
				"hover":
					base_sb = UIStyle.button_hover()
				"pressed":
					base_sb = UIStyle.button_pressed()
				_:
					base_sb = UIStyle.button_normal()
			var compact_sb := base_sb.duplicate() as StyleBoxFlat
			compact_sb.content_margin_top = 2 if _dense else 4
			compact_sb.content_margin_bottom = 2 if _dense else 4
			compact_sb.content_margin_left = 8
			compact_sb.content_margin_right = 8
			edit.add_theme_stylebox_override(style_name, compact_sb)
		edit.pressed.connect(func(): _open_assign(kind_copy))
		vb.add_child(edit)
	card.gui_input.connect(_on_party_card_input.bind(kind, true))
	_pass_party_card_input(card)
	_style_party_card(card, kind == _selected_hall_party())
	return card


func _open_assign(kind: String) -> void:
	_mode = MENU_PARTY
	_refresh_nav()
	_open_formation(kind)


func _ensure_duty_result() -> void:
	if _duty_result != null:
		return
	_duty_result = PartyDutyResultPanelScript.new()
	_duty_result.name = "DutyResultOverlay"
	add_child(_duty_result)
	_duty_result.closed.connect(_refresh_all)


func _open_party_duty_result(party_id: String) -> void:
	_ensure_duty_result()
	var report: Dictionary = GameState.latest_duty_report(party_id)
	if report.is_empty():
		return
	_duty_result.call("show_report", report)


func _open_formation(kind: String) -> void:
	_assign_kind = kind
	_mode = MENU_PARTY
	_refresh_nav()
	_close_overlay()
	_hide_duty_panel()
	_hide_member_info()
	if _hall_wrap:
		_hall_wrap.visible = false
	if _detail_wrap:
		_detail_wrap.visible = false
	if _party_wrap:
		_party_wrap.visible = false
	if _formation == null:
		_formation = PartyFormationPanelScript.new()
		_formation.name = "PartyFormation"
		_body_host.add_child(_formation)
		_formation.closed.connect(_on_formation_closed)
		_formation.saved.connect(func(_k): _refresh_party_cards())
		_formation.disbanded.connect(func(k: String): _assign_kind = k)
	_formation.visible = true
	# Avoid duplicate bottom chrome while formation shows its own party strip + actions.
	if _footer:
		_footer.visible = false
	_apply_responsive_layout()
	_fit_formation()
	if not _formation_state.is_empty() and str(_formation_state.get("party_kind", "")) == kind:
		_formation.call("restore_view_state", _formation_state)
	else:
		_formation.call("setup", kind)
	# Re-lock shell after rebuild so content min-width cannot spill past the body.
	_fit_formation()


func _fit_formation() -> void:
	if _formation == null or not is_instance_valid(_formation):
		return
	## Same columns as member info: nav 12.5% / center 52.8% / detail 31.2%.
	var area := _body_host.size
	if area.x < 8.0 or area.y < 8.0:
		area = Vector2(maxf(size.x - 16.0, 640.0), maxf(size.y - 120.0, 280.0))
	var gap := clampf(size.x * 0.007, 6.0, 14.0)
	var right_pad := clampf(size.x * 0.006, 6.0, 12.0)
	var usable := maxf(area.x - gap - right_pad, 400.0)
	var nav_w := _nav_rail_width(usable)
	var form_w := maxf(200.0, usable - nav_w)
	var detail_w := usable * MI_RATIO_DETAIL
	var nav_host := _ensure_nav_host()
	nav_host.position = Vector2(0, 0)
	nav_host.size = Vector2(nav_w, area.y)
	nav_host.custom_minimum_size = Vector2(nav_w, area.y)
	## Formation still needs a hard rail edge; glow pad lives inside the tile texture.
	nav_host.clip_contents = true
	var nav_scroll := nav_host.get_node_or_null("NavScroll") as ScrollContainer
	if nav_scroll == null:
		nav_scroll = _body_host.get_node_or_null("NavScroll") as ScrollContainer
	if nav_scroll:
		nav_scroll.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
		nav_scroll.clip_contents = false
	_fit_nav_rail(nav_w, area.y)
	var fpos := Vector2(nav_w + gap, 0)
	var fsize := Vector2(form_w, maxf(200.0, area.y))
	_pin_panel_beside_nav(_formation, fpos, fsize)
	_formation.clip_contents = true
	if _formation.has_method("set_layout_ratios"):
		_formation.call("set_layout_ratios", MI_RATIO_LIST, MI_RATIO_DETAIL, detail_w)
	if _formation.has_method("_apply_shell_size"):
		_formation.call("_apply_shell_size", fsize)


func _pin_panel_beside_nav(panel: Control, pos: Vector2, panel_size: Vector2) -> void:
	## Full-rect anchors ignore size and cover the left menu.
	panel.set_anchors_preset(Control.PRESET_TOP_LEFT)
	panel.anchor_right = 0.0
	panel.anchor_bottom = 0.0
	panel.offset_right = 0.0
	panel.offset_bottom = 0.0
	panel.position = pos
	panel.custom_minimum_size = panel_size
	panel.size = panel_size


func _ensure_nav_host() -> Control:
	## Clip host so ScrollContainer content min-width cannot spill into formation.
	var host := _body_host.get_node_or_null("NavHost") as Control
	if host != null:
		return host
	host = Control.new()
	host.name = "NavHost"
	host.clip_contents = true
	_body_host.add_child(host)
	_body_host.move_child(host, 0)
	var nav_scroll := _body_host.get_node_or_null("NavScroll") as ScrollContainer
	if nav_scroll and nav_scroll.get_parent() == _body_host:
		_body_host.remove_child(nav_scroll)
		host.add_child(nav_scroll)
		nav_scroll.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	return host


func _hide_formation() -> void:
	if _formation and is_instance_valid(_formation):
		var st: Variant = _formation.call("view_state")
		if typeof(st) == TYPE_DICTIONARY:
			_formation_state = st
		_formation.visible = false
	var covered := _duty_panel_open()
	if _footer:
		_footer.visible = not covered
	if _hall_wrap:
		_hall_wrap.visible = not covered
	if _detail_wrap:
		_detail_wrap.visible = not covered
	if _party_wrap:
		_party_wrap.visible = not covered
	_apply_responsive_layout()


func _on_formation_closed() -> void:
	if _formation and is_instance_valid(_formation):
		var st: Variant = _formation.call("view_state")
		if typeof(st) == TYPE_DICTIONARY:
			_formation_state = st
	_mode = MENU_MEMBERS
	_hide_formation()
	_refresh_all()


func _open_detail_stats() -> void:
	## Route legacy "상세 능력치" into the party-member info screen.
	_mode = MENU_STATS
	_refresh_nav()
	_open_member_info()


func _open_member_info() -> void:
	_mode = MENU_STATS
	_set_member_info_nav_mode(true)
	_refresh_nav()
	_close_overlay()
	_hide_duty_panel()
	_hide_formation()
	if _hall_wrap:
		_hall_wrap.visible = false
	if _detail_wrap:
		_detail_wrap.visible = false
	if _party_wrap:
		_party_wrap.visible = false
	if _member_info == null:
		_member_info = preload("res://scripts/ui/guild_member_info_panel.gd").new()
		_member_info.name = "PartyMemberInfo"
		_body_host.add_child(_member_info)
		_member_info.closed.connect(_on_member_info_closed)
	_member_info.visible = true
	if _footer:
		_footer.visible = false
	_apply_responsive_layout()
	_fit_member_info()
	var focus_id := GameState.selected_guild_member_id
	if focus_id == "" and not GameState.members.is_empty():
		focus_id = str(GameState.members[0].get("id", ""))
		GameState.select_guild_member(focus_id)
	_member_info.call("setup", focus_id)
	_fit_member_info()


func _fit_member_info() -> void:
	if _member_info == null or not is_instance_valid(_member_info):
		return
	_member_info_nav_mode = true
	var area := _body_host.size
	if area.x < 8.0 or area.y < 8.0:
		area = Vector2(maxf(size.x - 16.0, 640.0), maxf(size.y - 120.0, 280.0))
	## Panel gap 0.5–1% of screen width; content uses ~85% height via body host.
	var gap := clampf(size.x * 0.007, 6.0, 14.0)
	var right_pad := clampf(size.x * 0.006, 6.0, 12.0)
	var usable := maxf(area.x - gap - right_pad, 400.0)
	var nav_w := _nav_rail_width(usable)
	var info_w := maxf(240.0, usable - nav_w)
	var nav_host := _ensure_nav_host()
	nav_host.position = Vector2(0, 0)
	nav_host.size = Vector2(nav_w, area.y)
	nav_host.custom_minimum_size = Vector2(nav_w, area.y)
	nav_host.clip_contents = true
	var nav_scroll := nav_host.get_node_or_null("NavScroll") as ScrollContainer
	if nav_scroll == null:
		nav_scroll = _body_host.get_node_or_null("NavScroll") as ScrollContainer
	if nav_scroll:
		nav_scroll.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
		nav_scroll.clip_contents = false
	_fit_nav_rail(nav_w, area.y)
	## Allow pinned demo/footer to remain visible; upper detail content scrolls instead.
	_pin_panel_beside_nav(_member_info, Vector2(nav_w + gap, 0), Vector2(info_w, maxf(200.0, area.y)))
	_member_info.clip_contents = false
	_sync_member_message(_member_info.visible)
	if _member_info.has_method("_apply_size_targets"):
		_member_info.call("_apply_size_targets")


func _duty_panel_open() -> bool:
	return _duty_panel != null and is_instance_valid(_duty_panel) and _duty_panel.visible


func _open_duty_panel() -> void:
	_mode = MENU_DUTY
	_refresh_nav()
	_close_overlay()
	_hide_formation()
	_hide_member_info()
	if _hall_wrap:
		_hall_wrap.visible = false
	if _detail_wrap:
		_detail_wrap.visible = false
	if _party_wrap:
		_party_wrap.visible = false
	if _duty_panel == null:
		_duty_panel = PartyDutyPanelScript.new()
		_duty_panel.name = "PartyDutyPanel"
		_body_host.add_child(_duty_panel)
		_duty_panel.closed.connect(_on_duty_panel_closed)
		_duty_panel.result_requested.connect(_open_party_duty_result)
	_duty_panel.visible = true
	if _footer:
		_footer.visible = false
	_apply_responsive_layout()
	_fit_duty_panel()
	_duty_panel.call("setup")
	_fit_duty_panel()


func _fit_duty_panel() -> void:
	if _duty_panel == null or not is_instance_valid(_duty_panel):
		return
	var area := _body_host.size
	if area.x < 8.0 or area.y < 8.0:
		area = Vector2(maxf(size.x - 16.0, 640.0), maxf(size.y - 120.0, 280.0))
	var gap := clampf(size.x * 0.007, 6.0, 14.0)
	var right_pad := clampf(size.x * 0.006, 6.0, 12.0)
	var usable := maxf(area.x - gap - right_pad, 400.0)
	var nav_w := _nav_rail_width(usable)
	var panel_w := maxf(200.0, usable - nav_w)
	var nav_host := _ensure_nav_host()
	nav_host.position = Vector2(0, 0)
	nav_host.size = Vector2(nav_w, area.y)
	nav_host.custom_minimum_size = Vector2(nav_w, area.y)
	nav_host.clip_contents = true
	var nav_scroll := nav_host.get_node_or_null("NavScroll") as ScrollContainer
	if nav_scroll == null:
		nav_scroll = _body_host.get_node_or_null("NavScroll") as ScrollContainer
	if nav_scroll:
		nav_scroll.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
		nav_scroll.clip_contents = false
	_fit_nav_rail(nav_w, area.y)
	_pin_panel_beside_nav(_duty_panel, Vector2(nav_w + gap, 0), Vector2(panel_w, maxf(200.0, area.y)))
	_duty_panel.clip_contents = true
	if _duty_panel.has_method("_apply_shell_size"):
		_duty_panel.call("_apply_shell_size", Vector2(panel_w, maxf(200.0, area.y)))


func _hide_duty_panel() -> void:
	if _duty_panel and is_instance_valid(_duty_panel):
		_duty_panel.visible = false
	if _footer and not (_formation and _formation.visible) and not (_member_info and _member_info.visible):
		_footer.visible = true
	if _hall_wrap and not (_formation and _formation.visible) and not (_member_info and _member_info.visible):
		_hall_wrap.visible = true
	if _detail_wrap and not (_formation and _formation.visible) and not (_member_info and _member_info.visible):
		_detail_wrap.visible = true
	if _party_wrap and not (_formation and _formation.visible) and not (_member_info and _member_info.visible):
		_party_wrap.visible = true
	_apply_responsive_layout()


func _on_duty_panel_closed() -> void:
	_mode = MENU_MEMBERS
	_hide_duty_panel()
	_refresh_all()


func _hide_member_info() -> void:
	_set_member_info_nav_mode(false)
	_sync_member_message(false)
	if _member_info and is_instance_valid(_member_info):
		_member_info.visible = false
	var covered := (_formation and _formation.visible) or _duty_panel_open()
	if _footer and not covered:
		_footer.visible = true
	if _hall_wrap and not covered:
		_hall_wrap.visible = true
	if _detail_wrap and not covered:
		_detail_wrap.visible = true
	if _party_wrap and not covered:
		_party_wrap.visible = true
	_apply_responsive_layout()


func _on_member_info_closed() -> void:
	_hide_member_info()
	_mode = MENU_MEMBERS
	_refresh_all()


func _open_facility_panel() -> void:
	_clear_overlay_body()
	_fit_overlay()
	if _hall_layer:
		_hall_layer.visible = false
	_overlay.visible = true
	var root := VBoxContainer.new()
	root.add_theme_constant_override("separation", 8)
	_overlay_panel.add_child(root)
	root.add_child(UIStyle.label(tr("GUILD_GO_TO_FACILITY"), 18, UIStyle.GOLD_BRIGHT))
	root.add_child(UIStyle.label(tr("GUILD_OPENS_THE_TOWN_FACILITY_SCREEN"), 12, UIStyle.TEXT_DIM))
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.custom_minimum_size = Vector2(0, 240)
	root.add_child(scroll)
	var box := VBoxContainer.new()
	box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(box)
	for fid in ["inn", "shop", "blacksmith", "training", "warehouse", "infirmary", "quest", "gate"]:
		var b := Button.new()
		b.text = UIStyle.facility_name(fid)
		b.custom_minimum_size = Vector2(0, 44)
		UIStyle.apply_button(b)
		var id_copy: String = str(fid)
		b.pressed.connect(func(): SceneRouter.go_facility(id_copy))
		box.add_child(b)
	var cancel := Button.new()
	cancel.text = tr("COMMON_CLOSE")
	cancel.custom_minimum_size = Vector2(0, 44)
	UIStyle.apply_button(cancel)
	cancel.pressed.connect(func():
		_close_overlay()
		_mode = MENU_MEMBERS
		_refresh_all()
	)
	root.add_child(cancel)


func _clear_overlay_body() -> void:
	for c in _overlay_panel.get_children():
		c.queue_free()


func _close_overlay() -> void:
	_overlay.visible = false
	if _hall_layer and not (_formation and _formation.visible):
		_hall_layer.visible = true
	_assign_kind = ""
	_draft_ids.clear()
	_clear_overlay_body()


func _member_portrait(member: Dictionary, face: bool) -> Texture2D:
	var custom := str(member.get("portrait", ""))
	if custom != "" and ResourceLoader.exists(custom):
		return load(custom)
	var job := str(member.get("job", "lord"))
	return _face_portrait_for(job) if face else _portrait_for(job)


func _portrait_for(job: String) -> Texture2D:
	var path := PORTRAIT_DIR + "portrait_%s.png" % job
	if ResourceLoader.exists(path):
		return load(path)
	return load(PORTRAIT_DIR + "portrait_lord.png")


func _face_portrait_for(job: String) -> Texture2D:
	## Party strip uses illustrated face busts (시안), falling back to job portraits.
	var fname := str(DETAIL_PORTRAIT.get(job, ""))
	if not fname.is_empty():
		var detail_path := DETAIL_PORTRAIT_DIR + fname
		if ResourceLoader.exists(detail_path):
			return load(detail_path)
	return _portrait_for(job)


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		if _overlay.visible:
			_close_overlay()
			get_viewport().set_input_as_handled()
		else:
			SceneRouter.go_hub()
			get_viewport().set_input_as_handled()
