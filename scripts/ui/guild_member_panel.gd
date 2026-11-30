extends Control
class_name GuildMemberPanel

## Guild member management UI — layout from design kit reference.
## Left roster cards reuse party-formation kit frames / portrait crop / gold select.
## Right detail + chrome use the same stone/bronze/gold language. Party formation itself is untouched.

signal closed
signal detail_requested(member_id: String)

const ICON_DIR := "res://assets/ui/guild-member/icons/"
const PORTRAIT_DIR := "res://assets/sprites/characters/"
const GUILD_EMBLEM := "res://assets/sprites/icons/guild.png"

## Party-formation kit frames (shared assets — do not invent new card art).
const KIT_CARD_DEFAULT := "res://assets/ui/party/frames/card_frame_default.png"
const KIT_CARD_SELECTED := "res://assets/ui/party/frames/card_frame_selected.png"
const KIT_DETAIL_PANEL := "res://assets/ui/party/frames/detail_panel.png"
const KIT_ICON_FRAME := "res://assets/ui/party/frames/icon_frame.png"

## UV locked to card_frame_default (340×548) — same as PartyFormationPanel.
const KIT_PORTRAIT_UV := Rect2(0.132, 0.141, 0.730, 0.445)
const KIT_NAME_UV := Rect2(0.14, 0.600, 0.72, 0.078)
const KIT_STATS_UV := Rect2(0.14, 0.678, 0.72, 0.078)
const KIT_SKILL_UVS := [
	Rect2(0.162, 0.766, 0.168, 0.102),
	Rect2(0.421, 0.766, 0.165, 0.100),
	Rect2(0.676, 0.766, 0.162, 0.100),
]

## Content crops for 96×96 portraits (same measurements as party formation).
const PORTRAIT_CROP := {
	"lord": Rect2(0, 0, 65, 93),
	"tank": Rect2(0, 7, 96, 87),
	"dps": Rect2(0, 2, 96, 88),
	"healer": Rect2(0, 4, 96, 91),
	"mage": Rect2(0, 0, 96, 93),
}

const FILTER_ALL := "all"
const FILTER_COMBAT := "combat"
const FILTER_SUPPORT := "support"
const SORT_LEVEL_DESC := "level_desc"
const SORT_LEVEL_ASC := "level_asc"
const SORT_NAME := "name"
const SORT_CP_DESC := "cp_desc"

const JOB_ICON := {
	"lord": ICON_DIR + "role_warrior.png",
	"tank": ICON_DIR + "role_tank.png",
	"dps": ICON_DIR + "role_archer.png",
	"healer": ICON_DIR + "role_healer.png",
	"mage": ICON_DIR + "role_mage.png",
}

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

## Real skill strings → short desc (same source language as party formation; no invented samples).
const SKILL_INFO := {
	"지휘": {"desc": "아군 전투를 지휘해 전열을 정비합니다."},
	"방패 막기": {"desc": "방패로 전방을 막아 피해를 줄입니다."},
	"연속 베기": {"desc": "빠른 연속 베기로 단일 대상을 공격합니다."},
	"치유": {"desc": "아군의 체력을 회복합니다."},
	"마력탄": {"desc": "마력 탄환을 발사합니다."},
	"화염구": {"desc": "화염 구체를 날립니다."},
	"도발": {"desc": "적의 시선을 끌어 탱킹합니다."},
	"견고함": {"desc": "일시적으로 방어 태세를 강화합니다."},
	"급습": {"desc": "그림자를 이용해 급습합니다."},
}

const COMBAT_JOBS := ["lord", "tank", "dps", "mage"]
const SUPPORT_JOBS := ["healer"]
const RARITY_GRADE := {"특수": "S", "숙련": "A", "일반": "B", "희귀": "A", "전설": "S"}

## Stone / bronze / gold — matches party formation local palette.
const STONE_BG := Color(0.10, 0.085, 0.065, 0.98)
const STONE_DEEP := Color(0.07, 0.055, 0.04, 0.99)
const STONE_WELL := Color(0.045, 0.038, 0.028, 1.0)
const BRONZE := Color(0.62, 0.46, 0.24)
const BRONZE_DIM := Color(0.42, 0.32, 0.18)
const METAL_GOLD := Color(0.86, 0.70, 0.32)
const METAL_GOLD_BRIGHT := Color(1.0, 0.88, 0.48)
const INK := Color(0.95, 0.92, 0.86)
const INK_DIM := Color(0.68, 0.64, 0.56)
const PURPLE_GRADE := Color(0.55, 0.32, 0.78)

## Calmer gauge fills — readable on dark metal tracks without neon clash.
const STAT_BAR_COLORS := {
	"str": Color(0.72, 0.34, 0.28),
	"vit": Color(0.78, 0.62, 0.22),
	"agi": Color(0.28, 0.62, 0.42),
	"int": Color(0.28, 0.48, 0.68),
	"wis": Color(0.52, 0.38, 0.62),
}

const SKILL_SLOT_COUNT := 5

var _filter: String = FILTER_ALL
var _sort_mode: String = SORT_LEVEL_DESC
var _focus_id: String = ""
var _scroll_y: float = 0.0
var _selected_skill: String = ""
var _dense: bool = false
var _shell_lock: Vector2 = Vector2.ZERO
var _detail_scroll: ScrollContainer
var _skill_section: Control
var _fitting_grid: bool = false
var _tex_cache: Dictionary = {}

var _root: VBoxContainer
var _header: PanelContainer
var _guild_label: Label
var _count_label: Label
var _filter_buttons: Dictionary = {}
var _sort_opt: OptionButton
var _grid_scroll: ScrollContainer
var _grid: GridContainer
var _detail_host: Control
var _detail_box: VBoxContainer
var _detail_actions: HBoxContainer
var _card_nodes: Dictionary = {}  ## mid → Control (kit namecard Button)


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
	_refresh_grid_only()
	_refresh_detail_only()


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
# Build (panel ratios kept; roster is 5-col kit cards)
# ---------------------------------------------------------------------------

