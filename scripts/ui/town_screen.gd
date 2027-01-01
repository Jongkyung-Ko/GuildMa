extends Control

## Town hub: premium environment art + facility hotspots.
## The painted town_bg carries every building. Hovering lights up the painted building.
## hit = pointer areas, label = nameplate center, glow = [center, radius], all on the 1280×720 plate.
## tools/town_warehouse paints the warehouse into the plates.
## Facility nameplates stay visible and open the facility. Party duty status sits in a bottom bar.

const I18n = preload("res://scripts/core/i18n.gd")
const BUILDINGS := [
	{"id": "blacksmith", "hit": [Rect2(60, 150, 225, 180)], "label": Vector2(160, 285), "glow": [Vector2(165, 235), Vector2(150, 140)]},
	{"id": "shop", "hit": [Rect2(125, 332, 210, 165)], "label": Vector2(220, 455), "glow": [Vector2(225, 410), Vector2(135, 115)]},
	{"id": "inn", "hit": [Rect2(0, 370, 122, 130), Rect2(0, 500, 268, 138)], "label": Vector2(135, 545), "glow": [Vector2(115, 515), Vector2(165, 135)]},
	{"id": "guild", "hit": [Rect2(440, 75, 250, 60), Rect2(335, 135, 410, 190)], "label": Vector2(578, 270), "glow": [Vector2(545, 190), Vector2(250, 185)]},
	{"id": "warehouse", "hit": [Rect2(268, 228, 92, 104)], "label": Vector2(314, 313), "glow": [Vector2(313, 282), Vector2(90, 85)]},
	{"id": "training", "hit": [Rect2(775, 180, 285, 125)], "label": Vector2(915, 265), "glow": [Vector2(915, 235), Vector2(185, 105)]},
	{"id": "infirmary", "hit": [Rect2(1015, 215, 200, 205)], "label": Vector2(1110, 385), "glow": [Vector2(1125, 320), Vector2(145, 135)]},
	{"id": "quest", "hit": [Rect2(820, 365, 115, 125)], "label": Vector2(878, 480), "glow": [Vector2(877, 428), Vector2(95, 90)]},
	{"id": "gate", "hit": [Rect2(1015, 495, 230, 145)], "label": Vector2(1115, 575), "glow": [Vector2(1115, 560), Vector2(150, 125)]},
]

## These villages paint the town at another height or size. The other plates match Elderwood.
const ART_FIT := {
	"abyssgate": {"scale": Vector2(0.956, 0.951), "offset": Vector2(30, 58)},
	"moonshadow": {"scale": Vector2(0.975, 0.931), "offset": Vector2(9, 75)},
	"stoneguard": {"scale": Vector2(0.838, 0.867), "offset": Vector2(112, 64)},
}

const PartyDutyResultPanelScript = preload("res://scripts/ui/party_duty_result_panel.gd")
const NameplateScript = preload("res://scripts/ui/town_nameplate.gd")
const AmbienceScript = preload("res://scripts/ui/town_ambience.gd")
const PlateShader = preload("res://shaders/town_plate.gdshader")
const GlowShader = preload("res://shaders/town_glow.gdshader")
const PartyInfoPopupScript = preload("res://scripts/ui/party_info_popup.gd")
const SaveSlotPanelScript = preload("res://scripts/ui/save_slot_panel.gd")
const TutorialGuide = preload("res://scripts/ui/tutorial_guide.gd")
## Seven or more parties switch to small cells in two rows. Twelve fit six to a row.
const COMPACT_PARTY_MIN := 7
const COMPACT_COLS := 6
## How long a tapped nameplate stays lit before the facility opens.
const TAP_LIGHT_TIME := 0.1
const RESULT_BLINK_PERIOD := 2.4
const RESULT_BLINK_LOW := Color(0.07, 0.14, 0.13)
const RESULT_BLINK_HIGH := Color(0.12, 0.36, 0.24)
const MARQUEE_SPEED := 30.0
const MARQUEE_HOLD := 1.0

var _toast: Label
var _party_status_panel: PanelContainer
var _party_status_body: HBoxContainer
var _party_expand_btn: Button
var _party_status_sig: String = ""
var _party_status_folded: bool = false
## Small cells by party id: { clip, line, time }. One _process scrolls them all.
var _party_marquees: Dictionary = {}
var _duty_result: ColorRect
var _party_info: PartyInfoPopupScript
## Cells that open the info popup, and backgrounds that blink until the result is read.
var _party_cells: Array[Control] = []
var _cells_rebuilt := false
var _pointed_party := ""
var _unread_styles: Array[StyleBoxFlat] = []
var _hud_gold: Label
var _hud_rep: Label
var _hud_time: Label
var _hud_members: Label
var _hud_guild: Label
var _nameplates: Dictionary = {}
var _entering := false


