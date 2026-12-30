extends Control

## Castle siege hub — opened from world-map castle markers.
## Shows ownership, the three regional bosses, and starts the next siege battle.

const I18n = preload("res://scripts/core/i18n.gd")

var castle_id: String = ""
var _title: Label
var _owner_l: Label
var _body: Label
var _boss_box: VBoxContainer
var _status: Label
var _siege_btn: Button


func _ready() -> void:
	castle_id = str(get_tree().root.get_meta("castle_id", ""))
	if castle_id == "" and GameState:
		castle_id = "eldria"
	_build()
	_refresh()
	if AudioManager:
		AudioManager.on_enter_castle()


func _build() -> void:
	var bg := ColorRect.new()
	bg.color = Color(0.06, 0.07, 0.1, 1)
	bg.set_anchors_preset(PRESET_FULL_RECT)
	add_child(bg)

	var panel := UIStyle.make_panel()
	panel.anchor_left = 0.5
	panel.anchor_right = 0.5
	panel.anchor_top = 0.5
	panel.anchor_bottom = 0.5
	panel.offset_left = -340
	panel.offset_right = 340
	panel.offset_top = -250
	panel.offset_bottom = 250
	add_child(panel)

	var margin := MarginContainer.new()
	margin.add_theme_constant_override("margin_left", 20)
	margin.add_theme_constant_override("margin_right", 20)
	margin.add_theme_constant_override("margin_top", 18)
	margin.add_theme_constant_override("margin_bottom", 18)
	panel.add_child(margin)

	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 10)
	margin.add_child(box)

	box.add_child(UIStyle.label(tr("COMMON_SIEGE_2"), 14, UIStyle.TEXT_DIM))
	_title = UIStyle.label(tr("COMMON_CASTLE"), 26, UIStyle.GOLD_BRIGHT)
	box.add_child(_title)
	_owner_l = UIStyle.label(tr("SIEGE_OWNER"), 15, UIStyle.TEXT)
	box.add_child(_owner_l)
	_body = UIStyle.label("", 13, UIStyle.TEXT_DIM)
	_body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_body.custom_minimum_size = Vector2(560, 0)
	box.add_child(_body)

	box.add_child(UIStyle.label(tr("SIEGE_DEFENDING_BOSSES_BEAT_THEM_IN_ORDER"), 15, UIStyle.GOLD_BRIGHT))
	_boss_box = VBoxContainer.new()
	_boss_box.add_theme_constant_override("separation", 6)
	box.add_child(_boss_box)

	_status = UIStyle.label("", 13, UIStyle.TEXT)
	_status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	box.add_child(_status)

	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	box.add_child(row)

	_siege_btn = Button.new()
	_siege_btn.text = tr("SIEGE_START_SIEGE")
	UIStyle.apply_button(_siege_btn)
	_siege_btn.pressed.connect(_on_siege)
	row.add_child(_siege_btn)

	var field_btn := Button.new()
	field_btn.text = tr("SIEGE_SIEGE_BATTLEFIELD")
	UIStyle.apply_button(field_btn)
	field_btn.pressed.connect(_open_siege_field)
	row.add_child(field_btn)

	var map_btn := Button.new()
	map_btn.text = tr("COMMON_WORLD_MAP")
	UIStyle.apply_button(map_btn)
	map_btn.pressed.connect(func(): SceneRouter.go_world_map())
	row.add_child(map_btn)

	var town_btn := Button.new()
	town_btn.text = tr("COMMON_TO_TOWN")
	UIStyle.apply_button(town_btn)
	town_btn.pressed.connect(func(): SceneRouter.go_town())
	row.add_child(town_btn)


