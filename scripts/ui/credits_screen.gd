extends Control

## Credits roll from data/ui/credits.json. A click, touch or Esc skips it; the end returns to the title.

const DATA_PATH := "res://data/ui/credits.json"
const COLUMN_W := 860.0

var speed := 60.0 ## Pixels per second.
var _roll: VBoxContainer
var _leaving := false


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
	var hint := UIStyle.label("Click or press Esc to skip", 15, UIStyle.TEXT_DIM)
	hint.set_anchors_and_offsets_preset(PRESET_BOTTOM_RIGHT, PRESET_MODE_MINSIZE, 16)
	hint.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(hint)
	_roll.position = Vector2(0, get_viewport_rect().size.y)


func _line(text: String, font_size: int, color: Color) -> void:
	var lab := UIStyle.label(text, font_size, color)
	lab.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lab.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	lab.custom_minimum_size.x = COLUMN_W
	lab.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_roll.add_child(lab)


func _gap(height: float) -> void:
	var space := Control.new()
	space.custom_minimum_size.y = height
	space.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_roll.add_child(space)


func _process(delta: float) -> void:
	_roll.position.x = (get_viewport_rect().size.x - COLUMN_W) * 0.5
	_roll.position.y -= speed * delta
	if _roll.position.y + _roll.size.y < 0.0:
		_leave()


func _input(event: InputEvent) -> void:
	if (event is InputEventMouseButton or event is InputEventScreenTouch) and event.is_pressed() \
			or event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		_leave()


func _leave() -> void:
	if _leaving:
		return
	_leaving = true
	SceneRouter.go_title()
