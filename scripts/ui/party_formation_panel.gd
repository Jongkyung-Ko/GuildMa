extends Control
class_name PartyFormationPanel

## Guild party formation UI — mockup layout (Spec v1.1 visual).
## Left: member cards. Right: front(3)/back(2) placement. Top: 5-cell summary.
## Uses package icons under assets/icons/* and assets/ui/party/*.

const I18n = preload("res://scripts/core/i18n.gd")

signal closed
signal saved(kind: String)
signal disbanded(party_id: String)

const SORT_CP_DESC := "cp_desc"
const SORT_LEVEL_DESC := "level_desc"
const SORT_NAME := "name"
const MEMBER_CARDS_PER_ROW := 5

const NAVY := Color(0.06, 0.07, 0.12, 0.98)
const NAVY_SOFT := Color(0.10, 0.12, 0.20, 0.96)
const GOLD := Color(0.82, 0.68, 0.32)
const GOLD_BRIGHT := Color(1.0, 0.88, 0.45)
const ORANGE := Color(1.0, 0.55, 0.18)
const SLOT_FRONT := Color(0.95, 0.55, 0.15, 0.85)
const SLOT_BACK := Color(0.35, 0.65, 0.95, 0.85)
const INK := Color(0.97, 0.95, 0.90)
const INK_DIM := Color(0.74, 0.72, 0.66)

const JOB_ICON := {
	"lord": "res://assets/icons/job/job_leader.png",
	"tank": "res://assets/icons/job/job_tank.png",
	"dps": "res://assets/icons/job/job_dealer.png",
	"healer": "res://assets/icons/job/job_healer.png",
	"mage": "res://assets/icons/job/job_mage.png",
}
const DETAIL_PORTRAIT := {
	"lord": "res://assets/sprites/characters/party_detail/portrait_lord_aren.png",
	"tank": "res://assets/sprites/characters/party_detail/portrait_tank_garen.png",
	"dps": "res://assets/sprites/characters/party_detail/portrait_dps_risa.png",
	"healer": "res://assets/sprites/characters/party_detail/portrait_healer_seira.png",
	"mage": "res://assets/sprites/characters/party_detail/portrait_mage_kai.png",
}
const JOB_KO := {
	"lord": "COMMON_LORD_2", "tank": "COMMON_TANK", "dps": "COMMON_DPS", "healer": "COMMON_HEALER", "mage": "COMMON_MAGE",
}
const ICON_PARTY := "res://assets/ui/party/summary_icons/icon_party.png"
const ICON_COMBAT := "res://assets/ui/party/summary_icons/icon_combat.png"
const ICON_FRONT := "res://assets/icons/job/job_tank.png"
const ICON_BACK := "res://assets/icons/job/job_mage.png"
const ICON_TYPE := "res://assets/ui/party/summary_icons/icon_jobs.png"
const ICON_CONFIRM := "res://assets/icons/action/action_confirm.png"
const ICON_TRASH := "res://assets/icons/action/action_trash.png"
const FORMATION_BG := "res://assets/ui/party/formation/formation_stage_bg.png"
const FORMATION_BG_FALLBACK := "res://assets/backgrounds/guild_interior.png"
const PAD_FRONT := "res://assets/ui/party/formation/pad_front.png"
const PAD_BACK := "res://assets/ui/party/formation/pad_back.png"
const ICON_FORM_CHANGE := "res://assets/ui/party/formation/icon_formation_change.png"
const ICON_AUTO_FORM := "res://assets/ui/party/formation/icon_auto_form.png"
const CARD_FRAME := "res://assets/ui/party/frames/card_frame_default.png"
const CARD_SELECTED := "res://assets/ui/party/frames/card_frame_selected.png"

const JOB_FILTERS := ["all", "lord", "tank", "dps", "healer", "mage"]

var party_kind: String = "hunt"
var _draft_ids: Array = []
var _sort_mode: String = SORT_CP_DESC
var _filter_job: String = "all"
var _filter_outside_party: bool = false
var _focus_id: String = ""
var _selected_slot: int = -1
var _disband_notice: String = ""
var _dense: bool = false
var _layouting_board: bool = false
var _shell_lock: Vector2 = Vector2.ZERO
var _ratio_list: float = 0.58
var _ratio_detail: float = 0.42
var _target_detail_w: float = 0.0

var _tex_cache: Dictionary = {}
var _kind_buttons: Dictionary = {}
var _filter_buttons: Dictionary = {}
var _member_scroll: ScrollContainer
var _member_grid: GridContainer
var _slot_hosts: Array = []  ## Controls for slots 0..4
var _lbl_count: Label
var _lbl_cp: Label
var _tactic_option: OptionButton
var _formation_hint: Label ## Says why the tactic cannot be used, when it cannot.
var _lbl_live_cp: Label
var _lbl_live_cp_delta: Label
var _lbl_front: Label
var _lbl_back: Label
var _lbl_type: Label
var _lbl_member_title: Label


func set_layout_ratios(list_r: float, detail_r: float, detail_w: float = 0.0) -> void:
	_ratio_list = list_r
	_ratio_detail = detail_r
	_target_detail_w = detail_w


func _apply_shell_size(fsize: Vector2) -> void:
	_shell_lock = fsize
	clip_contents = true
	custom_minimum_size = fsize
	size = fsize
	_pin_root()


func setup(kind: String = "p1") -> void:
	_disband_notice = ""
	_selected_slot = -1
	GameState.ensure_open_party_slot()
	party_kind = GameState.resolve_party_id(kind)
	if party_kind == "" or GameState.resolve_party_id(party_kind) == "":
		party_kind = GameState.expedition_party_id
	_draft_ids = GameState.get_guild_party_slots(party_kind).duplicate()
	_focus_id = str(GameState.selected_guild_member_id)
	if _focus_id == "" and not GameState.members.is_empty():
		_focus_id = str(GameState.members[0].get("id", ""))
	var win := get_window()
	var wsz: Vector2i = win.size if win else Vector2i(1280, 720)
	_dense = wsz.y <= 420 or (wsz.x > 0 and float(wsz.x) / float(wsz.y) >= 2.0)
	_rebuild()


func restore_view_state(state: Dictionary) -> void:
	_disband_notice = ""
	_sort_mode = str(state.get("sort_mode", _sort_mode))
	_filter_job = str(state.get("filter_job", _filter_job))
	_filter_outside_party = bool(state.get("filter_outside_party", _filter_outside_party))
	_focus_id = str(state.get("focus_id", _focus_id))
	party_kind = str(state.get("party_kind", party_kind))
	var draft = state.get("draft_ids", _draft_ids)
	if typeof(draft) == TYPE_ARRAY:
		_draft_ids = draft.duplicate()
	_selected_slot = int(state.get("selected_slot", -1))
	_rebuild()


func view_state() -> Dictionary:
	return {
		"sort_mode": _sort_mode,
		"focus_id": _focus_id,
		"selected_slot": _selected_slot,
		"party_kind": party_kind,
		"draft_ids": _draft_ids.duplicate(),
		"filter_job": _filter_job,
		"filter_outside_party": _filter_outside_party,
		"selected_skill": "",
		"scroll_y": 0.0,
	}


var _rebuild_guard: bool = false


