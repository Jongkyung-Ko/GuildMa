extends Control

## Guild war screen: pick 1-3 formed parties, command the fight, show the result.

const FieldScript := preload("res://scripts/guildwar/guildwar_field.gd")
const SpeechScript := preload("res://scripts/guildwar/guildwar_speech.gd")
const HudScript := preload("res://scripts/guildwar/guildwar_hud.gd")

var village_id := ""
var level := 0
var field = null
var speech = null
var hud = null
var picked: Array = []

var _rows: Array = []
var _enemy_name := ""
var _village_name := ""
var _setup_layer: Control = null
var _pick_buttons: Dictionary = {}
var _start_btn: Button = null
var _hint: Label = null
var _dialog: Control = null


func _ready() -> void:
	village_id = str(get_tree().root.get_meta("guildwar_village_id", "moonshadow"))
	level = GuildwarSetup.opponent_level(GameState, village_id)
	_enemy_name = GameState.get_occupying_guild_name(GuildwarSetup.castle_of(GameState, village_id))
	_village_name = str(GameState.village_content_summary(village_id).get("village_name_ko", village_id))
	_rows = GuildwarSetup.player_party_rows(GameState)
	for row in _rows:
		if bool(row.has_lord) and str(row.reason) == "":
			picked = [row.id]
	_build_setup()


func _place(node: Control, left: float, top: float, right: float, bottom: float, anchors := [0.0, 0.0, 1.0, 1.0]) -> void:
	node.anchor_left = anchors[0]
	node.anchor_top = anchors[1]
	node.anchor_right = anchors[2]
	node.anchor_bottom = anchors[3]
	node.offset_left = left
	node.offset_top = top
	node.offset_right = right
	node.offset_bottom = bottom


func _button(text: String, cb: Callable, font_size: int = 19) -> Button:
	var b := Button.new()
	b.text = text
	b.focus_mode = Control.FOCUS_NONE
	UIStyle.apply_button(b)
	b.add_theme_font_size_override("font_size", font_size)
	b.pressed.connect(cb)
	return b


# --- Party selection ---

func _build_setup() -> void:
	_setup_layer = Control.new()
	_setup_layer.set_anchors_preset(PRESET_FULL_RECT)
	add_child(_setup_layer)
	var back := ColorRect.new()
	back.color = Color(0.08, 0.11, 0.09)
	back.set_anchors_preset(PRESET_FULL_RECT)
	_setup_layer.add_child(back)
	var panel := UIStyle.make_panel(true)
	_place(panel, 40, 24, -40, -24)
	_setup_layer.add_child(panel)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 10)
	panel.add_child(box)
	box.add_child(UIStyle.label("길드전 — %s" % _village_name, 30, UIStyle.GOLD_BRIGHT))
	box.add_child(UIStyle.label("상대 길드: %s   Lv.%d   5인 파티 3개" % [_enemy_name, level], 21))
	box.add_child(UIStyle.label("참전할 파티를 1개에서 3개까지 고르세요. 파티는 길드 메뉴에서 편성합니다.", 19, UIStyle.TEXT_DIM))
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	box.add_child(scroll)
	var list := VBoxContainer.new()
	list.size_flags_horizontal = SIZE_EXPAND_FILL
	list.add_theme_constant_override("separation", 8)
	scroll.add_child(list)
	for row in _rows:
		var names: PackedStringArray = []
		for m in row.members:
			names.append("%s %s Lv.%d" % [UIStyle.job_name(str(m.get("job", ""))), str(m.get("name", "")), int(m.get("level", 1))])
		var text := "%s   %s" % [row.label, ", ".join(names)]
		if int(row.injured) > 0:
			text += "   (부상 %d명 제외)" % row.injured
		if str(row.reason) != "":
			text += "   — %s" % row.reason
		var b := _button(text, _toggle_party.bind(row.id), 18)
		b.toggle_mode = true
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		b.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		b.custom_minimum_size.y = 66
		b.disabled = str(row.reason) != ""
		_pick_buttons[row.id] = b
		list.add_child(b)
	_hint = UIStyle.label("", 19, UIStyle.DANGER)
	box.add_child(_hint)
	var foot := HBoxContainer.new()
	foot.add_theme_constant_override("separation", 14)
	box.add_child(foot)
	var leave := _button("돌아가기", _leave, 21)
	leave.custom_minimum_size = Vector2(180, 58)
	foot.add_child(leave)
	_start_btn = _button("전투 시작", start_battle, 22)
	_start_btn.size_flags_horizontal = SIZE_EXPAND_FILL
	_start_btn.custom_minimum_size.y = 58
	foot.add_child(_start_btn)
	_refresh_setup()


func _toggle_party(pid: String) -> void:
	if picked.has(pid):
		picked.erase(pid)
	else:
		picked.append(pid)
	_refresh_setup()


