extends Control
class_name GuildMemberPanel

## Guild member management UI — layout from design kit reference (1536×1024).
## Real GameState roster / combat preview / skills. No new combat formulas.
## Grade/stars/locked skill slots are UI placeholders until data fields land.

signal closed
signal detail_requested(member_id: String)

const ICON_DIR := "res://assets/ui/guild-member/icons/"
const PORTRAIT_DIR := "res://assets/sprites/characters/"
const GUILD_EMBLEM := "res://assets/sprites/icons/guild.png"

const FILTER_ALL := "all"
const FILTER_COMBAT := "combat"
const FILTER_SUPPORT := "support"
const SORT_LEVEL_DESC := "level_desc"
const SORT_LEVEL_ASC := "level_asc"
const SORT_NAME := "name"
const SORT_CP_DESC := "cp_desc"

## Kit job icons → existing job taxonomy.
const JOB_ICON := {
	"lord": ICON_DIR + "role_warrior.png",
	"tank": ICON_DIR + "role_tank.png",
	"dps": ICON_DIR + "role_archer.png",
	"healer": ICON_DIR + "role_healer.png",
	"mage": ICON_DIR + "role_mage.png",
}

## Known skill name → kit skill icon (fallback to impact).
const SKILL_ICON := {
	"지휘": ICON_DIR + "skill_impact.png",
	"방패 막기": ICON_DIR + "skill_guard.png",
	"연속 베기": ICON_DIR + "skill_slash.png",
	"치유": ICON_DIR + "healing_heart.png",
	"마력탄": ICON_DIR + "magic_crystal.png",
	"화염구": ICON_DIR + "skill_rage.png",
	"도발": ICON_DIR + "skill_guard.png",
	"견고함": ICON_DIR + "defense_shield.png",
	"급습": ICON_DIR + "skill_slash.png",
}

const COMBAT_JOBS := ["lord", "tank", "dps", "mage"]
const SUPPORT_JOBS := ["healer"]

## Soft UI-only grade placeholder when member has no rarity/grade field.
## Prefer real `grade` / `rarity` when present — do not treat this as a game rule.
const RARITY_GRADE := {"특수": "S", "숙련": "A", "일반": "B", "희귀": "A", "전설": "S"}

const NAVY := Color(0.04, 0.055, 0.10, 0.98)
const NAVY_SOFT := Color(0.08, 0.10, 0.16, 0.96)
const NAVY_WELL := Color(0.05, 0.06, 0.10, 1.0)
const GOLD := Color(0.82, 0.68, 0.32)
const GOLD_BRIGHT := Color(1.0, 0.88, 0.45)
const INK := Color(0.95, 0.93, 0.88)
const INK_DIM := Color(0.70, 0.68, 0.62)
const PURPLE_GRADE := Color(0.55, 0.32, 0.78)

const STAT_BAR_COLORS := {
	"str": Color(0.91, 0.30, 0.24),
	"vit": Color(0.95, 0.77, 0.06),
	"agi": Color(0.18, 0.80, 0.44),
	"int": Color(0.20, 0.60, 0.86),
	"wis": Color(0.61, 0.35, 0.71),
}

## Preview skill slots (layout). Empty slots show lock placeholder for future unlock data.
const SKILL_SLOT_COUNT := 5

var _filter: String = FILTER_ALL
var _sort_mode: String = SORT_LEVEL_DESC
var _focus_id: String = ""
var _scroll_y: float = 0.0
var _selected_skill: String = ""
var _dense: bool = false
var _shell_lock: Vector2 = Vector2.ZERO
var _tex_cache: Dictionary = {}

var _root: VBoxContainer
var _header: PanelContainer
var _guild_label: Label
var _count_label: Label
var _filter_buttons: Dictionary = {}
var _sort_opt: OptionButton
var _grid_scroll: ScrollContainer
var _grid: GridContainer
var _detail_host: PanelContainer
var _detail_box: VBoxContainer
var _detail_actions: HBoxContainer
var _card_nodes: Dictionary = {}  ## mid → PanelContainer


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	clip_contents = true
	_build()
	if GameState.selected_guild_member_id != "":
		_focus_id = GameState.selected_guild_member_id
	elif not GameState.members.is_empty():
		_focus_id = str(GameState.members[0].get("id", ""))
	_refresh_all()


func setup() -> void:
	_dense = _is_dense()
	if GameState.selected_guild_member_id != "":
		_focus_id = GameState.selected_guild_member_id
	_refresh_all()


func restore_view_state(state: Dictionary) -> void:
	_filter = str(state.get("filter", _filter))
	_sort_mode = str(state.get("sort_mode", _sort_mode))
	_focus_id = str(state.get("focus_id", _focus_id))
	_selected_skill = str(state.get("selected_skill", _selected_skill))
	_scroll_y = float(state.get("scroll_y", 0.0))
	_refresh_all()
	if _grid_scroll:
		_grid_scroll.scroll_vertical = int(_scroll_y)


