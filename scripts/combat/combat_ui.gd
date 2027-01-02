extends CanvasLayer

## Combat HUD: status, compact party/enemy list, log, pause / return.
## Layout (approved mock):
## - Party tactics in top-left
## - Personal stance panel to the right of the bottom log
## - Right list: portrait card with name[stance], level, HP, MP (members) /
##   one-line name HP MP (summons) / name HP (enemies)
## Hunting: small maze minimap (top-left) + expanded modal + N/E/S/W pad.
## Dungeon: vertical floor minimap + ↑/↓ floor pad after clear (no maze travel).

const I18n = preload("res://scripts/core/i18n.gd")
const HUNT_MINIMAP := preload("res://scripts/exploration/hunt_minimap.gd")
const HUNT_MODAL := preload("res://scripts/exploration/hunt_map_modal.gd")
const HUNT_DIR_PAD := preload("res://scripts/exploration/hunt_direction_pad.gd")
const DUNGEON_MINIMAP := preload("res://scripts/dungeon/dungeon_minimap.gd")
const DUNGEON_FLOOR_PAD := preload("res://scripts/dungeon/dungeon_floor_pad.gd")
const MISSION_ADVANCE_PAD := preload("res://scripts/mission/mission_advance_pad.gd")
const HUNT_RESULT := preload("res://scripts/combat/hunt_battle_result.gd")
const GUILDWAR_HUD := preload("res://scripts/guildwar/guildwar_hud.gd") ## Face crops, cached by path.
const ITEM_SLOTS := preload("res://scripts/combat/combat_item_slots.gd")
const LORD_BAR := preload("res://scripts/combat/lord_skill_bar.gd")

var _manager: Node = null
var _root: Control
var _status: Label
var _party_box: VBoxContainer
var _enemy_box: VBoxContainer
var _log: RichTextLabel
var _pause_btn: Button
var _town_btn: Button
var _speed_btn: Button
var _auto_move_btn: Button
var _hunt_mini: Control = null
var _dungeon_mini: Control = null
var _modal: CanvasLayer = null
var _dir_pad: Control = null
var _floor_pad: Control = null
var _mission_pad: Control = null
var _boss_hud: Control = null
var _result_card: Control = null
var _item_slots: Control = null
var _lord_bar: Control = null
var _tactic_btn: Button = null ## Null in battles without party tactics.
var _tactic_menu: PopupMenu = null
var _stance_buttons: Dictionary = {}
var _focus_label: Label = null
var _clear_focus_btn: Button = null
var _ally_panel: PanelContainer = null
var _ally_title: Label = null
var _ally_stance_buttons: Dictionary = {}
var _ally_follow_btn: Button = null
var _ally_close_btn: Button = null
var _bottom_row: HBoxContainer = null
var _right_panel: PanelContainer = null
var _ally_grid: GridContainer = null
var _party_list_sig: String = ""
var _enemy_list_sig: String = ""
var _big := false
var _status_panel: Control = null ## Buffs and debuffs of the party. Null in a siege.
var _notes_at := 0 ## Clock of the effect notes, in milliseconds.
var _all_label: Label = null

const STATUS_PANEL := preload("res://scripts/combat/status_panel.gd")
const BOSS_HUD := preload("res://scripts/combat/boss_hud.gd")
const STANCE_LABELS := {
	"aggressive": "COMMON_ATTACK",
	"defensive": "COMMON_DEFEND",
	"heal_focus": "COMMON_HEAL_FIRST",
	"retreat": "COMMON_RETREAT",
}
const STANCE_SHORT := {
	"aggressive": "COMBAT_A",
	"defensive": "COMBAT_D",
	"heal_focus": "COMBAT_H",
	"retreat": "COMBAT_R",
}


func setup(manager: Node) -> void:
	_manager = manager
	_build()
	if _manager and _manager.has_method("get_active_boss"):
		bind_boss(_manager.get_active_boss())
	refresh()
	var vp := get_viewport()
	if vp and not vp.size_changed.is_connected(_on_viewport_resized):
		vp.size_changed.connect(_on_viewport_resized)


func _on_viewport_resized() -> void:
	_layout_chrome()


func bind_boss(boss: Node) -> void:
	if _boss_hud == null:
		return
	if _boss_hud.has_method("bind_boss"):
		_boss_hud.bind_boss(boss)


