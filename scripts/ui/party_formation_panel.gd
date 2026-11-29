extends Control
class_name PartyFormationPanel

## Dark-fantasy guild party formation UI (concept layout, real GameState data).
## Skill demo is visual preview only — no HP/MP/CD combat side effects.

const JOB_FILTERS := ["all", "lord", "tank", "dps", "healer", "mage"]
## Fixed roster order. Absent jobs stay visible at 0 so the list does not jump.
const JOB_ROSTER := ["lord", "tank", "dps", "healer", "mage"]
const SORT_LEVEL_DESC := "level_desc"
const SORT_LEVEL_ASC := "level_asc"
const SORT_NAME := "name"
const SORT_CP_DESC := "cp_desc"

## Stone / bronze / gold palette — local to formation (does not restyle shop/hall globals).
const STONE_BG := Color(0.10, 0.085, 0.065, 0.98)
const STONE_DEEP := Color(0.07, 0.055, 0.04, 0.99)
const STONE_WELL := Color(0.045, 0.038, 0.028, 1.0)
const BRONZE := Color(0.62, 0.46, 0.24)
const BRONZE_DIM := Color(0.42, 0.32, 0.18)
const METAL_GOLD := Color(0.86, 0.70, 0.32)
const METAL_GOLD_BRIGHT := Color(1.0, 0.88, 0.48)
const INK := Color(0.95, 0.92, 0.86)
const INK_DIM := Color(0.68, 0.64, 0.56)

## Real skill strings → preview metadata. demo/fx map to existing SpriteFactory anims/VFX only.
## Never label a skill as "basic attack"; each skill keeps its own short desc + demo binding.
const SKILL_INFO := {
	"지휘": {"desc": "아군 전투를 지휘해 전열을 정비합니다.", "demo": "attack", "fx": "slash"},
	"방패 막기": {"desc": "방패로 전방을 막아 피해를 줄입니다.", "demo": "attack", "fx": "hit"},
	"연속 베기": {"desc": "빠른 연속 베기로 단일 대상을 공격합니다.", "demo": "attack", "fx": "slash"},
	"치유": {"desc": "아군의 체력을 회복합니다.", "demo": "attack", "fx": "heal"},
	"마력탄": {"desc": "마력 탄환을 발사합니다.", "demo": "attack", "fx": "magic"},
	"화염구": {"desc": "화염 구체를 날립니다.", "demo": "attack", "fx": "magic"},
	"도발": {"desc": "적의 시선을 끌어 탱킹합니다.", "demo": "attack", "fx": "hit"},
	"견고함": {"desc": "일시적으로 방어 태세를 강화합니다.", "demo": "idle", "fx": ""},
	"급습": {"desc": "그림자를 이용해 급습합니다.", "demo": "attack", "fx": "slash"},
}

## Map skills → existing project icon paths (facility + item art). Never invent missing paths.
const SKILL_ICON_CANDIDATES := {
	"지휘": ["res://assets/sprites/icons/guild.png", "res://assets/sprites/icons/rep.png"],
	"방패 막기": ["res://assets/items/crest_shield.png", "res://assets/sprites/icons/storage.png"],
	"연속 베기": ["res://assets/items/blade_zwei.png", "res://assets/sprites/icons/train.png"],
	"치유": ["res://assets/items/health_potion.png", "res://assets/sprites/icons/med.png"],
	"마력탄": ["res://assets/items/crystal_shadow.png", "res://assets/sprites/icons/quest.png"],
	"화염구": ["res://assets/items/fire_crystal.png", "res://assets/items/amulet_flame.png"],
	"도발": ["res://assets/sprites/icons/rep.png", "res://assets/sprites/icons/gate.png"],
	"견고함": ["res://assets/items/armor_knight.png", "res://assets/sprites/icons/smith.png"],
	"급습": ["res://assets/items/cloak_shadow.png", "res://assets/sprites/icons/gate.png"],
}

const STAT_ICON_HP := ["res://assets/sprites/icons/med.png", "res://assets/items/health_potion.png"]
const STAT_ICON_ATK := ["res://assets/sprites/icons/train.png", "res://assets/items/blade_zwei.png"]
const STAT_ICON_DEF := ["res://assets/items/crest_shield.png", "res://assets/sprites/icons/storage.png"]

## Art-kit namecards for all roster members (same size/structure — no Aren-only hero card).
## Frames extracted from 01_UI_Frames_Atlas.png. UV from card_frame_default.png.
const KIT_CARD_DEFAULT := "res://assets/ui/party/frames/card_frame_default.png"
const KIT_CARD_SELECTED := "res://assets/ui/party/frames/card_frame_selected.png"
const KIT_DETAIL_PANEL := "res://assets/ui/party/frames/detail_panel.png"
const KIT_PARTY_SLOT := "res://assets/ui/party/frames/party_slot_bar.png"
## Extracted from party-summary-icons-sheet.png (per-icon crops; never shrink whole sheet).
const SUMMARY_ICON_PARTY := "res://assets/ui/party/summary_icons/icon_party.png"
const SUMMARY_ICON_AVG := "res://assets/ui/party/summary_icons/icon_avg_level.png"
const SUMMARY_ICON_JOBS := "res://assets/ui/party/summary_icons/icon_jobs.png"
const SUMMARY_ICON_COMBAT := "res://assets/ui/party/summary_icons/icon_combat.png"
const SUMMARY_ICON_SYNERGY := "res://assets/ui/party/summary_icons/icon_synergy.png"
## Rect2 = (x0, y0, w, h) in 0–1 frame space — always paired with `card_frame_default`
## (340×548). Selected state uses a badge, not the differently-proportioned selected PNG.
const KIT_PORTRAIT_UV := Rect2(0.132, 0.141, 0.730, 0.445)
const KIT_NAME_UV := Rect2(0.14, 0.600, 0.72, 0.078)
const KIT_STATS_UV := Rect2(0.14, 0.678, 0.72, 0.078)
const KIT_SKILL_UVS := [
	Rect2(0.162, 0.766, 0.168, 0.102),
	Rect2(0.421, 0.766, 0.165, 0.100),
	Rect2(0.676, 0.766, 0.162, 0.100),
]

signal closed
signal saved(kind: String)

var party_kind: String = "hunt"
var _draft_ids: Array = []
var _filter_job: String = "all"
var _sort_mode: String = SORT_CP_DESC
var _focus_id: String = ""
var _selected_skill: String = ""
var _scroll_y: float = 0.0

var _dense: bool = false
var _grid_scroll: ScrollContainer
var _grid: GridContainer
var _detail_box: VBoxContainer
var _party_row: HBoxContainer
var _count_label: Label
var _count_sub_label: Label
var _comp_label: Label
var _avg_label: Label
var _comp_jobs_host: HBoxContainer
var _bonus_host: Control
var _tile_party_value: Label
var _tile_avg_value: Label
var _tile_jobs_value: Label
var _tile_synergy: Control
var _tile_cp_value: Label
var _tile_cp_sum: Label
var _tile_cp_bonus: Label
## job id → {icon: TextureRect, name: Label, count: Label}
var _job_rows: Dictionary = {}
var _skill_desc: Label
var _demo_host: Control
var _demo_sprite: AnimatedSprite2D
var _demo_fx: AnimatedSprite2D
var _demo_note: Label
var _filter_buttons: Dictionary = {}
var _kind_buttons: Dictionary = {}
var _grid_fit_w: float = 0.0
var _ratio_list: float = 0.62
var _ratio_detail: float = 0.30
var _target_detail_w: float = 0.0


func set_layout_ratios(list_r: float, detail_r: float, detail_w: float = 0.0) -> void:
	_ratio_list = list_r
	_ratio_detail = detail_r
	_target_detail_w = detail_w

var _tex_cache: Dictionary = {}


func setup(kind: String = "hunt") -> void:
	party_kind = kind if GameState.GUILD_PARTY_KINDS.has(kind) else "hunt"
	_draft_ids = GameState.get_guild_party(party_kind).duplicate()
	_focus_id = str(GameState.selected_guild_member_id)
	if _focus_id == "" and not GameState.members.is_empty():
		_focus_id = str(GameState.members[0].get("id", ""))
	_selected_skill = ""
	_rebuild()


func restore_view_state(state: Dictionary) -> void:
	_filter_job = str(state.get("filter_job", _filter_job))
	_sort_mode = str(state.get("sort_mode", _sort_mode))
	_focus_id = str(state.get("focus_id", _focus_id))
	_selected_skill = str(state.get("selected_skill", _selected_skill))
	_scroll_y = float(state.get("scroll_y", 0.0))
	party_kind = str(state.get("party_kind", party_kind))
	var draft = state.get("draft_ids", _draft_ids)
	if typeof(draft) == TYPE_ARRAY:
		_draft_ids = draft.duplicate()
	_rebuild()
	if _grid_scroll:
		_grid_scroll.scroll_vertical = int(_scroll_y)


func view_state() -> Dictionary:
	return {
		"filter_job": _filter_job,
		"sort_mode": _sort_mode,
		"focus_id": _focus_id,
		"selected_skill": _selected_skill,
		"scroll_y": float(_grid_scroll.scroll_vertical) if _grid_scroll else _scroll_y,
		"party_kind": party_kind,
		"draft_ids": _draft_ids.duplicate(),
	}


