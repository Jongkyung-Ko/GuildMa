extends Control

var _from_title: bool = true
var _window_option: OptionButton
var _bgm_volume: HSlider
var _sfx_volume: HSlider
var _debug_check: CheckBox
var _debug_hint: Label
var _help_title: Label
var _help: Label
var _info: Label
var _panel: PanelContainer
var _box: VBoxContainer

const PANEL_W := 600.0
const PANEL_H := 560.0
const PANEL_MARGIN := 16.0
const DISPLAY_CONFIG := "user://display.cfg"


## Called once at startup. Browsers only allow full screen after a click, so web is skipped.
static func apply_saved_window_mode() -> void:
	if OS.has_feature("web"):
		return
	var cfg := ConfigFile.new()
	if cfg.load(DISPLAY_CONFIG) == OK and bool(cfg.get_value("window", "fullscreen", false)):
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN)


static func save_window_mode(fullscreen: bool) -> void:
	var cfg := ConfigFile.new()
	cfg.set_value("window", "fullscreen", fullscreen)
	cfg.save(DISPLAY_CONFIG)


func _ready() -> void:
	_from_title = bool(get_tree().root.get_meta("settings_from_title", true))
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	_build()
	if not resized.is_connected(_fit_panel_center):
		resized.connect(_fit_panel_center)
	var win := get_window()
	if win and not win.size_changed.is_connected(_fit_panel_center):
		win.size_changed.connect(_fit_panel_center)
	call_deferred("_fit_panel_center")


func _build() -> void:
	var bg := ColorRect.new()
	bg.color = Color(0.08, 0.09, 0.14)
	bg.set_anchors_preset(PRESET_FULL_RECT)
	add_child(bg)

	_panel = UIStyle.make_panel()
	_panel.name = "SettingsPanel"
	## Center anchors + half-size offsets (no fixed position like Vector2(340, 80)).
	_panel.set_anchors_preset(PRESET_CENTER)
	_panel.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_panel.grow_vertical = Control.GROW_DIRECTION_BOTH
	_panel.custom_minimum_size = Vector2(PANEL_W, PANEL_H)
	_apply_center_offsets(PANEL_W, PANEL_H)
	add_child(_panel)

	_box = VBoxContainer.new()
	_box.add_theme_constant_override("separation", 12)
	_panel.add_child(_box)

	_box.add_child(UIStyle.label("설정", 28, UIStyle.GOLD_BRIGHT))

	_box.add_child(UIStyle.label("화면 모드", 16, UIStyle.TEXT_DIM))
	_window_option = OptionButton.new()
	_window_option.add_item("창 모드", 0)
	_window_option.add_item("전체 화면", 1)
	_window_option.selected = 1 if DisplayServer.window_get_mode() == DisplayServer.WINDOW_MODE_FULLSCREEN else 0
	_window_option.item_selected.connect(_on_window_mode)
	_box.add_child(_window_option)

	var bgm_v := 72.0
	var sfx_v := 85.0
	if AudioManager:
		bgm_v = AudioManager.bgm_linear * 100.0
		sfx_v = AudioManager.sfx_linear * 100.0

	_box.add_child(UIStyle.label("BGM 볼륨", 16, UIStyle.TEXT_DIM))
	_bgm_volume = HSlider.new()
	_bgm_volume.min_value = 0
	_bgm_volume.max_value = 100
	_bgm_volume.value = bgm_v
	_bgm_volume.value_changed.connect(_on_bgm_volume)
	_box.add_child(_bgm_volume)

	_box.add_child(UIStyle.label("SFX 볼륨", 16, UIStyle.TEXT_DIM))
	_sfx_volume = HSlider.new()
	_sfx_volume.min_value = 0
	_sfx_volume.max_value = 100
	_sfx_volume.value = sfx_v
	_sfx_volume.value_changed.connect(_on_sfx_volume)
	_box.add_child(_sfx_volume)

	if OS.is_debug_build():
		_box.add_child(UIStyle.label("디버그", 16, UIStyle.TEXT_DIM))
		_debug_check = CheckBox.new()
		_debug_check.toggled.connect(_on_debug_toggled)
		_box.add_child(_debug_check)
		_sync_debug_check()
		_debug_hint = UIStyle.label("켜면 모든 장소 입장, 아군 즉시 부활, 금화·명성 최대. 끄면 금화·명성은 유지됩니다.", 13, UIStyle.TEXT_DIM)
		_debug_hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		_box.add_child(_debug_hint)

	_help_title = UIStyle.label("조작 안내", 16, UIStyle.TEXT_DIM)
	_box.add_child(_help_title)
	_help = UIStyle.label("마우스: 건물/버튼 클릭, 호버로 강조\nEsc / 취소: 일부 화면에서 뒤로 가기\n키보드: UI 포커스 이동 가능" + ("\n웹: 첫 클릭 이후 BGM이 시작됩니다." if OS.has_feature("web") else ""), 15, UIStyle.TEXT)
	_help.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_box.add_child(_help)

	_info = UIStyle.label("BGM / SFX 볼륨이 즉시 적용됩니다.", 14, UIStyle.OK)
	_info.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_box.add_child(_info)

	var back := Button.new()
	back.text = "뒤로 가기"
	UIStyle.apply_button(back)
	back.pressed.connect(_on_back)
	_box.add_child(back)


