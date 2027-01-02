extends Control

## Siege GUI from GuildMaster_메뉴배치_이미지_패키지.
## 01_전체지도_참고.png = single full castle world map (camera pans/zooms).
## 02_공성전_UI_배치참고.png = UI chrome crops (top/left/right/bottom).
## Scope: map + camera + interactive L/R panels. Gate fights use hunt actors.

const I18n = preload("res://scripts/core/i18n.gd")
const DESIGN := Vector2(1648, 928)
## Battlefield plate is 2× the original package plate (2144×1552 → 4288×3104).
const MAP_FULL := Vector2(4288, 3104)
const MAP_VIEW := Vector2(936, 776)
const UI_REF_PATH := "res://assets/backgrounds/siege/siege_ui_layout_ref.png"
const MAP_TEX_PATH := "res://assets/backgrounds/siege/siege_battlefield_map.png"
const MAP_TEX_PATH_ELF := "res://assets/backgrounds/siege/siege_battlefield_map_elf.png"
const MAP_TEX_PATH_ORC := "res://assets/backgrounds/siege/siege_battlefield_map_orc.png"
const MARKERS_PATH := "res://data/world/world_map_markers.json"
## The sharp map is stored as tiles, 4 pixels for each pixel of the painted map. See tools/build_siege_map_hires.py.
const MAP_TILE_PATH := "res://assets/backgrounds/siege/hires/%s_%d_%d.webp"
const MAP_TILE_GRID := Vector2i(4, 2)
const MAP_TILE_BORDER := 16 ## Pixels of the neighbouring tiles around each tile, so no seam shows.
const MAP_SRC := Vector2(1671, 941)
## The plate under the tiles is a small copy: minimap, map edge, and what shows if a tile is missing.
const PLATE_SCALE := 0.25
const BREACH_PATCH_PATH := "res://data/siege/gate_breach_patches.json"
const ZonesForMembers := preload("res://scripts/ui/siege_zones.gd")
const BreachFxScript := preload("res://scripts/ui/siege_gate_breach_fx.gd")

const TOP_H := 64.0
const BOTTOM_H := 88.0
const LEFT_W := 356.0
const CENTER_W := 936.0
const RIGHT_W := 356.0
const MAIN_H := 776.0
const MAP_MESSAGE_H := 30.0

## Bottom bar: one row of equally tall boxes, centred in the bar.
const BAR_H := 52.0
const BAR_Y := TOP_H + MAIN_H + 1.0 + (BOTTOM_H - BAR_H) * 0.5
const BAR_GAP := 8.0
const BAR_RESERVE := Rect2(13, BAR_Y, 332, BAR_H) ## Same edges as the cards of the left panel.
const BAR_ZONE := Rect2(353, BAR_Y, 264, BAR_H)
const BAR_JOBS_X := 625.0
const BAR_JOB_W := 134.0
const BAR_START := Rect2(1194, BAR_Y, 218, BAR_H)
const BAR_DEPLOY := Rect2(1420, BAR_Y, 218, BAR_H) ## Ends with the buttons of the right panel.
const BAR_ICON := "res://assets/icons/siege/bar_%s.png"
const JOB_KEYS := {"tank": "COMMON_TANK", "dps": "COMMON_DPS", "healer": "COMMON_HEALER", "mage": "COMMON_MAGE"}

## zoom 1.0 → viewport shows ~1/16 of plate (1072×776 of 4288×3104).
## zoom 0.25 → entire plate fits the center view; higher = closer.
const ZOOM_MIN := 0.25
const ZOOM_MAX := 2.5
const ZOOM_STEP := 0.12

var _castle_id: String = ""
var _castle_name: String = tr("COMMON_SIEGE_2")
var _village_id: String = "elderwood"
var _world_id: String = "human"

var _design: Control
var _map_host: Control
var _map_clip: Control
var _map_root: Control ## scaled for zoom; child map texture positioned for pan
var _map_tex: TextureRect
var _status_toast: Label
var _side_panels: RefCounted = null
var _battle = null
var _deploy: Control = null
var _actors: Control = null
var _field = null
var _speech = null
var _lord_bar: Control = null
var _start_btn: Button = null
var _press_origin := Vector2.ZERO
var _drag_moved := false
var _member_sig := ""
const PANEL_INTERVAL := 0.125
var _panel_elapsed: float = PANEL_INTERVAL
var _panel_state: Array = []
var _panel_input_pending: bool = false
var _deploy_gate: String = "서문"
var _bottom_reserve: Label = null
var _bottom_gate: OptionButton = null
var _bottom_jobs: Dictionary = {}
var _attacker_count_label: Label = null
var _defender_count_label: Label = null
var _attacker_counts := Vector2i(-1, -1)
var _defender_counts := Vector2i(-1, -1)
const ATTACKER_COUNT_RECT := Rect2i(406, 17, 86, 30)
const DEFENDER_COUNT_RECT := Rect2i(620, 17, 85, 30)

var _tower_hud_value: Label = null
var _tower_hud_fill: ColorRect = null
const TOWER_HUD_BAR := Rect2(956, 39, 400, 10)


var _timer_label: Label = null
var _timer_icon: TextureRect = null
var _outcome_shown: bool = false
var _end_dialog: AcceptDialog = null
var _settings_overlay: Control = null
var _settings_saved_fighting: bool = false
var _siege_menu: Control = null
var _siege_menu_panel: PanelContainer = null
var _retreat_confirming: bool = false
const SIEGE_DISPLAY_CONFIG := "user://siege_display.cfg"

## Camera: top-left of viewport in map-local pixels at zoom=1 plate space.
var _cam := Vector2(400, 840)
var _zoom := 1.0
var _dragging := false
var _drag_last := Vector2.ZERO
var _map_plate_tex: Texture2D = null
var _map_plate_img: Image = null
var _breached_gates: Dictionary = {}
var _breach_patches: Dictionary = {}
var _zoom_in_btn: Button = null
var _zoom_out_btn: Button = null
var _zoom_label: Label = null
## Loads sprite and skill pictures during deployment, so the first casts do not stall the fight.
var _warmup: Node = null

const SidePanelsScript := preload("res://scripts/ui/siege_side_panels.gd")
const BattleScript := preload("res://scripts/ui/siege_battle.gd")
const DeployScript := preload("res://scripts/ui/siege_deploy_panel.gd")
const FieldScript := preload("res://scripts/ui/siege_field.gd")
const LordBarScript := preload("res://scripts/combat/lord_skill_bar.gd")
const WarmupScript := preload("res://scripts/guildwar/guildwar_warmup.gd")
const ZoneOverlayScript := preload("res://scripts/ui/siege_zone_overlay.gd")


func _ready() -> void:
	_read_context()
	_build_ui()
	_load_siege_display()
	resized.connect(_fit_design)
	call_deferred("_fit_design")
	call_deferred("_apply_camera")


func _read_context() -> void:
	_castle_id = str(get_tree().root.get_meta("siege_castle_id", ""))
	_village_id = str(get_tree().root.get_meta("siege_village_id", ""))
	if _village_id == "":
		_village_id = str(get_tree().root.get_meta("village_town_id", "elderwood"))
	var marker := _load_marker(_castle_id)
	if marker.is_empty() and _village_id != "":
		marker = _castle_for_village(_village_id)
		_castle_id = str(marker.get("id", _castle_id))
	_castle_name = str(marker.get("name_ko", marker.get("name", tr("COMMON_SIEGE_2"))))
	_world_id = str(marker.get("world_id", ""))
	if _world_id == "" and GameState and _village_id != "":
		_world_id = GameState.world_id_for_village(_village_id)
	if _world_id == "":
		_world_id = "human"


func map_tex_path() -> String:
	match _world_id:
		"elf":
			return MAP_TEX_PATH_ELF
		"orc":
			return MAP_TEX_PATH_ORC
		_:
			return MAP_TEX_PATH


func _load_marker(mid: String) -> Dictionary:
	if mid == "":
		return {}
	if GameState:
		return GameState.find_world_marker(mid)
	return {}


func _castle_for_village(village_id: String) -> Dictionary:
	if GameState == null:
		return {}
	var village: Dictionary = GameState.find_world_marker(village_id)
	var region := str(village.get("region", ""))
	var world_id := str(village.get("world_id", ""))
	if region == "" or world_id == "":
		return {}
	var data: Dictionary = GameState.world_map_for(world_id)
	for m in data.get("markers", []):
		if typeof(m) != TYPE_DICTIONARY:
			continue
		if str(m.get("kind", "")) == "castle" and str(m.get("region", "")) == region:
			return m
	return {}


func _fit_design() -> void:
	if _design == null:
		return
	var vp := get_viewport_rect().size
	if vp.x <= 1.0 or vp.y <= 1.0:
		return
	var s := minf(vp.x / DESIGN.x, vp.y / DESIGN.y)
	_design.scale = Vector2(s, s)
	_design.position = Vector2((vp.x - DESIGN.x * s) * 0.5, (vp.y - DESIGN.y * s) * 0.5)
	_design.size = DESIGN


func _load_image_file(path: String) -> Image:
	if ResourceLoader.exists(path):
		var tex := load(path) as Texture2D
		if tex != null:
			var src := tex.get_image()
			if src != null:
				return src.duplicate()
	if FileAccess.file_exists(path):
		var img := Image.new()
		if img.load(path) == OK:
			return img
	return null


func _build_world_map_plate() -> Texture2D:
	## Small copy of the whole 4288×3104 field from map 01. Preserve source aspect (letterbox).
	var map_path := map_tex_path()
	var src := _load_image_file(map_path)
	if src == null and map_path != MAP_TEX_PATH:
		push_warning("SiegeScreen: missing world map %s, falling back to human map" % map_path)
		src = _load_image_file(MAP_TEX_PATH)
	if src == null:
		push_error("SiegeScreen: missing full map %s" % map_path)
		return null
	if src.get_format() != Image.FORMAT_RGBA8:
		src.convert(Image.FORMAT_RGBA8)

	var full := Vector2i(MAP_FULL * PLATE_SCALE)
	var plate := Image.create(full.x, full.y, false, Image.FORMAT_RGBA8)
	plate.fill(Color(0.12, 0.22, 0.14, 1))
	var art := _plate_rect(Rect2(Vector2.ZERO, MAP_SRC))
	src.resize(art.size.x, art.size.y, Image.INTERPOLATE_LANCZOS)
	plate.blit_rect(src, Rect2i(Vector2i.ZERO, art.size), art.position)
	_map_plate_img = plate
	_load_breach_patches()
	return ImageTexture.create_from_image(plate)


## Where a rectangle of the painted map lies on the field.
func _field_rect(src: Rect2) -> Rect2:
	var uni := minf(MAP_FULL.x / MAP_SRC.x, MAP_FULL.y / MAP_SRC.y)
	return Rect2((MAP_FULL - MAP_SRC * uni) * 0.5 + src.position * uni, src.size * uni)


func _plate_rect(src: Rect2) -> Rect2i:
	var at := _field_rect(src)
	var from := Vector2i((at.position * PLATE_SCALE).round())
	return Rect2i(from, Vector2i((at.end * PLATE_SCALE).round()) - from)