func _ready() -> void:
	set_anchors_preset(PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	resized.connect(_on_resized)
	_on_resized()


func _on_resized() -> void:
	var win := get_window()
	var wsz: Vector2i = win.size if win else Vector2i(1280, 720)
	_dense = wsz.y <= 420 or (wsz.x > 0 and float(wsz.x) / float(wsz.y) >= 2.0)
	if get_child_count() > 0:
		if _grid_scroll:
			_scroll_y = float(_grid_scroll.scroll_vertical)
		_rebuild()
		if _grid_scroll:
			_grid_scroll.scroll_vertical = int(_scroll_y)


# ---------------------------------------------------------------------------
# Dark-fantasy chrome helpers (formation-local)
# ---------------------------------------------------------------------------

func _style_stone(active: bool = false, compact: bool = false) -> StyleBoxFlat:
	## Outer panel: warm stone fill + bronze rim (not flat navy/yellow admin chrome).
	var s := StyleBoxFlat.new()
	s.bg_color = Color(0.16, 0.12, 0.07, 0.97) if active else Color(0.11, 0.09, 0.06, 0.97)
	s.border_color = METAL_GOLD_BRIGHT if active else BRONZE
	s.border_width_left = 2
	s.border_width_right = 2
	s.border_width_top = 2
	s.border_width_bottom = 4
	s.set_corner_radius_all(8)
	var pad := 5 if compact else 8
	s.content_margin_left = pad
	s.content_margin_right = pad
	s.content_margin_top = 4 if compact else 6
	s.content_margin_bottom = 4 if compact else 6
	s.shadow_color = Color(0, 0, 0, 0.55)
	s.shadow_size = 6 if compact else 8
	s.shadow_offset = Vector2(0, 2)
	return s


func _style_inset() -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = STONE_WELL
	s.border_color = Color(0.28, 0.22, 0.14, 1)
	s.set_border_width_all(1)
	s.set_corner_radius_all(4)
	s.content_margin_left = 4
	s.content_margin_right = 4
	s.content_margin_top = 4
	s.content_margin_bottom = 4
	return s


func _style_card_outer(selected: bool) -> StyleBoxFlat:
	## Dual-rim card shell: dark fill + bronze/gold hierarchy for select state.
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


func _style_card(selected: bool) -> StyleBoxFlat:
	## Back-compat alias used by older call sites.
	return _style_card_inner(selected)


func _style_metal_cta() -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = Color(0.42, 0.30, 0.10, 1)
	s.border_color = METAL_GOLD_BRIGHT
	s.set_border_width_all(2)
	s.set_corner_radius_all(6)
	s.content_margin_left = 18
	s.content_margin_right = 18
	s.content_margin_top = 10
	s.content_margin_bottom = 10
	s.shadow_color = Color(0.9, 0.7, 0.2, 0.35)
	s.shadow_size = 8
	return s


func _make_stone_panel(active: bool = false, compact: bool = false) -> PanelContainer:
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", _style_stone(active, compact))
	return p


func _apply_metal_button(btn: Button, primary: bool = false) -> void:
	UIStyle.apply_button(btn)
	if primary:
		btn.add_theme_stylebox_override("normal", _style_metal_cta())
		btn.add_theme_color_override("font_color", Color(1, 0.96, 0.82))
		var hover := _style_metal_cta()
		hover.bg_color = Color(0.52, 0.38, 0.12, 1)
		btn.add_theme_stylebox_override("hover", hover)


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


func _first_tex(candidates: Array) -> Texture2D:
	for c in candidates:
		var t := _tex(str(c))
		if t != null:
			return t
	return null


func _skill_tex(skill_name: String) -> Texture2D:
	if SKILL_ICON_CANDIDATES.has(skill_name):
		return _first_tex(SKILL_ICON_CANDIDATES[skill_name])
	# Fallback to facility icon set — never a broken path.
	return _first_tex(["res://assets/sprites/icons/quest.png", "res://assets/sprites/icons/train.png"])


# ---------------------------------------------------------------------------
# Layout
# ---------------------------------------------------------------------------

func _notification(what: int) -> void:
	if what == NOTIFICATION_RESIZED and visible and _grid != null and is_instance_valid(_grid):
		call_deferred("_layout_member_grid")


var _shell_lock: Vector2 = Vector2.ZERO
var _members_lock_w: float = 0.0


func _apply_shell_size(fsize: Vector2) -> void:
	## Called by guild hall after fitting — keep inner VBox within the shell.
	## Godot 4.3 has no custom_maximum_size; lock via min+size+clip.
	_shell_lock = fsize
	clip_contents = true
	custom_minimum_size = fsize
	size = fsize
	size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	_pin_root_to_shell()
	call_deferred("_layout_mid_split")


func _pin_root_to_shell() -> void:
	if get_child_count() < 1:
		return
	var root := get_child(0) as Control
	if root == null:
		return
	# Anchors only resolve correctly after the node is inside the tree.
	root.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	root.offset_left = 0
	root.offset_top = 0
	root.offset_right = 0
	root.offset_bottom = 0
	root.clip_contents = true
	if _shell_lock != Vector2.ZERO:
		custom_minimum_size = _shell_lock
		set_deferred("size", _shell_lock)


func _rebuild() -> void:
	for c in get_children():
		c.free()
	_filter_buttons.clear()
	_kind_buttons.clear()
	_demo_sprite = null
	_grid_fit_w = 0.0
	_ensure_row_tries = 0
	_grid_scroll = null
	_grid = null

	clip_contents = true
	if _shell_lock != Vector2.ZERO:
		custom_minimum_size = _shell_lock
		set_deferred("size", _shell_lock)
	var root := VBoxContainer.new()
	root.name = "FormationRoot"
	root.clip_contents = true
	root.add_theme_constant_override("separation", 12 if _dense else 14)
	add_child(root)
	# Must pin after add_child so FULL_RECT binds to this panel's size.
	_pin_root_to_shell()

	root.add_child(_build_header())
	var mid := HBoxContainer.new()
	mid.name = "FormationMid"
	mid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	mid.size_flags_vertical = Control.SIZE_EXPAND_FILL
	mid.size_flags_stretch_ratio = 1.0
	mid.clip_contents = true
	mid.add_theme_constant_override("separation", 6)
	root.add_child(mid)
	mid.add_child(_build_member_column())
	mid.add_child(_build_detail_column())
	# Bottom party strip removed — slots live in the top composition panel.
	# Mid expands into the freed vertical space for the namecard list.
	call_deferred("_layout_mid_split")
	call_deferred("_pin_root_to_shell")


func _style_summary_chrome() -> StyleBoxFlat:
	## Dark-fantasy gold chrome for the party info panel (not a one-liner strip).
	var s := StyleBoxFlat.new()
	s.bg_color = Color(0.08, 0.06, 0.04, 0.96)
	s.border_color = METAL_GOLD
	s.set_border_width_all(2)
	s.border_width_left = 2
	s.border_width_right = 2
	s.border_width_top = 2
	s.border_width_bottom = 2
	s.set_corner_radius_all(4)
	s.content_margin_left = 8
	s.content_margin_right = 8
	s.content_margin_top = 4
	s.content_margin_bottom = 4
	s.shadow_color = Color(0, 0, 0, 0.45)
	s.shadow_size = 4
	return s


func _build_header() -> Control:
	## Tabs → gold composition panel (title + icon tiles + member cards) → filters.
	## Vertical target @1280: gold panel H 145–155; cards 100–110; centers Δ≤4px.
	var host := Control.new()
	host.name = "FormationHeader"
	host.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	## Tabs (~24) + gold panel (~150) + filter row. ≥12px gap via root sep.
	host.custom_minimum_size = Vector2(0, 188 if _dense else 198)
	host.clip_contents = false
	var panel := _make_stone_panel(false, true)
	host.add_child(panel)
	panel.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 3)
	panel.add_child(vb)

	# Row 1 — party kind tabs + close
	var tabs := HBoxContainer.new()
	tabs.add_theme_constant_override("separation", 4)
	vb.add_child(tabs)
	for kind in GameState.GUILD_PARTY_KINDS:
		var b := Button.new()
		b.text = GameState.guild_party_label(str(kind))
		b.custom_minimum_size = Vector2(0, 20)
		_apply_metal_button(b)
		var k := str(kind)
		b.pressed.connect(func(): _switch_kind(k))
		tabs.add_child(b)
		_kind_buttons[k] = b
	_style_kind_buttons()
	var tab_sp := Control.new()
	tab_sp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tabs.add_child(tab_sp)
	var close_b := Button.new()
	close_b.text = "닫기"
	close_b.custom_minimum_size = Vector2(52, 20)
	_apply_metal_button(close_b)
	close_b.pressed.connect(func(): closed.emit())
	tabs.add_child(close_b)

	# Gold frame: title → left tiles (~30%) | cards (~70%) | clear/save — panel H ~145–155@1280
	var summary_panel := PanelContainer.new()
	summary_panel.name = "PartySummaryPanel"
	summary_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	summary_panel.clip_contents = false
	summary_panel.custom_minimum_size = Vector2(0, 138 if _dense else 168)
	summary_panel.add_theme_stylebox_override("panel", _style_summary_chrome())
	vb.add_child(summary_panel)
	var outer := VBoxContainer.new()
	outer.name = "CompOuter"
	outer.add_theme_constant_override("separation", 1)
	summary_panel.add_child(outer)

	var title := UIStyle.label("◆  현재 파티 구성  ◆", 8 if not _dense else 7, METAL_GOLD_BRIGHT)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	outer.add_child(title)

	var comp_row := HBoxContainer.new()
	comp_row.name = "PartyCompRow"
	comp_row.alignment = BoxContainer.ALIGNMENT_CENTER
	comp_row.add_theme_constant_override("separation", 8)
	## Content band ≈ card H (100–110) so tile block + cards share a vertical center.
	comp_row.custom_minimum_size = Vector2(0, 124 if not _dense else 104)
	comp_row.size_flags_vertical = Control.SIZE_EXPAND_FILL
	outer.add_child(comp_row)

	# Left ~30% — headcount + avg level + party CP / composition bonus + per-job roster.
	var left_wrap := CenterContainer.new()
	left_wrap.name = "CompSummaryLeft"
	left_wrap.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	left_wrap.size_flags_stretch_ratio = 0.3
	left_wrap.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	comp_row.add_child(left_wrap)
	left_wrap.add_child(_build_summary_block())

	comp_row.add_child(_make_comp_separator())

	# Right ~70% — 5 equal cards one row (100–110H) + clear/save; vertically centered with tiles
	var right := HBoxContainer.new()
	right.name = "CompCardsRight"
	right.alignment = BoxContainer.ALIGNMENT_CENTER
	right.add_theme_constant_override("separation", 6)
	right.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right.size_flags_stretch_ratio = 0.7
	right.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	comp_row.add_child(right)

	_party_row = HBoxContainer.new()
	_party_row.name = "PartySlots"
	_party_row.add_theme_constant_override("separation", 6 if not _dense else 4)
	_party_row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_party_row.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	## Five equal cards fill the row. A horizontal scroller pinned them to 108px
	## on short windows, but content-scale EXPAND makes that row wider than 1280
	## and left a hole before the action buttons.
	right.add_child(_party_row)

	var actions := VBoxContainer.new()
	actions.name = "CompActions"
	actions.add_theme_constant_override("separation", 4)
	actions.size_flags_horizontal = Control.SIZE_SHRINK_END
	actions.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	right.add_child(actions)
	var clear_b := Button.new()
	clear_b.text = "전체 비우기"
	clear_b.custom_minimum_size = Vector2(88 if not _dense else 76, 28 if not _dense else 24)
	_apply_metal_button(clear_b)
	clear_b.pressed.connect(_confirm_clear_party)
	actions.add_child(clear_b)
	var save_b := Button.new()
	save_b.text = "편성 완료"
	save_b.custom_minimum_size = Vector2(88 if not _dense else 76, 28 if not _dense else 24)
	_apply_metal_button(save_b, true)
	save_b.pressed.connect(_on_confirm)
	actions.add_child(save_b)

	# Row 2 — sort + job filter (separate from composition panel)
	var tools := HBoxContainer.new()
	tools.name = "FilterTools"
	tools.add_theme_constant_override("separation", 3)
	vb.add_child(tools)
	var sort := OptionButton.new()
	sort.custom_minimum_size = Vector2(0, 20)
	sort.add_item("전투력↓", 0)
	sort.add_item("레벨↓", 1)
	sort.add_item("레벨↑", 2)
	sort.add_item("이름", 3)
	match _sort_mode:
		SORT_LEVEL_DESC:
			sort.select(1)
		SORT_LEVEL_ASC:
			sort.select(2)
		SORT_NAME:
			sort.select(3)
		_:
			sort.select(0)
	sort.item_selected.connect(func(i):
		match i:
			1:
				_sort_mode = SORT_LEVEL_DESC
			2:
				_sort_mode = SORT_LEVEL_ASC
			3:
				_sort_mode = SORT_NAME
			_:
				_sort_mode = SORT_CP_DESC
		_refresh_lists_only()
	)
	tools.add_child(sort)
	for job in JOB_FILTERS:
		var fb := Button.new()
		fb.text = "전체" if job == "all" else UIStyle.job_name(job)
		fb.custom_minimum_size = Vector2(0, 20)
		_apply_metal_button(fb)
		var jid := str(job)
		fb.pressed.connect(func():
			_filter_job = jid
			_refresh_lists_only()
		)
		tools.add_child(fb)
		_filter_buttons[jid] = fb
	_style_filter_buttons()
	_update_summary_labels()
	_populate_party_strip()
	return host


const GRID_SIDE_PAD := 8
const GRID_TOP_PAD := 14  ## Keeps kit frame top ornament clear of clip edge.
const GRID_BOTTOM_PAD := 6
const GRID_H_SEP := 10
const GRID_V_SEP := 10


func _screen_width() -> float:
	## Window/viewport width for PC vs short-landscape classing.
	var win := get_window()
	if win != null and win.size.x >= 64:
		return float(win.size.x)
	var vp := get_viewport()
	if vp != null:
		var vw := vp.get_visible_rect().size.x
		if vw >= 64.0:
			return vw
	if size.x >= 64.0:
		return size.x
	return 1280.0


func _list_usable_width() -> float:
	## Actual center list pane (scroll viewport), not full window width.
	if _grid_scroll != null and is_instance_valid(_grid_scroll) and _grid_scroll.size.x >= 32.0:
		return _grid_scroll.size.x
	if _members_lock_w > 64.0:
		return _members_lock_w
	if _shell_lock.x > 64.0:
		var dw := _target_detail_w if _target_detail_w > 64.0 else _shell_lock.x * (_ratio_detail / maxf(_ratio_list + _ratio_detail, 0.01))
		return maxf(160.0, _shell_lock.x - dw - 6.0)
	return maxf(160.0, _screen_width() * 0.55)