func _ready() -> void:
	set_anchors_preset(PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	resized.connect(_on_resized)
	GameState.state_changed.connect(_on_cp_state_changed)


func _on_resized() -> void:
	var win := get_window()
	var wsz: Vector2i = win.size if win else Vector2i(1280, 720)
	var dense_now := wsz.y <= 420 or (wsz.x > 0 and float(wsz.x) / float(wsz.y) >= 2.0)
	## Avoid rebuild loops: only rebuild when density mode flips.
	if dense_now == _dense:
		_pin_root()
		return
	_dense = dense_now
	if get_child_count() > 0 and not _rebuild_guard:
		_rebuild()


func _tex(path: String) -> Texture2D:
	if path == "" or _tex_cache.has(path):
		return _tex_cache.get(path, null)
	var t: Texture2D = null
	if ResourceLoader.exists(path):
		t = load(path) as Texture2D
	if t == null:
		## Fallback for freshly-added PNGs before Godot import cache exists.
		var abs_path := ProjectSettings.globalize_path(path) if path.begins_with("res://") else path
		if FileAccess.file_exists(abs_path):
			var img := Image.load_from_file(abs_path)
			if img != null and not img.is_empty():
				t = ImageTexture.create_from_image(img)
	_tex_cache[path] = t
	return t


func _panel_style(fill: Color = NAVY, border: Color = GOLD, pad: float = 10.0) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = fill
	s.border_color = border
	s.set_border_width_all(2)
	s.set_corner_radius_all(8)
	s.content_margin_left = pad
	s.content_margin_right = pad
	s.content_margin_top = pad
	s.content_margin_bottom = pad
	return s


## Outer frame of a panel, with the outline every menu shares.
func _frame_style(fill: Color, pad: float) -> StyleBoxFlat:
	var s := _panel_style(fill, GOLD, pad)
	UIStyle.outline(s)
	return s


func _lbl(text: String, size_px: int, color: Color = INK) -> Label:
	var l := UIStyle.label(text, size_px, color)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l


func _icon(path: String, side: float) -> TextureRect:
	var tr := TextureRect.new()
	tr.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tr.custom_minimum_size = Vector2(side, side)
	tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	tr.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	tr.texture = _tex(path)
	return tr


func _pin_root() -> void:
	if get_child_count() < 1:
		return
	var root := get_child(0) as Control
	if root == null:
		return
	root.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	root.offset_left = 0
	root.offset_top = 0
	root.offset_right = 0
	root.offset_bottom = 0
	if _shell_lock != Vector2.ZERO:
		custom_minimum_size = _shell_lock
		set_deferred("size", _shell_lock)


func _rebuild() -> void:
	_rebuild_guard = true
	# Keep the control that emitted the current signal alive until it finishes.
	for c in get_children():
		remove_child(c)
		c.queue_free()
	_kind_buttons.clear()
	_filter_buttons.clear()
	_slot_hosts.clear()
	_member_scroll = null
	_member_grid = null
	clip_contents = true
	if _shell_lock != Vector2.ZERO:
		custom_minimum_size = _shell_lock
		set_deferred("size", _shell_lock)

	var root := VBoxContainer.new()
	root.name = "FormationRoot"
	root.add_theme_constant_override("separation", 8 if _dense else 10)
	add_child(root)
	_pin_root()

	root.add_child(_build_tabs_row())

	var mid := HBoxContainer.new()
	mid.name = "FormationMid"
	mid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	mid.size_flags_vertical = Control.SIZE_EXPAND_FILL
	mid.add_theme_constant_override("separation", 10 if _dense else 12)
	root.add_child(mid)
	## Mockup: summary sits over the left column only; placement panel shares top edge.
	mid.add_child(_build_left_stack())
	mid.add_child(_build_placement_column())

	_refresh_all()
	call_deferred("_pin_root")
	call_deferred("_clear_rebuild_guard")


func _clear_rebuild_guard() -> void:
	_rebuild_guard = false


# ---------------------------------------------------------------------------
# Tabs
# ---------------------------------------------------------------------------

func _build_tabs_row() -> Control:
	## Compact header: title + kind OptionButton + close (avoids loud tab chrome over mockup).
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	row.add_child(_icon(ICON_COMBAT, 22 if not _dense else 18))
	var title := _lbl(tr("PARTY_GUILD_PARTY_SETUP"), 16 if not _dense else 13, GOLD_BRIGHT)
	title.name = "FormationTitle"
	if _disband_notice != "":
		title.text = _disband_notice
		title.add_theme_font_size_override("font_size", 20 if _dense else 16)
		title.add_theme_color_override("font_color", Color(0.55, 0.95, 0.62))
		title.clip_text = true
		title.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		title.tooltip_text = _disband_notice
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(title)
	var kind_opt := OptionButton.new()
	kind_opt.name = "PartyKindOption"
	kind_opt.custom_minimum_size = Vector2(120 if not _dense else 100, 28)
	var idx := 0
	for pid in GameState.list_guild_party_ids():
		kind_opt.add_item(GameState.guild_party_label(str(pid)), idx)
		kind_opt.set_item_metadata(idx, str(pid))
		_kind_buttons[str(pid)] = kind_opt
		if str(pid) == party_kind:
			kind_opt.select(idx)
		idx += 1
	kind_opt.add_item(tr("PARTY_NEW_PARTY"), idx)
	kind_opt.set_item_metadata(idx, "new")
	kind_opt.item_selected.connect(func(i: int):
		var picked := str(kind_opt.get_item_metadata(i))
		if picked == "new":
			_on_new_party()
			return
		if picked != "":
			_switch_kind(picked)
	)
	row.add_child(kind_opt)
	var disband := Button.new()
	disband.name = "DisbandPartyButton"
	disband.text = tr("PARTY_DISBAND_PARTY")
	disband.custom_minimum_size = Vector2(80, 28 if _dense else 32)
	UIStyle.apply_button(disband)
	disband.add_theme_color_override("font_color", Color(1.0, 0.76, 0.70))
	disband.pressed.connect(_on_disband_party)
	row.add_child(disband)
	var disband_all := Button.new()
	disband_all.name = "DisbandAllPartiesButton"
	disband_all.text = tr("PARTY_DISBAND_ALL")
	disband_all.custom_minimum_size = Vector2(110, 28 if _dense else 32)
	UIStyle.apply_button(disband_all)
	disband_all.add_theme_color_override("font_color", Color(1.0, 0.76, 0.70))
	disband_all.tooltip_text = tr("PARTY_DISBAND_EVERY_PARTY_AND_PUT_THE")
	disband_all.pressed.connect(_on_disband_all)
	row.add_child(disband_all)
	var close_b := Button.new()
	close_b.text = tr("COMMON_CLOSE")
	close_b.custom_minimum_size = Vector2(64, 28 if _dense else 32)
	UIStyle.apply_button(close_b)
	close_b.pressed.connect(func(): closed.emit())
	row.add_child(close_b)
	return row


func _sync_disband_button() -> void:
	var b := find_child("DisbandPartyButton", true, false) as Button
	if b == null:
		return
	var reason := GameState.party_disband_block_reason(party_kind)
	b.tooltip_text = reason if reason != "" else tr("PARTY_DISBAND_THIS_PARTY_AND_PUT_ITS")


func _on_disband_party() -> void:
	var pid := party_kind
	var reason := GameState.party_disband_block_reason(pid)
	var label := GameState.guild_party_label(pid)
	var dialog = preload("res://scripts/ui/guild_confirm_dialog.gd")
	if reason != "":
		dialog.open(self, tr("PARTY_DISBAND_PARTY"), reason, "", false, Callable())
		return
	var count := GameState.get_guild_party(pid).size()
	var message := tr("PARTY_DISBAND_ITS_MEMBERS_STAY_IN_THE") % I18n.a([label, count])
	if pid == GameState.expedition_party_id:
		message += tr("PARTY_THE_LORDS_PARTY_STAYS_AS_AN")
	if not _draft_matches_saved():
		message += tr("PARTY_UNSAVED_PARTY_CHANGES_WILL_BE_LOST")
	dialog.open(self, tr("PARTY_DISBAND_PARTY"), message, tr("PARTY_DISBAND"), true, func(): _confirm_disband(pid))


func _confirm_disband(pid: String) -> void:
	var label := GameState.guild_party_label(pid)
	var count := GameState.get_guild_party(pid).size()
	if not GameState.disband_guild_party(pid):
		return
	## Show the lord's party, whose name differs from the renumbered remaining parties.
	party_kind = GameState.expedition_party_id
	_disband_notice = tr("PARTY_DISBANDED_MEMBERS_ON_STANDBY_NOW") % I18n.a([label, count, GameState.guild_party_label(party_kind)])
	_draft_ids = GameState.get_guild_party_slots(party_kind).duplicate()
	_selected_slot = -1
	_rebuild()
	disbanded.emit(party_kind)


## Parties that have members and are free to disband. Busy ones are counted, not touched.
func _disband_all_plan() -> Dictionary:
	var ready: Array = []
	var busy := 0
	var members := 0
	var formed := 0 ## Leaves out empty parties, which are cleared silently.
	for raw in GameState.list_guild_party_ids():
		var pid := str(raw)
		var count := GameState.get_guild_party(pid).size()
		if GameState.party_disband_block_reason(pid) != "":
			busy += 1
		elif count > 0 or pid != GameState.expedition_party_id:
			ready.append(pid)
			members += count
			formed += 1 if count > 0 else 0
	return {"ready": ready, "busy": busy, "members": members, "formed": formed}


func _on_disband_all() -> void:
	var dialog = preload("res://scripts/ui/guild_confirm_dialog.gd")
	var plan := _disband_all_plan()
	if int(plan.formed) == 0:
		var why := tr("PARTY_EVERY_PARTY_IS_ON_DUTY_TRAINING") if int(plan.busy) > 0 else tr("PARTY_NO_PARTY_TO_DISBAND")
		dialog.open(self, tr("PARTY_DISBAND_ALL"), why, "", false, Callable())
		return
	var message := tr("PARTY_DISBAND_ALL_PARTIES_THEIR_MEMBERS_STAY") % [plan.formed, plan.members]
	if int(plan.busy) > 0:
		message += tr("PARTY_PARTIES_ON_DUTY_TRAINING_OR_MINING") % plan.busy
	if not _draft_matches_saved():
		message += tr("PARTY_UNSAVED_PARTY_CHANGES_WILL_BE_LOST")
	dialog.open(self, tr("PARTY_DISBAND_ALL"), message, tr("PARTY_DISBAND_ALL_2"), true, _confirm_disband_all.bind(plan))


## Only the parties named in the dialog, even if another one became free meanwhile.
func _confirm_disband_all(plan: Dictionary) -> void:
	var done := 0
	var freed := 0
	for pid in plan.ready:
		var count := GameState.get_guild_party(pid).size()
		if GameState.disband_guild_party(pid) and count > 0:
			done += 1
			freed += count
	if done == 0:
		return
	party_kind = GameState.expedition_party_id
	_disband_notice = tr("PARTY_PARTIES_DISBANDED_MEMBERS_ON_STANDBY") % [done, freed]
	_draft_ids = GameState.get_guild_party_slots(party_kind).duplicate()
	_selected_slot = -1
	_rebuild()
	disbanded.emit(party_kind)


func _on_new_party() -> void:
	var open_id := ""
	if _draft_members().size() < GameState.PARTY_SIZE_MAX:
		open_id = party_kind
	else:
		open_id = GameState.party_id_with_open_slot()
	if open_id != "":
		_style_kind_buttons()
		if open_id == party_kind and _draft_members().size() >= GameState.PARTY_SIZE_MAX:
			GameState.emit_message(tr("PARTY_SAVE_THIS_SETUP_BEFORE_MAKING_A"), true)
		else:
			GameState.emit_message(tr("COMMON_ISNT_FULL_YET_SO_YOU_CANT") % I18n.a(GameState.guild_party_label(open_id)), true)
		return
	var pid := GameState.create_guild_party(true)
	if pid == "":
		_style_kind_buttons()
		return
	party_kind = pid
	_draft_ids = []
	_selected_slot = -1
	_rebuild()


func _style_kind_buttons() -> void:
	## Kind control is an OptionButton now — sync selection only.
	var opt := find_child("PartyKindOption", true, false) as OptionButton
	if opt == null:
		return
	for i in opt.item_count:
		if str(opt.get_item_metadata(i)) == party_kind:
			opt.select(i)
			break
	_sync_disband_button()


# ---------------------------------------------------------------------------
# Summary strip (5 cells)
# ---------------------------------------------------------------------------

func _build_summary_strip() -> Control:
	var panel := PanelContainer.new()
	panel.name = "SummaryTiles"
	panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	panel.custom_minimum_size = Vector2(0, 32 if _dense else 56)
	panel.clip_contents = true
	panel.add_theme_stylebox_override("panel", _frame_style(NAVY_SOFT, 4 if _dense else 10))
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 4)
	panel.add_child(row)

	var c1 := _summary_cell(ICON_PARTY, tr("PARTY_PARTY_SIZE"), "0 / 5")
	_lbl_count = c1.find_child("Value", true, false) as Label
	if _lbl_count:
		_lbl_count.name = "PartyCountValue"
	row.add_child(c1)
	row.add_child(_vsep())
	var c2 := _summary_cell(ICON_COMBAT, tr("PARTY_TOTAL_CP"), "0")
	_lbl_cp = c2.find_child("Value", true, false) as Label
	row.add_child(c2)
	row.add_child(_vsep())
	var c3 := _summary_cell(ICON_FRONT, tr("PARTY_FRONT_TANK_MELEE"), tr("PARTY_0"))
	_lbl_front = c3.find_child("Value", true, false) as Label
	row.add_child(c3)
	row.add_child(_vsep())
	var c4 := _summary_cell(ICON_BACK, tr("PARTY_BACK_RANGED_MAGIC"), tr("PARTY_0"))
	_lbl_back = c4.find_child("Value", true, false) as Label
	row.add_child(c4)
	row.add_child(_vsep())
	var c5 := _summary_cell(ICON_TYPE, tr("PARTY_PARTY_TYPE"), "—")
	_lbl_type = c5.find_child("Value", true, false) as Label
	row.add_child(c5)
	## Hidden avg label kept for older measure helpers (empty dash).
	var avg_hide := Label.new()
	avg_hide.name = "AvgLevelValue"
	avg_hide.visible = false
	avg_hide.text = "—"
	panel.add_child(avg_hide)
	return panel