func _build_map_tiles() -> void:
	var race := _world_id if _world_id in ["elf", "orc"] else "human"
	var step := MAP_SRC / Vector2(MAP_TILE_GRID)
	for y in MAP_TILE_GRID.y:
		for x in MAP_TILE_GRID.x:
			var path := MAP_TILE_PATH % [race, x, y]
			var tex: Texture2D = load(path) if ResourceLoader.exists(path) else null
			if tex == null:
				push_warning("SiegeScreen: missing map tile %s" % path)
				continue
			var inner := AtlasTexture.new()
			inner.atlas = tex
			inner.region = Rect2(Vector2.ONE * MAP_TILE_BORDER, tex.get_size() - Vector2.ONE * MAP_TILE_BORDER * 2.0)
			var at := _field_rect(Rect2(Vector2(x, y) * step, step))
			_map_tex.add_child(_map_picture("MapTile_%d_%d" % [x, y], inner, at))


func _map_picture(node_name: String, tex: Texture2D, at: Rect2) -> TextureRect:
	var pic := TextureRect.new()
	pic.name = node_name
	pic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	pic.stretch_mode = TextureRect.STRETCH_SCALE
	pic.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pic.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	pic.texture = tex
	pic.position = at.position
	pic.size = at.size
	return pic


func _load_breach_patches() -> void:
	_breach_patches.clear()
	if not FileAccess.file_exists(BREACH_PATCH_PATH):
		push_warning("SiegeScreen: missing breach patch table %s" % BREACH_PATCH_PATH)
		return
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(BREACH_PATCH_PATH))
	if typeof(parsed) != TYPE_DICTIONARY:
		push_warning("SiegeScreen: breach patch table is not a dictionary")
		return
	var races: Variant = parsed.get("races", {})
	if typeof(races) != TYPE_DICTIONARY:
		return
	var race_key := _world_id if races.has(_world_id) else "human"
	var row: Variant = races.get(race_key, {})
	if typeof(row) == TYPE_DICTIONARY:
		_breach_patches = row


var _prepared_breaches: Dictionary = {}
var _perf_last_usec: int = 0


func _prepare_breach_overlay(gate: String) -> bool:
	if _prepared_breaches.has(gate):
		return true
	if _map_plate_img == null or not _breach_patches.has(gate):
		return false
	var spec: Variant = _breach_patches[gate]
	if typeof(spec) != TYPE_DICTIONARY:
		return false
	var path := str(spec.get("path", ""))
	var texture: Texture2D = load(path) if ResourceLoader.exists(path) else null
	if texture == null:
		push_warning("SiegeScreen: missing breach patch for %s" % gate)
		return false
	var src := Rect2(float(spec.get("x", 0)), float(spec.get("y", 0)), float(spec.get("w", 1)), float(spec.get("h", 1)))
	var at := _field_rect(src)
	var overlay := _map_picture("BreachedGate_%s" % gate, texture, at)
	overlay.visible = false
	if _map_tex != null:
		_map_tex.add_child(overlay)
	var mini: TextureRect = null
	if _side_panels != null:
		var minimap = _side_panels.get("_minimap_tex")
		if minimap is TextureRect and is_instance_valid(minimap):
			## A copy at the size of the plate stays as crisp as the rest of the minimap.
			var small := texture.get_image()
			small.clear_mipmaps()
			small.convert(Image.FORMAT_RGBA8)
			var small_size := _plate_rect(src).size
			small.resize(small_size.x, small_size.y, Image.INTERPOLATE_LANCZOS)
			mini = _map_picture("BreachedGate_%s" % gate, ImageTexture.create_from_image(small), Rect2())
			mini.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
			minimap.add_child(mini)
			mini.anchor_left = at.position.x / MAP_FULL.x
			mini.anchor_top = at.position.y / MAP_FULL.y
			mini.anchor_right = at.end.x / MAP_FULL.x
			mini.anchor_bottom = at.end.y / MAP_FULL.y
			mini.offset_left = 0
			mini.offset_top = 0
			mini.offset_right = 0
			mini.offset_bottom = 0
			mini.visible = false
	_prepared_breaches[gate] = {"overlay": overlay, "minimap": mini, "region": _plate_rect(src)}
	return true


var _breach_prepare_failed: Dictionary = {}


func _prepare_next_breach(all_gates: bool = false) -> void:
	if _map_plate_img == null or _map_tex == null:
		return
	for gate in _breach_patches:
		if not _prepared_breaches.has(gate) and not _breach_prepare_failed.has(gate):
			if not _prepare_breach_overlay(str(gate)):
				_breach_prepare_failed[gate] = true
			if not all_gates:
				return


func patch_breached_gate(gate: String) -> bool:
	## Show only this gate's prepared collapsed art. Other gates stay intact.
	if bool(_breached_gates.get(gate, false)):
		return true
	if not _prepare_breach_overlay(gate):
		return false
	var prepared: Dictionary = _prepared_breaches[gate]
	var overlay: TextureRect = prepared["overlay"]
	if overlay.get_parent() == null and _map_tex != null:
		_map_tex.add_child(overlay)
	overlay.visible = true
	var mini = prepared["minimap"]
	if mini != null and is_instance_valid(mini):
		mini.visible = true
	_breached_gates[gate] = true
	return true


func _on_gate_breached(gate: String) -> void:
	patch_breached_gate(gate)
	_spawn_gate_breach_fx(gate)
	if _speech:
		_speech.gate_breached(gate)
	if AudioManager:
		AudioManager.play_sfx("gate_breach", 1.0)


func _spawn_gate_breach_fx(gate: String) -> void:
	if _actors == null:
		return
	var fx: Node2D = BreachFxScript.new()
	fx.name = "GateBreachFx_%s" % gate
	_actors.add_child(fx)
	var at := Vector2(2144, 1552)
	if _battle != null and _battle.ANCHOR.has(gate):
		at = _battle.ANCHOR[gate]
	fx.position = at


func _build_ui() -> void:
	var under := ColorRect.new()
	under.color = Color(0.03, 0.04, 0.07)
	under.set_anchors_preset(PRESET_FULL_RECT)
	under.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(under)

	_design = Control.new()
	_design.name = "Design1648x928"
	_design.custom_minimum_size = DESIGN
	_design.size = DESIGN
	_design.clip_contents = true
	add_child(_design)

	_map_plate_tex = _build_world_map_plate()
	_build_center_viewport()

	# Keep the top chrome from the attached UI ref (design locked). The bottom bar is drawn here.
	# Left/right are interactive panels at the same package rects.
	var ui_img := _load_image_file(UI_REF_PATH)
	if ui_img != null:
		if ui_img.get_width() != int(DESIGN.x) or ui_img.get_height() != int(DESIGN.y):
			ui_img.resize(int(DESIGN.x), int(DESIGN.y), Image.INTERPOLATE_LANCZOS)
		if ui_img.get_format() != Image.FORMAT_RGBA8:
			ui_img.convert(Image.FORMAT_RGBA8)
		_place_crop(ui_img, "TopInfoBar", Rect2i(0, 0, int(DESIGN.x), int(TOP_H)), Vector2(0, 0))
	else:
		_add_marker("TopInfoBar", Vector2(0, 0), Vector2(DESIGN.x, TOP_H))
	_build_bottom_bar()

	_side_panels = SidePanelsScript.new()
	_side_panels.setup(
		_design,
		_map_plate_tex,
		Callable(self, "_camera_center_on"),
		Callable(self, "_toast"),
		Callable(self, "_get_cam"),
		Callable(self, "_get_zoom"),
	)
	_side_panels.lord_goto = Callable(self, "_move_lord")

	_battle = BattleScript.new()
	_battle.setup()
	_side_panels.set_lord_gate(_battle.lord_gate)

	var lines := ZoneOverlayScript.new()
	_map_root.add_child(lines)
	_map_root.move_child(lines, _actors.get_index())
	_field = FieldScript.new()
	_field.name = "SiegeField"
	add_child(_field)
	_field.setup(_battle, _actors)
	_field.gate_breached.connect(_on_gate_breached)
	_side_panels.use_item = Callable(self, "_use_siege_item")
	_side_panels.replace_member = Callable(self, "_on_replace_member")
	_side_panels.set_lord_policy = Callable(self, "_set_lord_policy")
	_speech = preload("res://scripts/ui/siege_speech.gd").new()
	_map_clip.add_child(_speech)
	_speech.setup(self, _field)
	_side_panels.speech_command = Callable(_speech, "command_changed")
	_side_panels.speech_buff = Callable(_speech, "buff_changed")

	_deploy = DeployScript.new()
	_deploy.name = "DeployOverlay"
	_deploy.visible = false
	_deploy.start_battle.connect(_begin_combat)
	_deploy.z_index = 40
	_design.add_child(_deploy)

	_build_hotspots()
	_build_bottom_live()
	_build_timer_hud()
	_build_tower_hud()
	_build_troop_hud()
	_begin_warmup()
	_end_dialog = AcceptDialog.new()
	_end_dialog.title = "SIEGE_SIEGE_RESULT"
	_end_dialog.confirmed.connect(_leave_to_map)
	_end_dialog.canceled.connect(_leave_to_map)
	add_child(_end_dialog)
	_toast(_battle.log_line)


func _begin_warmup() -> void:
	_warmup = WarmupScript.new()
	add_child(_warmup)
	var members: Array = [_battle.lord, _battle.def_lord.get("source", {})]
	members.append_array(_battle.roster)
	for gate in _battle.defenders:
		for unit in _battle.defenders[gate]:
			members.append(unit.get("source", {}))
	members.append_array(_battle.occupying_reserves)
	for m in members:
		if typeof(m) == TYPE_DICTIONARY and not m.is_empty():
			_warmup.add_member(m)
	for fx in ["hit", "slash", "magic", "heal"]:
		_warmup.add_fx(fx)


func _place_crop(src: Image, node_name: String, src_rect: Rect2i, pos: Vector2) -> void:
	var crop := Image.create(src_rect.size.x, src_rect.size.y, false, Image.FORMAT_RGBA8)
	crop.blit_rect(src, Rect2(src_rect), Vector2i.ZERO)
	var tr := TextureRect.new()
	tr.name = node_name
	tr.position = pos
	tr.size = Vector2(src_rect.size)
	tr.custom_minimum_size = Vector2(src_rect.size)
	tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	tr.stretch_mode = TextureRect.STRETCH_SCALE
	tr.texture = ImageTexture.create_from_image(crop)
	tr.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_design.add_child(tr)


func _add_marker(node_name: String, pos: Vector2, size: Vector2) -> void:
	var m := Control.new()
	m.name = node_name
	m.position = pos
	m.size = size
	m.custom_minimum_size = size
	m.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_design.add_child(m)


