extends CanvasLayer

## Combat HUD: status, party/enemy HP, log, pause / return.
## Hunting: small maze minimap (top-left) + expanded modal.
## Dungeon: compact vertical floor minimap (top-left) — no maze travel.

const HUNT_MINIMAP := preload("res://scripts/exploration/hunt_minimap.gd")
const HUNT_MODAL := preload("res://scripts/exploration/hunt_map_modal.gd")
const HUNT_DIR_PAD := preload("res://scripts/exploration/hunt_direction_pad.gd")
const DUNGEON_MINIMAP := preload("res://scripts/dungeon/dungeon_minimap.gd")
const HUNT_RESULT := preload("res://scripts/combat/hunt_battle_result.gd")
const ITEM_SLOTS := preload("res://scripts/combat/combat_item_slots.gd")

var _manager: Node = null
var _root: Control
var _status: Label
var _party_box: VBoxContainer
var _enemy_box: VBoxContainer
var _log: RichTextLabel
var _pause_btn: Button
var _town_btn: Button
var _speed_btn: Button
var _auto_label: Label
var _hunt_mini: Control = null
var _dungeon_mini: Control = null
var _modal: CanvasLayer = null
var _dir_pad: Control = null
var _boss_hud: Control = null
var _result_card: Control = null
var _item_slots: Control = null
var _tactics_row: HBoxContainer = null
var _stance_buttons: Dictionary = {}
var _focus_label: Label = null
var _clear_focus_btn: Button = null
var _ally_panel: PanelContainer = null
var _ally_title: Label = null
var _ally_stance_buttons: Dictionary = {}
var _ally_follow_btn: Button = null
var _ally_close_btn: Button = null
var _tactics_hint: Label = null

const BOSS_HUD := preload("res://scripts/combat/boss_hud.gd")
const STANCE_LABELS := {
	"aggressive": "공격",
	"defensive": "방어",
	"heal_focus": "치유우선",
	"retreat": "후퇴",
}


func setup(manager: Node) -> void:
	_manager = manager
	_build()
	if _manager and _manager.has_method("get_active_boss"):
		bind_boss(_manager.get_active_boss())
	refresh()


func bind_boss(boss: Node) -> void:
	if _boss_hud == null:
		return
	if _boss_hud.has_method("bind_boss"):
		_boss_hud.bind_boss(boss)