func view_state() -> Dictionary:
	return {
		"filter": _filter,
		"sort_mode": _sort_mode,
		"focus_id": _focus_id,
		"selected_skill": _selected_skill,
		"scroll_y": float(_grid_scroll.scroll_vertical) if _grid_scroll else _scroll_y,
	}


func set_focus_id(member_id: String) -> void:
	_focus_id = member_id
	if member_id != "":
		GameState.select_guild_member(member_id)
	_refresh_detail_only()
	_update_card_selection()


func _apply_shell_size(fsize: Vector2) -> void:
	_shell_lock = fsize
	clip_contents = true
	custom_minimum_size = fsize
	size = fsize
	_dense = _is_dense()
	if _root:
		_root.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	call_deferred("_layout_grid_cols")


func _is_dense() -> bool:
	var win := get_window()
	if win == null:
		return false
	var sz: Vector2i = win.size
	if sz.y > sz.x:
		return false
	return sz.y <= 420 or float(sz.x) / float(sz.y) >= 2.0


# ---------------------------------------------------------------------------
# Build
# ---------------------------------------------------------------------------

func _build() -> void:
	var bg := ColorRect.new()
	bg.color = NAVY
	bg.set_anchors_preset(PRESET_FULL_RECT)
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(bg)

	_root = VBoxContainer.new()
	_root.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	_root.add_theme_constant_override("separation", 8)
	_root.offset_left = 8
	_root.offset_right = -8
	_root.offset_top = 6
	_root.offset_bottom = -6
	add_child(_root)

	_build_header()
	_build_body()


func _build_header() -> void:
	_header = PanelContainer.new()
	_header.custom_minimum_size = Vector2(0, 56)
	_header.add_theme_stylebox_override("panel", _style_frame(false))
	_root.add_child(_header)

	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	_header.add_child(row)

	# Left: emblem + guild name / level
	var left := HBoxContainer.new()
	left.add_theme_constant_override("separation", 8)
	left.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(left)
	var emblem := TextureRect.new()
	emblem.texture = _tex(GUILD_EMBLEM)
	emblem.custom_minimum_size = Vector2(40, 40)
	emblem.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	emblem.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	emblem.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	left.add_child(emblem)
	var gvb := VBoxContainer.new()
	gvb.add_theme_constant_override("separation", 0)
	left.add_child(gvb)
	_guild_label = UIStyle.label("", 16, GOLD_BRIGHT)
	gvb.add_child(_guild_label)

	# Center title plaque
	var title_wrap := PanelContainer.new()
	title_wrap.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	var tsb := StyleBoxFlat.new()
	tsb.bg_color = Color(0.12, 0.10, 0.06, 0.95)
	tsb.border_color = GOLD_BRIGHT
	tsb.set_border_width_all(2)
	tsb.set_corner_radius_all(4)
	tsb.content_margin_left = 22
	tsb.content_margin_right = 22
	tsb.content_margin_top = 8
	tsb.content_margin_bottom = 8
	title_wrap.add_theme_stylebox_override("panel", tsb)
	row.add_child(title_wrap)
	var title := UIStyle.label("길드원 관리", 20, GOLD_BRIGHT)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title_wrap.add_child(title)

	# Right: member count
	var right := HBoxContainer.new()
	right.add_theme_constant_override("separation", 6)
	right.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right.alignment = BoxContainer.ALIGNMENT_END
	row.add_child(right)
	var people := TextureRect.new()
	people.texture = _tex(ICON_DIR + "role_warrior.png")
	people.custom_minimum_size = Vector2(22, 22)
	people.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	people.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	people.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	right.add_child(people)
	_count_label = UIStyle.label("", 14, INK)
	right.add_child(_count_label)


