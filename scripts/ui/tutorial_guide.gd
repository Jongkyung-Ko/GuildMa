extends CanvasLayer

## First tutorial in three chapters: parties and duties, one quest, recruiting at the inn.
## Lives on the root window, so it stays while the scenes change. Only the lit control can be used.
## The on/off choice belongs to the device, not to a save slot. Finishing turns it off.
## A player who quits comes back to the start of the chapter.

const I18n = preload("res://scripts/core/i18n.gd")
const DimShader = preload("res://shaders/tutorial_dim.gdshader")
const CONFIG := "user://display.cfg" ## Shared with the language and the window mode.
const NODE_NAME := "TutorialGuide"
const TOWN := "res://scenes/town/town.tscn"
const HALL := "res://scenes/facilities/guild_hall.tscn"
const FACILITY := "res://scenes/facilities/facility.tscn"
const COMBAT := "res://scenes/combat/combat.tscn"
const RECRUIT_JOBS := ["tank", "dps", "healer", "mage"]
## Fame lent while recruiting, so one candidate of every job is open.
const LENT_FAME := 50
## Part of a building's area that a neighbour covers.
const CROP := {"Hotspot_guild": [SIDE_LEFT, 0.11], "Hotspot_inn": [SIDE_TOP, 0.49]}
## Leaves without turning itself off when the control to light never shows up.
const LOST_SEC := 5.0
const GAP := 16.0
## Each step starts with the lit control blinking, to draw the eye. Under three flashes a second.
const BLINK_COUNT := 4
const BLINK_SEC := 0.6
const BLINK_GROW := 10.0
const POPUP_GAP := 410.0 ## Room for the party popup that the town shows above its status bar.
const DIM_EDGE := 8.0 ## The dark sheet reaches past the screen on every side.
const DIM := Color(0.0, 0.0, 0.02, 0.66)

## scene: where the step happens. find: names of the control to light, first visible one wins.
## "A/B" is B inside A, and %s is the step's quest or adventurer.
## read: the step only explains, and goes on with the button in the bubble.
const STEPS := [
	{"chapter": 0, "id": "enter", "scene": TOWN, "find": ["Hotspot_guild"], "text": "TUTORIAL_ENTER_GUILD"},
	{"chapter": 0, "id": "party", "scene": HALL, "find": ["FormationMenuBtn_party", "NavBtn_party"], "text": "TUTORIAL_OPEN_PARTY"},
	{"chapter": 0, "id": "fill", "scene": HALL, "find": ["FillPartyButton"], "text": "TUTORIAL_AUTO_SETUP"},
	{"chapter": 0, "id": "filled", "scene": HALL, "find": ["PartyKindOption"], "text": "TUTORIAL_AUTO_SETUP_DONE", "read": true},
	{"chapter": 0, "id": "duty", "scene": HALL, "find": ["FormationMenuBtn_duty", "NavBtn_duty"], "text": "TUTORIAL_OPEN_DUTY"},
	{"chapter": 0, "id": "even", "scene": HALL, "find": ["DutyEvenButton"], "text": "TUTORIAL_SHARE_EVENLY"},
	{"chapter": 0, "id": "shared", "scene": HALL, "find": ["DutyScroll"], "text": "TUTORIAL_SHARE_EVENLY_DONE", "read": true},
	{"chapter": 0, "id": "town", "scene": HALL, "find": ["FormationMenuBtn_facility", "NavBtn_facility"], "text": "TUTORIAL_BACK_TO_TOWN"},
	{"chapter": 0, "id": "status", "scene": TOWN, "find": ["PartyStatusPanel"], "text": "TUTORIAL_PARTY_STATUS", "read": true},
	{"chapter": 1, "id": "quest", "scene": TOWN, "find": ["Hotspot_quest"], "text": "TUTORIAL_OPEN_QUESTS"},
	{"chapter": 1, "id": "accept", "scene": FACILITY, "find": ["QuestCard_%s/QuestAction"], "text": "TUTORIAL_ACCEPT_QUEST"},
	{"chapter": 1, "id": "choice", "scene": FACILITY, "find": ["QuestCard_%s"], "text": "TUTORIAL_FIGHT_OR_SKIP", "read": true},
	{"chapter": 1, "id": "battle", "scene": COMBAT, "find": [], "text": ""},
	{"chapter": 1, "id": "reward", "scene": "", "find": ["TownFame", "FacilityMoney"], "text": "TUTORIAL_MISSION_REWARD", "read": true},
	{"chapter": 2, "id": "leave", "scene": FACILITY, "find": ["BackToTown"], "text": "TUTORIAL_LEAVE_QUESTS"},
	{"chapter": 2, "id": "inn", "scene": TOWN, "find": ["Hotspot_inn"], "text": "TUTORIAL_OPEN_INN"},
	{"chapter": 2, "id": "fame", "scene": FACILITY, "find": ["FacilityMoney"], "text": "TUTORIAL_LENT_FAME", "read": true},
	{"chapter": 2, "id": "tank", "scene": FACILITY, "find": ["InnCard_%s/RecruitButton"], "text": "TUTORIAL_RECRUIT_TANK"},
	{"chapter": 2, "id": "dps", "scene": FACILITY, "find": ["InnCard_%s/RecruitButton"], "text": "TUTORIAL_RECRUIT_DPS"},
	{"chapter": 2, "id": "healer", "scene": FACILITY, "find": ["InnCard_%s/RecruitButton"], "text": "TUTORIAL_RECRUIT_HEALER"},
	{"chapter": 2, "id": "mage", "scene": FACILITY, "find": ["InnCard_%s/RecruitButton"], "text": "TUTORIAL_RECRUIT_MAGE"},
	{"chapter": 2, "id": "hired", "scene": FACILITY, "find": ["InnScroll"], "text": "TUTORIAL_RECRUIT_DONE", "read": true},
]
const CHAPTERS := ["TUTORIAL_CHAPTER_PARTY", "TUTORIAL_CHAPTER_QUEST", "TUTORIAL_CHAPTER_RECRUIT"]