func _build_center_viewport() -> void:
	_map_host = Control.new()
	_map_host.name = "CenterBattlefield"
	_map_host.position = Vector2(LEFT_W, TOP_H)
	_map_host.size = MAP_VIEW
	_map_host.custom_minimum_size = MAP_VIEW
	_map_host.clip_contents = true
	_design.add_child(_map_host)

	var frame := ColorRect.new()
	frame.color = Color(0.05, 0.08, 0.1)
	frame.set_anchors_preset(PRESET_FULL_RECT)
	frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_map_host.add_child(frame)

	_map_clip = Control.new()
	_map_clip.name = "MapClip"
	_map_clip.set_anchors_preset(PRESET_FULL_RECT)
	## Reserve the bottom of the central area for status and control messages.
	_map_clip.offset_bottom = -MAP_MESSAGE_H
	_map_clip.clip_contents = true
	_map_clip.mouse_filter = Control.MOUSE_FILTER_STOP
	_map_host.add_child(_map_clip)

	_map_root = Control.new()
	_map_root.name = "MapRoot"
	_map_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_map_clip.add_child(_map_root)

	_map_tex = TextureRect.new()
	_map_tex.name = "WorldMap01"
	_map_tex.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_map_tex.stretch_mode = TextureRect.STRETCH_SCALE
	_map_tex.custom_minimum_size = MAP_FULL
	_map_tex.size = MAP_FULL
	_map_tex.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if _map_plate_tex != null:
		_map_tex.texture = _map_plate_tex
	_map_root.add_child(_map_tex)
	_build_map_tiles()

	_actors = Control.new()
	_actors.name = "BattleActors"
	_actors.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_actors.size = MAP_FULL
	_map_root.add_child(_actors)

	_map_clip.gui_input.connect(_on_map_gui_input)

	var message_bg := ColorRect.new()
	message_bg.name = "MapMessageBackground"
	message_bg.position = Vector2(0, MAIN_H - MAP_MESSAGE_H)
	message_bg.size = Vector2(CENTER_W, MAP_MESSAGE_H)
	message_bg.color = Color(0.07, 0.06, 0.05, 1.0)
	message_bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_map_host.add_child(message_bg)

	var hint := Label.new()
	hint.name = "MapControlHint"
	hint.text = "SIEGE_DRAG_TO_MOVE_THE_MAP_WHEEL"
	hint.anchor_left = 1.0
	hint.anchor_right = 1.0
	hint.anchor_top = 1.0
	hint.anchor_bottom = 1.0
	hint.offset_left = -300
	hint.offset_right = -10
	hint.offset_top = -MAP_MESSAGE_H + 2
	hint.offset_bottom = -2
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	hint.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	hint.add_theme_color_override("font_color", Color(0.95, 0.95, 0.9))
	hint.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.85))
	hint.add_theme_constant_override("outline_size", 4)
	UIStyle.apply_font(hint, 12)
	hint.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_map_host.add_child(hint)
	_build_zoom_controls()


func _build_zoom_controls() -> void:
	## Corner map zoom buttons. Wheel zoom still works; these keep the same center point.
	var panel := Control.new()
	panel.name = "ZoomControls"
	panel.anchor_left = 1.0
	panel.anchor_right = 1.0
	panel.anchor_top = 0.0
	panel.anchor_bottom = 0.0
	panel.offset_left = -118.0
	panel.offset_right = -10.0
	panel.offset_top = 10.0
	panel.offset_bottom = 118.0
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_map_host.add_child(panel)

	_zoom_in_btn = Button.new()
	_zoom_in_btn.name = "ZoomInButton"
	_zoom_in_btn.text = "SIEGE_ZOOM"
	_zoom_in_btn.position = Vector2(0, 0)
	_zoom_in_btn.size = Vector2(108, 36)
	_zoom_in_btn.focus_mode = Control.FOCUS_NONE
	_zoom_in_btn.tooltip_text = "SIEGE_ZOOM_IN"
	UIStyle.apply_button(_zoom_in_btn)
	UIStyle.apply_font(_zoom_in_btn, 14)
	_zoom_in_btn.pressed.connect(_zoom_button.bind(ZOOM_STEP))
	panel.add_child(_zoom_in_btn)

	_zoom_out_btn = Button.new()
	_zoom_out_btn.name = "ZoomOutButton"
	_zoom_out_btn.text = "SIEGE_ZOOM_2"
	_zoom_out_btn.position = Vector2(0, 40)
	_zoom_out_btn.size = Vector2(108, 36)
	_zoom_out_btn.focus_mode = Control.FOCUS_NONE
	_zoom_out_btn.tooltip_text = "SIEGE_ZOOM_OUT"
	UIStyle.apply_button(_zoom_out_btn)
	UIStyle.apply_font(_zoom_out_btn, 14)
	_zoom_out_btn.pressed.connect(_zoom_button.bind(-ZOOM_STEP))
	panel.add_child(_zoom_out_btn)

	_zoom_label = Label.new()
	_zoom_label.name = "ZoomLevelLabel"
	_zoom_label.position = Vector2(0, 80)
	_zoom_label.size = Vector2(108, 22)
	_zoom_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_zoom_label.add_theme_color_override("font_color", Color(0.95, 0.9, 0.7))
	_zoom_label.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.9))
	_zoom_label.add_theme_constant_override("outline_size", 3)
	UIStyle.apply_font(_zoom_label, 12)
	_zoom_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.add_child(_zoom_label)
	_refresh_zoom_controls()


func _zoom_button(delta: float) -> void:
	## Keep the center of the battlefield under the same plate point.
	_zoom_at(MAP_VIEW * 0.5, _zoom + delta)
	_refresh_zoom_controls()


func _refresh_zoom_controls() -> void:
	if _zoom_label != null:
		_zoom_label.text = "×%.2f" % _zoom
	if _zoom_in_btn != null:
		_zoom_in_btn.disabled = _zoom >= ZOOM_MAX - 0.001
	if _zoom_out_btn != null:
		_zoom_out_btn.disabled = _zoom <= ZOOM_MIN + 0.001


func _build_hotspots() -> void:
	_add_hotspot(Rect2(1592, 12, 44, 40), "SettingsHotspot", _open_siege_menu)
	_build_retreat_button()
	_status_toast = Label.new()
	_status_toast.position = Vector2(LEFT_W + 10, TOP_H + MAIN_H - MAP_MESSAGE_H + 2)
	_status_toast.size = Vector2(CENTER_W - 322, MAP_MESSAGE_H - 4)
	_status_toast.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_status_toast.clip_text = true
	_status_toast.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	_status_toast.add_theme_color_override("font_color", Color(1, 0.92, 0.45))
	_status_toast.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.85))
	_status_toast.add_theme_constant_override("outline_size", 3)
	UIStyle.apply_font(_status_toast, 13)
	_status_toast.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_design.add_child(_status_toast)


func _build_retreat_button() -> void:
	## Fixed button on the right of the lord policy heading, in the lord control panel.
	var panel := _design.find_child("LordControls", true, false) as Control
	if panel == null:
		return
	var b := Button.new()
	b.name = "Retreat"
	b.text = "SIEGE_LEAVE_2"
	b.tooltip_text = "SIEGE_LEAVE_SIEGE"
	b.focus_mode = Control.FOCUS_NONE
	for kind in ["normal", "hover", "pressed"]:
		var sb := StyleBoxFlat.new()
		sb.bg_color = Color(0.13, 0.085, 0.05, 1.0)
		if kind == "hover":
			sb.bg_color = sb.bg_color.lightened(0.12)
		elif kind == "pressed":
			sb.bg_color = Color(0.36, 0.25, 0.09, 1.0)
		sb.border_color = Color(0.82, 0.68, 0.32, 0.9)
		sb.set_border_width_all(2)
		sb.set_corner_radius_all(5)
		sb.content_margin_left = 4
		sb.content_margin_right = 4
		sb.content_margin_top = 0
		sb.content_margin_bottom = 0
		b.add_theme_stylebox_override(kind, sb)
	b.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	for kind in ["font_color", "font_hover_color", "font_pressed_color"]:
		b.add_theme_color_override(kind, Color(1.0, 0.62, 0.56))
	UIStyle.apply_font(b, 22)
	panel.add_child(b)
	b.position = Vector2(panel.size.x - 90.0, 82.0)
	b.size = Vector2(84.0, 34.0)
	b.pressed.connect(_open_retreat_confirmation)


func _open_retreat_confirmation() -> void:
	if (_siege_menu != null and is_instance_valid(_siege_menu)) or (_settings_overlay != null and is_instance_valid(_settings_overlay)):
		return
	_open_siege_menu()
	_retreat_confirming = true
	_build_siege_menu_content()


func _add_hotspot(rect: Rect2, node_name: String, cb: Callable) -> void:
	var btn := Button.new()
	btn.name = node_name
	btn.position = rect.position
	btn.size = rect.size
	btn.flat = true
	btn.focus_mode = Control.FOCUS_NONE
	btn.modulate = Color(1, 1, 1, 0.02)
	btn.pressed.connect(cb)
	_design.add_child(btn)


func _visible_map_size() -> Vector2:
	## How much of the map plate is visible in the center viewport at current zoom.
	return MAP_VIEW / _zoom


func _clamp_camera() -> void:
	var vis := _visible_map_size()
	var max_x := maxf(0.0, MAP_FULL.x - vis.x)
	var max_y := maxf(0.0, MAP_FULL.y - vis.y)
	_cam.x = clampf(_cam.x, 0.0, max_x)
	_cam.y = clampf(_cam.y, 0.0, max_y)


func _apply_camera() -> void:
	_clamp_camera()
	if _map_root == null or _map_tex == null:
		return
	# Zoom around top-left of viewport in plate space: scale map root, then offset.
	_map_root.scale = Vector2(_zoom, _zoom)
	_map_tex.position = Vector2.ZERO
	_map_root.position = -_cam * _zoom
	_refresh_zoom_controls()
	if _side_panels != null and _side_panels.has_method("sync_minimap_view"):
		_side_panels.sync_minimap_view()


func _get_cam() -> Vector2:
	return _cam


func _get_zoom() -> float:
	return _zoom


func _camera_center_on(plate_pos: Vector2) -> void:
	var vis := _visible_map_size()
	_cam = plate_pos - vis * 0.5
	_apply_camera()


func _frame_combat_camera() -> void:
	## Fit the selected gate lanes, including nameplate room, so later steps stay in view.
	var Zones = preload("res://scripts/ui/siege_zones.gd")
	var z: Dictionary = Zones.of(_deploy_gate)
	var union: Rect2 = z.outside
	union = union.merge(z.mouth)
	union = union.merge(z.inside)
	var pad_x := 118.0
	var pad_top := 250.0
	var pad_bot := 40.0
	var span := Vector2(union.size.x + pad_x * 2.0, union.size.y + pad_top + pad_bot)
	var fit := minf(1.0, minf(MAP_VIEW.x / maxf(span.x, 1.0), MAP_VIEW.y / maxf(span.y, 1.0)))
	_zoom = clampf(fit, ZOOM_MIN, 1.0)
	var vis := _visible_map_size()
	var origin := Vector2(union.position.x - pad_x, union.position.y - pad_top)
	_cam = origin - (vis - span) * 0.5
	_apply_camera()


