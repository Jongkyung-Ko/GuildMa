extends ColorRect
class_name PartyDutyResultPanel

## Duty-result popup: one portrait card per member with an EXP bar, the rewards,
## then what the party does next.
## Laid out on the 1280×720 plate and scaled down when the window is smaller.

const I18n = preload("res://scripts/core/i18n.gd")
const ItemUIScript = preload("res://scripts/ui/item_ui.gd")

signal closed

const PORTRAIT_DIR := "res://assets/sprites/characters/"
const DETAIL_PORTRAIT_DIR := "res://assets/sprites/characters/party_detail/"
const DETAIL_PORTRAIT := {
	"lord": "portrait_lord_aren.png",
	"tank": "portrait_tank_garen.png",
	"dps": "portrait_dps_risa.png",
	"healer": "portrait_healer_seira.png",
	"mage": "portrait_mage_kai.png",
}
const ICON_GOLD := "res://assets/sprites/icons/reward_gold.png"
const ICON_REP := "res://assets/sprites/icons/reward_fame.png"

const PANEL_WIDTH := 946.0
const CARD_WIDTH := 168.0
const PAD := 23
const RADIUS := 8
## Seconds before the EXP bars start to fill, and how long they fill.
const FILL_DELAY := 0.25
const FILL_TIME := 0.9

const NAVY := Color(0.043, 0.067, 0.122)
const CARD_BG := Color(0.063, 0.102, 0.18)
const CARD_LINE := Color(0.173, 0.267, 0.439)
const LEVEL_LINE := Color(0.91, 0.706, 0.227)
const HURT_LINE := Color(0.659, 0.196, 0.22)
const SOFT := Color(0.624, 0.698, 0.824)
const GAIN := Color(1.0, 0.84, 0.36)

var _report: Dictionary = {}


func _ready() -> void:
	color = Color(0.016, 0.027, 0.059, 0.66)
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	z_index = 90
	visible = false
	resized.connect(_fit_panel)


func show_report(report: Dictionary) -> void:
	_report = report.duplicate(true)
	_rebuild()
	visible = true
	move_to_front()
	_fit_panel()
	call_deferred("_fit_panel")


func _fit_panel() -> void:
	var panel := get_node_or_null("DutyResultPanel") as Control
	if panel == null:
		return
	panel.reset_size()
	var room := size - Vector2(32, 24)
	var fit := minf(1.0, minf(room.x / panel.size.x, room.y / panel.size.y))
	panel.scale = Vector2(fit, fit)
	panel.position = ((size - panel.size * fit) * 0.5).round()


func _rebuild() -> void:
	for child in get_children():
		child.free()
	var panel := PanelContainer.new()
	panel.name = "DutyResultPanel"
	panel.mouse_filter = Control.MOUSE_FILTER_STOP
	panel.custom_minimum_size.x = PANEL_WIDTH
	var frame := UIStyle.slim_panel_style()
	frame.bg_color = NAVY
	frame.border_color = UIStyle.SLIM_LINE
	frame.set_corner_radius_all(RADIUS + 1)
	frame.set_content_margin_all(1)
	frame.shadow_size = 16
	panel.add_theme_stylebox_override("panel", frame)
	add_child(panel)

	var root := VBoxContainer.new()
	root.add_theme_constant_override("separation", 0)
	panel.add_child(root)
	root.add_child(_header())

	var body := VBoxContainer.new()
	body.add_theme_constant_override("separation", 16)
	root.add_child(_padded(body, PAD, 17, 18))
	body.add_child(_members())
	body.add_child(_rewards())
	var next := _next_duty()
	if next:
		body.add_child(next)

	var close_b := Button.new()
	close_b.name = "DutyResultClose"
	close_b.text = tr("COMMON_OK")
	close_b.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	UIStyle.apply_slim_button(close_b, true)
	close_b.custom_minimum_size = Vector2(147, 39)
	close_b.pressed.connect(_on_close)
	body.add_child(close_b)


func _padded(content: Control, side: int, top: int, bottom: int) -> MarginContainer:
	var box := MarginContainer.new()
	box.add_theme_constant_override("margin_left", side)
	box.add_theme_constant_override("margin_right", side)
	box.add_theme_constant_override("margin_top", top)
	box.add_theme_constant_override("margin_bottom", bottom)
	box.add_child(content)
	return box


func _text(text: String, font_size: int, tint: Color, bold := false) -> Label:
	var line := UIStyle.label(text, font_size, tint)
	if bold and UIStyle.ui_font_bold:
		line.add_theme_font_override("font", UIStyle.ui_font_bold)
	line.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return line