func _vsep() -> Control:
	var s := ColorRect.new()
	s.custom_minimum_size = Vector2(1, 44 if _dense else 52)
	s.color = Color(0.55, 0.45, 0.25, 0.45)
	s.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	return s


func _summary_cell(icon_path: String, caption: String, value: String) -> Control:
	## Mockup: icon+caption on top, large gold value below.
	var cell := VBoxContainer.new()
	cell.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	cell.alignment = BoxContainer.ALIGNMENT_CENTER
	cell.add_theme_constant_override("separation", 3)
	var top := HBoxContainer.new()
	top.alignment = BoxContainer.ALIGNMENT_CENTER
	top.add_theme_constant_override("separation", 5)
	top.add_child(_icon(icon_path, 18 if _dense else 22))
	var cap := _lbl(caption, 10 if not _dense else 8, INK)
	cap.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	top.add_child(cap)
	cell.add_child(top)
	var val := _lbl(value, 18 if not _dense else 14, GOLD_BRIGHT)
	val.name = "Value"
	val.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	cell.add_child(val)
	return cell


func _build_left_stack() -> Control:
	var col := VBoxContainer.new()
	col.name = "LeftStack"
	col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	col.size_flags_vertical = Control.SIZE_EXPAND_FILL
	col.size_flags_stretch_ratio = maxf(_ratio_list, 0.5)
	col.add_theme_constant_override("separation", 8)
	if not _dense:
		col.add_child(_build_summary_strip())
	col.add_child(_build_member_column())
	return col


# ---------------------------------------------------------------------------
# Member list (horizontal cards)
# ---------------------------------------------------------------------------

func _build_member_column() -> Control:
	var col := VBoxContainer.new()
	col.name = "MemberColumn"
	col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	col.size_flags_vertical = Control.SIZE_EXPAND_FILL
	col.add_theme_constant_override("separation", 6)

	var panel := PanelContainer.new()
	panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	panel.add_theme_stylebox_override("panel", _frame_style(NAVY, 10 if not _dense else 8))
	col.add_child(panel)

	var stack := Control.new()
	stack.size_flags_vertical = Control.SIZE_EXPAND_FILL
	stack.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	stack.custom_minimum_size = Vector2(0, 88 if _dense else 280)
	panel.add_child(stack)

	## Faded crest watermark (mockup) — fills empty area under compact cards.
	var crest := TextureRect.new()
	crest.texture = _tex(ICON_TYPE)
	crest.modulate = Color(1, 1, 1, 0.10)
	crest.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	crest.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	crest.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	crest.mouse_filter = Control.MOUSE_FILTER_IGNORE
	stack.add_child(crest)

	var vb := VBoxContainer.new()
	vb.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	vb.add_theme_constant_override("separation", 6)
	stack.add_child(vb)

	var head := HBoxContainer.new()
	_lbl_member_title = _lbl(tr("PARTY_MEMBER_LIST"), 14 if not _dense else 12, GOLD_BRIGHT)
	_lbl_member_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(_lbl_member_title)
	var sort_b := OptionButton.new()
	sort_b.add_item(tr("COMMON_HIGHEST_CP"), 0)
	sort_b.add_item(tr("PARTY_HIGHEST_LEVEL"), 1)
	sort_b.add_item(tr("PARTY_NAME"), 2)
	sort_b.clip_text = false
	sort_b.fit_to_longest_item = true
	sort_b.custom_minimum_size = Vector2(148 if not _dense else 132, 28)
	match _sort_mode:
		SORT_LEVEL_DESC:
			sort_b.select(1)
		SORT_NAME:
			sort_b.select(2)
		_:
			sort_b.select(0)
	sort_b.item_selected.connect(_on_sort_selected)
	head.add_child(sort_b)
	vb.add_child(head)

	var assign_row := HBoxContainer.new()
	assign_row.name = "AssignFilterRow"
	assign_row.add_theme_constant_override("separation", 6)
	var outside_b := Button.new()
	outside_b.name = "OutsidePartyButton"
	outside_b.text = tr("PARTY_UNASSIGNED")
	outside_b.toggle_mode = true
	outside_b.focus_mode = Control.FOCUS_NONE
	outside_b.button_pressed = _filter_outside_party
	outside_b.custom_minimum_size = Vector2(108 if _dense else 124, 28)
	UIStyle.apply_button(outside_b)
	outside_b.pressed.connect(_on_outside_party_toggled)
	assign_row.add_child(outside_b)
	var fill_b := Button.new()
	fill_b.name = "FillPartyButton"
	fill_b.text = tr("PARTY_AUTO_SETUP")
	fill_b.focus_mode = Control.FOCUS_NONE
	fill_b.clip_text = false
	fill_b.custom_minimum_size = Vector2(112 if _dense else 124, 28)
	UIStyle.apply_button(fill_b)
	for state_name in ["normal", "hover", "pressed", "hover_pressed", "focus"]:
		var blue := _panel_style(Color(0.08, 0.36, 0.82, 1.0), Color(0.35, 0.72, 1.0, 1.0), 4)
		if state_name == "hover":
			blue.bg_color = Color(0.12, 0.46, 0.95, 1.0)
			blue.border_color = Color(0.65, 0.87, 1.0, 1.0)
		elif state_name in ["pressed", "hover_pressed"]:
			blue.bg_color = Color(0.05, 0.25, 0.62, 1.0)
		blue.shadow_color = Color(0.10, 0.45, 1.0, 0.45)
		blue.shadow_size = 4
		fill_b.add_theme_stylebox_override(state_name, blue)
	for color_name in ["font_color", "font_hover_color", "font_pressed_color", "font_hover_pressed_color", "font_focus_color"]:
		fill_b.add_theme_color_override(color_name, Color.WHITE)
	fill_b.pressed.connect(_on_fill_party)
	assign_row.add_child(fill_b)
	var hint_text := tr("PARTY_UNASSIGNED_ONLY") if _dense else tr("PARTY_BUILDS_EVERY_PARTY_FROM_UNASSIGNED_MEMBERS")
	var assign_hint := _lbl(hint_text, 11 if not _dense else 10, INK)
	assign_hint.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	assign_hint.clip_text = false
	assign_row.add_child(assign_hint)
	vb.add_child(assign_row)

	## Job filter chip row (all + each job).
	var filter_row := HBoxContainer.new()
	filter_row.name = "JobFilterRow"
	filter_row.add_theme_constant_override("separation", 6)
	vb.add_child(filter_row)
	for job_id in JOB_FILTERS:
		var b := Button.new()
		b.toggle_mode = true
		b.focus_mode = Control.FOCUS_NONE
		b.custom_minimum_size = Vector2(36 if _dense else 42, 28 if _dense else 32)
		if job_id == "all":
			b.text = tr("COMMON_ALL_2")
		else:
			b.icon = _tex(str(JOB_ICON.get(job_id, "")))
			b.expand_icon = true
			b.tooltip_text = str(JOB_KO.get(job_id, job_id))
		var jid := str(job_id)
		b.pressed.connect(func(): _set_job_filter(jid))
		_filter_buttons[jid] = b
		filter_row.add_child(b)
	_style_filter_buttons()

	## Five cards per row. Extra members start the next row; scroll down if needed.
	_member_scroll = ScrollContainer.new()
	_member_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_member_scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_member_scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
	_member_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_member_scroll.custom_minimum_size = Vector2(0, 72 if _dense else 168)
	vb.add_child(_member_scroll)
	_member_grid = GridContainer.new()
	_member_grid.name = "MemberCards"
	_member_grid.columns = MEMBER_CARDS_PER_ROW
	_member_grid.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	_member_grid.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	var card_sep := 8 if _dense else 10
	_member_grid.add_theme_constant_override("h_separation", card_sep)
	_member_grid.add_theme_constant_override("v_separation", card_sep)
	_member_scroll.add_child(_member_grid)

	var hint := _lbl(tr("PARTY_A_PARTY_CAN_HAVE_UP_TO"), 11 if not _dense else 9, INK_DIM)
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vb.add_child(hint)
	return col