func _process(delta: float) -> void:
	if _battle == null or _side_panels == null:
		return
	if _field:
		_field.commands = _side_panels.commands
		_field.buffs = _side_panels.buffs
		_field.view_rect = Rect2(_cam, Vector2(MAP_VIEW.x, MAP_VIEW.y - MAP_MESSAGE_H) / _zoom)
		_field.zoom_controls_rect = Rect2(_cam + Vector2(CENTER_W - 122.0, 6.0) / _zoom, Vector2(116.0, 110.0) / _zoom)
		var zone_lines := _map_root.get_node_or_null("SiegeZoneLines")
		if zone_lines != null:
			zone_lines.set_zoom_controls_rect(_field.zoom_controls_rect)
		_field.stagger_reserves = true
		_field.sync_frame(delta)
		_field.update_offscreen_visuals()
		var now := Time.get_ticks_usec()
		if _perf_last_usec > 0 and _field.fighting:
			_field.sample_performance(float(now - _perf_last_usec) / 1000000.0)
			_perf_last_usec = now
		else:
			_perf_last_usec = now if _field.fighting else 0
	if _prepared_breaches.size() + _breach_prepare_failed.size() < _breach_patches.size():
		_prepare_next_breach()
	if _field and _field.fighting and _battle.has_method("tick"):
		_battle.tick(delta)
		if _field.has_method("tick_def_lord"):
			_field.tick_def_lord(delta)
		if _field.has_method("tick_tower_support"):
			_field.tick_tower_support(delta)
	var outcome_before := _outcome_shown
	_check_battle_outcome()
	if _field:
		_side_panels.tick_effect_notes(delta, _field.fighters)
	_panel_elapsed += delta
	var control_state := _panel_control_state()
	if (
		_panel_elapsed >= PANEL_INTERVAL
		or control_state != _panel_state
		or outcome_before != _outcome_shown
	):
		_refresh_panels()
	if _side_panels.has_method("move_faction_dots") and _field:
		_side_panels.move_faction_dots(_field.average("atk"), _field.average("def"), _field.lord_position())
	_side_panels.set_lord_gate(_battle.lord_gate)
	if _speech:
		var speech_paused: bool = (_siege_menu != null and is_instance_valid(_siege_menu)) or (_settings_overlay != null and is_instance_valid(_settings_overlay))
		_speech.tick(delta, speech_paused)


func _panel_control_state() -> Array:
	var state: Array = [str(_battle.lord_gate), str(_battle.outcome), _battle.roster.size(), _battle.occupying_reserves.size(), _battle.defenders.get(_battle.TOWER, []).size()]
	if _field:
		state.append(bool(_field.fighting))
		state.append(_field.fighters.size())
		state.append(_field.death_revision)
	for gate in _battle.GATES:
		state.append(_battle.attackers[gate].size())
		state.append(_battle.defenders[gate].size())
		state.append(float(_battle.gate_hp.get(gate, 0.0)) <= 0.0)
		state.append(str(_side_panels.commands.get(gate, "")))
	return state


func _refresh_panels() -> void:
	_panel_input_pending = false
	if not is_inside_tree() or _battle == null or _side_panels == null:
		return
	if _field != null and _field._sync_elapsed > 0.0:
		_field.sync()
	_panel_elapsed = 0.0
	_panel_state = _panel_control_state()
	_refresh_timer_hud()
	_refresh_tower_hud()
	_refresh_troop_hud()
	_push_gate_status()
	_push_members_if_needed()
	_refresh_bottom_live()


func _input(event: InputEvent) -> void:
	## Refresh after the GUI has handled a click or key, before the next draw.
	var action := false
	if event is InputEventMouseButton:
		action = true
	elif event is InputEventKey:
		action = event.pressed
	elif event is InputEventScreenTouch:
		action = true
	if action and not _panel_input_pending:
		_panel_input_pending = true
		call_deferred("_refresh_panels")


func _use_siege_item(item_id: String) -> Dictionary:
	if _field == null or not _field.has_method("use_bag_item"):
		return {"ok": false, "reason": tr("COMMON_THE_BATTLEFIELD_ISNT_READY")}
	var result: Dictionary = _field.use_bag_item(item_id)
	_refresh_panels()
	if _speech and bool(result.get("ok", false)):
		var item: Dictionary = GameState.get_item(item_id)
		var category := str(item.get("category", ""))
		if category != "siege" and (float(item.get("heal", 0)) > 0.0 or float(item.get("heal_mp", 0)) > 0.0):
			category = "heal"
		_speech.item_used(category)
	return result


func _on_replace_member(source_id: String) -> void:
	if _battle == null or not _battle.has_method("replace_incapacitated"):
		_toast(tr("COMMON_CANT_SWAP"))
		return
	var err := str(_battle.replace_incapacitated(source_id))
	if err != "":
		_toast(err)
		return
	_member_sig = ""
	_push_members_if_needed()
	_sync_tokens()
	_refresh_bottom_live()
	_toast(str(_battle.log_line))


func _begin_combat() -> void:
	if _field == null or _field.fighting:
		return
	if _battle != null and str(_battle.outcome) != "":
		return
	if _side_panels and _side_panels.has_method("engage_all_gates"):
		_side_panels.engage_all_gates()
		_field.commands = _side_panels.commands
		_field.buffs = _side_panels.buffs
	_prepare_next_breach(true)
	_field.fighting = true
	_start_lord_bar()
	_field.stagger_reserves = true
	_perf_last_usec = 0
	_frame_combat_camera()
	if _battle != null and _battle.has_method("begin_clock"):
		_battle.begin_clock()
	if _deploy:
		_deploy.visible = false
	if _start_btn:
		_start_btn.text = "전투 중"
		_start_btn.disabled = true
	_refresh_timer_hud()
	_refresh_troop_hud()
	_toast(tr("SIEGE_OPEN_A_GATE_AND_DESTROY_THE"))
	if _speech:
		_speech.battle_started()


func _start_lord_bar() -> void:
	_field.start_lord_commands()
	if _lord_bar != null or not _field.lord_commands.has("atk"):
		return
	_lord_bar = LordBarScript.new()
	_lord_bar.setup(_field.lord_commands.atk, _aim_point, _toast)
	_lord_bar.scale = Vector2(1.2, 1.2) ## The siege page is laid out on a larger canvas, so text shrinks more.
	var room := LordBarScript.bar_size() * 1.2
	_lord_bar.position = Vector2(LEFT_W + (CENTER_W - room.x) * 0.5, TOP_H + MAIN_H - MAP_MESSAGE_H - room.y - 12.0)
	_lord_bar.z_index = 100 ## Above speech bubbles (95), below the menus (110).
	_design.add_child(_lord_bar)
	if _speech:
		_speech.bottom_pad = room.y + 22.0


func _aim_point():
	if not _map_clip.get_global_rect().has_point(_map_clip.get_global_mouse_position()):
		return null
	return _actors.get_local_mouse_position()


func _build_timer_hud() -> void:
	## Clear the baked (left-clipped) clock + digits, then draw a full stopwatch Control
	## above the bar so chrome / troop plate cannot cover it.
	_patch_top_bar_timer_digits()
	_timer_icon = TextureRect.new()
	_timer_icon.name = "SiegeTimerIcon"
	## Inset from the timer-well left/top chrome so the full rim + crown stay visible.
	_timer_icon.position = Vector2(770, 10)
	_timer_icon.size = Vector2(42, 40)
	_timer_icon.custom_minimum_size = Vector2(42, 40)
	_timer_icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_timer_icon.stretch_mode = TextureRect.STRETCH_KEEP_CENTERED
	_timer_icon.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_timer_icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_timer_icon.z_index = 31
	_timer_icon.texture = ImageTexture.create_from_image(_make_stopwatch_image(42, 40))
	_design.add_child(_timer_icon)
	_timer_label = Label.new()
	_timer_label.name = "SiegeTimerHud"
	_timer_label.position = Vector2(814, 16)
	_timer_label.size = Vector2(96, 34)
	_timer_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_timer_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_timer_label.z_index = 31
	_timer_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_timer_label.add_theme_color_override("font_color", UIStyle.GOLD_BRIGHT)
	_timer_label.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.9))
	_timer_label.add_theme_constant_override("outline_size", 3)
	UIStyle.apply_font(_timer_label, 24)
	_design.add_child(_timer_label)
	_refresh_timer_hud()


func _patch_top_bar_timer_digits() -> void:
	var bar := _design.get_node_or_null("TopInfoBar") as TextureRect
	if bar == null or bar.texture == null:
		return
	## Use the loaded texture: exported builds do not include the original PNG file.
	var img := bar.texture.get_image()
	if img == null or img.is_empty():
		return
	## Clear only the baked clock and digits, preserving the entire metal frame.
	for y in range(13, 54):
		var left := img.get_pixel(749, y)
		var right := img.get_pixel(903, y)
		for x in range(750, 903):
			var t := float(x - 749) / float(903 - 749)
			img.set_pixel(x, y, left.lerp(right, t))
	bar.texture = ImageTexture.create_from_image(img)