func _build() -> void:
	_big = UIStyle.is_big_text()
	_root = Control.new()
	_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_root)

	var top := PanelContainer.new()
	top.set_anchors_preset(Control.PRESET_TOP_WIDE)
	top.anchor_left = 0.0
	top.anchor_right = 1.0
	top.offset_left = 12
	top.offset_right = -12
	top.offset_top = 8
	top.offset_bottom = 64
	var top_style := UIStyle.hud_style()
	top_style.content_margin_top = 4
	top_style.content_margin_bottom = 4
	top.add_theme_stylebox_override("panel", top_style)
	_root.add_child(top)

	var top_row := HBoxContainer.new()
	top_row.add_theme_constant_override("separation", 8)
	top.add_child(top_row)

	# 1) Party tactics — top-left empty area.
	var tactics_wrap := HBoxContainer.new()
	tactics_wrap.add_theme_constant_override("separation", 6)
	top_row.add_child(tactics_wrap)
	if _manager.uses_party_tactics():
		_tactic_btn = Button.new()
		_tactic_btn.name = "PartyTacticButton"
		_tactic_btn.focus_mode = Control.FOCUS_NONE
		_apply_bar_button(_tactic_btn)
		_tactic_menu = PopupMenu.new()
		UIStyle.apply_menu(_tactic_menu, 20 if _big else 16)
		_tactic_btn.add_child(_tactic_menu)
		_tactic_menu.id_pressed.connect(func(i: int): _manager.set_party_tactic(PartyTactics.ORDER[i]))
		_tactic_btn.pressed.connect(_open_tactic_menu)
		## As wide as the longest name, so the bar does not shift.
		for id in PartyTactics.ORDER:
			_tactic_btn.text = _tactic_caption(id)
			_tactic_btn.custom_minimum_size.x = maxf(_tactic_btn.custom_minimum_size.x, _tactic_btn.get_combined_minimum_size().x)
		if I18n.current() == "en" or _big:
			## The bar is full here, so the button goes below the minimap.
			_root.add_child(_tactic_btn)
			var below := 72.0
			if _manager.is_hunt_combat():
				below += 168.0 + 8.0
			elif _manager.is_dungeon_combat():
				below += 220.0 + 8.0
			_tactic_btn.position = Vector2(14, below)
		else:
			tactics_wrap.add_child(_tactic_btn)
			tactics_wrap.add_child(UIStyle.hairline(0.3, true))
	_all_label = UIStyle.label(tr("COMMON_ALL"), 18 if _big else 15, UIStyle.TEXT_DIM)
	tactics_wrap.add_child(_all_label)
	_stance_buttons.clear()
	var stance_group := ButtonGroup.new()
	for sid in ["aggressive", "defensive", "heal_focus", "retreat"]:
		var btn := Button.new()
		btn.text = str(STANCE_LABELS.get(sid, sid))
		btn.toggle_mode = true
		btn.button_group = stance_group
		btn.focus_mode = Control.FOCUS_NONE
		btn.tooltip_text = tr("COMBAT_APPLY_TO_ALL") + _stance_tooltip(sid)
		_apply_bar_button(btn)
		## The chosen one is bold. Keep that width (btn.text is a translation key) so the bar does not shift.
		btn.custom_minimum_size.x = ceilf(UIStyle.ui_font_bold.get_string_size(tr(btn.text), HORIZONTAL_ALIGNMENT_LEFT, -1, btn.get_theme_font_size("font_size")).x) + 24.0
		var captured: String = sid
		btn.pressed.connect(func(): _on_stance_pressed(captured))
		tactics_wrap.add_child(btn)
		_stance_buttons[sid] = btn

	top_row.add_child(UIStyle.hairline(0.3, true))
	_status = UIStyle.label(tr("COMBAT_IN_BATTLE"), 20 if _big else 16, UIStyle.GOLD_BRIGHT)
	_status.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_status.clip_text = true
	top_row.add_child(_status)

	_auto_move_btn = Button.new()
	_auto_move_btn.focus_mode = Control.FOCUS_NONE
	_auto_move_btn.tooltip_text = tr("COMBAT_AUTO_MOVE_3_SECONDS_AFTER_A")
	_apply_bar_button(_auto_move_btn)
	_auto_move_btn.pressed.connect(_on_auto_move_toggle)
	top_row.add_child(_auto_move_btn)
	_refresh_auto_move_btn()

	_focus_label = UIStyle.label(tr("COMBAT_FOCUS"), 17 if _big else 14, UIStyle.TEXT_DIM)
	_focus_label.clip_text = true
	top_row.add_child(_focus_label)

	_clear_focus_btn = Button.new()
	_clear_focus_btn.text = tr("COMBAT_UNFOCUS")
	_clear_focus_btn.tooltip_text = tr("COMBAT_CLEAR_THE_FOCUS_TARGET")
	_clear_focus_btn.visible = false
	_apply_bar_button(_clear_focus_btn)
	_clear_focus_btn.pressed.connect(_on_clear_focus)
	top_row.add_child(_clear_focus_btn)

	top_row.add_child(UIStyle.hairline(0.3, true))
	_speed_btn = Button.new()
	_speed_btn.text = tr("COMBAT_SPEED_1")
	_speed_btn.tooltip_text = tr("COMBAT_CYCLE_BATTLE_SPEED_1X_2X_4X")
	_apply_bar_button(_speed_btn)
	_speed_btn.pressed.connect(_on_speed)
	top_row.add_child(_speed_btn)

	_pause_btn = Button.new()
	_pause_btn.text = tr("COMBAT_PAUSE_ESC")
	_apply_bar_button(_pause_btn)
	_pause_btn.pressed.connect(_on_pause)
	top_row.add_child(_pause_btn)

	_town_btn = Button.new()
	_town_btn.text = tr("COMMON_TO_TOWN")
	if _manager != null and _manager.has_method("is_siege_combat") and _manager.is_siege_combat():
		_town_btn.text = tr("COMMON_TO_CASTLE")
	_apply_bar_button(_town_btn)
	_town_btn.pressed.connect(_on_town)
	top_row.add_child(_town_btn)
	_refresh_speed_btn()

	# Right status panel — sits above the bottom log/ally strip.
	_right_panel = PanelContainer.new()
	_right_panel.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	_right_panel.anchor_left = 1.0
	_right_panel.anchor_right = 1.0
	_right_panel.anchor_top = 0.0
	_right_panel.anchor_bottom = 1.0
	_right_panel.offset_left = -268
	_right_panel.offset_right = -10
	_right_panel.offset_top = 72
	var right_style := UIStyle.hud_style()
	right_style.content_margin_left = 11 ## The rows of a finished battle are 234 wide.
	right_style.content_margin_right = 11
	_right_panel.add_theme_stylebox_override("panel", right_style)
	_root.add_child(_right_panel)

	var right_scroll := ScrollContainer.new()
	right_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	right_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	UIStyle.style_scroll(right_scroll.get_v_scroll_bar())
	_right_panel.add_child(right_scroll)

	var right_col := VBoxContainer.new()
	right_col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right_col.add_theme_constant_override("separation", 4)
	right_scroll.add_child(right_col)
	right_col.add_child(_heading(tr("COMMON_PARTY"), UIStyle.GOLD_BRIGHT))
	_party_box = VBoxContainer.new()
	_party_box.add_theme_constant_override("separation", 4)
	_party_box.custom_minimum_size.x = 220
	right_col.add_child(_party_box)
	var list_gap := Control.new()
	list_gap.custom_minimum_size.y = 6
	right_col.add_child(list_gap)
	right_col.add_child(_heading(tr("COMMON_ENEMY"), UIStyle.DANGER))
	_enemy_box = VBoxContainer.new()
	_enemy_box.add_theme_constant_override("separation", 2)
	_enemy_box.custom_minimum_size.x = 220
	right_col.add_child(_enemy_box)

	# Bottom row: log (left) + personal stance (right of log).
	_bottom_row = HBoxContainer.new()
	_bottom_row.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	_bottom_row.anchor_left = 0.0
	_bottom_row.anchor_right = 1.0
	_bottom_row.anchor_top = 1.0
	_bottom_row.anchor_bottom = 1.0
	_bottom_row.offset_left = 12
	_bottom_row.offset_right = -278
	_bottom_row.add_theme_constant_override("separation", 8)
	_bottom_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(_bottom_row)

	var bottom := PanelContainer.new()
	bottom.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bottom.size_flags_vertical = Control.SIZE_EXPAND_FILL
	bottom.add_theme_stylebox_override("panel", UIStyle.hud_style())
	_bottom_row.add_child(bottom)

	_log = RichTextLabel.new()
	_log.fit_content = false
	_log.scroll_active = true
	_log.scroll_following = true
	_log.bbcode_enabled = false
	_log.custom_minimum_size = Vector2(0, 48)
	_log.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_log.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_log.add_theme_font_size_override("normal_font_size", 13)
	_log.add_theme_color_override("default_color", UIStyle.TEXT_DIM)
	UIStyle.apply_font(_log, 13)
	UIStyle.style_scroll(_log.get_v_scroll_bar())
	bottom.add_child(_log)

	# 3) Personal stance panel — right of log.
	_ally_panel = PanelContainer.new()
	_ally_panel.custom_minimum_size = Vector2(268, 0)
	_ally_panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_ally_panel.size_flags_horizontal = Control.SIZE_SHRINK_END
	var ally_panel_sb := UIStyle.hud_style()
	ally_panel_sb.content_margin_left = 8
	ally_panel_sb.content_margin_right = 8
	ally_panel_sb.content_margin_top = 6
	ally_panel_sb.content_margin_bottom = 6
	_ally_panel.add_theme_stylebox_override("panel", ally_panel_sb)
	_ally_panel.visible = false
	_bottom_row.add_child(_ally_panel)

	var ally_col := VBoxContainer.new()
	ally_col.add_theme_constant_override("separation", 4)
	_ally_panel.add_child(ally_col)
	_ally_title = UIStyle.label(tr("COMBAT_PERSONAL"), 15, UIStyle.GOLD_BRIGHT)
	_ally_title.clip_text = true
	ally_col.add_child(_ally_title)
	ally_col.add_child(UIStyle.hairline(0.4))

	_ally_grid = GridContainer.new()
	_ally_grid.columns = 3
	_ally_grid.add_theme_constant_override("h_separation", 4)
	_ally_grid.add_theme_constant_override("v_separation", 4)
	ally_col.add_child(_ally_grid)

	_ally_stance_buttons.clear()
	var ally_group := ButtonGroup.new()
	for sid in ["aggressive", "defensive", "heal_focus", "retreat"]:
		var abtn := Button.new()
		abtn.text = str(STANCE_LABELS.get(sid, sid))
		abtn.toggle_mode = true
		abtn.button_group = ally_group
		abtn.focus_mode = Control.FOCUS_NONE
		abtn.tooltip_text = tr("COMBAT_THIS_MEMBER_ONLY") + _stance_tooltip(sid)
		abtn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		_apply_dense_button(abtn)
		var acid: String = sid
		abtn.pressed.connect(func(): _on_ally_stance_pressed(acid))
		_ally_grid.add_child(abtn)
		_ally_stance_buttons[sid] = abtn

	_ally_follow_btn = Button.new()
	_ally_follow_btn.text = tr("COMBAT_FOLLOW")
	_ally_follow_btn.tooltip_text = tr("COMBAT_CLEAR_PERSONAL_STANCE_FOLLOW_PARTY_TACTIC")
	_ally_follow_btn.focus_mode = Control.FOCUS_NONE
	_ally_follow_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_apply_dense_button(_ally_follow_btn)
	_ally_follow_btn.pressed.connect(_on_ally_follow_party)
	_ally_grid.add_child(_ally_follow_btn)

	_ally_close_btn = Button.new()
	_ally_close_btn.text = tr("COMMON_CLOSE")
	_ally_close_btn.focus_mode = Control.FOCUS_NONE
	_ally_close_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_apply_dense_button(_ally_close_btn)
	_ally_close_btn.pressed.connect(_on_ally_close)
	_ally_grid.add_child(_ally_close_btn)

	if _manager != null and _manager.get("lord_command") != null:
		_lord_bar = LORD_BAR.new()
		_lord_bar.setup(_manager.lord_command, _aim_point, func(text): _manager.log_combat(text), true)
		_lord_bar.size_flags_vertical = Control.SIZE_SHRINK_END
		var room := MarginContainer.new() ## The bar's plate reaches a little past its buttons.
		room.size_flags_vertical = Control.SIZE_SHRINK_END
		room.mouse_filter = Control.MOUSE_FILTER_IGNORE
		room.add_theme_constant_override("margin_left", 6)
		room.add_theme_constant_override("margin_bottom", 5)
		room.add_child(_lord_bar)
		_bottom_row.add_child(room)

	_boss_hud = BOSS_HUD.new()
	_boss_hud.name = "BossHud"
	_root.add_child(_boss_hud)
	_boss_hud.visible = false

	_item_slots = ITEM_SLOTS.new()
	_item_slots.name = "CombatItemSlots"
	_item_slots.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_item_slots.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(_item_slots)
	if _item_slots.has_method("setup"):
		_item_slots.setup(_manager)

	_layout_chrome()
	_attach_minimap()
	_attach_status_panel()


