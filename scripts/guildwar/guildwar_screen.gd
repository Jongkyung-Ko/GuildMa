extends Control

## Guild war screen: pick 1-3 formed parties, command the fight, show the result.

const I18n = preload("res://scripts/core/i18n.gd")
const FieldScript := preload("res://scripts/guildwar/guildwar_field.gd")
const SpeechScript := preload("res://scripts/guildwar/guildwar_speech.gd")
const HudLayerScript := preload("res://scripts/guildwar/guildwar_hud_layer.gd")
const WarmupScript := preload("res://scripts/guildwar/guildwar_warmup.gd")
const MEADOW := preload("res://assets/backgrounds/guildwar/meadow.jpg")
const LordBarScript := preload("res://scripts/combat/lord_skill_bar.gd")
const HudScript := preload("res://scripts/guildwar/guildwar_hud.gd")

## The field ends above the lord skill bar.
const LORD_BAR_ROOM := 64.0

var village_id := ""
var level := 0
var field = null
var speech = null
var hud = null
var warmup = null
var lord_bar: Control = null
var ground: TextureRect = null
var picked: Array = []

var _rows: Array = []
var _enemy_name := ""
var _village_name := ""
var _setup_layer: Control = null
var _pick_buttons: Dictionary = {}
var _start_btn: Button = null
var _hint: Label = null
var _dialog: Control = null
var _starting := false


func _ready() -> void:
	village_id = str(get_tree().root.get_meta("guildwar_village_id", "moonshadow"))
	level = GuildwarSetup.opponent_level(GameState, village_id)
	_enemy_name = GameState.get_occupying_guild_name(GuildwarSetup.castle_of(GameState, village_id))
	_village_name = str(GameState.village_content_summary(village_id).get("village_name_ko", village_id))
	_rows = GuildwarSetup.player_party_rows(GameState)
	for row in _rows:
		if bool(row.has_lord) and str(row.reason) == "":
			picked = [row.id]
	_build_setup()
	_begin_warmup()


func _place(node: Control, left: float, top: float, right: float, bottom: float, anchors := [0.0, 0.0, 1.0, 1.0]) -> void:
	node.anchor_left = anchors[0]
	node.anchor_top = anchors[1]
	node.anchor_right = anchors[2]
	node.anchor_bottom = anchors[3]
	node.offset_left = left
	node.offset_top = top
	node.offset_right = right
	node.offset_bottom = bottom


func _button(text: String, cb: Callable, font_size: int = 19) -> Button:
	var b := Button.new()
	b.text = text
	b.focus_mode = Control.FOCUS_NONE
	UIStyle.apply_button(b)
	b.add_theme_font_size_override("font_size", font_size)
	b.pressed.connect(cb)
	return b


# --- Party selection ---

func _build_setup() -> void:
	_setup_layer = Control.new()
	_setup_layer.set_anchors_preset(PRESET_FULL_RECT)
	add_child(_setup_layer)
	var back := ColorRect.new()
	back.color = Color(0.08, 0.11, 0.09)
	back.set_anchors_preset(PRESET_FULL_RECT)
	_setup_layer.add_child(back)
	var panel := UIStyle.make_panel(true)
	_place(panel, 40, 24, -40, -24)
	_setup_layer.add_child(panel)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 10)
	panel.add_child(box)
	box.add_child(UIStyle.label(tr("GUILDWAR_GUILD_WAR") % I18n.a(_village_name), 30, UIStyle.GOLD_BRIGHT))
	box.add_child(UIStyle.label(tr("GUILDWAR_ENEMY_GUILD_LV_3_PARTIES_OF") % I18n.a([_enemy_name, level]), 21))
	box.add_child(UIStyle.label(tr("GUILDWAR_PICK_1_TO_3_PARTIES_TO"), 19, UIStyle.TEXT_DIM))
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	box.add_child(scroll)
	var list := VBoxContainer.new()
	list.size_flags_horizontal = SIZE_EXPAND_FILL
	list.add_theme_constant_override("separation", 8)
	scroll.add_child(list)
	for row in _rows:
		var names: PackedStringArray = []
		for m in row.members:
			names.append("%s %s Lv.%d" % I18n.a([UIStyle.job_name(str(m.get("job", ""))), str(m.get("name", "")), int(m.get("level", 1))]))
		var text := "%s   %s" % I18n.a([row.label, ", ".join(names)])
		if int(row.injured) > 0:
			text += tr("GUILDWAR_INJURED_LEFT_OUT") % row.injured
		if str(row.reason) != "":
			text += "   — %s" % I18n.a(row.reason)
		var b := _button(text, _toggle_party.bind(row.id), 18)
		b.toggle_mode = true
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		b.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		b.custom_minimum_size.y = 66
		b.disabled = str(row.reason) != ""
		_pick_buttons[row.id] = b
		list.add_child(b)
	_hint = UIStyle.label("", 19, UIStyle.DANGER)
	box.add_child(_hint)
	var foot := HBoxContainer.new()
	foot.add_theme_constant_override("separation", 14)
	box.add_child(foot)
	var leave := _button(tr("GUILDWAR_GO_BACK"), _leave, 21)
	leave.custom_minimum_size = Vector2(180, 58)
	foot.add_child(leave)
	_start_btn = _button(tr("COMMON_START_BATTLE"), start_battle, 22)
	_start_btn.size_flags_horizontal = SIZE_EXPAND_FILL
	_start_btn.custom_minimum_size.y = 58
	foot.add_child(_start_btn)
	_refresh_setup()