func _build() -> void:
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
	top.add_theme_stylebox_override("panel", UIStyle.panel_style())
	_root.add_child(top)

	var top_row := HBoxContainer.new()
	top_row.add_theme_constant_override("separation", 12)
	top.add_child(top_row)

	_status = UIStyle.label("전투 중", 18, UIStyle.GOLD_BRIGHT)
	_status.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_status.clip_text = true
	top_row.add_child(_status)

	_auto_label = UIStyle.label("자동전투", 15, UIStyle.OK)
	top_row.add_child(_auto_label)

	_focus_label = UIStyle.label("집중: —", 14, UIStyle.TEXT_DIM)
	_focus_label.clip_text = true
	_focus_label.custom_minimum_size.x = 120
	top_row.add_child(_focus_label)

	_clear_focus_btn = Button.new()
	_clear_focus_btn.text = "집중해제"
	_clear_focus_btn.tooltip_text = "집중 공격 대상 해제"
	_clear_focus_btn.visible = false
	UIStyle.apply_button(_clear_focus_btn)
	_clear_focus_btn.pressed.connect(_on_clear_focus)
	top_row.add_child(_clear_focus_btn)

	_speed_btn = Button.new()
	_speed_btn.text = "속도 ×1"
	_speed_btn.tooltip_text = "전투 속도 순환 (1x → 2x → 4x)"
	UIStyle.apply_button(_speed_btn)
	_speed_btn.pressed.connect(_on_speed)
	top_row.add_child(_speed_btn)

	_pause_btn = Button.new()
	_pause_btn.text = "일시정지 (Esc)"
	UIStyle.apply_button(_pause_btn)
	_pause_btn.pressed.connect(_on_pause)
	top_row.add_child(_pause_btn)

	_town_btn = Button.new()
	_town_btn.text = "던전으로" if (_manager and _manager.has_method("is_dungeon_combat") and _manager.is_dungeon_combat()) else "마을로"
	UIStyle.apply_button(_town_btn)
	_town_btn.pressed.connect(_on_town)
	top_row.add_child(_town_btn)
	_refresh_speed_btn()

	# Right status panel
	var right := PanelContainer.new()
	right.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	right.anchor_left = 1.0
	right.anchor_right = 1.0
	right.anchor_top = 0.0
	right.anchor_bottom = 1.0
	right.offset_left = -268
	right.offset_right = -10
	right.offset_top = 72
	right.offset_bottom = -204
	right.add_theme_stylebox_override("panel", UIStyle.panel_style())
	_root.add_child(right)

	var right_scroll := ScrollContainer.new()
	right_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	right_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	right.add_child(right_scroll)

	var right_col := VBoxContainer.new()
	right_col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right_col.add_theme_constant_override("separation", 6)
	right_scroll.add_child(right_col)
	right_col.add_child(UIStyle.label("파티", 15, UIStyle.GOLD_BRIGHT))
	_party_box = VBoxContainer.new()
	_party_box.add_theme_constant_override("separation", 4)
	_party_box.custom_minimum_size.x = 220
	right_col.add_child(_party_box)
	right_col.add_child(UIStyle.label("적", 15, UIStyle.DANGER))
	_enemy_box = VBoxContainer.new()
	_enemy_box.add_theme_constant_override("separation", 4)
	_enemy_box.custom_minimum_size.x = 220
	right_col.add_child(_enemy_box)

	# Personal stance chips (shown when an ally is selected).
	_ally_panel = PanelContainer.new()
	_ally_panel.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	_ally_panel.anchor_left = 0.0
	_ally_panel.anchor_right = 1.0
	_ally_panel.anchor_top = 1.0
	_ally_panel.anchor_bottom = 1.0
	_ally_panel.offset_left = 12
	_ally_panel.offset_right = -278
	_ally_panel.offset_top = -196
	_ally_panel.offset_bottom = -148
	_ally_panel.add_theme_stylebox_override("panel", UIStyle.panel_style(true))
	_ally_panel.visible = false
	_root.add_child(_ally_panel)

	var ally_row := HBoxContainer.new()
	ally_row.add_theme_constant_override("separation", 8)
	_ally_panel.add_child(ally_row)
	_ally_title = UIStyle.label("개인", 14, UIStyle.GOLD_BRIGHT)
	_ally_title.custom_minimum_size.x = 90
	_ally_title.clip_text = true
	ally_row.add_child(_ally_title)
	_ally_stance_buttons.clear()
	var ally_group := ButtonGroup.new()
	for sid in ["aggressive", "defensive", "heal_focus", "retreat"]:
		var abtn := Button.new()
		abtn.text = str(STANCE_LABELS.get(sid, sid))
		abtn.toggle_mode = true
		abtn.button_group = ally_group
		abtn.focus_mode = Control.FOCUS_NONE
		abtn.tooltip_text = "이 멤버만 " + _stance_tooltip(sid)
		UIStyle.apply_button(abtn)
		var acid: String = sid
		abtn.pressed.connect(func(): _on_ally_stance_pressed(acid))
		ally_row.add_child(abtn)
		_ally_stance_buttons[sid] = abtn
	_ally_follow_btn = Button.new()
	_ally_follow_btn.text = "파티따름"
	_ally_follow_btn.tooltip_text = "개인 성향 해제 — 파티 전술을 따름"
	_ally_follow_btn.focus_mode = Control.FOCUS_NONE
	UIStyle.apply_button(_ally_follow_btn)
	_ally_follow_btn.pressed.connect(_on_ally_follow_party)
	ally_row.add_child(_ally_follow_btn)
	_ally_close_btn = Button.new()
	_ally_close_btn.text = "닫기"
	_ally_close_btn.focus_mode = Control.FOCUS_NONE
	UIStyle.apply_button(_ally_close_btn)
	_ally_close_btn.pressed.connect(_on_ally_close)
	ally_row.add_child(_ally_close_btn)

	# Tactics bar (party-wide stance). Focus is set by clicking enemies.
	var tactics_panel := PanelContainer.new()
	tactics_panel.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	tactics_panel.anchor_left = 0.0
	tactics_panel.anchor_right = 1.0
	tactics_panel.anchor_top = 1.0
	tactics_panel.anchor_bottom = 1.0
	tactics_panel.offset_left = 12
	tactics_panel.offset_right = -278
	tactics_panel.offset_top = -148
	tactics_panel.offset_bottom = -100
	tactics_panel.add_theme_stylebox_override("panel", UIStyle.panel_style())
	_root.add_child(tactics_panel)

	_tactics_row = HBoxContainer.new()
	_tactics_row.add_theme_constant_override("separation", 8)
	tactics_panel.add_child(_tactics_row)
	_tactics_row.add_child(UIStyle.label("전원", 14, UIStyle.GOLD_BRIGHT))
	_stance_buttons.clear()
	var stance_group := ButtonGroup.new()
	for sid in ["aggressive", "defensive", "heal_focus", "retreat"]:
		var btn := Button.new()
		btn.text = str(STANCE_LABELS.get(sid, sid))
		btn.toggle_mode = true
		btn.button_group = stance_group
		btn.focus_mode = Control.FOCUS_NONE
		btn.tooltip_text = "전원 적용 — " + _stance_tooltip(sid)
		UIStyle.apply_button(btn)
		var captured: String = sid
		btn.pressed.connect(func(): _on_stance_pressed(captured))
		_tactics_row.add_child(btn)
		_stance_buttons[sid] = btn
	_tactics_hint = UIStyle.label("아군=개인 / 적=집중", 12, UIStyle.TEXT_DIM)
	_tactics_hint.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_tactics_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_tactics_row.add_child(_tactics_hint)

	# Bottom log
	var bottom := PanelContainer.new()
	bottom.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	bottom.anchor_left = 0.0
	bottom.anchor_right = 1.0
	bottom.anchor_top = 1.0
	bottom.anchor_bottom = 1.0
	bottom.offset_left = 12
	bottom.offset_right = -278
	bottom.offset_top = -94
	bottom.offset_bottom = -10
	bottom.add_theme_stylebox_override("panel", UIStyle.panel_style())
	_root.add_child(bottom)

	_log = RichTextLabel.new()
	_log.fit_content = false
	_log.scroll_active = true
	_log.scroll_following = true
	_log.bbcode_enabled = false
	_log.custom_minimum_size = Vector2(0, 54)
	_log.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_log.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_log.add_theme_font_size_override("normal_font_size", 13)
	_log.add_theme_color_override("default_color", UIStyle.TEXT_DIM)
	UIStyle.apply_font(_log, 13)
	bottom.add_child(_log)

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

	_attach_minimap()