func _header() -> Control:
	var success := bool(_report.get("success", false))
	var box := PanelContainer.new()
	box.name = "DutyResultHeader"
	# Rounded like the window. The color wash is cut to this shape.
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.055, 0.102, 0.192) if success else Color(0.102, 0.078, 0.141)
	style.corner_radius_top_left = RADIUS
	style.corner_radius_top_right = RADIUS
	box.add_theme_stylebox_override("panel", style)
	box.clip_children = CanvasItem.CLIP_CHILDREN_AND_DRAW

	var wash := TextureRect.new()
	wash.texture = UIStyle.gradient(Color(0.09, 0.22, 0.416) if success else Color(0.353, 0.122, 0.165), Vector2(1, 0), [0.0, 0.6], [1.0, 0.0])
	wash.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	wash.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	box.add_child(wash)

	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 16)
	box.add_child(_padded(row, PAD, 12, 12))
	var outcome := _text(tr("DUTY_SUCCESS") if success else tr("DUTY_FAILURE"), 27, UIStyle.GOLD_BRIGHT if success else Color(1.0, 0.616, 0.58), true)
	outcome.name = "DutyResultOutcome"
	row.add_child(outcome)

	var what := VBoxContainer.new()
	what.alignment = BoxContainer.ALIGNMENT_CENTER
	what.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	what.add_theme_constant_override("separation", -2)
	row.add_child(what)
	what.add_child(_text("%s · %s" % I18n.a([str(_report.get("party_label", tr("COMMON_PARTY"))), str(_report.get("duty_label", ""))]), 17, Color.WHITE, true))
	var target := str(_report.get("target", ""))
	if target != "":
		what.add_child(_text(I18n.t(target), 14, SOFT))
	row.add_child(_text(tr("DUTY_DONE_AT") % I18n.a(str(_report.get("time", ""))), 14, SOFT))
	return box


# --- Members ---

func _members() -> Control:
	var row := HBoxContainer.new()
	row.name = "DutyResultMembers"
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 15)
	var rows: Variant = _report.get("member_results", [])
	if typeof(rows) == TYPE_ARRAY:
		for member in rows:
			if typeof(member) == TYPE_DICTIONARY:
				row.add_child(_member_card(member))
	if row.get_child_count() == 0:
		row.add_child(_text(tr("DUTY_NO_MEMBER_RESULTS"), 15, SOFT))
	return row


func _member_card(member: Dictionary) -> Control:
	var level_before := int(member.get("level_before", 1))
	var level_after := int(member.get("level_after", level_before))
	var leveled := level_after > level_before
	var hurt := bool(member.get("injured", false))

	var card := PanelContainer.new()
	card.custom_minimum_size.x = CARD_WIDTH
	var shape := StyleBoxFlat.new()
	shape.bg_color = CARD_BG
	shape.set_corner_radius_all(RADIUS)
	card.add_theme_stylebox_override("panel", shape)
	card.clip_children = CanvasItem.CLIP_CHILDREN_AND_DRAW

	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 0)
	card.add_child(column)
	column.add_child(_portrait(member, hurt))

	var info := VBoxContainer.new()
	info.add_theme_constant_override("separation", 3)
	column.add_child(_padded(info, 11, 0, 9))
	var who := HBoxContainer.new()
	who.add_theme_constant_override("separation", 6)
	info.add_child(who)
	var name_line := _text(I18n.t(str(member.get("name", ""))), 17, Color(1.0, 0.914, 0.659), true)
	name_line.clip_text = true
	name_line.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	name_line.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	who.add_child(name_line)
	who.add_child(_text(UIStyle.job_name(str(member.get("job", ""))), 13, SOFT))

	var level_row := HBoxContainer.new()
	level_row.add_theme_constant_override("separation", 5)
	info.add_child(level_row)
	level_row.add_child(_text("Lv.%d" % level_before, 14, Color(0.9, 0.93, 0.98)))
	## Shown when the bar reaches the new level.
	var on_level_up: Array[Control] = []
	if leveled:
		on_level_up = [_text("→", 14, SOFT), _text("Lv.%d" % level_after, 14, UIStyle.GOLD_BRIGHT, true),
			_tag(tr("DUTY_LEVEL_UP"), LEVEL_LINE, Color(0.165, 0.106, 0.0))]
		level_row.add_child(on_level_up[0])
		level_row.add_child(on_level_up[1])
	if hurt:
		_pin(card, _tag(tr("DUTY_INJURED"), HURT_LINE, Color.WHITE), 7)

	var gauge := ExpGauge.new()
	gauge.name = "DutyResultExpGauge"
	gauge.custom_minimum_size.y = 12
	info.add_child(gauge)
	var numbers := HBoxContainer.new()
	info.add_child(numbers)
	var gain := _text("", 14, GAIN, true)
	gain.name = "DutyResultExpGain"
	gain.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	numbers.add_child(gain)
	var total := _text("", 11, SOFT)
	total.name = "DutyResultExpTotal"
	numbers.add_child(total)

	if leveled:
		_pin(card, on_level_up[2], 33 if hurt else 7)
	# Drawn last, so the portrait never covers the border.
	card.add_child(_border(HURT_LINE if hurt else CARD_LINE, 2 if hurt else 1))
	if leveled and not hurt:
		on_level_up.append(_border(LEVEL_LINE, 2))
		card.add_child(on_level_up[3])

	_play_exp(member, gauge, gain, total, on_level_up)
	return card