func _build_body() -> void:
	var body := HBoxContainer.new()
	body.add_theme_constant_override("separation", 10)
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_root.add_child(body)

	# Left ~52%
	var left := PanelContainer.new()
	left.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	left.size_flags_stretch_ratio = 0.52
	left.size_flags_vertical = Control.SIZE_EXPAND_FILL
	left.add_theme_stylebox_override("panel", _style_frame(false))
	body.add_child(left)
	var left_vb := VBoxContainer.new()
	left_vb.add_theme_constant_override("separation", 8)
	left.add_child(left_vb)

	_build_filters(left_vb)

	_grid_scroll = ScrollContainer.new()
	_grid_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_grid_scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_grid_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	left_vb.add_child(_grid_scroll)
	_grid = GridContainer.new()
	_grid.columns = 3
	_grid.add_theme_constant_override("h_separation", 8)
	_grid.add_theme_constant_override("v_separation", 8)
	_grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_grid_scroll.add_child(_grid)

	# Right ~48%
	_detail_host = PanelContainer.new()
	_detail_host.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_detail_host.size_flags_stretch_ratio = 0.48
	_detail_host.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_detail_host.add_theme_stylebox_override("panel", _style_frame(false))
	body.add_child(_detail_host)
	var detail_vb := VBoxContainer.new()
	detail_vb.add_theme_constant_override("separation", 6)
	detail_vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	detail_vb.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_detail_host.add_child(detail_vb)
	var detail_scroll := ScrollContainer.new()
	detail_scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	detail_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	detail_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	detail_vb.add_child(detail_scroll)
	_detail_box = VBoxContainer.new()
	_detail_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_detail_box.add_theme_constant_override("separation", 6 if not _dense else 4)
	detail_scroll.add_child(_detail_box)
	# Fixed action row so 상세 정보 / 닫기 stay visible without scrolling.
	_detail_actions = HBoxContainer.new()
	_detail_actions.add_theme_constant_override("separation", 10)
	_detail_actions.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	detail_vb.add_child(_detail_actions)


func _build_filters(host: VBoxContainer) -> void:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	host.add_child(row)

	_filter_buttons.clear()
	for spec in [
		{"id": FILTER_ALL, "text": "전체", "icon": ""},
		{"id": FILTER_COMBAT, "text": "전투", "icon": ICON_DIR + "attack_swords.png"},
		{"id": FILTER_SUPPORT, "text": "지원", "icon": ICON_DIR + "healing_heart.png"},
	]:
		var b := Button.new()
		b.text = "  " + str(spec["text"]) if str(spec["icon"]) != "" else str(spec["text"])
		b.custom_minimum_size = Vector2(72, 32)
		UIStyle.apply_button(b)
		if str(spec["icon"]) != "":
			var ic := _tex(str(spec["icon"]))
			if ic:
				b.icon = ic
				b.expand_icon = true
		var fid: String = str(spec["id"])
		b.pressed.connect(func():
			_filter = fid
			_style_filters()
			_refresh_grid_only()
		)
		row.add_child(b)
		_filter_buttons[fid] = b

	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(spacer)

	_sort_opt = OptionButton.new()
	_sort_opt.add_item("Lv. 높은순", 0)
	_sort_opt.set_item_metadata(0, SORT_LEVEL_DESC)
	_sort_opt.add_item("Lv. 낮은순", 1)
	_sort_opt.set_item_metadata(1, SORT_LEVEL_ASC)
	_sort_opt.add_item("이름순", 2)
	_sort_opt.set_item_metadata(2, SORT_NAME)
	_sort_opt.add_item("전투력↓", 3)
	_sort_opt.set_item_metadata(3, SORT_CP_DESC)
	_sort_opt.custom_minimum_size = Vector2(120, 32)
	UIStyle.apply_button(_sort_opt)
	_sort_opt.item_selected.connect(func(idx: int):
		_sort_mode = str(_sort_opt.get_item_metadata(idx))
		_refresh_grid_only()
	)
	row.add_child(_sort_opt)
	_style_filters()


# ---------------------------------------------------------------------------
# Refresh
# ---------------------------------------------------------------------------

func _refresh_all() -> void:
	_guild_label.text = "%s   Lv.%d" % [GameState.guild_name, GameState.guild_level]
	_count_label.text = "길드원 %s" % GameState.member_count_text()
	_style_filters()
	_sync_sort_option()
	_refresh_grid_only()
	_refresh_detail_only()


func _sync_sort_option() -> void:
	if _sort_opt == null:
		return
	for i in _sort_opt.item_count:
		if str(_sort_opt.get_item_metadata(i)) == _sort_mode:
			_sort_opt.select(i)
			return


func _style_filters() -> void:
	for fid in _filter_buttons.keys():
		var b: Button = _filter_buttons[fid]
		if not is_instance_valid(b):
			continue
		if str(fid) == _filter:
			b.add_theme_stylebox_override("normal", _style_filter_active())
			b.add_theme_color_override("font_color", Color(0.12, 0.08, 0.02))
		else:
			UIStyle.apply_button(b)


func _refresh_grid_only() -> void:
	if _grid_scroll:
		_scroll_y = float(_grid_scroll.scroll_vertical)
	for c in _grid.get_children():
		c.queue_free()
	_card_nodes.clear()
	var list := _filtered_sorted_members()
	# If current focus is filtered out, move focus to first visible card (keep scroll).
	var focus_visible := false
	for m0 in list:
		if str(m0.get("id", "")) == _focus_id:
			focus_visible = true
			break
	if not focus_visible and list.size() > 0:
		_focus_id = str(list[0].get("id", ""))
		GameState.select_guild_member(_focus_id)
		_selected_skill = ""
		_refresh_detail_only()
	for m in list:
		var card := _make_member_card(m)
		_grid.add_child(card)
		_card_nodes[str(m.get("id", ""))] = card
	call_deferred("_restore_scroll")
	call_deferred("_layout_grid_cols")