func _attach_minimap() -> void:
	var mobile := UIStyle.is_mobile_like() if UIStyle else false
	var mini_size := Vector2(112, 112) if mobile else Vector2(132, 132)
	if _manager and _manager.has_method("is_dungeon_combat") and _manager.is_dungeon_combat():
		_dungeon_mini = DUNGEON_MINIMAP.new()
		_dungeon_mini.position = Vector2(14, 72)
		_dungeon_mini.size = Vector2(120 if mobile else 132, 200 if mobile else 220)
		_dungeon_mini.custom_minimum_size = _dungeon_mini.size
		_dungeon_mini.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_root.add_child(_dungeon_mini)
		_dungeon_mini.setup(str(_manager.dungeon_id))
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
				_status.text = "던전 전투 — %d층" % int(_manager.dungeon_floor)
			elif _manager.has_method("is_hunt_combat") and _manager.is_hunt_combat():
				var room: Dictionary = GameState.get_current_hunt_room()
				_status.text = "사냥 — %s" % str(room.get("name", "탐험"))
			else:
				_status.text = "전투 중 — Phase 2-2"
			_status.add_theme_color_override("font_color", UIStyle.GOLD_BRIGHT)
			_pause_btn.disabled = false
			_pause_btn.text = "일시정지 (Esc)"
		"paused":
			_status.text = "일시정지"
			_status.add_theme_color_override("font_color", UIStyle.TEXT)
			_pause_btn.disabled = false
			_pause_btn.text = "재개 (Esc)"
		"victory":
			if _manager.has_method("is_dungeon_combat") and _manager.is_dungeon_combat():
				_status.text = "승리! — 층 클리어"
			elif _manager.has_method("is_hunt_combat") and _manager.is_hunt_combat():
				_status.text = "승리! — 방 클리어 (화살표로 이동)"
			elif _manager.has_method("is_special_encounter") and _manager.is_special_encounter():
				_status.text = "승리! — 특수 조우 클리어"
			else:
				_status.text = "승리!"
			_status.add_theme_color_override("font_color", UIStyle.OK)
			_pause_btn.disabled = true
		"defeat":
			_status.text = "패배"
			_status.add_theme_color_override("font_color", UIStyle.DANGER)
			_pause_btn.disabled = true

	_fill_list(_party_box, _manager.get_allies(), true)
	_fill_list(_enemy_box, _manager.get_enemies(), false)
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
	_refresh_speed_btn()
	_refresh_tactics(pname)