var _index := -1
var _subject := "" ## Quest id or adventurer id of this step.
var _quest := ""
var _clears_before := 0
var _mission_gold := 0
var _mission_fame := 0
var _fought := false ## The battle scene has opened.
var _unfinished := false ## Back in town without clearing the mission.
var _read := false
var _target: Control
var _pressed := false
var _lost := 0.0
var _gold_before := 0
var _dim: ColorRect
var _shades: Array[Control] = [] ## Unseen. They take the pointer around the lit control.
var _cover: Control
var _frame: Panel
var _flash: ColorRect
var _blink := 0.0 ## Seconds since the control of this step was first lit.
var _bubble: PanelContainer
var _count: Label
var _text: Label
var _next: Button
var _fight: Button
var _skip_fight: Button


static func is_enabled() -> bool:
	var cfg := ConfigFile.new()
	return cfg.load(CONFIG) == OK and bool(cfg.get_value("tutorial", "enabled", false))


static func set_enabled(on: bool) -> void:
	var cfg := ConfigFile.new()
	cfg.load(CONFIG)
	cfg.set_value("tutorial", "enabled", on)
	cfg.set_value("tutorial", "chapter", 0)
	cfg.save(CONFIG)


## A new game starts with the first chapter.
static func restart() -> void:
	if is_enabled():
		set_enabled(true)


static func _saved_chapter() -> int:
	var cfg := ConfigFile.new()
	cfg.load(CONFIG)
	return clampi(int(cfg.get_value("tutorial", "chapter", 0)), 0, CHAPTERS.size() - 1)


static func _save_chapter(chapter: int) -> void:
	if chapter == _saved_chapter():
		return
	var cfg := ConfigFile.new()
	cfg.load(CONFIG)
	cfg.set_value("tutorial", "chapter", chapter)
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
	_go(_chapter_start(_saved_chapter()))


func _exit_tree() -> void:
	GameState.set_tutorial_fame(0)