func _member_grid_columns() -> int:
	## Columns from list capacity + screen class:
	## 844×390 → 2; 1280/1366 → 4 (never stretch 2-col across a wide list).
	var sw := _screen_width()
	if sw > 0.0 and sw < 1100.0:
		return 2
	var list_w := _list_usable_width()
	var need4 := 4.0 * 168.0 + 3.0 * float(GRID_H_SEP) + float(GRID_SIDE_PAD * 2)
	if list_w >= need4 - 8.0:
		return 4
	# PC window before list settles — still 4; mid_split reserves width.
	if sw >= 1100.0:
		return 4
	return 2


func _build_member_column() -> Control:
	## Widest column — list expands; detail stays a fixed slim column beside it.
	## Plain Control host breaks card-grid min-width inflation into the mid HBox.
	var host := Control.new()
	host.name = "MemberColumn"
	host.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	host.size_flags_stretch_ratio = 1.0
	host.size_flags_vertical = Control.SIZE_EXPAND_FILL
	host.clip_contents = true
	host.custom_minimum_size = Vector2(160, 0)
	var panel := _make_stone_panel()
	panel.name = "MemberPanel"
	panel.clip_contents = true
	host.add_child(panel)
	panel.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 3)
	panel.add_child(vb)
	vb.add_child(UIStyle.label("길드원 목록", 11, METAL_GOLD))
	_grid_scroll = ScrollContainer.new()
	_grid_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_grid_scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_grid_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	vb.add_child(_grid_scroll)
	# MarginContainer: fixed L/T inset only. Grid owns equal inter-card gaps.
	# Content-sized host → left-top aligned in the scroll (no center-spread).
	var grid_host := MarginContainer.new()
	grid_host.name = "GridHost"
	grid_host.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	grid_host.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	_grid_scroll.add_child(grid_host)
	_grid = GridContainer.new()
	_grid.columns = _member_grid_columns()
	_grid.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	_grid.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	_grid.add_theme_constant_override("h_separation", GRID_H_SEP)
	_grid.add_theme_constant_override("v_separation", GRID_V_SEP)
	grid_host.add_child(_grid)
	_populate_grid()
	return host


func _kit_card_base_size() -> Vector2:
	## Match card footprint to column mode (2-col compact / 4-col PC).
	if _member_grid_columns() <= 2:
		return Vector2(148.0, 210.0)
	return Vector2(168.0, 232.0)


func _uniform_kit_card_size() -> Vector2:
	## One size for every KitNamecard — prefer shared shrunk size, else mode base.
	var base := _kit_card_base_size()
	if _grid == null or not is_instance_valid(_grid):
		return base
	var seen := Vector2.ZERO
	var count := 0
	for c in _grid.get_children():
		if not _is_kit_namecard(c):
			continue
		var sz := (c as Control).custom_minimum_size
		if sz.x <= 8.0 or sz.y <= 8.0:
			continue
		if count == 0:
			seen = sz
		elif absf(sz.x - seen.x) > 0.5 or absf(sz.y - seen.y) > 0.5:
			return base
		count += 1
	if count > 0 and seen.y <= base.y + 0.5:
		return seen
	return base


func _is_kit_namecard(n: Node) -> bool:
	return n is Control and (n as Control).has_meta("kit_namecard")


func _layout_member_grid() -> void:
	## Left-top pack: fixed pads + equal h_sep. Never stretch leftover across the list.
	if _grid_scroll == null or _grid == null or not is_instance_valid(_grid_scroll) or not is_instance_valid(_grid):
		return
	if _grid_scroll.size.x < 32.0:
		call_deferred("_layout_member_grid_retry")
		return
	var cols := _member_grid_columns()
	_grid.columns = cols
	var mode_base := _kit_card_base_size()
	var card_sz := _uniform_kit_card_size()
	if absf(card_sz.x - mode_base.x) > 24.0:
		card_sz = mode_base
	for c in _grid.get_children():
		if not _is_kit_namecard(c):
			continue
		var card := c as Control
		if absf(card.custom_minimum_size.x - card_sz.x) > 0.5 or absf(card.custom_minimum_size.y - card_sz.y) > 0.5:
			card.custom_minimum_size = card_sz
		card.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
		card.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	var host := _grid_scroll.get_node_or_null("GridHost") as MarginContainer
	var side := GRID_SIDE_PAD
	var top := GRID_TOP_PAD
	var bottom := GRID_BOTTOM_PAD
	var sep := GRID_H_SEP
	# If 4 cards cannot fit with fixed pads, tighten sep slightly (still equal).
	var list_w := _list_usable_width()
	var need := float(cols) * card_sz.x + float(maxi(cols - 1, 0)) * float(sep) + float(side * 2)
	if cols >= 4 and need > list_w + 0.5:
		var room := maxf(0.0, list_w - float(cols) * card_sz.x - float(side * 2))
		sep = int(floor(room / float(maxi(cols - 1, 1))))
		sep = clampi(sep, 4, GRID_H_SEP)
	var content_w := float(cols) * card_sz.x + float(maxi(cols - 1, 0)) * float(sep)
	if host:
		host.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
		host.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
		host.add_theme_constant_override("margin_left", side)
		host.add_theme_constant_override("margin_right", side)
		host.add_theme_constant_override("margin_top", top)
		host.add_theme_constant_override("margin_bottom", bottom)
		# Content-sized — leftover list width stays empty on the right (no center-spread).
		host.custom_minimum_size = Vector2(content_w + float(side * 2), 0)
	_grid.add_theme_constant_override("h_separation", sep)
	_grid.add_theme_constant_override("v_separation", GRID_V_SEP)
	_grid.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	_grid.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	_grid.queue_sort()


func _layout_member_grid_retry() -> void:
	if _grid_scroll == null or not is_instance_valid(_grid_scroll):
		return
	if _grid_scroll.size.x >= 32.0:
		_layout_member_grid()


var _ensure_row_tries: int = 0
var _party_face_tries: int = 0
var _party_face_seen: float = 0.0

func _ensure_first_row_uncut() -> void:
	## Scale kit namecards uniformly via custom_minimum_size only, then re-layout gaps.
	if _grid_scroll == null or _grid == null or not is_instance_valid(_grid_scroll) or not is_instance_valid(_grid):
		return
	var view_h := _grid_scroll.size.y
	if view_h < 48.0:
		_ensure_row_tries += 1
		if _ensure_row_tries < 8:
			call_deferred("_ensure_first_row_uncut")
		return
	_ensure_row_tries = 0
	# Reserve top/bottom pads so frame ornaments are not clipped by the scroll clip.
	var max_card_h := maxf(view_h - float(GRID_TOP_PAD + GRID_BOTTOM_PAD + 4), 140.0)
	var base := _kit_card_base_size()
	var target := base
	if base.y > max_card_h + 0.5:
		var scale := max_card_h / maxf(base.y, 1.0)
		target = Vector2(base.x * scale, max_card_h)
	var changed := false
	for c in _grid.get_children():
		if not _is_kit_namecard(c):
			continue
		var card := c as Control
		if absf(card.custom_minimum_size.x - target.x) > 0.5 or absf(card.custom_minimum_size.y - target.y) > 0.5:
			card.custom_minimum_size = target
			changed = true
	_layout_member_grid()
	if changed:
		call_deferred("_layout_member_grid")


func _layout_mid_split() -> void:
	## List ~62% / detail ~30% of content width; both fully inside the shell.
	clip_contents = true
	_pin_root_to_shell()
	var mid := find_child("FormationMid", true, false) as Control
	var detail := find_child("DetailColumn", true, false) as Control
	var members := find_child("MemberColumn", true, false) as Control
	if mid == null or detail == null:
		return
	# Prefer shell lock so rebuild/resize cannot inflate list width.
	var avail := _shell_lock.x if _shell_lock.x > 64.0 else size.x
	if avail < 64.0:
		call_deferred("_layout_mid_split")
		return
	var sep := 6.0
	var detail_w := _target_detail_w if _target_detail_w > 64.0 else avail * (_ratio_detail / (_ratio_list + _ratio_detail))
	# Reserve list width for the column count (4 on PC, 2 on ~844).
	var cols_for_list := _member_grid_columns()
	var min_list := (4.0 * 168.0 + 3.0 * float(GRID_H_SEP) + float(GRID_SIDE_PAD * 2)) if cols_for_list >= 4 else (2.0 * 148.0 + float(GRID_H_SEP) + float(GRID_SIDE_PAD * 2))
	detail_w = mini(detail_w, maxf(160.0, avail - min_list - sep))
	if _dense:
		detail_w = mini(detail_w, avail * 0.34)
	detail_w = clampf(detail_w, 160.0 if _dense else 220.0, avail * 0.34)
	var members_w := maxf(min_list if cols_for_list >= 4 else 160.0, avail - detail_w - sep)
	_members_lock_w = members_w
	detail.custom_minimum_size = Vector2(detail_w, 0)
	detail.size_flags_horizontal = Control.SIZE_SHRINK_END
	detail.size_flags_stretch_ratio = 0.0
	if members:
		# Lock intended list width so GridHost gutters stay stable across rebuild.
		members.custom_minimum_size = Vector2(members_w, 0)
		members.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		members.size_flags_stretch_ratio = 1.0
	mid.clip_contents = true
	mid.custom_minimum_size = Vector2(0, 0)
	if mid.size.x > avail + 1.0:
		mid.set_deferred("size", Vector2(avail, mid.size.y))
	call_deferred("_layout_member_grid")
	call_deferred("_ensure_first_row_uncut")


func _build_detail_column() -> Control:
	## Kit detail chrome. Width is assigned in `_layout_mid_split` (layout-only).
	## Control host + anchored panel so detail min-width cannot blow the mid HBox.
	var host := Control.new()
	host.name = "DetailColumn"
	var detail_w := 280.0 if not _dense else 180.0
	host.custom_minimum_size = Vector2(detail_w, 0)
	host.size_flags_horizontal = Control.SIZE_SHRINK_END
	host.size_flags_vertical = Control.SIZE_EXPAND_FILL
	host.clip_contents = true
	var layer := Control.new()
	layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	host.add_child(layer)
	layer.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	var bg := TextureRect.new()
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bg.texture = _tex(KIT_DETAIL_PANEL)
	bg.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	bg.stretch_mode = TextureRect.STRETCH_SCALE
	bg.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	bg.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	layer.add_child(bg)
	# Safe insets clear ornate detail_panel.png chrome (top spike/ornament is tall).
	var inset_l := 26 if not _dense else 12
	var inset_t := 40 if not _dense else 18
	var inset_r := 26 if not _dense else 12
	var inset_b := 26 if not _dense else 14
	var scroll := ScrollContainer.new()
	scroll.name = "DetailScroll"
	scroll.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	scroll.offset_left = inset_l
	scroll.offset_top = inset_t
	scroll.offset_right = -inset_r
	scroll.offset_bottom = -inset_b
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.clip_contents = true
	layer.add_child(scroll)
	_detail_box = VBoxContainer.new()
	_detail_box.name = "DetailBox"
	_detail_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_detail_box.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	_detail_box.add_theme_constant_override("separation", 8 if not _dense else 5)
	scroll.add_child(_detail_box)
	_populate_detail()
	return host


func _confirm_clear_party() -> void:
	## Clear-all requires explicit confirm — never wipe draft without asking.
	if _draft_ids.is_empty():
		return
	var dlg := ConfirmationDialog.new()
	dlg.title = "파티 비우기"
	dlg.dialog_text = "편성된 파티원을 모두 해제할까요?"
	dlg.ok_button_text = "비우기"
	dlg.cancel_button_text = "취소"
	add_child(dlg)
	dlg.confirmed.connect(func():
		_draft_ids.clear()
		_refresh_lists_only()
		if is_instance_valid(dlg):
			dlg.queue_free()
	)
	dlg.canceled.connect(func():
		if is_instance_valid(dlg):
			dlg.queue_free()
	)
	dlg.close_requested.connect(func():
		if is_instance_valid(dlg):
			dlg.queue_free()
	)
	dlg.popup_centered()