func _build() -> void:
	var bg := ColorRect.new()
	bg.color = STONE_DEEP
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
	_header.add_theme_stylebox_override("panel", _style_stone(false))
	_root.add_child(_header)

	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	_header.add_child(row)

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
	_guild_label = UIStyle.label("", 16, METAL_GOLD_BRIGHT)
	gvb.add_child(_guild_label)

	var title_wrap := PanelContainer.new()
	title_wrap.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	var tsb := StyleBoxFlat.new()
	tsb.bg_color = Color(0.16, 0.12, 0.07, 0.97)
	tsb.border_color = METAL_GOLD_BRIGHT
	tsb.set_border_width_all(2)
	tsb.set_corner_radius_all(6)
	tsb.content_margin_left = 22
	tsb.content_margin_right = 22
	tsb.content_margin_top = 8
	tsb.content_margin_bottom = 8
	title_wrap.add_theme_stylebox_override("panel", tsb)
	row.add_child(title_wrap)
	var title := UIStyle.label("◆  길드원 관리  ◆", 18, METAL_GOLD_BRIGHT)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title_wrap.add_child(title)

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
	left.add_theme_stylebox_override("panel", _style_stone(false))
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
	_grid.columns = 5
	_grid.add_theme_constant_override("h_separation", 6)
	_grid.add_theme_constant_override("v_separation", 6)
	_grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_grid_scroll.add_child(_grid)

	# Right ~48% — kit detail_panel chrome
	_detail_host = Control.new()
	_detail_host.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_detail_host.size_flags_stretch_ratio = 0.48
	_detail_host.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_detail_host.clip_contents = true
	body.add_child(_detail_host)

	var detail_bg := TextureRect.new()
	detail_bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	detail_bg.texture = _tex(KIT_DETAIL_PANEL)
	detail_bg.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	detail_bg.stretch_mode = TextureRect.STRETCH_SCALE
	detail_bg.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	detail_bg.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	_detail_host.add_child(detail_bg)

	var detail_vb := VBoxContainer.new()
	detail_vb.add_theme_constant_override("separation", 6)
	detail_vb.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	# Insets clear ornate detail_panel chrome (same idea as party formation).
	detail_vb.offset_left = 22 if not _dense else 12
	detail_vb.offset_top = 36 if not _dense else 18
	detail_vb.offset_right = -22 if not _dense else -12
	detail_vb.offset_bottom = -18 if not _dense else -12
	_detail_host.add_child(detail_vb)

	_detail_scroll = ScrollContainer.new()
	_detail_scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_detail_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_detail_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	detail_vb.add_child(_detail_scroll)
	_detail_box = VBoxContainer.new()
	_detail_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_detail_box.add_theme_constant_override("separation", 6 if not _dense else 4)
	_detail_scroll.add_child(_detail_box)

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
		b.custom_minimum_size = Vector2(72, 34)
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
	_sort_opt.custom_minimum_size = Vector2(128, 34)
	_apply_metal_button(_sort_opt)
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
			_apply_metal_button(b, true)
			b.add_theme_color_override("font_color", Color(0.12, 0.08, 0.02))
		else:
			_apply_metal_button(b, false)


func _refresh_grid_only() -> void:
	if _grid_scroll:
		_scroll_y = float(_grid_scroll.scroll_vertical)
	for c in _grid.get_children():
		c.queue_free()
	_card_nodes.clear()
	var list := _filtered_sorted_members()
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
		var card := _make_kit_namecard(m)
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
	## Spec: exactly 5 members per row at all landscape sizes.
	_grid.columns = 5
	_grid.add_theme_constant_override("h_separation", 5 if _dense else 6)
	_grid.add_theme_constant_override("v_separation", 5 if _dense else 6)
	## One-shot refit after first layout when scroll width becomes known.
	if _fitting_grid:
		_fitting_grid = false
		return
	var want := _kit_card_base_size()
	var sample: Control = null
	for c in _grid.get_children():
		sample = c as Control
		break
	if sample != null and absf(sample.custom_minimum_size.x - want.x) > 2.0:
		_fitting_grid = true
		_refresh_grid_only()


func _kit_card_base_size() -> Vector2:
	## Fit five equal kit cards across the left roster width.
	var w := 0.0
	if _grid_scroll:
		w = _grid_scroll.size.x
	if w < 8.0:
		w = size.x * 0.52
	var sep := 5.0 if _dense else 6.0
	var cols := 5.0
	var card_w := floorf((w - sep * (cols - 1.0) - 4.0) / cols)
	card_w = clampf(card_w, 70.0, 148.0)
	var card_h := floorf(card_w * 1.38)
	return Vector2(card_w, card_h)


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
			_:
				var lda := int(a.get("level", 1))
				var ldb := int(b.get("level", 1))
				if lda != ldb:
					return lda > ldb
		return str(a.get("name", "")) < str(b.get("name", ""))
	)
	return out


# ---------------------------------------------------------------------------
# Left cards — party kit namecard reuse
# ---------------------------------------------------------------------------