## Battlefield point under the mouse for the lord's aimed skills. Null over the panels.
func _aim_point():
	var at := _root.get_global_mouse_position()
	if at.y < 72.0 or at.y > _bottom_row.position.y or at.x > _right_panel.position.x:
		return null
	return _manager.get_global_mouse_position()


func _apply_dense_button(btn: Button) -> void:
	UIStyle.apply_outlined_button(btn, 18 if _big else 15, 26, 4)
	btn.add_theme_color_override("font_disabled_color", Color(UIStyle.TEXT_DIM, 0.8))
	btn.add_theme_color_override("font_pressed_color", UIStyle.GOLD_BRIGHT)


func _apply_bar_button(btn: Button) -> void:
	UIStyle.apply_outlined_button(btn, 20 if _big else 16, 48 if _big else 36, 11)
	btn.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	btn.add_theme_color_override("font_pressed_color", UIStyle.GOLD_BRIGHT)


## refresh() runs often, so the font and colour change only when the choice does.
func _mark(btn: Button, chosen: bool) -> void:
	if btn.has_meta("chosen") and bool(btn.get_meta("chosen")) == chosen:
		return
	btn.set_meta("chosen", chosen)
	UIStyle.fill_outlined_button(btn, chosen)


func _heading(text: String, color: Color) -> VBoxContainer:
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 4)
	var title := UIStyle.label(text, 15, color)
	title.add_theme_font_override("font", UIStyle.ui_font_bold)
	box.add_child(title)
	box.add_child(UIStyle.hairline(0.4))
	return box


func _layout_chrome() -> void:
	## Keep log + personal 2×3 stance grid fully inside the viewport.
	## Short landscape (844×390) needs a taller bottom strip than the old 100px band.
	if _bottom_row == null or _right_panel == null:
		return
	var vp_h := 720.0
	var vp := get_viewport()
	if vp:
		vp_h = float(vp.get_visible_rect().size.y)
	var short := vp_h <= 430.0
	var mobile := UIStyle != null and UIStyle.is_mobile_like()
	# Extra pad: web/mobile browser chrome + home-indicator often cover the last ~12–24px.
	var bottom_pad := 16.0 if (short or mobile) else 14.0
	# Keep the log short so it does not cover the field; expand only while personal menu is open.
	var ally_open := _ally_panel != null and _ally_panel.visible
	var bottom_h := 78.0
	if ally_open:
		bottom_h = 112.0 if short else 118.0
	elif short:
		bottom_h = 70.0
	_bottom_row.offset_left = 12
	_bottom_row.offset_right = -278
	_bottom_row.offset_bottom = -bottom_pad
	_bottom_row.offset_top = -(bottom_pad + bottom_h)
	var tray_clear := bottom_pad + 8.0
	if _item_slots != null and is_instance_valid(_item_slots) and _item_slots.has_method("tray_height"):
		tray_clear = bottom_pad + float(_item_slots.tray_height()) + 6.0
	## The bottom strip ends left of this panel, so only the item tray limits it.
	_right_panel.offset_bottom = -tray_clear
	if _ally_panel:
		_ally_panel.custom_minimum_size = Vector2(250.0 if short else 268.0, 0)
	if _log:
		_log.custom_minimum_size = Vector2(0, 36.0 if short else 44.0)
	if _item_slots != null and is_instance_valid(_item_slots) and _item_slots.has_method("set_bottom_pad"):
		_item_slots.set_bottom_pad(bottom_pad)


func _attach_minimap() -> void:
	var mobile := UIStyle.is_mobile_like() if UIStyle else false
	var mini_size := Vector2(138, 148) if mobile else Vector2(156, 168)
	if _manager and _manager.has_method("is_dungeon_combat") and _manager.is_dungeon_combat():
		_dungeon_mini = DUNGEON_MINIMAP.new()
		_dungeon_mini.position = Vector2(14, 72)
		_dungeon_mini.size = Vector2(120 if mobile else 132, 200 if mobile else 220)
		_dungeon_mini.custom_minimum_size = _dungeon_mini.size
		_dungeon_mini.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_root.add_child(_dungeon_mini)
		_dungeon_mini.setup(str(_manager.dungeon_id))
		_floor_pad = DUNGEON_FLOOR_PAD.new()
		_floor_pad.name = "DungeonFloorPad"
		_root.add_child(_floor_pad)
		if _floor_pad.has_method("setup"):
			_floor_pad.setup(str(_manager.dungeon_id))
		_floor_pad.travel_floor.connect(_on_floor_travel)
	elif _manager and _manager.has_method("is_mission_combat") and _manager.is_mission_combat():
		_mission_pad = MISSION_ADVANCE_PAD.new()
		_mission_pad.name = "MissionAdvancePad"
		_root.add_child(_mission_pad)
		_mission_pad.advance_requested.connect(_on_mission_advance)
	elif _manager and _manager.has_method("is_hunt_combat") and _manager.is_hunt_combat():
		_hunt_mini = HUNT_MINIMAP.new()
		_hunt_mini.position = Vector2(14, 72)
		_hunt_mini.size = mini_size
		_hunt_mini.custom_minimum_size = mini_size
		_root.add_child(_hunt_mini)
		_hunt_mini.open_requested.connect(_open_hunt_modal)
		_hunt_mini.refresh()
		_dir_pad = HUNT_DIR_PAD.new()
		_dir_pad.name = "HuntDirectionPad"
		_root.add_child(_dir_pad)
		_dir_pad.travel_dir.connect(_on_dir_travel)