func _refresh() -> void:
	var marker: Dictionary = GameState.get_castle_marker(castle_id) if GameState else {}
	var name_ko := str(marker.get("name_ko", castle_id))
	_title.text = I18n.with_english(name_ko)
	var owner_id := str(GameState.get_castle_owner(castle_id)) if GameState else "ai"
	if owner_id == "player":
		_owner_l.text = tr("SIEGE_OWNER_YOUR_GUILD")
		_owner_l.add_theme_color_override("font_color", UIStyle.OK)
	else:
		var gname := GameState.get_occupying_guild_name(castle_id) if GameState else ""
		var lord: Dictionary = GameState.get_occupying_lord(castle_id) if GameState else {}
		if gname != "":
			_owner_l.text = tr("SIEGE_OWNER_LORD") % I18n.a([gname, str(lord.get("name", "—"))])
		else:
			_owner_l.text = tr("SIEGE_OWNER_AI_GARRISON_GUILD")
		_owner_l.add_theme_color_override("font_color", UIStyle.TEXT)
	_body.text = str(marker.get("blurb", tr("SIEGE_DEFEAT_THIS_CASTLES_BOSSES_ONE_BY")))

	for c in _boss_box.get_children():
		c.queue_free()
	var bosses: Array = GameState.list_castle_siege_bosses(castle_id) if GameState else []
	var next_id := str(GameState.next_siege_boss_id(castle_id)) if GameState else ""
	var cleared_n := 0
	for b in bosses:
		if typeof(b) != TYPE_DICTIONARY:
			continue
		var bid := str(b.get("id", ""))
		var done := GameState != null and GameState.is_boss_cleared(bid)
		if done:
			cleared_n += 1
		var line := HBoxContainer.new()
		line.add_theme_constant_override("separation", 8)
		var mark := "✓" if done else ("▶" if bid == next_id else "·")
		var lab := UIStyle.label(
			"%s  %s" % I18n.a([mark, str(b.get("name_ko", b.get("name", bid)))]),
			14,
			UIStyle.OK if done else (UIStyle.GOLD_BRIGHT if bid == next_id else UIStyle.TEXT)
		)
		lab.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		line.add_child(lab)
		if done:
			line.add_child(UIStyle.label(tr("SIEGE_DEFEATED"), 12, UIStyle.OK))
		elif bid == next_id:
			line.add_child(UIStyle.label(tr("SIEGE_NEXT_TARGET"), 12, UIStyle.GOLD_BRIGHT))
		else:
			line.add_child(UIStyle.label(tr("COMMON_STANDBY"), 12, UIStyle.TEXT_DIM))
		_boss_box.add_child(line)

	if next_id != "":
		_status.text = tr("SIEGE_SIEGE_PROGRESS_FIGHT_THE_NEXT_DEFENDING") % [cleared_n, bosses.size()]
		_siege_btn.text = tr("SIEGE_START_SIEGE")
		_siege_btn.disabled = false
	elif owner_id == "player":
		_status.text = tr("SIEGE_YOU_ALREADY_HOLD_THIS_CASTLE")
		_siege_btn.text = tr("SIEGE_CAPTURED")
		_siege_btn.disabled = true
	else:
		_status.text = tr("SIEGE_ALL_DEFENDING_BOSSES_ARE_DOWN_THE")
		_siege_btn.text = tr("SIEGE_CLAIM_CASTLE")
		_siege_btn.disabled = false


func _on_siege() -> void:
	if GameState == null:
		return
	var next_id := str(GameState.next_siege_boss_id(castle_id))
	if next_id == "":
		if str(GameState.get_castle_owner(castle_id)) != "player":
			GameState.set_castle_owner(castle_id, "player")
			GameState.emit_message(tr("SIEGE_CAPTURED_2") % I18n.a(str(GameState.get_castle_marker(castle_id).get("name_ko", castle_id))))
		_refresh()
		return
	var gate: Dictionary = SceneRouter.go_siege_combat(castle_id, next_id)
	if not bool(gate.get("ok", false)):
		GameState.emit_message(str(gate.get("reason", tr("SIEGE_YOU_CANT_JOIN_THE_SIEGE"))), true)
		_status.text = str(gate.get("reason", tr("COMMON_COULDNT_ENTER")))


func _open_siege_field() -> void:
	## Opens the full siege battlefield GUI (lanes / gates / deploy).
	var village_id := str(get_tree().root.get_meta("village_town_id", "elderwood"))
	SceneRouter.go_siege(castle_id, village_id)