func _restore_scroll() -> void:
	if _grid_scroll:
		_grid_scroll.scroll_vertical = int(_scroll_y)


func _layout_grid_cols() -> void:
	if _grid == null or _grid_scroll == null:
		return
	var w := _grid_scroll.size.x
	if w < 8.0:
		w = size.x * 0.52
	# 3 columns by default; drop to 2 on very narrow dense landscape.
	_grid.columns = 2 if (_dense and w < 420.0) else 3


func _filtered_sorted_members() -> Array:
	var out: Array = []
	for m in GameState.members:
		var job := str(m.get("job", ""))
		if _filter == FILTER_COMBAT and not COMBAT_JOBS.has(job):
			continue
		if _filter == FILTER_SUPPORT and not SUPPORT_JOBS.has(job):
			continue
		out.append(m)
	out.sort_custom(func(a, b):
		match _sort_mode:
			SORT_LEVEL_ASC:
				var la := int(a.get("level", 1))
				var lb := int(b.get("level", 1))
				if la != lb:
					return la < lb
			SORT_NAME:
				return str(a.get("name", "")) < str(b.get("name", ""))
			SORT_CP_DESC:
				var ca := GameState.get_member_combat_power_value(a)
				var cb := GameState.get_member_combat_power_value(b)
				if ca != cb:
					return ca > cb
			_:  # SORT_LEVEL_DESC
				var lda := int(a.get("level", 1))
				var ldb := int(b.get("level", 1))
				if lda != ldb:
					return lda > ldb
		return str(a.get("name", "")) < str(b.get("name", ""))
	)
	return out


func _make_member_card(m: Dictionary) -> PanelContainer:
	var mid := str(m.get("id", ""))
	var selected := mid == _focus_id
	var card := PanelContainer.new()
	card.custom_minimum_size = Vector2(0, 88 if not _dense else 72)
	card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	card.add_theme_stylebox_override("panel", _style_card(selected))
	card.mouse_filter = Control.MOUSE_FILTER_STOP
	card.gui_input.connect(func(ev: InputEvent):
		if ev is InputEventMouseButton and ev.pressed and ev.button_index == MOUSE_BUTTON_LEFT:
			_on_select(mid)
	)

	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	card.add_child(row)

	var face_sz := 56.0 if not _dense else 44.0
	var face_wrap := PanelContainer.new()
	face_wrap.custom_minimum_size = Vector2(face_sz, face_sz)
	face_wrap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	face_wrap.add_theme_stylebox_override("panel", _style_inset())
	face_wrap.clip_contents = true
	row.add_child(face_wrap)
	var face := TextureRect.new()
	face.texture = _portrait_for(str(m.get("job", "lord")))
	face.custom_minimum_size = Vector2(face_sz - 4.0, face_sz - 4.0)
	face.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	face.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	face.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	face.mouse_filter = Control.MOUSE_FILTER_IGNORE
	face_wrap.add_child(face)
	# Crown badge for lord (UI chrome only — matches reference crown accents).
	if str(m.get("job", "")) == "lord":
		var crown := Label.new()
		crown.text = "♛"
		crown.add_theme_font_size_override("font_size", 12)
		crown.add_theme_color_override("font_color", GOLD_BRIGHT)
		crown.position = Vector2(face_sz - 18.0, 0)
		crown.mouse_filter = Control.MOUSE_FILTER_IGNORE
		face_wrap.add_child(crown)

	var info := VBoxContainer.new()
	info.add_theme_constant_override("separation", 2)
	info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	info.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(info)

	info.add_child(UIStyle.label(str(m.get("name", "")), 14 if not _dense else 12, GOLD_BRIGHT))

	var job_row := HBoxContainer.new()
	job_row.add_theme_constant_override("separation", 4)
	job_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	info.add_child(job_row)
	var job := str(m.get("job", "dps"))
	var jicon := TextureRect.new()
	jicon.texture = _tex(str(JOB_ICON.get(job, JOB_ICON["dps"])))
	jicon.custom_minimum_size = Vector2(16, 16)
	jicon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	jicon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	jicon.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	jicon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	job_row.add_child(jicon)
	job_row.add_child(UIStyle.label(UIStyle.job_name(job), 11, INK))

	info.add_child(UIStyle.label("Lv.%d" % int(m.get("level", 1)), 12, INK))

	var grade_row := HBoxContainer.new()
	grade_row.add_theme_constant_override("separation", 4)
	grade_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	info.add_child(grade_row)
	var ginfo := _grade_info(m)
	var stars := int(ginfo.get("stars", 1))
	var star_l := UIStyle.label("★".repeat(maxi(1, stars)), 11, GOLD)
	grade_row.add_child(star_l)
	var badge := PanelContainer.new()
	var bsb := StyleBoxFlat.new()
	bsb.bg_color = PURPLE_GRADE
	bsb.border_color = GOLD
	bsb.set_border_width_all(1)
	bsb.set_corner_radius_all(3)
	bsb.content_margin_left = 5
	bsb.content_margin_right = 5
	bsb.content_margin_top = 1
	bsb.content_margin_bottom = 1
	badge.add_theme_stylebox_override("panel", bsb)
	badge.add_child(UIStyle.label(str(ginfo.get("letter", "—")), 11, Color(1, 0.95, 0.85)))
	grade_row.add_child(badge)

	if bool(m.get("injured", false)):
		info.add_child(UIStyle.label("부상", 10, UIStyle.DANGER))

	return card