func _ready() -> void:
	_build_world()
	_build_hud()
	resized.connect(_layout_party_status)
	resized.connect(_layout_toast)
	GameState.state_changed.connect(_refresh_hud)
	GameState.message_emitted.connect(_on_message)
	_refresh_hud()
	TutorialGuide.start_if_enabled(get_tree())


func _notification(what: int) -> void:
	if what == NOTIFICATION_TRANSLATION_CHANGED and _toast != null:
		_retranslate.call_deferred()


## Buttons hold their key and follow by themselves. The rest is written again.
func _retranslate() -> void:
	for facility_id in _nameplates:
		_nameplates[facility_id].text = UIStyle.facility_name(facility_id)
	_toast.visible = false
	_refresh_hud()
	_layout_party_status() ## Also lays out the nameplates and redraws the party cells.
	_layout_nameplates()


func _process(delta: float) -> void:
	if _cells_rebuilt:
		_cells_rebuilt = false ## New cells have no place yet. Keep the popup as it is for this frame.
	else:
		var pointed := _party_under_pointer()
		_party_info.follow(pointed)
		var pid := str(pointed.get_meta("party_id")) if pointed else ""
		if pid != _pointed_party:
			_pointed_party = pid
			_mark_pointed_cell()
	if _party_status_folded:
		return
	for m in _party_marquees.values():
		_step_marquee(m, delta)
	# Follows the clock, so rebuilding a cell never breaks the rhythm.
	var wave := 0.5 - 0.5 * cos(TAU * Time.get_ticks_msec() / 1000.0 / RESULT_BLINK_PERIOD)
	for style in _unread_styles:
		style.bg_color = RESULT_BLINK_LOW.lerp(RESULT_BLINK_HIGH, wave)


## Outlines the cell that the info popup belongs to.
func _mark_pointed_cell() -> void:
	for cell: Control in _party_cells:
		var style: StyleBoxFlat = cell.get_meta("style")
		var on := str(cell.get_meta("party_id")) == _pointed_party
		style.border_color = UIStyle.SLIM_CHOSEN[1] if on else cell.get_meta("border")[0]
		style.set_border_width_all(1 if on else cell.get_meta("border")[1])


## Party cell, when the pointer rests on it. Read from the pointer each
## frame, because the cells are rebuilt every game minute.
func _party_under_pointer() -> Control:
	if _party_status_folded or _duty_result.visible:
		return null
	if has_node("SaveSlotPanel"):
		return null ## The save window lies on top.
	var pointer := get_global_mouse_position()
	for cell: Control in _party_cells:
		if cell.get_global_rect().has_point(pointer):
			return cell
	return null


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
	var plate := _current_village_plate()
	# Elf and orc villages reuse these paintings under other ids, so the art itself decides.
	var art := str(plate.get("town_bg")).get_file().get_basename()
	_apply_plate(bg, load(str(plate.get("town_bg"))) as Texture2D)
	bg.material = _living_material(PlateShader, art)
	world.add_child(bg)
	world.set_meta("village_name_ko", str(plate.get("name_ko", "엘더우드")))

	# All lights sit right on the plate, below every building and nameplate.
	var fit: Dictionary = ART_FIT.get(art, {"scale": Vector2.ONE, "offset": Vector2.ZERO})
	for b in BUILDINGS:
		_add_glow(world, b, bg.texture, fit, art)
	_warm_glow_shader(world.get_node("Glow_guild"))
	var ambience := AmbienceScript.new()
	ambience.name = "Ambience"
	ambience.setup(art, fit)
	world.add_child(ambience)
	for b in BUILDINGS:
		_add_building(world, b, fit)
	# Nameplates come last, so a neighbour's building never takes their pointer.
	for b in BUILDINGS:
		_add_nameplate(world, b, fit)

	# Wider EXPAND viewports (landscape phones): center the design plate horizontally.
	resized.connect(_center_town_world)
	call_deferred("_center_town_world")
	call_deferred("_layout_nameplates")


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
	_layout_nameplates()


func _dense() -> bool:
	var win := get_window()
	if win != null and win.size.y > 0 and win.size.y <= 420:
		return true
	if UIStyle != null and UIStyle.has_method("is_mobile_like") and UIStyle.is_mobile_like():
		return true
	return false