## Start loading while the player is still choosing: opponents first, then every party that can come.
func _begin_warmup() -> void:
	warmup = WarmupScript.new()
	add_child(warmup)
	for party in GuildwarSetup.opponent_parties(GameState, village_id):
		for m in party.members:
			warmup.add_member(m)
	for row in _rows:
		if str(row.reason) == "":
			for m in row.members:
				warmup.add_member(m)
				warmup.add_face(m)


func _toggle_party(pid: String) -> void:
	if picked.has(pid):
		picked.erase(pid)
	else:
		picked.append(pid)
	_refresh_setup()


func _refresh_setup() -> void:
	for pid in _pick_buttons:
		var b: Button = _pick_buttons[pid]
		b.set_pressed_no_signal(picked.has(pid))
		b.add_theme_stylebox_override("normal", UIStyle.panel_style(picked.has(pid)))
		b.add_theme_stylebox_override("pressed", UIStyle.panel_style(true))
	var why := GuildwarSetup.start_block_reason(_rows, picked) if level > 0 else tr("GUILDWAR_THIS_TOWN_HAS_NO_GUILD_WAR")
	_hint.text = why
	_start_btn.disabled = why != ""
	_start_btn.text = tr("GUILDWAR_START_BATTLE_PARTIES") % picked.size()


func start_battle() -> void:
	if field != null or _start_btn == null or GuildwarSetup.start_block_reason(_rows, picked) != "" or level <= 0:
		return
	var parties: Array = []
	for row in _rows: ## Rows keep the lord's party first.
		if picked.has(row.id):
			parties.append({"members": row.members, "label": row.label})
	_starting = true
	_start_btn.disabled = true
	for pid in _pick_buttons:
		_pick_buttons[pid].disabled = true
	GameState.grant_starter_basic_potions(3) ## Same starter potions as the siege tray.
	warmup.add_hud()
	## Prepare behind the party screen, one small piece per frame.
	while not warmup.is_done():
		_start_btn.text = tr("GUILDWAR_PREPARING") % int(warmup.progress() * 70.0)
		await get_tree().process_frame
	field = FieldScript.new()
	field.castle_id = GuildwarSetup.castle_of(GameState, village_id)
	field.visible = false
	add_child(field)
	var steps: Array = field.setup_steps(parties, GuildwarSetup.opponent_parties(GameState, village_id), _field_rect())
	for i in range(steps.size()):
		steps[i].call()
		_start_btn.text = tr("GUILDWAR_PREPARING") % int(70.0 + 30.0 * (i + 1) / steps.size())
		await get_tree().process_frame
	ground = TextureRect.new()
	ground.texture = MEADOW
	ground.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	ground.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	ground.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(ground)
	_fit_ground()
	move_child(ground, 0)
	speech = SpeechScript.new()
	add_child(speech)
	speech.setup(field)
	speech.left_edge = HudScript.left_width(get_viewport_rect().size) + 8.0
	hud = HudScript.new()
	add_child(HudLayerScript.new(hud))
	hud.setup(field, GameState.guild_name, "%s Lv.%d" % I18n.a([_enemy_name, level]), tr("GUILDWAR_GUILD_WAR_2") % I18n.a(_village_name), FieldScript.PARTY_COLORS)
	_setup_layer.queue_free()
	_setup_layer = null
	field.visible = true
	hud.order_pressed.connect(_on_order)
	hud.policy_pressed.connect(func(policy): field.set_lord_policy("atk", policy))
	hud.all_front_pressed.connect(func(): field.order_all_front("atk"))
	hud.retreat_pressed.connect(_ask_retreat)
	hud.speed_pressed.connect(_cycle_speed)
	hud.item_used.connect(_on_item)
	field.finished.connect(_on_finished)
	AudioManager.on_enter_siege()
	field.begin()
	if field.lord_commands.has("atk"):
		lord_bar = LordBarScript.new()
		lord_bar.setup(field.lord_commands.atk, _aim_point, func(text): hud.notice(text))
		lord_bar.z_index = 160 ## Above speech bubbles (150), below the dialogs (200).
		add_child(lord_bar)
		_place_lord_bar()


func _aim_point():
	var at: Vector2 = field.get_local_mouse_position()
	return at if field.rect.grow(60.0).has_point(at) else null


func _place_lord_bar() -> void:
	if lord_bar != null:
		var view := get_viewport_rect().size
		lord_bar.position = Vector2(view.x - LordBarScript.bar_size().x - 16.0, view.y - HudScript.BOTTOM_H - LordBarScript.SLOT.y - 9.0)


