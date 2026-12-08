extends Control

## Siege GUI from GuildMaster_메뉴배치_이미지_패키지.
## 01_전체지도_참고.png = single full castle world map (camera pans/zooms).
## 02_공성전_UI_배치참고.png = UI chrome crops (top/left/right/bottom).
## Scope: map render, camera, minimap sync, menu placement. No combat AI.

const DESIGN := Vector2(1648, 928)
const MAP_FULL := Vector2(2144, 1552)
const MAP_VIEW := Vector2(1072, 776)
const UI_REF_PATH := "res://assets/backgrounds/siege/siege_ui_layout_ref.png"
const MAP_TEX_PATH := "res://assets/backgrounds/siege/siege_battlefield_map.png"
const MARKERS_PATH := "res://data/world/world_map_markers.json"

const TOP_H := 64.0
const BOTTOM_H := 88.0
const LEFT_W := 274.0
const CENTER_W := 1072.0
const RIGHT_W := 302.0
const MAIN_H := 776.0
const MINIMAP_SIZE := Vector2(270, 190)

## zoom 1.0 → viewport shows ~25% of plate (1072×776 of 2144×1552).
## zoom 0.5 → entire plate fits the center view; higher = closer.
const ZOOM_MIN := 0.5
const ZOOM_MAX := 2.5
const ZOOM_STEP := 0.12

var _castle_id: String = ""
var _castle_name: String = "공성전"
var _village_id: String = "elderwood"

var _design: Control
var _map_host: Control
var _map_clip: Control
var _map_root: Control ## scaled for zoom; child map texture positioned for pan
var _map_tex: TextureRect
var _minimap: Control
var _minimap_tex: TextureRect
var _minimap_view: ColorRect
var _status_toast: Label

## Camera: top-left of viewport in map-local pixels at zoom=1 plate space.
var _cam := Vector2(200, 420)
var _zoom := 1.0
var _dragging := false
var _drag_last := Vector2.ZERO
var _map_plate_tex: Texture2D = null


func _ready() -> void:
	_read_context()
	_build_ui()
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
	_castle_name = str(marker.get("name_ko", marker.get("name", "공성전")))


func _load_marker(mid: String) -> Dictionary:
	if mid == "" or not FileAccess.file_exists(MARKERS_PATH):
		return {}
	var f := FileAccess.open(MARKERS_PATH, FileAccess.READ)
	if f == null:
		return {}
	var data = JSON.parse_string(f.get_as_text())
	if typeof(data) != TYPE_DICTIONARY:
		return {}
	for m in data.get("markers", []):
		if typeof(m) == TYPE_DICTIONARY and str(m.get("id", "")) == mid:
			return m
	return {}