## The plates are 2560×1440 illustrations, so they are scaled smoothly instead of by nearest pixel.
func _apply_plate(rect: TextureRect, plate: Texture2D) -> void:
	UIStyle.apply_cover_texture(rect, plate)
	rect.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS


func _living_material(shader: Shader, art: String) -> ShaderMaterial:
	var mat := ShaderMaterial.new()
	mat.shader = shader
	mat.set_shader_parameter("life", load("res://assets/effects/town/life/%s.png" % art))
	mat.set_shader_parameter("pool_center", AmbienceScript.pool_center(art))
	return mat


func _add_glow(host: Node, b: Dictionary, town_bg: Texture2D, fit: Dictionary, art: String) -> void:
	var glow := TextureRect.new()
	glow.name = "Glow_%s" % str(b["id"])
	glow.size = Vector2(1280, 720)
	glow.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_apply_plate(glow, town_bg)
	var mat := _living_material(GlowShader, art)
	mat.set_shader_parameter("center", b["glow"][0] * fit["scale"] + fit["offset"])
	mat.set_shader_parameter("radius", b["glow"][1] * fit["scale"])
	mat.set_shader_parameter("strength", 0.0)
	glow.material = mat
	glow.visible = false
	host.add_child(glow)


## Draws one unlit glow while the town opens, so the first hover does not wait for the shader.
func _warm_glow_shader(glow: TextureRect) -> void:
	glow.visible = true
	await get_tree().create_timer(0.1).timeout
	if is_instance_valid(glow) and _nameplates["guild"].glow <= 0.0:
		glow.visible = false


func _add_building(host: Node, b: Dictionary, fit: Dictionary) -> void:
	var facility_id := str(b["id"])
	var areas: Array[Rect2] = []
	for r: Rect2 in b["hit"]:
		areas.append(Rect2(r.position * fit["scale"] + fit["offset"], r.size * fit["scale"]))
	var bounds := areas[0]
	for r in areas:
		bounds = bounds.merge(r)
	var root := Control.new()
	root.name = "Hotspot_%s" % facility_id
	root.position = bounds.position
	root.size = bounds.size
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	host.add_child(root)

	for r in areas:
		var btn := Button.new()
		btn.flat = true
		btn.position = r.position - bounds.position
		btn.size = r.size
		btn.modulate = Color(1, 1, 1, 0)
		btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		root.add_child(btn)
		_connect_area(btn, facility_id)


func _add_nameplate(host: Node, b: Dictionary, fit: Dictionary) -> void:
	var facility_id := str(b["id"])
	var tag := NameplateScript.new()
	tag.name = "Nameplate_%s" % facility_id
	tag.text = UIStyle.facility_name(facility_id)
	tag.z_index = 8
	host.add_child(tag)
	tag.set_meta("facility_id", facility_id)
	tag.set_meta("label_center", b["label"] * fit["scale"] + fit["offset"])
	_nameplates[facility_id] = tag
	tag.glow_changed.connect(_light_building.bind(facility_id))
	_connect_area(tag, facility_id)


func _connect_area(area: Button, facility_id: String) -> void:
	area.mouse_entered.connect(_set_facility_hover.bind(facility_id, true))
	area.mouse_exited.connect(_set_facility_hover.bind(facility_id, false))
	area.pressed.connect(_enter_facility.bind(facility_id))


func _layout_nameplates() -> void:
	for tag in _nameplates.values():
		tag.place(tag.get_meta("label_center", Vector2.ZERO))


func _set_facility_hover(facility_id: String, hovered: bool) -> void:
	var tag: NameplateScript = _nameplates.get(facility_id)
	if tag:
		tag.set_hovered(hovered)


## Follows the nameplate, so the plate and its building brighten together.
func _light_building(amount: float, facility_id: String) -> void:
	var glow := get_node("TownWorld/Glow_%s" % facility_id) as TextureRect
	glow.visible = amount > 0.0
	(glow.material as ShaderMaterial).set_shader_parameter("strength", amount)


func _enter_facility(facility_id: String) -> void:
	if _entering:
		return
	_entering = true
	if AudioManager:
		AudioManager.play_ui_click()
	var tag: NameplateScript = _nameplates.get(facility_id)
	if tag and tag.glow < 0.9:
		tag.light_now()
		await get_tree().create_timer(TAP_LIGHT_TIME).timeout
		if not is_inside_tree():
			return
	SceneRouter.go_facility(facility_id)