func _attach_status_panel() -> void:
	## Under the minimap; at its place in a battle without one. A siege goes without (user decision).
	if _manager == null or _manager.is_siege_combat():
		return
	var top := 72.0
	for map in [_hunt_mini, _dungeon_mini]:
		if map != null:
			top = map.position.y + map.size.y + 6.0
	if _tactic_btn != null and _tactic_btn.get_parent() == _root:
		top = _tactic_btn.position.y + _tactic_btn.get_combined_minimum_size().y + 6.0
	_status_panel = STATUS_PANEL.new()
	_status_panel.name = "StatusPanel"
	_status_panel.position = Vector2(14, top)
	_root.add_child(_status_panel)


func _refresh_status_panel(pname: String) -> void:
	if _status_panel == null:
		return
	## The travel arrows use this side of the field once the fight is over.
	_status_panel.visible = pname in ["fighting", "paused"]
	_status_panel.floor_y = _bottom_row.position.y - 8.0
	_status_panel.refresh(_manager.get_allies(), _manager.lord_command)


func _open_hunt_modal() -> void:
	if _modal != null and is_instance_valid(_modal):
		return
	_modal = HUNT_MODAL.new()
	add_child(_modal)
	var fighting := _manager != null and str(_manager.get_phase_name()) == "fighting"
	_modal.setup(fighting)
	_modal.closed.connect(func():
		_modal = null
		if _hunt_mini:
			_hunt_mini.refresh()
		refresh()
	)
	_modal.travel_requested.connect(func(rid: String):
		if _manager and _manager.has_method("travel_hunt_room"):
			_manager.travel_hunt_room(rid)
		if _modal and is_instance_valid(_modal):
			_modal.queue_free()
			_modal = null
		if _hunt_mini:
			_hunt_mini.refresh()
		refresh()
	)


func refresh() -> void:
	if _manager == null:
		return
	var pname: String = _manager.get_phase_name()
	match pname:
		"fighting":
			if _manager.has_method("is_dungeon_combat") and _manager.is_dungeon_combat():
				var dmax := int(GameState.get_dungeon_def(str(_manager.dungeon_id)).get("max_floor", 0)) if GameState else 0
				if dmax > 0:
					_status.text = tr("COMBAT_DUNGEON_BATTLE_F_OF") % [int(_manager.dungeon_floor), dmax]
				else:
					_status.text = tr("COMBAT_DUNGEON_BATTLE_F_2") % int(_manager.dungeon_floor)
			elif _manager.has_method("is_mission_combat") and _manager.is_mission_combat():
				_status.text = _mission_status_text(false)
			elif _manager.has_method("is_hunt_combat") and _manager.is_hunt_combat():
				var room: Dictionary = GameState.get_current_hunt_room()
				_status.text = tr("COMBAT_HUNTING") % I18n.a(str(room.get("name", tr("COMBAT_EXPLORE"))))
			else:
				_status.text = tr("COMBAT_IN_BATTLE_PHASE_2_2")
			_status.add_theme_color_override("font_color", UIStyle.GOLD_BRIGHT)
			_pause_btn.disabled = false
			_pause_btn.text = tr("COMBAT_PAUSE_ESC")
		"paused":
			_status.text = tr("COMMON_PAUSED")
			_status.add_theme_color_override("font_color", UIStyle.GOLD) ## White text is a button here.
			_pause_btn.disabled = false
			_pause_btn.text = tr("COMBAT_RESUME_ESC")
		"victory":
			if _manager.has_method("is_dungeon_combat") and _manager.is_dungeon_combat():
				if _manager.has_method("dungeon_run_finished") and bool(_manager.dungeon_run_finished()):
					_status.text = tr("COMBAT_VICTORY_FINAL_BOSS_DEFEATED_TO_TOWN")
				elif _manager.has_method("dungeon_boss_hold") and bool(_manager.dungeon_boss_hold()):
					_status.text = tr("COMBAT_VICTORY_BOSS_DEFEATED_MOVE_TO_THE")
				else:
					_status.text = tr("COMBAT_VICTORY_FLOOR_CLEARED_GO_UP_OR")
			elif _manager.has_method("is_mission_combat") and _manager.is_mission_combat():
				_status.text = _mission_status_text(true)
			elif _manager.has_method("is_hunt_combat") and _manager.is_hunt_combat():
				_status.text = tr("COMBAT_VICTORY_ROOM_CLEARED_USE_THE_ARROWS")
			elif _manager.has_method("is_special_encounter") and _manager.is_special_encounter():
				_status.text = tr("COMBAT_VICTORY_SPECIAL_ENCOUNTER_CLEARED")
			elif _manager.has_method("is_siege_combat") and _manager.is_siege_combat():
				_status.text = tr("COMBAT_VICTORY_DEFENDING_BOSS_DEFEATED_TO_CASTLE")
			else:
				_status.text = tr("COMBAT_VICTORY")
			if GameState != null and bool(GameState.auto_move_enabled) and _manager.has_method("get_auto_move_countdown"):
				var cd: float = float(_manager.get_auto_move_countdown())
				if cd >= 0.0:
					_status.text = tr("COMBAT_AUTO_MOVE_2") % maxi(1, int(ceil(cd)))
			_status.add_theme_color_override("font_color", UIStyle.OK)
			_pause_btn.disabled = true
		"defeat":
			_status.text = tr("COMMON_DEFEAT")
			_status.add_theme_color_override("font_color", UIStyle.DANGER)
			_pause_btn.disabled = true

	# Rebuild only when membership/selection/stance chrome changes — every-frame
	# rebuild was destroying row Buttons mid-click so personal stance never opened.
	_tick_notes(pname)
	_refresh_status_panel(pname)
	_sync_unit_list(_party_box, _manager.get_allies(), true)
	_sync_unit_list(_enemy_box, _manager.get_enemies(), false)
	if _log:
		_log.text = _manager.get_log_text()
	if _hunt_mini and _hunt_mini.has_method("refresh"):
		_hunt_mini.refresh()
	if _dungeon_mini and _dungeon_mini.has_method("refresh"):
		_dungeon_mini.refresh()
	if _modal != null and is_instance_valid(_modal) and _modal.has_method("set_combat_active"):
		_modal.set_combat_active(pname == "fighting")
	if _item_slots != null and is_instance_valid(_item_slots) and _item_slots.has_method("refresh_qty"):
		_item_slots.refresh_qty()
	_refresh_result_card()
	_refresh_dir_pad(pname)
	_refresh_floor_pad(pname)
	_refresh_mission_pad(pname)
	_refresh_speed_btn()
	_refresh_auto_move_btn()
	_refresh_tactics(pname)
	_fit_status()