func _make_kit_namecard(m: Dictionary) -> Control:
	## Compact vertical kit card — UV locked to card_frame_default (party formation).
	var mid := str(m.get("id", ""))
	var focused := mid == _focus_id
	var base := _kit_card_base_size()
	var card_w := base.x
	var card_h := base.y
	var ginfo := _grade_info(m)
	var preview := GameState.compute_combat_preview(m)

	var card := Button.new()
	card.name = "KitNamecard_%s" % mid
	card.set_meta("kit_namecard", true)
	card.flat = true
	card.clip_contents = true
	card.custom_minimum_size = Vector2(card_w, card_h)
	card.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	card.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	UIStyle.apply_button(card)
	var flat_sb := StyleBoxEmpty.new()
	card.add_theme_stylebox_override("normal", flat_sb)
	card.add_theme_stylebox_override("hover", flat_sb)
	card.add_theme_stylebox_override("pressed", flat_sb)
	card.add_theme_stylebox_override("focus", flat_sb)
	card.add_theme_stylebox_override("disabled", flat_sb)

	var root := Control.new()
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.set_anchors_preset(PRESET_FULL_RECT)
	card.add_child(root)

	var hole_fill := ColorRect.new()
	hole_fill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hole_fill.color = Color(0.03, 0.025, 0.02, 1)
	_ornate_apply_uv(hole_fill, KIT_PORTRAIT_UV)
	root.add_child(hole_fill)

	var portrait_host := CenterContainer.new()
	portrait_host.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_ornate_apply_uv(portrait_host, KIT_PORTRAIT_UV)
	root.add_child(portrait_host)
	var portrait := TextureRect.new()
	portrait.mouse_filter = Control.MOUSE_FILTER_IGNORE
	portrait.texture = _card_portrait_for(str(m.get("job", "lord")))
	var face_side := clampf(card_w * 0.52, 40.0, 96.0)
	portrait.custom_minimum_size = Vector2(face_side, face_side)
	portrait.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	portrait.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	portrait.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	portrait_host.add_child(portrait)

	# Always default frame for UV fidelity (selected PNG has different aspect).
	var frame := TextureRect.new()
	frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	frame.texture = _tex(KIT_CARD_DEFAULT)
	frame.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	frame.stretch_mode = TextureRect.STRETCH_SCALE
	frame.set_anchors_preset(PRESET_FULL_RECT)
	frame.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	root.add_child(frame)

	if focused:
		var rim := PanelContainer.new()
		rim.name = "SelectRim"
		rim.mouse_filter = Control.MOUSE_FILTER_IGNORE
		rim.set_anchors_preset(PRESET_FULL_RECT)
		var rsb := StyleBoxFlat.new()
		rsb.bg_color = Color(0, 0, 0, 0)
		rsb.border_color = METAL_GOLD_BRIGHT
		rsb.set_border_width_all(2)
		rsb.set_corner_radius_all(6)
		rsb.shadow_color = Color(0.85, 0.62, 0.18, 0.40)
		rsb.shadow_size = 8
		rim.add_theme_stylebox_override("panel", rsb)
		root.add_child(rim)

	var name_host := Control.new()
	name_host.mouse_filter = Control.MOUSE_FILTER_IGNORE
	name_host.clip_contents = true
	_ornate_apply_uv(name_host, KIT_NAME_UV)
	root.add_child(name_host)
	var name_col := VBoxContainer.new()
	name_col.mouse_filter = Control.MOUSE_FILTER_IGNORE
	name_col.set_anchors_preset(PRESET_FULL_RECT)
	name_col.alignment = BoxContainer.ALIGNMENT_CENTER
	name_col.add_theme_constant_override("separation", 0)
	name_host.add_child(name_col)
	var name_fs := 12 if card_w >= 110.0 else (11 if card_w >= 90.0 else 9)
	var job_fs := 10 if card_w >= 110.0 else (9 if card_w >= 90.0 else 8)
	var name_l := UIStyle.label(str(m.get("name", "")), name_fs, METAL_GOLD_BRIGHT)
	name_l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	name_l.clip_text = true
	name_l.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	name_col.add_child(name_l)
	var job_l := UIStyle.label("%s · Lv.%d" % [
		UIStyle.job_name(str(m.get("job", ""))), int(m.get("level", 1))
	], job_fs, INK)
	job_l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	name_col.add_child(job_l)

	var stats_host := Control.new()
	stats_host.mouse_filter = Control.MOUSE_FILTER_IGNORE
	stats_host.clip_contents = true
	_ornate_apply_uv(stats_host, KIT_STATS_UV)
	root.add_child(stats_host)
	var stats_row := HBoxContainer.new()
	stats_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	stats_row.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	stats_row.alignment = BoxContainer.ALIGNMENT_CENTER
	stats_row.add_theme_constant_override("separation", 6 if not _dense else 4)
	stats_host.add_child(stats_row)

	var grade_cell := VBoxContainer.new()
	grade_cell.mouse_filter = Control.MOUSE_FILTER_IGNORE
	grade_cell.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	grade_cell.alignment = BoxContainer.ALIGNMENT_CENTER
	grade_cell.add_theme_constant_override("separation", 0)
	var stars := UIStyle.label("★".repeat(maxi(1, int(ginfo.get("stars", 1)))), 10, METAL_GOLD)
	stars.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	grade_cell.add_child(stars)
	var letter := UIStyle.label(str(ginfo.get("letter", "—")), 11, METAL_GOLD_BRIGHT)
	letter.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	grade_cell.add_child(letter)
	stats_row.add_child(grade_cell)

	var cp_cell := VBoxContainer.new()
	cp_cell.mouse_filter = Control.MOUSE_FILTER_IGNORE
	cp_cell.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	cp_cell.alignment = BoxContainer.ALIGNMENT_CENTER
	cp_cell.add_theme_constant_override("separation", 0)
	var cp_lab := UIStyle.label("CP", 8, INK_DIM)
	cp_lab.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	cp_cell.add_child(cp_lab)
	var cp_val := UIStyle.label(GameState.format_combat_power(int(preview.get("cp", 0))), 12 if not _dense else 11, METAL_GOLD_BRIGHT)
	cp_val.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	cp_cell.add_child(cp_val)
	stats_row.add_child(cp_cell)

	# Bottom skill wells (same UV holes as party kit).
	var skills: Array = m.get("skills", [])
	if typeof(skills) != TYPE_ARRAY:
		skills = []
	for i in 3:
		var well := Control.new()
		well.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_ornate_apply_uv(well, KIT_SKILL_UVS[i])
		root.add_child(well)
		var cell2 := CenterContainer.new()
		cell2.mouse_filter = Control.MOUSE_FILTER_IGNORE
		cell2.set_anchors_preset(PRESET_FULL_RECT)
		well.add_child(cell2)
		var sk := str(skills[i]) if i < skills.size() else ""
		if sk != "":
			var ir := TextureRect.new()
			ir.texture = _skill_tex(sk)
			ir.custom_minimum_size = Vector2(22 if _dense else 26, 22 if _dense else 26)
			ir.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			ir.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
			ir.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
			ir.mouse_filter = Control.MOUSE_FILTER_IGNORE
			ir.tooltip_text = sk
			cell2.add_child(ir)
		else:
			var empty := ColorRect.new()
			empty.mouse_filter = Control.MOUSE_FILTER_IGNORE
			empty.color = Color(0.08, 0.06, 0.04, 0.55)
			empty.custom_minimum_size = Vector2(18, 18)
			cell2.add_child(empty)

	if bool(m.get("injured", false)):
		var inj := UIStyle.label("부상", 9, UIStyle.DANGER)
		inj.set_anchors_preset(PRESET_TOP_WIDE)
		inj.offset_top = 4
		inj.offset_bottom = 18
		inj.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		inj.mouse_filter = Control.MOUSE_FILTER_IGNORE
		root.add_child(inj)

	card.pressed.connect(func(): _on_select(mid))
	return card


