extends Control

## Guild war screen: pick 1-3 formed parties, command the fight, show the result.

const FieldScript := preload("res://scripts/guildwar/guildwar_field.gd")
const SpeechScript := preload("res://scripts/guildwar/guildwar_speech.gd")
const TOP_H := 60.0
const BOTTOM_H := 176.0
const ORDER_TEXT := {"front": "전방", "support": "지원", "rear": "후방"}

var village_id := ""
var level := 0
var field = null
var speech = null
var picked: Array = []

var _rows: Array = []
var _enemy_name := ""
var _village_name := ""
var _setup_layer: Control = null
var _pick_buttons: Dictionary = {}
var _start_btn: Button = null
var _hint: Label = null
var _cards: Array = []
var _policy_btns: Dictionary = {}
var _counts: Array = []
var _speed_btn: Button = null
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
	var view := get_viewport_rect().size
	field = FieldScript.new()
	add_child(field)
	field.setup(parties, GuildwarSetup.opponent_parties(GameState, village_id),
		Rect2(44, TOP_H + 100, view.x - 88, view.y - TOP_H - BOTTOM_H - 124))
	speech = SpeechScript.new()
	add_child(speech)
	speech.setup(field)
	field.finished.connect(_on_finished)
	field.orders_changed.connect(_refresh_orders)
	_build_top()
	_build_commands(parties)
	_refresh_orders()
	AudioManager.on_enter_siege()
	field.begin()


# --- Battle HUD ---

func _build_top() -> void:
	var bar := UIStyle.make_panel(false)
	_place(bar, 0, 0, 0, TOP_H, [0.0, 0.0, 1.0, 0.0])
	add_child(bar)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 16)
	bar.add_child(row)
	for side in ["atk", "def"]:
		var name_text: String = GameState.guild_name if side == "atk" else "%s Lv.%d" % [_enemy_name, level]
		var lab := UIStyle.label(name_text, 22, Color(0.65, 0.88, 1.0) if side == "atk" else Color(1.0, 0.6, 0.55))
		lab.size_flags_horizontal = SIZE_EXPAND_FILL
		lab.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT if side == "atk" else HORIZONTAL_ALIGNMENT_RIGHT
		_counts.append({"label": lab, "name": name_text, "side": side})
		row.add_child(lab)
		if side == "atk":
			row.add_child(UIStyle.label("%s 길드전" % _village_name, 22, UIStyle.GOLD_BRIGHT))
	_speed_btn = _button("1배속", _cycle_speed, 18)
	_speed_btn.custom_minimum_size = Vector2(92, 0)
	row.add_child(_speed_btn)


func _build_commands(parties: Array) -> void:
	var bar := UIStyle.make_panel(false)
	_place(bar, 0, -BOTTOM_H, 0, 0, [0.0, 1.0, 1.0, 1.0])
	add_child(bar)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	bar.add_child(row)
	for p in range(parties.size()):
		var col := VBoxContainer.new()
		col.size_flags_horizontal = SIZE_EXPAND_FILL
		row.add_child(col)
		var title := UIStyle.label("", 19, FieldScript.PARTY_COLORS[p])
		title.clip_text = true
		col.add_child(title)
		var hp := ProgressBar.new()
		hp.max_value = 1.0
		hp.step = 0.001
		hp.show_percentage = false
		hp.custom_minimum_size.y = 14
		var fill := StyleBoxFlat.new()
		fill.bg_color = Color(0.42, 0.86, 0.48)
		hp.add_theme_stylebox_override("fill", fill)
		col.add_child(hp)
		var btns := HBoxContainer.new()
		btns.size_flags_vertical = SIZE_EXPAND_FILL
		col.add_child(btns)
		var map := {}
		for order in ORDER_TEXT:
			var b := _button(ORDER_TEXT[order], _on_order.bind(p, order), 21)
			b.size_flags_horizontal = SIZE_EXPAND_FILL
			b.size_flags_vertical = SIZE_EXPAND_FILL
			btns.add_child(b)
			map[order] = b
		_cards.append({"title": title, "hp": hp, "buttons": map, "label": str(parties[p].label)})
	var lord := VBoxContainer.new()
	lord.custom_minimum_size.x = 216
	row.add_child(lord)
	lord.add_child(UIStyle.label("군주 방침", 19, UIStyle.GOLD_BRIGHT))
	for policy in ["attack", "rear"]:
		var b := _button("전진 공격" if policy == "attack" else "후방 지원", func(): field.set_lord_policy("atk", policy), 19)
		b.size_flags_vertical = SIZE_EXPAND_FILL
		_policy_btns[policy] = b
		lord.add_child(b)
	var all := VBoxContainer.new()
	all.custom_minimum_size.x = 150
	row.add_child(all)
	for spec in [["전원 전방", func(): field.order_all_front("atk")], ["퇴각", _ask_retreat]]:
		var b := _button(spec[0], spec[1], 20)
		b.size_flags_vertical = SIZE_EXPAND_FILL
		all.add_child(b)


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


func _refresh_orders() -> void:
	for p in range(_cards.size()):
		for order in _cards[p].buttons:
			_mark(_cards[p].buttons[order], field.order_of("atk", p) == order)
	for policy in _policy_btns:
		_mark(_policy_btns[policy], field.lord_policy("atk") == policy)


func _mark(b: Button, on: bool) -> void:
	b.add_theme_stylebox_override("normal", UIStyle.button_pressed() if on else UIStyle.button_normal())
	b.add_theme_color_override("font_color", UIStyle.GOLD_BRIGHT if on else UIStyle.TEXT)


func _process(_delta: float) -> void:
	if field == null:
		return
	for c in _counts:
		c.label.text = "%s   생존 %d" % [c.name, field.living(c.side).size()]
	for p in range(_cards.size()):
		var alive: int = field.living("atk", p).size()
		_cards[p].title.text = "%d파티 · %s   %d명" % [p + 1, _cards[p].label, alive]
		_cards[p].hp.value = field.party_hp("atk", p)
		for b in _cards[p].buttons.values():
			b.disabled = alive == 0


func _cycle_speed() -> void:
	field.speed = 2.0 if field.speed < 1.5 else 1.0
	_speed_btn.text = "%d배속" % int(field.speed)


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