func _chapter_start(chapter: int) -> int:
	for i in STEPS.size():
		if int(STEPS[i]["chapter"]) == chapter:
			return i
	return 0


func _step_index(id: String) -> int:
	for i in STEPS.size():
		if str(STEPS[i]["id"]) == id:
			return i
	return 0


func _build() -> void:
	_dim = ColorRect.new()
	_dim.color = DIM
	_dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var sheet := ShaderMaterial.new()
	sheet.shader = DimShader
	_dim.material = sheet
	add_child(_dim)
	for i in 4:
		var shade := Control.new()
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
	row.add_theme_constant_override("separation", 12)
	_skip_fight = _button(tr("TUTORIAL_SKIP_FIGHT"), "TutorialSkipFight", big)
	_skip_fight.pressed.connect(_on_skip_fight)
	row.add_child(_skip_fight)
	_fight = _button(tr("TUTORIAL_FIGHT"), "TutorialFight", big)
	_fight.pressed.connect(_on_fight)
	row.add_child(_fight)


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
	while index < STEPS.size() and _not_needed(STEPS[index]):
		index += 1
	_index = index
	_target = null
	_pressed = false
	_lost = 0.0
	_blink = 0.0
	var step: Dictionary = STEPS[index]
	var id := str(step["id"])
	_save_chapter(int(step["chapter"]))
	_read = bool(step.get("read", false))
	visible = id != "battle" ## The player fights alone; nothing is lit or blocked.
	var text := tr(str(step["text"]))
	match id:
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
		"quest":
			if _unfinished:
				text = tr("TUTORIAL_MISSION_UNFINISHED")
		"accept":
			text = text % I18n.a(_quest_name())
		"choice":
			_remember_mission()
			text = text % GameState.mission_tile_count()
		"reward":
			text = text % [_with_commas(_mission_gold), _mission_fame]
		"fame":
			GameState.set_tutorial_fame(LENT_FAME)
			text = text % LENT_FAME
		"tank", "dps", "healer", "mage":
			GameState.set_tutorial_fame(LENT_FAME)
			var adv: Dictionary = GameState.get_adventurer_by_id(_subject)
			text = text % I18n.a(str(adv.get("name", ""))) + " " \
				+ tr("TUTORIAL_RECRUIT_COST") % _with_commas(int(adv.get("contract", 0)))
		"hired":
			GameState.set_tutorial_fame(0)
			text = text % LENT_FAME
	_count.text = _count_text(step)
	_text.text = _by_sentence(text)
	_next.visible = _read and id != "choice"
	_next.text = tr("TUTORIAL_DONE") if index + 1 == STEPS.size() else tr("TUTORIAL_NEXT")
	_fight.visible = id == "choice"
	_skip_fight.visible = id == "choice"
	_place()


## "Quest  2 / 4": the place inside the chapter. The battle has no bubble, so it is not counted.
func _count_text(step: Dictionary) -> String:
	var steps := STEPS.filter(func(s): return s["chapter"] == step["chapter"] and s["id"] != "battle")
	return "%s · %s  %d / %d" % [tr("TUTORIAL_TITLE"), tr(CHAPTERS[int(step["chapter"])]), steps.find(step) + 1, steps.size()]


## Steps whose result is already there. Also picks the quest or adventurer of the step.
func _not_needed(step: Dictionary) -> bool:
	var id := str(step["id"])
	match id:
		"quest", "accept", "choice", "battle", "reward":
			if _quest == "":
				_quest = _easiest_quest()
			_subject = _quest
			if _quest == "":
				return true ## Every quest of this town is used up.
			return id == "accept" and str(GameState.get_active_quest(_quest).get("status", "")) == "active"
		"leave":
			return get_tree().current_scene != null and get_tree().current_scene.scene_file_path == TOWN
		"tank", "dps", "healer", "mage":
			_subject = _cheapest_adventurer(id)
			return _subject == ""
	return false