func _apply_center_offsets(w: float, h: float) -> void:
	if _panel == null:
		return
	_panel.offset_left = -w * 0.5
	_panel.offset_top = -h * 0.5
	_panel.offset_right = w * 0.5
	_panel.offset_bottom = h * 0.5
	## Lock drawn size to the centered offsets (PanelContainer otherwise grows with content).
	_panel.size = Vector2(w, h)


func _fit_panel_center() -> void:
	## Keep 600×560 on 1280×720; shrink on short windows so the panel stays on-screen and centered.
	if _panel == null or not is_instance_valid(_panel):
		return
	var avail := size
	var win := get_window()
	if avail.x < 8.0 or avail.y < 8.0:
		if win != null:
			avail = Vector2(win.size)
	var w := minf(PANEL_W, maxf(280.0, avail.x - PANEL_MARGIN * 2.0))
	var h := minf(PANEL_H, maxf(240.0, avail.y - PANEL_MARGIN * 2.0))
	_panel.custom_minimum_size = Vector2(w, h)
	_panel.clip_contents = true
	_panel.set_anchors_preset(PRESET_CENTER)
	_panel.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_panel.grow_vertical = Control.GROW_DIRECTION_BOTH
	_apply_center_offsets(w, h)
	## Short landscape (844×390): hide the long help block so debug + back stay visible.
	var win_h := avail.y
	if win != null and win.size.y > 0:
		win_h = float(win.size.y)
	var compact := win_h < 500.0
	if compact:
		h = minf(h, 292.0)
		_panel.custom_minimum_size = Vector2(w, h)
		_apply_center_offsets(w, h)
	if _help_title:
		_help_title.visible = not compact
	if _help:
		_help.visible = not compact
	if _box:
		_box.add_theme_constant_override("separation", 8 if compact else 12)
	if _debug_hint:
		_debug_hint.visible = true


func _on_window_mode(idx: int) -> void:
	save_window_mode(idx == 1)
	if idx == 1:
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN)
		_info.text = "전체 화면으로 변경했습니다."
	else:
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
		DisplayServer.window_set_size(Vector2i(1280, 720))
		_info.text = "창 모드로 변경했습니다."
	call_deferred("_fit_panel_center")


func _on_bgm_volume(v: float) -> void:
	if AudioManager:
		AudioManager.set_bgm_volume(v / 100.0)
	_info.text = "BGM 볼륨: %d%%" % int(v)


func _on_sfx_volume(v: float) -> void:
	if AudioManager:
		AudioManager.set_sfx_volume(v / 100.0)
		AudioManager.play_ui_click()
	_info.text = "SFX 볼륨: %d%%" % int(v)


func _sync_debug_check() -> void:
	if _debug_check == null:
		return
	var on := GameState != null and GameState.is_debug_mode()
	_debug_check.set_pressed_no_signal(on)
	_debug_check.text = "디버그 모드 켜짐" if on else "디버그 모드 꺼짐"


func _on_debug_toggled(on: bool) -> void:
	if GameState:
		GameState.set_debug_mode(on)
	_sync_debug_check()
	if on:
		_info.text = "디버그 모드: 장소 제한 해제(마을은 길드전 승리 필요), 아군 부활, 금화·명성 최대."
	else:
		_info.text = "디버그 모드를 껐습니다. 금화·명성은 그대로입니다."
	if AudioManager:
		AudioManager.play_ui_click()


func _on_back() -> void:
	## Overlay opened on top of an active screen (e.g. mid-siege) — just close it.
	if bool(get_meta("settings_as_overlay", false)):
		var host := get_parent()
		if host != null and host.has_method("close_settings_overlay"):
			host.close_settings_overlay()
		else:
			queue_free()
		return
	var ret := str(get_tree().root.get_meta("settings_return", ""))
	get_tree().root.set_meta("settings_return", "")
	if _from_title:
		SceneRouter.go_title()
	elif ret == "guild":
		SceneRouter.go_facility("guild")
	elif ret == "world_map":
		## go_world_map() resets the view to the world the player stands in.
		var root := get_tree().root
		var view := str(root.get_meta("world_map_view_id", "human"))
		SceneRouter.go_world_map()
		root.set_meta("world_map_view_id", view)
	elif ret == "siege":
		var castle := str(get_tree().root.get_meta("siege_castle_id", ""))
		var village := str(get_tree().root.get_meta("siege_village_id", ""))
		SceneRouter.go_siege(castle, village)
	else:
		SceneRouter.go_town()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		_on_back()
