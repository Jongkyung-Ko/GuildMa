extends Control

## Hunt fight result card: gold, EXP, items, and party level-ups.
## Shown over the battlefield until the player presses 계속.

signal continued


## Hunt drop ids that are not in the item catalog yet.
const FALLBACK_NAMES := {
	"hide_wolf": "늑대 가죽",
	"wood_oak": "참나무 목재",
	"hide_boar": "멧돼지 가죽",
	"cloth_linen": "리넨 천",
	"ore_copper": "구리 광석",
	"part_nail": "못",
	"crystal_nature": "자연의 결정",
	"crystal_shadow": "그림자 결정",
	"powder_grind": "분쇄 가루",
	"thread_sinew": "힘줄",
	"part_core": "마력 핵",
	"special_memory_shard": "기억의 파편",
	"crystal_light": "빛의 결정",
}

var _subtitle: Label
var _gold: Label
var _exp: Label
var _items: Label
var _party: GridContainer
var _shown_key: String = ""


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	_build()
	visible = false
	resized.connect(_fit)


func show_result(data: Dictionary) -> void:
	var key := "%s:%s:%s" % [str(data.get("outcome", "")), str(data.get("gold", 0)), str(data.get("exp", 0))]
	if visible and key == _shown_key:
		return
	_shown_key = key
	_fill(data)
	visible = true
	_fit()


func _build() -> void:
	var dim := ColorRect.new()
	dim.color = Color(0.02, 0.03, 0.06, 0.66)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	dim.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(dim)

	var center := CenterContainer.new()
	center.name = "Center"
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(center)

	var panel := UIStyle.make_panel(true)
	panel.name = "Card"
	panel.custom_minimum_size = Vector2(560, 0)
	center.add_child(panel)

	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 8)
	col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	panel.add_child(col)

	col.add_child(UIStyle.label("전투 결과", 22, UIStyle.GOLD_BRIGHT))
	_subtitle = UIStyle.label("", 15, UIStyle.OK)
	_subtitle.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	col.add_child(_subtitle)

	var columns := HBoxContainer.new()
	columns.name = "Columns"
	columns.add_theme_constant_override("separation", 16)
	columns.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	col.add_child(columns)

	var rewards := VBoxContainer.new()
	rewards.custom_minimum_size = Vector2(168, 0)
	rewards.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	rewards.add_theme_constant_override("separation", 4)
	columns.add_child(rewards)
	rewards.add_child(UIStyle.label("획득", 14, UIStyle.GOLD))
	_gold = UIStyle.label("", 16, UIStyle.GOLD_BRIGHT)
	_exp = UIStyle.label("", 16, UIStyle.TEXT)
	_items = UIStyle.label("", 14, UIStyle.TEXT)
	_items.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_items.custom_minimum_size.x = 160
	rewards.add_child(_gold)
	rewards.add_child(_exp)
	rewards.add_child(_items)

	var party_col := VBoxContainer.new()
	party_col.custom_minimum_size = Vector2(280, 0)
	party_col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	party_col.add_theme_constant_override("separation", 4)
	columns.add_child(party_col)
	party_col.add_child(UIStyle.label("파티", 14, UIStyle.GOLD))
	# Two columns, no scroll: every level-up stays on the card at 844×390.
	_party = GridContainer.new()
	_party.columns = 2
	_party.add_theme_constant_override("h_separation", 12)
	_party.add_theme_constant_override("v_separation", 2)
	_party.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	party_col.add_child(_party)

	var btn_row := CenterContainer.new()
	col.add_child(btn_row)
	var btn := Button.new()
	btn.name = "ContinueButton"
	btn.text = "계속"
	btn.custom_minimum_size = Vector2(168, 40)
	UIStyle.apply_button(btn)
	btn.pressed.connect(func() -> void: continued.emit())
	btn_row.add_child(btn)