func _ornate_apply_uv(node: Control, uv: Rect2) -> void:
	node.anchor_left = uv.position.x
	node.anchor_top = uv.position.y
	node.anchor_right = uv.position.x + uv.size.x
	node.anchor_bottom = uv.position.y + uv.size.y
	node.offset_left = 0
	node.offset_top = 0
	node.offset_right = 0
	node.offset_bottom = 0


func _on_select(mid: String) -> void:
	if mid == "":
		return
	if _grid_scroll:
		_scroll_y = float(_grid_scroll.scroll_vertical)
	_focus_id = mid
	GameState.select_guild_member(mid)
	_selected_skill = ""
	_refresh_grid_only()
	_refresh_detail_only()


func _update_card_selection() -> void:
	## Kit cards bake select rim at build time — refresh grid chrome.
	_refresh_grid_only()


# ---------------------------------------------------------------------------
# Right detail
# ---------------------------------------------------------------------------

func _refresh_detail_only() -> void:
	_skill_section = null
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
	_detail_box.add_theme_constant_override("separation", 6 if not _dense else 4)

	# --- Zone 1: independent portrait frame + identity hierarchy ---
	var top := HBoxContainer.new()
	top.add_theme_constant_override("separation", 10 if not _dense else 6)
	top.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	_detail_box.add_child(top)

	var stage := PanelContainer.new()
	var stage_sz := Vector2(112, 132) if not _dense else Vector2(76, 92)
	stage.custom_minimum_size = stage_sz
	stage.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var stage_sb := _style_card_outer(true)
	stage_sb.content_margin_left = 4
	stage_sb.content_margin_right = 4
	stage_sb.content_margin_top = 4
	stage_sb.content_margin_bottom = 4
	stage.add_theme_stylebox_override("panel", stage_sb)
	stage.clip_contents = true
	top.add_child(stage)
	var stage_inner := PanelContainer.new()
	var inner_sb := _style_card_inner(true)
	inner_sb.content_margin_left = 3
	inner_sb.content_margin_right = 3
	inner_sb.content_margin_top = 3
	inner_sb.content_margin_bottom = 3
	stage_inner.add_theme_stylebox_override("panel", inner_sb)
	stage_inner.clip_contents = true
	stage.add_child(stage_inner)
	var stage_c := CenterContainer.new()
	stage_inner.add_child(stage_c)
	var big := TextureRect.new()
	big.texture = _card_portrait_for(job)
	big.custom_minimum_size = stage_sz - Vector2(18, 18)
	big.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	big.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	big.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	stage_c.add_child(big)

	var meta := VBoxContainer.new()
	meta.add_theme_constant_override("separation", 4 if not _dense else 3)
	meta.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	meta.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	top.add_child(meta)

	var name_row := HBoxContainer.new()
	name_row.add_theme_constant_override("separation", 8)
	meta.add_child(name_row)
	var name_l := UIStyle.label(str(m.get("name", "")), 20 if not _dense else 14, METAL_GOLD_BRIGHT)
	name_l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	name_l.clip_text = true
	name_l.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	name_row.add_child(name_l)
	var grade_badge := PanelContainer.new()
	var gsb := StyleBoxFlat.new()
	gsb.bg_color = Color(0.18, 0.12, 0.28, 0.95)
	gsb.border_color = METAL_GOLD
	gsb.set_border_width_all(2)
	gsb.set_corner_radius_all(4)
	gsb.content_margin_left = 8
	gsb.content_margin_right = 8
	gsb.content_margin_top = 3
	gsb.content_margin_bottom = 3
	gsb.shadow_color = Color(0.55, 0.35, 0.75, 0.28)
	gsb.shadow_size = 3
	grade_badge.add_theme_stylebox_override("panel", gsb)
	grade_badge.add_child(UIStyle.label(str(ginfo.get("letter", "—")), 13 if not _dense else 11, Color(1, 0.95, 0.9)))
	name_row.add_child(grade_badge)

	var job_line := HBoxContainer.new()
	job_line.add_theme_constant_override("separation", 6)
	meta.add_child(job_line)
	var ji := TextureRect.new()
	ji.texture = _tex(str(JOB_ICON.get(job, JOB_ICON["dps"])))
	ji.custom_minimum_size = Vector2(20 if not _dense else 16, 20 if not _dense else 16)
	ji.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	ji.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	ji.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	job_line.add_child(ji)
	job_line.add_child(UIStyle.label("%s  ·  Lv.%d" % [
		UIStyle.job_name(job), int(m.get("level", 1))
	], 13 if not _dense else 11, INK))
	meta.add_child(UIStyle.label("★".repeat(maxi(1, int(ginfo.get("stars", 1)))), 12 if not _dense else 10, METAL_GOLD))
	meta.add_child(UIStyle.label("전투력 CP  %s" % GameState.format_combat_power(int(preview.get("cp", 0))), 13 if not _dense else 11, METAL_GOLD_BRIGHT))

	# --- Zone 2: combat stats inset ---
	var combat_wrap := VBoxContainer.new()
	combat_wrap.add_theme_constant_override("separation", 3)
	combat_wrap.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_detail_box.add_child(combat_wrap)
	combat_wrap.add_child(UIStyle.label("전투 능력치", 12 if not _dense else 11, METAL_GOLD))
	var combat_panel := PanelContainer.new()
	var combat_inset := _style_inset()
	combat_inset.content_margin_left = 8
	combat_inset.content_margin_right = 8
	combat_inset.content_margin_top = 6
	combat_inset.content_margin_bottom = 6
	combat_panel.add_theme_stylebox_override("panel", combat_inset)
	combat_wrap.add_child(combat_panel)
	var combat_grid := GridContainer.new()
	combat_grid.columns = 2 if not _dense else 1
	combat_grid.add_theme_constant_override("h_separation", 12)
	combat_grid.add_theme_constant_override("v_separation", 4)
	combat_panel.add_child(combat_grid)
	combat_grid.add_child(_combat_stat_row(ICON_DIR + "hp_heart.png", "HP", str(int(preview.get("hp", 0)))))
	combat_grid.add_child(_combat_stat_row(ICON_DIR + "attack_swords.png", "공격력", str(int(preview.get("atk", 0)))))
	combat_grid.add_child(_combat_stat_row(ICON_DIR + "defense_shield.png", "방어력", str(int(preview.get("def", 0)))))
	combat_grid.add_child(_combat_stat_row(ICON_DIR + "magic_crystal.png", "마법력", str(int(preview.get("matk", 0)))))
	combat_grid.add_child(_combat_stat_row(ICON_DIR + "speed_wing.png", "속도", str(int(preview.get("spd", 0)))))

	# --- Zone 3: base attributes ---
	var attr_wrap := VBoxContainer.new()
	attr_wrap.add_theme_constant_override("separation", 3)
	attr_wrap.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_detail_box.add_child(attr_wrap)
	attr_wrap.add_child(UIStyle.label("기본 능력치", 12 if not _dense else 11, METAL_GOLD))
	var attr_panel := PanelContainer.new()
	var attr_inset := _style_inset()
	attr_inset.content_margin_left = 8
	attr_inset.content_margin_right = 8
	attr_inset.content_margin_top = 6
	attr_inset.content_margin_bottom = 6
	attr_panel.add_theme_stylebox_override("panel", attr_inset)
	attr_wrap.add_child(attr_panel)
	var attr_vb := VBoxContainer.new()
	attr_vb.add_theme_constant_override("separation", 4 if not _dense else 3)
	attr_panel.add_child(attr_vb)
	var attr_cap := _attr_cap(stats)
	var attr_meta := {
		"str": {"label": "STR", "ko": "힘", "icon": ICON_DIR + "strength_fist.png"},
		"vit": {"label": "VIT", "ko": "체력", "icon": ICON_DIR + "hp_heart.png"},
		"agi": {"label": "AGI", "ko": "민첩", "icon": ICON_DIR + "agility_boot.png"},
		"int": {"label": "INT", "ko": "지능", "icon": ICON_DIR + "intelligence_book.png"},
		"wis": {"label": "WIS", "ko": "지혜", "icon": ICON_DIR + "wisdom_eye.png"},
	}
	for key in ["str", "vit", "agi", "int", "wis"]:
		var am: Dictionary = attr_meta[key]
		attr_vb.add_child(_attr_bar(
			str(am["icon"]),
			str(am["label"]),
			str(am["ko"]),
			int(stats.get(key, 0)),
			attr_cap,
			STAT_BAR_COLORS.get(key, METAL_GOLD)
		))

	# --- Zone 4: skill preview (priority space) ---
	var skills: Array = m.get("skills", [])
	if typeof(skills) != TYPE_ARRAY:
		skills = []
	if _selected_skill == "" or (skills.size() > 0 and not skills.has(_selected_skill)):
		_selected_skill = str(skills[0]) if skills.size() > 0 else ""
	_detail_box.add_child(_build_skill_preview_section(skills, int(m.get("level", 1))))

	# --- Traits (compact) ---
	var trait_wrap := VBoxContainer.new()
	trait_wrap.add_theme_constant_override("separation", 3)
	_detail_box.add_child(trait_wrap)
	trait_wrap.add_child(UIStyle.label("특성", 11, METAL_GOLD))
	var traits: Array = m.get("traits", [])
	if typeof(traits) != TYPE_ARRAY:
		traits = []
	var trait_row := HBoxContainer.new()
	trait_row.add_theme_constant_override("separation", 6)
	trait_wrap.add_child(trait_row)
	if traits.is_empty():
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

	var mid := str(m.get("id", ""))
	if _detail_actions:
		var detail_btn := Button.new()
		detail_btn.text = "상세 정보"
		detail_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		detail_btn.custom_minimum_size = Vector2(0, 38 if not _dense else 32)
		_apply_metal_button(detail_btn, true)
		detail_btn.pressed.connect(func(): detail_requested.emit(mid))
		_detail_actions.add_child(detail_btn)
		var close_btn := Button.new()
		close_btn.text = "닫기"
		close_btn.custom_minimum_size = Vector2(100 if not _dense else 76, 38 if not _dense else 32)
		_apply_metal_button(close_btn, false)
		close_btn.pressed.connect(func(): closed.emit())
		_detail_actions.add_child(close_btn)