## Long status texts shrink a little instead of losing their end.
func _fit_status() -> void:
	var full := 20 if _big else 16
	var need := _text_width(_status, full)
	var fit := full if need <= _status.size.x else clampi(floori(full * _status.size.x / need), 11, full)
	if _status.get_theme_font_size("font_size") != fit:
		_status.add_theme_font_size_override("font_size", fit)


func _text_width(l: Label, font_size: int) -> float:
	return l.get_theme_font("font").get_string_size(l.text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x


func _mission_status_text(victory: bool) -> String:
	var qid := str(_manager.mission_quest_id) if _manager else ""
	var run: Dictionary = GameState.get_mission_run(qid) if GameState else {}
	var aq: Dictionary = GameState.get_active_quest(qid, str(run.get("village_id", ""))) if GameState else {}
	var cur := int(run.get("current_tile", 1))
	var max_t := int(run.get("tile_count", 7))
	var score := int(run.get("score", 0))
	var mtype := str(run.get("mission_type", ""))
	var base := tr("COMBAT_MISSION_TILE") % [cur, max_t]
	if mtype == "combat_score":
		base += tr("COMMON_SCORE") % score
	if victory:
		if str(aq.get("status", "")) == "completed" or bool(run.get("completed", false)) or cur >= max_t:
			return tr("COMBAT_VICTORY_MISSION_COMPLETE_TO_TOWN")
		var tile: Dictionary = GameState.mission_current_tile_def(qid) if GameState else {}
		if str(tile.get("boss_id", "")) != "":
			return tr("COMBAT_VICTORY_BOSS_DEFEATED_TO_TOWN")
		return tr("COMBAT_VICTORY_CLEARED_ADVANCE") % I18n.a(base)
	return base


func _refresh_dir_pad(pname: String) -> void:
	if _dir_pad == null or not is_instance_valid(_dir_pad):
		return
	# Hunt victory / cleared-room idle only — never during fight, dungeon, or the result card.
	var hunt: bool = _manager != null and _manager.has_method("is_hunt_combat") and bool(_manager.is_hunt_combat())
	var result_open := _manager != null and _manager.has_method("is_battle_result_open") and bool(_manager.is_battle_result_open())
	var show: bool = hunt and pname == "victory" and not result_open
	if _dir_pad.has_method("refresh"):
		_dir_pad.refresh(show)


func _refresh_floor_pad(pname: String) -> void:
	if _floor_pad == null or not is_instance_valid(_floor_pad):
		return
	var dungeon: bool = _manager != null and _manager.has_method("is_dungeon_combat") and bool(_manager.is_dungeon_combat())
	var result_open := _manager != null and _manager.has_method("is_battle_result_open") and bool(_manager.is_battle_result_open())
	var run_done := _manager != null and _manager.has_method("dungeon_run_finished") and bool(_manager.dungeon_run_finished())
	var show: bool = dungeon and pname == "victory" and not result_open and not run_done
	if _floor_pad.has_method("refresh"):
		_floor_pad.refresh(show)


func _refresh_mission_pad(pname: String) -> void:
	if _mission_pad == null or not is_instance_valid(_mission_pad):
		return
	var mission: bool = _manager != null and _manager.has_method("is_mission_combat") and bool(_manager.is_mission_combat())
	var result_open := _manager != null and _manager.has_method("is_battle_result_open") and bool(_manager.is_battle_result_open())
	var show: bool = mission and pname == "victory" and not result_open
	var label := tr("COMMON_ADVANCE")
	if show and GameState != null:
		var qid := str(_manager.mission_quest_id)
		var run: Dictionary = GameState.get_mission_run(qid)
		var aq: Dictionary = GameState.get_active_quest(qid, str(run.get("village_id", "")))
		var cur := int(run.get("current_tile", 1))
		var max_t := int(run.get("tile_count", 7))
		var tile: Dictionary = GameState.mission_current_tile_def(qid)
		if (
			str(aq.get("status", "")) == "completed"
			or bool(run.get("completed", false))
			or cur >= max_t
			or str(tile.get("boss_id", "")) != ""
		):
			label = tr("COMMON_TO_TOWN")
	if _mission_pad.has_method("refresh"):
		_mission_pad.refresh(show, label)


func _refresh_result_card() -> void:
	var open := _manager != null and _manager.has_method("is_battle_result_open") and bool(_manager.is_battle_result_open())
	if open and _manager.has_method("is_last_blow_playing") and bool(_manager.is_last_blow_playing()):
		open = false
	if not open:
		if _result_card != null and is_instance_valid(_result_card):
			_result_card.visible = false
		return
	if _result_card == null or not is_instance_valid(_result_card):
		_result_card = HUNT_RESULT.new()
		_result_card.name = "HuntBattleResult"
		add_child(_result_card)
		_result_card.connect("continued", _on_result_continued)
	if _result_card.has_method("show_result"):
		_result_card.show_result(_manager.get_battle_result())


func _on_result_continued() -> void:
	if _manager and _manager.has_method("dismiss_battle_result"):
		_manager.dismiss_battle_result()
	refresh()


func _on_dir_travel(dir: String) -> void:
	if _manager and _manager.has_method("travel_hunt_direction"):
		_manager.travel_hunt_direction(dir)
	refresh()


func _on_floor_travel(delta: int) -> void:
	if _manager and _manager.has_method("travel_dungeon_floor"):
		_manager.travel_dungeon_floor(delta)
	refresh()


func _on_mission_advance() -> void:
	if _manager and _manager.has_method("travel_mission_forward"):
		_manager.travel_mission_forward()
	refresh()


func _stance_short_for(unit: Node) -> String:
	if _manager == null or not _manager.has_method("get_stance_for"):
		return tr("COMBAT_A")
	var sid := str(_manager.get_stance_for(unit))
	return str(STANCE_SHORT.get(sid, tr("COMBAT_A")))


func _tick_notes(pname: String) -> void:
	## Real time, so a note stays readable at 4x. A pause holds it.
	var now := Time.get_ticks_msec()
	var dt := clampf((now - _notes_at) / 1000.0, 0.0, 0.1)
	_notes_at = now
	if pname == "paused":
		return
	for u in _manager.get_allies() + _manager.get_enemies():
		if u != null and is_instance_valid(u):
			u.effect_notes.tick(dt)


func _note_label(font_size: int) -> Label:
	var l := UIStyle.label("", font_size, Color.WHITE)
	l.name = "EffectNote"
	l.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	l.visible = false
	return l


func _show_note(row: Node, u: Node) -> void:
	var l := row.find_child("EffectNote", true, false) as Label
	if l == null:
		return
	## Notes would hide a royal soldier's only name and bar.
	var quiet: bool = u.is_dead or (u.is_summon and str(u.summon_kind).begins_with("royal_"))
	var text: String = "" if quiet else u.effect_notes.text()
	l.visible = text != ""
	if l.get_parent() is ProgressBar: ## One-line row.
		var clear := 0.0 if l.visible else 1.0
		(l.get_parent() as ProgressBar).self_modulate.a = clear
		if u.get("is_summon"):
			(row.find_child("NameLabel", true, false) as Label).self_modulate.a = clear
	if text != "":
		l.text = text
		l.self_modulate = u.effect_notes.color()


func _list_structure_sig(units: Array, is_ally: bool) -> String:
	## Identity + selection/focus/stance/dead — NOT hp/mp (those update in place).
	var focus = null
	if _manager != null and _manager.has_method("get_focus_enemy"):
		focus = _manager.get_focus_enemy()
	var selected = null
	if _manager != null and _manager.has_method("get_selected_ally"):
		selected = _manager.get_selected_ally()
	var fighting := _manager != null and str(_manager.get_phase_name()) in ["fighting", "paused"]
	var parts: PackedStringArray = PackedStringArray()
	parts.append("f%d" % (1 if fighting else 0))
	for u in units:
		if u == null or not is_instance_valid(u):
			continue
		var dead: bool = bool(u.is_dead)
		var is_focus: bool = (not is_ally and focus != null and u == focus)
		var is_selected: bool = (is_ally and selected != null and u == selected)
		var stance := _stance_short_for(u) if is_ally and not dead else "-"
		parts.append("%d:%d:%d:%d:%s:%d" % [
			u.get_instance_id(),
			1 if dead else 0,
			1 if is_focus else 0,
			1 if is_selected else 0,
			stance,
			_level_of(u) if is_ally else 0,
		])
	return "|".join(parts)


func _sync_unit_list(box: VBoxContainer, units: Array, is_ally: bool) -> void:
	var sig := _list_structure_sig(units, is_ally)
	var prev := _party_list_sig if is_ally else _enemy_list_sig
	if sig != prev:
		if is_ally:
			_party_list_sig = sig
		else:
			_enemy_list_sig = sig
		_fill_list(box, units, is_ally)
		return
	_update_list_vitals(box, units, is_ally)


func _update_list_vitals(box: VBoxContainer, units: Array, is_ally: bool) -> void:
	var valid: Array = []
	for u in units:
		if u != null and is_instance_valid(u):
			valid.append(u)
	var idx := 0
	for child in box.get_children():
		if idx >= valid.size():
			break
		var u: Node = valid[idx]
		idx += 1
		var hp_bar := child.find_child("HpBar", true, false) as ProgressBar
		var hp_l := child.find_child("HpLabel", true, false) as Label
		if hp_bar:
			hp_bar.max_value = maxf(1.0, float(u.hp_max))
			hp_bar.value = float(u.hp)
		_show_note(child, u)
		if hp_l:
			hp_l.text = "%d" % int(u.hp)
		if is_ally:
			var mp_bar := child.find_child("MpBar", true, false) as ProgressBar
			var mp_l := child.find_child("MpLabel", true, false) as Label
			var mp_max := float(u.get("mp_max"))
			var mp_cur := float(u.get("mp"))
			if mp_bar:
				mp_bar.max_value = maxf(1.0, mp_max)
				mp_bar.value = mp_cur
			if mp_l:
				mp_l.text = "%d" % int(mp_cur)


func _fill_list(box: VBoxContainer, units: Array, is_ally: bool) -> void:
	while box.get_child_count() > 0:
		var c := box.get_child(0)
		box.remove_child(c)
		c.queue_free()
	var focus = null
	if _manager != null and _manager.has_method("get_focus_enemy"):
		focus = _manager.get_focus_enemy()
	var selected = null
	if _manager != null and _manager.has_method("get_selected_ally"):
		selected = _manager.get_selected_ally()
	var fighting := _manager != null and str(_manager.get_phase_name()) in ["fighting", "paused"]
	var can_focus := (not is_ally and fighting)
	var can_select_ally := (is_ally and fighting)
	for u in units:
		if u == null or not is_instance_valid(u):
			continue
		var dead: bool = bool(u.is_dead)
		var is_focus: bool = (not is_ally and focus != null and u == focus)
		var is_selected: bool = (is_ally and selected != null and u == selected)
		if is_ally and not bool(u.get("is_summon")):
			box.add_child(_make_member_card(u, dead, is_selected, can_select_ally and not dead))
			continue
		var row := _make_compact_row(u, is_ally, dead, is_focus, is_selected)
		if (can_focus or can_select_ally) and not dead:
			var pick := Button.new()
			pick.flat = true
			pick.focus_mode = Control.FOCUS_NONE
			pick.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
			pick.tooltip_text = tr("COMBAT_SET_AS_FOCUS_TARGET") if can_focus else tr("COMBAT_SET_PERSONAL_STANCE")
			pick.custom_minimum_size = Vector2(220, 22)
			pick.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			if can_focus:
				pick.pressed.connect(_on_enemy_row_pressed.bind(u))
			else:
				pick.pressed.connect(_on_ally_row_pressed.bind(u))
			var highlighted := is_focus or is_selected
			var normal := StyleBoxFlat.new()
			normal.bg_color = Color(0.2, 0.32, 0.4, 0.28) if is_selected else (Color(0.35, 0.28, 0.1, 0.22) if is_focus else Color(0, 0, 0, 0))
			normal.border_color = (Color(0.45, 0.85, 1.0) if is_selected else UIStyle.GOLD_BRIGHT) if highlighted else Color(0, 0, 0, 0)
			normal.border_width_left = 2 if highlighted else 0
			normal.content_margin_left = 2
			normal.content_margin_right = 2
			normal.content_margin_top = 1
			normal.content_margin_bottom = 1
			pick.add_theme_stylebox_override("normal", normal)
			pick.add_theme_stylebox_override("hover", normal)
			pick.add_theme_stylebox_override("pressed", normal)
			pick.add_child(row)
			row.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT) ## The bar fills the panel, as it does after the fight.
			row.offset_left = 2
			row.offset_right = -2
			box.add_child(pick)
		else:
			box.add_child(row)


