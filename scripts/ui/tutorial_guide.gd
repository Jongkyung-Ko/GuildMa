extends CanvasLayer

## First tutorial: town → guild home → auto setup → even duties → party status in town.
## Lives on the root window, so it stays while the scenes change. Only the lit control can be used.
## The on/off choice belongs to the device, not to a save slot. Finishing turns it off.

const I18n = preload("res://scripts/core/i18n.gd")
const CONFIG := "user://display.cfg" ## Shared with the language and the window mode.
const NODE_NAME := "TutorialGuide"
const TOWN := "res://scenes/town/town.tscn"
const HALL := "res://scenes/facilities/guild_hall.tscn"
## Leaves without turning itself off when the control to light never shows up.
const LOST_SEC := 5.0
const GAP := 16.0
## Each step starts with the lit control blinking, to draw the eye. Under three flashes a second.
const BLINK_COUNT := 4
const BLINK_SEC := 0.6
const BLINK_GROW := 10.0
const POPUP_GAP := 410.0 ## Room for the party popup that the town shows above its status bar.
const DIM := Color(0.0, 0.0, 0.02, 0.66)

## scene: where the step happens. find: names of the control to light, first visible one wins.
## read: the step only explains, and goes on with the button in the bubble.
const STEPS := [
	{"id": "enter", "scene": TOWN, "find": ["Hotspot_guild"], "text": "TUTORIAL_ENTER_GUILD"},
	{"id": "party", "scene": HALL, "find": ["FormationMenuBtn_party", "NavBtn_party"], "text": "TUTORIAL_OPEN_PARTY"},
	{"id": "fill", "scene": HALL, "find": ["FillPartyButton"], "text": "TUTORIAL_AUTO_SETUP"},
	{"id": "filled", "scene": HALL, "find": ["PartyKindOption"], "text": "TUTORIAL_AUTO_SETUP_DONE", "read": true},
	{"id": "duty", "scene": HALL, "find": ["FormationMenuBtn_duty", "NavBtn_duty"], "text": "TUTORIAL_OPEN_DUTY"},
	{"id": "even", "scene": HALL, "find": ["DutyEvenButton"], "text": "TUTORIAL_SHARE_EVENLY"},
	{"id": "shared", "scene": HALL, "find": ["DutyScroll"], "text": "TUTORIAL_SHARE_EVENLY_DONE", "read": true},
	{"id": "town", "scene": HALL, "find": ["FormationMenuBtn_facility", "NavBtn_facility"], "text": "TUTORIAL_BACK_TO_TOWN"},
	{"id": "status", "scene": TOWN, "find": ["PartyStatusPanel"], "text": "TUTORIAL_PARTY_STATUS", "read": true},
]

var _index := -1
var _read := false
var _target: Control
var _pressed := false
var _lost := 0.0
var _gold_before := 0
var _shades: Array[ColorRect] = []
var _cover: Control
var _frame: Panel
var _flash: ColorRect
var _blink := 0.0 ## Seconds since the control of this step was first lit.
var _bubble: PanelContainer
var _count: Label
var _text: Label
var _next: Button


static func is_enabled() -> bool:
	var cfg := ConfigFile.new()
	return cfg.load(CONFIG) == OK and bool(cfg.get_value("tutorial", "enabled", false))


static func set_enabled(on: bool) -> void:
	var cfg := ConfigFile.new()
	cfg.load(CONFIG)
	cfg.set_value("tutorial", "enabled", on)
	cfg.save(CONFIG)


## Called by the title screen. On for a new player, off for someone who already has a save.
static func init_choice(has_save: bool) -> void:
	var cfg := ConfigFile.new()
	cfg.load(CONFIG)
	if not cfg.has_section_key("tutorial", "enabled"):
		set_enabled(not has_save)


## Called by the town each time it opens.
static func start_if_enabled(tree: SceneTree) -> void:
	if not is_enabled() or tree.root.has_node(NODE_NAME):
		return
	var guide: CanvasLayer = load("res://scripts/ui/tutorial_guide.gd").new()
	guide.name = NODE_NAME
	tree.root.add_child.call_deferred(guide)


func _ready() -> void:
	layer = 50
	_build()
	_go(0)