func _build_skill_preview_section(skills: Array, member_level: int) -> Control:
	## Dedicated fantasy-framed skill section.
	## Use shrink + solid min height (not expand-fill) so ScrollContainer does not leave a black void.
	var wrap := VBoxContainer.new()
	wrap.name = "SkillPreviewSection"
	wrap.add_theme_constant_override("separation", 4)
	wrap.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	wrap.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	wrap.custom_minimum_size = Vector2(0, 168 if not _dense else 120)
	_skill_section = wrap
	wrap.add_child(UIStyle.label("스킬 미리보기", 13 if not _dense else 11, METAL_GOLD_BRIGHT))

	var panel := PanelContainer.new()
	panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	panel.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	var psb := _style_inset()
	psb.content_margin_left = 8
	psb.content_margin_right = 8
	psb.content_margin_top = 8
	psb.content_margin_bottom = 8
	psb.border_color = BRONZE
	panel.add_theme_stylebox_override("panel", psb)
	wrap.add_child(panel)

	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 8 if not _dense else 5)
	vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	panel.add_child(vb)

	if skills.is_empty():
		vb.add_child(UIStyle.label("(등록된 스킬 없음)", 12, INK_DIM))
		return wrap

	var skill_row := HBoxContainer.new()
	skill_row.add_theme_constant_override("separation", 8 if not _dense else 5)
	skill_row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	skill_row.alignment = BoxContainer.ALIGNMENT_CENTER
	vb.add_child(skill_row)
	var slot_n := maxi(skills.size(), 1)
	for i in range(slot_n):
		skill_row.add_child(_make_skill_slot(skills, i, member_level))

	var desc_box := PanelContainer.new()
	desc_box.name = "SkillDescBox"
	desc_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	desc_box.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	desc_box.custom_minimum_size = Vector2(0, 64 if not _dense else 44)
	var dsb := StyleBoxFlat.new()
	dsb.bg_color = Color(0.05, 0.04, 0.03, 0.96)
	dsb.border_color = METAL_GOLD
	dsb.set_border_width_all(1)
	dsb.set_corner_radius_all(4)
	dsb.content_margin_left = 10
	dsb.content_margin_right = 10
	dsb.content_margin_top = 8
	dsb.content_margin_bottom = 8
	dsb.shadow_color = Color(0, 0, 0, 0.35)
	dsb.shadow_size = 3
	desc_box.add_theme_stylebox_override("panel", dsb)
	vb.add_child(desc_box)

	var desc_vb := VBoxContainer.new()
	desc_vb.add_theme_constant_override("separation", 4)
	desc_vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	desc_box.add_child(desc_vb)

	var sk := _selected_skill
	var title := UIStyle.label(sk if sk != "" else "스킬을 선택하세요.", 14 if not _dense else 12, METAL_GOLD_BRIGHT)
	title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	desc_vb.add_child(title)

	var desc_text := "등록된 짧은 설명이 없습니다."
	if sk != "" and SKILL_INFO.has(sk):
		desc_text = str((SKILL_INFO[sk] as Dictionary).get("desc", desc_text))
	elif sk == "":
		desc_text = "목록에서 스킬 아이콘을 선택하면 설명이 표시됩니다."
	var body := UIStyle.label(desc_text, 12 if not _dense else 10, INK)
	body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	desc_vb.add_child(body)
	return wrap