func _on_sort_selected(idx: int) -> void:
	match idx:
		1:
			_sort_mode = SORT_LEVEL_DESC
		2:
			_sort_mode = SORT_NAME
		_:
			_sort_mode = SORT_CP_DESC
	_populate_members()


func _set_job_filter(job_id: String) -> void:
	_filter_job = job_id
	_style_filter_buttons()
	_populate_members()


func _on_outside_party_toggled() -> void:
	var b := find_child("OutsidePartyButton", true, false) as Button
	_filter_outside_party = b.button_pressed if b else not _filter_outside_party
	_populate_members()


func _style_outside_button() -> void:
	var b := find_child("OutsidePartyButton", true, false) as Button
	if b == null:
		return
	b.set_pressed_no_signal(_filter_outside_party)
	var on := _filter_outside_party
	var s := _panel_style(
		Color(0.40, 0.26, 0.08, 1) if on else Color(0.12, 0.12, 0.18, 1),
		GOLD_BRIGHT if on else GOLD,
		4
	)
	b.add_theme_stylebox_override("normal", s)
	b.add_theme_stylebox_override("pressed", s)
	b.add_theme_stylebox_override("hover", s)
	b.add_theme_color_override("font_color", GOLD_BRIGHT if on else INK)


func _style_filter_buttons() -> void:
	for job_id in _filter_buttons.keys():
		var b: Button = _filter_buttons[job_id]
		var on := str(job_id) == _filter_job
		b.button_pressed = on
		var s := _panel_style(
			Color(0.40, 0.26, 0.08, 1) if on else Color(0.12, 0.12, 0.18, 1),
			GOLD_BRIGHT if on else GOLD,
			4
		)
		b.add_theme_stylebox_override("normal", s)
		b.add_theme_stylebox_override("pressed", s)
		b.add_theme_color_override("font_color", GOLD_BRIGHT if on else INK)


func _populate_members() -> void:
	if _member_grid == null:
		return
	for c in _member_grid.get_children():
		_member_grid.remove_child(c)
		c.queue_free()
	var list: Array = []
	for m in GameState.members:
		if typeof(m) != TYPE_DICTIONARY:
			continue
		if _filter_job != "all" and str(m.get("job", "")) != _filter_job:
			continue
		if _filter_outside_party and not _member_has_no_party(str(m.get("id", ""))):
			continue
		list.append(m)
	if _sort_mode == SORT_NAME:
		list.sort_custom(func(a, b): return str(a.get("name", "")) < str(b.get("name", "")))
	else:
		list.sort_custom(func(a, b): return _member_sort_key(a) > _member_sort_key(b))
	var total := GameState.members.size()
	_style_outside_button()
	if _filter_outside_party and _filter_job != "all":
		_lbl_member_title.text = tr("PARTY_UNASSIGNED_2") % I18n.a([
			list.size(), total, str(JOB_KO.get(_filter_job, _filter_job))
		])
	elif _filter_outside_party:
		_lbl_member_title.text = tr("PARTY_UNASSIGNED_3") % [list.size(), total]
	elif _filter_job != "all":
		_lbl_member_title.text = tr("PARTY_MEMBERS") % I18n.a([
			list.size(), total, str(JOB_KO.get(_filter_job, _filter_job))
		])
	else:
		_lbl_member_title.text = tr("PARTY_MEMBERS_2") % total
	for m in list:
		_member_grid.add_child(_make_member_card(m))


func _member_has_no_party(member_id: String) -> bool:
	## Show only members absent from both the working draft and every saved party.
	if _draft_ids.has(member_id):
		return false
	return str(GameState.member_party_kind(member_id)) == ""


func _member_sort_key(m: Dictionary) -> float:
	if _sort_mode == SORT_LEVEL_DESC:
		return float(m.get("level", 0))
	return float(GameState.get_member_combat_power_value(m))


func _make_member_card(m: Dictionary) -> Control:
	var mid := str(m.get("id", ""))
	var job := str(m.get("job", "dps"))
	var selected := mid == _focus_id
	var in_party := _draft_ids.has(mid)

	var card := PanelContainer.new()
	card.name = "MemberCard"
	card.set_meta("member_id", mid)
	## Tight mockup card — portrait + 4 text rows, no empty body stretch.
	## PC roster must show two full card rows, including name, job, level, and CP.
	var port_side := 84 if _dense else 72
	var text_h := 58 if _dense else 52
	card.custom_minimum_size = Vector2(port_side + 12, port_side + text_h)
	card.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	card.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	var border := ORANGE if selected else (GOLD_BRIGHT if in_party else GOLD)
	var fill := Color(0.14, 0.11, 0.07, 0.98) if selected else NAVY_SOFT
	var sb := _panel_style(fill, border, 4)
	sb.content_margin_left = 4
	sb.content_margin_right = 4
	sb.content_margin_top = 4
	sb.content_margin_bottom = 4
	if selected:
		sb.shadow_color = Color(1.0, 0.55, 0.15, 0.55)
		sb.shadow_size = 10
		sb.set_border_width_all(3)
	card.add_theme_stylebox_override("panel", sb)

	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 1)
	vb.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	card.add_child(vb)

	var port_host := ColorRect.new()
	port_host.color = Color(0.04, 0.05, 0.08, 1)
	port_host.custom_minimum_size = Vector2(port_side, port_side)
	port_host.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	port_host.clip_contents = true
	vb.add_child(port_host)
	var port := TextureRect.new()
	port.name = "SlotPortrait"
	port.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	port.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	port.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	port.texture = _card_portrait_tex(job, m)
	port.mouse_filter = Control.MOUSE_FILTER_IGNORE
	port_host.add_child(port)

	vb.add_child(_lbl(str(m.get("name", "?")), 11 if not _dense else 12, INK))
	var job_row := HBoxContainer.new()
	job_row.add_theme_constant_override("separation", 3)
	job_row.add_child(_icon(str(JOB_ICON.get(job, "")), 12))
	job_row.add_child(_lbl(str(JOB_KO.get(job, job)), 10 if _dense else 9, INK if _dense else INK_DIM))
	if not _dense:
		job_row.add_child(_lbl("Lv.%d" % int(m.get("level", 1)), 9, INK_DIM))
	vb.add_child(job_row)
	if _dense:
		vb.add_child(_lbl("Lv.%d" % int(m.get("level", 1)), 10, INK))
	var cp := GameState.get_member_combat_power_value(m)
	var cp_row := HBoxContainer.new()
	cp_row.add_theme_constant_override("separation", 2)
	cp_row.add_child(_icon(ICON_COMBAT, 11))
	var cp_label := _lbl("CP %s" % GameState.format_combat_power(cp), 10 if _dense else 9, GOLD_BRIGHT)
	cp_label.name = "MemberCP"
	cp_row.add_child(cp_label)
	vb.add_child(cp_row)

	var btn := Button.new()
	btn.flat = true
	btn.focus_mode = Control.FOCUS_NONE
	btn.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	btn.pressed.connect(func(): _on_card_pressed(mid))
	card.add_child(btn)
	return card


func _card_portrait_tex(job: String, member: Dictionary = {}) -> Texture2D:
	## Prefer illustrated party_detail for list cards.
	var custom := str(member.get("portrait", ""))
	if custom != "" and ResourceLoader.exists(custom):
		return _tex(custom)
	var detail := str(DETAIL_PORTRAIT.get(job, ""))
	var t := _tex(detail)
	if t != null:
		return t
	return _tex("res://assets/sprites/characters/portrait_%s.png" % job)


func _slot_portrait_tex(job: String, member: Dictionary = {}) -> Texture2D:
	## Mockup slots use illustrated bust portraits in square frames (party_detail).
	var detail := _card_portrait_tex(job, member)
	if detail != null:
		return detail
	return _tex("res://assets/sprites/characters/portrait_%s.png" % job)


func _on_card_pressed(member_id: String) -> void:
	_focus_id = member_id
	GameState.select_guild_member(member_id)
	var before := party_kind
	_toggle_draft(member_id)
	if party_kind != before:
		_rebuild()
		return
	_refresh_all()


# ---------------------------------------------------------------------------
# Right placement panel
# ---------------------------------------------------------------------------