func _refresh_setup() -> void:
	for pid in _pick_buttons:
		var b: Button = _pick_buttons[pid]
		b.set_pressed_no_signal(picked.has(pid))
		b.add_theme_stylebox_override("normal", UIStyle.panel_style(picked.has(pid)))
		b.add_theme_stylebox_override("pressed", UIStyle.panel_style(true))
	var why := GuildwarSetup.start_block_reason(_rows, picked) if level > 0 else "이 마을에는 길드전이 없습니다."
	_hint.text = why
	_start_btn.disabled = why != ""
	_start_btn.text = "전투 시작 (%d개 파티)" % picked.size()


func start_battle() -> void:
	if GuildwarSetup.start_block_reason(_rows, picked) != "" or level <= 0:
		return
	var parties: Array = []
	for row in _rows: ## Rows keep the lord's party first.
		if picked.has(row.id):
			parties.append({"members": row.members, "label": row.label})
	_setup_layer.queue_free()
	_setup_layer = null
	GameState.grant_starter_basic_potions(3) ## Same starter potions as the siege tray.
	field = FieldScript.new()
	add_child(field)
	field.setup(parties, GuildwarSetup.opponent_parties(GameState, village_id), _field_rect())
	speech = SpeechScript.new()
	add_child(speech)
	speech.setup(field)
	speech.left_edge = HudScript.left_width(get_viewport_rect().size) + 8.0
	hud = HudScript.new()
	add_child(hud)
	hud.setup(field, GameState.guild_name, "%s Lv.%d" % [_enemy_name, level], "%s 길드전" % _village_name, FieldScript.PARTY_COLORS)
	hud.order_pressed.connect(_on_order)
	hud.policy_pressed.connect(func(policy): field.set_lord_policy("atk", policy))
	hud.all_front_pressed.connect(func(): field.order_all_front("atk"))
	hud.retreat_pressed.connect(_ask_retreat)
	hud.speed_pressed.connect(_cycle_speed)
	hud.item_used.connect(_on_item)
	field.finished.connect(_on_finished)
	AudioManager.on_enter_siege()
	field.begin()


# --- Commands ---

func _on_order(party: int, order: String) -> void:
	if field.give_order("atk", party, order) == "retreat":
		_ask_retreat()


func _ask_retreat() -> void:
	if field.outcome != "" or _dialog != null:
		return
	field.fighting = false
	_dialog = _popup("퇴각할까요?", "모든 파티가 후방으로 물러나면 길드전이 끝납니다.", [
		["퇴각", func(): _close_dialog(); field.fighting = true; field.rout("atk")],
		["계속 싸우기", func(): _close_dialog(); field.fighting = true],
	])


func _on_item(item_id: String, target) -> void:
	var result: Dictionary = field.use_item(item_id, target)
	hud.notice(str(result.get("message", result.get("reason", ""))))


func _cycle_speed() -> void:
	field.speed = 2.0 if field.speed < 1.5 else 1.0


func _field_rect() -> Rect2:
	var view := get_viewport_rect().size
	var left: float = HudScript.left_width(view)
	return Rect2(left + 34, HudScript.TOP_H + 100, view.x - left - 68, view.y - HudScript.TOP_H - HudScript.BOTTOM_H - 124)


func _notification(what: int) -> void:
	if what == NOTIFICATION_RESIZED and field != null:
		field.rect = _field_rect()
		speech.left_edge = HudScript.left_width(get_viewport_rect().size) + 8.0


# --- Result ---

func _on_finished(kind: String, reason: String) -> void:
	var hurt: int = GameState.mark_members_injured(field.fallen_ids("atk"), "길드전")
	await get_tree().create_timer(1.6).timeout
	var title: String = {"victory": "승리", "defeat": "패배", "retreat": "퇴각"}[kind]
	var body := reason
	if hurt > 0:
		body += "\n빈사 %d명은 의무실에서 치료해야 합니다." % hurt
	_dialog = _popup(title, body, [["나가기", _leave]])


func _popup(title: String, body: String, actions: Array) -> Control:
	var layer := ColorRect.new()
	layer.color = Color(0, 0, 0, 0.55)
	layer.set_anchors_preset(PRESET_FULL_RECT)
	layer.z_index = 200
	add_child(layer)
	var center := CenterContainer.new()
	center.set_anchors_preset(PRESET_FULL_RECT)
	layer.add_child(center)
	var panel := UIStyle.make_panel(true)
	panel.custom_minimum_size = Vector2(520, 0)
	center.add_child(panel)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 16)
	panel.add_child(box)
	var head := UIStyle.label(title, 32, UIStyle.GOLD_BRIGHT)
	head.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(head)
	var text := UIStyle.label(body, 21)
	text.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	box.add_child(text)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	box.add_child(row)
	for a in actions:
		var b := _button(a[0], a[1], 21)
		b.size_flags_horizontal = SIZE_EXPAND_FILL
		b.custom_minimum_size.y = 60
		row.add_child(b)
	return layer


func _close_dialog() -> void:
	if _dialog != null:
		_dialog.queue_free()
		_dialog = null


func _leave() -> void:
	SceneRouter.go_world_map()