func focus_skill_preview() -> void:
	## Capture helper — select first real skill and scroll detail to the skill section.
	var m := GameState.get_member_by_id(_focus_id)
	var skills: Array = m.get("skills", []) if not m.is_empty() else []
	if typeof(skills) == TYPE_ARRAY and skills.size() > 0:
		_selected_skill = str(skills[0])
	_refresh_detail_only()
	await get_tree().process_frame
	await get_tree().process_frame
	if _detail_scroll and _skill_section and is_instance_valid(_skill_section):
		_detail_scroll.ensure_control_visible(_skill_section)


func _make_skill_slot(skills: Array, index: int, member_level: int) -> Control:
	var cell := VBoxContainer.new()
	cell.add_theme_constant_override("separation", 3)
	cell.custom_minimum_size = Vector2(72 if not _dense else 56, 0)
	cell.size_flags_horizontal = Control.SIZE_SHRINK_CENTER

	var unlocked := index < skills.size()
	var sk_name := str(skills[index]) if unlocked else ""
	var selected := unlocked and sk_name == _selected_skill
	var icon_side := 56.0 if not _dense else 42.0

	var slot := Control.new()
	slot.custom_minimum_size = Vector2(icon_side, icon_side)
	slot.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	cell.add_child(slot)

	var well := PanelContainer.new()
	well.set_anchors_preset(PRESET_FULL_RECT)
	well.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var well_sb := StyleBoxFlat.new()
	well_sb.bg_color = STONE_WELL
	well_sb.border_color = METAL_GOLD_BRIGHT if selected else (BRONZE if unlocked else BRONZE_DIM)
	well_sb.set_border_width_all(2 if selected else 1)
	well_sb.set_corner_radius_all(4)
	well_sb.content_margin_left = 5
	well_sb.content_margin_right = 5
	well_sb.content_margin_top = 5
	well_sb.content_margin_bottom = 5
	if selected:
		well_sb.shadow_color = Color(0.85, 0.62, 0.18, 0.4)
		well_sb.shadow_size = 6
	well.add_theme_stylebox_override("panel", well_sb)
	slot.add_child(well)

	var icon := TextureRect.new()
	icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	icon.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	icon.custom_minimum_size = Vector2(icon_side - 14.0, icon_side - 14.0)
	icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if unlocked:
		icon.texture = _skill_tex(sk_name)
	else:
		icon.modulate = Color(0.4, 0.38, 0.36, 1)
		icon.texture = _tex(ICON_DIR + "skill_impact.png")
	well.add_child(icon)

	var iframe := TextureRect.new()
	iframe.mouse_filter = Control.MOUSE_FILTER_IGNORE
	iframe.texture = _tex(KIT_ICON_FRAME)
	iframe.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	iframe.stretch_mode = TextureRect.STRETCH_SCALE
	iframe.set_anchors_preset(PRESET_FULL_RECT)
	iframe.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	slot.add_child(iframe)

	var hit := Button.new()
	hit.flat = true
	hit.set_anchors_preset(PRESET_FULL_RECT)
	var empty_sb := StyleBoxEmpty.new()
	hit.add_theme_stylebox_override("normal", empty_sb)
	hit.add_theme_stylebox_override("hover", empty_sb)
	hit.add_theme_stylebox_override("pressed", empty_sb)
	hit.add_theme_stylebox_override("focus", empty_sb)
	hit.add_theme_stylebox_override("disabled", empty_sb)
	slot.add_child(hit)

	if unlocked:
		hit.pressed.connect(func():
			_selected_skill = sk_name
			_refresh_detail_only()
			GameState.emit_message("스킬: %s" % sk_name)
		)
		var nm := UIStyle.label(sk_name, 11 if not _dense else 9, INK if selected else INK_DIM)
		nm.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		nm.clip_text = true
		nm.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		nm.custom_minimum_size = Vector2(72 if not _dense else 56, 0)
		cell.add_child(nm)
		cell.add_child(UIStyle.label("Lv.%d" % maxi(1, member_level), 9, INK_DIM))
	else:
		hit.disabled = true
		var dim := ColorRect.new()
		dim.color = Color(0.02, 0.02, 0.03, 0.55)
		dim.set_anchors_preset(PRESET_FULL_RECT)
		dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
		slot.add_child(dim)
		var unlock_at := 5 + index
		var lock_l := UIStyle.label("Lv.%d" % unlock_at, 9, INK_DIM)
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
	var v := UIStyle.label(value, 13, METAL_GOLD_BRIGHT)
	v.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	row.add_child(v)
	return row