func _on_select(mid: String) -> void:
	if mid == "":
		return
	# Preserve scroll; only refresh selection chrome + detail.
	if _grid_scroll:
		_scroll_y = float(_grid_scroll.scroll_vertical)
	_focus_id = mid
	GameState.select_guild_member(mid)
	_selected_skill = ""
	_update_card_selection()
	_refresh_detail_only()


func _update_card_selection() -> void:
	for mid in _card_nodes.keys():
		var card: PanelContainer = _card_nodes[mid]
		if is_instance_valid(card):
			card.add_theme_stylebox_override("panel", _style_card(str(mid) == _focus_id))


func _refresh_detail_only() -> void:
	for c in _detail_box.get_children():
		c.queue_free()
	if _detail_actions:
		for c2 in _detail_actions.get_children():
			c2.queue_free()
	var m := GameState.get_member_by_id(_focus_id)
	if m.is_empty() and not GameState.members.is_empty():
		m = GameState.members[0]
		_focus_id = str(m.get("id", ""))
	if m.is_empty():
		_detail_box.add_child(UIStyle.label("길드원을 선택하세요.", 14, INK_DIM))
		return

	var job := str(m.get("job", "dps"))
	var preview := GameState.compute_combat_preview(m)
	var stats: Dictionary = m.get("stats", {})
	var ginfo := _grade_info(m)
	var sep := 4 if _dense else 6
	_detail_box.add_theme_constant_override("separation", sep)

	# --- Portrait + meta + combat stats ---
	var top := HBoxContainer.new()
	top.add_theme_constant_override("separation", 10 if not _dense else 6)
	top.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_detail_box.add_child(top)

	var stage := PanelContainer.new()
	var stage_sz := Vector2(120, 140) if not _dense else Vector2(72, 88)
	stage.custom_minimum_size = stage_sz
	stage.add_theme_stylebox_override("panel", _style_inset())
	stage.clip_contents = true
	top.add_child(stage)
	var stage_c := CenterContainer.new()
	stage_c.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	stage.add_child(stage_c)
	var big := TextureRect.new()
	big.texture = _large_portrait_for(job)
	big.custom_minimum_size = stage_sz - Vector2(8, 8)
	big.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	big.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	big.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	stage_c.add_child(big)

	var meta := VBoxContainer.new()
	meta.add_theme_constant_override("separation", 4)
	meta.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(meta)

	var name_row := HBoxContainer.new()
	name_row.add_theme_constant_override("separation", 8)
	meta.add_child(name_row)
	var name_l := UIStyle.label(str(m.get("name", "")), 20 if not _dense else 14, GOLD_BRIGHT)
	name_l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	name_row.add_child(name_l)
	var grade_badge := PanelContainer.new()
	var gsb := StyleBoxFlat.new()
	gsb.bg_color = PURPLE_GRADE
	gsb.border_color = GOLD_BRIGHT
	gsb.set_border_width_all(2)
	gsb.set_corner_radius_all(18)
	gsb.content_margin_left = 8
	gsb.content_margin_right = 8
	gsb.content_margin_top = 4
	gsb.content_margin_bottom = 4
	grade_badge.add_theme_stylebox_override("panel", gsb)
	grade_badge.add_child(UIStyle.label(str(ginfo.get("letter", "—")), 14 if not _dense else 12, Color(1, 0.95, 0.9)))
	name_row.add_child(grade_badge)

	var job_line := HBoxContainer.new()
	job_line.add_theme_constant_override("separation", 6)
	meta.add_child(job_line)
	var ji := TextureRect.new()
	ji.texture = _tex(str(JOB_ICON.get(job, JOB_ICON["dps"])))
	ji.custom_minimum_size = Vector2(20, 20)
	ji.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	ji.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	ji.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	job_line.add_child(ji)
	job_line.add_child(UIStyle.label("%s   Lv.%d" % [UIStyle.job_name(job), int(m.get("level", 1))], 13, INK))
	var star_line := UIStyle.label("★".repeat(maxi(1, int(ginfo.get("stars", 1)))), 12, GOLD)
	meta.add_child(star_line)

	meta.add_child(_combat_stat_row(ICON_DIR + "hp_heart.png", "HP", str(int(preview.get("hp", 0)))))
	meta.add_child(_combat_stat_row(ICON_DIR + "attack_swords.png", "공격력", str(int(preview.get("atk", 0)))))
	meta.add_child(_combat_stat_row(ICON_DIR + "defense_shield.png", "방어력", str(int(preview.get("def", 0)))))
	meta.add_child(_combat_stat_row(ICON_DIR + "magic_crystal.png", "마법력", str(int(preview.get("matk", 0)))))
	meta.add_child(_combat_stat_row(ICON_DIR + "speed_wing.png", "속도", str(int(preview.get("spd", 0)))))

	# --- Attribute gauges ---
	_detail_box.add_child(UIStyle.label("능력치", 14, GOLD))
	var attr_cap := _attr_cap(stats)
	for key in ["str", "vit", "agi", "int", "wis"]:
		var label_map := {"str": "STR (힘)", "vit": "VIT (체력)", "agi": "AGI (민첩)", "int": "INT (지능)", "wis": "WIS (지혜)"}
		_detail_box.add_child(_attr_bar(
			str(label_map.get(key, key)),
			int(stats.get(key, 0)),
			attr_cap,
			STAT_BAR_COLORS.get(key, GOLD)
		))

	# --- Skill preview (structured for future detail expand) ---
	_detail_box.add_child(UIStyle.label("스킬 미리보기", 14, GOLD))
	var skills: Array = m.get("skills", [])
	if typeof(skills) != TYPE_ARRAY:
		skills = []
	var skill_row := HBoxContainer.new()
	skill_row.add_theme_constant_override("separation", 8)
	skill_row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_detail_box.add_child(skill_row)

	if _selected_skill == "" and skills.size() > 0:
		_selected_skill = str(skills[0])

	for i in SKILL_SLOT_COUNT:
		var slot := _make_skill_slot(skills, i, int(m.get("level", 1)))
		skill_row.add_child(slot)

	# --- Traits ---
	_detail_box.add_child(UIStyle.label("특성", 14, GOLD))
	var traits: Array = m.get("traits", [])
	if typeof(traits) != TYPE_ARRAY:
		traits = []
	var trait_row := HBoxContainer.new()
	trait_row.add_theme_constant_override("separation", 8)
	_detail_box.add_child(trait_row)
	if traits.is_empty():
		# Placeholder chip — wired to member.traits for easy swap when data lands.
		trait_row.add_child(_trait_chip("특성 없음", ICON_DIR + "skill_impact.png", true))
	else:
		for t in traits:
			var icon_path := ICON_DIR + "attack_swords.png"
			var tname := str(t)
			if "보호" in tname or "방패" in tname or "인내" in tname:
				icon_path = ICON_DIR + "defense_shield.png"
			elif "치유" in tname or "자비" in tname:
				icon_path = ICON_DIR + "healing_heart.png"
			trait_row.add_child(_trait_chip(tname, icon_path, false))

	# --- Fixed action buttons (always visible under scroll) ---
	var mid := str(m.get("id", ""))
	if _detail_actions:
		var detail_btn := Button.new()
		detail_btn.text = "상세 정보"
		detail_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		detail_btn.custom_minimum_size = Vector2(0, 36 if not _dense else 30)
		UIStyle.apply_button(detail_btn)
		detail_btn.add_theme_stylebox_override("normal", _style_cta())
		detail_btn.add_theme_color_override("font_color", Color(0.12, 0.08, 0.02))
		detail_btn.pressed.connect(func():
			detail_requested.emit(mid)
		)
		_detail_actions.add_child(detail_btn)
		var close_btn := Button.new()
		close_btn.text = "닫기"
		close_btn.custom_minimum_size = Vector2(96 if not _dense else 72, 36 if not _dense else 30)
		UIStyle.apply_button(close_btn)
		close_btn.pressed.connect(func(): closed.emit())
		_detail_actions.add_child(close_btn)