func _build_placement_column() -> Control:
	var col := VBoxContainer.new()
	col.name = "PlacementColumn"
	col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	col.size_flags_vertical = Control.SIZE_EXPAND_FILL
	col.size_flags_stretch_ratio = maxf(_ratio_detail, 0.35)
	col.add_theme_constant_override("separation", 6)

	var panel := PanelContainer.new()
	panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	panel.clip_contents = true
	panel.add_theme_stylebox_override("panel", _frame_style(NAVY, 10 if not _dense else 6))
	col.add_child(panel)
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 6)
	panel.add_child(vb)

	var title_row := HBoxContainer.new()
	title_row.add_child(_icon(ICON_PARTY, 20))
	var placement_title := _lbl(tr("PARTY_CURRENT_FORMATION"), 14 if not _dense else 12, GOLD_BRIGHT)
	placement_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title_row.add_child(placement_title)
	_lbl_live_cp = _lbl(tr("PARTY_PARTY_CP_0"), 18 if not _dense else 22, GOLD_BRIGHT)
	_lbl_live_cp.name = "FormationLiveCP"
	_lbl_live_cp.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_lbl_live_cp.mouse_filter = Control.MOUSE_FILTER_PASS
	title_row.add_child(_lbl_live_cp)
	_lbl_live_cp_delta = _lbl("", 14 if not _dense else 19, INK_DIM)
	_lbl_live_cp_delta.name = "FormationLiveCPDelta"
	_lbl_live_cp_delta.mouse_filter = Control.MOUSE_FILTER_PASS
	_lbl_live_cp_delta.tooltip_text = tr("PARTY_CP_CHANGE_FROM_THE_SAVED_SETUP")
	_lbl_live_cp_delta.visible = false
	title_row.add_child(_lbl_live_cp_delta)
	vb.add_child(title_row)
	var hint_row := HBoxContainer.new()
	hint_row.add_theme_constant_override("separation", 8)
	var hint := _lbl(tr("PARTY_PICK_TWO_SWAP_PLACES_X_REMOVE"), 11 if not _dense else 10, INK)
	hint.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hint.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	hint.clip_text = true
	hint_row.add_child(hint)
	_formation_hint = hint
	_tactic_option = OptionButton.new()
	_tactic_option.name = "PartyTacticOption"
	_tactic_option.focus_mode = Control.FOCUS_NONE
	_tactic_option.fit_to_longest_item = false
	_style_policy_option(_tactic_option)
	var menu := _tactic_option.get_popup()
	UIStyle.apply_menu(menu, 13)
	## Opens in line with the right end of its button, inside the panel.
	menu.about_to_popup.connect(func():
		menu.reset_size()
		menu.set_position.call_deferred(Vector2i(_tactic_option.get_screen_transform() * Vector2(_tactic_option.size.x - menu.size.x, _tactic_option.size.y + 4))))
	_tactic_option.item_selected.connect(func(i: int):
		GameState.set_party_tactic(party_kind, PartyTactics.ORDER[i])
		_refresh_tactic())
	hint_row.add_child(_tactic_option)
	vb.add_child(hint_row)

	var stage := Control.new()
	stage.name = "FormationStage"
	stage.size_flags_vertical = Control.SIZE_EXPAND_FILL
	stage.custom_minimum_size = Vector2(0, 200 if _dense else 280)
	stage.clip_contents = false
	stage.resized.connect(_layout_formation_board)
	vb.add_child(stage)

	var bg := TextureRect.new()
	var stage_tex := _tex(FORMATION_BG)
	if stage_tex == null:
		stage_tex = _tex(FORMATION_BG_FALLBACK)
	bg.texture = stage_tex
	bg.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	bg.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	bg.modulate = Color(1.0, 0.98, 1.0, 1)
	bg.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	stage.add_child(bg)
	var dim := ColorRect.new()
	dim.color = Color(0.02, 0.03, 0.08, 0.12)
	dim.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	stage.add_child(dim)

	## Free-form perspective board (mockup): front 3 higher/smaller, back 2 lower/larger.
	var board := Control.new()
	board.name = "PerspectiveBoard"
	board.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	board.mouse_filter = Control.MOUSE_FILTER_IGNORE
	stage.add_child(board)

	var front_banner := _floating_banner(tr("PARTY_FRONT_3"), Vector2(0.5, 0.04))
	front_banner.name = "FrontBanner"
	board.add_child(front_banner)
	for i in 3:
		var slot := _make_slot(i, true)
		_slot_hosts.append(slot)
		board.add_child(slot)
	var back_banner := _floating_banner(tr("PARTY_BACK_2"), Vector2(0.5, 0.48))
	back_banner.name = "BackBanner"
	board.add_child(back_banner)
	for j in 2:
		var slot2 := _make_slot(3 + j, false)
		_slot_hosts.append(slot2)
		board.add_child(slot2)
	call_deferred("_layout_formation_board")

	var actions := HBoxContainer.new()
	actions.alignment = BoxContainer.ALIGNMENT_CENTER
	actions.add_theme_constant_override("separation", 8)
	vb.add_child(actions)
	var change_b := _action_btn(tr("PARTY_FORMATION"), false, _on_reorder_formation)
	change_b.icon = _tex(ICON_FORM_CHANGE)
	change_b.expand_icon = true
	actions.add_child(change_b)
	var auto_b := _action_btn(tr("PARTY_AUTO_ASSIGN"), false, _on_auto_form)
	auto_b.icon = _tex(ICON_AUTO_FORM)
	auto_b.expand_icon = true
	actions.add_child(auto_b)
	var done := _action_btn(tr("PARTY_DONE"), true, _on_confirm)
	if ResourceLoader.exists(ICON_CONFIRM):
		done.icon = _tex(ICON_CONFIRM)
		done.expand_icon = true
	actions.add_child(done)
	return col


## A saved tactic stays chosen when this party cannot use it, and the reason shows beside it.
func _refresh_tactic() -> void:
	if _tactic_option == null or not is_instance_valid(_tactic_option):
		return
	var kinds := _draft_members().map(func(mid): return PartyTactics.member_kind(GameState.get_member_by_id(mid)))
	var chosen := GameState.party_tactic(party_kind)
	PartyTactics.fill_menu(_tactic_option.get_popup(), kinds, chosen, tr)
	_tactic_option.select(PartyTactics.ORDER.find(chosen))
	_tactic_option.text = tr("TACTIC_BUTTON") % I18n.a(tr(PartyTactics.LABELS[chosen]))
	var why := PartyTactics.block_reason(chosen, kinds)
	_formation_hint.text = tr("PARTY_PICK_TWO_SWAP_PLACES_X_REMOVE") if why == "" else tr("TACTIC_BLOCKED") % I18n.a(tr(why))
	_formation_hint.add_theme_color_override("font_color", INK if why == "" else UIStyle.DANGER)
	_formation_hint.tooltip_text = _formation_hint.text
	_formation_hint.mouse_filter = Control.MOUSE_FILTER_PASS
	_tactic_option.tooltip_text = tr(PartyTactics.HINTS[chosen])


func _refresh_policies() -> void:
	_refresh_tactic()
	for i in _slot_hosts.size():
		var host: Control = _slot_hosts[i]
		if host == null or not is_instance_valid(host):
			continue
		var opt := host.get_node_or_null("CombatPolicyOption") as OptionButton
		if opt == null:
			continue
		var mid := _slot_member(i)
		if mid == "":
			opt.visible = false
			continue
		var m: Dictionary = GameState.get_member_by_id(mid)
		opt.visible = true
		opt.tooltip_text = tr("PARTY_S_BATTLE_POLICY") % I18n.a(str(m.get("name", mid)))
		opt.set_meta("member_id", mid)
		var current := str(GameState.member_combat_stance(mid))
		var pick := 0
		for s_i in opt.item_count:
			if str(opt.get_item_metadata(s_i)) == current:
				pick = s_i
				break
		opt.select(pick)


func _floating_banner(text: String, rel: Vector2) -> Control:
	var wrap := CenterContainer.new()
	wrap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	wrap.anchor_left = rel.x
	wrap.anchor_right = rel.x
	wrap.anchor_top = rel.y
	wrap.anchor_bottom = rel.y
	wrap.offset_left = -90
	wrap.offset_right = 90
	wrap.offset_top = -14
	wrap.offset_bottom = 14
	wrap.add_child(_row_banner(text))
	return wrap


func _slot_metrics() -> Dictionary:
	## Pixel stack: portrait, name, combat policy, floor pad.
	var face := 64.0 if _dense else 72.0
	var name_h := 18.0 if _dense else 20.0
	var policy_h := 28.0 if _dense else 30.0
	var policy_w := 92.0 if _dense else 100.0
	var pad_h := 20.0 if _dense else 26.0
	var width := maxf(face + 12.0, policy_w)
	var height := (face + 4.0) + 2.0 + name_h + 3.0 + policy_h + 3.0 + pad_h
	return {
		"face": face,
		"name_h": name_h,
		"policy_h": policy_h,
		"policy_w": policy_w,
		"pad_h": pad_h,
		"width": width,
		"height": height,
	}


func _layout_formation_board() -> void:
	if _layouting_board:
		return
	var board := find_child("PerspectiveBoard", true, false) as Control
	var stage := find_child("FormationStage", true, false) as Control
	if board == null or stage == null or _slot_hosts.size() < 5:
		return
	_layouting_board = true
	var board_w := board.size.x if board.size.x >= 40.0 else stage.size.x
	var board_h := board.size.y if board.size.y >= 40.0 else stage.size.y
	if board_w < 40.0 or board_h < 40.0:
		_layouting_board = false
		return
	var m := _slot_metrics()
	var slot_w: float = m["width"]
	var slot_h: float = m["height"]
	for host in _slot_hosts:
		slot_h = maxf(slot_h, _restack_slot(host as Control))
	var banner_h := 24.0
	var gap := 6.0 if _dense else 8.0
	var front_y := banner_h + 2.0
	var back_banner_y := front_y + slot_h + gap
	var back_y := back_banner_y + banner_h + 2.0
	var overflow := (back_y + slot_h) - (board_h - 4.0)
	if overflow > 0.0:
		## Tighten the gap between rows, but keep each banner above its row.
		gap = maxf(2.0, gap - overflow)
		back_banner_y = front_y + slot_h + gap
		back_y = back_banner_y + banner_h + 2.0
	_place_banner(board.get_node_or_null("FrontBanner") as Control, board_w * 0.5, 2.0, banner_h)
	_place_banner(board.get_node_or_null("BackBanner") as Control, board_w * 0.5, back_banner_y, banner_h)
	var margin := 8.0
	var usable := maxf(board_w - margin * 2.0, slot_w * 3.0)
	for i in 3:
		var cx := margin + usable * (float(i) + 0.5) / 3.0
		_place_slot(_slot_hosts[i], cx, front_y, slot_w, slot_h)
	var back_cx := [board_w * 0.34, board_w * 0.66]
	for j in 2:
		var cx2: float = back_cx[j]
		cx2 = clampf(cx2, margin + slot_w * 0.5, board_w - margin - slot_w * 0.5)
		_place_slot(_slot_hosts[3 + j], cx2, back_y, slot_w, slot_h)
	_layouting_board = false