func _attr_bar(icon_path: String, en: String, ko: String, value: int, cap: int, color: Color) -> Control:
	## Label | dark-metal track+fill | number — number never overlays the gauge.
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	row.custom_minimum_size = Vector2(0, 22 if not _dense else 18)
	var ic := TextureRect.new()
	ic.texture = _tex(icon_path)
	ic.custom_minimum_size = Vector2(16, 16)
	ic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	ic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	ic.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	row.add_child(ic)
	var name_col := VBoxContainer.new()
	name_col.add_theme_constant_override("separation", 0)
	name_col.custom_minimum_size = Vector2(48 if not _dense else 40, 0)
	name_col.add_child(UIStyle.label(en, 11 if not _dense else 10, METAL_GOLD_BRIGHT))
	name_col.add_child(UIStyle.label(ko, 8, INK_DIM))
	row.add_child(name_col)

	var track := PanelContainer.new()
	track.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	track.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	track.custom_minimum_size = Vector2(0, 14)
	var tsb := StyleBoxFlat.new()
	tsb.bg_color = Color(0.03, 0.025, 0.02, 1)
	tsb.border_color = Color(0.22, 0.18, 0.12, 1)
	tsb.set_border_width_all(1)
	tsb.set_corner_radius_all(2)
	tsb.content_margin_left = 2
	tsb.content_margin_right = 2
	tsb.content_margin_top = 2
	tsb.content_margin_bottom = 2
	track.add_theme_stylebox_override("panel", tsb)
	row.add_child(track)
	var fill := ColorRect.new()
	fill.color = color
	var ratio := clampf(float(value) / float(maxi(cap, 1)), 0.0, 1.0)
	fill.set_anchors_preset(PRESET_LEFT_WIDE)
	fill.anchor_right = ratio
	fill.offset_left = 0
	fill.offset_right = 0
	fill.offset_top = 0
	fill.offset_bottom = 0
	track.add_child(fill)

	var num := UIStyle.label(str(value), 12 if not _dense else 11, INK)
	num.custom_minimum_size = Vector2(32, 0)
	num.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	num.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(num)
	return row


func _trait_chip(text: String, icon_path: String, dim: bool) -> PanelContainer:
	var chip := PanelContainer.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.12, 0.09, 0.06, 0.95) if not dim else Color(0.08, 0.07, 0.05, 0.85)
	sb.border_color = METAL_GOLD if not dim else BRONZE_DIM
	sb.set_border_width_all(1)
	sb.set_corner_radius_all(5)
	sb.content_margin_left = 8
	sb.content_margin_right = 10
	sb.content_margin_top = 5
	sb.content_margin_bottom = 5
	chip.add_theme_stylebox_override("panel", sb)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 6)
	chip.add_child(row)
	# Mini framed icon
	var icon_wrap := Control.new()
	icon_wrap.custom_minimum_size = Vector2(22, 22)
	row.add_child(icon_wrap)
	var ic := TextureRect.new()
	ic.texture = _tex(icon_path)
	ic.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	ic.offset_left = 2
	ic.offset_top = 2
	ic.offset_right = -2
	ic.offset_bottom = -2
	ic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	ic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	ic.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	if dim:
		ic.modulate = Color(0.6, 0.6, 0.6)
	icon_wrap.add_child(ic)
	var fr := TextureRect.new()
	fr.texture = _tex(KIT_ICON_FRAME)
	fr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	fr.stretch_mode = TextureRect.STRETCH_SCALE
	fr.set_anchors_preset(PRESET_FULL_RECT)
	fr.mouse_filter = Control.MOUSE_FILTER_IGNORE
	fr.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	icon_wrap.add_child(fr)
	row.add_child(UIStyle.label(text, 11, INK_DIM if dim else INK))
	return chip


