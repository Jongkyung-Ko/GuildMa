extends Control

## Hunt fight result card: gold, EXP, items, and party level-ups.
## Shown over the battlefield until the player presses 계속.

const I18n = preload("res://scripts/core/i18n.gd")

signal continued


## Hunt drop ids that are not in the item catalog yet.
const FALLBACK_NAMES := {
	"hide_wolf": "RESULT_WOLF_HIDE",
	"wood_oak": "RESULT_OAK_WOOD",
	"hide_boar": "RESULT_BOAR_HIDE",
	"cloth_linen": "RESULT_LINEN_CLOTH",
	"ore_copper": "RESULT_COPPER_ORE",
	"part_nail": "RESULT_NAIL",
	"crystal_nature": "RESULT_NATURE_CRYSTAL",
	"crystal_shadow": "RESULT_SHADOW_CRYSTAL",
	"powder_grind": "RESULT_GRINDING_POWDER",
	"thread_sinew": "RESULT_SINEW",
	"part_core": "RESULT_MANA_CORE",
	"special_memory_shard": "RESULT_MEMORY_SHARD",
	"crystal_light": "RESULT_LIGHT_CRYSTAL",
}

var _subtitle: Label
var _gold: Label
var _exp: Label
var _items: Label
var _party: GridContainer
var _shown_key: String = ""
var _big := false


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
	dim.color = Color(0, 0, 0, 0.5)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	dim.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(dim)

	var center := CenterContainer.new()
	center.name = "Center"
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(center)

	_big = UIStyle.is_big_text()
	var body := 20 if _big else 16
	var panel := PanelContainer.new()
	var style := UIStyle.window_style()
	style.content_margin_left = 36
	style.content_margin_right = 36
	style.content_margin_top = 16 if _big else 24
	style.content_margin_bottom = 12 if _big else 18
	panel.add_theme_stylebox_override("panel", style)
	panel.name = "Card"
	panel.custom_minimum_size = Vector2(560, 0)
	center.add_child(panel)

	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 8)
	col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	panel.add_child(col)

	var title := UIStyle.label(tr("RESULT_BATTLE_RESULT"), 34 if _big else 26, UIStyle.GOLD_BRIGHT)
	title.add_theme_font_override("font", UIStyle.ui_font_bold)
	col.add_child(title)
	col.add_child(UIStyle.hairline(0.55))
	_subtitle = UIStyle.label("", body, UIStyle.OK)
	_subtitle.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	col.add_child(_subtitle)
	col.add_child(UIStyle.hairline(0.16))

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
	rewards.add_child(UIStyle.label(tr("RESULT_REWARDS"), body - 1, UIStyle.TEXT_DIM))
	_gold = UIStyle.label("", body, UIStyle.GOLD_BRIGHT)
	_exp = UIStyle.label("", body, UIStyle.TEXT)
	_items = UIStyle.label("", body - 2, UIStyle.TEXT)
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
	party_col.add_child(UIStyle.label(tr("COMMON_PARTY"), body - 1, UIStyle.TEXT_DIM))
	# Two columns, no scroll: every level-up stays on the card at 844×390.
	_party = GridContainer.new()
	_party.columns = 2
	_party.add_theme_constant_override("h_separation", 12)
	_party.add_theme_constant_override("v_separation", 2)
	_party.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	party_col.add_child(_party)

	col.add_child(UIStyle.hairline(0.16))
	var btn := UIStyle.text_button(tr("RESULT_CONTINUE"), 28 if _big else 18, 58 if _big else 40)
	btn.name = "ContinueButton"
	btn.custom_minimum_size.x = 168
	btn.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	btn.add_theme_color_override("font_color", UIStyle.GOLD_BRIGHT)
	UIStyle.add_focus_mark(btn)
	btn.pressed.connect(func() -> void: continued.emit())
	col.add_child(btn)


func _fill(data: Dictionary) -> void:
	var victory := str(data.get("outcome", "")) != "defeat"
	var place := str(data.get("hunt_name", ""))
	var room := str(data.get("room_name", ""))
	if room != "":
		place = "%s · %s" % I18n.a([place, room]) if place != "" else room
	var title := tr("COMMON_VICTORY") if victory else tr("COMMON_DEFEAT")
	if bool(data.get("mission_complete", false)):
		title = tr("RESULT_MISSION_CLEAR") if victory else tr("COMMON_DEFEAT")
	_subtitle.text = "%s · %s" % I18n.a([title, place])
	_subtitle.add_theme_color_override("font_color", UIStyle.OK if victory else UIStyle.DANGER)
	var gold_line := tr("RESULT_GOLD_G") % int(data.get("gold", 0))
	var mission_gold := int(data.get("mission_gold", 0))
	if mission_gold > 0:
		gold_line += tr("RESULT_QUEST") % mission_gold
	_gold.text = gold_line
	var exp_line := tr("RESULT_EXP") % int(data.get("exp", 0))
	var rep := int(data.get("reputation", 0))
	if rep > 0:
		exp_line += tr("RESULT_FAME") % rep
	var score := int(data.get("score", 0))
	if score > 0:
		exp_line += tr("RESULT_SCORE") % score
	var clears := int(data.get("clear_count", 0))
	var max_c := int(data.get("max_clears", 0))
	if clears > 0 and max_c > 0:
		exp_line += tr("RESULT_COMPLETED") % [clears, max_c]
	elif clears > 0:
		exp_line += tr("RESULT_BOSS_CLEARS") % clears
	var lv_bonus := int(data.get("level_bonus", 0))
	if bool(data.get("map_reset", false)) and lv_bonus > 0:
		exp_line += tr("RESULT_MAP_RESET_NEXT_ENEMY_LV") % lv_bonus
	_exp.text = exp_line
	_items.text = _item_lines(data.get("items", {}))
	_fill_party(data.get("members", []))


func _item_lines(items) -> String:
	if typeof(items) != TYPE_DICTIONARY or items.is_empty():
		return tr("RESULT_NO_ITEMS_GAINED")
	var lines: PackedStringArray = PackedStringArray()
	for mid in items.keys():
		var qty := int(items[mid])
		if qty <= 0:
			continue
		var name := _item_name(str(mid))
		lines.append("%s  x%d" % I18n.a([name, qty]))
	if lines.is_empty():
		return tr("RESULT_NO_ITEMS_GAINED")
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
			text = tr("RESULT_LV_LEVEL_UP") % I18n.a([str(entry.get("name", "")), lv0, lv1])
			color = UIStyle.GOLD_BRIGHT
		else:
			var need := 100
			if GameState and GameState.has_method("exp_to_next_level"):
				need = int(GameState.exp_to_next_level(lv1))
			var frac := tr("COMMON_MAX") if need <= 0 else "%d/%d" % [int(entry.get("exp", 0)), need]
			text = "%s  Lv.%d  %s" % I18n.a([
				str(entry.get("name", "")),
				lv1,
				frac,
			])
		var row := UIStyle.label(text, 18 if _big else 14, color)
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
	card.custom_minimum_size.x = clampf(minf(900.0 if _big else 760.0, view.x - 28.0), 480.0, maxf(480.0, view.x - 20.0))
	_party.columns = 2 if view.x >= 640.0 else 1