func _make_skill_slot(skills: Array, index: int, member_level: int) -> Control:
	var cell := VBoxContainer.new()
	cell.add_theme_constant_override("separation", 3)
	cell.custom_minimum_size = Vector2(64 if not _dense else 52, 0)
	cell.size_flags_horizontal = Control.SIZE_EXPAND_FILL

	var unlocked := index < skills.size()
	var sk_name := str(skills[index]) if unlocked else ""
	var btn := Button.new()
	btn.custom_minimum_size = Vector2(56 if not _dense else 44, 56 if not _dense else 44)
	btn.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	UIStyle.apply_button(btn)
	var well := StyleBoxFlat.new()
	well.bg_color = NAVY_WELL
	well.border_color = GOLD if unlocked and sk_name == _selected_skill else (GOLD if unlocked else Color(0.35, 0.33, 0.3))
	well.set_border_width_all(2 if unlocked and sk_name == _selected_skill else 1)
	well.set_corner_radius_all(4)
	well.content_margin_left = 4
	well.content_margin_right = 4
	well.content_margin_top = 4
	well.content_margin_bottom = 4
	btn.add_theme_stylebox_override("normal", well)

	var icon := TextureRect.new()
	icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	icon.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	icon.custom_minimum_size = Vector2(40, 40) if not _dense else Vector2(32, 32)
	icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if unlocked:
		icon.texture = _skill_tex(sk_name)
		btn.pressed.connect(func():
			_selected_skill = sk_name
			# Structured for future detail expand — for now re-highlight + toast hook.
			_refresh_detail_only()
			GameState.emit_message("스킬: %s (상세 확장 예정)" % sk_name)
		)
	else:
		# Locked placeholder — unlock level is UI chrome only (not a real rule).
		icon.modulate = Color(0.45, 0.45, 0.48, 1)
		icon.texture = _tex(ICON_DIR + "skill_impact.png")
		var lock := Label.new()
		lock.text = "🔒"
		lock.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		lock.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
		lock.mouse_filter = Control.MOUSE_FILTER_IGNORE
		btn.add_child(lock)
		btn.disabled = true
	btn.add_child(icon)
	# Center icon roughly
	icon.set_anchors_preset(PRESET_CENTER)
	cell.add_child(btn)

	if unlocked:
		var nm := UIStyle.label(sk_name, 10, INK)
		nm.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		nm.clip_text = true
		nm.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		cell.add_child(nm)
		# Skill level placeholder — use member level until per-skill levels exist.
		cell.add_child(UIStyle.label("Lv.%d" % maxi(1, member_level), 9, INK_DIM))
	else:
		var unlock_at := 5 + index  # placeholder unlock hint only
		var lock_l := UIStyle.label("Lv.%d 해금" % unlock_at, 9, INK_DIM)
		lock_l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		cell.add_child(lock_l)
	return cell