func _castle_for_village(village_id: String) -> Dictionary:
	if not FileAccess.file_exists(MARKERS_PATH):
		return {}
	var f := FileAccess.open(MARKERS_PATH, FileAccess.READ)
	if f == null:
		return {}
	var data = JSON.parse_string(f.get_as_text())
	if typeof(data) != TYPE_DICTIONARY:
		return {}
	var region := ""
	for m in data.get("markers", []):
		if typeof(m) != TYPE_DICTIONARY:
			continue
		if str(m.get("id", "")) == village_id:
			region = str(m.get("region", ""))
			break
	if region == "":
		return {}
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
	## Build one 2144×1552 plate from 01. Preserve source aspect (letterbox).
	## Never slice into separate region images.
	var src := _load_image_file(MAP_TEX_PATH)
	if src == null:
		push_error("SiegeScreen: missing full map %s" % MAP_TEX_PATH)
		return null
	if src.get_format() != Image.FORMAT_RGBA8:
		src.convert(Image.FORMAT_RGBA8)

	var plate := Image.create(int(MAP_FULL.x), int(MAP_FULL.y), false, Image.FORMAT_RGBA8)
	plate.fill(Color(0.12, 0.22, 0.14, 1))

	var sx := MAP_FULL.x / float(src.get_width())
	var sy := MAP_FULL.y / float(src.get_height())
	var uni := minf(sx, sy) ## fit inside plate, keep aspect
	var dw := int(round(src.get_width() * uni))
	var dh := int(round(src.get_height() * uni))
	var scaled := src.duplicate()
	scaled.resize(dw, dh, Image.INTERPOLATE_LANCZOS)
	var ox := int((MAP_FULL.x - dw) * 0.5)
	var oy := int((MAP_FULL.y - dh) * 0.5)
	plate.blit_rect(scaled, Rect2i(0, 0, dw, dh), Vector2i(ox, oy))
	return ImageTexture.create_from_image(plate)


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

	var ui_img := _load_image_file(UI_REF_PATH)
	if ui_img != null:
		if ui_img.get_width() != int(DESIGN.x) or ui_img.get_height() != int(DESIGN.y):
			ui_img.resize(int(DESIGN.x), int(DESIGN.y), Image.INTERPOLATE_LANCZOS)
		if ui_img.get_format() != Image.FORMAT_RGBA8:
			ui_img.convert(Image.FORMAT_RGBA8)
		_place_crop(ui_img, "TopInfoBar", Rect2i(0, 0, int(DESIGN.x), int(TOP_H)), Vector2(0, 0))
		_place_crop(ui_img, "LeftSituation", Rect2i(0, int(TOP_H), int(LEFT_W), int(MAIN_H)), Vector2(0, TOP_H))
		_place_crop(ui_img, "RightCommand", Rect2i(int(LEFT_W + CENTER_W), int(TOP_H), int(RIGHT_W), int(MAIN_H)), Vector2(LEFT_W + CENTER_W, TOP_H))
		_place_crop(ui_img, "BottomReserveBar", Rect2i(0, int(TOP_H + MAIN_H), int(DESIGN.x), int(BOTTOM_H)), Vector2(0, TOP_H + MAIN_H))
	else:
		_add_marker("TopInfoBar", Vector2(0, 0), Vector2(DESIGN.x, TOP_H))
		_add_marker("LeftSituation", Vector2(0, TOP_H), Vector2(LEFT_W, MAIN_H))
		_add_marker("RightCommand", Vector2(LEFT_W + CENTER_W, TOP_H), Vector2(RIGHT_W, MAIN_H))
		_add_marker("BottomReserveBar", Vector2(0, TOP_H + MAIN_H), Vector2(DESIGN.x, BOTTOM_H))

	_build_minimap()
	_build_hotspots()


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

	_map_clip.gui_input.connect(_on_map_gui_input)

	var hint := Label.new()
	hint.text = "마우스 드래그로 전장 이동 / 휠로 확대·축소"
	hint.anchor_left = 0.5
	hint.anchor_right = 0.5
	hint.anchor_top = 1.0
	hint.anchor_bottom = 1.0
	hint.offset_left = -220
	hint.offset_right = 220
	hint.offset_top = -30
	hint.offset_bottom = -6
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hint.add_theme_color_override("font_color", Color(0.95, 0.95, 0.9))
	hint.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.85))
	hint.add_theme_constant_override("outline_size", 4)
	UIStyle.apply_font(hint, 12)
	hint.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_map_host.add_child(hint)


func _build_minimap() -> void:
	## Fixed slot on right panel. Shows full map 01 + live viewport rect.
	_minimap = Control.new()
	_minimap.name = "MinimapSlot"
	_minimap.position = Vector2(LEFT_W + CENTER_W + 16, TOP_H + 42)
	_minimap.size = MINIMAP_SIZE
	_minimap.custom_minimum_size = MINIMAP_SIZE
	_minimap.clip_contents = true
	_minimap.mouse_filter = Control.MOUSE_FILTER_STOP
	_design.add_child(_minimap)

	var bg := ColorRect.new()
	bg.color = Color(0.08, 0.12, 0.1, 1)
	bg.set_anchors_preset(PRESET_FULL_RECT)
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_minimap.add_child(bg)

	_minimap_tex = TextureRect.new()
	_minimap_tex.set_anchors_preset(PRESET_FULL_RECT)
	_minimap_tex.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_minimap_tex.stretch_mode = TextureRect.STRETCH_SCALE
	_minimap_tex.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if _map_plate_tex != null:
		_minimap_tex.texture = _map_plate_tex
	_minimap.add_child(_minimap_tex)

	_minimap_view = ColorRect.new()
	_minimap_view.color = Color(1.0, 0.88, 0.2, 0.28)
	_minimap_view.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_minimap.add_child(_minimap_view)

	var border := ColorRect.new()
	border.color = Color(1.0, 0.85, 0.2, 0.9)
	border.mouse_filter = Control.MOUSE_FILTER_IGNORE
	# thin border drawn as 4 edges via modulate child outline — use StyleBox on Panel instead
	_minimap.add_child(border)
	border.set_anchors_preset(PRESET_FULL_RECT)
	border.color = Color(0, 0, 0, 0) # placeholder; view rect is enough

	_minimap.gui_input.connect(_on_minimap_gui_input)