func _make_stopwatch_image(w: int, h: int) -> Image:
	var img := Image.create(w, h, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	## Leave a transparent margin so the full rim + short crown survive UI scale.
	_stamp_stopwatch_icon(img, Vector2(float(w) * 0.5, float(h) * 0.58), 13.0)
	return img


func _stamp_stopwatch_icon(img: Image, center: Vector2, radius: float) -> void:
	var gold := Color(0.98, 0.86, 0.28, 1.0)
	var gold_hi := Color(1.0, 0.95, 0.55, 1.0)
	var gold_lo := Color(0.72, 0.55, 0.12, 1.0)
	var face := Color(0.08, 0.07, 0.05, 1.0)
	var cx := center.x
	var cy := center.y
	var r_out := radius
	var r_in := radius - 4.0
	var r_face := radius - 5.2
	var x0 := int(floor(cx - r_out - 4.0))
	var x1 := int(ceil(cx + r_out + 4.0))
	var y0 := int(floor(cy - r_out - 6.0))
	var y1 := int(ceil(cy + r_out + 3.0))
	for y in range(maxi(0, y0), mini(img.get_height(), y1 + 1)):
		for x in range(maxi(0, x0), mini(img.get_width(), x1 + 1)):
			var dx := float(x) + 0.5 - cx
			var dy := float(y) + 0.5 - cy
			var d := sqrt(dx * dx + dy * dy)
			## Short crown — fully inside the icon rect with margin above.
			if absf(dx) <= 2.6 and dy >= -r_out - 4.5 and dy <= -r_out + 1.0:
				img.set_pixel(x, y, gold_hi if absf(dx) < 1.5 else gold)
				continue
			if absf(dx) <= 4.0 and dy >= -r_out - 5.8 and dy <= -r_out - 4.0:
				img.set_pixel(x, y, gold)
				continue
			## Side nub.
			if dx >= r_out - 1.0 and dx <= r_out + 3.2 and absf(dy + 2.8) <= 2.4:
				img.set_pixel(x, y, gold_lo)
				continue
			if d > r_out + 0.35:
				continue
			## Thick gold rim so the left arc stays visible when the HUD scales.
			if d >= r_in:
				img.set_pixel(x, y, gold_hi if dx + dy < 0.0 else gold)
				continue
			if d >= r_face:
				img.set_pixel(x, y, gold_lo)
				continue
			## Face: yellow wedge on the left half, dark on the right.
			var ang := atan2(dy, dx)
			var wedge := ang > -2.5 and ang < 1.2 and dx < 2.5
			var col := Color(0.95, 0.82, 0.2, 1.0) if wedge else face
			## Hand toward 1 o'clock.
			var hx := 0.55
			var hy := -0.75
			var proj := dx * hx + dy * hy
			var perp := absf(dx * hy - dy * hx)
			if proj > 0.0 and proj < r_face - 1.0 and perp < 1.15:
				col = gold_hi
			if d < 2.0:
				col = gold_hi
			img.set_pixel(x, y, col)


func _build_tower_hud() -> void:
	## The existing top objective panel shows the tower that must be destroyed.
	## Keeping this display outside the map leaves the battlefield clear.
	var bar := _design.get_node_or_null("TopInfoBar") as TextureRect
	if bar != null and bar.texture != null:
		var img := bar.texture.get_image()
		if img != null:
			img.fill_rect(Rect2i(950, 5, 415, 52), Color(0.082, 0.11, 0.14, 1.0))
			## Remove the baked help button and its shadow; the settings gear starts further right.
			for y in range(7, 62):
				var left := img.get_pixel(1514, y)
				var right := img.get_pixel(1574, y)
				for x in range(1515, 1574):
					var t := float(x - 1514) / float(1574 - 1514)
					img.set_pixel(x, y, left.lerp(right, t))
			bar.texture = ImageTexture.create_from_image(img)

	var hud := Control.new()
	hud.name = "TowerHealthHud"
	hud.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hud.z_index = 31
	_design.add_child(hud)

	var title := Label.new()
	title.text = "SIEGE_CENTRAL_TOWER_HP"
	title.position = Vector2(956, 6)
	title.size = Vector2(190, 29)
	title.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	title.mouse_filter = Control.MOUSE_FILTER_IGNORE
	title.add_theme_color_override("font_color", UIStyle.TEXT)
	UIStyle.apply_font(title, 20)
	hud.add_child(title)

	_tower_hud_value = Label.new()
	_tower_hud_value.name = "TowerHealthValue"
	_tower_hud_value.position = Vector2(1150, 6)
	_tower_hud_value.size = Vector2(206, 29)
	_tower_hud_value.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_tower_hud_value.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_tower_hud_value.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_tower_hud_value.add_theme_color_override("font_color", UIStyle.TEXT)
	UIStyle.apply_font(_tower_hud_value, 20)
	hud.add_child(_tower_hud_value)

	var bg := ColorRect.new()
	bg.position = TOWER_HUD_BAR.position
	bg.size = TOWER_HUD_BAR.size
	bg.color = Color(0.03, 0.04, 0.06, 1.0)
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hud.add_child(bg)

	_tower_hud_fill = ColorRect.new()
	_tower_hud_fill.name = "TowerHealthFill"
	_tower_hud_fill.position = TOWER_HUD_BAR.position
	_tower_hud_fill.size = TOWER_HUD_BAR.size
	_tower_hud_fill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hud.add_child(_tower_hud_fill)
	_refresh_tower_hud()


func _refresh_tower_hud() -> void:
	if _battle == null or _tower_hud_value == null or _tower_hud_fill == null:
		return
	var hp := float(_battle.tower_hp)
	var mx := float(_battle.TOWER_HP_MAX)
	var ratio := 0.0 if mx <= 0.0 else clampf(hp / mx, 0.0, 1.0)
	_tower_hud_value.text = "%d / %d" % [int(round(hp)), int(round(mx))]
	_tower_hud_fill.size = Vector2(TOWER_HUD_BAR.size.x * ratio, TOWER_HUD_BAR.size.y)
	_tower_hud_fill.color = Color(0.72, 0.84, 0.95, 1.0) if ratio > 0.35 else UIStyle.DANGER


func _build_troop_hud() -> void:
	## Remove only the baked numbers, preserving the faction icons, names and borders.
	var bar := _design.get_node_or_null("TopInfoBar") as TextureRect
	if bar != null and bar.texture != null:
		var img := bar.texture.get_image()
		if img != null:
			for rect in [ATTACKER_COUNT_RECT, DEFENDER_COUNT_RECT]:
				var r: Rect2i = rect
				for y in range(r.position.y, r.end.y):
					var left := img.get_pixel(r.position.x - 1, y)
					var right := img.get_pixel(r.end.x, y)
					for x in range(r.position.x, r.end.x):
						var t := float(x - r.position.x + 1) / float(r.size.x + 1)
						img.set_pixel(x, y, left.lerp(right, t))
			bar.texture = ImageTexture.create_from_image(img)

	_attacker_count_label = _make_troop_count_label(
		"AttackerCountHud", Rect2(413, 17, 79, 30), Color8(190, 244, 248),
		tr("SIEGE_ATTACKERS_ALIVE_ON_THE_FIELD_TOTAL")
	)
	_defender_count_label = _make_troop_count_label(
		"DefenderCountHud", Rect2(625, 17, 80, 30), Color8(250, 220, 196),
		tr("SIEGE_DEFENDERS_ALIVE_ON_THE_FIELD_TOTAL")
	)
	_refresh_troop_hud()


func _make_troop_count_label(node_name: String, rect: Rect2, color: Color, tip: String) -> Label:
	var lab := Label.new()
	lab.name = node_name
	lab.position = rect.position
	lab.size = rect.size
	lab.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	lab.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	lab.z_index = 31
	lab.mouse_filter = Control.MOUSE_FILTER_PASS
	lab.tooltip_text = tip
	lab.add_theme_color_override("font_color", color)
	UIStyle.apply_font(lab, 22)
	if UIStyle.ui_font_bold != null:
		lab.add_theme_font_override("font", UIStyle.ui_font_bold)
	_design.add_child(lab)
	return lab


func _troop_unit_alive(uid: String, unit: Dictionary) -> bool:
	if unit.is_empty() or float(unit.get("hp", 1.0)) <= 0.0:
		return false
	if _field != null:
		var fighter = _field.fighters.get(uid)
		if fighter != null and is_instance_valid(fighter):
			return not bool(fighter.is_dead) and float(fighter.hp) > 0.0
	return true


func _count_troop_units(groups: Dictionary, attacking: bool) -> int:
	var seen: Dictionary = {}
	var count := 0
	for units in groups.values():
		for u in units:
			var uid := str(u.get("uid", ""))
			if seen.has(uid) or bool(u.get("summon", false)):
				continue
			seen[uid] = true
			if attacking and _battle.is_incapacitated(str(u.get("source_id", ""))):
				continue
			if _troop_unit_alive(uid, u):
				count += 1
	return count


func _refresh_troop_hud() -> void:
	if _battle == null or _attacker_count_label == null or _defender_count_label == null:
		return
	var atk := _count_troop_units(_battle.attackers, true)
	var def := _count_troop_units(_battle.defenders, false)
	if _troop_unit_alive("lord", _battle.lord):
		atk += 1
	if _troop_unit_alive("def_lord", _battle.def_lord):
		def += 1
	var atk_counts := Vector2i(atk, atk + int(_battle.reserve_count()))
	var def_counts := Vector2i(def, def + _battle.occupying_reserves.size())
	if atk_counts != _attacker_counts:
		_attacker_counts = atk_counts
		_set_troop_count(_attacker_count_label, atk_counts)
	if def_counts != _defender_counts:
		_defender_counts = def_counts
		_set_troop_count(_defender_count_label, def_counts)


func _set_troop_count(lab: Label, counts: Vector2i) -> void:
	var text := "%d / %d" % [counts.x, counts.y]
	var font := lab.get_theme_font("font")
	var font_size := 22
	if font != null:
		while font_size > 12 and font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x > lab.size.x:
			font_size -= 1
		## Very large rosters still need to fit inside the existing faction panel.
		if font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x > lab.size.x:
			text = "%d/%d" % [counts.x, counts.y]
	if lab.get_theme_font_size("font_size") != font_size:
		lab.add_theme_font_size_override("font_size", font_size)
	lab.text = text


func _refresh_timer_hud() -> void:
	if _timer_label == null or _battle == null:
		return
	## Always show MM:SS on the chrome timer slot. Before start it stays at 10:00.
	var text := "10:00"
	if str(_battle.outcome) != "" or bool(_battle.started):
		text = _battle.time_text()
	_timer_label.text = text
	var color: Color = UIStyle.GOLD_BRIGHT
	if str(_battle.outcome) == "lose":
		color = UIStyle.DANGER
	elif str(_battle.outcome) == "win":
		color = UIStyle.OK
	elif bool(_battle.started) and _battle.remaining_sec() <= 60.0:
		color = UIStyle.DANGER
	## Setting the same color again would still restyle the label.
	if not _timer_label.has_theme_color_override("font_color") or _timer_label.get_theme_color("font_color") != color:
		_timer_label.add_theme_color_override("font_color", color)


func _check_battle_outcome() -> void:
	if _outcome_shown or _battle == null:
		return
	var kind := str(_battle.outcome)
	if kind == "":
		return
	_outcome_shown = true
	if _field:
		_field.sync()
		_field.fighting = false
	if _start_btn:
		_start_btn.text = "COMMON_VICTORY" if kind == "win" else "COMMON_DEFEAT"
		_start_btn.disabled = true
	_refresh_timer_hud()
	_refresh_tower_hud()
	_refresh_troop_hud()
	if kind == "lose":
		_apply_siege_defeat_injuries()
	elif kind == "win":
		_apply_siege_victory_occupation()
	_toast(str(_battle.outcome_reason))
	if _speech:
		_speech.battle_ended(kind)
	if _end_dialog:
		_end_dialog.dialog_text = str(_battle.outcome_reason)
		_end_dialog.popup_centered()


func _apply_siege_defeat_injuries() -> void:
	## On siege lose: lord (if fallen) + every 빈사 guild member need infirmary care.
	if _battle == null or GameState == null:
		return
	var ids: Array = []
	if _battle.has_method("is_lord_dead") and bool(_battle.is_lord_dead()):
		var lord_id := str(_battle.lord.get("id", ""))
		if lord_id != "":
			ids.append(lord_id)
	if typeof(_battle.incapacitated) == TYPE_DICTIONARY:
		for sid in _battle.incapacitated.keys():
			var s := str(sid)
			if s != "" and s != "lord" and s != "enemy_lord":
				ids.append(s)
	## Anyone still listed at 0 HP on the field also counts as 빈사.
	for gate in _battle.GATES:
		for u in _battle.attackers[gate]:
			if float(u.get("hp", 0)) > 0.0:
				continue
			var sid2 := str(u.get("source_id", u.get("id", "")))
			if sid2 != "" and sid2 != "lord" and sid2 != "enemy_lord":
				ids.append(sid2)
	var n: int = GameState.mark_members_injured(ids, tr("SIEGE_SIEGE_DEFEAT"))
	if n > 0:
		_toast(tr("COMMON_INJURED_TREAT_THEM_AT_THE_INFIRMARY") % n)


func _apply_siege_victory_occupation() -> void:
	## Winning the gate siege claims the castle for the player guild.
	if _battle == null or GameState == null:
		return
	var cid := str(_battle.castle_id)
	if cid == "":
		cid = str(get_tree().root.get_meta("siege_castle_id", ""))
	if cid == "":
		return
	if GameState.has_method("capture_castle"):
		GameState.capture_castle(cid)
	else:
		GameState.set_castle_owner(cid, "player")


func _load_siege_display() -> void:
	if _field == null:
		return
	var cfg := ConfigFile.new()
	if cfg.load(SIEGE_DISPLAY_CONFIG) != OK:
		return
	var names := bool(cfg.get_value("display", "nameplates", true))
	var health := bool(cfg.get_value("display", "hp_bars", true))
	if not names or not health:
		_field.set_overhead_display(names, health)
	_field.set_performance_mode(str(cfg.get_value("display", "performance_mode", "auto")))
	if _speech:
		_speech.set_enabled(bool(cfg.get_value("display", "speech_bubbles", true)))


func _set_siege_display(names: bool, health: bool) -> void:
	if _field == null:
		return
	_field.set_overhead_display(names, health)
	_save_siege_display()


func _save_siege_display() -> void:
	var cfg := ConfigFile.new()
	cfg.load(SIEGE_DISPLAY_CONFIG)
	cfg.set_value("display", "nameplates", bool(_field.show_nameplates))
	cfg.set_value("display", "hp_bars", bool(_field.show_hp_bars))
	cfg.set_value("display", "performance_mode", str(_field.performance_mode))
	if _speech:
		cfg.set_value("display", "speech_bubbles", bool(_speech.enabled))
	var err := cfg.save(SIEGE_DISPLAY_CONFIG)
	if err != OK:
		push_warning("Could not save siege display settings: %s" % error_string(err))


func _on_speech_choice(shown: bool) -> void:
	if _speech == null:
		return
	_speech.set_enabled(shown)
	_save_siege_display()
	call_deferred("_build_siege_menu_content")


func _on_performance_choice(mode: String) -> void:
	if _field == null:
		return
	_field.set_performance_mode(mode)
	_save_siege_display()
	call_deferred("_build_siege_menu_content")


func _add_performance_row(box: VBoxContainer) -> void:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 14)
	box.add_child(row)
	var lab := UIStyle.label("SIEGE_PERFORMANCE_MODE", 28, UIStyle.TEXT)
	lab.custom_minimum_size = Vector2(200, 64)
	lab.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	row.add_child(lab)
	for option in [["auto", "SIEGE_AUTO"], ["on", "SIEGE_ON"], ["off", "SIEGE_OFF"]]:
		var mode := str(option[0])
		var b := _siege_menu_button(str(option[1]), "Performance_" + mode, _on_performance_choice.bind(mode))
		b.toggle_mode = true
		var selected_mode: bool = str(_field.performance_mode) == mode
		b.button_pressed = selected_mode
		if selected_mode:
			var selected := UIStyle.button_pressed()
			selected.bg_color = Color(0.43, 0.31, 0.12, 1.0)
			selected.border_color = UIStyle.GOLD_BRIGHT
			selected.set_border_width_all(3)
			b.add_theme_stylebox_override("normal", selected)
			b.add_theme_stylebox_override("hover", selected)
			b.add_theme_stylebox_override("pressed", selected)
			b.add_theme_color_override("font_color", UIStyle.GOLD_BRIGHT)
		row.add_child(b)


