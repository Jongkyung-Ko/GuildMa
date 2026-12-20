extends Control

## Town hub: premium environment art + facility hotspots.
## Building sprites are used as hover markers; the painted town_bg carries the world detail.

const BUILDINGS := [
	{"id": "blacksmith", "tex": "res://assets/sprites/buildings/blacksmith.png", "pos": Vector2(150, 210), "hit": Vector2(120, 130)},
	{"id": "shop", "tex": "res://assets/sprites/buildings/shop.png", "pos": Vector2(110, 400), "hit": Vector2(120, 120)},
	{"id": "inn", "tex": "res://assets/sprites/buildings/inn.png", "pos": Vector2(200, 520), "hit": Vector2(120, 120)},
	{"id": "guild", "tex": "res://assets/sprites/buildings/guild_hq.png", "pos": Vector2(520, 150), "hit": Vector2(170, 170)},
	{"id": "training", "tex": "res://assets/sprites/buildings/training.png", "pos": Vector2(900, 170), "hit": Vector2(140, 130)},
	{"id": "warehouse", "tex": "res://assets/sprites/buildings/warehouse.png", "pos": Vector2(980, 380), "hit": Vector2(130, 130)},
	{"id": "quest", "tex": "res://assets/sprites/buildings/quest_board.png", "pos": Vector2(700, 430), "hit": Vector2(110, 110)},
	{"id": "infirmary", "tex": "res://assets/sprites/buildings/infirmary.png", "pos": Vector2(740, 280), "hit": Vector2(120, 120)},
	{"id": "gate", "tex": "res://assets/sprites/buildings/gate.png", "pos": Vector2(1020, 520), "hit": Vector2(150, 140)},
]

const PartyDutyResultPanelScript = preload("res://scripts/ui/party_duty_result_panel.gd")

var _toast: Label
var _party_status: Label
var _party_status_panel: PanelContainer
var _party_result_btn: Button
var _duty_result: ColorRect
var _hud_gold: Label
var _hud_rep: Label
var _hud_time: Label
var _hud_members: Label
var _hud_guild: Label


func _ready() -> void:
	_build_world()
	_build_hud()
	resized.connect(_layout_party_status)
	GameState.state_changed.connect(_refresh_hud)
	GameState.message_emitted.connect(_on_message)
	_refresh_hud()
	call_deferred("_open_unread_duty_result")


func _build_world() -> void:
	# EXPAND portrait viewports grow taller than 720; do not stretch the 1280×720
	# town plate to full rect (that vertically squash/elongates isometric art and
	# desyncs absolute facility hotspots). Keep the world in a design-sized box.
	var under := ColorRect.new()
	under.color = Color(0.05, 0.06, 0.1)
	under.set_anchors_preset(PRESET_FULL_RECT)
	under.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(under)

	var world := Control.new()
	world.name = "TownWorld"
	world.mouse_filter = Control.MOUSE_FILTER_IGNORE
	world.position = Vector2.ZERO
	world.size = Vector2(1280, 720)
	world.custom_minimum_size = Vector2(1280, 720)
	add_child(world)

	var bg := TextureRect.new()
	bg.position = Vector2.ZERO
	bg.size = Vector2(1280, 720)
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	# Design plate is already 1280×720 — cover keeps aspect if source differs.
	var plate := _current_village_plate()
	UIStyle.apply_cover_texture(bg, load(str(plate.get("town_bg"))) as Texture2D)
	world.add_child(bg)
	world.set_meta("village_name_ko", str(plate.get("name_ko", "엘더우드")))

	for b in BUILDINGS:
		_add_building(world, b)

	# Wider EXPAND viewports (landscape phones): center the design plate horizontally.
	resized.connect(_center_town_world)
	call_deferred("_center_town_world")


func _center_town_world() -> void:
	var world := get_node_or_null("TownWorld") as Control
	if world == null:
		return
	var extra_x: float = maxf(0.0, size.x - 1280.0)
	var extra_y: float = maxf(0.0, size.y - 720.0)
	# Prefer top alignment on tall portrait so HUD stays over the art; center on wide.
	if size.y > size.x:
		world.position = Vector2(extra_x * 0.5, 0.0)
	else:
		world.position = Vector2(extra_x * 0.5, extra_y * 0.5)