func _build() -> void:
	for i in 4:
		var shade := ColorRect.new()
		shade.color = DIM
		add_child(shade)
		_shades.append(shade)
	_cover = Control.new() ## Keeps the pointer off the lit control while a step only explains.
	add_child(_cover)
	_flash = ColorRect.new()
	_flash.color = UIStyle.GOLD_BRIGHT
	_flash.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_flash)
	_frame = Panel.new()
	_frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var line := StyleBoxFlat.new()
	line.draw_center = false
	line.border_color = UIStyle.GOLD_BRIGHT
	line.set_border_width_all(3)
	line.set_corner_radius_all(6)
	_frame.add_theme_stylebox_override("panel", line)
	add_child(_frame)

	var big: bool = UIStyle.is_mobile_like()
	_bubble = PanelContainer.new()
	_bubble.name = "TutorialBubble"
	var style := UIStyle.window_style()
	style.set_content_margin_all(18)
	_bubble.add_theme_stylebox_override("panel", style)
	add_child(_bubble)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 10)
	_bubble.add_child(box)
	_count = UIStyle.label("", 19 if big else 13, UIStyle.GOLD_BRIGHT)
	box.add_child(_count)
	_text = UIStyle.label("", 25 if big else 17, UIStyle.TEXT)
	_text.name = "TutorialText"
	_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_text.custom_minimum_size.x = 640 if big else 470
	box.add_child(_text)
	var row := HBoxContainer.new()
	box.add_child(row)
	row.alignment = BoxContainer.ALIGNMENT_END
	_next = _button("", "TutorialNext", big)
	_next.pressed.connect(_advance)
	row.add_child(_next)


func _button(text: String, node_name: String, big: bool) -> Button:
	var b := Button.new()
	b.name = node_name
	b.text = text
	b.focus_mode = Control.FOCUS_NONE
	b.custom_minimum_size = Vector2(150, 56) if big else Vector2(100, 34)
	UIStyle.apply_button(b)
	b.add_theme_font_size_override("font_size", 22 if big else 15)
	return b


func finish() -> void:
	set_enabled(false)
	queue_free()


func _advance() -> void:
	if _index + 1 >= STEPS.size():
		finish()
	else:
		_go(_index + 1)


func _go(index: int) -> void:
	_index = index
	_target = null
	_pressed = false
	_lost = 0.0
	_blink = 0.0
	var step: Dictionary = STEPS[index]
	_read = bool(step.get("read", false))
	var text := tr(str(step["text"]))
	match str(step["id"]):
		"fill":
			var waiting: int = GameState.list_unassigned_members().size()
			_read = waiting == 0
			text = tr("TUTORIAL_AUTO_SETUP_NOT_NEEDED") if _read else text % waiting
		"even":
			_gold_before = GameState.gold
			_read = not _can_share_duties()
			if _read:
				text = tr("TUTORIAL_SHARE_EVENLY_NOT_NEEDED")
		"shared":
			text = text % GameState.PARTY_DUTY_MIN
			var cost: int = _gold_before - GameState.gold
			if cost > 0:
				text += "\n" + tr("TUTORIAL_TRAINING_COST") % _with_commas(cost)
	_count.text = "%s  %d / %d" % [tr("TUTORIAL_TITLE"), index + 1, STEPS.size()]
	_text.text = _by_sentence(text)
	_next.visible = _read
	_next.text = tr("TUTORIAL_DONE") if index + 1 == STEPS.size() else tr("TUTORIAL_NEXT")
	_place()


func _with_commas(n: int) -> String:
	var s := str(n)
	for i in range(s.length() - 3, 0, -3):
		s = s.insert(i, ",")
	return s


## One sentence to a line, so a long text does not break inside a Korean word.
func _by_sentence(text: String) -> String:
	return text.replace(". ", ".\n").replace("。", "。\n").strip_edges()


## A delegated party that the even share would send out now.
func _can_share_duties() -> bool:
	for pid in GameState.list_guild_party_ids():
		var id := str(pid)
		var ids: Array = GameState.get_guild_party(id)
		if id == GameState.expedition_party_id or ids.size() < GameState.PARTY_DUTY_MIN:
			continue
		if str(GameState._party_by_id(id).get("duty_status", "")) == "running" \
				or GameState.is_party_training(id) or GameState.is_mine_party(id):
			continue
		if not ids.any(func(mid): return bool(GameState.get_member_by_id(str(mid)).get("injured", false))):
			return true
	return false


func _process(delta: float) -> void:
	if get_index() != get_parent().get_child_count() - 1:
		get_parent().move_child(self, -1) ## The last child gets the input first.
	if _step_done():
		_advance()
		return
	_place()
	if _target != null:
		_blink += delta
	_lost = 0.0 if _target != null else _lost + delta
	if _lost > LOST_SEC:
		queue_free()


## Steps that open a page wait for the page, the others for the press.
func _step_done() -> bool:
	if _read:
		return false
	var scene := get_tree().current_scene
	if scene == null:
		return false
	match str(STEPS[_index]["id"]):
		"enter":
			return scene.scene_file_path == HALL
		"town":
			return scene.scene_file_path == TOWN
		"party":
			return _is_open(scene, "PartyFormation")
		"duty":
			return _is_open(scene, "PartyDutyPanel")
	return _pressed