## 0 for units that are not guild members.
func _level_of(u: Node) -> int:
	var member: Dictionary = GameState.get_member_by_id(str(u.member_id)) if GameState else {}
	return int(member.get("level", 0))


func _unit_caption(u: Node, is_ally: bool, dead: bool, is_focus: bool, is_selected: bool) -> String:
	var prefix := ""
	if is_selected:
		prefix = "◇"
	elif is_focus:
		prefix = "▶"
	var caption := "%s%s" % I18n.a([prefix, str(u.display_name)])
	if dead:
		caption += tr("COMBAT_DOWN") if is_ally else tr("COMBAT_DEFEATED_2")
	elif is_ally:
		caption += "[%s]" % I18n.a(_stance_short_for(u))
	return caption


## Portrait on the left; name[stance] and level, HP, MP on the right.
## The card keeps one size in and out of battle, so the list does not jump on victory.
func _make_member_card(u: Node, dead: bool, is_selected: bool, can_pick: bool) -> Button:
	var face := 41.0 if _big else 34.0
	var card := Button.new()
	card.focus_mode = Control.FOCUS_NONE
	card.custom_minimum_size = Vector2(0, 51.0 if _big else 38.0) ## Just the three text lines.
	card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	for state in ["normal", "hover", "pressed"]:
		var style := StyleBoxFlat.new()
		style.bg_color = Color(UIStyle.GOLD, 0.14 if state != "normal" else 0.0)
		if is_selected:
			## Same blue as the ring under the chosen member on the field.
			style.bg_color = Color(0.45, 0.85, 1.0, 0.14)
			style.border_color = Color(0.45, 0.85, 1.0)
			style.border_width_left = 2
		card.add_theme_stylebox_override(state, style)
	if can_pick:
		card.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		card.tooltip_text = tr("COMBAT_SET_PERSONAL_STANCE")
		card.pressed.connect(_on_ally_row_pressed.bind(u))
	else:
		card.mouse_filter = Control.MOUSE_FILTER_IGNORE

	var row := HBoxContainer.new()
	row.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	row.offset_left = 5
	row.offset_right = -4
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_theme_constant_override("separation", 8)
	card.add_child(row)

	var frame := PanelContainer.new()
	var border := StyleBoxFlat.new()
	border.bg_color = UIStyle.SHADE
	border.border_color = Color(0.45, 0.85, 1.0) if is_selected else Color(UIStyle.GOLD, 0.5)
	border.set_border_width_all(2 if _big else 1)
	border.set_content_margin_all(2 if _big else 1)
	frame.add_theme_stylebox_override("panel", border)
	frame.custom_minimum_size = Vector2(face, face)
	frame.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(frame)
	var portrait := TextureRect.new()
	portrait.name = "Portrait"
	var member: Dictionary = GameState.get_member_by_id(str(u.member_id)) if GameState else {}
	var crop := AtlasTexture.new()
	crop.atlas = GUILDWAR_HUD.bake(GUILDWAR_HUD.face_path(member if not member.is_empty() else {"job": u.job}), 72, "face")
	crop.region = Rect2(5, 0, 62, 62) ## Some paintings have a white strip on the left.
	portrait.texture = crop
	portrait.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	portrait.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	portrait.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	portrait.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if dead:
		portrait.modulate = Color(0.4, 0.4, 0.45)
	frame.add_child(portrait)

	var col := VBoxContainer.new()
	col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	col.alignment = BoxContainer.ALIGNMENT_CENTER
	col.mouse_filter = Control.MOUSE_FILTER_IGNORE
	col.add_theme_constant_override("separation", 0)
	row.add_child(col)

	var head := HBoxContainer.new()
	head.mouse_filter = Control.MOUSE_FILTER_IGNORE
	head.add_theme_constant_override("separation", 4)
	col.add_child(_fixed_line(head, 17 if _big else 14))
	var name_color := UIStyle.TEXT_DIM if dead else (Color(0.55, 0.88, 1.0) if is_selected else UIStyle.TEXT)
	var name_l := UIStyle.label(_unit_caption(u, true, dead, false, is_selected), 15 if _big else 12, name_color)
	name_l.clip_text = true
	name_l.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	name_l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	name_l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	head.add_child(name_l)
	head.add_child(_note_label(14 if _big else 11))
	var level := _level_of(u)
	if level > 0:
		var level_l := UIStyle.number_label("Lv.%d" % level, 15 if _big else 11, UIStyle.TEXT_DIM if dead else UIStyle.GOLD_BRIGHT)
		level_l.name = "LevelLabel"
		level_l.mouse_filter = Control.MOUSE_FILTER_IGNORE
		head.add_child(level_l)

	col.add_child(_vital_row("Hp", float(u.hp), float(u.hp_max), UIStyle.OK, UIStyle.TEXT))
	var mp_row := _vital_row("Mp", float(u.get("mp")), float(u.get("mp_max")), Color(0.4, 0.65, 0.95), Color(0.75, 0.87, 1.0))
	if dead:
		mp_row.modulate.a = 0.45
	col.add_child(mp_row)
	return card