func _pause_for_settings() -> void:
	if (_siege_menu != null and is_instance_valid(_siege_menu)) or (_settings_overlay != null and is_instance_valid(_settings_overlay)):
		return
	_settings_saved_fighting = _field != null and bool(_field.fighting)
	if _field:
		_field.fighting = false
	if _battle:
		_battle.clock_paused = true


func _open_siege_menu() -> void:
	if _siege_menu != null and is_instance_valid(_siege_menu):
		return
	if _settings_overlay != null and is_instance_valid(_settings_overlay):
		return
	_pause_for_settings()
	_siege_menu = Control.new()
	_siege_menu.name = "SiegeSettingsMenu"
	_siege_menu.z_as_relative = false
	_siege_menu.z_index = 110
	_siege_menu.mouse_filter = Control.MOUSE_FILTER_STOP
	_siege_menu.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	_design.add_child(_siege_menu)
	var shade := ColorRect.new()
	shade.color = Color(0, 0, 0, 0.62)
	shade.mouse_filter = Control.MOUSE_FILTER_STOP
	shade.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	_siege_menu.add_child(shade)
	var center := CenterContainer.new()
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	center.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	_siege_menu.add_child(center)
	_siege_menu_panel = PanelContainer.new()
	_siege_menu_panel.name = "MenuPanel"
	_siege_menu_panel.custom_minimum_size = Vector2(760, 0)
	var style := UIStyle.panel_style(true)
	style.bg_color = Color(0.10, 0.11, 0.16, 1.0)
	style.content_margin_left = 36
	style.content_margin_right = 36
	style.content_margin_top = 28
	style.content_margin_bottom = 28
	_siege_menu_panel.add_theme_stylebox_override("panel", style)
	center.add_child(_siege_menu_panel)
	_retreat_confirming = false
	_build_siege_menu_content()


func _siege_menu_button(text: String, node_name: String, callback: Callable) -> Button:
	var b := Button.new()
	b.name = node_name
	b.text = text
	b.focus_mode = Control.FOCUS_NONE
	UIStyle.apply_button(b)
	UIStyle.apply_font(b, 26)
	b.custom_minimum_size = Vector2(180, 64)
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b.pressed.connect(callback)
	return b


func _build_siege_menu_content() -> void:
	if _siege_menu_panel == null or not is_instance_valid(_siege_menu_panel):
		return
	for child in _siege_menu_panel.get_children():
		_siege_menu_panel.remove_child(child)
		child.queue_free()
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 22)
	_siege_menu_panel.add_child(box)
	var title := UIStyle.label("SIEGE_LEAVE_SIEGE" if _retreat_confirming else "SIEGE_SIEGE_SETTINGS", 36, UIStyle.GOLD_BRIGHT)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(title)

	if _retreat_confirming:
		var message := tr("SIEGE_LEAVING_THE_SIEGE_COUNTS_AS_A")
		if _battle != null and str(_battle.outcome) != "":
			message = tr("SIEGE_CLOSE_THE_SIEGE_SCREEN_AND_RETURN")
		elif _battle != null and not bool(_battle.started):
			message = tr("SIEGE_THE_BATTLE_HASNT_STARTED_YET_YOU")
		var info := UIStyle.label(message, 26, UIStyle.TEXT)
		info.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		info.custom_minimum_size = Vector2(0, 110)
		info.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		box.add_child(info)
		var actions := HBoxContainer.new()
		actions.add_theme_constant_override("separation", 18)
		box.add_child(actions)
		actions.add_child(_siege_menu_button("COMMON_CANCEL", "RetreatCancel", _set_retreat_confirmation.bind(false)))
		var confirm := _siege_menu_button("SIEGE_LEAVE", "RetreatConfirm", _confirm_retreat)
		confirm.add_theme_color_override("font_color", Color(1.0, 0.62, 0.56))
		actions.add_child(confirm)
		return

	_add_display_row(box, "SIEGE_NAME_TAGS", "Nameplates", bool(_field.show_nameplates), true)
	_add_display_row(box, "SIEGE_HP_BARS", "HpBars", bool(_field.show_hp_bars), false)
	if _speech:
		var speech_row := HBoxContainer.new()
		speech_row.add_theme_constant_override("separation", 14)
		box.add_child(speech_row)
		var speech_label := UIStyle.label("SIEGE_SPEECH_BUBBLES", 28, UIStyle.TEXT)
		speech_label.custom_minimum_size = Vector2(200, 64)
		speech_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		speech_row.add_child(speech_label)
		for value in [true, false]:
			var shown: bool = value
			var b := _siege_menu_button("SIEGE_SHOW" if shown else "SIEGE_HIDE", "Speech" + ("Show" if shown else "Hide"), _on_speech_choice.bind(shown))
			b.toggle_mode = true
			b.button_pressed = bool(_speech.enabled) == shown
			if b.button_pressed:
				var selected := UIStyle.button_pressed()
				selected.bg_color = Color(0.43, 0.31, 0.12, 1.0)
				selected.border_color = UIStyle.GOLD_BRIGHT
				selected.set_border_width_all(3)
				b.add_theme_stylebox_override("normal", selected)
				b.add_theme_stylebox_override("hover", selected)
				b.add_theme_stylebox_override("pressed", selected)
				b.add_theme_color_override("font_color", UIStyle.GOLD_BRIGHT)
			speech_row.add_child(b)
	_add_performance_row(box)
	var hint := UIStyle.label("SIEGE_PERFORMANCE_MODE_CUTS_DAMAGE_NUMBERS_AND", 21, UIStyle.TEXT_DIM)
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(hint)
	box.add_child(HSeparator.new())
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 18)
	box.add_child(row)
	row.add_child(_siege_menu_button("SIEGE_GENERAL_SETTINGS", "GeneralSettings", _open_settings))
	box.add_child(_siege_menu_button("COMMON_CLOSE", "CloseMenu", _close_siege_menu))


func _add_display_row(box: VBoxContainer, text: String, key: String, enabled: bool, is_name: bool) -> void:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 14)
	box.add_child(row)
	var lab := UIStyle.label(text, 28, UIStyle.TEXT)
	lab.custom_minimum_size = Vector2(200, 64)
	lab.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	row.add_child(lab)
	for value in [true, false]:
		var shown: bool = value
		var b := _siege_menu_button("SIEGE_SHOW" if shown else "SIEGE_HIDE", key + ("Show" if shown else "Hide"), _on_display_choice.bind(is_name, shown))
		b.toggle_mode = true
		b.button_pressed = shown == enabled
		if shown == enabled:
			var selected := UIStyle.button_pressed()
			selected.bg_color = Color(0.43, 0.31, 0.12, 1.0)
			selected.border_color = UIStyle.GOLD_BRIGHT
			selected.set_border_width_all(3)
			b.add_theme_stylebox_override("normal", selected)
			b.add_theme_stylebox_override("hover", selected)
			b.add_theme_stylebox_override("pressed", selected)
			b.add_theme_color_override("font_color", UIStyle.GOLD_BRIGHT)
		row.add_child(b)


func _on_display_choice(is_name: bool, shown: bool) -> void:
	if _field == null:
		return
	var names: bool = shown if is_name else bool(_field.show_nameplates)
	var health: bool = bool(_field.show_hp_bars) if is_name else shown
	_set_siege_display(names, health)
	## Rebuild after the button finishes emitting its signal.
	call_deferred("_build_siege_menu_content")


func _set_retreat_confirmation(confirming: bool) -> void:
	_retreat_confirming = confirming
	call_deferred("_build_siege_menu_content")


func _confirm_retreat() -> void:
	if _battle == null:
		return
	if str(_battle.outcome) == "" and bool(_battle.started):
		_battle._set_outcome("lose", tr("SIEGE_YOU_LEFT_THE_SIEGE"))
		_outcome_shown = true
		if _field:
			_field.fighting = false
		_apply_siege_defeat_injuries()
	elif str(_battle.outcome) != "" and not _outcome_shown:
		_check_battle_outcome()
	if _field:
		_field.fighting = false
	_leave_to_map()


func _close_siege_menu() -> void:
	if _siege_menu != null and is_instance_valid(_siege_menu):
		_siege_menu.queue_free()
	_siege_menu = null
	_siege_menu_panel = null
	_retreat_confirming = false
	_resume_after_settings()


func _open_settings() -> void:
	## Overlay settings on the live siege so Back restores the in-progress battle.
	if _settings_overlay != null and is_instance_valid(_settings_overlay):
		return
	_pause_for_settings()
	get_tree().root.set_meta("settings_from_title", false)
	get_tree().root.set_meta("settings_return", "siege")
	var packed := load("res://scenes/title/settings.tscn") as PackedScene
	if packed == null:
		_toast(tr("SIEGE_COULDNT_OPEN_SETTINGS"))
		_resume_after_settings()
		return
	_settings_overlay = packed.instantiate() as Control
	_settings_overlay.set_meta("settings_as_overlay", true)
	_settings_overlay.z_index = 120
	_settings_overlay.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	add_child(_settings_overlay)
	if _siege_menu != null and is_instance_valid(_siege_menu):
		_siege_menu.visible = false