func _is_open(scene: Node, page: String) -> bool:
	var node := scene.find_child(page, true, false) as Control
	return node != null and node.is_visible_in_tree()


func _find_target() -> Control:
	var scene := get_tree().current_scene
	if scene == null or scene.scene_file_path != str(STEPS[_index]["scene"]):
		return null
	for node_name in STEPS[_index]["find"]:
		var node := scene.find_child(node_name, true, false) as Control
		if node != null and node.is_visible_in_tree() and node.size.x > 1.0:
			return node
	return null


func _hole() -> Rect2:
	var rect := _target.get_global_rect()
	if _target.name == "Hotspot_guild":
		## The warehouse reaches into the left edge of the guild building.
		rect = rect.grow_side(SIDE_LEFT, -rect.size.x * 0.11)
	return rect.grow(4.0).intersection(get_viewport().get_visible_rect())


func _place() -> void:
	var found := _find_target()
	if found != _target:
		_target = found
		if found is BaseButton:
			found.pressed.connect(func(): _pressed = true, CONNECT_ONE_SHOT)
	var shown := _target != null
	for node: Control in _shades + [_cover, _flash, _frame, _bubble]:
		node.visible = shown
	if not shown:
		return
	var view := get_viewport().get_visible_rect().size
	var hole := _hole()
	_put(_shades[0], Rect2(0, 0, view.x, hole.position.y))
	_put(_shades[1], Rect2(0, hole.end.y, view.x, view.y - hole.end.y))
	_put(_shades[2], Rect2(0, hole.position.y, hole.position.x, hole.size.y))
	_put(_shades[3], Rect2(hole.end.x, hole.position.y, view.x - hole.end.x, hole.size.y))
	_put(_cover, hole)
	_cover.visible = _read
	var wave := _blink_wave()
	_put(_flash, hole)
	## A lit area as large as a page would flash the whole screen, so only its frame blinks.
	_flash.modulate.a = 0.5 * wave if hole.get_area() < view.x * view.y * 0.25 else 0.0
	_put(_frame, hole.grow(BLINK_GROW * wave).intersection(Rect2(Vector2.ZERO, view)))
	_frame.modulate.a = 1.0 if _blink_done() else 0.25 + 0.75 * wave
	_bubble.reset_size()
	_bubble.position = _bubble_spot(hole, _bubble.size, view)


func _blink_done() -> bool:
	return _blink >= BLINK_COUNT * BLINK_SEC


## 0 to 1 and back for each blink, then 0.
func _blink_wave() -> float:
	if _blink_done():
		return 0.0
	return 0.5 - 0.5 * cos(TAU * _blink / BLINK_SEC)


func _put(node: Control, rect: Rect2) -> void:
	node.position = rect.position
	node.size = rect.size


## Below, above, right or left of the lit control. In its lower right corner when it fills the screen.
func _bubble_spot(hole: Rect2, box: Vector2, view: Vector2) -> Vector2:
	var mid := hole.get_center() - box * 0.5
	var limit := view - box - Vector2(GAP, GAP)
	var spot := hole.end - box - Vector2(GAP, GAP)
	if _target.name == "PartyKindOption": ## The chosen party is shown below it.
		spot = Vector2(hole.position.x - GAP - box.x, hole.position.y)
	elif hole.end.y + GAP <= limit.y:
		spot = Vector2(mid.x, hole.end.y + GAP)
	elif hole.position.y - GAP - box.y >= GAP:
		var gap := POPUP_GAP if _target.name == "PartyStatusPanel" else GAP
		spot = Vector2(mid.x, hole.position.y - gap - box.y)
	elif hole.end.x + GAP <= limit.x:
		spot = Vector2(hole.end.x + GAP, mid.y)
	elif hole.position.x - GAP - box.x >= GAP:
		spot = Vector2(hole.position.x - GAP - box.x, mid.y)
	return spot.clamp(Vector2(GAP, GAP), limit.max(Vector2(GAP, GAP)))


## Screens also read the input by themselves, so presses elsewhere stop here.
func _input(event: InputEvent) -> void:
	if event is InputEventMouseButton or event is InputEventScreenTouch:
		if event.pressed and not _may_press(event.position):
			get_viewport().set_input_as_handled()
	elif event is InputEventKey or event is InputEventJoypadButton:
		get_viewport().set_input_as_handled()
		if event.is_action_pressed("ui_accept") and _target != null:
			if _read:
				_advance()
			elif _target is BaseButton:
				_target.pressed.emit()
			else:
				get_tree().current_scene._enter_facility("guild")


func _may_press(at: Vector2) -> bool:
	if _target == null:
		return false
	return _bubble.get_global_rect().has_point(at) or (not _read and _hole().has_point(at))