func _vital_row(kind: String, value: float, most: float, bar_color: Color, text_color: Color) -> Control:
	var row := HBoxContainer.new()
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_theme_constant_override("separation", 6)
	var bar := ProgressBar.new()
	bar.name = kind + "Bar"
	bar.max_value = maxf(1.0, most)
	bar.value = value
	bar.show_percentage = false
	bar.custom_minimum_size = Vector2(0, 6 if _big else 5)
	bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	UIStyle.style_bar(bar, bar_color)
	row.add_child(bar)
	var number := UIStyle.number_label("%d" % int(value), 15 if _big else 11, text_color)
	number.name = kind + "Label"
	number.custom_minimum_size.x = 44 if _big else 32
	number.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	number.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(number)
	return _fixed_line(row, 17 if _big else 12)


## The font reserves more height than its glyphs use, so three lines would not fit beside the portrait.
func _fixed_line(line: Control, height: float) -> Control:
	var holder := Control.new()
	holder.custom_minimum_size.y = height
	holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	holder.add_child(line)
	line.set_anchors_preset(Control.PRESET_HCENTER_WIDE)
	line.grow_vertical = Control.GROW_DIRECTION_BOTH
	return holder


func _make_compact_row(u: Node, is_ally: bool, dead: bool, is_focus: bool, is_selected: bool) -> HBoxContainer:
	## One-line: ◇이름[공] HP■■ 220 MP■ 45  (enemies: name HP only)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 4)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.custom_minimum_size = Vector2(0, 20)

	var dname := _unit_caption(u, is_ally, dead, is_focus, is_selected)

	var name_color := UIStyle.TEXT_DIM if dead else UIStyle.TEXT
	if is_focus and not dead:
		name_color = UIStyle.GOLD_BRIGHT
	elif is_selected and not dead:
		name_color = Color(0.55, 0.88, 1.0)
	elif not is_ally and not dead and u.has_method("_grade_name_color"):
		name_color = u._grade_name_color()
	var name_l := UIStyle.label(dname, 11, name_color)
	name_l.clip_text = true
	name_l.custom_minimum_size.x = 78 if is_ally else 70
	name_l.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	name_l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(name_l)

	var hp_bar := ProgressBar.new()
	hp_bar.name = "HpBar"
	hp_bar.min_value = 0
	hp_bar.max_value = maxf(1.0, float(u.hp_max))
	hp_bar.value = float(u.hp)
	hp_bar.show_percentage = false
	hp_bar.custom_minimum_size = Vector2(44 if is_ally else 70, 5)
	hp_bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL if not is_ally else Control.SIZE_SHRINK_BEGIN
	hp_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hp_bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	UIStyle.style_bar(hp_bar, UIStyle.OK if is_ally else UIStyle.DANGER)
	row.add_child(hp_bar)
	## No free room in one line: while a note shows, it takes the place of the bar (and a summon's name).
	## The HP number stays.
	name_l.name = "NameLabel"
	var note := _note_label(12 if _big else 11)
	note.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	hp_bar.add_child(note)
	note.set_anchors_preset(Control.PRESET_LEFT_WIDE)
	note.anchor_top = 0.5
	note.anchor_bottom = 0.5
	note.offset_top = -12
	note.offset_bottom = 12
	note.offset_left = -name_l.custom_minimum_size.x - 4.0 if is_ally else 0.0

	var hp_l := UIStyle.number_label("%d" % int(u.hp), 15 if _big else 11, UIStyle.TEXT_DIM if dead else UIStyle.TEXT)
	hp_l.name = "HpLabel"
	hp_l.custom_minimum_size.x = 40
	hp_l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(hp_l)

	if is_ally:
		var mp_max := float(u.get("mp_max"))
		var mp_cur := float(u.get("mp"))
		var mp_bar := ProgressBar.new()
		mp_bar.name = "MpBar"
		mp_bar.min_value = 0
		mp_bar.max_value = maxf(1.0, mp_max)
		mp_bar.value = mp_cur
		mp_bar.show_percentage = false
		mp_bar.custom_minimum_size = Vector2(24, 5)
		mp_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
		mp_bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		UIStyle.style_bar(mp_bar, Color(0.4, 0.65, 0.95))
		row.add_child(mp_bar)
		var mp_l := UIStyle.number_label("%d" % int(mp_cur), 15 if _big else 11, Color(0.75, 0.87, 1.0))
		mp_l.name = "MpLabel"
		mp_l.custom_minimum_size.x = 24
		mp_l.mouse_filter = Control.MOUSE_FILTER_IGNORE
		row.add_child(mp_l)

	return row