func _easiest_quest() -> String:
	var open: Array = GameState.quest_catalog.filter(func(q):
		var mine: Dictionary = GameState.get_active_quest(str(q.get("id", "")))
		return str(mine.get("status", "")) != "completed" or GameState.can_replay_mission(str(q.get("id", ""))))
	open.sort_custom(func(a, b): return int(a.get("difficulty", 1)) < int(b.get("difficulty", 1)))
	return str(open[0].get("id", "")) if not open.is_empty() else ""


func _quest_name() -> String:
	return str(GameState.localize_quest_for_village(GameState.get_quest_def(_quest)).get("name", ""))


## Nobody when the job was already recruited here, or the gold or the guild's room runs out.
func _cheapest_adventurer(job: String) -> String:
	var best := {}
	for adv in GameState.inn_adventurers_for_current_village():
		if str(adv.get("job", "")) != job:
			continue
		if GameState.recruited_ids.has(str(adv.get("id", ""))):
			return ""
		if GameState.adventurer_req_reputation(adv) > GameState.reputation + LENT_FAME or int(adv.get("contract", 0)) > GameState.gold:
			continue
		if best.is_empty() or int(adv.get("contract", 0)) < int(best.get("contract", 0)):
			best = adv
	if GameState.members.size() >= int(GameState.balance.get("max_members", 50)):
		return ""
	return str(best.get("id", ""))


func _remember_mission() -> void:
	var run: Dictionary = GameState.ensure_mission_run(_quest, GameState.current_village_town_id())
	var mult := float(run.get("reward_mult", 1.0))
	_mission_gold = int(round(float(run.get("base_gold", 0)) * mult))
	_mission_fame = int(round(float(run.get("base_reputation", 0)) * mult))
	_clears_before = GameState.mission_clear_count(_quest)
	_fought = false


## The bubble stays when the mission cannot be entered, so the player can still skip the battle.
func _on_fight() -> void:
	var gate: Dictionary = SceneRouter.go_mission(_quest)
	if bool(gate.get("ok", false)):
		_go(_step_index("battle"))
	else:
		GameState.emit_message(str(gate.get("reason", "")), true)


func _on_skip_fight() -> void:
	GameState.skip_mission_battles(_quest)
	_go(_step_index("reward"))


func _after_battle() -> void:
	_unfinished = GameState.mission_clear_count(_quest) <= _clears_before
	_go(_step_index("quest" if _unfinished else "reward"))


func _with_commas(n: int) -> String:
	var s := str(n)
	for i in range(s.length() - 3, 0, -3):
		s = s.insert(i, ",")
	return s


## One sentence to a line, so a long text does not break inside a Korean word.
func _by_sentence(text: String) -> String:
	return text.replace(". ", ".\n").replace("? ", "?\n").replace("。", "。\n").replace("？", "？\n").strip_edges()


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
	if str(STEPS[_index]["id"]) == "battle":
		var scene := get_tree().current_scene
		if scene != null and scene.scene_file_path == COMBAT:
			_fought = true
		elif scene != null and _fought:
			_after_battle()
		return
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
		"quest", "inn":
			return scene.scene_file_path == FACILITY
		"accept":
			return str(GameState.get_active_quest(_quest).get("status", "")) == "active"
		"leave":
			return scene.scene_file_path == TOWN
		"tank", "dps", "healer", "mage":
			return GameState.recruited_ids.has(_subject)
	return _pressed


func _is_open(scene: Node, page: String) -> bool:
	var node := scene.find_child(page, true, false) as Control
	return node != null and node.is_visible_in_tree()


func _find_target() -> Control:
	var scene := get_tree().current_scene
	var where := str(STEPS[_index]["scene"])
	if scene == null or (where != "" and scene.scene_file_path != where):
		return null
	for path: String in STEPS[_index]["find"]:
		var node: Node = scene
		for part in path.replace("%s", _subject).split("/"):
			node = node.find_child(part, true, false) if node != null else null
		var control := node as Control
		if control != null and control.is_visible_in_tree() and control.size.x > 1.0:
			return control
	return null