## The battle keeps its state, so the texts are swapped in place.
func _notification(what: int) -> void:
	if what == NOTIFICATION_TRANSLATION_CHANGED and _battle != null:
		_retranslate.call_deferred()


func _retranslate() -> void:
	for c in get_children():
		if c != _settings_overlay:
			I18n.retext(c)
	## Texts built from parts are made again. An old status message is dropped.
	_status_toast.text = ""
	_member_sig = ""
	_side_panels.retranslate()
	if _side_panels.member_gate != "":
		_side_panels.set_member_gate(_side_panels.member_gate)
	var zone_lines := _map_root.get_node_or_null("SiegeZoneLines")
	if zone_lines != null:
		zone_lines.queue_redraw()


func close_settings_overlay() -> void:
	if _settings_overlay != null and is_instance_valid(_settings_overlay):
		_settings_overlay.queue_free()
	_settings_overlay = null
	get_tree().root.set_meta("settings_return", "")
	if _siege_menu != null and is_instance_valid(_siege_menu):
		_siege_menu.visible = true
		return
	_resume_after_settings()


func _resume_after_settings() -> void:
	if _battle != null and str(_battle.outcome) == "" and bool(_battle.started):
		_battle.clock_paused = false
	if _field != null and _settings_saved_fighting and _battle != null and str(_battle.outcome) == "":
		_field.fighting = true
	_settings_saved_fighting = false


func _open_deploy() -> void:
	if _deploy and _battle:
		_design.move_child(_deploy, -1)
		if _deploy.has_method("set_gate"):
			_deploy.call("set_gate", _deploy_gate)
		elif "_gate" in _deploy:
			_deploy.set("_gate", _deploy_gate)
		_deploy.open(_battle)
		_toast(tr("SIEGE_PICK_A_GATE_AND_PLACE_UP"))


## Bar behind the bottom controls. Every control in it has the same height and gap.
func _build_bottom_bar() -> void:
	var bar := Panel.new()
	bar.name = "BottomReserveBar"
	bar.position = Vector2(0, TOP_H + MAIN_H)
	bar.size = Vector2(DESIGN.x, BOTTOM_H)
	bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var back := StyleBoxFlat.new()
	back.bg_color = Color(0.043, 0.059, 0.082)
	back.border_color = Color(UIStyle.GOLD, 0.75)
	back.border_width_top = 2
	bar.add_theme_stylebox_override("panel", back)
	_design.add_child(bar)


func _build_bottom_live() -> void:
	## Reserves under the left panel, then gate choice, jobs at that gate, start and deploy.
	_bottom_box(BAR_RESERVE)
	_bottom_icon("reserve", BAR_RESERVE, 14.0, 42.0)
	_bottom_text("SIEGE_BAR_RESERVES", Rect2(BAR_RESERVE.position.x + 68, BAR_Y, 130, BAR_H), 20)
	_bottom_reserve = _bottom_text("0 / 50", Rect2(BAR_RESERVE.end.x - 122, BAR_Y, 108, BAR_H), 22, UIStyle.GOLD_BRIGHT)
	_bottom_reserve.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT

	_bottom_box(BAR_ZONE)
	_bottom_text("SIEGE_BAR_DEPLOY_ZONE", Rect2(BAR_ZONE.position.x + 12, BAR_Y, 112, BAR_H), 17)
	_bottom_gate = OptionButton.new()
	_bottom_gate.name = "BottomGateSelect"
	_bottom_gate.focus_mode = Control.FOCUS_NONE
	for g in ["서문", "중문", "동문"]:
		_bottom_gate.add_item(ZonesForMembers.name_key(g))
	_bottom_gate.selected = 0
	_style_bottom_option(_bottom_gate)
	_bottom_gate.item_selected.connect(_on_bottom_gate_selected)
	_design.add_child(_bottom_gate)
	_bottom_gate.position = Vector2(BAR_ZONE.end.x - 135, BAR_Y + 7)
	_bottom_gate.size = Vector2(128, BAR_H - 14)

	_bottom_jobs = {}
	var jobs := ["tank", "dps", "healer", "mage"]
	for i in jobs.size():
		var box := Rect2(BAR_JOBS_X + i * (BAR_JOB_W + BAR_GAP), BAR_Y, BAR_JOB_W, BAR_H)
		_bottom_box(box)
		_bottom_icon(jobs[i], box, 8.0, 32.0)
		_bottom_text(JOB_KEYS[jobs[i]], Rect2(box.position.x + 45, BAR_Y, 58, BAR_H), 17)
		_bottom_jobs[jobs[i]] = _bottom_count(Rect2(box.end.x - 34, BAR_Y + 11, 28, 30))

	_start_btn = _bottom_button("StartBattleButton", "COMMON_START_BATTLE", BAR_START, _begin_combat)
	var deploy := _bottom_button("DeployButton", "", BAR_DEPLOY, _open_deploy)
	_paint_deploy_button(deploy)
	_refresh_bottom_live()


func _bottom_box(rect: Rect2) -> void:
	var box := Panel.new()
	box.position = rect.position
	box.size = rect.size
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var look := StyleBoxFlat.new()
	look.bg_color = Color(0.078, 0.106, 0.145)
	look.border_color = Color(0.55, 0.6, 0.7, 0.45)
	look.set_border_width_all(1)
	look.set_corner_radius_all(6)
	box.add_theme_stylebox_override("panel", look)
	_design.add_child(box)


func _bottom_icon(id: String, box: Rect2, inset: float, side: float) -> void:
	var icon := TextureRect.new()
	icon.texture = load(BAR_ICON % id)
	icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	icon.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_design.add_child(icon)
	icon.position = box.position + Vector2(inset, (box.size.y - side) * 0.5)
	icon.size = Vector2(side, side)


func _bottom_text(text: String, rect: Rect2, font_size: int, color: Color = UIStyle.TEXT) -> Label:
	var lab := UIStyle.label(text, font_size, color)
	## Thin Korean strokes drop out when a phone shrinks the bar.
	lab.add_theme_font_override("font", UIStyle.ui_font_bold)
	lab.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	lab.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_design.add_child(lab)
	lab.position = rect.position
	lab.size = rect.size
	return lab


func _bottom_count(rect: Rect2) -> Label:
	var holder := Control.new()
	holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_design.add_child(holder)
	holder.position = rect.position
	holder.size = rect.size
	var lab := UIStyle.number_label("0", 20, UIStyle.TEXT)
	lab.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	lab.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lab.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	lab.mouse_filter = Control.MOUSE_FILTER_IGNORE
	holder.add_child(lab)
	lab.set_meta("digit_holder", holder)
	return lab


func _bottom_button(node_name: String, text: String, rect: Rect2, cb: Callable) -> Button:
	var b := Button.new()
	b.name = node_name
	b.text = text
	b.focus_mode = Control.FOCUS_NONE
	UIStyle.apply_button(b)
	UIStyle.apply_font(b, 20)
	b.pressed.connect(cb)
	_design.add_child(b)
	b.position = rect.position
	b.size = rect.size
	return b


## Gold, as on the painted layout: the first thing to press before the battle.
func _paint_deploy_button(b: Button) -> void:
	for state in ["normal", "hover", "pressed"]:
		var look := UIStyle.button_normal()
		look.bg_color = {"normal": Color(0.93, 0.70, 0.17), "hover": Color(1.0, 0.82, 0.32), "pressed": Color(0.78, 0.56, 0.12)}[state]
		look.border_color = Color(1.0, 0.90, 0.55)
		b.add_theme_stylebox_override(state, look)
	## A button pins its own icon to the edge, so icon and text are centred as one group.
	var ink := Color(0.13, 0.09, 0.03)
	var middle := CenterContainer.new()
	middle.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	middle.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.add_child(middle)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	middle.add_child(row)
	var icon := TextureRect.new()
	icon.texture = load(BAR_ICON % "reserve")
	icon.custom_minimum_size = Vector2(34, 34)
	icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	icon.modulate = ink
	icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(icon)
	var text := UIStyle.label("SIEGE_BAR_DEPLOY", 20, ink)
	text.add_theme_font_override("font", UIStyle.ui_font_bold)
	text.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(text)


func _style_bottom_option(opt: OptionButton) -> void:
	for state in ["normal", "hover", "pressed"]:
		var sb := StyleBoxFlat.new()
		sb.bg_color = Color(0.043, 0.059, 0.082) if state == "normal" else Color(0.12, 0.17, 0.23)
		sb.border_color = Color(0.55, 0.6, 0.7, 0.7) if state == "normal" else UIStyle.GOLD_BRIGHT
		sb.set_border_width_all(1)
		sb.set_corner_radius_all(4)
		sb.content_margin_left = 10
		sb.content_margin_right = 6
		opt.add_theme_stylebox_override(state, sb)
	opt.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	opt.add_theme_color_override("font_color", Color(0.7, 0.88, 1.0))
	opt.add_theme_color_override("font_hover_color", Color(0.85, 0.94, 1.0))
	UIStyle.apply_font(opt, 17)


func _on_bottom_gate_selected(idx: int) -> void:
	if idx < 0 or idx >= _bottom_gate.item_count:
		return
	_deploy_gate = ["서문", "중문", "동문"][idx]
	_refresh_bottom_live()
	if _battle != null and _battle.ANCHOR.has(_deploy_gate):
		_camera_center_on(_battle.ANCHOR[_deploy_gate])
		_toast(tr("SIEGE_DEPLOY_ZONE") % I18n.a(ZonesForMembers.display_name(_deploy_gate)))


func _refresh_bottom_live() -> void:
	if _battle == null:
		return
	if _bottom_reserve != null:
		_bottom_reserve.text = "%d / %d" % [_battle.reserve_count(), _battle.force_cap()]
	if _bottom_gate != null:
		var want := ZonesForMembers.name_key(_deploy_gate)
		for i in range(_bottom_gate.item_count):
			if _bottom_gate.get_item_text(i) == want and _bottom_gate.selected != i:
				_bottom_gate.select(i)
				break
	var counts: Dictionary = _battle.job_deployed_counts(_deploy_gate)
	if _bottom_jobs.has("tank"):
		_bottom_jobs["tank"].text = str(int(counts.get("tank", 0)))
	if _bottom_jobs.has("dps"):
		_bottom_jobs["dps"].text = str(int(counts.get("dps", 0)))
	if _bottom_jobs.has("healer"):
		_bottom_jobs["healer"].text = str(int(counts.get("healer", 0)))
	if _bottom_jobs.has("mage"):
		_bottom_jobs["mage"].text = str(int(counts.get("mage", 0)))


func _move_lord(gate: String) -> void:
	if _battle == null:
		return
	var tower := str(_battle.TOWER) if "TOWER" in _battle else "탑"
	if gate == tower:
		if _battle.has_method("any_gate_breached") and not bool(_battle.any_gate_breached()):
			_toast(tr("SIEGE_YOU_CAN_GO_TO_THE_CENTRAL"))
			return
	elif not _battle.ANCHOR.has(gate):
		return
	var previous_gate := str(_battle.lord_gate)
	_battle.lord_gate = gate
	if _side_panels:
		_side_panels.set_lord_gate(gate)
	if _field:
		_field.teleport_lord(gate)
	var focus: Vector2 = _battle.ANCHOR[gate] if _battle.ANCHOR.has(gate) else Vector2(2154, 1446)
	_camera_center_on(focus)
	_toast(tr("SIEGE_LORD_APPEARS_AT") % I18n.a([str(_battle.lord.get("name", tr("COMMON_LORD_2"))), ZonesForMembers.display_name(gate)]))
	_refresh_panels()
	if _speech:
		_speech.lord_moved(previous_gate)