func _stance_tooltip(stance_id: String) -> String:
	match stance_id:
		"aggressive":
			return tr("COMBAT_ATTACK_STANCE_DAMAGE_FIRST_HEAL_LATER")
		"defensive":
			return tr("COMBAT_DEFEND_STANCE_TANK_TAUNTS_ALLIES_KEEP")
		"heal_focus":
			return tr("COMBAT_HEAL_FIRST_HEALERS_PUT_RECOVERY_FIRST")
		"retreat":
			return tr("COMBAT_RETREAT_FALL_BACK_PERSONAL_FULL_WITHDRAWA")
		_:
			return ""


func _refresh_tactics(pname: String) -> void:
	var fighting := pname == "fighting" or pname == "paused"
	if _tactic_btn != null:
		var tactic := str(_manager.get_party_tactic())
		_tactic_btn.text = _tactic_caption(tactic)
		_tactic_btn.tooltip_text = tr(PartyTactics.HINTS[tactic])
		_tactic_btn.disabled = not fighting
	_all_label.add_theme_color_override("font_color", Color(UIStyle.TEXT_DIM, 1.0 if fighting else 0.6))
	var stance := "aggressive"
	if _manager != null and _manager.has_method("get_party_stance"):
		stance = str(_manager.get_party_stance())
	for sid in _stance_buttons.keys():
		var btn: Button = _stance_buttons[sid]
		if btn == null or not is_instance_valid(btn):
			continue
		btn.disabled = not fighting
		btn.set_pressed_no_signal(fighting and sid == stance)
		_mark(btn, fighting and sid == stance)

	var focus = null
	if _manager != null and _manager.has_method("get_focus_enemy"):
		focus = _manager.get_focus_enemy()
	if _focus_label:
		if focus != null and is_instance_valid(focus):
			_focus_label.text = tr("COMBAT_FOCUS_2") % I18n.a(str(focus.display_name))
			_focus_label.add_theme_color_override("font_color", UIStyle.GOLD_BRIGHT)
		else:
			_focus_label.text = tr("COMBAT_FOCUS")
			_focus_label.add_theme_color_override("font_color", UIStyle.TEXT_DIM)
	## Without a target the label is short, and the status text gets the room.
	var focus_width := (130.0 if _big else 100.0) if focus != null else ceilf(_text_width(_focus_label, _focus_label.get_theme_font_size("font_size")))
	if _focus_label.custom_minimum_size.x != focus_width:
		_focus_label.custom_minimum_size.x = focus_width
	if _clear_focus_btn:
		_clear_focus_btn.visible = fighting and focus != null

	_refresh_ally_panel(fighting)


func _refresh_ally_panel(fighting: bool) -> void:
	if _ally_panel == null:
		return
	var ally = null
	if _manager != null and _manager.has_method("get_selected_ally"):
		ally = _manager.get_selected_ally()
	var show := fighting and ally != null and is_instance_valid(ally)
	var was_visible := _ally_panel.visible
	_ally_panel.visible = show
	if was_visible != show:
		_layout_chrome()
	if not show:
		return
	if _ally_title:
		_ally_title.text = tr("COMBAT_PERSONAL_2") % I18n.a(str(ally.display_name))
	var effective := "aggressive"
	if _manager.has_method("get_stance_for"):
		effective = str(_manager.get_stance_for(ally))
	var has_override := false
	if _manager.has_method("has_ally_stance_override"):
		has_override = bool(_manager.has_ally_stance_override(ally))
	for sid in _ally_stance_buttons.keys():
		var btn: Button = _ally_stance_buttons[sid]
		if btn == null or not is_instance_valid(btn):
			continue
		btn.disabled = not fighting
		btn.set_pressed_no_signal(sid == effective)
		_mark(btn, sid == effective)
	if _ally_follow_btn:
		_ally_follow_btn.disabled = not has_override
		_ally_follow_btn.add_theme_color_override(
			"font_color",
			UIStyle.TEXT_DIM if not has_override else UIStyle.TEXT
		)


func _tactic_caption(id: String) -> String:
	return tr("TACTIC_BUTTON") % I18n.a(tr(PartyTactics.LABELS[id])) + " ▼"


func _open_tactic_menu() -> void:
	PartyTactics.fill_menu(_tactic_menu, _manager.tactic_kinds(), _manager.get_party_tactic(), tr)
	var at := _tactic_btn.get_screen_transform() * Vector2(0, _tactic_btn.size.y + 14) ## Clear of the bar's edge.
	_tactic_menu.reset_size()
	_tactic_menu.popup(Rect2i(Vector2i(at), Vector2i.ZERO))


func _on_stance_pressed(stance_id: String) -> void:
	if _manager and _manager.has_method("set_party_stance"):
		_manager.set_party_stance(stance_id)
	refresh()


func _on_ally_stance_pressed(stance_id: String) -> void:
	if _manager == null or not _manager.has_method("set_ally_stance"):
		return
	var ally = _manager.get_selected_ally() if _manager.has_method("get_selected_ally") else null
	if ally == null:
		return
	_manager.set_ally_stance(ally, stance_id)
	refresh()


func _on_ally_follow_party() -> void:
	if _manager == null or not _manager.has_method("clear_ally_stance"):
		return
	var ally = _manager.get_selected_ally() if _manager.has_method("get_selected_ally") else null
	if ally == null:
		return
	_manager.clear_ally_stance(ally)
	refresh()


func _on_ally_close() -> void:
	if _manager and _manager.has_method("clear_selected_ally"):
		_manager.clear_selected_ally()
	refresh()


func _on_ally_row_pressed(ally: Node) -> void:
	if _manager and _manager.has_method("select_ally"):
		_manager.select_ally(ally)
	refresh()


func _on_enemy_row_pressed(enemy: Node) -> void:
	if _manager and _manager.has_method("set_focus_enemy"):
		_manager.set_focus_enemy(enemy)
	refresh()


func _on_clear_focus() -> void:
	if _manager and _manager.has_method("clear_focus_enemy"):
		_manager.clear_focus_enemy()
	refresh()


func _refresh_speed_btn() -> void:
	if _speed_btn == null:
		return
	var spd := 1.0
	if _manager != null:
		# Show selected multiplier even while paused (stored combat_speed).
		spd = float(_manager.get("combat_speed"))
		if spd < 0.5:
			spd = 1.0
	_speed_btn.text = tr("COMBAT_SPEED") % int(round(spd))
	_speed_btn.disabled = false


func _refresh_auto_move_btn() -> void:
	if _auto_move_btn == null:
		return
	var on := GameState != null and bool(GameState.auto_move_enabled)
	_auto_move_btn.text = tr("COMBAT_AUTO_MOVE_ON") if on else tr("COMBAT_AUTO_MOVE_3")
	_auto_move_btn.disabled = false
	_mark(_auto_move_btn, on)


func _on_auto_move_toggle() -> void:
	if GameState == null:
		return
	GameState.toggle_auto_move()
	_refresh_auto_move_btn()
	refresh()


func _on_speed() -> void:
	if _manager and _manager.has_method("cycle_combat_speed"):
		_manager.cycle_combat_speed()
		_refresh_speed_btn()
		refresh()


func _on_pause() -> void:
	if _manager:
		_manager.toggle_pause()
		refresh()


func _on_town() -> void:
	if _manager:
		_manager.return_to_town()
