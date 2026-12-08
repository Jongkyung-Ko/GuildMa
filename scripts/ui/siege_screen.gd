extends Control

## Siege GUI = attached package images (not placeholder boxes).
## 02_공성전_UI_배치참고.png → full 1648×928 chrome+center art
## 01_전체지도_참고.png → pannable full map behind / after drag in center window
## No combat logic.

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

var _castle_id: String = ""
var _castle_name: String = "공성전"
var _village_id: String = "elderwood"

var _design: Control
var _map_clip: Control
var _map_tex: TextureRect
var _center_mock: TextureRect
var _minimap_view: ColorRect
var _status_toast: Label

var _map_offset := Vector2(180, 420)
var _dragging := false
var _drag_last := Vector2.ZERO
var _map_mode := false


func _ready() -> void:
	_read_context()
	_build_ui()
	resized.connect(_fit_design)
	call_deferred("_fit_design")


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
	var scale := minf(vp.x / DESIGN.x, vp.y / DESIGN.y)
	_design.scale = Vector2(scale, scale)
	_design.position = Vector2((vp.x - DESIGN.x * scale) * 0.5, (vp.y - DESIGN.y * scale) * 0.5)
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

	var ui_img := _load_image_file(UI_REF_PATH)
	if ui_img == null:
		push_error("SiegeScreen: attached UI image missing: %s" % UI_REF_PATH)
		return
	if ui_img.get_width() != int(DESIGN.x) or ui_img.get_height() != int(DESIGN.y):
		ui_img.resize(int(DESIGN.x), int(DESIGN.y), Image.INTERPOLATE_LANCZOS)
	if ui_img.get_format() != Image.FORMAT_RGBA8:
		ui_img.convert(Image.FORMAT_RGBA8)

	# 1) Center battlefield host first (map / mockup center).
	_build_center(ui_img)

	# 2) Chrome crops from attached UI (exact package rects).
	_place_crop(ui_img, "TopInfoBar", Rect2i(0, 0, int(DESIGN.x), int(TOP_H)), Vector2(0, 0))
	_place_crop(ui_img, "LeftSituation", Rect2i(0, int(TOP_H), int(LEFT_W), int(MAIN_H)), Vector2(0, TOP_H))
	_place_crop(ui_img, "RightCommand", Rect2i(int(LEFT_W + CENTER_W), int(TOP_H), int(RIGHT_W), int(MAIN_H)), Vector2(LEFT_W + CENTER_W, TOP_H))
	_place_crop(ui_img, "BottomReserveBar", Rect2i(0, int(TOP_H + MAIN_H), int(DESIGN.x), int(BOTTOM_H)), Vector2(0, TOP_H + MAIN_H))

	_build_minimap_overlay()
	_build_hotspots()
	_apply_map_offset()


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


func _build_center(ui_img: Image) -> void:
	var host := Control.new()
	host.name = "CenterBattlefield"
	host.position = Vector2(LEFT_W, TOP_H)
	host.size = MAP_VIEW
	host.custom_minimum_size = MAP_VIEW
	host.clip_contents = true
	_design.add_child(host)

	_map_clip = Control.new()
	_map_clip.name = "MapClip"
	_map_clip.set_anchors_preset(PRESET_FULL_RECT)
	_map_clip.clip_contents = true
	_map_clip.mouse_filter = Control.MOUSE_FILTER_STOP
	host.add_child(_map_clip)

	# Full map plate from 01 (for drag exploration).
	_map_tex = TextureRect.new()
	_map_tex.name = "SiegeMap"
	_map_tex.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_map_tex.stretch_mode = TextureRect.STRETCH_SCALE
	_map_tex.custom_minimum_size = MAP_FULL
	_map_tex.size = MAP_FULL
	_map_tex.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_map_tex.visible = false
	var map_img := _load_image_file(MAP_TEX_PATH)
	if map_img != null:
		if map_img.get_width() != int(MAP_FULL.x) or map_img.get_height() != int(MAP_FULL.y):
			map_img.resize(int(MAP_FULL.x), int(MAP_FULL.y), Image.INTERPOLATE_LANCZOS)
		_map_tex.texture = ImageTexture.create_from_image(map_img)
	_map_clip.add_child(_map_tex)

	# Default center = attached UI mockup center (soldiers / gate art from 02).
	_center_mock = TextureRect.new()
	_center_mock.name = "CenterFromUiRef"
	_center_mock.set_anchors_preset(PRESET_FULL_RECT)
	_center_mock.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_center_mock.stretch_mode = TextureRect.STRETCH_SCALE
	_center_mock.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var center := Image.create(int(CENTER_W), int(MAIN_H), false, Image.FORMAT_RGBA8)
	center.blit_rect(ui_img, Rect2i(int(LEFT_W), int(TOP_H), int(CENTER_W), int(MAIN_H)), Vector2i.ZERO)
	_center_mock.texture = ImageTexture.create_from_image(center)
	_map_clip.add_child(_center_mock)

	_map_clip.gui_input.connect(_on_map_gui_input)


