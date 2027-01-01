extends PanelContainer

## Small window over the town's party bar: what a party does, when it ends,
## how likely it succeeds, and how its members are. A party on standby shows its members.

const I18n = preload("res://scripts/core/i18n.gd")
const ResultPanel = preload("res://scripts/ui/party_duty_result_panel.gd")

const WIDTH := 292.0
const GAP := 8.0
const SOFT := Color(0.624, 0.698, 0.824)
const NAME := Color(1.0, 0.914, 0.659)
const BAR_BACK := Color(0.024, 0.039, 0.078)
const BAR_FILL := Color(0.239, 0.427, 0.722)

var _shown := "" ## Everything the content depends on. Rebuilt only when it changes.


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	z_index = 40
	visible = false
	custom_minimum_size.x = WIDTH
	var frame := UIStyle.slim_panel_style()
	frame.bg_color.a = 0.98
	frame.border_color = UIStyle.SLIM_CHOSEN[1]
	frame.content_margin_left = 14
	frame.content_margin_right = 14
	add_theme_stylebox_override("panel", frame)


## Shows the party of this cell above it. null hides the window.
func follow(cell: Control) -> void:
	if cell == null:
		visible = false
		return
	var pid := str(cell.get_meta("party_id"))
	var now := "|".join([pid, cell.get_meta("detail"), GameState.time_text(), TranslationServer.get_locale()])
	if now != _shown or not visible:
		_shown = now
		_rebuild(pid, cell)
		visible = true
	reset_size()
	var spot := cell.get_global_rect()
	var bar_top := (cell.get_parent().get_parent() as Control).get_global_rect().position.y
	if cell.get_parent().name == "PartyStatusList":
		bar_top = spot.position.y
	var room := get_parent_control().size
	position = Vector2(clampf(spot.get_center().x - size.x * 0.5, 12.0, room.x - size.x - 12.0), bar_top - size.y - GAP).round()


func _rebuild(pid: String, cell: Control) -> void:
	for child in get_children():
		child.free()
	var state := str(cell.get_meta("state"))
	var party: Dictionary = GameState._party_by_id(pid)
	var members: Array[Dictionary] = []
	for id in GameState.get_guild_party(pid):
		var member: Dictionary = GameState.get_member_by_id(str(id))
		if not member.is_empty():
			members.append(member)
	var box := VBoxContainer.new()
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_theme_constant_override("separation", 4)
	add_child(box)

	box.add_child(_text(I18n.t(str(cell.get_meta("title"))), 17, UIStyle.GOLD_BRIGHT, true))
	box.add_child(_text(str(cell.get_meta("detail")), 13, SOFT))

	if state in ["duty", "training"]:
		var total := maxi(1, int(party.get("duty_total_min", 1)))
		var left := int(party.get("duty_left_min", 0))
		if state == "training":
			total = GameState.party_training_total_min(pid)
			left = GameState.party_training_left_min(pid)
		var done := clampf(1.0 - float(left) / total, 0.0, 1.0)
		box.add_child(_bar(done))
		box.add_child(_line(tr("DUTY_PROGRESS"), "%d%%" % roundi(done * 100.0)))
		box.add_child(_line(tr("DUTY_TIME_LEFT"), GameState._format_game_minutes(left)))
		box.add_child(_line(tr("DUTY_FINISH_AT"), GameState.time_text_after(left)))
		var chance: float = 1.0 if state == "training" else GameState.party_duty_success_chance(party)
		var tint := UIStyle.OK if chance >= 0.75 else (UIStyle.GOLD_BRIGHT if chance >= 0.55 else UIStyle.DANGER)
		box.add_child(_line(tr("DUTY_SUCCESS_CHANCE"), "%d%%" % roundi(chance * 100.0), tint))
	box.add_child(_line(tr("DUTY_AVERAGE_LEVEL"), "Lv.%.1f" % _average_level(members)))

	var rule := ColorRect.new()
	rule.color = Color(UIStyle.SLIM_LINE, 0.5)
	rule.custom_minimum_size.y = 1
	rule.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_child(rule)
	for member in members:
		box.add_child(_member_line(member))


func _average_level(members: Array[Dictionary]) -> float:
	var total := 0.0
	for member in members:
		total += float(member.get("level", 1))
	return total / maxf(1.0, members.size())


func _member_line(member: Dictionary) -> Control:
	var hurt := bool(member.get("injured", false))
	var row := HBoxContainer.new()
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_theme_constant_override("separation", 7)
	var face := TextureRect.new()
	face.texture = ResultPanel.portrait_of(str(member.get("portrait", "")), str(member.get("job", "lord")))
	face.custom_minimum_size = Vector2(30, 30)
	face.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	face.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	face.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	face.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(face)
	var who := _text(I18n.t(str(member.get("name", ""))), 14, NAME, true)
	who.clip_text = true
	who.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	who.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(who)
	var job := _text(UIStyle.job_name(str(member.get("job", ""))), 12, SOFT)
	job.custom_minimum_size.x = 44
	row.add_child(job)
	var level := _text("Lv.%d" % int(member.get("level", 1)), 13, Color(0.9, 0.93, 0.98))
	level.custom_minimum_size.x = 42
	row.add_child(level)
	var health := _text(tr("DUTY_INJURED") if hurt else tr("DUTY_HEALTHY"), 13, UIStyle.DANGER if hurt else UIStyle.OK)
	health.custom_minimum_size.x = 30
	health.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	row.add_child(health)
	return row


func _line(caption: String, value: String, tint := Color.WHITE) -> Control:
	var row := HBoxContainer.new()
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var left := _text(caption, 13, SOFT)
	left.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(left)
	row.add_child(_text(value, 14, tint, true))
	return row


func _bar(done: float) -> ProgressBar:
	var bar := ProgressBar.new()
	bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bar.show_percentage = false
	bar.max_value = 1.0
	bar.step = 0.001
	bar.value = done
	bar.custom_minimum_size.y = 9
	for look in [["background", BAR_BACK], ["fill", BAR_FILL]]:
		var style := StyleBoxFlat.new()
		style.bg_color = look[1]
		style.set_corner_radius_all(4)
		bar.add_theme_stylebox_override(look[0], style)
	return bar


func _text(text: String, font_size: int, tint: Color, bold := false) -> Label:
	var line := UIStyle.label(text, font_size, tint)
	if bold and UIStyle.ui_font_bold:
		line.add_theme_font_override("font", UIStyle.ui_font_bold)
	line.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	line.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return line