# --- Commands ---

func _on_order(party: int, order: String) -> void:
	if field.give_order("atk", party, order) == "retreat":
		_ask_retreat()


func _ask_retreat() -> void:
	if field.outcome != "" or _dialog != null:
		return
	field.fighting = false
	_dialog = _popup(tr("GUILDWAR_RETREAT"), tr("GUILDWAR_THE_GUILD_WAR_ENDS_ONCE_EVERY"), [
		[tr("COMMON_RETREAT_2"), func(): _close_dialog(); field.fighting = true; field.rout("atk")],
		[tr("GUILDWAR_KEEP_FIGHTING"), func(): _close_dialog(); field.fighting = true],
	])


func _on_item(item_id: String, target) -> void:
	var result: Dictionary = field.use_item(item_id, target)
	hud.notice(str(result.get("message", result.get("reason", ""))))


func _cycle_speed() -> void:
	field.speed = 2.0 if field.speed < 1.5 else 1.0


func _field_rect() -> Rect2:
	var view := get_viewport_rect().size
	var left: float = HudScript.left_width(view)
	return Rect2(left + 34, HudScript.TOP_H + 100, view.x - left - 68, view.y - HudScript.TOP_H - HudScript.BOTTOM_H - 124 - LORD_BAR_ROOM)


## Fill the view from the left edge, where the side panel hides the empty part of the picture.
func _fit_ground() -> void:
	var view := get_viewport_rect().size
	var art := MEADOW.get_size()
	var k := maxf(view.x / art.x, view.y / art.y)
	ground.position = Vector2.ZERO
	ground.size = art * k


## Before the battle the party screen is built again with the same picks. In battle the HUD repaints.
func _retranslate() -> void:
	if hud != null:
		hud.refresh()
		return
	if _setup_layer == null or _starting:
		return
	_setup_layer.free()
	_pick_buttons.clear()
	_rows = GuildwarSetup.player_party_rows(GameState)
	_build_setup()
	move_child(_setup_layer, 0)


func _notification(what: int) -> void:
	if what == NOTIFICATION_TRANSLATION_CHANGED and (_setup_layer != null or hud != null):
		_retranslate.call_deferred()
	if what == NOTIFICATION_RESIZED and speech != null:
		_fit_ground()
		_place_lord_bar()
		field.rect = _field_rect()
		speech.left_edge = HudScript.left_width(get_viewport_rect().size) + 8.0


# --- Result ---

func _on_finished(kind: String, reason: String) -> void:
	if kind == "victory":
		GameState.mark_guildwar_won(village_id)
	var hurt: int = GameState.mark_members_injured(field.fallen_ids("atk"), tr("GUILDWAR_GUILD_WAR_3"))
	await get_tree().create_timer(1.6).timeout
	var title: String = {"victory": tr("COMMON_VICTORY"), "defeat": tr("COMMON_DEFEAT"), "retreat": tr("COMMON_RETREAT_2")}[kind]
	var body := reason
	if hurt > 0:
		body += tr("GUILDWAR_KNOCKED_OUT_MEMBERS_NEED_THE_INFIRMARY") % hurt
	var actions: Array = [[tr("GUILDWAR_TO_WORLD_MAP"), _leave]]
	if kind == "victory":
		body += tr("GUILDWAR_YOU_CAN_NOW_ENTER") % I18n.a(_village_name)
		actions.append([tr("COMMON_ENTER_TOWN"), func(): SceneRouter.go_village_town(village_id)])
	_dialog = _popup(title, body, actions)


func _popup(title: String, body: String, actions: Array) -> Control:
	var layer := ColorRect.new()
	layer.color = Color(0, 0, 0, 0.55)
	layer.set_anchors_preset(PRESET_FULL_RECT)
	layer.z_index = 200
	add_child(layer)
	var center := CenterContainer.new()
	center.set_anchors_preset(PRESET_FULL_RECT)
	layer.add_child(center)
	var panel := UIStyle.make_panel(true)
	panel.custom_minimum_size = Vector2(520, 0)
	center.add_child(panel)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 16)
	panel.add_child(box)
	var head := UIStyle.label(title, 32, UIStyle.GOLD_BRIGHT)
	head.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(head)
	var text := UIStyle.label(body, 21)
	text.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	box.add_child(text)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	box.add_child(row)
	for a in actions:
		var b := _button(a[0], a[1], 21)
		b.size_flags_horizontal = SIZE_EXPAND_FILL
		b.custom_minimum_size.y = 60
		row.add_child(b)
	return layer


func _close_dialog() -> void:
	if _dialog != null:
		_dialog.queue_free()
		_dialog = null


func _leave() -> void:
	SceneRouter.go_world_map()
	## Come back to the map with this village selected, also in the elf and orc worlds.
	get_tree().root.set_meta("world_map_view_id", GameState.world_id_for_village(village_id))
	get_tree().root.set_meta("world_map_select_id", village_id)