func _party_effect_text() -> String:
	if _draft_ids.is_empty():
		return "파티 효과: —"
	var jobs := {}
	for mid in _draft_ids:
		var m := GameState.get_member_by_id(str(mid))
		var j := str(m.get("job", ""))
		jobs[j] = int(jobs.get(j, 0)) + 1
	var parts: PackedStringArray = PackedStringArray()
	if jobs.has("tank"):
		parts.append("탱커 편성")
	if jobs.has("healer"):
		parts.append("힐러 편성")
	if jobs.has("mage") or jobs.has("dps"):
		parts.append("딜러 편성")
	if jobs.has("lord"):
		parts.append("군주 편성")
	return "파티 구성: " + (" · ".join(parts) if parts.size() > 0 else "혼합")


func _filtered_members() -> Array:
	var out: Array = []
	for m in GameState.members:
		var job := str(m.get("job", ""))
		if _filter_job != "all" and job != _filter_job:
			continue
		out.append(m)
	out.sort_custom(func(a, b):
		match _sort_mode:
			SORT_LEVEL_ASC:
				var la := int(a.get("level", 1))
				var lb := int(b.get("level", 1))
				if la != lb:
					return la < lb
				return str(a.get("name", "")) < str(b.get("name", ""))
			SORT_NAME:
				return str(a.get("name", "")) < str(b.get("name", ""))
			SORT_LEVEL_DESC:
				var xa := int(a.get("level", 1))
				var xb := int(b.get("level", 1))
				if xa != xb:
					return xa > xb
				return str(a.get("name", "")) < str(b.get("name", ""))
			_:
				var ca := GameState.get_member_combat_power_value(a)
				var cb := GameState.get_member_combat_power_value(b)
				if ca != cb:
					return ca > cb
				return str(a.get("name", "")) < str(b.get("name", ""))
	)
	return out


func _populate_grid() -> void:
	if _grid == null:
		return
	for c in _grid.get_children():
		c.free()
	var list := _filtered_members()
	if list.is_empty():
		_grid.add_child(UIStyle.label("해당 직업 길드원이 없습니다.", 13, INK_DIM))
		return
	# Every member uses the same kit namecard size/structure.
	for m in list:
		_grid.add_child(_make_kit_namecard(m))
	# Defer until MemberColumn width is final (see _layout_mid_split).
	call_deferred("_layout_member_grid")


# ---------------------------------------------------------------------------
# Art-kit namecards — uniform grid (all members)
# ---------------------------------------------------------------------------

func _make_kit_namecard(m: Dictionary) -> Control:
	## Compact vertical kit card — UV locked to card_frame_default for all members.
	var mid := str(m.get("id", ""))
	var in_draft := _draft_ids.has(mid)
	var focused := mid == _focus_id
	var base := _kit_card_base_size()
	var card_w := base.x
	var card_h := base.y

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

	var root := Control.new()
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.set_anchors_preset(PRESET_FULL_RECT)
	card.add_child(root)

	# Dark fill in portrait hole, then sharp pixel portrait (NEAREST, no COVER upscale mush).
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
	# Cap display size near source (96×96 atlas) — prefer sharp over huge blurry blow-up.
	var face_side := 80.0 if _dense else 96.0
	portrait.custom_minimum_size = Vector2(face_side, face_side)
	portrait.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	portrait.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	portrait.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	portrait_host.add_child(portrait)

	# Always default frame for UV fidelity (selected PNG has different aspect/holes).
	var frame := TextureRect.new()
	frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	frame.texture = _tex(KIT_CARD_DEFAULT)
	frame.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	frame.stretch_mode = TextureRect.STRETCH_SCALE
	frame.set_anchors_preset(PRESET_FULL_RECT)
	frame.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	root.add_child(frame)
	if in_draft or focused:
		var rim := PanelContainer.new()
		rim.mouse_filter = Control.MOUSE_FILTER_IGNORE
		rim.set_anchors_preset(PRESET_FULL_RECT)
		var rsb := StyleBoxFlat.new()
		rsb.bg_color = Color(0, 0, 0, 0)
		rsb.border_color = METAL_GOLD_BRIGHT if focused else UIStyle.OK
		rsb.set_border_width_all(2)
		rsb.set_corner_radius_all(6)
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
	var name_row := HBoxContainer.new()
	name_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	name_row.alignment = BoxContainer.ALIGNMENT_CENTER
	name_row.add_theme_constant_override("separation", 4)
	name_col.add_child(name_row)
	var name_l := UIStyle.label(str(m.get("name", "")), 13 if not _dense else 12, METAL_GOLD_BRIGHT)
	name_l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	name_row.add_child(name_l)
	if in_draft:
		name_row.add_child(UIStyle.label("선택", 8, UIStyle.OK))
	elif focused:
		name_row.add_child(UIStyle.label("포커스", 8, METAL_GOLD))
	var job_l := UIStyle.label("%s · Lv.%d" % [
		UIStyle.job_name(str(m.get("job", ""))), int(m.get("level", 1))
	], 10 if not _dense else 9, INK)
	job_l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	name_col.add_child(job_l)

	# Compact one-line stats — chip stacks do not fit the kit stats band (~0.078 UV).
	var stats_host := Control.new()
	stats_host.mouse_filter = Control.MOUSE_FILTER_IGNORE
	stats_host.clip_contents = true
	_ornate_apply_uv(stats_host, KIT_STATS_UV)
	root.add_child(stats_host)
	var preview := GameState.compute_combat_preview(m)
	var stats_row := HBoxContainer.new()
	stats_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	stats_row.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	stats_row.alignment = BoxContainer.ALIGNMENT_CENTER
	stats_row.add_theme_constant_override("separation", 6 if not _dense else 4)
	stats_host.add_child(stats_row)
	for pair in [
		["HP", int(preview.get("hp", 0)), Color(1.0, 0.55, 0.5)],
		["ATK", int(preview.get("atk", 0)), Color(1.0, 0.85, 0.45)],
		["DEF", int(preview.get("def", 0)), Color(0.65, 0.8, 1.0)],
	]:
		var cell := VBoxContainer.new()
		cell.mouse_filter = Control.MOUSE_FILTER_IGNORE
		cell.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		cell.alignment = BoxContainer.ALIGNMENT_CENTER
		cell.add_theme_constant_override("separation", 0)
		var lab := UIStyle.label(str(pair[0]), 8, INK_DIM)
		lab.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		lab.add_theme_color_override("font_color", pair[2])
		cell.add_child(lab)
		var val := UIStyle.label(str(pair[1]), 12 if not _dense else 11, METAL_GOLD_BRIGHT)
		val.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		cell.add_child(val)
		stats_row.add_child(cell)

	var skills: Array = m.get("skills", [])
	for i in 3:
		var well := Control.new()
		well.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_ornate_apply_uv(well, KIT_SKILL_UVS[i])
		root.add_child(well)
		var sk := str(skills[i]) if i < skills.size() else ""
		var cell2 := CenterContainer.new()
		cell2.mouse_filter = Control.MOUSE_FILTER_IGNORE
		cell2.set_anchors_preset(PRESET_FULL_RECT)
		well.add_child(cell2)
		if sk != "":
			var tex := _skill_tex(sk)
			if tex:
				var ir := TextureRect.new()
				ir.texture = tex
				ir.custom_minimum_size = Vector2(22 if _dense else 26, 22 if _dense else 26)
				ir.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
				ir.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
				ir.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
				ir.mouse_filter = Control.MOUSE_FILTER_IGNORE
				ir.tooltip_text = sk
				cell2.add_child(ir)
			else:
				var cap := UIStyle.label(sk.substr(0, 2), 9, INK)
				cap.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
				cell2.add_child(cap)
		else:
			var empty := ColorRect.new()
			empty.mouse_filter = Control.MOUSE_FILTER_IGNORE
			empty.color = Color(0.08, 0.06, 0.04, 0.55)
			empty.custom_minimum_size = Vector2(18, 18)
			cell2.add_child(empty)

	card.pressed.connect(func():
		if _focus_id == mid:
			_toggle_draft(mid)
		else:
			_focus_id = mid
			GameState.select_guild_member(mid)
			_selected_skill = ""
		_refresh_lists_only()
	)
	return card


func _ornate_apply_uv(node: Control, uv: Rect2) -> void:
	## uv is (x0,y0,w,h) in 0–1 frame space → anchors on parent.
	node.anchor_left = uv.position.x
	node.anchor_top = uv.position.y
	node.anchor_right = uv.position.x + uv.size.x
	node.anchor_bottom = uv.position.y + uv.size.y
	node.offset_left = 0
	node.offset_top = 0
	node.offset_right = 0
	node.offset_bottom = 0


# ---------------------------------------------------------------------------
# Namecards — portrait-forward 70/30 + equal 3-col skill icons
# ---------------------------------------------------------------------------

func _make_member_card(m: Dictionary) -> Control:
	## v3: character is the hero. Portrait COVER-fills the top well; stats as 3 chips;
	## skills locked to bottom ~30%. Dense uses 2-col readable cards (not crushed 3-col).
	var mid := str(m.get("id", ""))
	var in_draft := _draft_ids.has(mid)
	var focused := mid == _focus_id
	var selected := in_draft or focused
	# Content mins must fit inside the list viewport — custom_minimum_size alone
	# cannot shrink a card whose children demand more height.
	var card_w := 136.0 if _dense else 150.0
	var portrait_side := 48.0 if _dense else 64.0
	var skill_h := 28.0 if _dense else 42.0
	# portrait + name + job + stats(~28) + sep + skills + chrome(~12) + seps
	var card_h := portrait_side + skill_h + (72.0 if _dense else 82.0)
	var card := Button.new()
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

	var outer := PanelContainer.new()
	outer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	outer.set_anchors_preset(PRESET_FULL_RECT)
	outer.add_theme_stylebox_override("panel", _style_card_outer(selected))
	card.add_child(outer)
	var wrap := PanelContainer.new()
	wrap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	wrap.add_theme_stylebox_override("panel", _style_card_inner(selected))
	outer.add_child(wrap)

	var root := VBoxContainer.new()
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_theme_constant_override("separation", 2)
	root.size_flags_vertical = Control.SIZE_EXPAND_FILL
	wrap.add_child(root)

	# --- Top block (fixed portrait, no expand that steals skill space) ---
	var top := VBoxContainer.new()
	top.mouse_filter = Control.MOUSE_FILTER_IGNORE
	top.add_theme_constant_override("separation", 2)
	top.size_flags_vertical = Control.SIZE_EXPAND_FILL
	top.size_flags_stretch_ratio = 7.0
	root.add_child(top)

	var portrait_row := CenterContainer.new()
	portrait_row.name = "PortraitRow"
	portrait_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	portrait_row.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	portrait_row.custom_minimum_size = Vector2(0, portrait_side)
	top.add_child(portrait_row)
	var portrait_well := PanelContainer.new()
	portrait_well.name = "PortraitWell"
	portrait_well.mouse_filter = Control.MOUSE_FILTER_IGNORE
	portrait_well.custom_minimum_size = Vector2(portrait_side, portrait_side)
	var well_sb := _style_inset()
	well_sb.content_margin_left = 1
	well_sb.content_margin_right = 1
	well_sb.content_margin_top = 1
	well_sb.content_margin_bottom = 1
	well_sb.bg_color = Color(0.03, 0.025, 0.02, 1)
	portrait_well.add_theme_stylebox_override("panel", well_sb)
	portrait_row.add_child(portrait_well)
	var tr := TextureRect.new()
	tr.texture = _card_portrait_for(str(m.get("job", "dps")))
	tr.custom_minimum_size = Vector2(portrait_side - 4.0, portrait_side - 4.0)
	tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	tr.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	tr.mouse_filter = Control.MOUSE_FILTER_IGNORE
	portrait_well.add_child(tr)

	var name_row := HBoxContainer.new()
	name_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	name_row.add_theme_constant_override("separation", 4)
	top.add_child(name_row)
	var name_l := UIStyle.label(str(m.get("name", "")), 12 if not _dense else 11, METAL_GOLD_BRIGHT)
	name_l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	name_row.add_child(name_l)
	if in_draft:
		var badge := PanelContainer.new()
		badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var bsb := StyleBoxFlat.new()
		bsb.bg_color = Color(0.18, 0.32, 0.16, 0.95)
		bsb.border_color = UIStyle.OK
		bsb.set_border_width_all(1)
		bsb.set_corner_radius_all(3)
		bsb.content_margin_left = 3
		bsb.content_margin_right = 3
		bsb.content_margin_top = 0
		bsb.content_margin_bottom = 0
		badge.add_theme_stylebox_override("panel", bsb)
		badge.add_child(UIStyle.label("선택", 8, UIStyle.OK))
		name_row.add_child(badge)
	elif focused:
		name_row.add_child(UIStyle.label("포커스", 8, METAL_GOLD))

	top.add_child(UIStyle.label("%s · Lv.%d" % [
		UIStyle.job_name(str(m.get("job", ""))), int(m.get("level", 1))
	], 10 if not _dense else 9, INK))
	var preview := GameState.compute_combat_preview(m)
	top.add_child(UIStyle.label("CP %s" % GameState.format_combat_power(int(preview.get("cp", 0))), 11 if not _dense else 10, METAL_GOLD_BRIGHT))
	top.add_child(_stat_chip_row(
		int(preview.get("hp", 0)),
		int(preview.get("atk", 0)),
		int(preview.get("def", 0))
	))

	var div := HSeparator.new()
	div.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(div)

	# --- Bottom skill row (must remain on first paint) ---
	var skill_zone := VBoxContainer.new()
	skill_zone.name = "SkillZone"
	skill_zone.mouse_filter = Control.MOUSE_FILTER_IGNORE
	skill_zone.size_flags_vertical = Control.SIZE_SHRINK_END
	skill_zone.custom_minimum_size = Vector2(0, skill_h)
	skill_zone.add_theme_constant_override("separation", 0)
	root.add_child(skill_zone)
	skill_zone.add_child(_build_card_skill_grid(m.get("skills", [])))

	card.pressed.connect(func():
		if _focus_id == mid:
			_toggle_draft(mid)
		else:
			_focus_id = mid
			GameState.select_guild_member(mid)
			_selected_skill = ""
		_refresh_lists_only()
	)
	return card