func _border(tint: Color, width: int) -> Panel:
	var line := StyleBoxFlat.new()
	line.draw_center = false
	line.set_border_width_all(width)
	line.border_color = tint
	line.set_corner_radius_all(RADIUS)
	var border := Panel.new()
	border.add_theme_stylebox_override("panel", line)
	border.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return border


## Places a tag in the top right corner of the card.
func _pin(card: Control, tag: Control, top: int) -> void:
	var spot := _padded(tag, 7, top, 0)
	spot.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tag.size_flags_horizontal = Control.SIZE_SHRINK_END
	tag.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	card.add_child(spot)


func _tag(text: String, fill: Color, tint: Color) -> Control:
	var box := PanelContainer.new()
	var style := StyleBoxFlat.new()
	style.bg_color = fill
	style.set_corner_radius_all(3)
	style.content_margin_left = 7
	style.content_margin_right = 7
	box.add_theme_stylebox_override("panel", style)
	box.add_child(_text(text, 12, tint, true))
	return box


func _portrait(member: Dictionary, hurt: bool) -> Control:
	var face := TextureRect.new()
	face.name = "DutyResultPortrait"
	face.texture = _portrait_for(member)
	face.custom_minimum_size = Vector2(CARD_WIDTH, CARD_WIDTH)
	face.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	face.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	face.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	if hurt:
		face.self_modulate = Color(0.55, 0.52, 0.56)
	# The picture melts into the card below it.
	var fade := TextureRect.new()
	fade.texture = UIStyle.gradient(CARD_BG, Vector2(0, 1), [0.0, 1.0], [0.0, 1.0])
	fade.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	fade.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	fade.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	fade.anchor_top = 0.68
	face.add_child(fade)
	return face


## The bar fills from the old EXP to the new. On a level up it fills to the end first,
## then starts again on the new level.
func _play_exp(member: Dictionary, gauge: ExpGauge, gain: Label, total: Label, on_level_up: Array[Control]) -> void:
	var level_before := int(member.get("level_before", 1))
	var leveled := int(member.get("level_after", level_before)) > level_before
	var before := int(member.get("exp_before", 0))
	var after := int(member.get("exp_after", 0))
	var gained := int(member.get("exp_gained", 0))
	var need_after := int(member.get("exp_to_next", 0))
	var need_before := int(member.get("exp_need_before", 0))
	if not leveled:
		need_before = need_after ## 0 at the highest level.
	elif need_before <= 0:
		need_before = GameState.exp_to_next_level(level_before)
	var show_at := func(t: float) -> void:
		var old_level := leveled and t < 0.5
		var need := need_before if old_level or not leveled else need_after
		var from := before if old_level or not leveled else 0
		var to := need_before if old_level else after
		var part := t if not leveled else (t * 2.0 if old_level else t * 2.0 - 1.0)
		var now := lerpf(from, to, part)
		gauge.old_ratio = float(from) / need if need > 0 else 1.0 ## Highest level: full, nothing gained.
		gauge.new_ratio = clampf(now / need, 0.0, 1.0) if need > 0 else 1.0
		gauge.queue_redraw()
		gain.text = "EXP +%s" % _commas(roundi(gained * t))
		total.text = "%s / %s" % [_commas(roundi(now)), _commas(need)] if need > 0 else tr("DUTY_MAX").strip_edges()
		for part_shown in on_level_up:
			part_shown.modulate.a = 0.0 if old_level else 1.0
	show_at.call(0.0)
	var tween := gauge.create_tween()
	tween.tween_interval(FILL_DELAY)
	tween.tween_method(show_at, 0.0, 1.0, FILL_TIME).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)