func _refresh_dir_pad(pname: String) -> void:
	if _dir_pad == null or not is_instance_valid(_dir_pad):
		return
	# Hunt victory / cleared-room idle only — never during fight, dungeon, or the result card.
	var hunt: bool = _manager != null and _manager.has_method("is_hunt_combat") and bool(_manager.is_hunt_combat())
	var result_open := _manager != null and _manager.has_method("is_battle_result_open") and bool(_manager.is_battle_result_open())
	var show: bool = hunt and pname == "victory" and not result_open
	if _dir_pad.has_method("refresh"):
		_dir_pad.refresh(show)


func _refresh_result_card() -> void:
	var open := _manager != null and _manager.has_method("is_battle_result_open") and bool(_manager.is_battle_result_open())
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
		var dname: String = str(u.display_name)
		var is_focus: bool = (not is_ally and focus != null and u == focus)
		var is_selected: bool = (is_ally and selected != null and u == selected)
		var override_stance := ""
		if is_ally and _manager != null and _manager.has_method("has_ally_stance_override") and _manager.has_ally_stance_override(u):
			if _manager.has_method("get_stance_for"):
				override_stance = str(_manager.get_stance_for(u))
		if not is_ally and dead:
			dname += " (처치)"
		elif is_ally and dead:
			dname += " (불능)"
		elif is_focus:
			dname = "▶ " + dname
		elif is_selected:
			dname = "◇ " + dname
		if override_stance != "":
			dname += " [%s]" % str(STANCE_LABELS.get(override_stance, override_stance))

		var col := VBoxContainer.new()
		col.add_theme_constant_override("separation", 1)
		col.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var name_color := UIStyle.TEXT_DIM if dead else UIStyle.TEXT
		if is_focus and not dead:
			name_color = UIStyle.GOLD_BRIGHT
		elif is_selected and not dead:
			name_color = Color(0.55, 0.88, 1.0)
		elif override_stance != "" and not dead:
			name_color = Color(0.7, 0.85, 1.0)
		var name_l := UIStyle.label(dname, 12, name_color)
		name_l.clip_text = true
		name_l.mouse_filter = Control.MOUSE_FILTER_IGNORE
		col.add_child(name_l)

		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 6)
		row.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var bar := ProgressBar.new()
		bar.min_value = 0
		bar.max_value = float(u.hp_max)
		bar.value = float(u.hp)
		bar.show_percentage = false
		bar.custom_minimum_size = Vector2(120, 12)
		bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
		row.add_child(bar)
		var hp_l := UIStyle.label("%d/%d" % [int(u.hp), int(u.hp_max)], 11, UIStyle.TEXT_DIM)
		hp_l.custom_minimum_size.x = 64
		hp_l.mouse_filter = Control.MOUSE_FILTER_IGNORE
		row.add_child(hp_l)
		col.add_child(row)

		if (can_focus or can_select_ally) and not dead:
			var pick := Button.new()
			pick.flat = true
			pick.focus_mode = Control.FOCUS_NONE
			pick.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
			pick.tooltip_text = "집중 공격 대상으로 지정" if can_focus else "개인 성향 지정"
			pick.custom_minimum_size = Vector2(220, 34)
			pick.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			if can_focus:
				pick.pressed.connect(_on_enemy_row_pressed.bind(u))
			else:
				pick.pressed.connect(_on_ally_row_pressed.bind(u))
			var highlighted := is_focus or is_selected
			var normal := StyleBoxFlat.new()
			normal.bg_color = Color(0.2, 0.32, 0.4, 0.28) if is_selected else (Color(0.35, 0.28, 0.1, 0.22) if is_focus else Color(0, 0, 0, 0))
			normal.border_color = (Color(0.45, 0.85, 1.0) if is_selected else UIStyle.GOLD_BRIGHT) if highlighted else Color(0, 0, 0, 0)
			normal.set_border_width_all(1 if highlighted else 0)
			normal.set_corner_radius_all(4)
			normal.content_margin_left = 4
			normal.content_margin_right = 4
			normal.content_margin_top = 2
			normal.content_margin_bottom = 2
			pick.add_theme_stylebox_override("normal", normal)
			pick.add_theme_stylebox_override("hover", normal)
			pick.add_theme_stylebox_override("pressed", normal)
			pick.add_child(col)
			box.add_child(pick)
		else:
			box.add_child(col)