func _combat_stat_row(icon_path: String, label: String, value: String) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 6)
	var ic := TextureRect.new()
	ic.texture = _tex(icon_path)
	ic.custom_minimum_size = Vector2(18, 18)
	ic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	ic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	ic.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	row.add_child(ic)
	var l := UIStyle.label(label, 12, INK_DIM)
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(l)
	row.add_child(UIStyle.label(value, 13, INK))
	return row


func _attr_bar(label: String, value: int, cap: int, color: Color) -> Control:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	row.custom_minimum_size = Vector2(0, 22)
	var l := UIStyle.label(label, 11, INK_DIM)
	l.custom_minimum_size = Vector2(88 if not _dense else 72, 0)
	row.add_child(l)
	var track := PanelContainer.new()
	track.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	track.custom_minimum_size = Vector2(0, 14)
	var tsb := StyleBoxFlat.new()
	tsb.bg_color = Color(0.08, 0.09, 0.12, 1)
	tsb.set_corner_radius_all(3)
	tsb.content_margin_left = 0
	tsb.content_margin_right = 0
	tsb.content_margin_top = 0
	tsb.content_margin_bottom = 0
	track.add_theme_stylebox_override("panel", tsb)
	row.add_child(track)
	var fill := ColorRect.new()
	fill.color = color
	var ratio := clampf(float(value) / float(maxi(cap, 1)), 0.0, 1.0)
	fill.set_anchors_preset(PRESET_LEFT_WIDE)
	fill.anchor_right = ratio
	fill.offset_left = 1
	fill.offset_right = -1
	fill.offset_top = 2
	fill.offset_bottom = -2
	track.add_child(fill)
	row.add_child(UIStyle.label(str(value), 12, INK))
	return row


func _trait_chip(text: String, icon_path: String, dim: bool) -> PanelContainer:
	var chip := PanelContainer.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.12, 0.14, 0.2, 0.95) if not dim else Color(0.1, 0.1, 0.12, 0.8)
	sb.border_color = GOLD if not dim else Color(0.4, 0.38, 0.34)
	sb.set_border_width_all(1)
	sb.set_corner_radius_all(12)
	sb.content_margin_left = 10
	sb.content_margin_right = 12
	sb.content_margin_top = 5
	sb.content_margin_bottom = 5
	chip.add_theme_stylebox_override("panel", sb)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 6)
	chip.add_child(row)
	var ic := TextureRect.new()
	ic.texture = _tex(icon_path)
	ic.custom_minimum_size = Vector2(16, 16)
	ic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	ic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	ic.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	if dim:
		ic.modulate = Color(0.6, 0.6, 0.6)
	row.add_child(ic)
	row.add_child(UIStyle.label(text, 11, INK_DIM if dim else INK))
	return chip