# ---------------------------------------------------------------------------
# Data helpers
# ---------------------------------------------------------------------------

func _grade_info(m: Dictionary) -> Dictionary:
	var letter := str(m.get("grade", ""))
	if letter == "" and m.has("rarity"):
		letter = str(RARITY_GRADE.get(str(m.get("rarity")), "B"))
	var stars := int(m.get("stars", 0))
	if letter == "":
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


func _card_portrait_for(job: String) -> Texture2D:
	## Same crop atlas as PartyFormationPanel._card_portrait_for.
	var path := PORTRAIT_DIR + "portrait_%s.png" % job
	var base := _tex(path)
	if base == null:
		base = _tex(PORTRAIT_DIR + "portrait_lord.png")
	if base == null:
		return null
	var cache_key := "atlas:%s" % job
	if _tex_cache.has(cache_key) and _tex_cache[cache_key] != null:
		return _tex_cache[cache_key]
	var crop: Rect2 = PORTRAIT_CROP.get(job, Rect2(0, 0, base.get_width(), base.get_height()))
	crop.size.x = mini(crop.size.x, float(base.get_width()) - crop.position.x)
	crop.size.y = mini(crop.size.y, float(base.get_height()) - crop.position.y)
	var atlas := AtlasTexture.new()
	atlas.atlas = base
	atlas.region = crop
	_tex_cache[cache_key] = atlas
	return atlas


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
# Styles (formation-matching; local only)
# ---------------------------------------------------------------------------

func _style_stone(active: bool = false) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = Color(0.16, 0.12, 0.07, 0.97) if active else STONE_BG
	s.border_color = METAL_GOLD_BRIGHT if active else BRONZE
	s.border_width_left = 2
	s.border_width_right = 2
	s.border_width_top = 2
	s.border_width_bottom = 4
	s.set_corner_radius_all(8)
	s.content_margin_left = 8
	s.content_margin_right = 8
	s.content_margin_top = 6
	s.content_margin_bottom = 6
	s.shadow_color = Color(0, 0, 0, 0.55)
	s.shadow_size = 8
	s.shadow_offset = Vector2(0, 2)
	return s


func _style_card_outer(selected: bool) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = Color(0.13, 0.10, 0.06, 1) if selected else Color(0.08, 0.065, 0.045, 1)
	s.border_color = METAL_GOLD_BRIGHT if selected else BRONZE_DIM
	s.set_border_width_all(2)
	s.set_corner_radius_all(7)
	s.content_margin_left = 2
	s.content_margin_right = 2
	s.content_margin_top = 2
	s.content_margin_bottom = 2
	s.shadow_color = Color(0.85, 0.62, 0.18, 0.35) if selected else Color(0, 0, 0, 0.45)
	s.shadow_size = 8 if selected else 4
	s.shadow_offset = Vector2(0, 2)
	return s


func _style_card_inner(selected: bool) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = Color(0.09, 0.07, 0.05, 0.98)
	s.border_color = METAL_GOLD if selected else BRONZE
	s.set_border_width_all(1)
	s.set_corner_radius_all(5)
	s.content_margin_left = 4
	s.content_margin_right = 4
	s.content_margin_top = 3
	s.content_margin_bottom = 3
	return s


func _style_inset() -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = STONE_WELL
	s.border_color = Color(0.28, 0.22, 0.14, 1)
	s.set_border_width_all(1)
	s.set_corner_radius_all(4)
	s.content_margin_left = 8
	s.content_margin_right = 8
	s.content_margin_top = 6
	s.content_margin_bottom = 6
	return s


func _style_metal_cta() -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = Color(0.42, 0.30, 0.10, 1)
	s.border_color = METAL_GOLD_BRIGHT
	s.set_border_width_all(2)
	s.set_corner_radius_all(6)
	s.content_margin_left = 16
	s.content_margin_right = 16
	s.content_margin_top = 8
	s.content_margin_bottom = 8
	s.shadow_color = Color(0.9, 0.7, 0.2, 0.35)
	s.shadow_size = 8
	return s


func _style_metal_normal() -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = Color(0.22, 0.16, 0.09, 1)
	s.border_color = BRONZE
	s.set_border_width_all(2)
	s.set_corner_radius_all(5)
	s.content_margin_left = 12
	s.content_margin_right = 12
	s.content_margin_top = 6
	s.content_margin_bottom = 6
	return s


func _apply_metal_button(btn: BaseButton, primary: bool = false) -> void:
	UIStyle.apply_button(btn)
	if primary:
		var normal := _style_metal_cta()
		btn.add_theme_stylebox_override("normal", normal)
		var hover := _style_metal_cta()
		hover.bg_color = Color(0.52, 0.38, 0.12, 1)
		btn.add_theme_stylebox_override("hover", hover)
		var pressed := _style_metal_cta()
		pressed.bg_color = Color(0.34, 0.24, 0.08, 1)
		btn.add_theme_stylebox_override("pressed", pressed)
		btn.add_theme_color_override("font_color", Color(1, 0.96, 0.82))
	else:
		var normal2 := _style_metal_normal()
		btn.add_theme_stylebox_override("normal", normal2)
		var hover2 := _style_metal_normal()
		hover2.bg_color = Color(0.30, 0.22, 0.12, 1)
		hover2.border_color = METAL_GOLD
		btn.add_theme_stylebox_override("hover", hover2)
		var pressed2 := _style_metal_normal()
		pressed2.bg_color = Color(0.16, 0.12, 0.07, 1)
		btn.add_theme_stylebox_override("pressed", pressed2)
		var disabled := _style_metal_normal()
		disabled.bg_color = Color(0.12, 0.10, 0.08, 0.7)
		disabled.border_color = BRONZE_DIM
		btn.add_theme_stylebox_override("disabled", disabled)
		btn.add_theme_color_override("font_color", INK)