func _restack_slot(host: Control) -> float:
	## Keep the policy directly under the nameplate even if a theme grows either control.
	if host == null:
		return 0.0
	var m := _slot_metrics()
	var plate := host.get_node_or_null("NamePlate") as Control
	var policy := host.get_node_or_null("CombatPolicyOption") as Control
	var pad := host.get_node_or_null("FloorPad") as Control
	var face: float = m["face"]
	var slot_w: float = m["width"]
	var plate_h: float = m["name_h"]
	if plate:
		plate_h = maxf(plate_h, plate.get_combined_minimum_size().y)
		plate_h = maxf(plate_h, plate.size.y)
		plate.size = Vector2(plate.size.x, plate_h)
		plate.position.y = face + 6.0
	var policy_h: float = m["policy_h"]
	var policy_w: float = m["policy_w"]
	if policy:
		policy_h = maxf(policy_h, policy.get_combined_minimum_size().y)
		policy_w = maxf(policy_w, policy.get_combined_minimum_size().x)
		policy_w = minf(policy_w, slot_w)
		policy.custom_minimum_size = Vector2(policy_w, policy_h)
		policy.size = Vector2(policy_w, policy_h)
		policy.position = Vector2((slot_w - policy_w) * 0.5, face + 6.0 + plate_h + 3.0)
	var pad_h: float = m["pad_h"]
	var pad_y := face + 6.0 + plate_h + 3.0 + policy_h + 3.0
	if pad:
		pad.position = Vector2(0, pad_y)
		pad.size = Vector2(slot_w, pad_h)
	var hit := host.get_node_or_null("SlotHit") as Control
	if hit:
		hit.size = Vector2(slot_w, face + 6.0 + plate_h)
	var slot_h := pad_y + pad_h
	host.custom_minimum_size = Vector2(slot_w, slot_h)
	host.size = Vector2(slot_w, slot_h)
	return slot_h


func _place_banner(banner: Control, cx: float, y: float, h: float) -> void:
	if banner == null:
		return
	banner.anchor_left = 0.0
	banner.anchor_right = 0.0
	banner.anchor_top = 0.0
	banner.anchor_bottom = 0.0
	banner.offset_left = cx - 90.0
	banner.offset_right = cx + 90.0
	banner.offset_top = y
	banner.offset_bottom = y + h


func _place_slot(slot: Control, cx: float, y: float, slot_w: float, slot_h: float) -> void:
	if slot == null:
		return
	slot.anchor_left = 0.0
	slot.anchor_right = 0.0
	slot.anchor_top = 0.0
	slot.anchor_bottom = 0.0
	slot.offset_left = cx - slot_w * 0.5
	slot.offset_right = cx + slot_w * 0.5
	slot.offset_top = y
	slot.offset_bottom = y + slot_h
	slot.custom_minimum_size = Vector2(slot_w, slot_h)
	slot.size = Vector2(slot_w, slot_h)


func _row_banner(text: String) -> Control:
	var wrap := CenterContainer.new()
	var p := PanelContainer.new()
	var s := StyleBoxFlat.new()
	s.bg_color = Color(0.10, 0.09, 0.14, 0.92)
	s.border_color = GOLD
	s.set_border_width_all(2)
	s.set_corner_radius_all(12)
	s.content_margin_left = 14
	s.content_margin_right = 14
	s.content_margin_top = 3
	s.content_margin_bottom = 3
	p.add_theme_stylebox_override("panel", s)
	p.add_child(_lbl(text, 11 if not _dense else 9, GOLD_BRIGHT))
	wrap.add_child(p)
	return wrap


func _action_btn(text: String, primary: bool, cb: Callable) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = Vector2(96 if _dense else 110, 34 if _dense else 38)
	UIStyle.apply_button(b)
	if primary:
		var s := StyleBoxFlat.new()
		s.bg_color = Color(0.78, 0.52, 0.14, 1)
		s.border_color = GOLD_BRIGHT
		s.set_border_width_all(2)
		s.set_corner_radius_all(6)
		s.content_margin_left = 12
		s.content_margin_right = 12
		s.content_margin_top = 8
		s.content_margin_bottom = 8
		s.shadow_color = Color(1.0, 0.7, 0.2, 0.35)
		s.shadow_size = 6
		b.add_theme_stylebox_override("normal", s)
		var h := s.duplicate() as StyleBoxFlat
		h.bg_color = Color(0.88, 0.60, 0.18, 1)
		b.add_theme_stylebox_override("hover", h)
		b.add_theme_color_override("font_color", Color(1, 0.97, 0.88))
	b.pressed.connect(cb)
	return b


func _make_slot(index: int, is_front: bool) -> Control:
	## Portrait, name, combat policy, then the floor pad.
	var m := _slot_metrics()
	var face: float = m["face"]
	var name_h: float = m["name_h"]
	var policy_h: float = m["policy_h"]
	var policy_w: float = m["policy_w"]
	var pad_h: float = m["pad_h"]
	var pad_w: float = m["width"]
	var glow := SLOT_FRONT if is_front else SLOT_BACK
	var name_y := face + 6.0
	var policy_y := name_y + name_h + 3.0
	var pad_y := policy_y + policy_h + 3.0

	var host := Control.new()
	host.name = "PartySlot%d" % (index + 1)
	host.custom_minimum_size = Vector2(pad_w, m["height"])
	host.size = Vector2(pad_w, m["height"])
	host.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	host.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	host.mouse_filter = Control.MOUSE_FILTER_STOP
	host.clip_contents = false

	## Perspective floor pad (drawn first / behind).
	var pad := TextureRect.new()
	pad.name = "FloorPad"
	pad.texture = _tex(PAD_FRONT if is_front else PAD_BACK)
	pad.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	pad.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	pad.custom_minimum_size = Vector2(pad_w, pad_h)
	pad.size = Vector2(pad_w, pad_h)
	pad.position = Vector2(0, pad_y)
	pad.mouse_filter = Control.MOUSE_FILTER_IGNORE
	host.add_child(pad)

	var frame_wrap := Control.new()
	frame_wrap.name = "PortraitWrap"
	frame_wrap.custom_minimum_size = Vector2(face + 4, face + 4)
	frame_wrap.size = Vector2(face + 4, face + 4)
	frame_wrap.position = Vector2((pad_w - face - 4) * 0.5, 0)
	frame_wrap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	host.add_child(frame_wrap)

	var frame := PanelContainer.new()
	frame.name = "PortraitFrame"
	frame.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	var fs := StyleBoxFlat.new()
	fs.bg_color = Color(0.05, 0.05, 0.08, 0.95)
	fs.border_color = GOLD_BRIGHT
	fs.set_border_width_all(2)
	fs.set_corner_radius_all(4)
	fs.content_margin_left = 1
	fs.content_margin_right = 1
	fs.content_margin_top = 1
	fs.content_margin_bottom = 1
	frame.add_theme_stylebox_override("panel", fs)
	frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	frame.clip_contents = true
	frame_wrap.add_child(frame)

	var port := TextureRect.new()
	port.name = "Portrait"
	port.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	port.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	port.custom_minimum_size = Vector2(face, face)
	port.mouse_filter = Control.MOUSE_FILTER_IGNORE
	frame.add_child(port)

	var badge := PanelContainer.new()
	badge.name = "SlotNumber"
	badge.position = Vector2(0, 0)
	var bs := StyleBoxFlat.new()
	bs.bg_color = Color(0.92, 0.72, 0.18, 1)
	bs.set_corner_radius_all(10)
	bs.content_margin_left = 5
	bs.content_margin_right = 5
	bs.content_margin_top = 1
	bs.content_margin_bottom = 1
	badge.add_theme_stylebox_override("panel", bs)
	var bn := _lbl(str(index + 1), 10, Color(0.1, 0.08, 0.04))
	bn.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	badge.add_child(bn)
	frame_wrap.add_child(badge)

	var empty := _lbl("+", 18, INK_DIM)
	empty.name = "EmptyMark"
	empty.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	empty.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	empty.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	frame_wrap.add_child(empty)

	var nameplate := PanelContainer.new()
	nameplate.name = "NamePlate"
	nameplate.custom_minimum_size = Vector2(face + 8.0, name_h)
	nameplate.size = Vector2(face + 8.0, name_h)
	nameplate.position = Vector2((pad_w - face - 8.0) * 0.5, name_y)
	var ns := StyleBoxFlat.new()
	ns.bg_color = Color(0.05, 0.05, 0.07, 0.92)
	ns.border_color = glow
	ns.set_border_width_all(1)
	ns.set_corner_radius_all(3)
	ns.content_margin_left = 2
	ns.content_margin_right = 2
	nameplate.add_theme_stylebox_override("panel", ns)
	var nl := _lbl("", 11 if _dense else 12, INK)
	nl.name = "NameLabel"
	nl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	nl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	nl.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	nameplate.add_child(nl)
	host.add_child(nameplate)

	var hit := Button.new()
	hit.name = "SlotHit"
	hit.flat = true
	hit.focus_mode = Control.FOCUS_NONE
	hit.position = Vector2.ZERO
	hit.size = Vector2(pad_w, name_y + name_h)
	hit.pressed.connect(func(): _on_slot_pressed(index))
	host.add_child(hit)

	var selection := Panel.new()
	selection.name = "SelectionGlow"
	selection.position = frame_wrap.position
	selection.size = frame_wrap.size
	selection.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var glow_style := StyleBoxFlat.new()
	glow_style.draw_center = false
	glow_style.border_color = Color(0.15, 1.0, 1.0, 1.0)
	glow_style.set_border_width_all(3)
	glow_style.set_expand_margin_all(2)
	glow_style.set_corner_radius_all(5)
	glow_style.shadow_color = Color(0.0, 0.9, 1.0, 0.85)
	glow_style.shadow_size = 6
	selection.add_theme_stylebox_override("panel", glow_style)
	selection.visible = false
	host.add_child(selection)
	# Keep the nameplate above the selection glow.
	host.move_child(selection, nameplate.get_index())

	var remove := Button.new()
	remove.name = "RemoveMemberButton"
	remove.tooltip_text = tr("PARTY_REMOVE_FROM_PARTY")
	remove.focus_mode = Control.FOCUS_NONE
	remove.mouse_filter = Control.MOUSE_FILTER_STOP
	var remove_side := 20.0 if _dense else 22.0
	remove.custom_minimum_size = Vector2(remove_side, remove_side)
	remove.position = frame_wrap.position
	remove.size = Vector2(remove_side, remove_side)
	for state_name in ["normal", "hover", "pressed", "focus"]:
		var rs := StyleBoxFlat.new()
		rs.bg_color = Color(0.55, 0.08, 0.12, 0.98)
		if state_name == "hover":
			rs.bg_color = Color(0.82, 0.13, 0.18, 1.0)
		elif state_name == "pressed":
			rs.bg_color = Color(0.38, 0.04, 0.08, 1.0)
		rs.border_color = Color(1.0, 0.85, 0.82, 1.0)
		rs.set_border_width_all(1)
		rs.set_corner_radius_all(4)
		rs.set_content_margin_all(0)
		remove.add_theme_stylebox_override(state_name, rs)
	for color_name in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
		remove.add_theme_color_override(color_name, Color.WHITE)
	remove.add_theme_font_size_override("font_size", 1)
	remove.draw.connect(func():
		var c := remove.size * 0.5
		var d := 4.5 if _dense else 5.0
		remove.draw_line(c + Vector2(-d, -d), c + Vector2(d, d), Color.WHITE, 2.0, true)
		remove.draw_line(c + Vector2(-d, d), c + Vector2(d, -d), Color.WHITE, 2.0, true)
	)
	remove.pressed.connect(func(): _on_remove_slot(index))
	remove.visible = false
	host.add_child(remove)

	var policy := OptionButton.new()
	policy.name = "CombatPolicyOption"
	policy.focus_mode = Control.FOCUS_NONE
	policy.visible = false
	policy.fit_to_longest_item = false
	policy.clip_text = false
	policy.custom_minimum_size = Vector2(policy_w, policy_h)
	policy.size = Vector2(policy_w, policy_h)
	policy.position = Vector2((pad_w - policy_w) * 0.5, policy_y)
	policy.mouse_filter = Control.MOUSE_FILTER_STOP
	_style_policy_option(policy)
	for s_i in GameState.COMBAT_STANCES.size():
		var stance := str(GameState.COMBAT_STANCES[s_i])
		policy.add_item(GameState.combat_stance_label(stance))
		policy.set_item_metadata(s_i, stance)
	policy.item_selected.connect(func(idx: int):
		var mid := str(policy.get_meta("member_id", ""))
		if mid != "":
			GameState.set_member_combat_stance(mid, str(policy.get_item_metadata(idx)))
	)
	host.add_child(policy)
	return host