# ---------------------------------------------------------------------------
# Data helpers (placeholders wired to existing fields)
# ---------------------------------------------------------------------------

func _grade_info(m: Dictionary) -> Dictionary:
	## Prefer explicit grade / rarity. Else soft UI placeholder — not a balance rule.
	var letter := str(m.get("grade", ""))
	if letter == "" and m.has("rarity"):
		letter = str(RARITY_GRADE.get(str(m.get("rarity")), "B"))
	var stars := int(m.get("stars", 0))
	if letter == "":
		# Soft placeholder from level bands for layout only.
		var lv := int(m.get("level", 1))
		if lv >= 15:
			letter = "S"
			stars = 4
		elif lv >= 8:
			letter = "A"
			stars = 3
		elif lv >= 3:
			letter = "B"
			stars = 2
		else:
			letter = "C"
			stars = 1
		# Starting party at lv1 — bump lord slightly for readable chrome.
		if str(m.get("job", "")) == "lord":
			letter = "A"
			stars = 2
	if stars <= 0:
		match letter:
			"S":
				stars = 4
			"A":
				stars = 3
			"B":
				stars = 2
			_:
				stars = 1
	return {"letter": letter, "stars": stars}


func _attr_cap(stats: Dictionary) -> int:
	var mx := 10
	for k in ["str", "vit", "agi", "int", "wis"]:
		mx = maxi(mx, int(stats.get(k, 0)))
	return maxi(mx, 15)


func _portrait_for(job: String) -> Texture2D:
	var path := PORTRAIT_DIR + "portrait_%s.png" % job
	var t := _tex(path)
	if t:
		return t
	return _tex(PORTRAIT_DIR + "portrait_lord.png")


func _large_portrait_for(job: String) -> Texture2D:
	## Prefer combat idle sheet (same as hall/facility) over soft portrait thumbs.
	var sheet := PORTRAIT_DIR + "%s/combat_00.png" % job
	var t := _tex(sheet)
	if t:
		return t
	return _portrait_for(job)


func _skill_tex(skill_name: String) -> Texture2D:
	if SKILL_ICON.has(skill_name):
		var t := _tex(str(SKILL_ICON[skill_name]))
		if t:
			return t
	return _tex(ICON_DIR + "skill_impact.png")


func _tex(path: String) -> Texture2D:
	if path == "":
		return null
	if _tex_cache.has(path):
		return _tex_cache[path]
	if not ResourceLoader.exists(path):
		_tex_cache[path] = null
		return null
	var t := load(path) as Texture2D
	_tex_cache[path] = t
	return t


# ---------------------------------------------------------------------------
# Styles (local — does not restyle global UIStyle / other menus)
# ---------------------------------------------------------------------------

func _style_frame(active: bool) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = NAVY_SOFT
	s.border_color = GOLD_BRIGHT if active else GOLD
	s.set_border_width_all(2)
	s.set_corner_radius_all(6)
	s.content_margin_left = 10
	s.content_margin_right = 10
	s.content_margin_top = 8
	s.content_margin_bottom = 8
	return s


func _style_card(selected: bool) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = Color(0.10, 0.12, 0.18, 0.96) if not selected else Color(0.18, 0.15, 0.08, 0.98)
	s.border_color = GOLD_BRIGHT if selected else GOLD
	s.set_border_width_all(3 if selected else 2)
	s.set_corner_radius_all(5)
	s.content_margin_left = 8
	s.content_margin_right = 8
	s.content_margin_top = 6
	s.content_margin_bottom = 6
	if selected:
		s.shadow_color = Color(1.0, 0.85, 0.3, 0.35)
		s.shadow_size = 6
	return s


func _style_inset() -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = NAVY_WELL
	s.border_color = Color(0.35, 0.32, 0.28)
	s.set_border_width_all(1)
	s.set_corner_radius_all(4)
	s.content_margin_left = 2
	s.content_margin_right = 2
	s.content_margin_top = 2
	s.content_margin_bottom = 2
	return s


func _style_filter_active() -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = GOLD_BRIGHT
	s.border_color = GOLD
	s.set_border_width_all(2)
	s.set_corner_radius_all(5)
	s.content_margin_left = 12
	s.content_margin_right = 12
	s.content_margin_top = 6
	s.content_margin_bottom = 6
	return s


func _style_cta() -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = Color(0.78, 0.58, 0.18, 1)
	s.border_color = GOLD_BRIGHT
	s.set_border_width_all(2)
	s.set_corner_radius_all(5)
	s.content_margin_left = 16
	s.content_margin_right = 16
	s.content_margin_top = 8
	s.content_margin_bottom = 8
	return s