func _stat_chip_row(hp: int, atk: int, defv: int) -> Control:
	## Three equal chips so HP/ATK/DEF read at a glance without eating portrait space.
	var row := HBoxContainer.new()
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_theme_constant_override("separation", 4)
	row.add_child(_stat_chip("HP", hp, STAT_ICON_HP, Color(0.85, 0.35, 0.35)))
	row.add_child(_stat_chip("ATK", atk, STAT_ICON_ATK, Color(0.95, 0.75, 0.35)))
	row.add_child(_stat_chip("DEF", defv, STAT_ICON_DEF, Color(0.45, 0.65, 0.95)))
	return row


func _stat_chip(label: String, value: int, icon_paths: Array, accent: Color) -> Control:
	var chip := PanelContainer.new()
	chip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	chip.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var csb := StyleBoxFlat.new()
	csb.bg_color = Color(0.06, 0.05, 0.04, 0.92)
	csb.border_color = Color(accent.r, accent.g, accent.b, 0.55)
	csb.set_border_width_all(1)
	csb.set_corner_radius_all(4)
	csb.content_margin_left = 3
	csb.content_margin_right = 3
	csb.content_margin_top = 2
	csb.content_margin_bottom = 2
	chip.add_theme_stylebox_override("panel", csb)
	var hb := HBoxContainer.new()
	hb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hb.add_theme_constant_override("separation", 3)
	chip.add_child(hb)
	var icon_sz := 11.0 if _dense else 13.0
	var icon_tex := _first_tex(icon_paths)
	if icon_tex:
		var ir := TextureRect.new()
		ir.texture = icon_tex
		ir.custom_minimum_size = Vector2(icon_sz, icon_sz)
		ir.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		ir.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		ir.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		ir.mouse_filter = Control.MOUSE_FILTER_IGNORE
		hb.add_child(ir)
	else:
		var dot := ColorRect.new()
		dot.color = accent
		dot.custom_minimum_size = Vector2(icon_sz, icon_sz)
		dot.mouse_filter = Control.MOUSE_FILTER_IGNORE
		hb.add_child(dot)
	var meta := VBoxContainer.new()
	meta.mouse_filter = Control.MOUSE_FILTER_IGNORE
	meta.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	meta.add_theme_constant_override("separation", 0)
	hb.add_child(meta)
	meta.add_child(UIStyle.label(label, 8 if _dense else 9, INK_DIM))
	meta.add_child(UIStyle.label(str(value), 10 if _dense else 11, INK))
	return chip


func _build_card_skill_grid(skills_raw: Variant) -> Control:
	var grid := GridContainer.new()
	grid.columns = 3
	grid.mouse_filter = Control.MOUSE_FILTER_IGNORE
	grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	grid.size_flags_vertical = Control.SIZE_EXPAND_FILL
	grid.add_theme_constant_override("h_separation", 4)
	grid.add_theme_constant_override("v_separation", 2)

	var skills: Array = skills_raw if typeof(skills_raw) == TYPE_ARRAY else []
	for i in 3:
		var cell := VBoxContainer.new()
		cell.mouse_filter = Control.MOUSE_FILTER_IGNORE
		cell.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		cell.alignment = BoxContainer.ALIGNMENT_CENTER
		cell.add_theme_constant_override("separation", 2)

		var icon_sz := 16.0 if _dense else 18.0
		var frame := PanelContainer.new()
		frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
		frame.custom_minimum_size = Vector2(icon_sz + 2, icon_sz + 2)
		frame.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		var fsb := StyleBoxFlat.new()
		fsb.set_corner_radius_all(3)
		fsb.content_margin_left = 1
		fsb.content_margin_right = 1
		fsb.content_margin_top = 1
		fsb.content_margin_bottom = 1

		var caption := Label.new()
		caption.mouse_filter = Control.MOUSE_FILTER_IGNORE
		caption.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		caption.clip_text = true
		caption.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		caption.visible = not _dense
		caption.add_theme_font_size_override("font_size", 8 if _dense else 9)
		caption.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		caption.custom_minimum_size = Vector2(0, 12)

		if i < skills.size() and str(skills[i]) != "":
			var sk := str(skills[i])
			fsb.bg_color = Color(0.14, 0.11, 0.07, 1)
			fsb.border_color = METAL_GOLD
			fsb.set_border_width_all(1)
			frame.add_theme_stylebox_override("panel", fsb)
			var tex := _skill_tex(sk)
			if tex:
				var ir := TextureRect.new()
				ir.texture = tex
				ir.custom_minimum_size = Vector2(icon_sz, icon_sz)
				ir.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
				ir.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
				ir.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
				ir.mouse_filter = Control.MOUSE_FILTER_IGNORE
				frame.add_child(ir)
			else:
				frame.add_child(UIStyle.label(sk.substr(0, 1), 9, INK))
			caption.text = sk
			caption.add_theme_color_override("font_color", INK)
		else:
			# Empty slot: soft well, no gold rim — must not read as a skill icon.
			fsb.bg_color = Color(0.05, 0.045, 0.035, 0.55)
			fsb.border_color = Color(0.22, 0.18, 0.12, 0.45)
			fsb.set_border_width_all(1)
			frame.add_theme_stylebox_override("panel", fsb)
			caption.text = ""
			caption.add_theme_color_override("font_color", Color(0.35, 0.32, 0.28, 0.6))

		cell.add_child(frame)
		cell.add_child(caption)
		grid.add_child(cell)
	return grid


# ---------------------------------------------------------------------------
# Detail panel
# ---------------------------------------------------------------------------

func _stat_bar_caps(job: String) -> Dictionary:
	## Display caps from combat balance rules; lord gets the HP bonus branch.
	## Caps are high-end reference (not fake stats) so bars read proportionally.
	var is_lord := job == "lord"
	return {
		"hp": 340 if is_lord else 300,
		"atk": 80,
		"def": 60,
	}


func _detail_section_sep() -> Control:
	var sep := HSeparator.new()
	sep.custom_minimum_size = Vector2(0, 6)
	return sep