func _commas(value: int) -> String:
	var digits := str(absi(value))
	var out := ""
	while digits.length() > 3:
		out = "," + digits.right(3) + out
		digits = digits.left(-3)
	return ("-" if value < 0 else "") + digits + out


# --- Rewards ---

func _rewards() -> Control:
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 6)
	box.add_child(_text(tr("DUTY_REWARDS"), 14, SOFT))
	var row := HFlowContainer.new()
	row.name = "DutyResultRewards"
	row.add_theme_constant_override("h_separation", 11)
	row.add_theme_constant_override("v_separation", 8)
	box.add_child(row)
	var gold := int(_report.get("gold", 0))
	var fame := int(_report.get("reputation", 0))
	if gold > 0:
		row.add_child(_slot(load(ICON_GOLD), "+%s G" % _commas(gold), tr("DUTY_REWARD_GOLD"), UIStyle.GOLD_BRIGHT))
	if fame > 0:
		row.add_child(_slot(load(ICON_REP), "+%s" % _commas(fame), tr("DUTY_REWARD_FAME")))
	var found := false
	var items: Variant = _report.get("items", [])
	if typeof(items) == TYPE_ARRAY:
		for entry in items:
			if typeof(entry) != TYPE_DICTIONARY:
				continue
			found = true
			var item_id := str(entry.get("id", ""))
			var item: Dictionary = GameState.get_item(item_id)
			if item.is_empty():
				item = {"id": item_id}
			var item_name := str(entry.get("name", item.get("name", item_id)))
			row.add_child(_slot(ItemUIScript.load_icon(item), "× %d" % int(entry.get("qty", 0)), I18n.t(item_name)))
	if not found:
		row.add_child(_slot(null, "", tr("DUTY_NO_ITEMS")))
	return box


# --- Next duty ---

## Repeat this duty, or give the party another one. Only for a party whose result waits.
func _next_duty() -> Control:
	var pid := str(_report.get("party_id", ""))
	var party: Dictionary = GameState._party_by_id(pid)
	if party.is_empty() or pid == GameState.expedition_party_id or str(party.get("duty_status", "")) != "done":
		return null
	var box := VBoxContainer.new()
	box.name = "DutyResultNext"
	box.add_theme_constant_override("separation", 6)
	box.add_child(_text(tr("DUTY_NEXT"), 14, SOFT))
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	box.add_child(row)

	var repeat_b := _next_button(tr("DUTY_REPEAT_THIS"), "DutyResultRepeat", 150)
	var repeat_block: String = GameState.party_duty_block_reason(pid, str(party.get("duty", "")), str(party.get("duty_village", "")))
	repeat_b.disabled = repeat_block != ""
	repeat_b.pressed.connect(func():
		if GameState.set_party_duty_repeat(pid, true):
			_on_close())
	row.add_child(repeat_b)

	var pick := OptionButton.new()
	pick.name = "DutyResultChoice"
	pick.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	pick.clip_text = true
	UIStyle.apply_slim_button(pick)
	pick.alignment = HORIZONTAL_ALIGNMENT_LEFT
	pick.custom_minimum_size = Vector2(0, 39)
	pick.get_popup().add_theme_font_size_override("font_size", 16)
	var choices: Array = GameState.party_duty_choices(pid)
	for choice in choices:
		pick.add_item(str(choice.label))
	row.add_child(pick)
	var assign_b := _next_button(tr("DUTY_ASSIGN_OTHER"), "DutyResultAssign", 150)
	row.add_child(assign_b)
	var why := _text("", 13, UIStyle.DANGER)
	why.name = "DutyResultBlock"
	box.add_child(why)

	## Starts on the first other duty that can begin now.
	var first := 0
	for i in choices.size():
		if str(choices[i].block) == "" and str(choices[i].duty) != str(party.get("duty", "")):
			first = i
			break
	var show_choice := func(i: int) -> void:
		var block := str(choices[i].block)
		assign_b.disabled = block != ""
		why.text = block if block != "" else repeat_block
		## An empty line keeps the height, so the window does not jump.
		if why.text == "":
			why.text = " "
	if choices.is_empty():
		pick.disabled = true
		assign_b.disabled = true
		why.text = repeat_block
	else:
		pick.select(first)
		show_choice.call(first)
		pick.item_selected.connect(show_choice)
	assign_b.pressed.connect(func():
		var choice: Dictionary = choices[pick.selected]
		if GameState.set_party_duty(pid, str(choice.duty), str(choice.target)) and GameState.start_party_duty(pid):
			_on_close())
	return box