func _add_building(host: Node, b: Dictionary) -> void:
	var hit: Vector2 = b.get("hit", Vector2(120, 120))
	var root := Control.new()
	root.name = "Hotspot_%s" % str(b["id"])
	root.position = b["pos"]
	root.custom_minimum_size = hit
	root.size = hit
	root.mouse_filter = Control.MOUSE_FILTER_STOP
	host.add_child(root)

	# Soft ground plate so clickable facilities remain readable on busy art.
	var plate := ColorRect.new()
	plate.color = Color(0.05, 0.07, 0.12, 0.0)
	plate.size = hit
	plate.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(plate)

	var tex: Texture2D = load(b["tex"])
	var sprite := TextureRect.new()
	sprite.texture = tex
	sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	sprite.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	sprite.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	sprite.size = hit
	# Start mostly transparent — town_bg already paints architecture; sprite appears on hover.
	sprite.modulate = Color(1, 1, 1, 0.15)
	sprite.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(sprite)

	var label := UIStyle.label(UIStyle.facility_name(b["id"]), 14, UIStyle.GOLD_BRIGHT)
	label.position = Vector2(8, -22)
	label.visible = false
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(label)

	var btn := Button.new()
	btn.flat = true
	btn.size = hit
	btn.modulate = Color(1, 1, 1, 0)
	btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	btn.tooltip_text = UIStyle.facility_name(b["id"])
	root.add_child(btn)

	btn.mouse_entered.connect(func():
		label.visible = true
		plate.color = Color(0.95, 0.82, 0.35, 0.18)
		sprite.modulate = Color(1.1, 1.05, 0.95, 0.92)
	)
	btn.mouse_exited.connect(func():
		label.visible = false
		plate.color = Color(0.05, 0.07, 0.12, 0.0)
		sprite.modulate = Color(1, 1, 1, 0.15)
	)
	btn.pressed.connect(func():
		if AudioManager:
			AudioManager.play_ui_click()
		SceneRouter.go_facility(b["id"])
	)


func _build_hud() -> void:
	var top := UIStyle.make_panel()
	top.set_anchors_preset(PRESET_TOP_WIDE)
	top.offset_left = 12
	top.offset_right = -12
	top.offset_top = 8
	top.offset_bottom = 70
	add_child(top)

	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 18)
	top.add_child(row)

	_hud_guild = UIStyle.label("", 18, UIStyle.GOLD_BRIGHT)
	row.add_child(_hud_guild)
	_hud_rep = UIStyle.label("", 16, UIStyle.TEXT)
	row.add_child(_hud_rep)
	_hud_gold = UIStyle.label("", 16, UIStyle.GOLD_BRIGHT)
	row.add_child(_hud_gold)
	_hud_members = UIStyle.label("", 16, UIStyle.TEXT)
	row.add_child(_hud_members)
	_hud_time = UIStyle.label("", 16, UIStyle.TEXT)
	row.add_child(_hud_time)

	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(spacer)

	var map_btn := Button.new()
	map_btn.text = "세계 지도"
	UIStyle.apply_button(map_btn)
	map_btn.pressed.connect(func(): SceneRouter.go_world_map())
	row.add_child(map_btn)

	var save_btn := Button.new()
	save_btn.text = "저장"
	UIStyle.apply_button(save_btn)
	save_btn.pressed.connect(func():
		GameState.save_game()
		GameState.emit_message("게임을 저장했습니다.")
	)
	row.add_child(save_btn)

	var settings_btn := Button.new()
	settings_btn.text = "설정"
	UIStyle.apply_button(settings_btn)
	settings_btn.pressed.connect(func(): SceneRouter.go_settings(false))
	row.add_child(settings_btn)

	var title_btn := Button.new()
	title_btn.text = "타이틀"
	UIStyle.apply_button(title_btn)
	title_btn.pressed.connect(func():
		GameState.save_game()
		GameState.is_playing = false
		SceneRouter.go_title()
	)
	row.add_child(title_btn)

	_build_party_status()
	_toast = UIStyle.label("건물을 클릭해 시설로 이동하세요.", 15, UIStyle.TEXT)
	_toast.set_anchors_preset(PRESET_BOTTOM_WIDE)
	_toast.offset_left = 20
	_toast.offset_right = -20
	_toast.offset_top = -36
	_toast.offset_bottom = -8
	add_child(_toast)