func _fill(data: Dictionary) -> void:
	var victory := str(data.get("outcome", "")) != "defeat"
	var place := str(data.get("hunt_name", ""))
	var room := str(data.get("room_name", ""))
	if room != "":
		place = "%s · %s" % [place, room] if place != "" else room
	var title := "승리" if victory else "패배"
	if bool(data.get("mission_complete", false)):
		title = "미션 클리어" if victory else "패배"
	_subtitle.text = "%s · %s" % [title, place]
	_subtitle.add_theme_color_override("font_color", UIStyle.OK if victory else UIStyle.DANGER)
	var gold_line := "골드  +%d G" % int(data.get("gold", 0))
	var mission_gold := int(data.get("mission_gold", 0))
	if mission_gold > 0:
		gold_line += " (의뢰 %d)" % mission_gold
	_gold.text = gold_line
	var exp_line := "경험치  +%d" % int(data.get("exp", 0))
	var rep := int(data.get("reputation", 0))
	if rep > 0:
		exp_line += "\n명성  +%d" % rep
	var score := int(data.get("score", 0))
	if score > 0:
		exp_line += "\n스코어  %d" % score
	var clears := int(data.get("clear_count", 0))
	var max_c := int(data.get("max_clears", 0))
	if clears > 0 and max_c > 0:
		exp_line += "\n완료  %d/%d회" % [clears, max_c]
	elif clears > 0:
		exp_line += "\n보스 클리어  %d회" % clears
	var lv_bonus := int(data.get("level_bonus", 0))
	if bool(data.get("map_reset", false)) and lv_bonus > 0:
		exp_line += "\n맵 초기화 · 다음 적 Lv +%d" % lv_bonus
	_exp.text = exp_line
	_items.text = _item_lines(data.get("items", {}))
	_fill_party(data.get("members", []))


func _item_lines(items) -> String:
	if typeof(items) != TYPE_DICTIONARY or items.is_empty():
		return "획득한 아이템 없음"
	var lines: PackedStringArray = PackedStringArray()
	for mid in items.keys():
		var qty := int(items[mid])
		if qty <= 0:
			continue
		var name := _item_name(str(mid))
		lines.append("%s  x%d" % [name, qty])
	if lines.is_empty():
		return "획득한 아이템 없음"
	return "\n".join(lines)


func _item_name(item_id: String) -> String:
	if GameState:
		var it: Dictionary = GameState.get_item(item_id)
		if not it.is_empty():
			var named := str(it.get("name", ""))
			if named != "":
				return named
	return str(FALLBACK_NAMES.get(item_id, item_id))


func _fill_party(members) -> void:
	while _party.get_child_count() > 0:
		var c := _party.get_child(0)
		_party.remove_child(c)
		c.queue_free()
	if typeof(members) != TYPE_ARRAY:
		return
	var ordered: Array = []
	var rest: Array = []
	for entry in members:
		if typeof(entry) != TYPE_DICTIONARY:
			continue
		var lv0 := int(entry.get("level_before", 1))
		var lv1 := int(entry.get("level_after", lv0))
		if bool(entry.get("leveled_up", false)) or lv1 > lv0:
			ordered.append(entry)
		else:
			rest.append(entry)
	ordered.append_array(rest)
	for entry in ordered:
		var lv0 := int(entry.get("level_before", 1))
		var lv1 := int(entry.get("level_after", lv0))
		var leveled := bool(entry.get("leveled_up", false)) or lv1 > lv0
		var text := ""
		var color := UIStyle.TEXT
		if leveled:
			text = "%s  Lv.%d→%d  레벨 업" % [str(entry.get("name", "")), lv0, lv1]
			color = UIStyle.GOLD_BRIGHT
		else:
			var need := 100
			if GameState and GameState.has_method("exp_to_next_level"):
				need = int(GameState.exp_to_next_level(lv1))
			var frac := "최대" if need <= 0 else "%d/%d" % [int(entry.get("exp", 0)), need]
			text = "%s  Lv.%d  %s" % [
				str(entry.get("name", "")),
				lv1,
				frac,
			]
		var row := UIStyle.label(text, 13, color)
		row.autowrap_mode = TextServer.AUTOWRAP_OFF
		row.clip_text = false
		row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		_party.add_child(row)


func _fit() -> void:
	var card := get_node_or_null("Center/Card") as Control
	if card == null or _party == null:
		return
	var view := get_viewport_rect().size
	# Use the window width so two party columns fit without clipping "레벨 업".
	card.custom_minimum_size.x = clampf(minf(760.0, view.x - 28.0), 480.0, maxf(480.0, view.x - 20.0))
	_party.columns = 2 if view.x >= 640.0 else 1