func _build_minimap_overlay() -> void:
	var mini := Control.new()
	mini.name = "MinimapSlot"
	mini.position = Vector2(LEFT_W + CENTER_W + 16, TOP_H + 42)
	mini.size = MINIMAP_SIZE
	mini.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_design.add_child(mini)
	_minimap_view = ColorRect.new()
	_minimap_view.color = Color(1.0, 0.85, 0.2, 0.3)
	_minimap_view.mouse_filter = Control.MOUSE_FILTER_IGNORE
	mini.add_child(_minimap_view)


func _build_hotspots() -> void:
	_add_hotspot(Rect2(1548, 12, 40, 40), "HelpHotspot", func(): _toast("도움말 — 첨부 UI 배치 화면"))
	_add_hotspot(Rect2(1592, 12, 44, 40), "SettingsHotspot", func(): SceneRouter.go_settings(false))
	_add_hotspot(Rect2(12, 852, 140, 56), "BackHotspot", _leave_to_map)
	_add_hotspot(Rect2(1420, 852, 210, 56), "DeployHotspot", func(): _toast("배치용: 병력 투입 (전투 로직 없음)"))
	_add_hotspot(Rect2(LEFT_W + CENTER_W + 200, TOP_H + 210, 90, 28), "ViewAllHotspot", _enter_map_mode_overview)

	_status_toast = Label.new()
	_status_toast.name = "StatusToast"
	_status_toast.position = Vector2(LEFT_W + 24, TOP_H + MAIN_H - 36)
	_status_toast.size = Vector2(700, 24)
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


func _enter_map_mode_overview() -> void:
	_map_mode = true
	if _center_mock:
		_center_mock.visible = false
	if _map_tex:
		_map_tex.visible = true
	_map_offset = Vector2((MAP_VIEW.x - MAP_FULL.x) * 0.5, (MAP_VIEW.y - MAP_FULL.y) * 0.5)
	_apply_map_offset()
	_toast("전체 지도 보기 (첨부 01)")


func _on_map_gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_LEFT:
			if mb.pressed and not _map_mode:
				_map_mode = true
				if _center_mock:
					_center_mock.visible = false
				if _map_tex:
					_map_tex.visible = true
				_toast("전체 지도 이동 모드 (첨부 01)")
			_dragging = mb.pressed
			_drag_last = mb.position
			_map_clip.accept_event()
		elif mb.pressed and mb.button_index == MOUSE_BUTTON_WHEEL_UP and _map_mode:
			_map_offset += Vector2(40, 40)
			_apply_map_offset()
			_map_clip.accept_event()
		elif mb.pressed and mb.button_index == MOUSE_BUTTON_WHEEL_DOWN and _map_mode:
			_map_offset -= Vector2(40, 40)
			_apply_map_offset()
			_map_clip.accept_event()
	elif event is InputEventMouseMotion and _dragging and _map_mode:
		var mm := event as InputEventMouseMotion
		_map_offset += mm.position - _drag_last
		_drag_last = mm.position
		_apply_map_offset()
		_map_clip.accept_event()


func _apply_map_offset() -> void:
	if _map_tex == null:
		return
	var min_x := MAP_VIEW.x - MAP_FULL.x
	var min_y := MAP_VIEW.y - MAP_FULL.y
	_map_offset.x = clampf(_map_offset.x, min_x, 0.0)
	_map_offset.y = clampf(_map_offset.y, min_y, 0.0)
	_map_tex.position = _map_offset
	if _minimap_view != null:
		var sx := MINIMAP_SIZE.x / MAP_FULL.x
		var sy := MINIMAP_SIZE.y / MAP_FULL.y
		_minimap_view.position = Vector2(-_map_offset.x * sx, -_map_offset.y * sy)
		_minimap_view.size = Vector2(MAP_VIEW.x * sx, MAP_VIEW.y * sy)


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