func _current_village_plate() -> Dictionary:
	var vid := str(get_tree().root.get_meta("village_town_id", "elderwood"))
	var fallback := "res://assets/backgrounds/town_bg.png"
	var bg := "res://assets/backgrounds/villages/%s.png" % vid
	if not ResourceLoader.exists(bg):
		bg = fallback
	var name_ko := "엘더우드"
	var region := ""
	var path := "res://data/world/world_map_markers.json"
	if FileAccess.file_exists(path):
		var f := FileAccess.open(path, FileAccess.READ)
		if f != null:
			var data = JSON.parse_string(f.get_as_text())
			if typeof(data) == TYPE_DICTIONARY:
				for m in data.get("markers", []):
					if typeof(m) != TYPE_DICTIONARY or str(m.get("id", "")) != vid:
						continue
					name_ko = str(m.get("name_ko", name_ko))
					region = str(m.get("region_name_ko", ""))
					var listed := str(m.get("town_bg", ""))
					if listed != "" and ResourceLoader.exists(listed):
						bg = listed
					break
	return {"id": vid, "name_ko": name_ko, "region": region, "town_bg": bg}


func _refresh_hud() -> void:
	var world := get_node_or_null("TownWorld")
	var vname := "엘더우드"
	if world != null:
		vname = str(world.get_meta("village_name_ko", vname))
	_hud_guild.text = "%s · 길드: %s  Lv.%d" % [vname, GameState.guild_name, GameState.guild_level]
	_hud_rep.text = "명성 %d" % GameState.reputation
	_hud_gold.text = "골드 %s G" % _format_num(GameState.gold)
	_hud_members.text = "길드원 %s" % GameState.member_count_text()
	_hud_time.text = GameState.time_text()
	_refresh_party_status()
	_open_unread_duty_result()


func _build_party_status() -> void:
	var panel := UIStyle.make_panel()
	panel.name = "PartyStatusPanel"
	_party_status_panel = panel
	_layout_party_status()
	panel.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(panel)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 4)
	panel.add_child(box)
	_party_status = UIStyle.label("", 13, UIStyle.TEXT)
	_layout_party_status()
	_party_status.name = "PartyStatusText"
	_party_status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_party_status.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_child(_party_status)
	_party_result_btn = Button.new()
	_party_result_btn.name = "DutyResultButton"
	_party_result_btn.text = "결과 보기"
	_party_result_btn.visible = false
	UIStyle.apply_button(_party_result_btn)
	_party_result_btn.pressed.connect(_open_latest_duty_result)
	box.add_child(_party_result_btn)
	_duty_result = PartyDutyResultPanelScript.new()
	_duty_result.name = "DutyResultOverlay"
	add_child(_duty_result)
	_duty_result.closed.connect(_open_unread_duty_result)


func _layout_party_status() -> void:
	var panel := _party_status_panel
	if panel == null:
		return
	var win := get_window()
	var short := (win != null and win.size.y <= 420) or (size.y > 0.0 and size.y <= 420.0)
	if short:
		panel.set_anchors_preset(PRESET_BOTTOM_WIDE)
		panel.offset_left = 12
		panel.offset_right = -12
		panel.offset_top = -168
		panel.offset_bottom = -48
	else:
		panel.set_anchors_preset(PRESET_TOP_RIGHT)
		panel.offset_left = -380
		panel.offset_right = -12
		panel.offset_top = 78
		panel.offset_bottom = 286
	if _party_status:
		_party_status.add_theme_font_size_override("font_size", 11 if short else 13)


func _refresh_party_status() -> void:
	if _party_status == null:
		return
	var lines: PackedStringArray = ["파티 현황"]
	for row in GameState.party_status_rows():
		if typeof(row) != TYPE_DICTIONARY:
			continue
		var line := "%s  %s  %s" % [str(row.get("label", "")), str(row.get("target", "")), str(row.get("progress", ""))]
		var remain := str(row.get("remaining", ""))
		if remain != "":
			line += "  " + remain
		lines.append(line)
	_party_status.text = "\n".join(lines)
	if _party_result_btn:
		_party_result_btn.visible = not GameState.latest_duty_report().is_empty()


func _open_latest_duty_result() -> void:
	var report: Dictionary = GameState.latest_duty_report()
	if report.is_empty() or _duty_result == null:
		return
	_duty_result.call("show_report", report)


func _open_unread_duty_result() -> void:
	if _duty_result == null or _duty_result.visible:
		return
	var unread: Array = GameState.unread_duty_reports()
	if unread.is_empty():
		return
	var report = unread[0]
	if typeof(report) != TYPE_DICTIONARY:
		return
	_duty_result.call("show_report", report)


func _on_message(text: String, is_error: bool) -> void:
	_toast.text = text
	_toast.add_theme_color_override("font_color", UIStyle.DANGER if is_error else UIStyle.OK)


func _format_num(n: int) -> String:
	var s := str(n)
	var out := ""
	var c := 0
	for i in range(s.length() - 1, -1, -1):
		out = s[i] + out
		c += 1
		if c == 3 and i != 0:
			out = "," + out
			c = 0
	return out