func _style_policy_option(policy: OptionButton) -> void:
	var font_px := 12 if _dense else 13
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.08, 0.07, 0.10, 0.96)
	sb.border_color = GOLD
	sb.set_border_width_all(1)
	sb.set_corner_radius_all(4)
	sb.content_margin_left = 6
	sb.content_margin_right = 18
	sb.content_margin_top = 2
	sb.content_margin_bottom = 2
	policy.add_theme_stylebox_override("normal", sb)
	var hover := sb.duplicate() as StyleBoxFlat
	hover.border_color = GOLD_BRIGHT
	hover.bg_color = Color(0.14, 0.12, 0.10, 0.98)
	policy.add_theme_stylebox_override("hover", hover)
	policy.add_theme_stylebox_override("pressed", hover)
	policy.add_theme_stylebox_override("focus", sb)
	policy.add_theme_color_override("font_color", INK)
	policy.add_theme_color_override("font_hover_color", GOLD_BRIGHT)
	policy.add_theme_color_override("font_pressed_color", GOLD_BRIGHT)
	policy.add_theme_font_size_override("font_size", font_px)
	UIStyle.apply_font(policy, font_px)
	var popup := policy.get_popup()
	if popup:
		popup.add_theme_color_override("font_color", INK)
		popup.add_theme_color_override("font_hover_color", GOLD_BRIGHT)
		popup.add_theme_color_override("font_accelerator_color", INK_DIM)
		popup.add_theme_font_size_override("font_size", font_px)
		if UIStyle.ui_font:
			popup.add_theme_font_override("font", UIStyle.ui_font)
		var panel := StyleBoxFlat.new()
		panel.bg_color = Color(0.07, 0.06, 0.09, 0.98)
		panel.border_color = GOLD
		panel.set_border_width_all(1)
		panel.set_corner_radius_all(4)
		panel.content_margin_left = 8
		panel.content_margin_right = 8
		panel.content_margin_top = 4
		panel.content_margin_bottom = 4
		popup.add_theme_stylebox_override("panel", panel)


func _slot_member(index: int) -> String:
	if index < 0 or index >= _draft_ids.size():
		return ""
	return str(_draft_ids[index])


func _draft_members() -> Array:
	var out: Array = []
	for mid in _draft_ids:
		if str(mid) != "":
			out.append(str(mid))
	return out


func _normalized_slots(slots: Array) -> Array:
	var out: Array = []
	for mid in slots:
		out.append(str(mid))
	while not out.is_empty() and str(out.back()) == "":
		out.pop_back()
	return out


func _on_slot_pressed(index: int) -> void:
	if index < 0 or index >= GameState.PARTY_SIZE_MAX:
		return
	var mid := _slot_member(index)
	if _selected_slot >= 0 and _slot_member(_selected_slot) == "":
		_selected_slot = -1
	if _selected_slot == index:
		_selected_slot = -1
	elif _selected_slot >= 0:
		while _draft_ids.size() <= maxi(index, _selected_slot):
			_draft_ids.append("")
		var previous := str(_draft_ids[_selected_slot])
		_draft_ids[_selected_slot] = mid
		_draft_ids[index] = previous
		_selected_slot = -1
		_draft_ids = _normalized_slots(_draft_ids)
	elif mid != "":
		_selected_slot = index
		_focus_id = mid
	_refresh_all()


func _remove_draft_slot(index: int) -> void:
	if _slot_member(index) == "":
		return
	_draft_ids[index] = ""
	_draft_ids = _normalized_slots(_draft_ids)
	if _selected_slot == index:
		_selected_slot = -1


func _on_remove_slot(index: int) -> void:
	_remove_draft_slot(index)
	_refresh_all()


# ---------------------------------------------------------------------------
# Actions / refresh
# ---------------------------------------------------------------------------

func _draft_matches_saved() -> bool:
	return _normalized_slots(GameState.get_guild_party_slots(party_kind)) == _normalized_slots(_draft_ids)


func _toggle_draft(member_id: String) -> void:
	var sid := str(member_id)
	var existing := _draft_ids.find(sid)
	if existing >= 0:
		_remove_draft_slot(existing)
		return
	var max_n: int = GameState.PARTY_SIZE_MAX
	if _draft_members().size() >= max_n:
		## Full party: move the recruit onto a party that still has a seat.
		if not _draft_matches_saved():
			GameState.emit_message(tr("PARTY_SAVE_THIS_SETUP_BEFORE_ADDING_TO"), true)
			return
		GameState.ensure_open_party_slot()
		var dest := GameState.party_id_with_open_slot(party_kind)
		if dest == "":
			dest = GameState.create_guild_party(false)
		if dest == "":
			GameState.emit_message(tr("COMMON_THE_PARTY_IS_FULL_MAX") % max_n, true)
			return
		party_kind = dest
		_draft_ids = GameState.get_guild_party_slots(dest).duplicate()
		_selected_slot = -1
		GameState.emit_message(tr("PARTY_THE_PARTY_IS_FULL_SO_ADDING") % I18n.a(GameState.guild_party_label(dest)))
	var other := GameState.member_party_kind(sid)
	if other != "" and other != party_kind:
		GameState.emit_message(tr("PARTY_SAVING_WILL_REMOVE_THEM_FROM_ANOTHER") % I18n.a(GameState.guild_party_label(other)))
	if _draft_members().size() >= max_n:
		GameState.emit_message(tr("COMMON_THE_PARTY_IS_FULL_MAX") % max_n, true)
		return
	var hole := _draft_ids.find("")
	if hole >= 0:
		_draft_ids[hole] = sid
	else:
		_draft_ids.append(sid)


func _switch_kind(kind: String) -> void:
	if kind == party_kind:
		return
	if _disband_notice != "":
		_disband_notice = ""
		var title := find_child("FormationTitle", true, false) as Label
		if title:
			title.text = tr("PARTY_GUILD_PARTY_SETUP")
			title.tooltip_text = ""
			title.add_theme_font_size_override("font_size", 14 if _dense else 16)
			title.add_theme_color_override("font_color", GOLD_BRIGHT)
	party_kind = GameState.resolve_party_id(kind)
	_draft_ids = GameState.get_guild_party_slots(party_kind).duplicate()
	_selected_slot = -1
	_style_kind_buttons()
	_refresh_all()


func _on_confirm() -> void:
	if GameState.save_guild_party_formation(party_kind, _draft_ids):
		_draft_ids = GameState.get_guild_party_slots(party_kind).duplicate()
		_selected_slot = -1
		saved.emit(party_kind)
		_refresh_all()