func _build_hud() -> void:
	var top := UIStyle.make_panel()
	top.add_theme_stylebox_override("panel", UIStyle.slim_panel_style())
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
	_hud_rep.name = "TownFame"
	row.add_child(_hud_rep)
	_hud_gold = UIStyle.label("", 16, UIStyle.GOLD_BRIGHT)
	_hud_gold.name = "TownGold"
	row.add_child(_hud_gold)
	_hud_members = UIStyle.label("", 16, UIStyle.TEXT)
	row.add_child(_hud_members)
	_hud_time = UIStyle.label("", 16, UIStyle.TEXT)
	row.add_child(_hud_time)

	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(spacer)

	var map_btn := Button.new()
	map_btn.text = "COMMON_WORLD_MAP"
	UIStyle.apply_slim_button(map_btn)
	map_btn.pressed.connect(func(): SceneRouter.go_world_map())
	row.add_child(map_btn)

	var save_btn := Button.new()
	save_btn.text = "COMMON_SAVE"
	UIStyle.apply_slim_button(save_btn)
	save_btn.pressed.connect(func(): SaveSlotPanelScript.open(self, "save"))
	row.add_child(save_btn)

	var settings_btn := Button.new()
	settings_btn.text = "COMMON_SETTINGS"
	UIStyle.apply_slim_button(settings_btn)
	settings_btn.pressed.connect(func(): SceneRouter.go_settings(false))
	row.add_child(settings_btn)

	var title_btn := Button.new()
	title_btn.text = "TOWN_TITLE"
	UIStyle.apply_slim_button(title_btn)
	title_btn.pressed.connect(func():
		GameState.save_game()
		GameState.is_playing = false
		SceneRouter.go_title()
	)
	row.add_child(title_btn)

	_build_party_status()
	_toast = UIStyle.label("", 15, UIStyle.TEXT)
	_toast.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_toast.visible = false
	add_child(_toast)
	_layout_toast()


func _current_village_plate() -> Dictionary:
	var vid := str(get_tree().root.get_meta("village_town_id", "elderwood"))
	var fallback := "res://assets/backgrounds/villages/elderwood.webp"
	var bg := "res://assets/backgrounds/villages/%s.webp" % vid
	if not ResourceLoader.exists(bg):
		bg = fallback
	var name_ko := "엘더우드"
	var region := ""
	if GameState:
		var marker: Dictionary = GameState.find_world_marker(vid)
		if not marker.is_empty():
			name_ko = str(marker.get("name_ko", name_ko))
			region = str(marker.get("region_name_ko", ""))
			var listed := str(marker.get("town_bg", ""))
			if listed != "" and ResourceLoader.exists(listed):
				bg = listed
	return {"id": vid, "name_ko": name_ko, "region": region, "town_bg": bg}


func _refresh_hud() -> void:
	var world := get_node_or_null("TownWorld")
	var vname := "엘더우드"
	if world != null:
		vname = str(world.get_meta("village_name_ko", vname))
	_hud_guild.text = tr("TOWN_GUILD_LV") % I18n.a([vname, GameState.guild_name, GameState.guild_level])
	_hud_rep.text = tr("TOWN_FAME") % GameState.fame_now()
	_hud_gold.text = tr("TOWN_GOLD_G") % I18n.a(_format_num(GameState.gold))
	_hud_members.text = tr("TOWN_MEMBERS") % I18n.a(GameState.member_count_text())
	_hud_time.text = GameState.time_text()
	_refresh_party_status()


func _build_party_status() -> void:
	var panel := UIStyle.make_panel()
	panel.name = "PartyStatusPanel"
	_party_status_panel = panel
	panel.mouse_filter = Control.MOUSE_FILTER_STOP
	var bs := UIStyle.slim_panel_style()
	bs.content_margin_left = 8
	bs.content_margin_right = 8
	bs.content_margin_top = 4
	bs.content_margin_bottom = 4
	panel.add_theme_stylebox_override("panel", bs)
	add_child(panel)

	_party_status_body = HBoxContainer.new()
	_party_status_body.name = "PartyStatusBody"
	_party_status_body.add_theme_constant_override("separation", 8)
	panel.add_child(_party_status_body)

	_party_expand_btn = Button.new()
	_party_expand_btn.name = "PartyStatusExpand"
	_party_expand_btn.text = "TOWN_PARTIES"
	UIStyle.apply_slim_button(_party_expand_btn)
	_party_expand_btn.visible = false
	_party_expand_btn.pressed.connect(_toggle_party_status)
	add_child(_party_expand_btn)

	_duty_result = PartyDutyResultPanelScript.new()
	_duty_result.name = "DutyResultOverlay"
	add_child(_duty_result)
	_party_info = PartyInfoPopupScript.new()
	_party_info.name = "PartyInfoPopup"
	add_child(_party_info)
	_duty_result.closed.connect(_refresh_party_status)
	_layout_party_status()


