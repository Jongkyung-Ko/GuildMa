extends Control

## Vertical floor travel after dungeon-floor clear.
## Underground: Up = shallower, Down = deeper.
## Ascending castle (ascend): Up = next higher floor, Down = back toward the entrance.
## Hunting N/E/S/W maze pad is intentionally separate.

signal travel_floor(delta: int)

const DIRS := ["UP", "DOWN"]
const LABELS := {"UP": "↑", "DOWN": "↓"}
const NAMES := {"UP": "위층", "DOWN": "아래층"}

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


func _ascends() -> bool:
	return GameState != null and GameState.has_method("dungeon_ascends") and bool(GameState.dungeon_ascends(dungeon_id))


func _build() -> void:
	var mobile := UIStyle.is_mobile_like() if UIStyle else false
	var sz := Vector2(72, 56) if mobile else Vector2(64, 48)
	var positions := {
		"UP": Vector2(0.5, 0.18),
		"DOWN": Vector2(0.5, 0.78),
	}
	for d in DIRS:
		var b := Button.new()
		b.text = "%s\n%s" % [LABELS[d], NAMES[d]]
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
	var ascend := _ascends()
	var any := false

	var up: Button = _buttons["UP"]
	var down: Button = _buttons["DOWN"]
	if ascend:
		var can_up := GameState.dungeon_can_go_next(dungeon_id)
		up.visible = cur < max_f
		up.disabled = not can_up
		if cur >= max_f:
			up.tooltip_text = "정상"
		elif can_up:
			up.tooltip_text = "위층 (%d층)" % (cur + 1)
		else:
			up.tooltip_text = "이 층의 적을 모두 처치해야 올라갈 수 있습니다"
		if up.visible:
			any = true

		down.visible = cur > 1
		down.disabled = cur <= 1
		down.tooltip_text = "아래층 (%d층)" % (cur - 1) if cur > 1 else "입구"
		if down.visible:
			any = true
	else:
		up.visible = cur > 1
		up.disabled = cur <= 1
		up.tooltip_text = "위층 (%d층)" % (cur - 1) if cur > 1 else "입구"
		if up.visible:
			any = true

		var can_down := GameState.dungeon_can_go_next(dungeon_id)
		down.visible = cur < max_f
		down.disabled = not can_down
		if cur >= max_f:
			down.tooltip_text = "최심부"
		elif can_down:
			down.tooltip_text = "아래층 (%d층)" % (cur + 1)
		else:
			down.tooltip_text = "이 층의 적을 모두 처치해야 내려갈 수 있습니다"
		if down.visible:
			any = true

	visible = any


func _on_pressed(dir: String) -> void:
	if _busy or dungeon_id == "":
		return
	var ascend := _ascends()
	var delta := 0
	if ascend:
		delta = 1 if dir == "UP" else -1
		var cur := GameState.dungeon_current_floor(dungeon_id)
		if dir == "UP" and not GameState.dungeon_can_go_next(dungeon_id):
			return
		if dir == "DOWN" and cur <= 1:
			return
	else:
		delta = -1 if dir == "UP" else 1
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