func _populate_detail() -> void:
	## Four non-overlapping zones inside kit detail_panel.png (safe insets applied by host).
	## 1 portrait+meta · 2 HP/ATK/DEF · 3 skill icons+names · 4 desc → preview → limited demo.
	if _detail_box == null:
		return
	for c in _detail_box.get_children():
		c.free()
	_demo_sprite = null
	_demo_fx = null
	_demo_host = null
	_demo_note = null
	var m := GameState.get_member_by_id(_focus_id)
	if m.is_empty() and not GameState.members.is_empty():
		m = GameState.members[0]
		_focus_id = str(m.get("id", ""))
	if m.is_empty():
		_detail_box.add_child(UIStyle.label("길드원을 선택하세요.", 13, INK_DIM))
		_skill_desc = null
		return

	_detail_box.add_theme_constant_override("separation", 8 if not _dense else 5)
	var mid := str(m.get("id", ""))
	var job := str(m.get("job", "dps"))
	var preview := GameState.compute_combat_preview(m)
	var caps := _stat_bar_caps(job)
	var in_draft := _draft_ids.has(mid)

	# --- Zone 1: portrait left + name/job/lv (+ unassign) right — shrink-only ---
	var zone1 := HBoxContainer.new()
	zone1.name = "DetailZone1"
	zone1.add_theme_constant_override("separation", 8 if not _dense else 6)
	zone1.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	zone1.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	_detail_box.add_child(zone1)

	var face_side := 56.0 if not _dense else 44.0
	var stage := PanelContainer.new()
	stage.custom_minimum_size = Vector2(face_side + 4.0, face_side + 4.0)
	stage.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	stage.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	stage.clip_contents = true
	stage.add_theme_stylebox_override("panel", _style_inset())
	zone1.add_child(stage)
	var stage_center := CenterContainer.new()
	stage_center.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	stage.add_child(stage_center)
	var pface := TextureRect.new()
	pface.texture = _card_portrait_for(job)
	pface.custom_minimum_size = Vector2(face_side, face_side)
	pface.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	pface.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	pface.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	stage_center.add_child(pface)

	var meta := VBoxContainer.new()
	meta.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	meta.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	meta.add_theme_constant_override("separation", 3)
	zone1.add_child(meta)
	var name_l := UIStyle.label(str(m.get("name", "")), 15 if not _dense else 12, METAL_GOLD_BRIGHT)
	name_l.clip_text = true
	name_l.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	meta.add_child(name_l)
	meta.add_child(UIStyle.label("%s · Lv.%d" % [UIStyle.job_name(job), int(m.get("level", 1))], 11 if not _dense else 9, INK))
	meta.add_child(UIStyle.label("CP %s" % GameState.format_combat_power(int(preview.get("cp", 0))), 12 if not _dense else 10, METAL_GOLD_BRIGHT))
	var select_b := Button.new()
	select_b.text = "편성 해제" if in_draft else "편성"
	select_b.custom_minimum_size = Vector2(0, 22 if not _dense else 18)
	_apply_metal_button(select_b, not in_draft)
	select_b.pressed.connect(func():
		_toggle_draft(mid)
		_refresh_lists_only()
	)
	meta.add_child(select_b)

	# --- Zone 2: CP scores + HP / ATK / DEF ---
	var zone2 := VBoxContainer.new()
	zone2.name = "DetailZone2"
	zone2.add_theme_constant_override("separation", 4)
	zone2.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	zone2.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	_detail_box.add_child(zone2)
	zone2.add_child(UIStyle.label("공격 %d · 생존 %d · 지원 %d" % [
		int(preview.get("offense_score", 0)),
		int(preview.get("survival_score", 0)),
		int(preview.get("utility_score", 0)),
	], 10 if not _dense else 9, INK_DIM))
	zone2.add_child(_bar_stat("HP", int(preview.get("hp", 0)), int(caps.get("hp", 300)), Color(0.75, 0.28, 0.28)))
	zone2.add_child(_bar_stat("ATK", int(preview.get("atk", 0)), int(caps.get("atk", 80)), Color(0.85, 0.65, 0.25)))
	zone2.add_child(_bar_stat("DEF", int(preview.get("def", 0)), int(caps.get("def", 60)), Color(0.35, 0.55, 0.85)))

	# --- Zone 3: up to 3 square skill icons with names under (no per-icon desc) ---
	var zone3 := VBoxContainer.new()
	zone3.name = "DetailZone3"
	zone3.add_theme_constant_override("separation", 3)
	zone3.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	zone3.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	_detail_box.add_child(zone3)
	zone3.add_child(UIStyle.label("스킬", 10 if not _dense else 9, METAL_GOLD))

	var skills: Array = m.get("skills", [])
	if typeof(skills) != TYPE_ARRAY:
		skills = []
	if skills.is_empty():
		zone3.add_child(UIStyle.label("(등록된 스킬 없음)", 11, INK_DIM))
		_skill_desc = null
		_demo_host = null
		_demo_note = null
		return

	if _selected_skill == "" or not skills.has(_selected_skill):
		_selected_skill = str(skills[0])

	var sk_grid := GridContainer.new()
	sk_grid.columns = mini(3, maxi(skills.size(), 1))
	sk_grid.add_theme_constant_override("h_separation", 6 if not _dense else 4)
	sk_grid.add_theme_constant_override("v_separation", 4)
	sk_grid.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	zone3.add_child(sk_grid)

	var icon_sz := 32.0 if not _dense else 24.0
	for sk in skills:
		var sk_name := str(sk)
		if sk_name == "":
			continue
		var sb := Button.new()
		## Fixed cell — do not stretch a single skill across the full panel width.
		sb.custom_minimum_size = Vector2(72 if not _dense else 56, icon_sz + 20.0)
		sb.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
		_apply_metal_button(sb)
		if sk_name == _selected_skill:
			sb.add_theme_stylebox_override("normal", UIStyle.button_pressed())
		var inner := VBoxContainer.new()
		inner.mouse_filter = Control.MOUSE_FILTER_IGNORE
		inner.alignment = BoxContainer.ALIGNMENT_CENTER
		inner.add_theme_constant_override("separation", 2)
		sb.add_child(inner)
		var well := PanelContainer.new()
		well.mouse_filter = Control.MOUSE_FILTER_IGNORE
		well.custom_minimum_size = Vector2(icon_sz, icon_sz)
		well.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		var wsb := StyleBoxFlat.new()
		wsb.bg_color = Color(0.08, 0.06, 0.04, 1)
		wsb.border_color = METAL_GOLD if sk_name == _selected_skill else BRONZE_DIM
		wsb.set_border_width_all(1)
		wsb.set_corner_radius_all(3)
		wsb.content_margin_left = 2
		wsb.content_margin_right = 2
		wsb.content_margin_top = 2
		wsb.content_margin_bottom = 2
		well.add_theme_stylebox_override("panel", wsb)
		inner.add_child(well)
		var tex := _skill_tex(sk_name)
		if tex:
			var ir := TextureRect.new()
			ir.texture = tex
			ir.custom_minimum_size = Vector2(icon_sz - 4.0, icon_sz - 4.0)
			ir.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			ir.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
			ir.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
			ir.mouse_filter = Control.MOUSE_FILTER_IGNORE
			well.add_child(ir)
		else:
			well.add_child(UIStyle.label(sk_name.substr(0, 1), 11, INK))
		var cap := UIStyle.label(sk_name, 9 if not _dense else 8, INK)
		cap.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		cap.clip_text = true
		cap.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		cap.mouse_filter = Control.MOUSE_FILTER_IGNORE
		inner.add_child(cap)
		sb.pressed.connect(func():
			_selected_skill = sk_name
			_populate_detail()
		)
		sk_grid.add_child(sb)

	# --- Zone 4: compact selected-skill desc → preview btn → limited anim host ---
	var zone4 := VBoxContainer.new()
	zone4.name = "DetailZone4"
	zone4.add_theme_constant_override("separation", 4)
	zone4.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	zone4.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	_detail_box.add_child(zone4)

	var desc_box := PanelContainer.new()
	desc_box.name = "SkillDescBox"
	desc_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	desc_box.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	var desc_sb := StyleBoxFlat.new()
	desc_sb.bg_color = Color(0.06, 0.05, 0.035, 0.95)
	desc_sb.border_color = BRONZE
	desc_sb.set_border_width_all(1)
	desc_sb.set_corner_radius_all(3)
	desc_sb.content_margin_left = 6
	desc_sb.content_margin_right = 6
	desc_sb.content_margin_top = 5
	desc_sb.content_margin_bottom = 5
	desc_box.add_theme_stylebox_override("panel", desc_sb)
	zone4.add_child(desc_box)
	_skill_desc = UIStyle.label("", 10 if not _dense else 9, INK)
	_skill_desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_skill_desc.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_skill_desc.custom_minimum_size = Vector2(0, 28 if not _dense else 24)
	desc_box.add_child(_skill_desc)
	_update_skill_desc()

	var demo_btn := Button.new()
	demo_btn.text = "스킬 미리보기"
	demo_btn.custom_minimum_size = Vector2(0, 22 if not _dense else 18)
	_apply_metal_button(demo_btn)
	demo_btn.pressed.connect(_play_skill_demo)
	zone4.add_child(demo_btn)

	_demo_host = Control.new()
	_demo_host.name = "SkillDemoHost"
	## Limited anim host — fixed short height so it cannot invade zones above.
	_demo_host.custom_minimum_size = Vector2(0, 44 if not _dense else 36)
	_demo_host.clip_contents = true
	_demo_host.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_demo_host.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	zone4.add_child(_demo_host)
	var demo_bg := PanelContainer.new()
	demo_bg.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	demo_bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	demo_bg.add_theme_stylebox_override("panel", _style_inset())
	_demo_host.add_child(demo_bg)
	_demo_note = UIStyle.label("미리보기 · 전투 수치 미적용", 8, INK_DIM)
	_demo_note.set_anchors_and_offsets_preset(PRESET_BOTTOM_WIDE)
	_demo_note.offset_top = -14
	_demo_note.offset_bottom = -1
	_demo_note.offset_left = 3
	_demo_note.offset_right = -3
	_demo_host.add_child(_demo_note)


func _bar_stat(label: String, value: int, cap: int, fill: Color = Color(0.55, 0.72, 0.35)) -> Control:
	## Unified row: label · bar (left/expand) · number (right).
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	row.custom_minimum_size = Vector2(0, 18 if not _dense else 16)
	var lab := UIStyle.label(label, 11 if not _dense else 10, INK_DIM)
	lab.custom_minimum_size = Vector2(36 if not _dense else 30, 0)
	row.add_child(lab)
	var bar := ProgressBar.new()
	bar.min_value = 0
	bar.max_value = maxf(1.0, float(cap))
	bar.value = clampf(float(value), 0.0, float(cap))
	bar.custom_minimum_size = Vector2(0, 12 if not _dense else 10)
	bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	bar.show_percentage = false
	var bg := StyleBoxFlat.new()
	bg.bg_color = Color(0.12, 0.10, 0.08, 1)
	bg.set_corner_radius_all(3)
	var fg := StyleBoxFlat.new()
	fg.bg_color = fill
	fg.set_corner_radius_all(3)
	bar.add_theme_stylebox_override("background", bg)
	bar.add_theme_stylebox_override("fill", fg)
	row.add_child(bar)
	var num := UIStyle.label(str(value), 11 if not _dense else 10, INK)
	num.custom_minimum_size = Vector2(36 if not _dense else 30, 0)
	num.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	row.add_child(num)
	return row


func _job_patterns(job: String) -> Array:
	match job:
		"tank":
			return ["기본 공격", "방패 강타", "버티기"]
		"dps":
			return ["기본 공격", "연속 베기", "돌진"]
		"mage":
			return ["기본 공격", "마력탄", "집중 시전"]
		"healer":
			return ["기본 공격", "치유", "지원 시전"]
		"lord":
			return ["기본 공격", "지휘 강타", "돌격"]
		_:
			return ["기본 공격"]


func _update_skill_desc() -> void:
	if _skill_desc == null:
		return
	if _selected_skill == "":
		_skill_desc.text = "스킬을 선택하세요."
		return
	var info: Dictionary = SKILL_INFO.get(_selected_skill, {})
	if info.is_empty():
		_skill_desc.text = "%s — 등록된 짧은 설명이 없습니다." % _selected_skill
	else:
		_skill_desc.text = "%s — %s" % [_selected_skill, str(info.get("desc", ""))]


func _play_skill_demo() -> void:
	## Preview-only: per-skill SpriteFactory ally anim + existing VFX. Never mutates combat.
	if _demo_host == null or not is_instance_valid(_demo_host):
		return
	for c in _demo_host.get_children():
		if c is AnimatedSprite2D:
			c.queue_free()
	_demo_sprite = null
	_demo_fx = null
	var m := GameState.get_member_by_id(_focus_id)
	if m.is_empty():
		if _demo_note and is_instance_valid(_demo_note):
			_demo_note.text = "대상 없음"
		return
	var job := str(m.get("job", "dps"))
	var info: Dictionary = SKILL_INFO.get(_selected_skill, {})
	# Prefer audited skill demo; unknown skills fall back to idle (not a fake "basic attack" label).
	var demo := str(info.get("demo", "idle"))
	var fx_kind := str(info.get("fx", ""))
	var frames := SpriteFactory.ally_frames(job)
	if frames == null:
		if _demo_note and is_instance_valid(_demo_note):
			_demo_note.text = "미리보기 불가 — 스프라이트 없음"
		return
	var anim := StringName(demo)
	if not frames.has_animation(anim):
		anim = &"idle" if frames.has_animation("idle") else &""
	if anim == &"":
		if _demo_note and is_instance_valid(_demo_note):
			_demo_note.text = "미리보기 불가 — 애니 없음"
		return
	var host_w := maxf(_demo_host.size.x, 100.0)
	var host_h := maxf(_demo_host.size.y, 36.0)
	_demo_sprite = AnimatedSprite2D.new()
	_demo_sprite.sprite_frames = frames
	_demo_sprite.animation = anim
	_demo_sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_demo_sprite.scale = Vector2(0.85, 0.85) if _dense else Vector2(0.95, 0.95)
	_demo_sprite.position = Vector2(host_w * 0.36, host_h * 0.58)
	_demo_sprite.centered = true
	_demo_sprite.offset = Vector2(0, -8)
	_demo_host.add_child(_demo_sprite)
	_demo_sprite.play()
	if anim == &"attack":
		_demo_sprite.animation_finished.connect(func():
			if is_instance_valid(_demo_sprite):
				_demo_sprite.animation = &"idle"
				_demo_sprite.play()
		, CONNECT_ONE_SHOT)
	# Existing VFX packs only (magic/heal/hit/slash) — demo overlay, not combat state.
	if fx_kind != "":
		var fx_frames := SpriteFactory.vfx_frames(fx_kind)
		if fx_frames != null and fx_frames.has_animation("play"):
			_demo_fx = AnimatedSprite2D.new()
			_demo_fx.sprite_frames = fx_frames
			_demo_fx.animation = &"play"
			_demo_fx.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
			_demo_fx.scale = Vector2(0.7, 0.7) if _dense else Vector2(0.8, 0.8)
			_demo_fx.position = Vector2(host_w * 0.7, host_h * 0.42)
			_demo_fx.centered = true
			_demo_host.add_child(_demo_fx)
			_demo_fx.play()
			_demo_fx.animation_finished.connect(func():
				if is_instance_valid(_demo_fx):
					_demo_fx.queue_free()
					_demo_fx = null
			, CONNECT_ONE_SHOT)
	if _demo_note and is_instance_valid(_demo_note):
		if info.is_empty() and _selected_skill != "":
			_demo_note.text = "미등록 스킬 → idle 애니만 (전투 미적용)"
		elif fx_kind != "":
			_demo_note.text = "미리보기 · %s + %s FX · 전투 수치 미적용" % [String(anim), fx_kind]
		else:
			_demo_note.text = "미리보기 · %s · 전투 수치 미적용" % String(anim)


