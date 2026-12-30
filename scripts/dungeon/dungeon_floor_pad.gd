extends Control

## Vertical floor travel after dungeon-floor clear. Up = shallower, Down = deeper.
## Hunting N/E/S/W maze pad is intentionally separate.

const I18n = preload("res://scripts/core/i18n.gd")

signal travel_floor(delta: int)

const DIRS := ["UP", "DOWN"]
const LABELS := {"UP": "↑", "DOWN": "↓"}
const NAMES := {"UP": "DUNGEON_UP", "DOWN": "DUNGEON_DOWN"}

var dungeon_id: String = ""
var _buttons: Dictionary = {}  # dir -> Button
var _busy: bool = false


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_build()
	visible = false


func setup(id: String) -> void:
	dungeon_id = id


func _build() -> void:
	var mobile := UIStyle.is_mobile_like() if UIStyle else false
	var sz := Vector2(72, 56) if mobile else Vector2(64, 48)
	var positions := {
		"UP": Vector2(0.5, 0.18),
		"DOWN": Vector2(0.5, 0.78),
	}
	for d in DIRS:
		var b := Button.new()
		b.text = "%s\n%s" % I18n.a([LABELS[d], NAMES[d]])
		b.custom_minimum_size = sz
		b.focus_mode = Control.FOCUS_NONE
		UIStyle.apply_button(b)
		UIStyle.apply_font(b, 13 if mobile else 12)
		b.set_anchors_preset(Control.PRESET_TOP_LEFT)
		b.anchor_left = positions[d].x
		b.anchor_right = positions[d].x
		b.anchor_top = positions[d].y
		b.anchor_bottom = positions[d].y
		b.offset_left = -sz.x * 0.5
		b.offset_right = sz.x * 0.5
		b.offset_top = -sz.y * 0.5
		b.offset_bottom = sz.y * 0.5
		var dir_copy: String = str(d)
		b.pressed.connect(func(): _on_pressed(dir_copy))
		add_child(b)
		_buttons[d] = b
		b.visible = false


func refresh(show_pad: bool) -> void:
	_busy = false
	if not show_pad or dungeon_id == "" or GameState == null:
		visible = false
		for d in DIRS:
			(_buttons[d] as Button).visible = false
		return
	var cur := GameState.dungeon_current_floor(dungeon_id)
	var def := GameState.get_dungeon_def(dungeon_id)
	var max_f := int(def.get("max_floor", 1))
	var any := false

	var up: Button = _buttons["UP"]
	up.visible = cur > 1
	up.disabled = cur <= 1
	up.tooltip_text = tr("DUNGEON_UP_F") % (cur - 1) if cur > 1 else tr("COMMON_ENTRANCE")
	if up.visible:
		any = true

	var down: Button = _buttons["DOWN"]
	var can_down := GameState.dungeon_can_go_next(dungeon_id)
	down.visible = cur < max_f
	down.disabled = not can_down
	if cur >= max_f:
		down.tooltip_text = tr("DUNGEON_DEEPEST_FLOOR")
	elif can_down:
		down.tooltip_text = tr("DUNGEON_DOWN_F") % (cur + 1)
	else:
		down.tooltip_text = tr("DUNGEON_DEFEAT_EVERY_ENEMY_ON_THIS_FLOOR")
	if down.visible:
		any = true

	visible = any


func _on_pressed(dir: String) -> void:
	if _busy or dungeon_id == "":
		return
	var delta := -1 if dir == "UP" else 1
	if dir == "UP":
		var cur := GameState.dungeon_current_floor(dungeon_id)
		if cur <= 1:
			return
	elif not GameState.dungeon_can_go_next(dungeon_id):
		return
	_busy = true
	for d in DIRS:
		(_buttons[d] as Button).disabled = true
	travel_floor.emit(delta)