func _toggle_party_status() -> void:
	_party_status_folded = not _party_status_folded
	_party_status_sig = ""
	_layout_party_status()
	_layout_toast()


func _layout_party_status() -> void:
	var panel := _party_status_panel
	if panel == null:
		return
	var dense := _dense()
	if _party_expand_btn:
		_party_expand_btn.visible = _party_status_folded
		_party_expand_btn.add_theme_font_size_override("font_size", 18 if dense else 14)
		_party_expand_btn.custom_minimum_size = Vector2(132 if dense else 108, 40 if dense else 32)
		_party_expand_btn.reset_size()
		_party_expand_btn.position = Vector2(size.x - _party_expand_btn.size.x - 12, size.y - _party_expand_btn.size.y - 8)
	panel.visible = not _party_status_folded
	if _party_status_folded:
		_layout_nameplates()
		return
	panel.set_anchors_preset(PRESET_BOTTOM_WIDE)
	panel.offset_left = 12
	panel.offset_right = -12
	var height := _party_bar_height()
	panel.offset_bottom = -6
	panel.offset_top = -6 - height
	_party_status_sig = ""
	_refresh_party_status()
	_layout_nameplates()
	_layout_toast()


func _party_bar_height() -> float:
	var dense := _dense()
	var parties := _party_rows_only().size()
	if parties >= COMPACT_PARTY_MIN:
		return 86.0 if dense else 64.0
	return 76.0 if dense else 62.0


func _party_rows_only() -> Array:
	var out: Array = []
	for row in GameState.party_status_rows():
		if typeof(row) != TYPE_DICTIONARY:
			continue
		if str(row.get("status", "")) == "standby":
			continue
		out.append(row)
	return out


func _standby_count() -> int:
	for row in GameState.party_status_rows():
		if typeof(row) == TYPE_DICTIONARY and str(row.get("status", "")) == "standby":
			return int(row.get("count", 0))
	return 0


func _refresh_party_status() -> void:
	if _party_status_body == null or _party_status_folded:
		return
	var dense := _dense()
	var rows: Array = GameState.party_status_rows()
	var parties := _party_rows_only()
	var compact := parties.size() >= COMPACT_PARTY_MIN
	var sig_bits: PackedStringArray = [
		"dense" if dense else "wide",
		"compact" if compact else "roomy",
		"fold0",
	]
	for row in rows:
		if typeof(row) != TYPE_DICTIONARY:
			continue
		if compact:
			## Text changes every second, so it is not a reason to rebuild small cells.
			sig_bits.append("%s|%s|%s|%s" % [
				str(row.get("party_id", "")),
				str(_party_state(row)[0]) if str(row.get("status", "")) != "standby" else str(row.get("count", 0)),
				str(_party_has_result(row)),
				str(_party_unread(row)),
			])
			continue
		sig_bits.append("%s|%s|%s|%s|%s|%s|%s|%s" % [
			str(row.get("party_id", "")),
			str(row.get("label", "")),
			str(row.get("target", "")),
			str(row.get("progress", "")),
			str(row.get("remaining", "")),
			str(row.get("count", 0)),
			str(_party_state(row)[0]),
			str(_party_unread(row)),
		])
	var sig := "\n".join(sig_bits)
	if sig == _party_status_sig and _party_status_body.get_child_count() > 0:
		if compact:
			_update_compact_texts(parties)
		return
	_party_status_sig = sig
	_party_marquees.clear()
	_party_cells.clear()
	_cells_rebuilt = true
	_unread_styles.clear()
	for child in _party_status_body.get_children():
		child.free()

	if compact:
		_fill_compact_party_status(parties, dense)
	else:
		_fill_roomy_party_status(rows, dense)

	_mark_pointed_cell()

	var fold := Button.new()
	fold.name = "PartyStatusFold"
	fold.text = tr("TOWN_FOLD")
	UIStyle.apply_slim_button(fold)
	for state in ["normal", "hover", "pressed", "hover_pressed"]:
		var fs := fold.get_theme_stylebox(state)
		fs.content_margin_left = 8
		fs.content_margin_right = 8
		fs.content_margin_top = 2
		fs.content_margin_bottom = 2
	fold.add_theme_font_size_override("font_size", 18 if dense else 12)
	fold.custom_minimum_size = Vector2(0, 40 if dense else 28)
	fold.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	fold.pressed.connect(_toggle_party_status)
	_party_status_body.add_child(fold)

	if _party_status_panel:
		var height := _party_bar_height()
		_party_status_panel.offset_bottom = -6
		_party_status_panel.offset_top = -6 - height