# ---------------------------------------------------------------------------
# Party slots inside top composition panel (no bottom strip)
# ---------------------------------------------------------------------------

func _job_badge_color(job: String) -> Color:
	match job:
		"lord":
			return Color(0.92, 0.78, 0.28)
		"tank":
			return Color(0.40, 0.58, 0.92)
		"dps":
			return Color(0.90, 0.38, 0.35)
		"healer":
			return Color(0.38, 0.82, 0.48)
		"mage":
			return Color(0.72, 0.42, 0.92)
		_:
			return BRONZE


func _make_job_row(job: String) -> Control:
	## Formal job name in the existing job color. Badge stays as the color key.
	var row := HBoxContainer.new()
	row.name = "SlotJob"
	row.add_theme_constant_override("separation", 3)
	row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var badge := ColorRect.new()
	badge.custom_minimum_size = Vector2(6, 6)
	badge.color = _job_badge_color(job)
	badge.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(badge)
	var jl := UIStyle.label(UIStyle.job_name(job), 10 if not _dense else 8, _job_badge_color(job))
	jl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	jl.clip_text = true
	jl.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	row.add_child(jl)
	return row


func _make_remove_x_button() -> Button:
	## Red circular X, 16px, pinned inside the card's top-right (does not hang over the frame).
	var xbtn := Button.new()
	xbtn.text = "×"
	xbtn.focus_mode = Control.FOCUS_NONE
	xbtn.mouse_filter = Control.MOUSE_FILTER_STOP
	xbtn.custom_minimum_size = Vector2(16, 16)
	var n := StyleBoxFlat.new()
	n.bg_color = Color(0.72, 0.16, 0.14, 1)
	n.border_color = Color(0.95, 0.78, 0.35)
	n.set_border_width_all(1)
	n.set_corner_radius_all(10)
	n.content_margin_left = 0
	n.content_margin_right = 0
	n.content_margin_top = 0
	n.content_margin_bottom = 0
	var h := n.duplicate()
	h.bg_color = Color(0.88, 0.22, 0.18, 1)
	var p := n.duplicate()
	p.bg_color = Color(0.55, 0.10, 0.10, 1)
	xbtn.add_theme_stylebox_override("normal", n)
	xbtn.add_theme_stylebox_override("hover", h)
	xbtn.add_theme_stylebox_override("pressed", p)
	xbtn.add_theme_color_override("font_color", Color(1, 0.95, 0.85))
	xbtn.add_theme_color_override("font_hover_color", Color(1, 1, 1))
	xbtn.add_theme_font_size_override("font_size", 11)
	return xbtn


func _populate_party_strip() -> void:
	## Five equal cards, one row: portrait | name (primary) / job / level; X at top-right.
	## Remove refreshes summary via `_refresh_lists_only`; re-add from center list.
	if _party_row == null or not is_instance_valid(_party_row):
		return
	for c in _party_row.get_children():
		c.free()
	var max_n: int = int(GameState.GUILD_PARTY_MAX.get(party_kind, 5))
	## Card H stays 104 (PR #55 band 100–110). Portrait target 48–56 on the 1280 row.
	## @1280 measured card is 127px. After margins and an 18px X gutter, a 48px
	## portrait leaves room for "마법사". 56px would clip it.
	## Short windows start at 32px. `_fit_party_slot_faces` raises the face once
	## the equal cards have actually taken their share of the row.
	## Slightly taller so name / job / Lv / CP all fit without clipping.
	var slot_h := 112.0 if not _dense else 94.0
	var slot_w := 112 if not _dense else 108
	var face := 48.0 if not _dense else 32.0
	for i in max_n:
		var slot := PanelContainer.new()
		slot.clip_contents = false
		slot.custom_minimum_size = Vector2(slot_w, slot_h)
		slot.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		slot.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		slot.size_flags_stretch_ratio = 1.0
		var outer_sb := _style_card_outer(i < _draft_ids.size())
		outer_sb.content_margin_left = 4 if _dense else 6
		outer_sb.content_margin_right = 4 if _dense else 6
		outer_sb.content_margin_top = 4 if _dense else 5
		outer_sb.content_margin_bottom = 4 if _dense else 5
		slot.add_theme_stylebox_override("panel", outer_sb)
		if i < _draft_ids.size():
			var mid := str(_draft_ids[i])
			var m := GameState.get_member_by_id(mid)
			## Single child of PanelContainer: stack hosts body + corner X overlay.
			var stack := Control.new()
			stack.custom_minimum_size = Vector2(slot_w - 14.0, slot_h - 10.0)
			stack.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			stack.clip_contents = false
			slot.add_child(stack)
			var body := HBoxContainer.new()
			body.add_theme_constant_override("separation", 6)
			body.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
			## 16px X sits in this gutter so it does not cover the name. Dense cards are 108px.
			body.offset_right = -18.0
			stack.add_child(body)
			var face_well := PanelContainer.new()
			face_well.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			var fsb := StyleBoxFlat.new()
			fsb.bg_color = STONE_WELL
			fsb.border_color = BRONZE
			fsb.set_border_width_all(1)
			fsb.set_corner_radius_all(3)
			fsb.content_margin_left = 1
			fsb.content_margin_right = 1
			fsb.content_margin_top = 1
			fsb.content_margin_bottom = 1
			face_well.add_theme_stylebox_override("panel", fsb)
			body.add_child(face_well)
			var tr := TextureRect.new()
			tr.name = "SlotPortrait"
			tr.texture = _card_portrait_for(str(m.get("job", "dps")))
			tr.custom_minimum_size = Vector2(face, face)
			tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
			tr.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
			face_well.add_child(tr)
			var texts := VBoxContainer.new()
			texts.name = "SlotMeta"
			texts.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			texts.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			texts.add_theme_constant_override("separation", 1)
			texts.alignment = BoxContainer.ALIGNMENT_CENTER
			body.add_child(texts)
			## Name is the first read; job keeps the formal name + job color; level is secondary.
			var name_l := UIStyle.label(str(m.get("name", mid)), 13 if not _dense else 11, METAL_GOLD_BRIGHT)
			name_l.name = "SlotName"
			name_l.clip_text = true
			name_l.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
			texts.add_child(name_l)
			texts.add_child(_make_job_row(str(m.get("job", ""))))
			var lv_l := UIStyle.label("Lv.%d" % int(m.get("level", 1)), 9 if not _dense else 8, INK_DIM)
			lv_l.name = "SlotLevel"
			texts.add_child(lv_l)
			var slot_cp := GameState.get_member_combat_power_value(m)
			var cp_l := UIStyle.label("CP %s" % GameState.format_combat_power(slot_cp), 10 if not _dense else 9, METAL_GOLD_BRIGHT)
			cp_l.name = "SlotCP"
			texts.add_child(cp_l)
			## X sits inside the top-right corner. body.offset_right keeps name/portrait clear of it.
			var xbtn := _make_remove_x_button()
			xbtn.name = "SlotRemove"
			xbtn.set_anchors_preset(Control.PRESET_TOP_RIGHT)
			xbtn.offset_left = -16
			xbtn.offset_right = 0
			xbtn.offset_top = 0
			xbtn.offset_bottom = 16
			var mid_copy := mid
			xbtn.pressed.connect(func():
				_draft_ids.erase(mid_copy)
				_refresh_lists_only()
			)
			stack.add_child(xbtn)
		else:
			var empty := UIStyle.label("빈 슬롯", 10 if not _dense else 8, INK_DIM)
			empty.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			empty.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
			empty.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			empty.size_flags_vertical = Control.SIZE_EXPAND_FILL
			slot.add_child(empty)
		_party_row.add_child(slot)
	_party_face_tries = 0
	_party_face_seen = 0.0
	call_deferred("_fit_party_slot_faces")


func _fit_party_slot_faces() -> void:
	## Dense rows share the 70% band. After layout, grow the portrait up to the
	## 48px used at 1280 when the formal name still clears the corner X.
	## Non-dense cards already pick 48px in `_populate_party_strip`.
	if not _dense:
		return
	if _party_row == null or not is_instance_valid(_party_row):
		return
	if _party_row.size.x < 40.0 or _party_row.get_child_count() == 0:
		_party_face_tries += 1
		if _party_face_tries < 8:
			call_deferred("_fit_party_slot_faces")
		return
	var card0 := _party_row.get_child(0) as Control
	if card0 == null or card0.size.x < 32.0:
		_party_face_tries += 1
		if _party_face_tries < 8:
			call_deferred("_fit_party_slot_faces")
		return
	## Expand layout settles over a couple of frames. Apply once width is stable
	## so a 108px minimum is not mistaken for the final share of the row.
	if absf(card0.size.x - _party_face_seen) > 1.0 and _party_face_tries < 6:
		_party_face_seen = card0.size.x
		_party_face_tries += 1
		call_deferred("_fit_party_slot_faces")
		return
	_party_face_tries = 0
	## Measured at face 32 / card 108: the name column is 42px.
	## text_w = card_w - face - 34. Longest dense name ("세이라") needs ~31px.
	var face_cap := card0.size.x - 70.0
	var face := 32.0
	if face_cap >= 48.0:
		face = 48.0
	elif face_cap >= 40.0:
		face = 40.0
	elif face_cap >= 36.0:
		face = 36.0
	for c in _party_row.get_children():
		var portrait := c.find_child("SlotPortrait", true, false) as TextureRect
		if portrait == null:
			continue
		if absf(portrait.custom_minimum_size.x - face) < 0.5:
			continue
		portrait.custom_minimum_size = Vector2(face, face)


# ---------------------------------------------------------------------------
# Actions / state
# ---------------------------------------------------------------------------

func _toggle_draft(member_id: String) -> void:
	var sid := str(member_id)
	if _draft_ids.has(sid):
		_draft_ids.erase(sid)
		return
	var max_n: int = int(GameState.GUILD_PARTY_MAX.get(party_kind, 5))
	if _draft_ids.size() >= max_n:
		GameState.emit_message("파티 인원이 가득 찼습니다. (최대 %d)" % max_n, true)
		return
	var other := GameState.member_party_kind(sid)
	if other != "" and other != party_kind and not _draft_ids.has(sid):
		GameState.emit_message("저장 시 다른 파티(%s)에서 해제됩니다." % GameState.guild_party_label(other))
	_draft_ids.append(sid)


func _switch_kind(kind: String) -> void:
	if kind == party_kind:
		return
	party_kind = kind
	_draft_ids = GameState.get_guild_party(party_kind).duplicate()
	_style_kind_buttons()
	_refresh_lists_only()


func _on_confirm() -> void:
	if GameState.set_guild_party(party_kind, _draft_ids):
		saved.emit(party_kind)
		closed.emit()


func _refresh_lists_only() -> void:
	_style_filter_buttons()
	_style_kind_buttons()
	_update_summary_labels()
	_populate_grid()
	_populate_detail()
	_populate_party_strip()


func _make_comp_separator() -> Control:
	var sep := VSeparator.new()
	sep.custom_minimum_size = Vector2(2, 88 if not _dense else 72)
	sep.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	return sep