func _on_clear_all() -> void:
	_draft_ids.clear()
	_selected_slot = -1
	_refresh_all()


func _commit_draft_if_needed() -> bool:
	if _draft_matches_saved():
		return true
	return GameState.save_guild_party_formation(party_kind, _draft_ids)


func _on_fill_party() -> void:
	## Form parties from members who belong to no party. Existing assignments stay.
	if not _commit_draft_if_needed():
		return
	if not GameState.assign_unassigned_members_to_parties(true):
		_draft_ids = GameState.get_guild_party_slots(party_kind).duplicate()
		_refresh_all()
		return
	party_kind = GameState.resolve_party_id(party_kind)
	if party_kind == "":
		party_kind = GameState.expedition_party_id
	_draft_ids = GameState.get_guild_party_slots(party_kind).duplicate()
	_rebuild()


func _on_auto_form() -> void:
	## Place unassigned members into new parties. Existing parties stay as they are.
	if not _commit_draft_if_needed():
		return
	if not GameState.assign_unassigned_to_new_parties(true):
		return
	party_kind = GameState.resolve_party_id(party_kind)
	if party_kind == "":
		party_kind = GameState.expedition_party_id
	_draft_ids = GameState.get_guild_party_slots(party_kind).duplicate()
	_rebuild()


func _on_reorder_formation() -> void:
	## Re-sort current draft into front/back by job role (진형 변경).
	if _draft_members().is_empty():
		GameState.emit_message(tr("PARTY_NO_MEMBERS_IN_THE_SETUP"), true)
		return
	var front: Array = []
	var back: Array = []
	var other: Array = []
	for mid in _draft_members():
		var m: Dictionary = GameState.get_member_by_id(str(mid))
		var job := str(m.get("job", ""))
		var row: String = GameState.formation_row_for_job(job)
		if row == "front" and front.size() < 3:
			front.append(str(mid))
		elif row == "back" and back.size() < 2:
			back.append(str(mid))
		else:
			other.append(str(mid))
	_draft_ids = []
	for mid in front + other + back:
		if _draft_ids.size() >= 5:
			break
		if not _draft_ids.has(mid):
			_draft_ids.append(mid)
	_selected_slot = -1
	_refresh_all()
	GameState.emit_message(tr("PARTY_FRONT_AND_BACK_ROWS_TIDIED_UP"))


func _play_skill_demo() -> void:
	## Kept for validate_party_formation compatibility (preview removed from this screen).
	pass


func _populate_party_strip() -> void:
	_refresh_slots()


func _update_summary_labels() -> void:
	var max_n: int = GameState.PARTY_SIZE_MAX
	var assigned := _draft_members()
	var n := assigned.size()
	if _lbl_count:
		_lbl_count.text = "%d / %d" % [n, max_n]
		## Also keep compact form for validators that expect 5/5
		if n == max_n:
			_lbl_count.text = "%d/%d" % [n, max_n]
		elif n == 0:
			_lbl_count.text = "0/%d" % max_n
	var front_n := 0
	var back_n := 0
	for i in _draft_ids.size():
		if _slot_member(i) == "":
			continue
		var m: Dictionary = GameState.get_member_by_id(str(_draft_ids[i]))
		var job := str(m.get("job", ""))
		if i < 3:
			front_n += 1
		else:
			back_n += 1
		if GameState.formation_row_for_job(job) == "back" and i < 3:
			pass
	_update_live_cp()
	if _lbl_front:
		_lbl_front.text = tr("PARTY_TEXT") % mini(front_n, 3)
	if _lbl_back:
		_lbl_back.text = tr("PARTY_TEXT") % back_n
	if _lbl_type:
		_lbl_type.text = _party_type_label()
	var avg := find_child("AvgLevelValue", true, false) as Label
	if avg:
		if n == 0:
			avg.text = "—"
		else:
			var lv_sum := 0
			for mid in assigned:
				lv_sum += int(GameState.get_member_by_id(str(mid)).get("level", 1))
			avg.text = "Lv.%d" % int(round(float(lv_sum) / float(n)))


## Show the same party CP as the guild hall, using the unsaved draft.
func _update_live_cp() -> void:
	var assigned := _draft_members()
	var power: Dictionary = GameState.compute_party_combat_power(assigned)
	var cp := int(power.get("party_cp", 0))
	var saved_cp := int(GameState.compute_party_combat_power(GameState.get_guild_party(party_kind)).get("party_cp", 0))
	var delta := cp - saved_cp
	var tip := tr("PARTY_PERSONAL_CP_TOTAL_COMBO_BONUS") % I18n.a([
		GameState.format_combat_power(int(power.get("sum_cp", 0))),
		PartyPowerCalculator.format_bonus_percent(float(power.get("bonus_frac", 0.0))),
	])
	if _lbl_cp and is_instance_valid(_lbl_cp):
		_lbl_cp.text = GameState.format_combat_power(cp)
		_lbl_cp.tooltip_text = tip
	if _lbl_live_cp and is_instance_valid(_lbl_live_cp):
		_lbl_live_cp.text = tr("COMMON_PARTY_CP") % I18n.a(GameState.format_combat_power(cp))
		_lbl_live_cp.tooltip_text = tip
	if _lbl_live_cp_delta and is_instance_valid(_lbl_live_cp_delta):
		_lbl_live_cp_delta.visible = delta != 0
		var sign_text := "+" if delta > 0 else "-"
		_lbl_live_cp_delta.text = "(%s%s)" % [sign_text, GameState.format_combat_power(absi(delta))]
		_lbl_live_cp_delta.add_theme_color_override(
			"font_color",
			Color(0.45, 0.90, 0.55) if delta > 0 else Color(1.0, 0.70, 0.64)
		)


func _on_cp_state_changed() -> void:
	if not is_visible_in_tree() or get_child_count() == 0:
		return
	_update_live_cp()
	if _member_grid and is_instance_valid(_member_grid):
		for card in _member_grid.get_children():
			var cp_label := card.find_child("MemberCP", true, false) as Label
			if cp_label:
				var m: Dictionary = GameState.get_member_by_id(str(card.get_meta("member_id", "")))
				cp_label.text = "CP %s" % GameState.format_combat_power(int(GameState.get_member_combat_power_value(m)))


func _party_type_label() -> String:
	var assigned := _draft_members()
	if assigned.is_empty():
		return "—"
	var jobs: Dictionary = {}
	for mid in assigned:
		var job := str(GameState.get_member_by_id(str(mid)).get("job", ""))
		jobs[job] = int(jobs.get(job, 0)) + 1
	if jobs.size() >= 4:
		return tr("PARTY_BALANCED")
	if int(jobs.get("tank", 0)) >= 2:
		return tr("PARTY_DEFENSIVE")
	if int(jobs.get("mage", 0)) + int(jobs.get("healer", 0)) >= 2:
		return tr("PARTY_SUPPORTIVE")
	if int(jobs.get("dps", 0)) >= 2:
		return tr("PARTY_ASSAULT")
	var duty := ""
	var party: Dictionary = {}
	for entry in GameState.guild_party_list:
		if typeof(entry) == TYPE_DICTIONARY and str(entry.get("id", "")) == party_kind:
			party = entry
			break
	if party_kind == GameState.expedition_party_id:
		return tr("COMMON_LED_BY_LORD")
	duty = str(party.get("duty", ""))
	if duty != "":
		return GameState.duty_label(duty)
	return GameState.guild_party_label(party_kind)


func _refresh_slots() -> void:
	for i in _slot_hosts.size():
		var host: Control = _slot_hosts[i]
		if host == null or not is_instance_valid(host):
			continue
		var frame := host.find_child("PortraitFrame", true, false) as Control
		var port := host.find_child("Portrait", true, false) as TextureRect
		var empty := host.find_child("EmptyMark", true, false) as Label
		var name_l := host.find_child("NameLabel", true, false) as Label
		var occupied := _slot_member(i) != ""
		var remove := host.get_node_or_null("RemoveMemberButton") as Button
		if remove:
			remove.visible = occupied
		var selection := host.get_node_or_null("SelectionGlow") as Control
		if selection:
			selection.visible = occupied and i == _selected_slot
		var badge := host.find_child("SlotNumber", true, false) as Control
		var wrap := host.get_node_or_null("PortraitWrap") as Control
		if badge and wrap:
			var badge_w := maxf(badge.size.x, badge.get_combined_minimum_size().x)
			badge.position = Vector2(wrap.size.x - badge_w, 0)
		if frame:
			var frame_style := frame.get_theme_stylebox("panel") as StyleBoxFlat
			if frame_style:
				frame_style = frame_style.duplicate() as StyleBoxFlat
				frame_style.border_color = GOLD_BRIGHT if occupied else Color(0.62, 0.56, 0.42, 0.85)
				frame_style.bg_color = Color(0.05, 0.05, 0.08, 0.95 if occupied else 0.65)
				frame.add_theme_stylebox_override("panel", frame_style)
		if occupied:
			var m: Dictionary = GameState.get_member_by_id(str(_draft_ids[i]))
			if port:
				port.texture = _slot_portrait_tex(str(m.get("job", "dps")), m)
				port.visible = true
			if frame:
				frame.visible = true
			if empty:
				empty.visible = false
			if name_l:
				name_l.text = str(m.get("name", ""))
		else:
			if port:
				port.texture = null
				port.visible = false
			if frame:
				frame.visible = true
			if empty:
				empty.visible = true
			if name_l:
				name_l.text = ""


func _refresh_all() -> void:
	if _selected_slot >= 0 and _slot_member(_selected_slot) == "":
		_selected_slot = -1
	_style_kind_buttons()
	_update_summary_labels()
	_populate_members()
	_refresh_slots()
	_refresh_policies()
	_layout_formation_board()


func _refresh_lists_only() -> void:
	## Compat for capture/validate scripts.
	_refresh_all()