func _fill_roomy_party_status(rows: Array, dense: bool) -> void:
	var title := UIStyle.label(tr("TOWN_PARTIES"), 22 if dense else 16, UIStyle.GOLD_BRIGHT)
	title.name = "PartyStatusTitle"
	title.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	title.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_party_status_body.add_child(title)

	for row in rows:
		if typeof(row) != TYPE_DICTIONARY:
			continue
		var divider := VSeparator.new()
		var line := StyleBoxLine.new()
		line.color = Color(UIStyle.SLIM_LINE, 0.45)
		line.vertical = true
		divider.add_theme_stylebox_override("separator", line)
		_party_status_body.add_child(divider)
		_party_status_body.add_child(_party_status_cell(row, dense, false))


func _fill_compact_party_status(parties: Array, dense: bool) -> void:
	var side := VBoxContainer.new()
	side.alignment = BoxContainer.ALIGNMENT_CENTER
	side.add_theme_constant_override("separation", -2)
	_party_status_body.add_child(side)
	var title := UIStyle.label(tr("TOWN_PARTIES_2") % parties.size(), 19 if dense else 13, UIStyle.GOLD_BRIGHT)
	title.name = "PartyStatusTitle"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	if UIStyle.ui_font_bold:
		title.add_theme_font_override("font", UIStyle.ui_font_bold)
	side.add_child(title)
	var standby := _standby_count()
	if standby > 0:
		var standby_label := UIStyle.label(tr("TOWN_STANDBY") % standby, 17 if dense else 11, UIStyle.TEXT_DIM)
		standby_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		side.add_child(standby_label)

	var grid := GridContainer.new()
	grid.name = "PartyStatusList"
	grid.columns = maxi(COMPACT_COLS, ceili(parties.size() / 2.0))
	grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	grid.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	grid.add_theme_constant_override("h_separation", 4)
	grid.add_theme_constant_override("v_separation", 3)
	_party_status_body.add_child(grid)

	for row in parties:
		grid.add_child(_party_status_cell(row, dense, true))


## [word, cell color, id] of what a party is doing now.
func _party_state(row: Dictionary) -> Array:
	var pid := str(row.get("party_id", ""))
	match str(row.get("status", "")):
		"done":
			return [tr("TOWN_DONE"), Color(0.12, 0.28, 0.18), "done"]
		"running":
			return [tr("COMMON_TRAINING"), Color(0.14, 0.27, 0.48), "training"] if GameState.is_party_training(pid) else [tr("TOWN_DUTY"), Color(0.42, 0.29, 0.08), "duty"]
		"expedition":
			if GameState.active_hunt_id != "" or GameState.active_mission_quest_id != "":
				return [tr("TOWN_AWAY"), Color(0.46, 0.17, 0.15), "away"]
	if pid != "" and GameState.is_mine_party(pid):
		return [tr("TOWN_MINING"), Color(0.34, 0.20, 0.46), "mining"]
	return [tr("COMMON_STANDBY"), Color(0.15, 0.17, 0.25), "standby"]


func _party_has_result(row: Dictionary) -> bool:
	var pid := str(row.get("party_id", ""))
	return str(row.get("status", "")) == "done" and pid != "" and not GameState.latest_duty_report(pid).is_empty()


## The result is there and nobody has opened it yet.
func _party_unread(row: Dictionary) -> bool:
	return _party_has_result(row) and not bool(GameState.latest_duty_report(str(row.get("party_id", ""))).get("seen", false))


func _update_compact_texts(parties: Array) -> void:
	for row in parties:
		var m: Dictionary = _party_marquees.get(str(row.get("party_id", "")), {})
		if not m.is_empty():
			(m["line"] as Label).text = _party_line_text(row)


## Hold, slide left to the end, hold, then start over. Text that fits stays centered.
func _step_marquee(m: Dictionary, delta: float) -> void:
	var clip: Control = m["clip"]
	var line: Label = m["line"]
	var text_size := line.get_minimum_size()
	line.size = Vector2(text_size.x, clip.size.y)
	var overflow := text_size.x - clip.size.x
	if overflow <= 0.0:
		m["time"] = 0.0
		line.position = Vector2(-overflow * 0.5, 0)
		return
	var t := float(m["time"]) + delta
	if t >= MARQUEE_HOLD * 2.0 + overflow / MARQUEE_SPEED:
		t = 0.0
	m["time"] = t
	line.position = Vector2(-clampf((t - MARQUEE_HOLD) * MARQUEE_SPEED, 0.0, overflow), 0)