## The inn's list is longer than the screen.
func _scroll_to(node: Control) -> void:
	var parent := node.get_parent()
	while parent != null and not parent is ScrollContainer:
		parent = parent.get_parent()
	if parent != null and _index >= _step_index("tank") and node is BaseButton:
		(parent as ScrollContainer).ensure_control_visible(_card_of(node))


## The adventurer's card around a recruit button, otherwise the control itself.
func _card_of(node: Control) -> Control:
	var parent := node.get_parent()
	while parent is Control:
		if String(parent.name).begins_with("InnCard_"):
			return parent
		parent = parent.get_parent()
	return node


## What the frame marks.
func _mark() -> Rect2:
	var rect := _target.get_global_rect()
	if CROP.has(String(_target.name)):
		var crop: Array = CROP[String(_target.name)]
		var side: Side = crop[0]
		rect = rect.grow_side(side, -float(crop[1]) * (rect.size.x if side == SIDE_LEFT else rect.size.y))
	elif _target.name == "TownFame":
		rect = rect.merge((_target.get_node("../TownGold") as Control).get_global_rect())
	return rect.grow(4.0).intersection(get_viewport().get_visible_rect())


## What stays undimmed: the mark, and the whole card of an adventurer.
func _hole() -> Rect2:
	var card := _card_of(_target)
	return _mark() if card == _target else _mark().merge(card.get_global_rect())


func _place() -> void:
	var found := _find_target()
	if found != _target:
		_target = found
		if found is BaseButton:
			found.pressed.connect(func(): _pressed = true, CONNECT_ONE_SHOT)
	if _target != null:
		_scroll_to(_target)
	var shown := _target != null
	for node: Control in _shades + [_dim, _cover, _flash, _frame, _bubble]:
		node.visible = shown
	if not shown:
		return
	## The recruit question opens over the bubble, which has already said what to press.
	var asked := get_tree().root.get_embedded_subwindows().any(func(w): return w.visible)
	_bubble.visible = not asked
	if asked:
		_blink = BLINK_COUNT * BLINK_SEC
	var view := get_viewport().get_visible_rect().size
	var hole := _hole()
	_put(_dim, Rect2(Vector2.ZERO, view).grow(DIM_EDGE))
	(_dim.material as ShaderMaterial).set_shader_parameter("hole",
		Vector4(hole.position.x, hole.position.y, hole.end.x, hole.end.y) + Vector4.ONE * DIM_EDGE)
	_put(_shades[0], Rect2(0, 0, view.x, hole.position.y))
	_put(_shades[1], Rect2(0, hole.end.y, view.x, view.y - hole.end.y))
	_put(_shades[2], Rect2(0, hole.position.y, hole.position.x, hole.size.y))
	_put(_shades[3], Rect2(hole.end.x, hole.position.y, view.x - hole.end.x, hole.size.y))
	_put(_cover, hole)
	_cover.visible = _read
	var wave := _blink_wave()
	var mark := _mark()
	_put(_flash, mark)
	## A lit area as large as a page would flash the whole screen, so only its frame blinks.
	_flash.modulate.a = 0.5 * wave if mark.get_area() < view.x * view.y * 0.25 else 0.0
	_put(_frame, mark.grow(BLINK_GROW * wave).intersection(Rect2(Vector2.ZERO, view)))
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
	if not visible:
		return
	if event is InputEventMouseButton or event is InputEventScreenTouch:
		if event.pressed and not _may_press(event.position):
			get_viewport().set_input_as_handled()
	elif event is InputEventKey or event is InputEventJoypadButton:
		get_viewport().set_input_as_handled()
		if event.is_action_pressed("ui_accept") and _target != null:
			if _read:
				if _next.visible: ## Fight or skip is for the player to press.
					_advance()
			elif _target is BaseButton:
				_target.pressed.emit()
			else:
				get_tree().current_scene._enter_facility(str(_target.name).trim_prefix("Hotspot_"))


func _may_press(at: Vector2) -> bool:
	if _target == null:
		return false
	return _bubble.get_global_rect().has_point(at) or (not _read and _hole().has_point(at))
