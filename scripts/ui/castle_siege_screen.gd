extends Control

## Castle siege hub — opened from world-map castle markers.
## Shows ownership, the three regional bosses, and starts the next siege battle.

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
		AudioManager.on_enter_facility()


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

	box.add_child(UIStyle.label("공성전", 14, UIStyle.TEXT_DIM))
	_title = UIStyle.label("성", 26, UIStyle.GOLD_BRIGHT)
	box.add_child(_title)
	_owner_l = UIStyle.label("소유", 15, UIStyle.TEXT)
	box.add_child(_owner_l)
	_body = UIStyle.label("", 13, UIStyle.TEXT_DIM)
	_body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_body.custom_minimum_size = Vector2(560, 0)
	box.add_child(_body)

	box.add_child(UIStyle.label("수비 보스 (순서대로 돌파)", 15, UIStyle.GOLD_BRIGHT))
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
	_siege_btn.text = "공성전 개시"
	UIStyle.apply_button(_siege_btn)
	_siege_btn.pressed.connect(_on_siege)
	row.add_child(_siege_btn)

	var field_btn := Button.new()
	field_btn.text = "공성 전장"
	UIStyle.apply_button(field_btn)
	field_btn.pressed.connect(_open_siege_field)
	row.add_child(field_btn)

	var map_btn := Button.new()
	map_btn.text = "세계 지도"
	UIStyle.apply_button(map_btn)
	map_btn.pressed.connect(func(): SceneRouter.go_world_map())
	row.add_child(map_btn)

	var town_btn := Button.new()
	town_btn.text = "마을로"
	UIStyle.apply_button(town_btn)
	town_btn.pressed.connect(func(): SceneRouter.go_town())
	row.add_child(town_btn)


func _refresh() -> void:
	var marker: Dictionary = GameState.get_castle_marker(castle_id) if GameState else {}
	var name_ko := str(marker.get("name_ko", castle_id))
	_title.text = "%s  (%s)" % [name_ko, str(marker.get("name", castle_id))]
	var owner_id := str(GameState.get_castle_owner(castle_id)) if GameState else "ai"
	if owner_id == "player":
		_owner_l.text = "소유: 플레이어 길드"
		_owner_l.add_theme_color_override("font_color", UIStyle.OK)
	else:
		var gname := GameState.get_occupying_guild_name(castle_id) if GameState else ""
		var lord: Dictionary = GameState.get_occupying_lord(castle_id) if GameState else {}
		if gname != "":
			_owner_l.text = "소유: %s · 군주 %s" % [gname, str(lord.get("name", "—"))]
		else:
			_owner_l.text = "소유: AI 수비 길드"
		_owner_l.add_theme_color_override("font_color", UIStyle.TEXT)
	_body.text = str(marker.get("blurb", "이 성의 수비 보스를 차례로 쓰러뜨리면 공성전에 승리합니다."))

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
			"%s  %s" % [mark, str(b.get("name_ko", b.get("name", bid)))],
			14,
			UIStyle.OK if done else (UIStyle.GOLD_BRIGHT if bid == next_id else UIStyle.TEXT)
		)
		lab.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		line.add_child(lab)
		if done:
			line.add_child(UIStyle.label("격파", 12, UIStyle.OK))
		elif bid == next_id:
			line.add_child(UIStyle.label("다음 목표", 12, UIStyle.GOLD_BRIGHT))
		else:
			line.add_child(UIStyle.label("대기", 12, UIStyle.TEXT_DIM))
		_boss_box.add_child(line)

	if next_id != "":
		_status.text = "공성전 진행 %d/%d — 다음 수비 보스와 전투합니다." % [cleared_n, bosses.size()]
		_siege_btn.text = "공성전 개시"
		_siege_btn.disabled = false
	elif owner_id == "player":
		_status.text = "이미 이 성을 차지했습니다."
		_siege_btn.text = "점령 완료"
		_siege_btn.disabled = true
	else:
		_status.text = "모든 수비 보스를 격파했습니다. 성이 길드 소유로 넘어갑니다."
		_siege_btn.text = "점령 확정"
		_siege_btn.disabled = false


func _on_siege() -> void:
	if GameState == null:
		return
	var next_id := str(GameState.next_siege_boss_id(castle_id))
	if next_id == "":
		if str(GameState.get_castle_owner(castle_id)) != "player":
			GameState.set_castle_owner(castle_id, "player")
			GameState.emit_message("%s 점령!" % str(GameState.get_castle_marker(castle_id).get("name_ko", castle_id)))
		_refresh()
		return
	var gate: Dictionary = SceneRouter.go_siege_combat(castle_id, next_id)
	if not bool(gate.get("ok", false)):
		GameState.emit_message(str(gate.get("reason", "공성전에 입장할 수 없습니다.")), true)
		_status.text = str(gate.get("reason", "입장 실패"))


func _open_siege_field() -> void:
	## Opens the full siege battlefield GUI (lanes / gates / deploy).
	var village_id := str(get_tree().root.get_meta("village_town_id", "elderwood"))
	SceneRouter.go_siege(castle_id, village_id)
