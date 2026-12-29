extends Control

## Credits roll from data/ui/credits.json. It ends on the guild members and a thank-you line.
## A click, touch or Esc skips to that end; only the button there returns to the title.

const DATA_PATH := "res://data/ui/credits.json"
const COLUMN_W := 860.0
const MemberSpriteScript = preload("res://scripts/ui/member_sprite.gd")
const LookCatalogScript = preload("res://scripts/combat/look_catalog.gd")

var speed := 60.0 ## Pixels per second.
var _roll: VBoxContainer
var _thanks: Label
var _hint: Label
var _back: Button
var _stopped := false


func _ready() -> void:
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	var bg := ColorRect.new()
	bg.color = Color(0.04, 0.05, 0.08)
	bg.set_anchors_preset(PRESET_FULL_RECT)
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(bg)
	_roll = VBoxContainer.new()
	_roll.add_theme_constant_override("separation", 6)
	_roll.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_roll)
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(DATA_PATH))
	var data: Dictionary = parsed if typeof(parsed) == TYPE_DICTIONARY else {}
	_line(str(data.get("title", "Guild Master")), 56, UIStyle.GOLD_BRIGHT)
	for section in data.get("sections", []):
		_gap(44)
		_line(str(section.get("heading", "")), 20, UIStyle.GOLD)
		for text in section.get("lines", []):
			_line(str(text), 26, UIStyle.TEXT)
	_gap(90)
	for notice in data.get("licenses", []):
		_line(str(notice.get("heading", "")), 18, UIStyle.GOLD)
		for text in notice.get("lines", []):
			_line(str(text), 15, UIStyle.TEXT_DIM)
		_gap(28)
	_add_members()
	_gap(200)
	_thanks = _line("Thank you for playing", 56, UIStyle.GOLD_BRIGHT)
	_hint = UIStyle.label("Click or press Esc to skip to the end", 15, UIStyle.TEXT_DIM)
	_hint.set_anchors_and_offsets_preset(PRESET_BOTTOM_RIGHT, PRESET_MODE_MINSIZE, 16)
	_hint.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_hint)
	_back = Button.new()
	_back.name = "BackToTitle"
	_back.text = "Back to Title"
	_back.custom_minimum_size = Vector2(220, 52)
	_back.visible = false
	UIStyle.apply_button(_back)
	_back.pressed.connect(SceneRouter.go_title)
	add_child(_back)
	_roll.position = Vector2(0, get_viewport_rect().size.y)


func _add_members() -> void:
	var members := _guild_members()
	if members.is_empty():
		return
	_gap(90)
	_line("Guild Members", 20, UIStyle.GOLD)
	_gap(16)
	var grid := HFlowContainer.new()
	grid.name = "MemberGrid"
	grid.alignment = FlowContainer.ALIGNMENT_CENTER
	grid.custom_minimum_size.x = COLUMN_W
	grid.add_theme_constant_override("h_separation", 4)
	grid.add_theme_constant_override("v_separation", 20)
	grid.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_roll.add_child(grid)
	for m in members:
		var cell := VBoxContainer.new()
		cell.custom_minimum_size.x = 140
		cell.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var pic: Control = MemberSpriteScript.make(m, 140.0)
		pic.custom_minimum_size.y = 120
		pic.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		## Hunt frames keep wide empty margins, so zoom in on the figure.
		var art: Control = pic.get_child(0)
		art.offset_left = -13
		art.offset_right = 13
		art.offset_top = -30
		art.offset_bottom = 16
		cell.add_child(pic)
		var name_label := UIStyle.label(str(m.get("name", "")), 16, UIStyle.TEXT)
		name_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		cell.add_child(name_label)
		grid.add_child(cell)


## Opened from a fresh title screen no game is loaded yet, so read the members from the latest save.
func _guild_members() -> Array:
	if not GameState.members.is_empty() or not GameState.has_save:
		return GameState.members
	var data: Variant = JSON.parse_string(FileAccess.get_file_as_string(GameState.slot_path(GameState.latest_slot())))
	var out: Array = []
	if typeof(data) == TYPE_DICTIONARY:
		for m in data.get("members", []):
			if typeof(m) == TYPE_DICTIONARY:
				LookCatalogScript.apply(m)
				out.append(m)
	return out


func _line(text: String, font_size: int, color: Color) -> Label:
	var lab := UIStyle.label(text, font_size, color)
	lab.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lab.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	lab.custom_minimum_size.x = COLUMN_W
	lab.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_roll.add_child(lab)
	return lab


func _gap(height: float) -> void:
	var space := Control.new()
	space.custom_minimum_size.y = height
	space.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_roll.add_child(space)


func _process(delta: float) -> void:
	var view := get_viewport_rect().size
	_roll.position.x = (view.x - COLUMN_W) * 0.5
	var end_y := view.y * 0.5 - _thanks.position.y - _thanks.size.y * 0.5
	if not _stopped:
		_roll.position.y -= speed * delta
		if _roll.position.y <= end_y:
			_stop()
	if _stopped:
		_roll.position.y = end_y
		_back.position = Vector2((view.x - _back.size.x) * 0.5, view.y * 0.5 + _thanks.size.y * 0.5 + 40.0)


func _input(event: InputEvent) -> void:
	if _stopped:
		return
	if (event is InputEventMouseButton or event is InputEventScreenTouch) and event.is_pressed() \
			or event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		_stop()


func _stop() -> void:
	_stopped = true
	_hint.visible = false
	## The tap that skipped must not also land on the button.
	await get_tree().create_timer(0.4).timeout
	_back.visible = true
	_back.grab_focus()