func _stance_tooltip(stance_id: String) -> String:
	match stance_id:
		"aggressive":
			return "공격 태세 — 딜 우선, 힐 임계 완화"
		"defensive":
			return "방어 태세 — 탱커 도발·아군 거리 유지"
		"heal_focus":
			return "치유 우선 — 힐러 회복 최우선"
		"retreat":
			return "후퇴 — 백업(개인) / 전원 철수(파티)"
		_:
			return ""


func _refresh_tactics(pname: String) -> void:
	var fighting := pname == "fighting" or pname == "paused"
	var stance := "aggressive"
	if _manager != null and _manager.has_method("get_party_stance"):
		stance = str(_manager.get_party_stance())
	for sid in _stance_buttons.keys():
		var btn: Button = _stance_buttons[sid]
		if btn == null or not is_instance_valid(btn):
			continue
		btn.disabled = not fighting
		btn.set_pressed_no_signal(fighting and sid == stance)
		if sid == stance and fighting:
			btn.add_theme_color_override("font_color", UIStyle.GOLD_BRIGHT)
		else:
			btn.add_theme_color_override("font_color", UIStyle.TEXT)

	var focus = null
	if _manager != null and _manager.has_method("get_focus_enemy"):
		focus = _manager.get_focus_enemy()
	if _focus_label:
		if focus != null and is_instance_valid(focus):
			_focus_label.text = "집중: %s" % str(focus.display_name)
			_focus_label.add_theme_color_override("font_color", UIStyle.GOLD_BRIGHT)
		else:
			_focus_label.text = "집중: —"
			_focus_label.add_theme_color_override("font_color", UIStyle.TEXT_DIM)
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
	_ally_panel.visible = show
	if not show:
		return
	if _ally_title:
		_ally_title.text = str(ally.display_name)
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
		if sid == effective:
			btn.add_theme_color_override("font_color", UIStyle.GOLD_BRIGHT)
		else:
			btn.add_theme_color_override("font_color", UIStyle.TEXT)
	if _ally_follow_btn:
		_ally_follow_btn.disabled = not has_override
		_ally_follow_btn.add_theme_color_override(
			"font_color",
			UIStyle.TEXT_DIM if not has_override else UIStyle.TEXT
		)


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
	_speed_btn.text = "속도 ×%d" % int(round(spd))
	_speed_btn.disabled = false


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