func _party_status_cell(row: Dictionary, dense: bool, compact: bool) -> Control:
	var party_id := str(row.get("party_id", ""))
	var done := _party_has_result(row)
	var name_size := (22 if dense else 14) if compact else (21 if dense else 15)
	var detail_size := (19 if dense else 13) if compact else (20 if dense else 14)
	var name_text := _party_line_text(row) if compact else str(row.get("label", ""))
	var detail := _party_detail_text(row, compact)
	var labels := _party_cell_labels(name_text, detail, name_size, detail_size, compact, done)
	if compact:
		_party_marquees[party_id] = {"clip": labels, "line": labels.get_child(0), "time": 0.0}

	if done:
		var btn := Button.new()
		btn.name = "PartyStatus_%s" % party_id
		btn.text = ""
		btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		btn.custom_minimum_size = Vector2(0, 40 if compact and dense else (26 if compact else (56 if dense else 44)))
		var st := _party_cell_style(compact, true)
		if _party_unread(row):
			_unread_styles.append(st)
		btn.add_theme_stylebox_override("normal", st)
		btn.add_theme_stylebox_override("hover", st)
		btn.add_theme_stylebox_override("pressed", st)
		btn.add_theme_stylebox_override("focus", st)
		btn.pressed.connect(_open_party_duty_result.bind(party_id))
		btn.add_child(labels)
		labels.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
		if compact:
			labels.offset_left = st.content_margin_left
			labels.offset_right = -st.content_margin_right
		_link_party_info(btn, row, st)
		return btn

	var cell := PanelContainer.new()
	cell.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var cell_style := _party_cell_style(compact, false)
	if compact:
		cell_style.bg_color = _party_state(row)[1]
	cell.add_theme_stylebox_override("panel", cell_style)
	cell.add_child(labels)
	if party_id != "":
		cell.name = "PartyStatus_%s" % party_id
		_link_party_info(cell, row, cell_style)
	return cell


## Gives a cell what the info popup shows, and the style that outlines it.
func _link_party_info(cell: Control, row: Dictionary, style: StyleBoxFlat) -> void:
	var state := str(_party_state(row)[2])
	cell.set_meta("party_id", str(row.get("party_id", "")))
	cell.set_meta("state", state)
	cell.set_meta("title", str(row.get("label", "")))
	cell.set_meta("detail", _party_info_line(row, state))
	cell.set_meta("style", style)
	cell.set_meta("border", [style.border_color, style.border_width_left])
	_party_cells.append(cell)


## What the party is doing and where, for the info popup.
func _party_info_line(row: Dictionary, state: String) -> String:
	match state:
		"mining":
			var left := _mine_left_text(str(row.get("party_id", "")))
			return tr("GAME_MINING") if left == "" else "%s · %s" % I18n.a([tr("GAME_MINING"), left])
		"away":
			return "%s · %s" % I18n.a([str(row.get("target", "")), str(row.get("progress", ""))])
		"training":
			return "%s · %s" % I18n.a([GameState.duty_label("train"), tr("COMMON_TRAINING_GROUND")])
		"done":
			return I18n.join(" · ", PackedStringArray([str(row.get("duty_label", "")), str(row.get("target", "")), tr("COMMON_DONE_SEE_RESULT")]))
		"standby":
			if str(row.get("status", "")) != "expedition":
				return "%s · %s" % [tr("COMMON_STANDBY"), tr("DUTY_NONE")]
	return "%s · %s" % I18n.a([str(row.get("duty_label", "")), str(row.get("target", ""))])


func _party_cell_style(compact: bool, done: bool) -> StyleBoxFlat:
	var st := StyleBoxFlat.new()
	if compact:
		st.bg_color = Color(0.12, 0.28, 0.18, 1) if done else Color(0.15, 0.17, 0.25, 1)
		st.border_color = Color(0.35, 0.65, 0.40, 1) if done else Color(0.25, 0.27, 0.35, 1)
		st.set_border_width_all(1)
		st.set_corner_radius_all(3)
		st.content_margin_left = 6
		st.content_margin_right = 5
		st.content_margin_top = 1
		st.content_margin_bottom = 1
	else:
		st.bg_color = Color(0.12, 0.25, 0.18, 1) if done else Color(0, 0, 0, 0)
		st.set_corner_radius_all(4)
		st.content_margin_left = 4
		st.content_margin_right = 4
		st.content_margin_top = 2
		st.content_margin_bottom = 2
	return st