func _next_button(text: String, id: String, width: float) -> Button:
	var b := Button.new()
	b.name = id
	b.text = text
	UIStyle.apply_slim_button(b)
	b.custom_minimum_size = Vector2(width, 39)
	return b


func _slot(icon: Texture2D, amount: String, caption: String, tint := Color.WHITE) -> Control:
	var box := PanelContainer.new()
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.067, 0.106, 0.188)
	style.border_color = Color(0.204, 0.314, 0.498)
	style.set_border_width_all(1)
	style.set_corner_radius_all(6)
	style.content_margin_left = 8
	style.content_margin_right = 14
	style.content_margin_top = 5
	style.content_margin_bottom = 5
	box.add_theme_stylebox_override("panel", style)
	box.custom_minimum_size.y = 52
	var line := HBoxContainer.new()
	line.add_theme_constant_override("separation", 10)
	box.add_child(line)
	if icon == null:
		style.content_margin_left = 14
		line.add_child(_text(caption, 14, Color(0.5, 0.57, 0.69)))
		return box
	var pic := TextureRect.new()
	pic.texture = icon
	pic.custom_minimum_size = Vector2(38, 38)
	pic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	pic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	pic.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	line.add_child(pic)
	var words := VBoxContainer.new()
	words.alignment = BoxContainer.ALIGNMENT_CENTER
	words.add_theme_constant_override("separation", -3)
	line.add_child(words)
	words.add_child(_text(amount, 17, tint, true))
	words.add_child(_text(caption, 12, SOFT))
	return box


func _portrait_for(row: Dictionary) -> Texture2D:
	var custom := str(row.get("portrait", ""))
	if custom == "":
		var member: Dictionary = GameState.get_member_by_id(str(row.get("id", "")))
		custom = str(member.get("portrait", ""))
	return portrait_of(custom, str(row.get("job", "lord")))


## The member's own picture, or the picture of the job.
static func portrait_of(custom: String, job: String) -> Texture2D:
	if custom != "" and ResourceLoader.exists(custom):
		return load(custom) as Texture2D
	var face_path := DETAIL_PORTRAIT_DIR + str(DETAIL_PORTRAIT.get(job, DETAIL_PORTRAIT["lord"]))
	if not ResourceLoader.exists(face_path):
		return load(PORTRAIT_DIR + "portrait_lord.png") as Texture2D
	# The lead portraits carry white strips inside their left and top edges.
	var art := load(face_path) as Texture2D
	var cut := AtlasTexture.new()
	cut.atlas = art
	cut.region = Rect2(Vector2(0.135, 0.045) * art.get_size(), Vector2(0.86, 0.86) * art.get_size())
	return cut


func _on_close() -> void:
	var report_id := str(_report.get("id", ""))
	visible = false
	if report_id != "":
		GameState.mark_duty_report_seen(report_id)
	closed.emit()


## Blue is the EXP held before, gold is what this duty added.
class ExpGauge extends Control:
	var old_ratio := 0.0
	var new_ratio := 0.0

	func _ready() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		resized.connect(queue_redraw)

	func _draw() -> void:
		var round_end := size.y * 0.5
		_bar(size.x, Color(0.024, 0.039, 0.078), round_end, round_end)
		var filled := size.x * clampf(new_ratio, 0.0, 1.0)
		var held := size.x * clampf(old_ratio, 0.0, 1.0)
		if filled >= 1.0:
			_bar(filled, Color(0.949, 0.749, 0.263), round_end, round_end, held if held >= 1.0 else 0.0)
		if held >= 1.0:
			_bar(held, Color(0.239, 0.427, 0.722), round_end, round_end if filled - held < 1.0 else 0.0)
		var rim := StyleBoxFlat.new()
		rim.draw_center = false
		rim.border_color = Color(0.204, 0.314, 0.498)
		rim.set_border_width_all(1)
		rim.set_corner_radius_all(int(round_end))
		draw_style_box(rim, Rect2(Vector2.ZERO, size))

	func _bar(to: float, fill: Color, left: float, right: float, from := 0.0) -> void:
		var box := StyleBoxFlat.new()
		box.bg_color = fill
		box.corner_radius_top_left = int(left)
		box.corner_radius_bottom_left = int(left)
		box.corner_radius_top_right = int(right)
		box.corner_radius_bottom_right = int(right)
		if from > 0.0:
			box.corner_radius_top_left = 0
			box.corner_radius_bottom_left = 0
		if to > from:
			draw_style_box(box, Rect2(from, 0, to - from, size.y))