func _set_lord_policy(policy: String) -> bool:
	var previous := str(_field.lord_policy) if _field != null else ""
	if _field == null or not _field.set_lord_policy(policy):
		return false
	_refresh_panels()
	if _speech and previous != policy:
		_speech.lord_policy_changed(policy)
	return true


func _push_gate_status() -> void:
	var live := {}
	var atk_cp := 0
	var def_cp := 0
	for gate in _battle.GATES:
		var cmd := str(_side_panels.commands.get(gate, "방어"))
		var totals := {"atk_hp": 0.0, "atk_max": 0.0, "def_hp": 0.0, "def_max": 0.0, "atk_n": 0, "def_n": 0}
		if _field and _field.has_method("hp_totals"):
			totals = _field.hp_totals(gate)
		live[gate] = {
			"atk": int(totals.get("atk_n", _battle.attackers[gate].size())),
			"def": int(totals.get("def_n", _battle.living_count(_battle.defenders[gate]))),
			"state": _battle.gate_state(gate, cmd),
			"atk_hp": float(totals.get("atk_hp", 0.0)),
			"atk_max": float(totals.get("atk_max", 0.0)),
			"def_hp": float(totals.get("def_hp", 0.0)),
			"def_max": float(totals.get("def_max", 0.0)),
			"gate_hp": float(_battle.gate_hp.get(gate, 0.0)),
			"gate_max": float(_battle.GATE_HP_MAX),
		}
		for u in _battle.attackers[gate]:
			if float(u.get("hp", 0)) > 0.0:
				atk_cp += int(u.get("cp", 0))
		for u in _battle.defenders[gate]:
			if float(u.get("hp", 0)) > 0.0:
				def_cp += int(u.get("cp", 0))
	var tower_totals := {"atk_hp": 0.0, "atk_max": 0.0, "def_hp": 0.0, "def_max": 0.0, "atk_n": 0, "def_n": 0}
	if _field and _field.has_method("hp_totals"):
		tower_totals = _field.hp_totals(str(_battle.TOWER))
	var tower_hp := float(_battle.tower_hp)
	var tower_state := "파괴" if tower_hp <= 0.0 else ("교전" if int(tower_totals.get("atk_n", 0)) > 0 else "정상")
	live[str(_battle.TOWER)] = {
		"atk": int(tower_totals.get("atk_n", 0)),
		"def": int(tower_totals.get("def_n", _battle.living_count(_battle.defenders.get(_battle.TOWER, [])))),
		"state": tower_state,
		"atk_hp": float(tower_totals.get("atk_hp", 0.0)),
		"atk_max": float(tower_totals.get("atk_max", 0.0)),
		"def_hp": float(tower_totals.get("def_hp", 0.0)),
		"def_max": float(tower_totals.get("def_max", 0.0)),
		"gate_hp": tower_hp,
		"gate_max": float(_battle.TOWER_HP_MAX),
	}
	for u in _battle.defenders.get(_battle.TOWER, []):
		if float(u.get("hp", 0)) > 0.0:
			def_cp += int(u.get("cp", 0))
	## Before anyone is deployed, show full guild CP from roster.
	if atk_cp <= 0 and _battle.has_method("_cp_of"):
		for m in _battle.roster:
			atk_cp += int(_battle._cp_of(m))
	_side_panels.apply_live_gates(live)
	if _side_panels.has_method("apply_faction_totals"):
		var ft: Dictionary = _side_panels.faction_totals.duplicate(true)
		ft["atk_cp"] = atk_cp
		ft["def_cp"] = def_cp
		_side_panels.apply_faction_totals(ft)


func _push_members_if_needed() -> void:
	var selected := str(_battle.lord_gate)
	var tower := str(_battle.TOWER)
	var rows: Array = []
	var fallen_rows: Array = []
	var seen := {}
	for gate in _battle.GATES:
		for u in _battle.attackers[gate]:
			var uid := str(u.get("uid", ""))
			var f = _field.fighters.get(uid) if _field != null else null
			if f != null and not is_instance_valid(f):
				f = null
			var here := str(gate) == selected
			if selected == tower:
				here = f != null and not bool(f.is_dead) and ZonesForMembers.in_interior_link(f.position)
			if not here:
				continue
			var sid := str(u.get("source_id", uid))
			seen[sid] = true
			var alive := float(u.get("hp", 0)) > 0.0 and (f == null or not bool(f.is_dead))
			var st := "대기"
			if not alive:
				st = "빈사"
			elif _battle.gate_state(gate, str(_side_panels.commands.get(gate, ""))) != "정상":
				st = "전투 중"
			var job := str(u.get("job", "dps"))
			var buffed := false
			if alive and f != null:
				buffed = bool(_field._lord_supports(f))
				for buff_id in ["atk", "def"]:
					if bool(_field.buffs.get(buff_id, {}).get("active", false)):
						buffed = true
				if not buffed:
					for b in f.get("_buffs"):
						if str(b.get("id", "")).begins_with("item_"):
							buffed = true
							break
			var can_rep = (not alive) and _battle.has_method("can_replace_incapacitated") and bool(_battle.can_replace_incapacitated(sid))
			var row := {
				"uid": uid,
				"id": sid,
				"source_id": sid,
				"name": str(u.get("name", "")),
				"job": job,
				"job_name": UIStyle.job_name(job),
				"hp": int(u.get("hp", 0)),
				"max_hp": int(u.get("max_hp", 1)),
				"mp": int(u.get("mp", 0)),
				"max_mp": int(u.get("max_mp", 1)),
				"level": int(u.get("level", 1)),
				"cp": int(u.get("cp", 0)),
				"portrait": str(u.get("portrait", "")),
				"state": st,
				"buffed": buffed,
				"can_replace": can_rep,
				"gate": gate,
				"color": Color(0.35, 0.55, 0.9) if alive else Color(0.55, 0.28, 0.32),
			}
			if alive:
				rows.append(row)
			else:
				fallen_rows.append(row)
	## Keep fallen guildmates visible at the gate where they were deployed.
	if typeof(_battle.incapacitated) == TYPE_DICTIONARY:
		for sid in _battle.incapacitated.keys():
			if seen.has(str(sid)):
				continue
			var fallen: Dictionary = _battle.incapacitated[sid]
			if str(fallen.get("gate", "")) != selected:
				continue
			var fallen_id := str(sid)
			var job_f := str(fallen.get("job", "dps"))
			var can_rep = _battle.has_method("can_replace_incapacitated") and bool(_battle.can_replace_incapacitated(fallen_id))
			fallen_rows.append({
				"uid": fallen_id,
				"id": fallen_id,
				"source_id": fallen_id,
				"name": str(fallen.get("name", "")),
				"job": job_f,
				"job_name": UIStyle.job_name(job_f),
				"hp": 0,
				"max_hp": int(fallen.get("max_hp", 1)),
				"mp": int(fallen.get("mp", 0)),
				"max_mp": int(fallen.get("max_mp", 1)),
				"level": int(fallen.get("level", 1)),
				"cp": int(fallen.get("cp", 0)),
				"portrait": str(fallen.get("portrait", "")),
				"state": "빈사",
				"buffed": false,
				"can_replace": can_rep,
				"replaced": bool(fallen.get("replaced", false)),
				"gate": str(fallen.get("gate", "")),
				"color": Color(0.55, 0.28, 0.32),
			})
	rows.append_array(fallen_rows)
	var parts := PackedStringArray([selected])
	for r in rows:
		parts.append("%s:%s:%d:%d:%s:%s:%s:%s" % [
			str(r.get("uid", r.get("source_id", ""))), str(r.get("name", "")),
			int(r.get("hp", 0)), int(r.get("mp", 0)),
			str(r.get("state", "")), str(r.get("buffed", false)),
			str(r.get("can_replace", false)), str(r.get("replaced", false)),
		])
	var sig := "|".join(parts)
	if sig == _member_sig:
		return
	_member_sig = sig
	_side_panels.members = rows
	_side_panels.set_member_gate(selected)
	_side_panels._rebuild_members()


func _sync_tokens() -> void:
	if _field:
		_field.sync()


func _avg_plate(faction: String) -> Vector2:
	var sum := Vector2.ZERO
	var n := 0
	for gate in _battle.GATES:
		var units: Array = _battle.defenders[gate] if faction == "def" else _battle.attackers[gate]
		var i := 0
		for u in units:
			if float(u.get("hp", 0)) <= 0.0:
				i += 1
				continue
			sum += _battle.slot_pos(gate, faction, i)
			n += 1
			i += 1
	if n == 0:
		return _battle.ANCHOR["중문"]
	return sum / float(n)


func _on_map_gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_LEFT:
			if mb.pressed:
				_dragging = true
				_drag_moved = false
				_press_origin = mb.position
				_drag_last = mb.position
			else:
				_dragging = false
				if not _drag_moved:
					_try_lord_at(mb.position)
			_map_clip.accept_event()
		elif mb.pressed and mb.button_index == MOUSE_BUTTON_WHEEL_UP:
			_zoom_at(mb.position, _zoom + ZOOM_STEP)
			_map_clip.accept_event()
		elif mb.pressed and mb.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			_zoom_at(mb.position, _zoom - ZOOM_STEP)
			_map_clip.accept_event()
	elif event is InputEventMouseMotion and _dragging:
		var mm := event as InputEventMouseMotion
		if mm.position.distance_to(_press_origin) > 6.0:
			_drag_moved = true
		var delta: Vector2 = mm.position - _drag_last
		_drag_last = mm.position
		# Drag right → map moves right (camera left in plate space).
		_cam -= delta / _zoom
		_apply_camera()
		_map_clip.accept_event()


func _try_lord_at(local_pos: Vector2) -> void:
	if _battle == null:
		return
	var plate := _cam + local_pos / _zoom
	var gate := str(_battle.nearest_gate(plate))
	if gate == "":
		return
	_move_lord(gate)


func _zoom_at(local_pos: Vector2, new_zoom: float) -> void:
	new_zoom = clampf(new_zoom, ZOOM_MIN, ZOOM_MAX)
	if is_equal_approx(new_zoom, _zoom):
		return
	# Keep the map point under the cursor stable.
	var before: Vector2 = _cam + local_pos / _zoom
	_zoom = new_zoom
	_cam = before - local_pos / _zoom
	_apply_camera()


func _toast(msg: String) -> void:
	if _status_toast:
		_status_toast.text = msg
	if GameState:
		GameState.emit_message(msg)


func _leave_to_map() -> void:
	if _field:
		_field.sync()
	if AudioManager:
		AudioManager.play_ui_click()
	SceneRouter.go_world_map()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		if _siege_menu != null and is_instance_valid(_siege_menu):
			if _settings_overlay == null or not is_instance_valid(_settings_overlay):
				if _retreat_confirming:
					_set_retreat_confirmation(false)
				else:
					_close_siege_menu()
			get_viewport().set_input_as_handled()
			return
		_leave_to_map()
		get_viewport().set_input_as_handled()