func _party_cell_labels(name_text: String, detail: String, name_size: int, detail_size: int, compact: bool, done: bool) -> Control:
	if compact:
		var line := UIStyle.label(name_text, name_size, UIStyle.OK if done else UIStyle.GOLD_BRIGHT)
		line.add_theme_font_size_override("font_size", name_size)
		if UIStyle.ui_font_bold:
			line.add_theme_font_override("font", UIStyle.ui_font_bold)
		line.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		line.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var clip := Control.new()
		clip.name = "Marquee"
		clip.clip_contents = true
		clip.mouse_filter = Control.MOUSE_FILTER_IGNORE
		clip.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		clip.size_flags_vertical = Control.SIZE_EXPAND_FILL
		clip.custom_minimum_size = Vector2(0, maxf(22 if _dense() else 16, line.get_theme_font("font").get_height(name_size)))
		clip.add_child(line)
		return clip
	var v := VBoxContainer.new()
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	v.add_theme_constant_override("separation", -2)
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var name_v := UIStyle.label(name_text, name_size, UIStyle.GOLD_BRIGHT)
	name_v.add_theme_font_size_override("font_size", name_size)
	if UIStyle.ui_font_bold:
		name_v.add_theme_font_override("font", UIStyle.ui_font_bold)
	name_v.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	name_v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.add_child(name_v)
	var detail_v := UIStyle.label(detail, detail_size, UIStyle.OK if done else UIStyle.TEXT)
	detail_v.add_theme_font_size_override("font_size", detail_size)
	detail_v.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	detail_v.clip_text = true
	detail_v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.add_child(detail_v)
	return v


## One line for a small cell: name · target · progress · time left.
func _party_line_text(row: Dictionary) -> String:
	return "%s · %s" % I18n.a([str(row.get("label", "")).trim_prefix("제"), _party_detail_text(row, true)])


## Game time left as HH:MM.
func _clock_text(mins: int) -> String:
	return "%02d:%02d" % [int(mins / 60.0), mins % 60]


## A mine yields one stone per party at each full hour until it runs dry.
func _mine_left_text(party_id: String) -> String:
	for cid in GameState.castle_mine.keys():
		var id := str(cid)
		if not GameState.is_mine_party_at(party_id, id):
			continue
		var workers := maxi(1, GameState.mine_parties_at(id).size())
		var hours := ceili(GameState.castle_mine_remaining(id) / float(workers))
		return _clock_text(hours * 60 - GameState.minute) if hours > 0 else tr("TOWN_DEPLETED")
	return ""


func _party_detail_text(row: Dictionary, compact: bool) -> String:
	var status := str(row.get("status", ""))
	var progress := str(row.get("progress", ""))
	var target := str(row.get("target", ""))
	var remaining := str(row.get("remaining", ""))
	if status == "standby":
		return "%s · %s" % I18n.a([target, progress]) if not compact else progress
	if status == "done":
		return tr("COMMON_DONE_SEE_RESULT")
	if compact:
		var pid := str(row.get("party_id", ""))
		var now := _party_state(row)
		var state := str(now[0])
		match str(now[2]):
			"standby":
				return state
			"training":
				return "%s · %s" % I18n.a([state, _clock_text(GameState.party_training_left_min(pid))])
			"mining":
				var mine_left := _mine_left_text(pid)
				return state if mine_left == "" else "%s · %s" % I18n.a([state, mine_left])
			"duty":
				remaining = _clock_text(int(GameState._party_by_id(pid).get("duty_left_min", 0)))
	var bits: PackedStringArray = []
	if target != "":
		bits.append(target)
	if progress != "" and progress != target:
		bits.append(progress)
	if remaining != "":
		bits.append(remaining)
	return I18n.join(" · ", bits)


func _open_party_duty_result(party_id: String) -> void:
	var report: Dictionary = GameState.latest_duty_report(party_id)
	if report.is_empty() or _duty_result == null:
		return
	_hide_facility_hover_labels()
	_duty_result.call("show_report", report)


func _hide_facility_hover_labels() -> void:
	for facility_id in _nameplates.keys():
		_set_facility_hover(str(facility_id), false)


func _layout_toast() -> void:
	if _toast == null:
		return
	_toast.set_anchors_preset(PRESET_BOTTOM_WIDE)
	_toast.offset_left = 20
	_toast.offset_right = -20
	var lift := 52.0 if _party_status_folded else _party_bar_height() + 34.0
	_toast.offset_bottom = -lift + 26.0
	_toast.offset_top = -lift


func _on_message(text: String, is_error: bool) -> void:
	_toast.text = text
	_toast.visible = text != ""
	_toast.add_theme_color_override("font_color", UIStyle.DANGER if is_error else UIStyle.OK)
	_layout_toast()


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