func _style_party_cp_frame() -> StyleBoxFlat:
	## Gold-rim highlight under headcount (mockup: framed "파티 CP").
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.06, 0.045, 0.03, 0.96)
	sb.border_color = METAL_GOLD_BRIGHT
	sb.set_border_width_all(2)
	sb.set_corner_radius_all(4)
	sb.content_margin_left = 8 if not _dense else 6
	sb.content_margin_right = 8 if not _dense else 6
	sb.content_margin_top = 4 if not _dense else 3
	sb.content_margin_bottom = 4 if not _dense else 3
	sb.shadow_color = Color(METAL_GOLD.r, METAL_GOLD.g, METAL_GOLD.b, 0.35)
	sb.shadow_size = 2
	sb.shadow_offset = Vector2(0, 1)
	return sb


func _build_summary_block() -> Control:
	## SummaryTiles name is kept so the PR #55 measure script still centers this block.
	## Headcount → gold Party CP frame → avg / sum / bonus (slot CP unchanged).
	var row := HBoxContainer.new()
	row.name = "SummaryTiles"
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 8 if not _dense else 4)
	row.size_flags_vertical = Control.SIZE_SHRINK_CENTER

	var metrics := VBoxContainer.new()
	metrics.name = "SummaryMetrics"
	metrics.alignment = BoxContainer.ALIGNMENT_CENTER
	metrics.add_theme_constant_override("separation", 2 if not _dense else 1)
	metrics.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(metrics)

	var primary := HBoxContainer.new()
	primary.name = "PartyCountRow"
	primary.alignment = BoxContainer.ALIGNMENT_CENTER
	primary.add_theme_constant_override("separation", 4)
	metrics.add_child(primary)
	var picon := TextureRect.new()
	picon.texture = _tex(SUMMARY_ICON_PARTY)
	var pside := 26.0 if not _dense else 20.0
	picon.custom_minimum_size = Vector2(pside, pside)
	picon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	picon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	picon.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	picon.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	primary.add_child(picon)
	var count := UIStyle.label("0/5", 20 if not _dense else 16, METAL_GOLD_BRIGHT)
	count.name = "PartyCountValue"
	count.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	primary.add_child(count)
	_tile_party_value = count
	_count_label = count

	## Keep caption for layout/measure scripts; hide so CP frame sits under 5/5 like the mockup.
	var cap := UIStyle.label("파티 인원", 9 if not _dense else 8, INK_DIM)
	cap.name = "PartyCountCaption"
	cap.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	cap.visible = false
	metrics.add_child(cap)
	_count_sub_label = cap

	## Gold-framed party CP — primary combat-power readout (live draft CP).
	var cp_frame := PanelContainer.new()
	cp_frame.name = "PartyCPFrame"
	cp_frame.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	cp_frame.add_theme_stylebox_override("panel", _style_party_cp_frame())
	metrics.add_child(cp_frame)
	var cp_row := HBoxContainer.new()
	cp_row.name = "PartyCPRow"
	cp_row.alignment = BoxContainer.ALIGNMENT_CENTER
	cp_row.add_theme_constant_override("separation", 4 if not _dense else 3)
	cp_frame.add_child(cp_row)
	var cicon := TextureRect.new()
	cicon.texture = _tex(SUMMARY_ICON_COMBAT)
	var cside := 16.0 if not _dense else 13.0
	cicon.custom_minimum_size = Vector2(cside, cside)
	cicon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	cicon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	cicon.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	cicon.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	cp_row.add_child(cicon)
	var cp_val := UIStyle.label("파티 CP 0", 14 if not _dense else 11, METAL_GOLD_BRIGHT)
	cp_val.name = "PartyCPValue"
	cp_val.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	cp_row.add_child(cp_val)
	_tile_cp_value = cp_val

	var secondary := HBoxContainer.new()
	secondary.name = "AvgLevelRow"
	secondary.alignment = BoxContainer.ALIGNMENT_CENTER
	secondary.add_theme_constant_override("separation", 3)
	metrics.add_child(secondary)
	var aicon := TextureRect.new()
	aicon.texture = _tex(SUMMARY_ICON_AVG)
	var aside := 14.0 if not _dense else 12.0
	aicon.custom_minimum_size = Vector2(aside, aside)
	aicon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	aicon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	aicon.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	aicon.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	secondary.add_child(aicon)
	secondary.add_child(UIStyle.label("평균", 10 if not _dense else 8, INK_DIM))
	var avg := UIStyle.label("—", 11 if not _dense else 9, INK)
	avg.name = "AvgLevelValue"
	avg.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	secondary.add_child(avg)
	_tile_avg_value = avg
	_avg_label = avg

	var sum_l := UIStyle.label("합계 0", 9 if not _dense else 8, INK_DIM)
	sum_l.name = "PartyCPSum"
	sum_l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	metrics.add_child(sum_l)
	_tile_cp_sum = sum_l

	var bonus_row := HBoxContainer.new()
	bonus_row.name = "PartyBonusRow"
	bonus_row.alignment = BoxContainer.ALIGNMENT_CENTER
	bonus_row.add_theme_constant_override("separation", 3)
	metrics.add_child(bonus_row)
	var sicon := TextureRect.new()
	sicon.texture = _tex(SUMMARY_ICON_SYNERGY)
	sicon.custom_minimum_size = Vector2(aside, aside)
	sicon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	sicon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	sicon.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	bonus_row.add_child(sicon)
	bonus_row.add_child(UIStyle.label("조합", 9 if not _dense else 8, INK_DIM))
	var bonus_l := UIStyle.label("+0%", 10 if not _dense else 9, METAL_GOLD)
	bonus_l.name = "PartyBonusValue"
	bonus_row.add_child(bonus_l)
	_tile_cp_bonus = bonus_l
	_tile_synergy = bonus_row
	_bonus_host = bonus_row

	var sep := VSeparator.new()
	sep.custom_minimum_size = Vector2(2, 88 if not _dense else 72)
	sep.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(sep)

	## One line per job: cropped portrait, formal name, count. All five jobs, 0 when absent.
	var roster := VBoxContainer.new()
	roster.name = "JobRoster"
	roster.add_theme_constant_override("separation", 1)
	roster.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(roster)
	_job_rows.clear()
	for job in JOB_ROSTER:
		roster.add_child(_make_job_count_row(str(job)))

	_tile_jobs_value = null
	_comp_jobs_host = null
	_comp_label = null
	return row


func _make_job_count_row(job: String) -> Control:
	## Per-job icon is the existing portrait crop (portrait_*.png atlas), not the jobs shield sheet.
	var line := HBoxContainer.new()
	line.name = "JobRow_%s" % job
	line.add_theme_constant_override("separation", 4 if not _dense else 3)
	line.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var icon_sz := 16.0 if not _dense else 13.0
	var ir := TextureRect.new()
	ir.texture = _card_portrait_for(job)
	ir.custom_minimum_size = Vector2(icon_sz, icon_sz)
	ir.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	ir.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	ir.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	ir.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	line.add_child(ir)
	var name_l := UIStyle.label(UIStyle.job_name(job), 11 if not _dense else 9, _job_badge_color(job))
	name_l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	name_l.clip_text = true
	name_l.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	name_l.custom_minimum_size = Vector2(42 if not _dense else 32, 0)
	line.add_child(name_l)
	var num := UIStyle.label("0", 12 if not _dense else 10, METAL_GOLD_BRIGHT)
	num.name = "JobCount"
	num.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	num.custom_minimum_size = Vector2(12, 0)
	line.add_child(num)
	_job_rows[job] = {"icon": ir, "name": name_l, "count": num}
	return line


func _update_summary_labels() -> void:
	## Live headcount, draft average level, party CP / composition bonus, per-job counts.
	var max_n: int = int(GameState.GUILD_PARTY_MAX.get(party_kind, 5))
	var jobs := {}
	var sum_lv := 0
	for mid in _draft_ids:
		var m := GameState.get_member_by_id(str(mid))
		var j := str(m.get("job", ""))
		if j != "":
			jobs[j] = int(jobs.get(j, 0)) + 1
		sum_lv += int(m.get("level", 1))
	if _tile_party_value:
		_tile_party_value.text = "%d/%d" % [_draft_ids.size(), max_n]
	if _count_label and _count_label != _tile_party_value:
		_count_label.text = "%d/%d" % [_draft_ids.size(), max_n]
	if _tile_avg_value:
		if _draft_ids.is_empty():
			_tile_avg_value.text = "—"
		else:
			_tile_avg_value.text = "Lv.%d" % int(round(float(sum_lv) / float(_draft_ids.size())))
	var pwr: Dictionary = GameState.compute_party_combat_power(_draft_ids)
	var party_cp: int = int(pwr.get("party_cp", 0))
	var sum_cp: int = int(pwr.get("sum_cp", 0))
	var bonus_frac: float = float(pwr.get("bonus_frac", 0.0))
	if _tile_cp_value:
		_tile_cp_value.text = "파티 CP %s" % GameState.format_combat_power(party_cp)
	if _tile_cp_sum:
		_tile_cp_sum.text = "합계 %s" % GameState.format_combat_power(sum_cp)
	if _tile_cp_bonus:
		var PartyPowerCalculatorScript = preload("res://scripts/combat/party_power_calculator.gd")
		_tile_cp_bonus.text = PartyPowerCalculatorScript.format_bonus_percent(bonus_frac) if bonus_frac > 0.0 else "+0%"
		_tile_cp_bonus.add_theme_color_override("font_color", METAL_GOLD_BRIGHT if bonus_frac > 0.0 else INK_DIM)
	if _tile_synergy and is_instance_valid(_tile_synergy):
		_tile_synergy.visible = true
	if _bonus_host and is_instance_valid(_bonus_host):
		_bonus_host.visible = true
	for job in JOB_ROSTER:
		var row := _job_rows.get(job, {}) as Dictionary
		if row.is_empty():
			continue
		var n: int = int(jobs.get(job, 0))
		var num := row.get("count") as Label
		var name_l := row.get("name") as Label
		var icon := row.get("icon") as CanvasItem
		if num:
			num.text = str(n)
			num.add_theme_color_override("font_color", METAL_GOLD_BRIGHT if n > 0 else INK_DIM)
		if name_l:
			name_l.add_theme_color_override("font_color", _job_badge_color(job) if n > 0 else INK_DIM)
		if icon:
			icon.modulate = Color(1, 1, 1, 1) if n > 0 else Color(1, 1, 1, 0.38)


func _style_filter_buttons() -> void:
	for job in _filter_buttons.keys():
		var b: Button = _filter_buttons[job]
		if not is_instance_valid(b):
			continue
		if str(job) == _filter_job:
			b.add_theme_stylebox_override("normal", UIStyle.button_pressed())
		else:
			_apply_metal_button(b)


func _style_kind_buttons() -> void:
	for kind in _kind_buttons.keys():
		var b: Button = _kind_buttons[kind]
		if not is_instance_valid(b):
			continue
		if str(kind) == party_kind:
			b.add_theme_stylebox_override("normal", UIStyle.button_pressed())
		else:
			_apply_metal_button(b)


## Content crops for 96×96 portraits (measured; trims empty margin without inventing art).
const PORTRAIT_CROP := {
	"lord": Rect2(0, 0, 65, 93),
	"tank": Rect2(0, 7, 96, 87),
	"dps": Rect2(0, 2, 96, 88),
	"healer": Rect2(0, 4, 96, 91),
	"mage": Rect2(0, 0, 96, 93),
}


func _card_portrait_for(job: String) -> Texture2D:
	## Square portraits only — combat_00 sheets have huge empty margins and look tiny in cards.
	var path := "res://assets/sprites/characters/portrait_%s.png" % job
	var base := _tex(path)
	if base == null:
		base = _tex("res://assets/sprites/characters/portrait_lord.png")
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


func _portrait_for(job: String) -> Texture2D:
	## Same art family as namecards/detail (consistent character identity).
	return _card_portrait_for(job)