func _build_hotspots() -> void:
	_add_hotspot(Rect2(1548, 12, 40, 40), "HelpHotspot", func(): _toast("도움말 — 지도 드래그 / 휠 줌 / 미니맵 클릭"))
	_add_hotspot(Rect2(1592, 12, 44, 40), "SettingsHotspot", func(): SceneRouter.go_settings(false))
	_add_hotspot(Rect2(12, 852, 140, 56), "BackHotspot", _leave_to_map)
	_add_hotspot(Rect2(1420, 852, 210, 56), "DeployHotspot", func(): _toast("배치용: 병력 투입 (전투 로직 없음)"))

	_status_toast = Label.new()
	_status_toast.position = Vector2(LEFT_W + 16, TOP_H + MAIN_H - 34)
	_status_toast.size = Vector2(720, 24)
	_status_toast.add_theme_color_override("font_color", Color(1, 0.92, 0.45))
	_status_toast.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.85))
	_status_toast.add_theme_constant_override("outline_size", 3)
	UIStyle.apply_font(_status_toast, 13)
	_status_toast.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_design.add_child(_status_toast)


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
	_update_minimap_rect()


func _update_minimap_rect() -> void:
	if _minimap_view == null:
		return
	var sx := MINIMAP_SIZE.x / MAP_FULL.x
	var sy := MINIMAP_SIZE.y / MAP_FULL.y
	var vis := _visible_map_size()
	_minimap_view.position = Vector2(_cam.x * sx, _cam.y * sy)
	_minimap_view.size = Vector2(vis.x * sx, vis.y * sy)


func _on_map_gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_LEFT:
			_dragging = mb.pressed
			_drag_last = mb.position
			_map_clip.accept_event()
		elif mb.pressed and mb.button_index == MOUSE_BUTTON_WHEEL_UP:
			_zoom_at(mb.position, _zoom + ZOOM_STEP)
			_map_clip.accept_event()
		elif mb.pressed and mb.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			_zoom_at(mb.position, _zoom - ZOOM_STEP)
			_map_clip.accept_event()
	elif event is InputEventMouseMotion and _dragging:
		var mm := event as InputEventMouseMotion
		var delta: Vector2 = mm.position - _drag_last
		_drag_last = mm.position
		# Drag right → map moves right (camera left in plate space).
		_cam -= delta / _zoom
		_apply_camera()
		_map_clip.accept_event()


func _zoom_at(local_pos: Vector2, new_zoom: float) -> void:
	new_zoom = clampf(new_zoom, ZOOM_MIN, ZOOM_MAX)
	if is_equal_approx(new_zoom, _zoom):
		return
	# Keep the map point under the cursor stable.
	var before: Vector2 = _cam + local_pos / _zoom
	_zoom = new_zoom
	_cam = before - local_pos / _zoom
	_apply_camera()


func _on_minimap_gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.pressed and mb.button_index == MOUSE_BUTTON_LEFT:
			_center_camera_from_minimap(mb.position)
			_minimap.accept_event()
	elif event is InputEventMouseMotion:
		var mm := event as InputEventMouseMotion
		if mm.button_mask & MOUSE_BUTTON_MASK_LEFT:
			_center_camera_from_minimap(mm.position)
			_minimap.accept_event()


func _center_camera_from_minimap(local_pos: Vector2) -> void:
	var mx := clampf(local_pos.x, 0.0, MINIMAP_SIZE.x) / MINIMAP_SIZE.x * MAP_FULL.x
	var my := clampf(local_pos.y, 0.0, MINIMAP_SIZE.y) / MINIMAP_SIZE.y * MAP_FULL.y
	var vis := _visible_map_size()
	_cam = Vector2(mx - vis.x * 0.5, my - vis.y * 0.5)
	_apply_camera()


func _toast(msg: String) -> void:
	if _status_toast:
		_status_toast.text = msg
	if GameState:
		GameState.emit_message(msg)


func _leave_to_map() -> void:
	if AudioManager:
		AudioManager.play_ui_click()
	SceneRouter.go_world_map()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		_leave_to_map()
		get_viewport().set_input_as_handled()
